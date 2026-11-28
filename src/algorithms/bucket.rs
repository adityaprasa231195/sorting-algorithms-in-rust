use crate::algorithms::SortError;

pub fn bucket_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let mut min = arr[0];
    let mut max = arr[0];
    for &x in arr.iter().skip(1) {
        if x < min {
            min = x;
        }
        if x > max {
            max = x;
        }
    }

    if min == max {
        return Ok(());
    }

    let num_buckets = (n / 16).clamp(16, 10_000).min(n);
    let mut buckets: Vec<Vec<i64>> = (0..num_buckets)
        .map(|_| Vec::with_capacity(n / num_buckets + 4))
        .collect();

    let range = (max as i128) - (min as i128);

    for &x in arr.iter() {
        let diff = (x as i128) - (min as i128);
        let mut idx = ((diff * (num_buckets as i128 - 1)) / range) as usize;
        if idx >= num_buckets {
            idx = num_buckets - 1;
        }
        buckets[idx].push(x);
    }

    let mut write_idx = 0;
    for bucket in buckets.iter_mut() {
        insertion_sort_slice(bucket);
        for &val in bucket.iter() {
            arr[write_idx] = val;
            write_idx += 1;
        }
    }

    Ok(())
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
