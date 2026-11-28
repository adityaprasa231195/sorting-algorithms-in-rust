use crate::algorithms::heap::sift_down;
use crate::algorithms::SortError;

const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn introsort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let max_depth = 2 * (usize::BITS - n.leading_zeros() - 1) as usize;
    introsort_internal(arr, 0, n - 1, max_depth);
    Ok(())
}

fn introsort_internal(arr: &mut [i64], mut low: usize, mut high: usize, mut depth_limit: usize) {
    while low < high {
        let len = high - low + 1;
        if len <= INSERTION_SORT_THRESHOLD {
            insertion_sort_slice(&mut arr[low..=high]);
            return;
        }

        if depth_limit == 0 {
            heapsort_slice(&mut arr[low..=high]);
            return;
        }

        depth_limit -= 1;
        let p_idx = partition_hoare(arr, low, high);

        if p_idx - low < high - p_idx {
            if p_idx > low {
                introsort_internal(arr, low, p_idx, depth_limit);
            }
            low = p_idx + 1;
        } else {
            introsort_internal(arr, p_idx + 1, high, depth_limit);
            high = p_idx;
        }
    }
}

fn partition_hoare(arr: &mut [i64], low: usize, high: usize) -> usize {
    let mid = low + (high - low) / 2;

    if arr[low] > arr[mid] {
        arr.swap(low, mid);
    }
    if arr[low] > arr[high] {
        arr.swap(low, high);
    }
    if arr[mid] > arr[high] {
        arr.swap(mid, high);
    }

    let pivot = arr[mid];
    let mut i = low;
    let mut j = high;

    loop {
        while arr[i] < pivot {
            i += 1;
        }
        while arr[j] > pivot {
            j -= 1;
        }
        if i >= j {
            return j;
        }
        arr.swap(i, j);
        i += 1;
        j -= 1;
    }
}

fn heapsort_slice(arr: &mut [i64]) {
    let n = arr.len();
    if n <= 1 {
        return;
    }
    for i in (0..(n / 2)).rev() {
        sift_down(arr, i, n);
    }
    for i in (1..n).rev() {
        arr.swap(0, i);
        sift_down(arr, 0, i);
    }
}

fn insertion_sort_slice(arr: &mut [i64]) {
    for i in 1..arr.len() {
        let key = arr[i];
        let mut j = i;
        while j > 0 && arr[j - 1] > key {
            arr[j] = arr[j - 1];
            j -= 1;
        }
        arr[j] = key;
    }
}
