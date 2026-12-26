pub const EPS: f64 = 1e-6;
pub type Matrix = Vec<Vec<f64>>;
pub type Vec3 = [f64; 3];
pub type Mat2 = [[f64; 2]; 2];

/// Membership rule for the sample-based subspace check. Godot passes this as
/// a Dictionary; Rust callers may also pass any closure directly.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum SubspaceRule {
    Linear { coefficients: Vec3, rhs: f64 },
    IntegerLattice,
}

impl SubspaceRule {
    pub fn contains(&self, v: Vec3) -> bool {
        if v.iter().any(|x| !x.is_finite()) {
            return false;
        }
        match self {
            SubspaceRule::Linear { coefficients, rhs } => {
                let value = coefficients[0] * v[0] + coefficients[1] * v[1]
                    + coefficients[2] * v[2] - rhs;
                value.is_finite() && value.abs() <= EPS
            }
            SubspaceRule::IntegerLattice => v
                .iter()
                .all(|x| (x - x.round()).abs() <= EPS),
        }
    }
}

/// Classification of a non-homogeneous linear system.
pub struct SplResult {
    pub status: &'static str,
    pub solution: Vec<f64>,
    pub basis: Matrix,
}

/// Null space description of a homogeneous linear system.
pub struct HomogeneousResult {
    pub trivial: bool,
    pub basis: Matrix,
}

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

/// Reduced row echelon form by Gaussian elimination with partial pivoting.
/// Returns the pivot columns in increasing order. Entries within EPS of zero
/// are normalized to zero so both implementations agree exactly.
fn rref(work: &mut Matrix) -> Vec<usize> {
    let rows = work.len();
    let cols = work[0].len();
    let mut pivots = Vec::new();
    let mut row = 0;
    for column in 0..cols {
        if row >= rows {
            break;
        }
        let pivot = (row..rows).fold(row, |best, candidate| {
            if work[candidate][column].abs() > work[best][column].abs() {
                candidate
            } else {
                best
            }
        });
        if work[pivot][column].abs() <= EPS {
            continue;
        }
        work.swap(row, pivot);
        let diagonal = work[row][column];
        for entry in &mut work[row] {
            *entry /= diagonal;
        }
        for r in 0..rows {
            if r == row {
                continue;
            }
            let factor = work[r][column];
            for j in 0..cols {
                work[r][j] -= factor * work[row][j];
            }
        }
        pivots.push(column);
        row += 1;
    }
    for row in work.iter_mut() {
        for entry in row.iter_mut() {
            if entry.abs() <= EPS {
                *entry = 0.0;
            }
        }
    }
    pivots
}

fn null_space_basis(work: &[Vec<f64>], pivots: &[usize], variables: usize) -> Matrix {
    let mut basis = Vec::new();
    for free in (0..variables).filter(|column| !pivots.contains(column)) {
        let mut vector = vec![0.0; variables];
        vector[free] = 1.0;
        for (pivot_row, &column) in pivots.iter().enumerate() {
            vector[column] = -work[pivot_row][free];
        }
        basis.push(vector);
    }
    basis
}

/// Solve A x = b from the augmented matrix [A | b].
pub fn solve_spl_non_homogen(augmented: &[Vec<f64>]) -> Option<SplResult> {
    let (_, cols) = shape(augmented)?;
    let variables = cols - 1;
    let mut work = augmented.to_vec();
    let pivots = rref(&mut work);
    for row in &work {
        if row[..variables].iter().all(|x| x.abs() <= EPS) && row[variables].abs() > EPS {
            return Some(SplResult {
                status: "inconsistent",
                solution: vec![],
                basis: vec![],
            });
        }
    }
    let mut solution = vec![0.0; variables];
    for (pivot_row, &column) in pivots.iter().enumerate() {
        solution[column] = work[pivot_row][variables];
    }
    let basis = null_space_basis(&work, &pivots, variables);
    let status = if pivots.len() == variables {
        "unique"
    } else {
        "infinite"
    };
    Some(SplResult {
        status,
        solution,
        basis,
    })
}

