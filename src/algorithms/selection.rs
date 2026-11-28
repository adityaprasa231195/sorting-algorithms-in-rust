use crate::algorithms::SortError;

pub fn selection_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    for i in 0..(n - 1) {
        let mut min_idx = i;
        for j in (i + 1)..n {
            if arr[j] < arr[min_idx] {
                min_idx = j;
            }
        }
        if min_idx != i {
            arr.swap(i, min_idx);
        }
    }

    Ok(())
}
