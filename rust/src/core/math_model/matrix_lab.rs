use godot::prelude::*;

mod algorithms;

fn vector_from_array(values: &AnyArray) -> Option<Vec<f64>> {
    values
        .iter_shared()
        .map(|value| {
            let number = match value.get_type() {
                VariantType::INT => value.try_to::<i64>().ok()? as f64,
                VariantType::FLOAT => value.try_to::<f64>().ok()?,
                _ => return None,
            };
            number.is_finite().then_some(number)
        })
        .collect()
}

fn matrix_from_array(matrix: &Array<Variant>) -> Option<algorithms::Matrix> {
    matrix
        .iter_shared()
        .map(|row| vector_from_array(&row.try_to::<AnyArray>().ok()?))
        .collect()
}

fn vector_variant(values: &[f64]) -> Variant {
    let mut out = Array::<Variant>::new();
    for value in values {
        out.push(*value);
    }
    out.to_variant()
}

fn matrix_variant(result: Option<algorithms::Matrix>) -> Variant {
    let Some(matrix) = result else {
        return Variant::nil();
    };
    let mut out = Array::<Variant>::new();
    for row in &matrix {
        out.push(&vector_variant(row));
    }
    out.to_variant()
}

fn basis_variant(basis: &algorithms::Matrix) -> Variant {
    let mut out = Array::<Variant>::new();
    for vector in basis {
        out.push(&vector_variant(vector));
    }
    out.to_variant()
}

fn solution_variant(result: Option<algorithms::SplResult>) -> Variant {
    let Some(result) = result else {
        return Variant::nil();
    };
    let mut out: Dictionary<Variant, Variant> = Dictionary::new();
    out.insert("status", &Variant::from(GString::from(result.status)));
    out.insert("solution", &vector_variant(&result.solution));
    out.insert("basis", &basis_variant(&result.basis));
    out.to_variant()
}

fn homogeneous_variant(result: Option<algorithms::HomogeneousResult>) -> Variant {
    let Some(result) = result else {
        return Variant::nil();
    };
    let mut out: Dictionary<Variant, Variant> = Dictionary::new();
    out.insert("trivial", &result.trivial.to_variant());
    out.insert("basis", &basis_variant(&result.basis));
    out.to_variant()
}

fn finite_number(value: &Variant) -> Option<f64> {
    let number = match value.get_type() {
        VariantType::INT => value.try_to::<i64>().ok()? as f64,
        VariantType::FLOAT => value.try_to::<f64>().ok()?,
        _ => return None,
    };
    number.is_finite().then_some(number)
}

fn vec2_from_array(values: &Array<Variant>) -> Option<[f64; 2]> {
    if values.len() != 2 {
        return None;
    }
    let mut out = [0.0; 2];
    for (index, value) in values.iter_shared().enumerate() {
        out[index] = finite_number(&value)?;
    }
    Some(out)
}

fn vec3_from_array(values: &Array<Variant>) -> Option<algorithms::Vec3> {
    if values.len() != 3 {
        return None;
    }
    let mut out = [0.0; 3];
    for (index, value) in values.iter_shared().enumerate() {
        out[index] = finite_number(&value)?;
    }
    Some(out)
}

fn mat2_from_array(values: &Array<Variant>) -> Option<algorithms::Mat2> {
    let parsed = matrix_from_array(values)?;
    if parsed.len() != 2 || parsed[0].len() != 2 || parsed[1].len() != 2 {
        return None;
    }
    Some([
        [parsed[0][0], parsed[0][1]],
        [parsed[1][0], parsed[1][1]],
    ])
}

