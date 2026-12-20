pub const EPS: f64 = 1e-6;
pub type Matrix = Vec<Vec<f64>>;

fn shape(matrix: &[Vec<f64>]) -> Option<(usize, usize)> {
    let cols = matrix.first()?.len();
    if cols == 0
        || matrix
            .iter()
            .any(|row| row.len() != cols || row.iter().any(|x| !x.is_finite()))
    {
        return None;
    }
    Some((matrix.len(), cols))
}

pub fn multiply(a: &[Vec<f64>], b: &[Vec<f64>]) -> Option<Matrix> {
    let (rows, inner) = shape(a)?;
    let (b_rows, cols) = shape(b)?;
    if inner != b_rows {
        return None;
    }
    let result: Matrix = (0..rows)
        .map(|i| {
            (0..cols)
                .map(|j| (0..inner).map(|k| a[i][k] * b[k][j]).sum())
                .collect()
        })
        .collect();
    shape(&result)?;
    Some(result)
}

fn pivot_row(matrix: &[Vec<f64>], column: usize) -> usize {
    (column + 1..matrix.len()).fold(column, |best, candidate| {
        if matrix[candidate][column].abs() > matrix[best][column].abs() {
            candidate
        } else {
            best
        }
    })
}

/// Determinant by elementary row operations and partial pivoting.
pub fn det_obe(a: &[Vec<f64>]) -> Option<f64> {
    let (n, cols) = shape(a)?;
    if n != cols {
        return None;
    }
    let mut work = a.to_vec();
    let mut determinant = 1.0;
    for column in 0..n {
        let pivot = pivot_row(&work, column);
        if work[pivot][column].abs() <= EPS {
            return Some(0.0);
        }
        if pivot != column {
            work.swap(pivot, column);
            determinant = -determinant;
        }
        let diagonal = work[column][column];
        determinant *= diagonal;
        for row in column + 1..n {
            let factor = work[row][column] / diagonal;
            for j in column + 1..n {
                work[row][j] -= factor * work[column][j];
            }
            work[row][column] = 0.0;
        }
        shape(&work)?;
    }
    determinant.is_finite().then_some(determinant)
}

/// Gauss-Jordan reduction of the augmented matrix [A | I].
pub fn inverse_gauss_jordan(a: &[Vec<f64>]) -> Option<Matrix> {
    let (n, cols) = shape(a)?;
    if n != cols {
        return None;
    }
    let mut work = a.to_vec();
    for (i, row) in work.iter_mut().enumerate() {
        row.extend((0..n).map(|j| if i == j { 1.0 } else { 0.0 }));
    }
    for column in 0..n {
        let pivot = pivot_row(&work, column);
        if work[pivot][column].abs() <= EPS {
            return None;
        }
        work.swap(column, pivot);
        let diagonal = work[column][column];
        for entry in &mut work[column] {
            *entry /= diagonal;
        }
        for row in 0..n {
            if row == column {
                continue;
            }
            let factor = work[row][column];
            for j in 0..2 * n {
                work[row][j] -= factor * work[column][j];
            }
        }
        shape(&work)?;
    }
    Some(work.into_iter().map(|row| row[n..].to_vec()).collect())
}

/// T(v) = col0 * v[0] + col1 * v[1]. A is supplied by columns.
pub fn apply_linear_transform(col0: &[f64], col1: &[f64], v: &[f64]) -> Option<[f64; 2]> {
    if [col0, col1, v]
        .iter()
        .any(|vec| vec.len() != 2 || vec.iter().any(|x| !x.is_finite()))
    {
        return None;
    }
    let result = [
        col0[0] * v[0] + col1[0] * v[1],
        col0[1] * v[0] + col1[1] * v[1],
    ];
    result.iter().all(|x| x.is_finite()).then_some(result)
}

