//! GBA-style renderer. Pixel art berasal dari Aseprite dan disimpan di assets.rs.

use crate::assets;

#[derive(Clone, Copy, PartialEq)]
pub enum Facing {
    Up,
    Down,
    Left,
    Right,
}

pub fn rect(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    w: i32,
    h: i32,
    color: [u8; 4],
) {
    for dy in 0..h {
        for dx in 0..w {
            let (px, py) = (x + dx, y + dy);
            if px >= 0 && (px as usize) < stride && py >= 0 && (py as usize) < height {
                let idx = ((py as usize) * stride + px as usize) * 4;
                buf[idx..idx + 4].copy_from_slice(&color);
            }
        }
    }
}

fn blit(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, pixels: &[u32; 256]) {
    for py in 0..16 {
        for px in 0..16 {
            let p = pixels[py * 16 + px];
            let a = (p >> 24) & 0xff;
            if a == 0 {
                continue;
            }
            let dx = x + px as i32;
            let dy = y + py as i32;
            if dx >= 0 && (dx as usize) < stride && dy >= 0 && (dy as usize) < height {
                let idx = ((dy as usize) * stride + dx as usize) * 4;
                buf[idx] = ((p >> 16) & 0xff) as u8;
                buf[idx + 1] = ((p >> 8) & 0xff) as u8;
                buf[idx + 2] = (p & 0xff) as u8;
                buf[idx + 3] = a as u8;
            }
        }
    }
}

fn facing_index(facing: Facing) -> usize {
    match facing {
        Facing::Down => 0,
        Facing::Up => 1,
        Facing::Left => 2,
        Facing::Right => 3,
    }
}

pub fn tile(buf: &mut [u8], stride: usize, height: usize, tx: i32, ty: i32, tile: u8) {
    let idx = (tile as usize).min(7);
    blit(buf, stride, height, tx * 16, ty * 16, &assets::TILES[idx]);
}

pub fn player(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing) {
    blit(buf, stride, height, x, y, &assets::PLAYER[facing_index(facing)]);
}

pub fn trainer(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing) {
    blit(buf, stride, height, x, y, &assets::TRAINER[facing_index(facing)]);
}
