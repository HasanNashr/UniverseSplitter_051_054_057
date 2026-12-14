use godot::prelude::*;

use crate::core::math_model::answer_check::VvAnswerCheck;
use crate::core::math_model::math_rules::VvMathRules;

/// Pure state for the Menara Prisma vector gate (legacy progress key `vg`).
///
/// Legacy contract (data/legacy/v1/quests.json -> vector_gate):
/// - the three terms are summed; only the exact resultant is accepted
/// - accepted only near the sign, only once (vg 0 -> 1)
/// - a wrong answer is rejected silently and the form stays open
/// - the gate opens only on map 5, gate id 3, with vg == 1
///
/// The model never exposes the resultant: callers get per-component status
/// only (see answer_check.gd).
///
/// PROGRESS_KEY, MAP_INDEX, GATE_ID and the status strings stay in the
/// GDScript file; they are mirrored here as private values.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVectorGate {
    base: Base<RefCounted>,
    terms: Vec<Vector2i>,
    progress: i64,
}

const PROGRESS_KEY: &str = "vg";
const MAP_INDEX: i64 = 5;
const GATE_ID: i64 = 3;
const STATUS_WRONG: &str = "wrong";

fn convert_terms(terms: &Array<Variant>) -> Vec<Vector2i> {
    terms
        .iter_shared()
        .map(|term| VvMathRules::to_vec2i(term))
        .collect()
}

fn terms_to_array(terms: &[Vector2i]) -> Array<Variant> {
    terms.iter().map(|term| term.to_variant()).collect()
}

#[godot_api]
impl VvVectorGate {
    #[func]
    fn create(terms: Array<Variant>) -> Gd<Self> {
        let converted = convert_terms(&terms);
        Gd::from_init_fn(|base| Self {
            base,
            terms: converted,
            progress: 0,
        })
    }

    #[func]
    fn setup(&mut self, terms: Array<Variant>) {
        self.terms = convert_terms(&terms);
    }

    #[func]
    fn terms(&self) -> Array<Variant> {
        terms_to_array(&self.terms)
    }

    #[func]
    fn progress_value(&self) -> i64 {
        self.progress
    }

    #[func]
    fn is_solved(&self) -> bool {
        self.progress == 1
    }

    #[func]
    fn gate_open(&self, map_index: i64, gate_id: i64) -> bool {
        map_index == MAP_INDEX && gate_id == GATE_ID && self.progress == 1
    }

    /// Try one submitted resultant. `near_sign` is the proximity requirement.
    /// Returns {"accepted", "reason", "feedback", "progress"}.
    #[func]
    fn solve(&mut self, answer: Vector2i, near_sign: bool) -> Dictionary<Variant, Variant> {
        if self.progress == 1 {
            return self.result(false, "already_solved", Dictionary::new());
        }
        if !near_sign {
            return self.result(false, "not_near", Dictionary::new());
        }
        let feedback = VvAnswerCheck::check_vector_sum(terms_to_array(&self.terms), answer);
        let accepted = feedback
            .get("accepted")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        if !accepted {
            let reason = Self::wrong_reason(feedback.clone());
            return self.result(false, &reason.to_string(), feedback);
        }
        self.progress = 1;
        self.result(true, "ok", feedback)
    }

    #[func]
    fn wrong_reason(feedback: Dictionary<Variant, Variant>) -> GString {
        let x_wrong = feedback
            .get("x")
            .and_then(|value| value.try_to::<GString>().ok())
            .map(|value| value.to_string() == STATUS_WRONG)
            .unwrap_or(false);
        let y_wrong = feedback
            .get("y")
            .and_then(|value| value.try_to::<GString>().ok())
            .map(|value| value.to_string() == STATUS_WRONG)
            .unwrap_or(false);
        if x_wrong && y_wrong {
            return "wrong_xy".into();
        }
        if x_wrong {
            return "wrong_x".into();
        }
        "wrong_y".into()
    }

    /// Data for the journal diagram: public terms and empty answer slots.
    /// The resultant is never part of the payload, solved or not.
    #[func]
    fn diagram(&self) -> Dictionary<Variant, Variant> {
        let mut arrows = Array::<Variant>::new();
        for (index, term) in self.terms.iter().enumerate() {
            let mut arrow: Dictionary<Variant, Variant> = Dictionary::new();
            arrow.insert("index", &(index as i64).to_variant());
            arrow.insert("x", &term.x.to_variant());
            arrow.insert("y", &term.y.to_variant());
            arrow.insert(
                "label",
                &GString::from(format!("({}, {})", term.x, term.y).as_str()).to_variant(),
            );
            arrows.push(&arrow.to_variant());
        }
        let mut slots = Array::<Variant>::new();
        slots.push(&"x".to_variant());
        slots.push(&"y".to_variant());
        let mut out = Dictionary::new();
        out.insert("kind", &"vector_sum".to_variant());
        out.insert("terms", &arrows.to_variant());
        out.insert("solved", &(self.progress == 1).to_variant());
        out.insert("slots", &slots.to_variant());
        out
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(PROGRESS_KEY, &self.progress.to_variant());
        out
    }

    /// Mirror the legacy stage-state parse: only the value 1 counts as solved.
    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> bool {
        if !data.contains_key(PROGRESS_KEY) {
            return false;
        }
        let value = data
            .get(PROGRESS_KEY)
            .map(|raw| {
                if let Ok(int_value) = raw.try_to::<i64>() {
                    return int_value;
                }
                if let Ok(float_value) = raw.try_to::<f64>() {
                    return float_value as i64;
                }
                if let Ok(text) = raw.try_to::<GString>() {
                    return text.to_string().trim().parse::<i64>().unwrap_or(0);
                }
                if let Ok(flag) = raw.try_to::<bool>() {
                    return i64::from(flag);
                }
                0
            })
            .unwrap_or(0);
        self.progress = if value == 1 { 1 } else { 0 };
        true
    }
}

impl VvVectorGate {
    fn result(
        &self,
        accepted: bool,
        reason: &str,
        feedback: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("accepted", &accepted.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("feedback", &feedback.to_variant());
        out.insert("progress", &self.progress.to_variant());
        out
    }
}
