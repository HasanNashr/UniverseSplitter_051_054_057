use godot::prelude::*;

use crate::core::math_model::math_rules::VvMathRules;

/// Component-wise answer checking that never returns the expected result.
///
/// Feedback only says which submitted components are wrong (strings) or
/// whether the answer was accepted (bool). It deliberately carries no number
/// from the expected answer, so a UI cannot display the solution by accident.
///
/// The STATUS_* constants stay in the GDScript file; they are mirrored here as
/// private values because the Rust implementation needs them.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAnswerCheck {
    base: Base<RefCounted>,
}

const STATUS_CORRECT: &str = "correct";
const STATUS_WRONG: &str = "wrong";

/// Trim the text, then parse a GDScript `strip_edges`/`is_valid_int`/`to_int`
/// style integer field. Blank or non-numeric text yields (false, 0).
fn parse_int_parts(text: &str) -> (bool, i64) {
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return (false, 0);
    }
    match trimmed.parse::<i64>() {
        Ok(value) => (true, value),
        Err(_) => (false, 0),
    }
}

#[godot_api]
impl VvAnswerCheck {
    /// Parse one journal field. Blank or non-numeric text is rejected.
    #[func]
    fn parse_int(text: GString) -> Dictionary<Variant, Variant> {
        let (valid, value) = parse_int_parts(&text.to_string());
        let mut result = Dictionary::new();
        result.insert("valid", &Variant::from(valid));
        result.insert("value", &Variant::from(value));
        result
    }

    /// Parse the X/Y pair of the vector-gate form.
    #[func]
    fn parse_vector(text_x: GString, text_y: GString) -> Dictionary<Variant, Variant> {
        let (x_valid, x_value) = parse_int_parts(&text_x.to_string());
        let (y_valid, y_value) = parse_int_parts(&text_y.to_string());
        let mut result = Dictionary::new();
        result.insert("valid", &Variant::from(x_valid && y_valid));
        result.insert(
            "value",
            &Variant::from(Vector2i::new(x_value as i32, y_value as i32)),
        );
        result
    }

    /// Per-component status for a submitted vector sum. The expected resultant
    /// is computed locally and never copied into the result.
    #[func]
    pub(crate) fn check_vector_sum(terms: Array<Variant>, answer: Vector2i) -> Dictionary<Variant, Variant> {
        let expected = VvMathRules::add_terms(terms);
        let x_ok = answer.x == expected.x;
        let y_ok = answer.y == expected.y;
        let mut result = Dictionary::new();
        result.insert(
            "x",
            &Variant::from(GString::from(if x_ok {
                STATUS_CORRECT
            } else {
                STATUS_WRONG
            })),
        );
        result.insert(
            "y",
            &Variant::from(GString::from(if y_ok {
                STATUS_CORRECT
            } else {
                STATUS_WRONG
            })),
        );
        result.insert("accepted", &Variant::from(x_ok && y_ok));
        result
    }

    /// Scalar status for a submitted dot product.
    #[func]
    pub(crate) fn check_dot(a: Vector2i, b: Vector2i, answer: i64) -> Dictionary<Variant, Variant> {
        let accepted = VvMathRules::dot_i(a, b) == answer;
        let mut result = Dictionary::new();
        result.insert(
            "status",
            &Variant::from(GString::from(if accepted {
                STATUS_CORRECT
            } else {
                STATUS_WRONG
            })),
        );
        result.insert("accepted", &Variant::from(accepted));
        result
    }
}