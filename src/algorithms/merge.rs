use crate::algorithms::SortError;

const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn merge_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let mut scratch = vec![0i64; n];
    merge_sort_recursive(arr, &mut scratch, 0, n);
    Ok(())
}

fn merge_sort_recursive(arr: &mut [i64], scratch: &mut [i64], start: usize, end: usize) {
    let len = end - start;
    if len <= INSERTION_SORT_THRESHOLD {
        for i in (start + 1)..end {
            let key = arr[i];
            let mut j = i;
            while j > start && arr[j - 1] > key {
                arr[j] = arr[j - 1];
                j -= 1;
            }
            arr[j] = key;
        }
        return;
    }

    let mid = start + len / 2;
    merge_sort_recursive(arr, scratch, start, mid);
    merge_sort_recursive(arr, scratch, mid, end);

    if arr[mid - 1] <= arr[mid] {
        return;
    }

    merge(arr, scratch, start, mid, end);
}

fn merge(arr: &mut [i64], scratch: &mut [i64], start: usize, mid: usize, end: usize) {
    let mut i = start;
    let mut j = mid;
    let mut k = start;

    while i < mid && j < end {
        if arr[i] <= arr[j] {
            scratch[k] = arr[i];
            i += 1;
        } else {
            scratch[k] = arr[j];
            j += 1;
        }
        k += 1;
    }

    while i < mid {
        scratch[k] = arr[i];
        i += 1;
        k += 1;
    }

    while j < end {
        scratch[k] = arr[j];
        j += 1;
        k += 1;
    }

    arr[start..end].copy_from_slice(&scratch[start..end]);
}