/// T(M) = A M B on the space of 2 by 2 matrices.
pub fn apply_matrix_operator(a: &[Vec<f64>], m: &[Vec<f64>], b: &[Vec<f64>]) -> Option<Matrix> {
    if [a, m, b].iter().any(|matrix| shape(matrix) != Some((2, 2))) {
        return None;
    }
    multiply(&multiply(a, m)?, b)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn matrix<const C: usize>(rows: &[[f64; C]]) -> Matrix {
        rows.iter().map(|row| row.to_vec()).collect()
    }

    fn approx(actual: &[f64], expected: &[f64]) {
        assert_eq!(actual.len(), expected.len());
        for (&a, &b) in actual.iter().zip(expected) {
            assert!((a - b).abs() <= EPS, "{a} differs from {b}");
        }
    }

    #[test]
    fn rectangular_product_and_invalid_dimensions() {
        let a = matrix(&[[2., 3., -1.], [4., 5., 7.]]);
        let p = multiply(&a, &matrix(&[[1.], [-2.], [3.]])).unwrap();
        assert_eq!(p, matrix(&[[-7.], [15.]]));
        assert!(multiply(&a, &a).is_none());
        assert!(det_obe(&a).is_none());
        assert!(inverse_gauss_jordan(&a).is_none());
    }

    #[test]
    fn determinant_accounts_for_row_swaps_and_singularity() {
        approx(&[det_obe(&matrix(&[[0., 3.], [4., 2.]])).unwrap()], &[-12.]);
        approx(&[det_obe(&matrix(&[[1., 2.], [3., 6.]])).unwrap()], &[0.]);
        approx(
            &[det_obe(&matrix(&[[1., 2., 3.], [0., 4., 5.], [1., 0., 6.]])).unwrap()],
            &[22.],
        );
    }

    #[test]
    fn inverse_satisfies_identity_using_independent_product() {
        let a = matrix(&[[0., 1., 2.], [1., 2., 1.], [2., 0., 1.]]);
        let inv = inverse_gauss_jordan(&a).unwrap();
        for (i, row) in a.iter().enumerate() {
            for j in 0..3 {
                let product = (0..3).map(|k| row[k] * inv[k][j]).sum();
                approx(&[product], &[if i == j { 1. } else { 0. }]);
            }
        }
        assert!(inverse_gauss_jordan(&matrix(&[[0., 1.], [0., 2.]])).is_none());
    }

    #[test]
    fn linear_transform_uses_columns_and_respects_addition() {
        let (c0, c1) = ([3., -2.], [4., 1.]);
        let (u, v) = ([-1., 2.], [2., 3.]);
        let au = apply_linear_transform(&c0, &c1, &u).unwrap();
        let av = apply_linear_transform(&c0, &c1, &v).unwrap();
        approx(&au, &[5., 4.]);
        let sum = apply_linear_transform(&c0, &c1, &[u[0] + v[0], u[1] + v[1]]).unwrap();
        approx(&sum, &[au[0] + av[0], au[1] + av[1]]);
    }

    #[test]
    fn matrix_operator_multiplies_on_both_sides_in_order() {
        let a = matrix(&[[2., 0.], [-1., 1.]]);
        let m = matrix(&[[1., -3.], [4., 2.]]);
        let b = matrix(&[[1., 2.], [0., -1.]]);
        let result = apply_matrix_operator(&a, &m, &b).unwrap();
        assert_eq!(result, matrix(&[[2., 10.], [3., 1.]]));
    }

    #[test]
    fn invalid_and_nonfinite_inputs_are_rejected() {
        let empty = vec![];
        let ragged = vec![vec![1., 2.], vec![3.]];
        let nan = matrix(&[[f64::NAN]]);
        for invalid in [empty, ragged, nan] {
            assert!(multiply(&invalid, &invalid).is_none());
            assert!(det_obe(&invalid).is_none());
            assert!(inverse_gauss_jordan(&invalid).is_none());
            assert!(apply_matrix_operator(&invalid, &invalid, &invalid).is_none());
        }
        assert!(apply_linear_transform(&[1.], &[0., 1.], &[2., 3.]).is_none());
        assert!(apply_linear_transform(&[1., 0.], &[0., 1.], &[f64::INFINITY, 3.]).is_none());
    }
}