/// Solve A x = 0 and describe its null space.
pub fn solve_spl_homogen(a: &[Vec<f64>]) -> Option<HomogeneousResult> {
    let (_, cols) = shape(a)?;
    let mut work = a.to_vec();
    let pivots = rref(&mut work);
    if pivots.len() == cols {
        return Some(HomogeneousResult {
            trivial: true,
            basis: vec![],
        });
    }
    Some(HomogeneousResult {
        trivial: false,
        basis: null_space_basis(&work, &pivots, cols),
    })
}

/// Right-hand-rule cross product of two 3D vectors.
pub fn cross_product_3d(a: &[f64], b: &[f64]) -> Option<[f64; 3]> {
    if [a, b]
        .iter()
        .any(|vec| vec.len() != 3 || vec.iter().any(|x| !x.is_finite()))
    {
        return None;
    }
    let result = [
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    ];
    result.iter().all(|x| x.is_finite()).then_some(result)
}

/// Transpose any non-empty rectangular matrix.
pub fn transpose(a: &[Vec<f64>]) -> Option<Matrix> {
    let (rows, cols) = shape(a)?;
    Some(
        (0..cols)
            .map(|j| (0..rows).map(|i| a[i][j]).collect())
            .collect(),
    )
}

/// Rank and nullity of the matrix A; nullity is cols - rank.
pub fn rank_and_nullity(a: &[Vec<f64>]) -> Option<(usize, usize)> {
    let (_, cols) = shape(a)?;
    let mut work = a.to_vec();
    let rank = rref(&mut work).len();
    Some((rank, cols - rank))
}

/// Check the three subspace axioms on the supplied samples: zero belongs to
/// the set, sums of members stay in the set and scalar multiples of members
/// stay in the set. Non-members are ignored; non-finite scalars fail.
pub fn is_subspace_under_samples(
    in_set: impl Fn(Vec3) -> bool,
    samples: &[Vec3],
    scalars: &[f64],
) -> bool {
    if scalars.iter().any(|scalar| !scalar.is_finite()) {
        return false;
    }
    if !in_set([0.0; 3]) {
        return false;
    }
    let members: Vec<Vec3> = samples
        .iter()
        .copied()
        .filter(|v| v.iter().all(|x| x.is_finite()) && in_set(*v))
        .collect();
    for (index, u) in members.iter().enumerate() {
        for v in &members[index..] {
            let sum = [u[0] + v[0], u[1] + v[1], u[2] + v[2]];
            if sum.iter().any(|x| !x.is_finite()) || !in_set(sum) {
                return false;
            }
        }
        for &scalar in scalars {
            let scaled = [scalar * u[0], scalar * u[1], scalar * u[2]];
            if scaled.iter().any(|x| !x.is_finite()) || !in_set(scaled) {
                return false;
            }
        }
    }
    true
}

fn dot3(a: Vec3, b: Vec3) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn norm3(v: Vec3) -> f64 {
    dot3(v, v).sqrt()
}

/// Gram-Schmidt orthonormalisation in R^3. Returns [e1, e2, e3] in input
/// order; signs are free. A residual norm <= EPS or non-finite input fails.
pub fn gram_schmidt_3d(v1: Vec3, v2: Vec3, v3: Vec3) -> Option<[Vec3; 3]> {
    let inputs = [v1, v2, v3];
    if inputs
        .iter()
        .any(|v| v.iter().any(|x| !x.is_finite()))
    {
        return None;
    }
    let mut basis = [[0.0; 3]; 3];
    for (index, &source) in inputs.iter().enumerate() {
        let mut residual = source;
        for previous in &basis[..index] {
            let projection = dot3(residual, *previous);
            for axis in 0..3 {
                residual[axis] -= projection * previous[axis];
            }
        }
        let length = norm3(residual);
        if !length.is_finite() || length <= EPS * (1.0 + 1e-9) {
            return None;
        }
        for axis in 0..3 {
            basis[index][axis] = residual[axis] / length;
            if !basis[index][axis].is_finite() {
                return None;
            }
        }
    }
    Some(basis)
}

