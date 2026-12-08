//! Independent, opt-in field framebuffer; the legacy cinematic/battle frame stays fixed.

use super::{clock, gfx, world, GameEngine, HEIGHT, MAPS, SCALE, WIDTH};
use wasm_bindgen::prelude::*;

pub(super) struct FieldViewport {
    width: usize,
    height: usize,
    buffer: Vec<u8>,
    x: usize,
    y: usize,
    expanded_pass: bool,
}

impl FieldViewport {
    pub(super) fn new() -> Self {
        Self {
            width: WIDTH,
            height: HEIGHT,
            buffer: vec![0; WIDTH * HEIGHT * SCALE * SCALE * 4],
            x: 0,
            y: 0,
            expanded_pass: false,
        }
    }
}

#[wasm_bindgen]
impl GameEngine {
    /// Logical pixel size, independently clamped to 120..=512 on both axes.
    /// Refreshes immediately in the field. Reacquire the pointer/typed array
    /// after resizing or any WASM call which may grow linear memory.
    pub fn set_field_view_size(&mut self, width: u32, height: u32) {
        let (width, height) = (
            width.clamp(120, 512) as usize,
            height.clamp(120, 512) as usize,
        );
        if (width, height) == (self.field_view.width, self.field_view.height) {
            return;
        }
        self.field_view.width = width;
        self.field_view.height = height;
        self.field_view
            .buffer
            .resize(width * height * SCALE * SCALE * 4, 0);
        if self.battle.is_none() {
            self.render_field_view();
        }
    }

    pub fn get_field_buffer_ptr(&self) -> *const u8 {
        self.field_view.buffer.as_ptr()
    }

    /// Physical RGBA framebuffer dimensions (including SCALE).
    pub fn get_field_width(&self) -> u32 {
        (self.field_view.width * SCALE) as u32
    }

    pub fn get_field_height(&self) -> u32 {
        (self.field_view.height * SCALE) as u32
    }

    /// Center of the nearby interaction target in logical WORLD coordinates.
    /// Returns -1 when no target exists; subtract the field camera for screen UI.
    pub fn get_near_target_x(&self) -> f32 {
        self.near_target_center().map_or(-1.0, |p| p.0)
    }

    pub fn get_near_target_y(&self) -> f32 {
        self.near_target_center().map_or(-1.0, |p| p.1)
    }

    /// Actual integer logical world origin used by the most recent blit.
    pub fn get_field_camera_x(&self) -> f32 {
        self.field_view.x as f32
    }

    pub fn get_field_camera_y(&self) -> f32 {
        self.field_view.y as f32
    }
}

impl GameEngine {
    fn near_target_center(&self) -> Option<(f32, f32)> {
        match self.nearest_target()? {
            super::Target::Npc(i) => {
                let npc = self.npc_at(i);
                Some((npc.x + 8.0, npc.y + 8.0))
            }
            super::Target::Sign(i) => {
                let sign = &MAPS[self.map_idx].signs[i];
                Some((sign.x as f32 * 16.0 + 8.0, sign.y as f32 * 16.0 + 8.0))
            }
            super::Target::Chest(i) => {
                let chest = &MAPS[self.map_idx].chests[i];
                Some((chest.x as f32 * 16.0 + 8.0, chest.y as f32 * 16.0 + 8.0))
            }
        }
    }

    fn field_origin(&self) -> (usize, usize) {
        let axis = |camera: f32, base: usize, size: usize, map: usize| {
            (camera + (base as f32 - size as f32) / 2.0)
                .clamp(0.0, map.saturating_sub(size) as f32)
                .floor() as usize
        };
        (
            axis(self.cam_x, WIDTH, self.field_view.width, self.world_stride),
            axis(
                self.cam_y,
                HEIGHT,
                self.field_view.height,
                self.world_height,
            ),
        )
    }

    /// Keep the original culling on the legacy pass. The extra pass covers
    /// both windows plus a two-tile apron for props extending past their cell.
    pub(super) fn field_tile_range(&self, def: &world::MapDef) -> (usize, usize, usize, usize) {
        let legacy = Self::visible_tile_range(def, self.cam_x, self.cam_y);
        if !self.field_view.expanded_pass {
            return legacy;
        }
        let (x, y) = self.field_origin();
        let view = &self.field_view;
        (
            legacy.0.min((x / 16).saturating_sub(2)),
            legacy.1.min((y / 16).saturating_sub(2)),
            legacy.2.max(((x + view.width + 15) / 16 + 2).min(def.w)),
            legacy.3.max(((y + view.height + 15) / 16 + 2).min(def.h)),
        )
    }

