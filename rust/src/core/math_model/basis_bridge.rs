use godot::prelude::*;

use crate::core::math_model::basis_bridge_data::VvBasisBridgeData;

/// Pure state for the Bab 4 basis bridge puzzle (Jembatan Vektor).
///
/// The player picks two candidate vectors (the columns of B = [a b]); a
/// parallel pair is rejected with |det| ~ 0, an independent pair forms a
/// basis. Then the player types the coordinates c of the target t and
/// B c = t is solved with Cramer's rule. Nothing here touches the scene
/// tree, the clock or IO, so the same rules run headless in tests and in
/// the live game.
///
/// The authored vectors/tolerances arrive through `create`/`set_data` from
/// the GDScript BasisBridgeData resource; the candidate letters come from
/// VvBasisBridgeData::letters.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBasisBridge {
    base: Base<RefCounted>,
    vectors: Vec<Vector2>,
    target: Vector2,
    epsilon: f64,
    coordinate_tolerance: f64,
    pair: Vec<i64>,
    open: bool,
}

fn convert_vectors(values: &Array<Variant>) -> Vec<Vector2> {
    let mut out = Vec::new();
    for index in 0..values.len() {
        out.push(
            values
                .get(index)
                .and_then(|item| item.try_to::<Vector2>().ok())
                .unwrap_or(Vector2::ZERO),
        );
    }
    out
}

fn pair_to_array(pair: &[i64]) -> Array<Variant> {
    pair.iter().map(|index| index.to_variant()).collect()
}

/// One candidate letter (index 0 = A ... 3 = D), or "" when the index is out
/// of range.
fn letter_text(letters: &Array<Variant>, index: i64) -> String {
    letters
        .get(index as usize)
        .and_then(|value| value.try_to::<GString>().ok())
        .map(|value| value.to_string())
        .unwrap_or_default()
}

/// GDScript `int(value)`: ints first, then floats, then numeric text, then
/// bools; anything else yields 0.
fn variant_to_int(raw: &Variant) -> i64 {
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
}

fn int_at(source: &Dictionary<Variant, Variant>, key: &str) -> i64 {
    source.get(key).map(|raw| variant_to_int(&raw)).unwrap_or(0)
}

/// Mirror of the GDScript from_dict pair rebuild: bounds-checked, de-duped and
/// tolerant of typed int arrays (story_director feeds Array[int] back in).
fn collect_pair_indices(
    source: &Dictionary<Variant, Variant>,
    vector_count: usize,
) -> Vec<i64> {
    let mut indices: Vec<i64> = Vec::new();
    let Some(raw) = source.get("basis_pair") else {
        return indices;
    };
    if let Ok(array) = raw.try_to::<Array<Variant>>() {
        for index in 0..array.len() {
            if let Some(element) = array.get(index) {
                push_pair_index(&mut indices, variant_to_int(&element), vector_count);
            }
        }
    } else if let Ok(array) = raw.try_to::<Array<i64>>() {
        for index in 0..array.len() {
            if let Some(element) = array.get(index) {
                push_pair_index(&mut indices, element, vector_count);
            }
        }
    }
    indices
}

fn push_pair_index(indices: &mut Vec<i64>, index: i64, vector_count: usize) {
    if index >= 0 && (index as usize) < vector_count && !indices.contains(&index) {
        indices.push(index);
    }
}

#[godot_api]
impl VvBasisBridge {
    /// Build the puzzle from the authored data; the pair starts empty and the
    /// bridge starts closed.
    #[func]
    fn create(
        vectors: Array<Variant>,
        target: Vector2,
        epsilon: f64,
        coordinate_tolerance: f64,
    ) -> Gd<Self> {
        let converted = convert_vectors(&vectors);
        Gd::from_init_fn(|base| Self {
            base,
            vectors: converted,
            target,
            epsilon,
            coordinate_tolerance,
            pair: Vec::new(),
            open: false,
        })
    }

    /// Replace the authored data; the current pair and open state are kept.
    #[func]
    fn set_data(
        &mut self,
        vectors: Array<Variant>,
        target: Vector2,
        epsilon: f64,
        coordinate_tolerance: f64,
    ) {
        self.vectors = convert_vectors(&vectors);
        self.target = target;
        self.epsilon = epsilon;
        self.coordinate_tolerance = coordinate_tolerance;
    }

    /// Determinant of the 2x2 matrix whose columns are a and b.
    #[func]
    fn determinant(a: Vector2, b: Vector2) -> f64 {
        (a.x as f64) * (b.y as f64) - (a.y as f64) * (b.x as f64)
    }

