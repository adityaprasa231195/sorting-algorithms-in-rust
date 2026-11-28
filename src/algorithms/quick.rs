use crate::algorithms::SortError;

const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn quick_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }
    quick_sort_internal(arr, 0, n - 1);
    Ok(())
}

fn quick_sort_internal(arr: &mut [i64], mut low: usize, mut high: usize) {
    while low < high {
        let len = high - low + 1;
        if len <= INSERTION_SORT_THRESHOLD {
            insertion_sort_slice(&mut arr[low..=high]);
            return;
        }

        let p_idx = partition_hoare(arr, low, high);

        if p_idx - low < high - p_idx {
            if p_idx > low {
                quick_sort_internal(arr, low, p_idx);
            }
            low = p_idx + 1;
        } else {
            quick_sort_internal(arr, p_idx + 1, high);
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