    // Existing pack modules own their 240x160 culling. Reuse them through
    // overlapping logical windows instead of duplicating their asset rules.
    // Overlap exceeds a sprite's one-pixel sway, so no seam drops an effect.
    fn field_pack_cameras(&self) -> Vec<(f32, f32)> {
        if !self.field_view.expanded_pass {
            return vec![(self.cam_x, self.cam_y)];
        }
        let (x0, y0, x1, y1) = self.field_tile_range(&MAPS[self.map_idx]);
        let mut cameras = Vec::new();
        for y in (y0 * 16..y1 * 16).step_by(HEIGHT - 32) {
            for x in (x0 * 16..x1 * 16).step_by(WIDTH - 32) {
                cameras.push((x as f32, y as f32));
            }
        }
        cameras
    }

    pub(super) fn draw_field_pack_props(&mut self) {
        self.draw_field_pack_windows(Self::draw_pack_props);
    }

    pub(super) fn draw_field_pack_effects(&mut self) {
        self.draw_field_pack_windows(Self::draw_pack_effects);
    }

    fn draw_field_pack_windows(&mut self, draw: fn(&mut Self)) {
        if !self.field_view.expanded_pass {
            draw(self);
            return;
        }
        let camera = (self.cam_x, self.cam_y);
        for (x, y) in self.field_pack_cameras() {
            self.cam_x = x;
            self.cam_y = y;
            draw(self);
        }
        self.cam_x = camera.0;
        self.cam_y = camera.1;
    }

    pub(super) fn render_field_view(&mut self) {
        // A separate pass deliberately leaves the already-composited legacy
        // buffer/camera byte-identical, including all cinematic/HUD semantics.
        self.field_view.expanded_pass = true;
        self.render_world();
        self.field_view.expanded_pass = false;
        self.blit_field_view();
    }

    fn blit_field_view(&mut self) {
        let (x, y) = self.field_origin();
        self.field_view.x = x;
        self.field_view.y = y;
        let (w, h) = (self.field_view.width, self.field_view.height);
        let background = match self.map_idx {
            2 | 7 => [32, 68, 88, 255],
            3 => [20, 22, 34, 255],
            4 => [70, 60, 44, 255],
            5 => [36, 32, 64, 255],
            _ => [32, 56, 40, 255],
        };
        for pixel in self.field_view.buffer.chunks_exact_mut(4) {
            pixel.copy_from_slice(&background);
        }
        let copy_w = w.min(self.world_stride.saturating_sub(x)) * SCALE;
        let copy_h = h.min(self.world_height.saturating_sub(y)) * SCALE;
        let src_stride = self.world_stride * SCALE;
        let dst_stride = w * SCALE;
        for row in 0..copy_h {
            let src = ((y * SCALE + row) * src_stride + x * SCALE) * 4;
            let dst = row * dst_stride * 4;
            self.field_view.buffer[dst..dst + copy_w * 4]
                .copy_from_slice(&self.world_buf[src..src + copy_w * 4]);
        }
        if let Some((color, alpha)) = clock::tint(self.day_frame) {
            gfx::rect_blend(
                &mut self.field_view.buffer,
                w,
                h,
                0,
                0,
                w as i32,
                h as i32,
                color,
                alpha,
            );
        }
        if self.hurt_flash > 0 {
            gfx::rect_blend(
                &mut self.field_view.buffer,
                w,
                h,
                0,
                0,
                w as i32,
                h as i32,
                [220, 40, 50, 255],
                40,
            );
        }
    }
}

#[cfg(test)]
mod tests {
    use super::super::*;

