use godot::prelude::*;

use crate::core::math_model::answer_check::VvAnswerCheck;
use crate::core::math_model::math_rules::VvMathRules;

/// Pure state for the Pelabuhan Titik harbor chart (dot product).
///
/// Legacy contract (data/legacy/v1/quests.json -> harbor_chart):
/// - terms (3,-1) and (2,4); the accepted answer is their dot product
/// - chart: not in battle, not solved yet, near Kapten Perahu
/// - report: not in battle, not claimed yet, enemy 0 of map 7 cleared,
///   near Kapten Perahu; grants 30 coins once
///
/// The expected dot product is never returned: feedback is a status string.
///
/// MAP_INDEX and ENEMY_INDEX stay in the GDScript file; REWARD_COINS is
/// mirrored here as a private value because the Rust implementation needs it.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvHarborChart {
    base: Base<RefCounted>,
    terms: Vec<Vector2i>,
    chart: bool,
    report: bool,
    enemy_cleared: bool,
}

const REWARD_COINS: i64 = 30;

fn convert_terms(terms: &Array<Variant>) -> Vec<Vector2i> {
    terms
        .iter_shared()
        .map(|term| VvMathRules::to_vec2i(term))
        .collect()
}

fn terms_to_array(terms: &[Vector2i]) -> Array<Variant> {
    terms.iter().map(|term| term.to_variant()).collect()
}

/// GDScript `int(data.get(key, 0)) == 1`: ints first, then floats, then
/// numeric text, then bools; anything else yields 0.
fn flag_value(data: &Dictionary<Variant, Variant>, key: &str) -> bool {
    let value = data
        .get(key)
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
    value == 1
}

#[godot_api]
impl VvHarborChart {
    #[func]
    fn create(terms: Array<Variant>) -> Gd<Self> {
        let converted = convert_terms(&terms);
        Gd::from_init_fn(|base| Self {
            base,
            terms: converted,
            chart: false,
            report: false,
            enemy_cleared: false,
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
    fn chart_solved(&self) -> bool {
        self.chart
    }

    #[func]
    fn report_claimed(&self) -> bool {
        self.report
    }

    #[func]
    fn enemy_cleared(&self) -> bool {
        self.enemy_cleared
    }

    /// Set when enemy 0 of Pelabuhan Titik is defeated (cleared_enemies[7][0]).
    #[func]
    fn mark_enemy_cleared(&mut self) {
        self.enemy_cleared = true;
    }

    /// Submit the dot product. Returns {"accepted", "reason", "feedback",
    /// "progress"}; reason is "ok", "in_battle", "already_solved", "not_near",
    /// "invalid_terms" or "wrong".
    #[func]
    fn solve_chart(
        &mut self,
        answer: i64,
        near_captain: bool,
        in_battle: bool,
    ) -> Dictionary<Variant, Variant> {
        if in_battle {
            return self.chart_result(false, "in_battle", Dictionary::new());
        }
        if self.chart {
            return self.chart_result(false, "already_solved", Dictionary::new());
        }
        if !near_captain {
            return self.chart_result(false, "not_near", Dictionary::new());
        }
        if self.terms.len() != 2 {
            return self.chart_result(false, "invalid_terms", Dictionary::new());
        }
        let feedback = VvAnswerCheck::check_dot(self.terms[0], self.terms[1], answer);
        let accepted = feedback
            .get("accepted")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        if !accepted {
            return self.chart_result(false, "wrong", feedback);
        }
        self.chart = true;
        self.chart_result(true, "ok", feedback)
    }

    #[func]
    fn can_report(&self, near_captain: bool, in_battle: bool) -> bool {
        !in_battle && !self.report && self.enemy_cleared && near_captain
    }

    /// Hand the chart in to the captain. Returns {"accepted", "reason",
    /// "reward_coins", "progress"}; the 30 coins are only paid once.
    #[func]
    fn report(&mut self, near_captain: bool, in_battle: bool) -> Dictionary<Variant, Variant> {
        if in_battle {
            return self.report_result(false, "in_battle", 0);
        }
        if self.report {
            return self.report_result(false, "already_claimed", 0);
        }
        if !self.enemy_cleared {
            return self.report_result(false, "enemy_not_cleared", 0);
        }
        if !near_captain {
            return self.report_result(false, "not_near", 0);
        }
        self.report = true;
        self.report_result(true, "ok", REWARD_COINS)
    }

    /// Data for the chart diagram: the public terms and progress, never the
    /// answer.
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
        let mut out = Dictionary::new();
        out.insert("kind", &"dot_product".to_variant());
        out.insert("terms", &arrows.to_variant());
        out.insert("answer_slot", &"scalar".to_variant());
        out.insert("chart_solved", &self.chart.to_variant());
        out.insert("report_claimed", &self.report.to_variant());
        out
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("chart", &i64::from(self.chart).to_variant());
        out.insert("report", &i64::from(self.report).to_variant());
        out
    }

    /// Mirror the legacy stage-state parse: only the value 1 is true.
    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> bool {
        if !data.contains_key("chart") && !data.contains_key("report") {
            return false;
        }
        self.chart = flag_value(&data, "chart");
        self.report = flag_value(&data, "report");
        true
    }
}

impl VvHarborChart {
    fn chart_result(
        &self,
        accepted: bool,
        reason: &str,
        feedback: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("accepted", &accepted.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("feedback", &feedback.to_variant());
        out.insert("progress", &self.to_dict().to_variant());
        out
    }

    fn report_result(
        &self,
        accepted: bool,
        reason: &str,
        reward: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("accepted", &accepted.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("reward_coins", &reward.to_variant());
        out.insert("progress", &self.to_dict().to_variant());
        out
    }
}