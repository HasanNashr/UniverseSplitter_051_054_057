use godot::prelude::*;

/// Layout math for the puzzle diagram.
///
/// The Control node stays in GDScript: it owns the exported tuning, the
/// CanvasItem draw calls and the label bookkeeping arrays. This helper holds
/// the pure geometry: span/unit, arrow heads, angle arc, chain walk, captions
/// and the label placement scoring.
///
/// COLORS, LETTERS and the background/axis colors stay in the GDScript file;
/// the letter list is mirrored here because the label text needs it.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVectorDiagram {
    base: Base<RefCounted>,
}

const LETTERS: [&str; 4] = ["A", "B", "C", "D"];

/// Godot `clampf` semantics: when min > max the min bound wins.
fn clamp_like_godot(value: f64, min: f64, max: f64) -> f64 {
    if value < min {
        min
    } else if value > max {
        max
    } else {
        value
    }
}

/// Godot `wrapf`: value wrapped into [min, max).
fn wrapf(value: f64, min: f64, max: f64) -> f64 {
    let range = max - min;
    if range <= 0.0 {
        return value;
    }
    value - range * ((value - min) / range).floor()
}

fn v2(x: impl Into<f64>, y: impl Into<f64>) -> Vector2 {
    Vector2::new(x.into() as f32, y.into() as f32)
}

/// Godot `Vector2.is_equal_approx` (CMP_EPSILON = 1e-5, per component).
fn vec2_equal_approx(a: Vector2, b: Vector2) -> bool {
    fn scalar_equal(a: f64, b: f64) -> bool {
        if a == b {
            return true;
        }
        let mut tolerance = 1e-5 * a.abs();
        if tolerance < 1e-5 {
            tolerance = 1e-5;
        }
        (a - b).abs() < tolerance
    }
    scalar_equal(a.x as f64, b.x as f64) && scalar_equal(a.y as f64, b.y as f64)
}

/// Area of the overlap of two rects (Godot Rect2.intersection().get_area()).
fn intersection_area(a: Rect2, b: Rect2) -> f64 {
    let ax = a.position.x as f64;
    let ay = a.position.y as f64;
    let aw = a.size.x as f64;
    let ah = a.size.y as f64;
    let bx = b.position.x as f64;
    let by = b.position.y as f64;
    let bw = b.size.x as f64;
    let bh = b.size.y as f64;
    let left = ax.max(bx);
    let top = ay.max(by);
    let right = (ax + aw).min(bx + bw);
    let bottom = (ay + ah).min(by + bh);
    if right <= left || bottom <= top {
        return 0.0;
    }
    (right - left) * (bottom - top)
}

fn vec2i(term: Variant) -> Vector2i {
    if let Ok(value) = term.try_to::<Vector2i>() {
        return value;
    }
    if let Ok(value) = term.try_to::<Vector2>() {
        return Vector2i::new(value.x.round() as i32, value.y.round() as i32);
    }
    Vector2i::new(0, 0)
}

#[godot_api]
impl VvVectorDiagram {
    /// Terms arrive as Vector2i from the legacy puzzles and as Vector2 from
    /// the authored Bab 4 resource; the grid only needs the rounded cell.
    #[func]
    fn term_cell(term: Variant) -> Vector2i {
        vec2i(term)
    }

    /// Half-span of the coordinate grid: the largest term component plus the
    /// configured padding, never below `min_reach`.
    #[func]
    fn span(
        terms: Array<Variant>,
        has_preview: bool,
        preview: Vector2i,
        min_reach: i64,
        span_padding: i64,
    ) -> i64 {
        let mut reach = min_reach;
        for term in terms.iter_shared() {
            let value = vec2i(term);
            reach = reach.max((value.x.abs().max(value.y.abs())) as i64);
        }
        if has_preview {
            reach = reach.max((preview.x.abs().max(preview.y.abs())) as i64);
        }
        reach + span_padding
    }

    /// Pixel size of one grid cell, or <= 1 when the widget is too small.
    #[func]
    fn unit(size: Vector2, pad: f64, span: i64) -> f64 {
        let denominator = (span * 2) as f64;
        let width = size.x as f64;
        let height = size.y as f64;
        ((width - pad * 2.0) / denominator).min((height - pad * 2.0) / denominator)
    }

    /// Triangle used for every arrow head.
    #[func]
    fn arrow_head(tip: Vector2, direction: Vector2, head: f64) -> PackedVector2Array {
        let side = direction.orthogonal();
        let head = head as f32;
        vec![
            tip,
            tip - direction * head + side * head * 0.45,
            tip - direction * head - side * head * 0.45,
        ]
        .into()
    }

