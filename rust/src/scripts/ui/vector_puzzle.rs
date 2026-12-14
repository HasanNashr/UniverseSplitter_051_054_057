use godot::prelude::*;

/// Text and layout decisions for the modal puzzle panel.
///
/// The Control node stays in GDScript: it builds the widgets, talks to the
/// StoryDirector controller and plays audio. This helper holds the pure
/// parts: instruction/readout wording, the responsive layout numbers, answer
/// parsing and the small formatting rules.
///
/// TITLES, OPERATIONS and the exported tuning stay in the GDScript file; the
/// tuning values are passed in as arguments.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVectorPuzzle {
    base: Base<RefCounted>,
}

const LETTERS: [&str; 4] = ["A", "B", "C", "D"];

/// Godot `is_equal_approx` with CMP_EPSILON = 1e-5.
fn is_equal_approx(a: f64, b: f64) -> bool {
    if a == b {
        return true;
    }
    let mut tolerance = 1e-5 * a.abs();
    if tolerance < 1e-5 {
        tolerance = 1e-5;
    }
    (a - b).abs() < tolerance
}

/// Parse one integer field: blank or non-numeric text is rejected.
fn parse_int(text: &GString) -> Dictionary<Variant, Variant> {
    let trimmed = text.to_string();
    let trimmed = trimmed.trim();
    let valid = is_valid_int(trimmed);
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("valid", &valid.to_variant());
    out.insert(
        "value",
        &(if valid {
            trimmed.parse::<i64>().unwrap_or(0)
        } else {
            0
        })
        .to_variant(),
    );
    out
}

/// Mirror of String.is_valid_int(): optional sign then at least one digit.
fn is_valid_int(text: &str) -> bool {
    let mut chars = text.chars();
    let first = match chars.next() {
        Some(c) => c,
        None => return false,
    };
    let rest = chars.as_str();
    if first == '+' || first == '-' {
        return !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit());
    }
    if first.is_ascii_digit() {
        return rest.chars().all(|c| c.is_ascii_digit());
    }
    false
}

fn parse_int_value(text: &GString) -> i64 {
    let parsed = parse_int(text);
    parsed
        .get("value")
        .and_then(|value| value.try_to::<i64>().ok())
        .unwrap_or(0)
}

fn format_number(value: f64) -> String {
    let rounded = value.round();
    if is_equal_approx(value, rounded) {
        return format!("{}", rounded as i64);
    }
    format!("{:.2}", value)
}

fn letter_name(index: i64) -> String {
    if index >= 0 && (index as usize) < LETTERS.len() {
        return LETTERS[index as usize].to_string();
    }
    (index + 1).to_string()
}

fn tone_entry(text: String, tone: &str) -> Dictionary<Variant, Variant> {
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("text", &GString::from(text.as_str()).to_variant());
    out.insert("tone", &GString::from(tone).to_variant());
    out
}

#[godot_api]
impl VvVectorPuzzle {
    /// Prompt shown under the heading.
    #[func]
    fn instruction(kind: GString) -> GString {
        match kind.to_string().as_str() {
            "vector_gate" => GString::from(
                "Jumlahkan tiga arah arus. Hitung perpindahan mendatar (X) dan tegak (Y) secara terpisah.",
            ),
            "harbor" => GString::from(
                "Kalikan komponen X dengan X, dan Y dengan Y. Jumlahkan kedua hasilnya.",
            ),
            "basis" => GString::from(
                "Pilih dua vektor yang membentuk basis (determinan bukan nol), lalu tulis koordinat target t pada basis itu: B c = t.",
            ),
            _ => GString::from(
                "Pilih tepat dua arus untuk mengarahkan aliran. Coba lagi gratis bila belum cocok.",
            ),
        }
    }

    /// Primary action label.
    #[func]
    fn submit_text(kind: GString) -> GString {
        if kind.to_string() == "forest" {
            return "Coba arus".into();
        }
        "Kirim jawaban".into()
    }

