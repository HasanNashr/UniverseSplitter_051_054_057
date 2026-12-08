//! GBA-style renderer. Pixel art berasal dari Aseprite dan disimpan di assets.rs.
//!
//! Semua koordinat yang masuk ke modul ini adalah koordinat LOGIS (240x160).
//! Framebuffer-nya berukuran fisik SCALE kali lebih besar (480x320): setiap
//! primitif mengalikan x/y/w/h dengan SCALE sebelum menulis piksel, dan
//! `stride`/`height` yang diberikan juga dalam satuan logis. Dengan begitu
//! seluruh tata letak UI dan dunia lama tetap valid, sementara detail aset
//! 32px bisa tampil penuh.

use crate::assets;
use crate::SCALE;

#[derive(Clone, Copy, PartialEq)]
pub enum Facing {
    Up,
    Down,
    Left,
    Right,
}

/// Sisi petak logis (dan sel sprite karakter).
const CELL: usize = 16;
/// Sisi aset sprite yang digambar (32px = 16px logis).
const SPRITE: usize = 32;
/// Perbandingan ukuran aset terhadap petak logis.
const R: usize = SPRITE / CELL;

#[inline]
fn scaled(v: i32) -> i32 {
    v * SCALE as i32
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
    let (stride, height) = (stride * SCALE, height * SCALE);
    let (x, y, w, h) = (scaled(x), scaled(y), scaled(w), scaled(h));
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

/// Campur `color` dengan isi framebuffer memakai `alpha` (0-255).
pub fn rect_blend(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    w: i32,
    h: i32,
    color: [u8; 4],
    alpha: u8,
) {
    let (stride, height) = (stride * SCALE, height * SCALE);
    let (x, y, w, h) = (scaled(x), scaled(y), scaled(w), scaled(h));
    for dy in 0..h {
        for dx in 0..w {
            let (px, py) = (x + dx, y + dy);
            if px >= 0 && (px as usize) < stride && py >= 0 && (py as usize) < height {
                blend_px(buf, stride, px, py, color, alpha);
            }
        }
    }
}

fn blend_px(buf: &mut [u8], stride: usize, px: i32, py: i32, color: [u8; 4], alpha: u8) {
    let idx = (py as usize * stride + px as usize) * 4;
    let a = alpha as u32;
    let inv = 255 - a;
    for c in 0..3 {
        let dst = buf[idx + c] as u32;
        buf[idx + c] = ((color[c] as u32 * a + dst * inv) / 255) as u8;
    }
    buf[idx + 3] = 255;
}

/// Gelapkan tepi layar, terang di sekitar `radius` dari (cx, cy).
/// Dipakai untuk suasana gua: cahaya mengikuti pemain.
#[allow(clippy::too_many_arguments)]
pub fn vignette_around(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    cx: i32,
    cy: i32,
    radius: f32,
    color: [u8; 4],
    max_alpha: u8,
) {
    // Iterasi memakai ukuran fisik; pusat dan radius berasal dari dunia logis.
    let (stride, height) = (stride * SCALE, height * SCALE);
    let (cx, cy) = (scaled(cx), scaled(cy));
    let radius = radius * SCALE as f32;
    let falloff = 56.0 * SCALE as f32;
    for y in 0..height {
        for x in 0..stride {
            let dx = x as i32 - cx;
            let dy = y as i32 - cy;
            let d = ((dx * dx + dy * dy) as f32).sqrt();
            if d > radius {
                let t = ((d - radius) / falloff).min(1.0);
                let a = (max_alpha as f32 * t) as u8;
                if a > 0 {
                    blend_px(buf, stride, x as i32, y as i32, color, a);
                }
            }
        }
    }
}

/// Garis putus-putus dua sisi + busur jauh dari kerucut pandang.
/// `dir` harus vektor satuan; `half_angle` dalam radian.
#[allow(clippy::too_many_arguments)]
pub fn cone(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    ox: f32,
    oy: f32,
    dir_x: f32,
    dir_y: f32,
    range: f32,
    half_angle: f32,
    color: [u8; 4],
    alpha: u8,
) {
    let base = dir_y.atan2(dir_x);
    let mut r = 4.0;
    while r <= range {
        for side in [-1.0f32, 1.0] {
            let a = base + side * half_angle;
            let px = (ox + a.cos() * r) as i32;
            let py = (oy + a.sin() * r) as i32;
            rect_blend(buf, stride, height, px, py, 1, 1, color, alpha);
        }
        r += 3.0;
    }
    let steps = 20;
    for i in 0..=steps {
        let t = i as f32 / steps as f32;
        let a = base - half_angle + 2.0 * half_angle * t;
        let px = (ox + a.cos() * range) as i32;
        let py = (oy + a.sin() * range) as i32;
        rect_blend(buf, stride, height, px, py, 1, 1, color, alpha);
    }
}

fn remap(p: u32, variant: u8) -> u32 {
    match variant {
        1 => match p {
            0xffd83840 => 0xff3050a0,
            0xffa02030 => 0xff203070,
            _ => p,
        },
        2 => match p {
            0xffd83840 => 0xff30a050,
            0xffa02030 => 0xff206040,
            _ => p,
        },
        3 => match p {
            0xffd83840 => 0xff8040c0,
            0xffa02030 => 0xff502080,
            _ => p,
        },
        4 => match p {
            0xffd83840 => 0xff28a0a8,
            0xffa02030 => 0xff186068,
            _ => p,
        },
        _ => p,
    }
}

/// Indeks piksel aset untuk satu piksel logis: pada skala penuh semua piksel
/// aset dipakai; pada skala uji (SCALE=1) diambil tiap piksel ke-R sehingga
/// desain 16px lama terekonstruksi persis dan asersi piksel tetap bermakna.
#[inline]
fn sample(sx: usize, sy: usize) -> usize {
    let x = sx * R / SCALE;
    let y = sy * R / SCALE;
    y * SPRITE + x
}

fn put(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, p: u32) {
    let a = (p >> 24) & 0xff;
    if a == 0 {
        return;
    }
    if x >= 0 && (x as usize) < stride && y >= 0 && (y as usize) < height {
        let idx = ((y as usize) * stride + x as usize) * 4;
        buf[idx] = ((p >> 16) & 0xff) as u8;
        buf[idx + 1] = ((p >> 8) & 0xff) as u8;
        buf[idx + 2] = (p & 0xff) as u8;
        buf[idx + 3] = a as u8;
    }
}

fn blit(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    pixels: &[u32; SPRITE * SPRITE],
    variant: u8,
) {
    blit_rows(buf, stride, height, x, y, pixels, variant, CELL);
}

/// Seperti `blit`, tetapi hanya menggambar `rows` baris logis teratas.
/// Dipakai `player_walk` agar strip kaki bisa diganti pose berjalan.
#[allow(clippy::too_many_arguments)]
fn blit_rows(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    pixels: &[u32; SPRITE * SPRITE],
    variant: u8,
    rows: usize,
) {
    let (stride, height) = (stride * SCALE, height * SCALE);
    let span_x = CELL * SCALE;
    let span_y = rows * SCALE;
    for py in 0..span_y {
        for px in 0..span_x {
            let p = remap(pixels[sample(px, py)], variant);
            put(buf, stride, height, scaled(x) + px as i32, scaled(y) + py as i32, p);
        }
    }
}

fn blit_scaled(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    pixels: &[u32; SPRITE * SPRITE],
    variant: u8,
    scale: i32,
) {
    let (stride, height) = (stride * SCALE, height * SCALE);
    if SCALE == 1 {
        // Jalur uji: perilaku lama, 16x16 dengan blok `scale`.
        for py in 0..CELL {
            for px in 0..CELL {
                let p = remap(pixels[sample(px, py)], variant);
                if (p >> 24) & 0xff == 0 {
                    continue;
                }
                for sy in 0..scale {
                    for sx in 0..scale {
                        let dx = x + px as i32 * scale + sx;
                        let dy = y + py as i32 * scale + sy;
                        put(buf, stride, height, dx, dy, p);
                    }
                }
            }
        }
        return;
    }
    // Jalur penuh: seluruh detail aset 32px dipakai, tiap piksel aset menjadi
    // blok `scale` piksel fisik (32 * scale = 16 * scale logis).
    for py in 0..SPRITE {
        for px in 0..SPRITE {
            let p = remap(pixels[py * SPRITE + px], variant);
            if (p >> 24) & 0xff == 0 {
                continue;
            }
            for sy in 0..scale {
                for sx in 0..scale {
                    let dx = x * SCALE as i32 + px as i32 * scale + sx;
                    let dy = y * SCALE as i32 + py as i32 * scale + sy;
                    put(buf, stride, height, dx, dy, p);
                }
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
    let idx = (tile as usize).min(assets::TILES.len() - 1);
    blit(buf, stride, height, tx * 16, ty * 16, &assets::TILES[idx], 0);
}

/// Warna tile digeser sesuai identitas wilayah, jadi satu tileset bisa terasa
/// berbeda di hutan, danau, gua, reruntuhan, dan menara.
fn grade(color: [u8; 3], theme: u8) -> [u8; 3] {
    let apply = |v: u8, mul: f32, add: f32| (v as f32 * mul + add).clamp(0.0, 255.0) as u8;
    match theme {
        // Hutan: hijau pekat dan lembap.
        1 => [
            apply(color[0], 0.82, 0.0),
            apply(color[1], 1.02, 0.0),
            apply(color[2], 0.78, 8.0),
        ],
        // Danau: sejuk dan kebiruan.
        2 => [
            apply(color[0], 0.78, 0.0),
            apply(color[1], 0.98, 0.0),
            apply(color[2], 1.12, 10.0),
        ],
        // Gua: ungu gelap, batu lembap.
        3 => [
            apply(color[0], 0.72, 10.0),
            apply(color[1], 0.62, 6.0),
            apply(color[2], 0.98, 16.0),
        ],
        // Reruntuhan: batu pasir keemasan.
        4 => [
            apply(color[0], 1.08, 12.0),
            apply(color[1], 0.96, 4.0),
            apply(color[2], 0.76, 0.0),
        ],
        // Menara Prisma: ungu-biru dengan kilau dingin.
        5 => [
            apply(color[0], 0.92, 10.0),
            apply(color[1], 0.86, 0.0),
            apply(color[2], 1.12, 18.0),
        ],
        _ => color,
    }
}

pub fn tile_themed(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    tx: i32,
    ty: i32,
    tile: u8,
    theme: u8,
) {
    let idx = (tile as usize).min(assets::TILES.len() - 1);
    let pixels = &assets::TILES[idx];
    let (stride, height) = (stride * SCALE, height * SCALE);
    let span = CELL * SCALE;
    for py in 0..span {
        for px in 0..span {
            let p = pixels[sample(px, py)];
            let a = (p >> 24) & 0xff;
            if a == 0 {
                continue;
            }
            let c = grade(
                [
                    ((p >> 16) & 0xff) as u8,
                    ((p >> 8) & 0xff) as u8,
                    (p & 0xff) as u8,
                ],
                theme,
            );
            let dx = scaled(tx * 16) + px as i32;
            let dy = scaled(ty * 16) + py as i32;
            if dx >= 0 && (dx as usize) < stride && dy >= 0 && (dy as usize) < height {
                let i = (dy as usize * stride + dx as usize) * 4;
                buf[i] = c[0];
                buf[i + 1] = c[1];
                buf[i + 2] = c[2];
                buf[i + 3] = a as u8;
            }
        }
    }
}

pub fn player(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing) {
    blit(buf, stride, height, x, y, &assets::PLAYER[facing_index(facing)], 4);
}

/// Dua pose kaki asli: pinggul tetap, satu sepatu menapak dan satu terangkat.
/// Step nol memakai sprite diam persis; tidak ada pergeseran badan atau strip kaki.
pub fn player_walk(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32, facing: Facing, step: i32) {
    let pixels = &assets::PLAYER[facing_index(facing)];
    if step == 0 {
        blit(buf, stride, height, x, y, pixels, 4);
        return;
    }
    // Strip kaki diganti pose berjalan: badan digambar sampai pinggul saja.
    blit_rows(buf, stride, height, x, y, pixels, 4, 13);
    // . transparan, o outline/sepatu, p celana, s bayangan celana.
    // Tiga baris di bawah pinggul; pose samping memperlihatkan tekukan lutut.
    let legs: [&[u8; 16]; 3] = match facing {
        Facing::Down | Facing::Up if step < 0 => [b"...opppoopppo...", b"....osso.ooo....", b"....oooo........"],
        Facing::Down | Facing::Up => [b"...opppoopppo...", b"....ooo.osso....", b"........oooo...."],
        Facing::Left | Facing::Right if step < 0 => [b"...opppoppo.....", b"...osso.ooo.....", b"..oooo.........."],
        Facing::Left | Facing::Right => [b"....oppopppo....", b"...ooo..osso....", b"........oooo...."],
    };
    let (stride, height) = (stride * SCALE, height * SCALE);
    for (row, pattern) in legs.iter().enumerate() {
        for col in 0..16 {
            let sx = if facing == Facing::Right { 15 - col } else { col };
            let raw = match pattern[sx] {
                b'o' => 0xff1a1a2e,
                b'p' => 0xff3860c8,
                b's' => 0xff283078,
                _ => continue,
            };
            let p = remap(raw, 4);
            for oy in 0..SCALE {
                for ox in 0..SCALE {
                    put(
                        buf,
                        stride,
                        height,
                        scaled(x + col as i32) + ox as i32,
                        scaled(y + 13 + row as i32) + oy as i32,
                        p,
                    );
                }
            }
        }
    }
}

/// Pengawas dengan palet berbeda per wilayah.
pub fn trainer_variant(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    facing: Facing,
    variant: u8,
) {
    blit(
        buf,
        stride,
        height,
        x,
        y,
        &assets::TRAINER[facing_index(facing)],
        variant,
    );
}

/// Sprite pemain diperbesar untuk layar pertarungan.
#[allow(dead_code)]
pub fn player_scaled(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    facing: Facing,
    scale: i32,
) {
    player_scaled_variant(buf, stride, height, x, y, facing, 4, scale);
}

/// Sprite anggota party diperbesar dengan variasi palet.
#[allow(clippy::too_many_arguments)]
pub fn player_scaled_variant(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    facing: Facing,
    variant: u8,
    scale: i32,
) {
    blit_scaled(
        buf,
        stride,
        height,
        x,
        y,
        &assets::PLAYER[facing_index(facing)],
        variant,
        scale,
    );
}

/// Sprite trainer diperbesar untuk pertarungan melawan pengawas.
pub fn trainer_scaled(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    facing: Facing,
    scale: i32,
) {
    blit_scaled(
        buf,
        stride,
        height,
        x,
        y,
        &assets::TRAINER[facing_index(facing)],
        0,
        scale,
    );
}

/// Bayangan sederhana di bawah karakter.
pub fn shadow(buf: &mut [u8], stride: usize, height: usize, x: i32, y: i32) {
    rect_blend(buf, stride, height, x, y, 10, 2, [0, 0, 0, 255], 70);
}

/// NPC memakai sprite pemain dengan palet berbeda per karakter.
pub fn npc(
    buf: &mut [u8],
    stride: usize,
    height: usize,
    x: i32,
    y: i32,
    facing: Facing,
    variant: u8,
) {
    blit(
        buf,
        stride,
        height,
        x,
        y,
        &assets::PLAYER[facing_index(facing)],
        variant,
    );
}