    /// Best label position near an arrow tip, scored against the label rects
    /// already occupied this frame.
    #[func]
    fn label_position(
        anchor: Vector2,
        text_size: Vector2,
        widget_size: Vector2,
        occupied: Array<Variant>,
    ) -> Vector2 {
        let (ax, ay) = (anchor.x as f64, anchor.y as f64);
        let (tx, ty) = (text_size.x as f64, text_size.y as f64);
        let (wx, wy) = (widget_size.x as f64, widget_size.y as f64);
        let candidates = [
            (ax + 7.0, ay - 7.0),
            (ax + 7.0, ay + ty + 3.0),
            (ax - tx - 7.0, ay - 7.0),
            (ax - tx - 7.0, ay + ty + 3.0),
            (ax - tx * 0.5, ay - ty - 8.0),
            (ax - tx * 0.5, ay + ty + 8.0),
        ];
        let mut best = candidates[0];
        let mut best_cost = f64::INFINITY;
        for (index, candidate) in candidates.iter().enumerate() {
            let pos_x = clamp_like_godot(candidate.0, 2.0, (wx - tx - 2.0).max(2.0));
            let pos_y = clamp_like_godot(candidate.1, ty + 2.0, (wy - 2.0).max(ty + 2.0));
            let rect = Rect2::from_components(
                pos_x as f32,
                (pos_y - ty) as f32,
                tx as f32,
                ty as f32,
            );
            let mut cost = index as f64 * 0.5;
            for other in occupied.iter_shared() {
                if let Ok(other_rect) = other.try_to::<Rect2>() {
                    let padded = other_rect.grow(2.0);
                    if rect.intersects_exclude_borders(padded) {
                        cost += 10.0 + intersection_area(rect, padded);
                    }
                }
            }
            if cost < best_cost {
                best_cost = cost;
                best = (pos_x, pos_y);
            }
        }
        v2(best.0, best.1)
    }

    /// Harbor arc between the first two terms. `visible` is false when the
    /// pair has no meaningful angle (zero vector or below min_delta).
    #[func]
    fn angle(
        a: Vector2i,
        b: Vector2i,
        min_delta: f64,
        radius_max: f64,
        unit: f64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        if a == Vector2i::new(0, 0) || b == Vector2i::new(0, 0) {
            out.insert("visible", &false.to_variant());
            return out;
        }
        let start = v2(a.x as f64, -(a.y as f64)).angle() as f64;
        let finish = v2(b.x as f64, -(b.y as f64)).angle() as f64;
        let delta = wrapf(finish - start, -std::f64::consts::PI, std::f64::consts::PI);
        if delta.abs() < min_delta {
            out.insert("visible", &false.to_variant());
            return out;
        }
        let (from, to) = if delta < 0.0 {
            (start + delta, start)
        } else {
            (start, start + delta)
        };
        out.insert("visible", &true.to_variant());
        out.insert("from", &from.to_variant());
        out.insert("to", &to.to_variant());
        out.insert("radius", &radius_max.min(unit * 2.0).to_variant());
        out.insert("mid", &((from + to) * 0.5).to_variant());
        out.insert(
            "degrees",
            &(delta.abs().to_degrees().round() as i64).to_variant(),
        );
        out
    }

    /// Head-to-tail walk over every term; the shim draws each segment with
    /// COLORS[index % COLORS.size()] and the resultant back from the origin.
    #[func]
    fn chain(terms: Array<Variant>, center: Vector2, unit: f64) -> Dictionary<Variant, Variant> {
        let mut cursor = center;
        let mut segments = Array::<Variant>::new();
        for (index, term) in terms.iter_shared().enumerate() {
            let term = vec2i(term);
            let next = cursor + v2(term.x as f64, -(term.y as f64)) * unit as f32;
            if vec2_equal_approx(next, cursor) {
                continue;
            }
            let mut segment = Dictionary::<Variant, Variant>::new();
            segment.insert("from", &cursor.to_variant());
            segment.insert("to", &next.to_variant());
            segment.insert("index", &(index as i64).to_variant());
            segments.push(&segment.to_variant());
            cursor = next;
        }
        let visible = !vec2_equal_approx(cursor, center);
        let total = Vector2i::new(
            ((cursor.x - center.x) / unit as f32).round() as i32,
            (-(cursor.y - center.y) / unit as f32).round() as i32,
        );
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("segments", &segments.to_variant());
        out.insert("cursor", &cursor.to_variant());
        out.insert("visible", &visible.to_variant());
        out.insert("total", &total.to_variant());
        out
    }

    /// Top/bottom captions for the current puzzle kind.
    #[func]
    fn captions(problem_kind: GString) -> Dictionary<Variant, Variant> {
        let kind = problem_kind.to_string();
        let top = match kind.as_str() {
            "vector_gate" => "A + B + C = ?",
            "harbor" => "A . B = ?",
            "forest" => "Pilih dua arus",
            "basis" => "B = [a b]  ·  pilih 2 vektor",
            _ => "",
        };
        let bottom = if kind == "forest" {
            "putus-putus: jumlah pilihan"
        } else {
            "putus-putus: komponen X/Y"
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("top", &GString::from(top).to_variant());
        out.insert("bottom", &GString::from(bottom).to_variant());
        out
    }

    /// Label letter for a term, falling back to its number past D.
    #[func]
    fn letter(index: i64) -> GString {
        if index >= 0 && (index as usize) < LETTERS.len() {
            return GString::from(LETTERS[index as usize]);
        }
        GString::from((index + 1).to_string().as_str())
    }
}
