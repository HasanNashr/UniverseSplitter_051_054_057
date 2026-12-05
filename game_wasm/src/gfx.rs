//! GBA-style pixel art renderer for Vector Valley.
//! Semua gambar dibuat prosedural di framebuffer RGBA, tanpa aset eksternal.

#[derive(Clone, Copy, PartialEq)]
pub enum Facing {
    Up,
    Down,
    Left,
    Right,
}

const GRASS: [u8; 4] = [120, 200, 88, 255];
const GRASS_DARK: [u8; 4] = [88, 168, 64, 255];
const GRASS_LIGHT: [u8; 4] = [152, 216, 112, 255];
const PATH: [u8; 4] = [224, 192, 128, 255];
const PATH_DARK: [u8; 4] = [192, 152, 88, 255];
const WATER: [u8; 4] = [64, 136, 208, 255];
const WATER_LIGHT: [u8; 4] = [112, 184, 240, 255];
const TREE_DARK: [u8; 4] = [24, 88, 48, 255];
const TREE: [u8; 4] = [48, 128, 64, 255];
const TREE_LIGHT: [u8; 4] = [88, 168, 80, 255];
const TRUNK: [u8; 4] = [112, 72, 40, 255];
const ICE: [u8; 4] = [168, 224, 248, 255];
const ICE_LIGHT: [u8; 4] = [224, 248, 255, 255];
const WIND: [u8; 4] = [176, 192, 248, 255];
const WIND_LIGHT: [u8; 4] = [224, 232, 255, 255];
const TALL: [u8; 4] = [72, 160, 80, 255];
const TALL_DARK: [u8; 4] = [40, 120, 56, 255];
const FLOWER_RED: [u8; 4] = [232, 80, 88, 255];
const FLOWER_YELLOW: [u8; 4] = [248, 216, 96, 255];
const OUTLINE: [u8; 4] = [32, 32, 48, 255];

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

pub fn tile(buf: &mut [u8], stride: usize, height: usize, tx: i32, ty: i32, tile: u8) {
    let x = tx * 16;
    let y = ty * 16;
    match tile {
        1 => tree(buf, stride, height, x, y),
        2 => ice(buf, stride, height, x, y),
        3 => wind(buf, stride, height, x, y),
        4 => tall_grass(buf, stride, height, x, y),
        5 => path(buf, stride, height, x, y),
        6 => water(buf, stride, height, x, y),
        7 => flowers(buf, stride, height, x, y),
        _ => grass(buf, stride, height, x, y, tx, ty),
    }
}

fn grass(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, tx: i32, ty: i32) {
    rect(buf, stride, height, x, y, 16, 16, GRASS);
    let seed = tx * 7 + ty * 13;
    for i in 0..3 {
        let px = x + 2 + ((seed + i * 5) % 12) as i32;
        let py = y + 3 + ((seed + i * 7) % 10) as i32;
        rect(buf, stride, height, px, py, 2, 1, GRASS_DARK);
        rect(buf, stride, height, px, py - 1, 1, 1, GRASS_LIGHT);
    }
}

fn tall_grass(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, TALL);
    for i in 0..5 {
        let bx = x + 1 + i * 3;
        rect(buf, stride, height, bx, y + 4, 2, 9, TALL_DARK);
        rect(buf, stride, height, bx, y + 2, 1, 3, TALL_DARK);
        rect(buf, stride, height, bx + 1, y + 3, 1, 2, GRASS_LIGHT);
    }
}

fn path(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, PATH);
    rect(buf, stride, height, x, y + 15, 16, 1, PATH_DARK);
    rect(buf, stride, height, x + 15, y, 1, 16, PATH_DARK);
    for (px, py) in [(3, 4), (9, 7), (5, 11), (12, 12)] {
        rect(buf, stride, height, x + px, y + py, 2, 1, PATH_DARK);
    }
}

fn water(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, WATER);
    for row in [3, 9, 13] {
        rect(buf, stride, height, x + 2, y + row, 5, 1, WATER_LIGHT);
        rect(buf, stride, height, x + 10, y + row, 4, 1, WATER_LIGHT);
    }
    rect(buf, stride, height, x + 5, y + 6, 3, 1, WATER_LIGHT);
}

fn tree(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, GRASS_DARK);
    rect(buf, stride, height, x + 6, y + 9, 4, 7, TRUNK);
    rect(buf, stride, height, x + 2, y + 1, 12, 10, TREE_DARK);
    rect(buf, stride, height, x + 3, y + 2, 10, 8, TREE);
    rect(buf, stride, height, x + 4, y + 3, 6, 4, TREE_LIGHT);
    rect(buf, stride, height, x + 3, y + 8, 4, 2, TREE);
}

fn ice(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, ICE);
    for i in 0..4 {
        let px = x + 2 + i * 4;
        rect(buf, stride, height, px, y + 3 + i, 2, 1, ICE_LIGHT);
        rect(buf, stride, height, px + 1, y + 10 + i, 2, 1, ICE_LIGHT);
    }
}

