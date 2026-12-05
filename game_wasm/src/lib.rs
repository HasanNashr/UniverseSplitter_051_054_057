mod assets;
mod gfx;
mod linalg;
mod world;

use linalg::{trainer_can_see, Vec2};
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;
use world::{MAPS, MAP_H, MAP_W};

const WIDTH: usize = 240;
const HEIGHT: usize = 160;
const BTN_UP: u8 = 1 << 0;
const BTN_DOWN: u8 = 1 << 1;
const BTN_LEFT: u8 = 1 << 2;
const BTN_RIGHT: u8 = 1 << 3;
const BTN_A: u8 = 1 << 4;

#[derive(Clone, Copy)]
struct Trainer {
    pos: Vec2,
    dir: Vec2,
    spotted: bool,
    p1: Vec2,
    p2: Vec2,
    to_p2: bool,
    speed: f32,
}

#[derive(Clone, Copy)]
struct Dialogue {
    speaker: &'static str,
    lines: &'static [&'static str],
    line: usize,
    set_flag: u8,
}

#[allow(dead_code)]
#[derive(Serialize, Deserialize)]
pub struct SaveState {
    pub pos_x: f32,
    pub pos_y: f32,
    pub map_id: String,
}

#[wasm_bindgen]
pub struct GameEngine {
    buffer: Vec<u8>,
    player_pos: Vec2,
    player_vel: Vec2,
    player_dir: Vec2,
    trainers: Vec<Trainer>,
    spotted: bool,
    input_mask: u8,
    frame: u32,
    moving: bool,
    map_idx: usize,
    flags: u8,
    dialogue: Option<Dialogue>,
    prev_a: bool,
    portal_lock: u8,
}

#[wasm_bindgen]
impl GameEngine {
    #[wasm_bindgen(constructor)]
    pub fn new(pos_x: f32, pos_y: f32) -> Self {
        let mut engine = Self {
            buffer: vec![0; WIDTH * HEIGHT * 4],
            player_pos: Vec2::new(pos_x, pos_y),
            player_vel: Vec2::new(0.0, 0.0),
            player_dir: Vec2::new(0.0, 1.0),
            trainers: Vec::new(),
            spotted: false,
            input_mask: 0,
            frame: 0,
            moving: false,
            map_idx: 0,
            flags: 0,
            dialogue: None,
            prev_a: false,
            portal_lock: 0,
        };
        let spawn = if pos_x == 0.0 && pos_y == 0.0 {
            MAPS[0].spawn
        } else {
            (pos_x, pos_y)
        };
        engine.load_map(0, spawn);
        engine.render();
        engine
    }

    pub fn set_input(&mut self, mask: u8) {
        self.input_mask = mask;
    }

    pub fn get_buffer_ptr(&self) -> *const u8 {
        self.buffer.as_ptr()
    }

    pub fn is_spotted(&self) -> bool {
        self.spotted
    }

    pub fn get_pos_x(&self) -> f32 {
        self.player_pos.x
    }

    pub fn get_pos_y(&self) -> f32 {
        self.player_pos.y
    }

    pub fn get_map_name(&self) -> String {
        MAPS[self.map_idx].name.to_string()
    }

    pub fn get_map_index(&self) -> usize {
        self.map_idx
    }

    /// Pindahkan pemain ke peta tertentu (dipakai saat memuat progres tersimpan).
    pub fn set_map(&mut self, map_idx: usize, x: f32, y: f32) {
        if map_idx < MAPS.len() {
            self.load_map(map_idx, (x, y));
            self.render();
        }
    }

    pub fn get_quest_text(&self) -> String {
        if self.flags & world::FLAG_ENDING != 0 {
            "Selesai: Kristal Proyeksi telah ditemukan.".to_string()
        } else if self.flags & world::FLAG_QUEST != 0 {
            "Cari Kristal Proyeksi di Gua Proyeksi, timur hutan.".to_string()
        } else {
            "Bicaralah dengan Kakek Vektor di Kampung Vektor.".to_string()
        }
    }

    pub fn get_dialogue_speaker(&self) -> String {
        self.dialogue
            .map(|d| d.speaker.to_string())
            .unwrap_or_default()
    }

    pub fn get_dialogue_text(&self) -> String {
        self.dialogue
            .map(|d| d.lines.get(d.line).copied().unwrap_or("").to_string())
            .unwrap_or_default()
    }

