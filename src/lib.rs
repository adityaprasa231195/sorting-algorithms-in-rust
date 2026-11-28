pub mod algorithms;

pub use algorithms::{
    bubble_sort, bucket_sort, counting_sort, heap_sort, insertion_sort, introsort, merge_sort,
    quick_sort, radix_sort, rust_std_sort, rust_std_sort_unstable, selection_sort, shell_sort,
    timsort, tree_sort, SortError,
};

pub const COUNTING_SORT_MAX_RANGE: usize = 20_000_000;
pub const BUCKET_SORT_MAX_BUCKETS: usize = 10_000;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum AlgorithmId {
    BubbleSort,
    SelectionSort,
    InsertionSort,
    ShellSort,
    MergeSort,
    QuickSort,
    HeapSort,
    TreeSort,
    Introsort,
    Timsort,
    CountingSort,
    RadixSort,
    BucketSort,
    RustStdSort,
    RustStdSortUnstable,
}

impl AlgorithmId {
    pub const ALL: [AlgorithmId; 15] = [
        AlgorithmId::BubbleSort,
        AlgorithmId::SelectionSort,
        AlgorithmId::InsertionSort,
        AlgorithmId::ShellSort,
        AlgorithmId::MergeSort,
        AlgorithmId::QuickSort,
        AlgorithmId::HeapSort,
        AlgorithmId::TreeSort,
        AlgorithmId::Introsort,
        AlgorithmId::Timsort,
        AlgorithmId::CountingSort,
        AlgorithmId::RadixSort,
        AlgorithmId::BucketSort,
        AlgorithmId::RustStdSort,
        AlgorithmId::RustStdSortUnstable,
    ];

    pub fn name(&self) -> &'static str {
        match self {
            AlgorithmId::BubbleSort => "Bubble Sort",
            AlgorithmId::SelectionSort => "Selection Sort",
            AlgorithmId::InsertionSort => "Insertion Sort",
            AlgorithmId::ShellSort => "Shell Sort",
            AlgorithmId::MergeSort => "Merge Sort",
            AlgorithmId::QuickSort => "Quick Sort",
            AlgorithmId::HeapSort => "Heap Sort",
            AlgorithmId::TreeSort => "Tree Sort",
            AlgorithmId::Introsort => "Introsort",
            AlgorithmId::Timsort => "Timsort",
            AlgorithmId::CountingSort => "Counting Sort",
            AlgorithmId::RadixSort => "Radix Sort",
            AlgorithmId::BucketSort => "Bucket Sort",
            AlgorithmId::RustStdSort => "Rust std::slice::sort",
            AlgorithmId::RustStdSortUnstable => "Rust std::slice::sort_unstable",
        }
    }

    pub fn is_quadratic(&self) -> bool {
        matches!(
            self,
            AlgorithmId::BubbleSort | AlgorithmId::SelectionSort | AlgorithmId::InsertionSort
        )
    }

    pub fn is_stable(&self) -> bool {
        matches!(
            self,
            AlgorithmId::BubbleSort
                | AlgorithmId::InsertionSort
                | AlgorithmId::MergeSort
                | AlgorithmId::Timsort
                | AlgorithmId::CountingSort
                | AlgorithmId::RadixSort
                | AlgorithmId::BucketSort
                | AlgorithmId::RustStdSort
        )
    }

    pub fn execute(&self, arr: &mut [i64]) -> Result<(), SortError> {
        match self {
            AlgorithmId::BubbleSort => bubble_sort(arr),
            AlgorithmId::SelectionSort => selection_sort(arr),
            AlgorithmId::InsertionSort => insertion_sort(arr),
            AlgorithmId::ShellSort => shell_sort(arr),
            AlgorithmId::MergeSort => merge_sort(arr),
            AlgorithmId::QuickSort => quick_sort(arr),
            AlgorithmId::HeapSort => heap_sort(arr),
            AlgorithmId::TreeSort => tree_sort(arr),
            AlgorithmId::Introsort => introsort(arr),
            AlgorithmId::Timsort => timsort(arr),
            AlgorithmId::CountingSort => counting_sort(arr),
            AlgorithmId::RadixSort => radix_sort(arr),
            AlgorithmId::BucketSort => bucket_sort(arr),
            AlgorithmId::RustStdSort => rust_std_sort(arr),
            AlgorithmId::RustStdSortUnstable => rust_std_sort_unstable(arr),
        }
    }
}
