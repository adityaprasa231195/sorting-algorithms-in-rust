use crate::algorithms::SortError;

const RADIX_BITS: usize = 8;
const NUM_BUCKETS: usize = 1 << RADIX_BITS;
const TOTAL_PASSES: usize = 8;

pub fn radix_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    let mut scratch = vec![0i64; n];

    for pass in 0..TOTAL_PASSES {
        let shift = pass * RADIX_BITS;
        let mut count = [0usize; NUM_BUCKETS];

        let (src, dst) = if pass % 2 == 0 {
            (&arr[..], &mut scratch[..])
        } else {
            (&scratch[..], &mut arr[..])
        };

        for &val in src.iter() {
            let key = (val as u64) ^ (1u64 << 63);
            let byte = ((key >> shift) & 0xFF) as usize;
            count[byte] += 1;
        }

        let mut offset = [0usize; NUM_BUCKETS];
        let mut running_sum = 0;
        for i in 0..NUM_BUCKETS {
            offset[i] = running_sum;
            running_sum += count[i];
        }

        for &val in src.iter() {
            let key = (val as u64) ^ (1u64 << 63);
            let byte = ((key >> shift) & 0xFF) as usize;
            dst[offset[byte]] = val;
            offset[byte] += 1;
        }
    }

    Ok(())
}
