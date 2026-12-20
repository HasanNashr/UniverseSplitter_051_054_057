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
}