    pub fn get_near_npc_name(&self) -> String {
        self.near_npc()
            .map(|i| MAPS[self.map_idx].npcs[i].name.to_string())
            .unwrap_or_default()
    }

    pub fn is_ending(&self) -> bool {
        self.flags & world::FLAG_ENDING != 0
    }

    pub fn update(&mut self) {
        self.frame = self.frame.wrapping_add(1);

        let a = self.input_mask & BTN_A != 0;
        let a_pressed = a && !self.prev_a;
        self.prev_a = a;

        if self.dialogue.is_some() {
            if a_pressed {
                self.advance_dialogue();
            }
            self.render();
            return;
        }

        let mut input = Vec2::new(0.0, 0.0);
        if self.input_mask & BTN_UP != 0 {
            input.y -= 1.0;
        }
        if self.input_mask & BTN_DOWN != 0 {
            input.y += 1.0;
        }
        if self.input_mask & BTN_LEFT != 0 {
            input.x -= 1.0;
        }
        if self.input_mask & BTN_RIGHT != 0 {
            input.x += 1.0;
        }

        if input.norm() > 0.0 {
            self.player_dir = input.normalize();
        }

        let tile = self.tile_at(self.player_pos.x + 8.0, self.player_pos.y + 8.0);
        if tile == 2 {
            if input.norm() > 0.0 {
                let target = input.normalize().scale(1.6);
                self.player_vel = self.player_vel.add(target.sub(self.player_vel).scale(0.1));
            }
        } else {
            self.player_vel = input.normalize().scale(1.5);
        }

        if tile == 3 {
            let wind_force = Vec2::new(0.65, 0.0);
            self.player_vel = self.player_vel.add(wind_force);
        }

        let mut next = self.player_pos.add(self.player_vel);
        if self.hits_wall(next.x, self.player_pos.y) {
            self.player_vel = self.player_vel.slide_along_wall(Vec2::new(1.0, 0.0));
            next.x = self.player_pos.x;
        }
        if self.hits_wall(next.x, next.y) {
            self.player_vel = self.player_vel.slide_along_wall(Vec2::new(0.0, 1.0));
            next.y = self.player_pos.y;
        }
        self.player_pos = next;
        self.moving = self.player_vel.norm() > 0.25;

        if self.portal_lock > 0 {
            self.portal_lock -= 1;
        }

        if self.portal_lock == 0 {
            let cx = self.player_pos.x + 8.0;
            let cy = self.player_pos.y + 8.0;
            let mut teleport = None;
            for p in MAPS[self.map_idx].portals {
                if cx >= p.x as f32
                    && cx < (p.x + p.w) as f32
                    && cy >= p.y as f32
                    && cy < (p.y + p.h) as f32
                {
                    teleport = Some((p.target, p.spawn));
                    break;
                }
            }
            if let Some((target, spawn)) = teleport {
                self.load_map(target, spawn);
                self.render();
                return;
            }
        }

        if a_pressed {
            if let Some(i) = self.near_npc() {
                let npc = &MAPS[self.map_idx].npcs[i];
                let lines = if npc.set_flag != 0 && self.flags & npc.set_flag != 0 {
                    npc.repeat_lines
                } else {
                    npc.lines
                };
                if !lines.is_empty() {
                    self.dialogue = Some(Dialogue {
                        speaker: npc.name,
                        lines,
                        line: 0,
                        set_flag: npc.set_flag,
                    });
                }
            }
        }

        let mut any_spotted = false;
        for t in &mut self.trainers {
            let target = if t.to_p2 { t.p2 } else { t.p1 };
            let delta = target.sub(t.pos);
            if delta.norm() < 2.0 {
                t.to_p2 = !t.to_p2;
            } else {
                let dir = delta.normalize();
                t.dir = dir;
                t.pos = t.pos.add(dir.scale(t.speed));
            }

            t.spotted = trainer_can_see(t.pos, t.dir, self.player_pos, 72.0, 60.0);
            if t.spotted {
                any_spotted = true;
            }
        }
        self.spotted = any_spotted;

        self.render();
    }

