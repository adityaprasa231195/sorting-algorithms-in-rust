use crate::algorithms::SortError;

pub const CIURA_GAPS: &[usize] = &[
    1, 4, 10, 23, 57, 132, 301, 701, 1750, 4375, 10937, 27343, 68358, 170895, 427238, 1068096,
    2670241, 6675603,
];

pub fn shell_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let active_gaps: Vec<usize> = CIURA_GAPS
        .iter()
        .copied()
        .filter(|&gap| gap < n)
        .collect();

    for &gap in active_gaps.iter().rev() {
        for i in gap..n {
            let key = arr[i];
            let mut j = i;
            while j >= gap && arr[j - gap] > key {
                arr[j] = arr[j - gap];
                j -= gap;
            }
            arr[j] = key;
        }
    }

    Ok(())
}
