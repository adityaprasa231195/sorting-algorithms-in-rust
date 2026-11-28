use crate::algorithms::SortError;

pub fn timsort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    if n < 64 {
        binary_insertion_sort(arr, 0, n, 1);
        return Ok(());
    }

    let min_run = calculate_min_run(n);
    let mut pending_runs: Vec<(usize, usize)> = Vec::with_capacity(32);
    let mut scratch: Vec<i64> = Vec::with_capacity(n / 2);

    let mut start = 0;
    while start < n {
        let mut count = count_run_and_make_ascending(arr, start, n);
        if count < min_run {
            let force = (n - start).min(min_run);
            binary_insertion_sort(arr, start, start + force, start + count);
            count = force;
        }

        pending_runs.push((start, count));
        collapse_runs(arr, &mut pending_runs, &mut scratch);
        start += count;
    }

    while pending_runs.len() > 1 {
        let n_runs = pending_runs.len();
        if n_runs >= 3 && pending_runs[n_runs - 3].1 < pending_runs[n_runs - 1].1 {
            merge_at(arr, &mut pending_runs, &mut scratch, n_runs - 3);
        } else {
            merge_at(arr, &mut pending_runs, &mut scratch, n_runs - 2);
        }
    }

    Ok(())
}

fn calculate_min_run(mut n: usize) -> usize {
    let mut r = 0;
    while n >= 64 {
        r |= n & 1;
        n >>= 1;
    }
    n + r
}

fn count_run_and_make_ascending(arr: &mut [i64], start: usize, end: usize) -> usize {
    if end - start <= 1 {
        return end - start;
    }

    let mut run_hi = start + 1;
    if arr[run_hi] < arr[start] {
        while run_hi < end && arr[run_hi] < arr[run_hi - 1] {
            run_hi += 1;
        }
        arr[start..run_hi].reverse();
    } else {
        while run_hi < end && arr[run_hi] >= arr[run_hi - 1] {
            run_hi += 1;
        }
    }

    run_hi - start
}

fn binary_insertion_sort(arr: &mut [i64], start: usize, end: usize, mut sorted_up_to: usize) {
    if sorted_up_to <= start {
        sorted_up_to = start + 1;
    }

    for i in sorted_up_to..end {
        let key = arr[i];
        let mut left = start;
        let mut right = i;

        while left < right {
            let mid = left + (right - left) / 2;
            if key < arr[mid] {
                right = mid;
            } else {
                left = mid + 1;
            }
        }

        for j in (left..i).rev() {
            arr[j + 1] = arr[j];
        }
        arr[left] = key;
    }
}

fn collapse_runs(
    arr: &mut [i64],
    pending_runs: &mut Vec<(usize, usize)>,
    scratch: &mut Vec<i64>,
) {
    while pending_runs.len() > 1 {
        let k = pending_runs.len();
        if k >= 3 && pending_runs[k - 3].1 <= pending_runs[k - 2].1 + pending_runs[k - 1].1 {
            if pending_runs[k - 3].1 < pending_runs[k - 1].1 {
                merge_at(arr, pending_runs, scratch, k - 3);
            } else {
                merge_at(arr, pending_runs, scratch, k - 2);
            }
        } else if pending_runs[k - 2].1 <= pending_runs[k - 1].1 {
            merge_at(arr, pending_runs, scratch, k - 2);
        } else {
            break;
        }
    }
}

fn merge_at(
    arr: &mut [i64],
    pending_runs: &mut Vec<(usize, usize)>,
    scratch: &mut Vec<i64>,
    idx: usize,
) {
    let (base1, len1) = pending_runs[idx];
    let (base2, len2) = pending_runs[idx + 1];

    debug_assert_eq!(base1 + len1, base2);

    pending_runs[idx] = (base1, len1 + len2);
    pending_runs.remove(idx + 1);

    if len1 <= len2 {
        scratch.clear();
        scratch.extend_from_slice(&arr[base1..(base1 + len1)]);

        let mut i = 0;
        let mut j = base2;
        let mut dest = base1;

        while i < len1 && j < (base2 + len2) {
            if arr[j] < scratch[i] {
                arr[dest] = arr[j];
                j += 1;
            } else {
                arr[dest] = scratch[i];
                i += 1;
            }
            dest += 1;
        }

        while i < len1 {
            arr[dest] = scratch[i];
            i += 1;
            dest += 1;
        }
    } else {
        scratch.clear();
        scratch.extend_from_slice(&arr[base2..(base2 + len2)]);

        let mut i = len1 as isize - 1;
        let mut j = len2 as isize - 1;
        let mut dest = (base1 + len1 + len2) as isize - 1;

        while i >= 0 && j >= 0 {
            if scratch[j as usize] >= arr[base1 + i as usize] {
                arr[dest as usize] = scratch[j as usize];
                j -= 1;
            } else {
                arr[dest as usize] = arr[base1 + i as usize];
                i -= 1;
            }
            dest -= 1;
        }

        while j >= 0 {
            arr[dest as usize] = scratch[j as usize];
            j -= 1;
            dest -= 1;
        }
    }
}