/// Eigenvalues of a 2x2 matrix in ascending order. A discriminant within EPS
/// of zero counts as a repeated root; negative discriminants and non-finite
/// entries return None.
pub fn eigenvalues_2x2(a: Mat2) -> Option<(f64, f64)> {
    if a.iter().flatten().any(|x| !x.is_finite()) {
        return None;
    }
    let trace = a[0][0] + a[1][1];
    let determinant = a[0][0] * a[1][1] - a[0][1] * a[1][0];
    let discriminant = trace * trace - 4.0 * determinant;
    if !trace.is_finite() || !determinant.is_finite() || !discriminant.is_finite() {
        return None;
    }
    let root = if discriminant < -EPS {
        return None;
    } else if discriminant <= EPS {
        0.0
    } else {
        discriminant.sqrt()
    };
    let small = (trace - root) / 2.0;
    let large = (trace + root) / 2.0;
    if !small.is_finite() || !large.is_finite() {
        return None;
    }
    Some(if small <= large {
        (small, large)
    } else {
        (large, small)
    })
}

/// One nonzero basis vector of the eigenspace for `lambda`. Any nonzero
/// scalar multiple is valid. Returns None when lambda is not an eigenvalue.
pub fn eigenspace_basis_2x2(a: Mat2, lambda: f64) -> Option<[f64; 2]> {
    if a.iter().flatten().any(|x| !x.is_finite()) || !lambda.is_finite() {
        return None;
    }
    let (small, large) = eigenvalues_2x2(a)?;
    if (lambda - small).abs() > EPS && (lambda - large).abs() > EPS {
        return None;
    }
    let shifted = [
        [a[0][0] - lambda, a[0][1]],
        [a[1][0], a[1][1] - lambda],
    ];
    let row0 = shifted[0][0].abs().max(shifted[0][1].abs());
    let row1 = shifted[1][0].abs().max(shifted[1][1].abs());
    let (p, q) = if row0 >= row1 {
        (shifted[0][0], shifted[0][1])
    } else {
        (shifted[1][0], shifted[1][1])
    };
    let (x, y) = if row0.max(row1) <= EPS {
        (1.0, 0.0)
    } else {
        (q, -p)
    };
    if !x.is_finite() || !y.is_finite() || (x * x + y * y).sqrt() <= EPS {
        return None;
    }
    Some([x, y])
}