fn wind(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, WIND);
    rect(buf, stride, height, x + 2, y + 4, 10, 1, WIND_LIGHT);
    rect(buf, stride, height, x + 6, y + 5, 8, 1, WIND_LIGHT);
    rect(buf, stride, height, x + 3, y + 10, 8, 1, WIND_LIGHT);
    rect(buf, stride, height, x + 8, y + 11, 6, 1, WIND_LIGHT);
}

fn flowers(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect(buf, stride, height, x, y, 16, 16, GRASS);
    for (fx, fy, color) in [(3, 4, FLOWER_RED), (10, 8, FLOWER_YELLOW), (6, 12, FLOWER_RED)] {
        rect(buf, stride, height, x + fx, y + fy + 3, 1, 2, GRASS_DARK);
        rect(buf, stride, height, x + fx - 1, y + fy, 3, 2, color);
        rect(buf, stride, height, x + fx, y + fy, 1, 1, FLOWER_YELLOW);
    }
}

pub fn player(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing) {
    rect(buf, stride, height, x + 3, y + 14, 10, 1, TREE_DARK);
    match facing {
        Facing::Down => {
            rect(buf, stride, height, x + 5, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, x + 9, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, x + 4, y + 8, 8, 4, [216, 56, 64, 255]);
            rect(buf, stride, height, x + 3, y + 8, 1, 3, [248, 216, 168, 255]);
            rect(buf, stride, height, x + 12, y + 8, 1, 3, [248, 216, 168, 255]);
            rect(buf, stride, height, x + 5, y + 4, 6, 4, [248, 216, 168, 255]);
            rect(buf, stride, height, x + 4, y + 1, 8, 3, [216, 56, 64, 255]);
            rect(buf, stride, height, x + 3, y + 3, 10, 1, [160, 32, 48, 255]);
            rect(buf, stride, height, x + 6, y + 5, 1, 1, OUTLINE);
            rect(buf, stride, height, x + 9, y + 5, 1, 1, OUTLINE);
        }
        Facing::Up => {
            rect(buf, stride, height, x + 5, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, x + 9, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, x + 4, y + 8, 8, 4, [216, 56, 64, 255]);
            rect(buf, stride, height, x + 5, y + 4, 6, 4, [72, 48, 32, 255]);
            rect(buf, stride, height, x + 4, y + 1, 8, 3, [216, 56, 64, 255]);
            rect(buf, stride, height, x + 3, y + 3, 10, 1, [160, 32, 48, 255]);
        }
        Facing::Left | Facing::Right => {
            let flip = facing == Facing::Right;
            let ox = if flip { x } else { x };
            rect(buf, stride, height, ox + 6, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, ox + 9, y + 12, 2, 2, [40, 48, 120, 255]);
            rect(buf, stride, height, ox + 5, y + 8, 6, 4, [216, 56, 64, 255]);
            let face_x = if flip { ox + 7 } else { ox + 4 };
            rect(buf, stride, height, face_x, y + 4, 5, 4, [248, 216, 168, 255]);
            rect(buf, stride, height, ox + 4, y + 1, 8, 3, [216, 56, 64, 255]);
            rect(buf, stride, height, ox + 3, y + 3, 10, 1, [160, 32, 48, 255]);
            let eye_x = if flip { ox + 10 } else { ox + 6 };
            rect(buf, stride, height, eye_x, y + 5, 1, 1, OUTLINE);
        }
    }
}

pub fn trainer(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing) {
    rect(buf, stride, height, x + 3, y + 14, 10, 1, TREE_DARK);
    rect(buf, stride, height, x + 5, y + 12, 2, 2, [48, 48, 56, 255]);
    rect(buf, stride, height, x + 9, y + 12, 2, 2, [48, 48, 56, 255]);
    rect(buf, stride, height, x + 4, y + 8, 8, 4, [56, 96, 200, 255]);
    rect(buf, stride, height, x + 5, y + 4, 6, 4, [248, 216, 168, 255]);
    rect(buf, stride, height, x + 4, y + 1, 8, 3, [248, 248, 248, 255]);
    rect(buf, stride, height, x + 3, y + 3, 10, 1, [200, 200, 208, 255]);
    match facing {
        Facing::Down => {
            rect(buf, stride, height, x + 6, y + 5, 1, 1, OUTLINE);
            rect(buf, stride, height, x + 9, y + 5, 1, 1, OUTLINE);
        }
        Facing::Up => {
            rect(buf, stride, height, x + 5, y + 4, 6, 4, [72, 48, 32, 255]);
        }
        Facing::Left | Facing::Right => {
            let eye_x = if facing == Facing::Right { x + 10 } else { x + 6 };
            rect(buf, stride, height, eye_x, y + 5, 1, 1, OUTLINE);
        }
    }
}