    /// True when the two vectors are linearly independent, i.e. they span R^2.
    #[func]
    fn spans_plane(a: Vector2, b: Vector2, epsilon: f64) -> bool {
        Self::determinant(a, b).abs() > epsilon
    }

    /// Coordinates of t in the ordered basis B = [a b]; null when the columns
    /// are dependent (no unique solution). Cramer's rule:
    /// c1 = det(t, b) / det(a, b), c2 = det(a, t) / det(a, b).
    ///
    /// gdext 0.5.6 cannot expose `Option<Vector2>` (only object types are
    /// nullable), so the boundary returns Variant; the Rust helper keeps the
    /// Option contract.
    #[func]
    fn coordinates_in_basis(a: Vector2, b: Vector2, t: Vector2, epsilon: f64) -> Variant {
        match Self::_coordinates_in_basis(a, b, t, epsilon) {
            Some(value) => value.to_variant(),
            None => Variant::nil(),
        }
    }

    /// The candidate at index; Vector2.ZERO when out of range.
    #[func]
    fn vector(&self, index: i64) -> Vector2 {
        if index < 0 || (index as usize) >= self.vectors.len() {
            return Vector2::ZERO;
        }
        self.vectors[index as usize]
    }

    #[func]
    fn target(&self) -> Vector2 {
        self.target
    }

    #[func]
    fn pair_indices(&self) -> Array<Variant> {
        pair_to_array(&self.pair)
    }

    /// "C D"-style label of the selected pair; "" when no pair is selected.
    #[func]
    fn pair_letters(&self) -> GString {
        if self.pair.len() != 2 {
            return "".into();
        }
        let letters = VvBasisBridgeData::letters();
        let first = letter_text(&letters, self.pair[0]);
        let second = letter_text(&letters, self.pair[1]);
        GString::from(format!("{} {}", first, second).as_str())
    }

    #[func]
    fn is_open(&self) -> bool {
        self.open
    }

    /// Determinant of the currently selected pair (0 when no pair is selected).
    #[func]
    fn pair_determinant(&self) -> f64 {
        if self.pair.len() != 2 {
            return 0.0;
        }
        Self::determinant(self.vector(self.pair[0]), self.vector(self.pair[1]))
    }

    /// Pick columns for B = [first second]. Returns
    /// {"accepted", "reason", "span", "determinant", "pair"}; the pair stays
    /// selected even when the columns turn out to be dependent.
    #[func]
    fn select_pair(&mut self, first: i64, second: i64) -> Dictionary<Variant, Variant> {
        if self.open {
            return self.result(false, "already_open", 0.0);
        }
        if first < 0
            || second < 0
            || (first as usize) >= self.vectors.len()
            || (second as usize) >= self.vectors.len()
        {
            return self.result(false, "invalid", 0.0);
        }
        if first == second {
            return self.result(false, "same_vector", 0.0);
        }
        self.pair = vec![first, second];
        let det = Self::determinant(
            self.vectors[first as usize],
            self.vectors[second as usize],
        );
        if det.abs() <= self.epsilon {
            return self.result(false, "dependent", det);
        }
        self.result(true, "ok", det)
    }

    /// Drop the current column selection (the player deselected a vector).
    #[func]
    fn clear_pair(&mut self) {
        if !self.open {
            self.pair.clear();
        }
    }

    /// Submit the typed coordinates c for the selected basis. Returns
    /// {"accepted", "reason", "feedback", "open"}; a dependent basis clears
    /// the pair.
    #[func]
    fn submit_coordinates(
        &mut self,
        coordinates: Vector2,
        near_board: bool,
    ) -> Dictionary<Variant, Variant> {
        if self.open {
            return self.submit_result(false, "already_open", Dictionary::new());
        }
        if !near_board {
            return self.submit_result(false, "not_near", Dictionary::new());
        }
        if self.pair.len() != 2 {
            return self.submit_result(false, "no_pair", Dictionary::new());
        }
        let Some(expected) = Self::_coordinates_in_basis(
            self.vector(self.pair[0]),
            self.vector(self.pair[1]),
            self.target,
            self.epsilon,
        ) else {
            self.pair.clear();
            return self.submit_result(false, "dependent_basis", Dictionary::new());
        };
        let first_ok = ((coordinates.x - expected.x).abs() as f64) <= self.coordinate_tolerance;
        let second_ok = ((coordinates.y - expected.y).abs() as f64) <= self.coordinate_tolerance;
        let first_text = if first_ok { "correct" } else { "wrong" };
        let second_text = if second_ok { "correct" } else { "wrong" };
        let mut feedback: Dictionary<Variant, Variant> = Dictionary::new();
        feedback.insert("first", &first_text.to_variant());
        feedback.insert("second", &second_text.to_variant());
        if first_ok && second_ok {
            self.open = true;
            return self.submit_result(true, "ok", feedback);
        }
        if !first_ok && !second_ok {
            return self.submit_result(false, "wrong_both", feedback);
        }
        if !first_ok {
            return self.submit_result(false, "wrong_first", feedback);
        }
        self.submit_result(false, "wrong_second", feedback)
    }