    /// Responsive panel layout. Returns `valid = false` when the panel would
    /// be smaller than the configured minimum.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn layout(
        size: Vector2,
        panel_margin: f64,
        panel_max_width: f64,
        panel_max_height: f64,
        panel_max_height_narrow: f64,
        panel_narrow_width: f64,
        panel_min_size: f64,
        form_vertical_width: f64,
        short_height: f64,
        diagram_min_width: f64,
        diagram_min_height: f64,
        diagram_short_height: f64,
        diagram_vertical_height: f64,
    ) -> Dictionary<Variant, Variant> {
        let size_x = size.x as f64;
        let size_y = size.y as f64;
        let w = (size_x - panel_margin).min(panel_max_width);
        let mut h = (size_y - panel_margin).min(panel_max_height_narrow);
        if size_x >= panel_narrow_width {
            h = (size_y - panel_margin).min(panel_max_height);
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        if w < panel_min_size || h < panel_min_size {
            out.insert("valid", &false.to_variant());
            return out;
        }
        let vertical = w < form_vertical_width;
        let short = h < short_height;
        out.insert("valid", &true.to_variant());
        out.insert("w", &w.to_variant());
        out.insert("h", &h.to_variant());
        out.insert("vertical", &vertical.to_variant());
        out.insert("short", &short.to_variant());
        out.insert("legend_vertical", &(!short).to_variant());
        out.insert(
            "fields_vertical",
            &(vertical || !short).to_variant(),
        );
        out.insert("content_sep", &(if short { 5 } else { 10 }).to_variant());
        out.insert(
            "heading_font",
            &(if short { 21 } else { 25 }).to_variant(),
        );
        out.insert(
            "instruction_font",
            &(if short { 13 } else { 14 }).to_variant(),
        );
        out.insert(
            "feedback_height",
            &(if short { 28.0 } else { 44.0 }).to_variant(),
        );
        let diagram_height = if short {
            diagram_short_height
        } else if vertical {
            diagram_vertical_height
        } else {
            diagram_min_height
        };
        out.insert("diagram_height", &diagram_height.to_variant());
        out.insert(
            "diagram_width",
            &(if vertical { 0.0 } else { diagram_min_width }).to_variant(),
        );
        out.insert(
            "readout_font",
            &(if short { 12 } else { 13 }).to_variant(),
        );
        out.insert(
            "legend_font",
            &(if short { 13 } else { 16 }).to_variant(),
        );
        out
    }

    /// Parse the answer fields. The caller guards missing LineEdits first.
    #[func]
    fn parse_answer(kind: GString, text_x: GString, text_y: GString) -> Dictionary<Variant, Variant> {
        let kind = kind.to_string();
        let mut out = Dictionary::<Variant, Variant>::new();
        if kind == "vector_gate" || kind == "basis" {
            let px = parse_int(&text_x);
            let py = parse_int(&text_y);
            let x_valid = px
                .get("valid")
                .and_then(|value| value.try_to::<bool>().ok())
                .unwrap_or(false);
            let y_valid = py
                .get("valid")
                .and_then(|value| value.try_to::<bool>().ok())
                .unwrap_or(false);
            let x = px
                .get("value")
                .and_then(|value| value.try_to::<i64>().ok())
                .unwrap_or(0);
            let y = py
                .get("value")
                .and_then(|value| value.try_to::<i64>().ok())
                .unwrap_or(0);
            out.insert("valid", &(x_valid && y_valid).to_variant());
            out.insert("value", &Vector2i::new(x as i32, y as i32).to_variant());
            return out;
        }
        let px = parse_int(&text_x);
        let valid = px
            .get("valid")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        out.insert("valid", &valid.to_variant());
        out.insert(
            "value",
            &Vector2i::new(parse_int_value(&text_x) as i32, 0).to_variant(),
        );
        out
    }

    /// Coaching word after a submission (never the expected number).
    #[func]
    fn direction_word(value: i64, expected: i64) -> GString {
        if value < expected {
            return "coba angka yang lebih besar".into();
        }
        if value > expected {
            return "coba angka yang lebih kecil".into();
        }
        "periksa tanda + / -".into()
    }

    /// Integer when whole, otherwise two decimals (basis vectors may be
    /// authored as fractions).
    #[func]
    fn number(value: f64) -> GString {
        GString::from(format_number(value).as_str())
    }

    /// Term letter, falling back to the term number past D.
    #[func]
    fn letter(index: i64) -> GString {
        GString::from(letter_name(index).as_str())
    }

    /// Readout line for the forest puzzle given the selected indices.
    #[func]
    fn forest_readout(active: Array<Variant>, terms: Array<Variant>) -> Dictionary<Variant, Variant> {
        let count = active.len();
        if count == 2 {
            let first = variant_to_int(active.get(0).unwrap_or_default());
            let second = variant_to_int(active.get(1).unwrap_or_default());
            let mut total = Vector2i::new(0, 0);
            for index in [first, second] {
                if let Some(term) = terms.get(index as usize) {
                    total += term.try_to::<Vector2i>().unwrap_or(Vector2i::new(0, 0));
                }
            }
            return tone_entry(
                format!(
                    "Pilihan {} + {} = ({}, {})",
                    letter_name(first),
                    letter_name(second),
                    total.x,
                    total.y
                ),
                "ivory",
            );
        }
        if count == 1 {
            let first = variant_to_int(active.get(0).unwrap_or_default());
            return tone_entry(
                format!(
                    "Pilihan {}. Pilih satu arus lagi untuk melihat jumlahnya.",
                    letter_name(first)
                ),
                "muted",
            );
        }
        tone_entry("Pilih dua arus untuk melihat jumlah X dan Y.".to_string(), "muted")
    }

    /// Readout line for the basis puzzle given the pair status.
    #[func]
    fn basis_readout(reason: GString, determinant: f64) -> Dictionary<Variant, Variant> {
        match reason.to_string().as_str() {
            "basis" => tone_entry(
                format!(
                    "det(B) = {}  ->  kedua kolom membentuk basis.",
                    format_number(determinant)
                ),
                "teal",
            ),
            "dependent" => tone_entry(
                "det(B) = 0  ->  kolom sejajar, pasangan ini bukan basis.".to_string(),
                "gold",
            ),
            _ => tone_entry(
                "Pilih dua dari empat vektor A-D. Pasangan independent membentuk basis."
                    .to_string(),
                "muted",
            ),
        }
    }

    /// Readout line for the typed form values.
    #[func]
    fn input_readout(
        kind: GString,
        valid: bool,
        value: Vector2i,
    ) -> Dictionary<Variant, Variant> {
        if !valid {
            let what = if kind.to_string() == "vector_gate" {
                "X dan Y"
            } else {
                "hasil titik"
            };
            return tone_entry(
                format!("Baca input: isi {} (bilangan bulat).", what),
                "muted",
            );
        }
        if kind.to_string() == "vector_gate" {
            return tone_entry(
                format!(
                    "Baca input: X = {}   Y = {}   ->   ({}, {})",
                    value.x, value.y, value.x, value.y
                ),
                "ivory",
            );
        }
        tone_entry(format!("Baca input: hasil titik = {}", value.x), "ivory")
    }
}

fn variant_to_int(value: Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}