    #[test]
    fn field_view_api_defaults_clamps_allocates_and_preserves_legacy_frame() {
        let mut game = GameEngine::new(112.0, 96.0);
        assert_eq!(
            (game.get_field_width(), game.get_field_height()),
            (240, 160)
        );
        let legacy = game.buffer.clone();
        let camera = (game.cam_x, game.cam_y);
        game.set_field_view_size(400, 320);
        assert_eq!(
            (game.get_field_width(), game.get_field_height()),
            (400, 320)
        );
        let pixels =
            unsafe { std::slice::from_raw_parts(game.get_field_buffer_ptr(), 400 * 320 * 4) };
        assert!(pixels.chunks_exact(4).all(|p| p[3] == 255));
        assert_eq!(game.buffer, legacy);
        assert_eq!((game.cam_x, game.cam_y), camera);
        game.set_field_view_size(0, u32::MAX);
        assert_eq!(
            (game.get_field_width(), game.get_field_height()),
            (120, 512)
        );
    }

    #[test]
    fn near_target_coordinates_are_world_centers_or_minus_one() {
        let mut game = GameEngine::new(112.0, 96.0);
        game.set_map(0, 0.0, 0.0);
        assert_eq!(
            (game.get_near_target_x(), game.get_near_target_y()),
            (-1.0, -1.0)
        );
        let npc = game.npc_at(0);
        game.player_pos = Vec2::new(npc.x, npc.y);
        assert_eq!(
            (game.get_near_target_x(), game.get_near_target_y()),
            (npc.x + 8.0, npc.y + 8.0)
        );
    }

    #[test]
    fn pack_windows_cover_the_expanded_view_including_internal_seams() {
        let mut game = GameEngine::new(112.0, 96.0);
        game.set_field_view_size(512, 512);
        game.field_view.expanded_pass = true;
        let cameras = game.field_pack_cameras();
        let (x, y) = game.field_origin();
        for py in (y..y + 512).step_by(16) {
            for px in (x..x + 512).step_by(16) {
                assert!(
                    cameras.iter().any(|&(cx, cy)| {
                        px as f32 >= cx
                            && py as f32 >= cy
                            && (px + 17) as f32 <= cx + WIDTH as f32
                            && (py + 17) as f32 <= cy + HEIGHT as f32
                    }),
                    "pack sprite at {px},{py} omitted"
                );
            }
        }
    }

    #[test]
    fn wider_view_draws_real_new_tiles_instead_of_stale_world_memory() {
        let mut game = GameEngine::new(112.0, 96.0);
        game.world_buf.fill(17);
        game.set_field_view_size(480, 320);
        let def = &MAPS[0];
        let (x, y) = game.field_origin();
        let old_right = game.cam_x as usize + WIDTH;
        let mut checked = 0;
        for ty in y / 16..(y + 320).min(def.px_h()) / 16 {
            for tx in old_right / 16 + 1..(x + 480).min(def.px_w()) / 16 {
                let tile = def.grid[ty][tx];
                if !matches!(tile, 0 | 5 | 8 | 9) {
                    continue;
                }
                let mut expected = vec![0; 16 * 16 * 4];
                gfx::tile_themed(&mut expected, 16, 16, 0, 0, tile, 0);
                let mut matches = 0;
                for py in 0..16 {
                    for px in 0..16 {
                        let src = ((ty * 16 + py) * game.world_stride + tx * 16 + px) * 4;
                        let tile_pixel = (py * 16 + px) * 4;
                        if game.world_buf[src..src + 4] == expected[tile_pixel..tile_pixel + 4] {
                            matches += 1;
                        }
                    }
                }
                // Entities/details may cover a few pixels; the actual themed
                // terrain must still be recognizable in the newly visible strip.
                if matches > 128 {
                    checked += 1;
                }
            }
        }
        assert!(checked > 10, "only {checked} real newly visible tiles");
        assert!(game.field_view.buffer.chunks_exact(4).all(|p| p[3] == 255));
    }

    #[test]
    fn responsive_origin_expands_about_base_center_and_clamps_both_axes() {
        let mut game = GameEngine::new(512.0, 320.0);
        game.cam_x = 300.75;
        game.cam_y = 200.25;
        game.set_field_view_size(400, 320);
        assert_eq!(
            (game.get_field_camera_x(), game.get_field_camera_y()),
            (220.0, 120.0)
        );
        game.cam_x = 0.0;
        game.cam_y = 0.0;
        game.render();
        assert_eq!(
            (game.get_field_camera_x(), game.get_field_camera_y()),
            (0.0, 0.0)
        );
        let def = &MAPS[0];
        game.cam_x = def.px_w().saturating_sub(WIDTH) as f32;
        game.cam_y = def.px_h().saturating_sub(HEIGHT) as f32;
        game.render();
        assert_eq!(
            game.get_field_camera_x(),
            def.px_w().saturating_sub(400) as f32
        );
        assert_eq!(
            game.get_field_camera_y(),
            def.px_h().saturating_sub(320) as f32
        );
    }

