use crate::algorithms::SortError;

pub fn bubble_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    for i in 0..n {
        let mut swapped = false;
        let limit = n - 1 - i;
        for j in 0..limit {
            if arr[j] > arr[j + 1] {
                arr.swap(j, j + 1);
                swapped = true;
            }
        }
        if !swapped {
            break;
        }
    }

    Ok(())
}
