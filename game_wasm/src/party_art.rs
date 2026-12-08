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

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Pose {
    Idle,
    Windup,
    Strike,
    Hit,
    Recover,
}

#[cfg(test)]
pub fn draw(stage: &mut Stage<'_>, x: i32, y: i32, variant: u8, attacking: bool) {
    draw_pose(
        stage,
        x,
        y,
        variant,
        if attacking { Pose::Strike } else { Pose::Idle },
    );
}

pub fn draw_pose(stage: &mut Stage<'_>, x: i32, y: i32, variant: u8, pose: Pose) {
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
            // Feet stay anchored; torso and weapon silhouette communicate the action.
            let lean = match pose {
                Pose::Windup => -((11 - row as i32) / 4),
                Pose::Strike => (11 - row as i32) / 2,
                Pose::Hit => -((11 - row as i32) / 2),
                _ => 0,
            };
            let raised = pose == Pose::Recover && col >= 8 && (5..10).contains(&row);
            let lift = if raised { -4 } else { 0 };
            stage.block(
                x + col as i32 * 2 + lean,
                y + row as i32 * 2 + lift,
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
    fn action_poses_have_distinct_silhouettes_and_keep_boots_planted() {
        for variant in 0..4 {
            let frames: Vec<Vec<u8>> = [
                Pose::Idle,
                Pose::Windup,
                Pose::Strike,
                Pose::Hit,
                Pose::Recover,
            ]
            .iter()
            .map(|&pose| {
                let mut buffer = vec![0; WIDTH * HEIGHT * 4];
                draw_pose(&mut Stage(&mut buffer), 8, 8, variant, pose);
                buffer
            })
            .collect();
            for (i, frame) in frames.iter().enumerate() {
                let mask: Vec<bool> = frame.chunks_exact(4).map(|p| p[3] > 0).collect();
                for other in &frames[..i] {
                    assert_ne!(
                        mask,
                        other.chunks_exact(4).map(|p| p[3] > 0).collect::<Vec<_>>()
                    );
                }
                assert_eq!(
                    &frame[30 * WIDTH * 4..32 * WIDTH * 4],
                    &frames[0][30 * WIDTH * 4..32 * WIDTH * 4]
                );
            }
        }
    }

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
