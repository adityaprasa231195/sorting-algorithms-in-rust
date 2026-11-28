use rand::Rng;
use rand_chacha::rand_core::SeedableRng;
use rand_chacha::ChaCha8Rng;
use sorting_algorithms_research::{AlgorithmId, SortError, COUNTING_SORT_MAX_RANGE};
use std::collections::HashMap;

fn is_sorted_and_permutation(original: &[i64], sorted: &[i64]) -> bool {
    if original.len() != sorted.len() {
        return false;
    }

    for w in sorted.windows(2) {
        if w[0] > w[1] {
            return false;
        }
    }

    let mut orig_counts: HashMap<i64, usize> = HashMap::new();
    let mut sort_counts: HashMap<i64, usize> = HashMap::new();

    for &x in original {
        *orig_counts.entry(x).or_insert(0) += 1;
    }
    for &x in sorted {
        *sort_counts.entry(x).or_insert(0) += 1;
    }

    orig_counts == sort_counts
}

fn test_algorithm_on_slice(algo: AlgorithmId, input: &[i64]) {
    let mut copy = input.to_vec();
    let result = algo.execute(&mut copy);

    if algo == AlgorithmId::CountingSort {
        if let Some(&min) = input.iter().min() {
            let max = *input.iter().max().unwrap();
            let span = (max as i128) - (min as i128) + 1;
            if span > COUNTING_SORT_MAX_RANGE as i128 {
                assert!(
                    matches!(result, Err(SortError::RangeTooLarge { .. })),
                    "Counting Sort should return RangeTooLarge for span {span}"
                );
                return;
            }
        }
    }

    assert!(result.is_ok(), "Algorithm {:?} failed: {:?}", algo, result);
    assert!(
        is_sorted_and_permutation(input, &copy),
        "Algorithm {:?} failed correctness check on input of len {}",
        algo,
        input.len()
    );
}

#[test]
fn test_empty_and_single_element() {
    let empty: [i64; 0] = [];
    let single = [42i64];

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &empty);
        test_algorithm_on_slice(algo, &single);
    }
}

#[test]
fn test_two_element_arrays() {
    let cases = vec![
        vec![1i64, 2],
        vec![2i64, 1],
        vec![5i64, 5],
        vec![-10i64, 10],
        vec![10i64, -10],
    ];

    for &algo in &AlgorithmId::ALL {
        for case in &cases {
            test_algorithm_on_slice(algo, case);
        }
    }
}

#[test]
fn test_duplicate_heavy_and_all_equal() {
    let all_equal = vec![7i64; 100];
    let mut rng = ChaCha8Rng::seed_from_u64(12345);
    let small_alphabet: Vec<i64> = (0..500).map(|_| rng.gen_range(-2..=2)).collect();

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &all_equal);
        test_algorithm_on_slice(algo, &small_alphabet);
    }
}

#[test]
fn test_sorted_and_reverse_sorted() {
    let sorted: Vec<i64> = (-200..300).collect();
    let mut reverse = sorted.clone();
    reverse.reverse();

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &sorted);
        test_algorithm_on_slice(algo, &reverse);
    }
}

#[test]
fn test_nearly_sorted() {
    let mut arr: Vec<i64> = (0..500).collect();
    let mut rng = ChaCha8Rng::seed_from_u64(99999);
    for _ in 0..25 {
        let i = rng.gen_range(0..arr.len());
        let j = rng.gen_range(0..arr.len());
        arr.swap(i, j);
    }

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &arr);
    }
}

#[test]
fn test_extreme_boundary_values() {
    let boundaries = vec![
        i64::MIN,
        i64::MIN + 1,
        -1000,
        -1,
        0,
        1,
        1000,
        i64::MAX - 1,
        i64::MAX,
    ];

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &boundaries);
    }
}

#[test]
fn test_counting_sort_range_limit_error() {
    let mut out_of_range = vec![0i64, (COUNTING_SORT_MAX_RANGE as i64) + 10];
    let res = AlgorithmId::CountingSort.execute(&mut out_of_range);
    assert!(
        matches!(res, Err(SortError::RangeTooLarge { .. })),
        "Expected RangeTooLarge error, got {:?}",
        res
    );
}

#[test]
fn test_random_medium_datasets() {
    let mut rng = ChaCha8Rng::seed_from_u64(54321);
    let random_data: Vec<i64> = (0..2000).map(|_| rng.gen_range(-10_000..=10_000)).collect();

    for &algo in &AlgorithmId::ALL {
        test_algorithm_on_slice(algo, &random_data);
    }
}

#[test]
fn test_all_15_algorithms_produce_identical_output() {
    let mut rng = ChaCha8Rng::seed_from_u64(8888);
    let original: Vec<i64> = (0..1000).map(|_| rng.gen_range(-5000..=5000)).collect();

    let mut reference = original.clone();
    reference.sort();

    for &algo in &AlgorithmId::ALL {
        let mut target = original.clone();
        let res = algo.execute(&mut target);
        assert!(res.is_ok(), "{:?} failed to sort: {:?}", algo, res);
        assert_eq!(
            target, reference,
            "Algorithm {:?} produced output different from reference!",
            algo
        );
    }
}
