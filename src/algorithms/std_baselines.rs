use crate::algorithms::SortError;

#[inline]
pub fn rust_std_sort(arr: &mut [i64]) -> Result<(), SortError> {
    arr.sort();
    Ok(())
}

#[inline]
pub fn rust_std_sort_unstable(arr: &mut [i64]) -> Result<(), SortError> {
    arr.sort_unstable();
    Ok(())
}