    #[test]
    fn small_maps_have_opaque_margins_and_resize_map_changes_do_not_leave_stale_pixels() {
        let mut game = GameEngine::new(112.0, 96.0);
        game.set_field_view_size(512, 512);
        // Current production maps are all >=512. Exercise the blitter with
        // a real small-world fixture rather than weakening margin coverage.
        game.world_stride = 80;
        game.world_height = 64;
        game.world_buf = vec![0; 80 * 64 * 4];
        for pixel in game.world_buf.chunks_exact_mut(4) {
            pixel.copy_from_slice(&[88, 132, 72, 255]);
        }
        game.cam_x = 50.0;
        game.cam_y = 40.0;
        game.blit_field_view();
        assert_eq!(
            (game.get_field_camera_x(), game.get_field_camera_y()),
            (0.0, 0.0)
        );
        assert!(game.field_view.buffer.chunks_exact(4).all(|p| p[3] == 255));
        let first = game.field_view.buffer.clone();
        game.field_view.buffer.fill(123);
        game.blit_field_view();
        assert_eq!(game.field_view.buffer, first);
        let margin = ((511 * 512 + 511) * 4) as usize;
        assert_ne!(&first[margin..margin + 4], &[0, 0, 0, 0]);
        game.set_map(7, MAPS[7].spawn.0, MAPS[7].spawn.1);
        game.set_field_view_size(120, 360);
        assert!(game.field_view.buffer.chunks_exact(4).all(|p| p[3] == 255));
    }

    #[test]
    fn field_resize_and_render_keep_legacy_frames_cinematics_and_saves_compatible() {
        let mut legacy = GameEngine::new(112.0, 96.0);
        let mut wide = GameEngine::new(112.0, 96.0);
        wide.set_field_view_size(480, 320);
        for map in 0..MAPS.len() {
            legacy.set_map(map, MAPS[map].spawn.0, MAPS[map].spawn.1);
            wide.set_map(map, MAPS[map].spawn.0, MAPS[map].spawn.1);
            for frame in [0, 17, 80] {
                legacy.frame = frame;
                wide.frame = frame;
                legacy.render();
                wide.render();
                assert_eq!(
                    legacy.buffer, wide.buffer,
                    "legacy map {map}, frame {frame}"
                );
                assert_eq!((legacy.cam_x, legacy.cam_y), (wide.cam_x, wide.cam_y));
            }
        }
        let old_save = "v1|f=3|e=101|t=010|coins=27|tonics=4";
        legacy.restore_stage_state(old_save);
        wide.restore_stage_state(old_save);
        assert_eq!(legacy.get_stage_state(), wide.get_stage_state());
        let save = wide.get_stage_state();
        let mut restored = GameEngine::new(112.0, 96.0);
        restored.restore_stage_state(&save);
        assert_eq!(restored.get_stage_state(), save);
        assert_eq!(
            (restored.get_field_width(), restored.get_field_height()),
            (240, 160)
        );
        assert_eq!(wide.buffer.len(), WIDTH * HEIGHT * 4);
    }

    #[test]
    fn time_tint_reaches_the_entire_expanded_frame() {
        let mut game = GameEngine::new(112.0, 96.0);
        game.set_field_view_size(480, 320);
        game.day_frame = 0;
        game.render();
        let (color, alpha) = clock::tint(0).unwrap();
        let mut expected = game.world_buf.clone();
        gfx::rect_blend(
            &mut expected,
            game.world_stride,
            game.world_height,
            0,
            0,
            game.world_stride as i32,
            game.world_height as i32,
            color,
            alpha,
        );
        let (x, y) = game.field_origin();
        for (px, py) in [(0, 0), (350, 240), (479, 319)] {
            let src = ((y + py) * game.world_stride + x + px) * 4;
            let dst = (py * 480 + px) * 4;
            assert_eq!(
                &game.field_view.buffer[dst..dst + 4],
                &expected[src..src + 4]
            );
        }
    }
}