    /// Show the pair's determinant status in the panel without leaking the
    /// answer. reason: "none", "dependent", "basis".
    #[func]
    fn pair_status(&self) -> Dictionary<Variant, Variant> {
        if self.pair.len() != 2 {
            let mut out = Dictionary::new();
            out.insert("reason", &"none".to_variant());
            out.insert("determinant", &0.0.to_variant());
            out.insert("span", &false.to_variant());
            return out;
        }
        let det = self.pair_determinant();
        let span = det.abs() > self.epsilon;
        let reason = if span { "basis" } else { "dependent" };
        let mut out = Dictionary::new();
        out.insert("reason", &reason.to_variant());
        out.insert("determinant", &det.to_variant());
        out.insert("span", &span.to_variant());
        out
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let open_value = if self.open { 1 } else { 0 };
        let mut out = Dictionary::new();
        out.insert("basis_open", &open_value.to_variant());
        out.insert("basis_pair", &pair_to_array(&self.pair).to_variant());
        out
    }

    /// Restore from a save dict; a solved bridge clears the pair and an
    /// incomplete one drops it.
    #[func]
    fn from_dict(&mut self, source: Dictionary<Variant, Variant>) -> bool {
        if source.is_empty() {
            return false;
        }
        self.open = int_at(&source, "basis_open") == 1;
        let vector_count = self.vectors.len();
        self.pair = collect_pair_indices(&source, vector_count);
        if self.pair.len() != 2 {
            self.pair.clear();
        }
        if self.open {
            self.pair.clear();
        }
        true
    }

    /// Payload for the journal diagram: letters, vectors, selection and target.
    #[func]
    fn diagram(&self) -> Dictionary<Variant, Variant> {
        let letters = VvBasisBridgeData::letters();
        let mut rows = Array::<Variant>::new();
        for (index, vector) in self.vectors.iter().enumerate() {
            let mut row: Dictionary<Variant, Variant> = Dictionary::new();
            row.insert("index", &(index as i64).to_variant());
            row.insert(
                "letter",
                &GString::from(letter_text(&letters, index as i64).as_str()).to_variant(),
            );
            row.insert("x", &(vector.x as f64).to_variant());
            row.insert("y", &(vector.y as f64).to_variant());
            row.insert(
                "selected",
                &self.pair.contains(&(index as i64)).to_variant(),
            );
            rows.push(&row.to_variant());
        }
        let mut goal = Dictionary::<Variant, Variant>::new();
        goal.insert("x", &(self.target.x as f64).to_variant());
        goal.insert("y", &(self.target.y as f64).to_variant());
        let mut out = Dictionary::new();
        out.insert("kind", &"basis_bridge".to_variant());
        out.insert("vectors", &rows.to_variant());
        out.insert("goal", &goal.to_variant());
        out.insert("pair", &self.pair_letters().to_variant());
        out.insert("solved", &self.open.to_variant());
        out
    }
}

impl VvBasisBridge {
    /// Coordinates of t in B = [a b], or None for dependent columns.
    fn _coordinates_in_basis(a: Vector2, b: Vector2, t: Vector2, epsilon: f64) -> Option<Vector2> {
        let det = Self::determinant(a, b);
        if det.abs() <= epsilon {
            return None;
        }
        let c1 = Self::determinant(t, b) / det;
        let c2 = Self::determinant(a, t) / det;
        Some(Vector2::new(c1 as f32, c2 as f32))
    }

    fn result(&self, accepted: bool, reason: &str, det: f64) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("accepted", &accepted.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("span", &(det.abs() > self.epsilon).to_variant());
        out.insert("determinant", &det.to_variant());
        out.insert("pair", &pair_to_array(&self.pair).to_variant());
        out
    }

    fn submit_result(
        &self,
        accepted: bool,
        reason: &str,
        feedback: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("accepted", &accepted.to_variant());
        out.insert("reason", &GString::from(reason).to_variant());
        out.insert("feedback", &feedback.to_variant());
        out.insert("open", &self.open.to_variant());
        out
    }
}