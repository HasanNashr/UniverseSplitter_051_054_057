mod assets;
mod gfx;
mod linalg;

use linalg::{trainer_can_see, Vec2};
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;

const WIDTH: usize = 240;
const HEIGHT: usize = 160;
const BTN_UP: u8 = 1 << 0;
const BTN_DOWN: u8 = 1 << 1;
const BTN_LEFT: u8 = 1 << 2;
const BTN_RIGHT: u8 = 1 << 3;

// 0 = Rumput, 1 = Pohon/Dinding, 2 = Lantai Es, 3 = Wind Zone,
// 4 = Tall Grass, 5 = Jalan Tanah, 6 = Air, 7 = Bunga
const MAP: [[u8; 15]; 10] = [
    [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
    [1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 1],
    [1, 5, 4, 4, 4, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1],
    [1, 5, 4, 4, 4, 0, 1, 1, 0, 2, 2, 2, 0, 0, 1],
    [1, 5, 4, 4, 4, 0, 0, 0, 0, 2, 2, 2, 0, 3, 1],
    [1, 5, 5, 5, 5, 5, 5, 5, 5, 2, 2, 2, 0, 3, 1],
    [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1],
    [1, 0, 5, 5, 5, 5, 7, 7, 0, 0, 0, 0, 0, 0, 1],
    [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 1],
    [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
];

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
    trainers: [Trainer; 2],
    spotted: bool,
    input_mask: u8,
    frame: u32,
    moving: bool,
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
            trainers: [
                Trainer {
                    pos: Vec2::new(176.0, 96.0),
                    dir: Vec2::new(-1.0, 0.0),
                    spotted: false,
                    p1: Vec2::new(176.0, 96.0),
                    p2: Vec2::new(176.0, 32.0),
                    to_p2: true,
                    speed: 1.0,
                },
                Trainer {
                    pos: Vec2::new(64.0, 16.0),
                    dir: Vec2::new(1.0, 0.0),
                    spotted: false,
                    p1: Vec2::new(64.0, 16.0),
                    p2: Vec2::new(144.0, 16.0),
                    to_p2: true,
                    speed: 0.9,
                },
            ],
            spotted: false,
            input_mask: 0,
            frame: 0,
            moving: false,
        };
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

    pub fn update(&mut self) {
        self.frame = self.frame.wrapping_add(1);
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

    fn tile_at(&self, px: f32, py: f32) -> u8 {
        let tx = (px.floor() as i32).div_euclid(16).clamp(0, 14) as usize;
        let ty = (py.floor() as i32).div_euclid(16).clamp(0, 9) as usize;
        MAP[ty][tx]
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
        for ty in 0..10 {
            for tx in 0..15 {
                let (px, py) = (tx as i32 * 16, ty as i32 * 16);
                match MAP[ty][tx] {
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

    fn render(&mut self) {
        for ty in 0..10 {
            for tx in 0..15 {
                gfx::tile(
                    &mut self.buffer,
                    WIDTH,
                    HEIGHT,
                    tx as i32,
                    ty as i32,
                    MAP[ty][tx],
                );
            }
        }

        self.draw_ambient();
        let bob = if self.moving {
            ((self.frame / 6) % 2) as i32
        } else {
            0
        };

        let trainers_snapshot = self.trainers;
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