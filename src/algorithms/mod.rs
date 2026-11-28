use std::fmt;

pub mod bubble;
pub mod bucket;
pub mod counting;
pub mod heap;
pub mod insertion;
pub mod intro;
pub mod merge;
pub mod quick;
pub mod radix;
pub mod selection;
pub mod shell;
pub mod std_baselines;
pub mod timsort;
pub mod tree;

pub use bubble::bubble_sort;
pub use bucket::bucket_sort;
pub use counting::counting_sort;
pub use heap::heap_sort;
pub use insertion::insertion_sort;
pub use intro::introsort;
pub use merge::merge_sort;
pub use quick::quick_sort;
pub use radix::radix_sort;
pub use selection::selection_sort;
pub use shell::shell_sort;
pub use std_baselines::{rust_std_sort, rust_std_sort_unstable};
pub use timsort::timsort;
pub use tree::tree_sort;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SortError {
    RangeTooLarge {
        min: i64,
        max: i64,
        max_allowed: usize,
    },
    InvalidBucketRange,
    AllocationFailure(String),
}

impl fmt::Display for SortError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            SortError::RangeTooLarge {
                min,
                max,
                max_allowed,
            } => {
                let span = (*max as i128) - (*min as i128) + 1;
                write!(
                    f,
                    "Input value range [{min}, {max}] has span {span} exceeding maximum allowed {max_allowed}"
                )
            }
            SortError::InvalidBucketRange => {
                write!(f, "Invalid interval or range during bucket distribution")
            }
            SortError::AllocationFailure(msg) => {
                write!(f, "Auxiliary memory allocation failed: {msg}")
            }
        }
    }
}

impl std::error::Error for SortError {}
