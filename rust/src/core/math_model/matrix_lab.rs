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
}