/// Membership rule descriptor shared with GDScript:
/// `{"kind": "linear", "coefficients": [a, b, c], "rhs": d}` for
/// `a x + b y + c z = d`, or `{"kind": "integer"}` for Z^3.
fn subspace_rule_from_dict(
    rule: &Dictionary<Variant, Variant>,
) -> Option<algorithms::SubspaceRule> {
    let kind = rule.get("kind")?.try_to::<GString>().ok()?.to_string();
    match kind.as_str() {
        "linear" => {
            let raw_coefficients = rule.get("coefficients")?;
            let coefficients_array = raw_coefficients.try_to::<Array<Variant>>().ok()?;
            let coefficients = vec3_from_array(&coefficients_array)?;
            let rhs = match rule.get("rhs") {
                Some(value) => finite_number(&value)?,
                None => 0.0,
            };
            Some(algorithms::SubspaceRule::Linear { coefficients, rhs })
        }
        "integer" => Some(algorithms::SubspaceRule::IntegerLattice),
        _ => None,
    }
}

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvMatrixLab {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvMatrixLab {
    #[func]
    fn multiply(a: Array<Variant>, b: Array<Variant>) -> Variant {
        let (Some(a), Some(b)) = (matrix_from_array(&a), matrix_from_array(&b)) else {
            return Variant::nil();
        };
        matrix_variant(algorithms::multiply(&a, &b))
    }

    #[func]
    fn det_obe(a: Array<Variant>) -> Variant {
        matrix_from_array(&a)
            .and_then(|matrix| algorithms::det_obe(&matrix))
            .map_or_else(Variant::nil, |value| value.to_variant())
    }

    #[func]
    fn inverse_gauss_jordan(a: Array<Variant>) -> Variant {
        matrix_variant(
            matrix_from_array(&a).and_then(|matrix| algorithms::inverse_gauss_jordan(&matrix)),
        )
    }

    #[func]
    fn apply_linear_transform(
        col0: Array<Variant>,
        col1: Array<Variant>,
        v: Array<Variant>,
    ) -> Variant {
        let (Some(col0), Some(col1), Some(v)) = (
            vector_from_array(&col0),
            vector_from_array(&col1),
            vector_from_array(&v),
        ) else {
            return Variant::nil();
        };
        algorithms::apply_linear_transform(&col0, &col1, &v)
            .map_or_else(Variant::nil, |result| vector_variant(&result))
    }

    #[func]
    fn apply_matrix_operator(a: Array<Variant>, m: Array<Variant>, b: Array<Variant>) -> Variant {
        let (Some(a), Some(m), Some(b)) = (
            matrix_from_array(&a),
            matrix_from_array(&m),
            matrix_from_array(&b),
        ) else {
            return Variant::nil();
        };
        matrix_variant(algorithms::apply_matrix_operator(&a, &m, &b))
    }

    #[func]
    fn solve_spl_non_homogen(augmented: Array<Variant>) -> Variant {
        solution_variant(
            matrix_from_array(&augmented).and_then(|matrix| algorithms::solve_spl_non_homogen(&matrix)),
        )
    }

    #[func]
    fn solve_spl_homogen(a: Array<Variant>) -> Variant {
        homogeneous_variant(
            matrix_from_array(&a).and_then(|matrix| algorithms::solve_spl_homogen(&matrix)),
        )
    }

    #[func]
    fn cross_product_3d(a: Array<Variant>, b: Array<Variant>) -> Variant {
        let (Some(a), Some(b)) = (vector_from_array(&a), vector_from_array(&b)) else {
            return Variant::nil();
        };
        algorithms::cross_product_3d(&a, &b)
            .map_or_else(Variant::nil, |result| vector_variant(&result))
    }

    #[func]
    fn transpose(a: Array<Variant>) -> Variant {
        matrix_variant(matrix_from_array(&a).and_then(|matrix| algorithms::transpose(&matrix)))
    }

    #[func]
    fn rank_and_nullity(a: Array<Variant>) -> Variant {
        let Some((rank, nullity)) =
            matrix_from_array(&a).and_then(|matrix| algorithms::rank_and_nullity(&matrix))
        else {
            return Variant::nil();
        };
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("rank", &Variant::from(rank as i64));
        out.insert("nullity", &Variant::from(nullity as i64));
        out.to_variant()
    }

    #[func]
    fn is_subspace_under_samples(
        rule: Dictionary<Variant, Variant>,
        samples: Array<Variant>,
        scalars: Array<Variant>,
    ) -> bool {
        let Some(rule) = subspace_rule_from_dict(&rule) else {
            return false;
        };
        let mut parsed_samples: Vec<algorithms::Vec3> = Vec::new();
        for sample in samples.iter_shared() {
            let Ok(values) = sample.try_to::<Array<Variant>>() else {
                return false;
            };
            let Some(vector) = vec3_from_array(&values) else {
                return false;
            };
            parsed_samples.push(vector);
        }
        let mut parsed_scalars: Vec<f64> = Vec::new();
        for scalar in scalars.iter_shared() {
            let Some(value) = (match scalar.get_type() {
                VariantType::INT => scalar.try_to::<i64>().ok().map(|v| v as f64),
                VariantType::FLOAT => scalar.try_to::<f64>().ok(),
                _ => None,
            }) else {
                return false;
            };
            parsed_scalars.push(value);
        }
        algorithms::is_subspace_under_samples(
            |vector| rule.contains(vector),
            &parsed_samples,
            &parsed_scalars,
        )
    }

    #[func]
    fn gram_schmidt_3d(
        v1: Array<Variant>,
        v2: Array<Variant>,
        v3: Array<Variant>,
    ) -> Variant {
        let (Some(v1), Some(v2), Some(v3)) = (
            vec3_from_array(&v1),
            vec3_from_array(&v2),
            vec3_from_array(&v3),
        ) else {
            return Variant::nil();
        };
        let Some(basis) = algorithms::gram_schmidt_3d(v1, v2, v3) else {
            return Variant::nil();
        };
        let mut out = Array::<Variant>::new();
        for vector in &basis {
            out.push(&vector_variant(vector));
        }
        out.to_variant()
    }

    #[func]
    fn eigenvalues_2x2(a: Array<Variant>) -> Variant {
        let Some(matrix) = mat2_from_array(&a) else {
            return Variant::nil();
        };
        match algorithms::eigenvalues_2x2(matrix) {
            Some((small, large)) => vector_variant(&[small, large]),
            None => Variant::nil(),
        }
    }

    #[func]
    fn eigenspace_basis_2x2(a: Array<Variant>, lambda: f64) -> Variant {
        let Some(matrix) = mat2_from_array(&a) else {
            return Variant::nil();
        };
        match algorithms::eigenspace_basis_2x2(matrix, lambda) {
            Some(vector) => vector_variant(&vector),
            None => Variant::nil(),
        }
    }

    #[func]
    fn verify_eigenvector(
        a: Array<Variant>,
        lambda: f64,
        v: Array<Variant>,
        tol: f64,
    ) -> bool {
        let (Some(matrix), Some(vector)) = (mat2_from_array(&a), vec2_from_array(&v)) else {
            return false;
        };
        algorithms::verify_eigenvector(matrix, lambda, vector, tol)
    }
}
