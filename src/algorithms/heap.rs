use crate::algorithms::SortError;

pub fn heap_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 {
        return Ok(());
    }

    for i in (0..(n / 2)).rev() {
        sift_down(arr, i, n);
    }

    for i in (1..n).rev() {
        arr.swap(0, i);
        sift_down(arr, 0, i);
    }

    Ok(())
}

#[inline]
pub(crate) fn sift_down(arr: &mut [i64], mut root: usize, len: usize) {
    loop {
        let left = 2 * root + 1;
        let right = 2 * root + 2;
        let mut largest = root;

        if left < len && arr[left] > arr[largest] {
            largest = left;
        }
        if right < len && arr[right] > arr[largest] {
            largest = right;
        }

        if largest != root {
            arr.swap(root, largest);
            root = largest;
        } else {
            break;
        }
    }
}
