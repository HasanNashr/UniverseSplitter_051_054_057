//! Original chibi sprites; capital H/h pixels are two shades of hair.
use crate::battle_art::Stage;

const VEKTOR: &[&str] = &[
    ".....oo.....",
    "...ooHooo...",
    "..oHHHHho...",
    "..oHhhhho...",
    "..oHsseso...",
    "...osssoo..o",
    "..oaAaaabo.o",
    ".oaAAAaao.oo",
    "..oaAAaoooo.",
    "...oppop....",
    "...opoopo...",
    "...oo.oo....",
];
const LINA: &[&str] = &[
    "....oo......",
    "...oHHooo...",
    "..oHHHHHho..",
    ".oHHhhhhho..",
    ".oHhsesos..o",
    ".oHossso..oA",
    ".oHoaAao...o",
    "..oaAAaboooo",
    "..oAAAao...o",
    ".oaAAAao...o",
    ".ooooooo...o",
    "...oo.oo....",
];
const BRAM: &[&str] = &[
    "...oooo.....",
    "..oHHHhoo...",
    ".oHHhhhho...",
    ".oohsesoo...",
    "..osssso....",
    "..oaAaao.oo.",
    ".oaAAAaobAbo",
    ".oaAAaaobAbo",
    "..oaAaopboob",
    "..ooppopooo.",
    "..opp.ppo...",
    "..ooo.ooo...",
];
const SARI: &[&str] = &[
    "..oo...oo...",
    ".oHHoooHHo..",
    "..oHHHHHho..",
    "..oHhhhhoo..",
    "..oHsseso..o",
    "..oHosso..oa",
    "...oaAao..oA",
    "..oaAAabo.oo",
    "..oaAAao...o",
    ".oaAAAao...o",
    ".ooooooo...o",
    "...oo.oo....",
];

pub fn draw(stage: &mut Stage<'_>, x: i32, y: i32, variant: u8, attacking: bool) {
    let (rows, hair, hair_shadow, fabric, trim) = match variant {
        1 => (
            LINA,
            [167, 119, 230],
            [78, 50, 131],
            [77, 58, 126],
            [198, 146, 232],
        ),
        2 => (
            BRAM,
            [222, 187, 121],
            [151, 103, 58],
            [111, 134, 162],
            [242, 204, 114],
        ),
        3 => (
            SARI,
            [113, 220, 209],
            [54, 121, 130],
            [52, 118, 102],
            [199, 244, 173],
        ),
        _ => (
            VEKTOR,
            [88, 117, 164],
            [45, 65, 107],
            [159, 63, 82],
            [248, 148, 120],
        ),
    };
    for (row, cells) in rows.iter().enumerate() {
        for (col, cell) in cells.bytes().enumerate() {
            let [r, g, b] = match cell {
                b'o' => [22, 19, 35],
                b'H' => hair,
                b'h' => hair_shadow,
                b's' => [250, 202, 166],
                b'e' => [44, 36, 71],
                b'a' => fabric,
                b'A' => trim,
                b'p' => [55, 50, 71],
                b'b' => [235, 222, 190],
                _ => continue,
            };
            let lean = if attacking { (11 - row as i32) / 3 } else { 0 };
            stage.block(
                x + col as i32 * 2 + lean,
                y + row as i32 * 2,
                2,
                2,
                [r, g, b, 255],
            );
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{HEIGHT, WIDTH};

    #[test]
    fn four_silhouettes_are_distinct_even_without_color() {
        let masks: Vec<Vec<bool>> = (0..4)
            .map(|variant| {
                let mut buffer = vec![0; WIDTH * HEIGHT * 4];
                draw(&mut Stage(&mut buffer), 8, 8, variant, false);
                buffer.chunks_exact(4).map(|pixel| pixel[3] > 0).collect()
            })
            .collect();
        for (i, mask) in masks.iter().enumerate() {
            assert!(mask.iter().any(|&opaque| opaque));
            assert!(!masks[..i].contains(mask));
        }
    }
}