    fn load_map(&mut self, idx: usize, spawn: (f32, f32)) {
        self.map_idx = idx;
        self.player_pos = Vec2::new(spawn.0, spawn.1);
        self.player_vel = Vec2::new(0.0, 0.0);
        self.portal_lock = 24;
        self.dialogue = None;
        self.trainers = MAPS[idx]
            .trainers
            .iter()
            .map(|t| Trainer {
                pos: Vec2::new(t.p1.0, t.p1.1),
                dir: Vec2::new(1.0, 0.0),
                spotted: false,
                p1: Vec2::new(t.p1.0, t.p1.1),
                p2: Vec2::new(t.p2.0, t.p2.1),
                to_p2: true,
                speed: t.speed,
            })
            .collect();
    }

    fn advance_dialogue(&mut self) {
        if let Some(mut d) = self.dialogue {
            d.line += 1;
            if d.line >= d.lines.len() {
                self.flags |= d.set_flag;
                self.dialogue = None;
            } else {
                self.dialogue = Some(d);
            }
        }
    }

    fn near_npc(&self) -> Option<usize> {
        let mut best: Option<(usize, f32)> = None;
        for (i, npc) in MAPS[self.map_idx].npcs.iter().enumerate() {
            let dx = npc.x - self.player_pos.x;
            let dy = npc.y - self.player_pos.y;
            let d = (dx * dx + dy * dy).sqrt();
            if d < 28.0 && best.map_or(true, |(_, bd)| d < bd) {
                best = Some((i, d));
            }
        }
        best.map(|(i, _)| i)
    }

    fn tile_at(&self, px: f32, py: f32) -> u8 {
        let tx = (px.floor() as i32).div_euclid(16).clamp(0, 14) as usize;
        let ty = (py.floor() as i32).div_euclid(16).clamp(0, 9) as usize;
        MAPS[self.map_idx].grid[ty][tx]
    }

    fn is_solid(&self, px: f32, py: f32) -> bool {
        matches!(self.tile_at(px, py), 1 | 6)
    }

    fn hits_wall(&self, x: f32, y: f32) -> bool {
        let min_x = x + 2.0;
        let max_x = x + 13.9;
        let min_y = y + 2.0;
        let max_y = y + 13.9;
        self.is_solid(min_x, min_y)
            || self.is_solid(max_x, min_y)
            || self.is_solid(min_x, max_y)
            || self.is_solid(max_x, max_y)
    }

    fn facing(dir: Vec2) -> gfx::Facing {
        if dir.x.abs() > dir.y.abs() {
            if dir.x < 0.0 {
                gfx::Facing::Left
            } else {
                gfx::Facing::Right
            }
        } else if dir.y < 0.0 {
            gfx::Facing::Up
        } else {
            gfx::Facing::Down
        }
    }

    fn draw_ambient(&mut self) {
        let f = self.frame as i32;
        let grid = &MAPS[self.map_idx].grid;
        for ty in 0..MAP_H {
            for tx in 0..MAP_W {
                let (px, py) = (tx as i32 * 16, ty as i32 * 16);
                match grid[ty][tx] {
                    // Wind zone: garis dorong bergerak ke kanan (arah vektor w).
                    3 => {
                        let phase = (f * 2) % 16;
                        for k in 0..2 {
                            let x = px + (phase + k * 7) % 16;
                            let y = py + k * 6 + 3;
                            gfx::rect_blend(
                                &mut self.buffer,
                                WIDTH,
                                HEIGHT,
                                x,
                                y,
                                5,
                                1,
                                [235, 245, 255, 255],
                                110,
                            );
                        }
                    }
                    // Lantai es: kilau sesekali.
                    2 => {
                        if f % 50 < 7 {
                            let seed =
                                (tx as u32 * 37 + ty as u32 * 91 + self.frame / 50) as i32;
                            let sx = px + (seed * 7 % 13) + 1;
                            let sy = py + (seed * 13 % 13) + 1;
                            gfx::rect_blend(
                                &mut self.buffer,
                                WIDTH,
                                HEIGHT,
                                sx,
                                sy,
                                2,
                                1,
                                [255, 255, 255, 255],
                                150,
                            );
                        }
                    }
                    // Air: riak bergeser pelan.
                    6 => {
                        let off = (f / 10) % 16;
                        gfx::rect_blend(
                            &mut self.buffer,
                            WIDTH,
                            HEIGHT,
                            px + off,
                            py + 5,
                            3,
                            1,
                            [200, 230, 255, 255],
                            80,
                        );
                        gfx::rect_blend(
                            &mut self.buffer,
                            WIDTH,
                            HEIGHT,
                            px + (off + 8) % 16,
                            py + 11,
                            3,
                            1,
                            [200, 230, 255, 255],
                            60,
                        );
                    }
                    _ => {}
                }
            }
        }
    }