/// Verify a nonzero eigenvector using the relative residual
/// ||A v - lambda v|| <= tol * ||v||. Work on a scaled copy so huge finite
/// vectors (for example 4e307) neither overflow nor lose the relative test.
pub fn verify_eigenvector(a: Mat2, lambda: f64, v: [f64; 2], tol: f64) -> bool {
    if a.iter().flatten().any(|x| !x.is_finite())
        || !lambda.is_finite()
        || v.iter().any(|x| !x.is_finite())
        || !tol.is_finite()
        || tol < 0.0
    {
        return false;
    }
    let scale = v[0].abs().max(v[1].abs());
    if !scale.is_finite() || scale <= 0.0 {
        return false;
    }
    let unit = [v[0] / scale, v[1] / scale];
    let unit_norm = (unit[0] * unit[0] + unit[1] * unit[1]).sqrt();
    if !unit_norm.is_finite() || scale * unit_norm <= EPS {
        return false;
    }
    let residual = [
        a[0][0] * unit[0] + a[0][1] * unit[1] - lambda * unit[0],
        a[1][0] * unit[0] + a[1][1] * unit[1] - lambda * unit[1],
    ];
    if residual.iter().any(|x| !x.is_finite()) {
        return false;
    }
    let residual_norm = (residual[0] * residual[0] + residual[1] * residual[1]).sqrt();
    residual_norm.is_finite() && residual_norm <= tol * unit_norm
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

    #[test]
    fn non_homogeneous_system_is_classified_and_solved() {
        let unique = solve_spl_non_homogen(&matrix(&[[1., 1., 3.], [1., -1., 1.]])).unwrap();
        assert_eq!(unique.status, "unique");
        approx(&unique.solution, &[2., 1.]);
        assert!(unique.basis.is_empty());

        let infinite = solve_spl_non_homogen(&matrix(&[[1., 1., 2.], [2., 2., 4.]])).unwrap();
        assert_eq!(infinite.status, "infinite");
        approx(&infinite.solution, &[2., 0.]);
        assert_eq!(infinite.basis.len(), 1);
        approx(&infinite.basis[0], &[-1., 1.]);

        let inconsistent = solve_spl_non_homogen(&matrix(&[[1., 1., 2.], [1., 1., 5.]])).unwrap();
        assert_eq!(inconsistent.status, "inconsistent");
        assert!(inconsistent.solution.is_empty());
        assert!(inconsistent.basis.is_empty());

        assert!(solve_spl_non_homogen(&vec![vec![1., 2.], vec![3.]]).is_none());
    }

    #[test]
    fn homogeneous_system_reports_trivial_or_null_space_basis() {
        let nontrivial = solve_spl_homogen(&matrix(&[[1., 2.], [2., 4.]])).unwrap();
        assert!(!nontrivial.trivial);
        assert_eq!(nontrivial.basis.len(), 1);
        approx(&nontrivial.basis[0], &[-2., 1.]);

        let trivial = solve_spl_homogen(&matrix(&[[1., 0.], [0., 1.]])).unwrap();
        assert!(trivial.trivial);
        assert!(trivial.basis.is_empty());
    }

    #[test]
    fn cross_product_is_right_handed_and_needs_three_components() {
        assert_eq!(
            cross_product_3d(&[2., -1., 3.], &[1., 4., -2.]),
            Some([-10., 7., 9.])
        );
        assert!(cross_product_3d(&[1., 2.], &[3., 4.]).is_none());
        assert!(cross_product_3d(&[1., 2., f64::NAN], &[3., 4., 5.]).is_none());
    }

    #[test]
    fn transpose_swaps_axes_and_rejects_ragged_input() {
        assert_eq!(
            transpose(&matrix(&[[1., 2., 3.], [4., 5., 6.]])).unwrap(),
            matrix(&[[1., 4.], [2., 5.], [3., 6.]])
        );
        assert!(transpose(&vec![vec![1., 2.], vec![3.]]).is_none());
        assert!(transpose(&vec![]).is_none());
    }

    #[test]
    fn rank_and_nullity_obey_the_rank_theorem() {
        assert_eq!(
            rank_and_nullity(&matrix(&[[2., 4., 1.], [1., 2., 3.], [3., 6., 4.]])),
            Some((2, 1))
        );
        assert_eq!(rank_and_nullity(&matrix(&[[1., 2.], [3., 6.]])), Some((1, 1)));
        assert!(rank_and_nullity(&vec![]).is_none());
    }

    fn close3(a: f64, b: f64) -> bool {
        (a - b).abs() <= 1e-5
    }

    fn dot3(a: Vec3, b: Vec3) -> f64 {
        a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
    }

    fn cross3(a: Vec3, b: Vec3) -> Vec3 {
        [
            a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0],
        ]
    }

    fn assert_orthonormal3(basis: [Vec3; 3]) {
        for (i, &u) in basis.iter().enumerate() {
            assert!(close3(dot3(u, u), 1.0), "{u:?}");
            for &v in &basis[i + 1..] {
                assert!(close3(dot3(u, v), 0.0), "{u:?}, {v:?}");
            }
        }
    }

    #[test]
    fn subspace_checks_member_samples_in_a_plane() {
        let in_set = |[x, y, z]: Vec3| close3(2.0 * x - y + z, 0.0);
        let samples = [[2.0, 5.0, 1.0], [-1.0, 0.0, 2.0], [3.0, 0.0, 0.0]];
        assert!(is_subspace_under_samples(in_set, &samples, &[-3.0, 0.25, 0.0]));
    }

    #[test]
    fn subspace_requires_the_zero_vector() {
        let ray_without_origin =
            |[x, y, z]: Vec3| x > 0.0 && close3(y, -x) && close3(z, 0.0);
        let samples = [[2.0, -2.0, 0.0]];
        assert!(!is_subspace_under_samples(
            ray_without_origin,
            &samples,
            &[2.0]
        ));
    }

    #[test]
    fn subspace_checks_cross_sums_between_different_members() {
        let two_planes = |[x, _, z]: Vec3| close3(x, 0.0) || close3(z, 0.0);
        let samples = [[3.0, 1.0, 0.0], [0.0, 2.0, 1.0]];
        assert!(!is_subspace_under_samples(
            two_planes,
            &samples,
            &[-2.0, 0.0]
        ));
    }

    #[test]
    fn subspace_checks_closure_under_each_scalar() {
        let nonnegative_half_space = |[_, y, _]: Vec3| y >= 0.0;
        let samples = [[1.0, 2.0, 3.0]];
        assert!(is_subspace_under_samples(
            nonnegative_half_space,
            &samples,
            &[0.0, 2.0]
        ));
        assert!(!is_subspace_under_samples(
            nonnegative_half_space,
            &samples,
            &[0.0, 2.0, -0.5]
        ));
    }

    #[test]
    fn subspace_rejects_nonfinite_scalars() {
        for scalar in [f64::NAN, f64::INFINITY, f64::NEG_INFINITY] {
            assert!(!is_subspace_under_samples(|_| true, &[], &[scalar]));
        }
    }

    #[test]
    fn gram_schmidt_builds_an_orthonormal_basis_with_clean_numbers() {
        let basis = gram_schmidt_3d([0.0, 0.0, -3.0], [4.0, 0.0, 2.0], [1.0, 5.0, 2.0]).unwrap();
        assert_orthonormal3(basis);
        for (v, axis) in basis.into_iter().zip([2, 0, 1]) {
            assert!(close3(v[axis].abs(), 1.0), "{v:?}");
        }
    }

    #[test]
    fn gram_schmidt_preserves_the_span_and_the_order() {
        let (v1, v2, v3) = ([1.0, 2.0, 1.0], [3.0, 1.0, 0.0], [2.0, 1.0, -4.0]);
        let [e1, e2, e3] = gram_schmidt_3d(v1, v2, v3).unwrap();
        assert_orthonormal3([e1, e2, e3]);
        assert!(cross3(v1, e1).iter().all(|&x| close3(x, 0.0)));
        let normal = cross3(v1, v2);
        assert!(close3(dot3(normal, e1), 0.0));
        assert!(close3(dot3(normal, e2), 0.0));
    }

    #[test]
    fn gram_schmidt_rejects_dependent_and_nonfinite_inputs() {
        let x = [1.0, 0.0, 0.0];
        let y = [0.0, 1.0, 0.0];
        let z = [0.0, 0.0, 1.0];
        assert!(gram_schmidt_3d([0.0; 3], y, z).is_none());
        assert!(gram_schmidt_3d([1.0, 2.0, 0.0], [-2.0, -4.0, 0.0], z).is_none());
        assert!(gram_schmidt_3d(x, y, [-2.0, 1.0, 0.0]).is_none());
        assert!(gram_schmidt_3d(x, y, [-2.0, 1.0, EPS]).is_none());
        assert!(gram_schmidt_3d(x, y, [-2.0, 1.0, 2.0 * EPS]).is_some());
        assert!(gram_schmidt_3d([f64::NAN, 0.0, 0.0], y, z).is_none());
        assert!(gram_schmidt_3d(x, y, [0.0, 0.0, f64::INFINITY]).is_none());
    }

    #[test]
    fn eigenvalues_are_sorted_ascending() {
        let a = [[0.0, 2.0], [3.0, 1.0]];
        let (small, large) = eigenvalues_2x2(a).unwrap();
        assert!(close3(small, -2.0) && close3(large, 3.0));
        let (small, large) = eigenvalues_2x2([[-3.0, 2.0], [0.0, 0.0]]).unwrap();
        assert!(close3(small, -3.0) && close3(large, 0.0));
    }

    #[test]
    fn eigenvalues_handle_repeated_complex_and_nonfinite_cases() {
        let (small, large) = eigenvalues_2x2([[-4.0, 0.0], [3.0, -4.0]]).unwrap();
        assert!(close3(small, -4.0) && close3(large, -4.0));
        assert!(eigenvalues_2x2([[0.0, 2.0], [-3.0, 0.0]]).is_none());
        assert!(eigenvalues_2x2([[f64::NAN, 0.0], [0.0, 1.0]]).is_none());
    }

    fn assert_eigenvector(a: Mat2, lambda: f64, v: [f64; 2]) {
        let scale = v[0].abs().max(v[1].abs());
        assert!(scale.is_finite() && scale > 0.0, "{v:?}");
        let [x, y] = [v[0] / scale, v[1] / scale];
        assert!(close3(a[0][0] * x + a[0][1] * y, lambda * x), "{v:?}");
        assert!(close3(a[1][0] * x + a[1][1] * y, lambda * y), "{v:?}");
    }

    #[test]
    fn eigenspace_basis_returns_a_nonzero_vector_for_each_eigenvalue() {
        let a = [[0.0, 2.0], [3.0, 1.0]];
        for lambda in [-2.0, 3.0] {
            assert_eigenvector(a, lambda, eigenspace_basis_2x2(a, lambda).unwrap());
        }
    }

    #[test]
    fn eigenspace_basis_rejects_values_outside_the_spectrum() {
        let a = [[0.0, 2.0], [3.0, 1.0]];
        assert!(eigenspace_basis_2x2(a, 4.0).is_none());
        assert!(eigenspace_basis_2x2(a, f64::NAN).is_none());
    }

    #[test]
    fn eigenspace_basis_handles_repeated_eigenvalues() {
        for a in [[[-4.0, 0.0], [3.0, -4.0]], [[-4.0, 0.0], [0.0, -4.0]]] {
            assert_eigenvector(a, -4.0, eigenspace_basis_2x2(a, -4.0).unwrap());
        }
    }

    #[test]
    fn verify_eigenvector_accepts_signed_multiples_above_the_threshold() {
        let a = [[1.0, 2.0], [0.0, 5.0]];
        for k in [EPS, 1.0, -0.25, 1e6, 4e307] {
            assert!(verify_eigenvector(a, 5.0, [k, 2.0 * k], EPS), "k = {k}");
        }
    }

    #[test]
    fn verify_eigenvector_checks_relative_residual_and_eigenvalue_pairing() {
        let a = [[1.0, 2.0], [0.0, 5.0]];
        for k in [1e-5, 1.0, 1e6] {
            assert!(!verify_eigenvector(a, 5.0, [k, k], EPS), "k = {k}");
            assert!(!verify_eigenvector(a, 1.0, [k, 2.0 * k], EPS), "k = {k}");
        }
        let near_vector = [1_000_000.1, 2_000_000.0];
        assert!(verify_eigenvector(a, 5.0, near_vector, EPS));
        assert!(!verify_eigenvector(a, 5.0, near_vector, EPS / 10.0));
    }

    #[test]
    fn verify_eigenvector_rejects_vectors_at_or_below_the_threshold() {
        let a = [[1.0, 2.0], [0.0, 5.0]];
        for x in [0.0, EPS / 2.0, EPS] {
            assert!(!verify_eigenvector(a, 1.0, [x, 0.0], EPS));
        }
        assert!(verify_eigenvector(a, 1.0, [2.0 * EPS, 0.0], EPS));
    }

    #[test]
    fn verify_eigenvector_rejects_invalid_inputs() {
        let a = [[1.0, 2.0], [0.0, 5.0]];
        assert!(!verify_eigenvector(a, 5.0, [f64::NAN, 2.0], EPS));
        assert!(!verify_eigenvector(a, f64::NAN, [1.0, 2.0], EPS));
        for tol in [-1.0, f64::NAN, f64::INFINITY] {
            assert!(!verify_eigenvector(a, 5.0, [1.0, 2.0], tol));
        }
        assert!(!verify_eigenvector(
            [[f64::INFINITY, 0.0], [0.0, 1.0]],
            1.0,
            [1.0, 2.0],
            EPS
        ));
    }
}
