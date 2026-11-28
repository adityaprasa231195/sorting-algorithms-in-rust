use crate::algorithms::SortError;
use crate::COUNTING_SORT_MAX_RANGE;

pub fn counting_sort(arr: &mut [i64]) -> Result<(), SortError> {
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

    let span_128 = (max as i128) - (min as i128) + 1;
    if span_128 > COUNTING_SORT_MAX_RANGE as i128 {
        return Err(SortError::RangeTooLarge {
            min,
            max,
            max_allowed: COUNTING_SORT_MAX_RANGE,
        });
    }

    let span = span_128 as usize;
    let mut counts = vec![0usize; span];

    for &x in arr.iter() {
        let idx = (x - min) as usize;
        counts[idx] += 1;
    }

    for i in 1..span {
        counts[i] += counts[i - 1];
    }

    let mut output = vec![0i64; n];
    for &x in arr.iter().rev() {
        let idx = (x - min) as usize;
        counts[idx] -= 1;
        output[counts[idx]] = x;
    }

    arr.copy_from_slice(&output);
    Ok(())
}