    fn draw_crystal(&mut self) {
        if self.map_idx != 2 {
            return;
        }
        let bob = ((self.frame as f32 * 0.08).sin() * 2.0) as i32;
        let (cx, cy) = (212, 96 + bob);
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, cx + 3, cy, 2, 2, [220, 250, 255, 255]);
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, cx + 1, cy + 2, 6, 4, [120, 220, 255, 255]);
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, cx + 3, cy + 6, 2, 2, [80, 160, 220, 255]);
        gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, cx + 2, cy + 2, 2, 2, [255, 255, 255, 255], 220);
        let sparkle = (self.frame / 12) % 4;
        gfx::rect_blend(
            &mut self.buffer,
            WIDTH,
            HEIGHT,
            cx + 8 + sparkle as i32,
            cy - 2,
            1,
            1,
            [255, 255, 255, 255],
            160,
        );
    }

    fn render(&mut self) {
        let grid = &MAPS[self.map_idx].grid;
        for ty in 0..MAP_H {
            for tx in 0..MAP_W {
                gfx::tile(
                    &mut self.buffer,
                    WIDTH,
                    HEIGHT,
                    tx as i32,
                    ty as i32,
                    grid[ty][tx],
                );
            }
        }

        self.draw_ambient();
        self.draw_crystal();
        let bob = if self.moving {
            ((self.frame / 6) % 2) as i32
        } else {
            0
        };

        let trainers_snapshot = self.trainers.clone();
        for (i, t) in trainers_snapshot.iter().enumerate() {
            let (tx, ty) = (t.pos.x as i32, t.pos.y as i32);

            // Kerucut pandang: visualisasi range + FOV yang dipakai trainer_can_see.
            let cone_color = if t.spotted {
                [255, 70, 70, 255]
            } else {
                [255, 226, 120, 255]
            };
            let cone_alpha = if t.spotted { 140 } else { 50 };
            gfx::cone(
                &mut self.buffer,
                WIDTH,
                HEIGHT,
                tx as f32 + 8.0,
                ty as f32 + 8.0,
                t.dir.x,
                t.dir.y,
                72.0,
                std::f32::consts::PI / 6.0,
                cone_color,
                cone_alpha,
            );

            let tbob = ((self.frame / 8 + i as u32) % 2) as i32;
            gfx::trainer(
                &mut self.buffer,
                WIDTH,
                HEIGHT,
                tx,
                ty - tbob,
                Self::facing(t.dir),
            );

            if t.spotted {
                // Gelembung tanda seru ala GBA.
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, tx + 6, ty - 5, 3, 3, [32, 32, 48, 255]);
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, tx + 4, ty - 16, 8, 12, [32, 32, 48, 255]);
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, tx + 5, ty - 15, 6, 10, [255, 255, 255, 255]);
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, tx + 7, ty - 13, 2, 5, [220, 40, 50, 255]);
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, tx + 7, ty - 7, 2, 2, [220, 40, 50, 255]);
            }
        }

        for npc in MAPS[self.map_idx].npcs {
            gfx::npc(
                &mut self.buffer,
                WIDTH,
                HEIGHT,
                npc.x as i32,
                npc.y as i32,
                Self::facing(Vec2::new(npc.dir_x, npc.dir_y)),
                npc.variant,
            );
        }

        gfx::player(
            &mut self.buffer,
            WIDTH,
            HEIGHT,
            self.player_pos.x as i32,
            self.player_pos.y as i32 - bob,
            Self::facing(self.player_dir),
        );

        if self.spotted {
            let pulse = ((self.frame as f32 * 0.3).sin() * 0.5 + 0.5) as u8;
            let a = 50 + pulse / 2;
            let red = [220, 40, 50, 255];
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, 2, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, HEIGHT as i32 - 2, WIDTH as i32, 2, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, 2, HEIGHT as i32, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, WIDTH as i32 - 2, 0, 2, HEIGHT as i32, red, a);
        }
    }
}
