use godot::prelude::*;

use crate::core::math_model::markov_chain::VvMarkovChain;

/// Bab 5 - weather chain: the three-state Markov chain over the regional
/// weather labels (Cerah / Gerimis / Badai) plus the ambient tint each state
/// applies.
///
/// The transition matrix and the tint table stay in the GDScript file; they
/// are mirrored here as private constants because the Rust implementation
/// needs them.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWeatherChain {
    base: Base<RefCounted>,
}

const STATES: [&str; 3] = ["Cerah", "Gerimis", "Badai"];
const MATRIX: [[f64; 3]; 3] = [[0.7, 0.3, 0.2], [0.2, 0.5, 0.4], [0.1, 0.2, 0.4]];
const STATIONARY_TOLERANCE: f64 = 1e-9;
const STATIONARY_MAX_ITERATIONS: i64 = 128;

#[godot_api]
impl VvWeatherChain {
    /// Weather label for a state index; out-of-range indexes are clamped.
    #[func]
    fn label(index: i64) -> GString {
        GString::from(STATES[Self::clamp_index(index) as usize])
    }

    /// Clamp an arbitrary index into the 3-state range.
    #[func]
    fn clamp_index(index: i64) -> i64 {
        index.clamp(0, STATES.len() as i64 - 1)
    }

    /// Column `from` of the matrix: the probability of each next state.
    #[func]
    fn next_odds(from_index: i64) -> Array<Variant> {
        let source = Self::clamp_index(from_index) as usize;
        let mut out = Array::<Variant>::new();
        for row in MATRIX {
            out.push(row[source]);
        }
        out
    }

    /// One sampled step. `roll` in [0, 1) keeps the call deterministic.
    #[func]
    fn next_index(from_index: i64, roll: f64) -> i64 {
        VvMarkovChain::sample(Self::next_odds(from_index), roll)
    }

    /// Ambient tint for a state (index 0 is fully transparent so "Cerah"
    /// adds nothing).
    #[func]
    fn tint(index: i64) -> Color {
        match Self::clamp_index(index) {
            1 => Color::from_rgba(0.10, 0.20, 0.28, 0.16),
            2 => Color::from_rgba(0.04, 0.07, 0.14, 0.30),
            _ => Color::from_rgba(0.0, 0.0, 0.0, 0.0),
        }
    }

    /// Long-run weather mix; uses the Markov chain defaults for tolerance and
    /// iteration cap.
    #[func]
    fn stationary() -> Array<Variant> {
        let mut matrix = Array::<Variant>::new();
        for row in MATRIX {
            let mut row_arr = Array::<Variant>::new();
            for value in row {
                row_arr.push(value);
            }
            matrix.push(&row_arr.to_variant());
        }
        VvMarkovChain::stationary(
            matrix,
            STATIONARY_TOLERANCE,
            STATIONARY_MAX_ITERATIONS,
        )
    }
}