# Comparative Performance Evaluation and Architectural Analysis of Sorting Algorithms in Rust

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24280053.svg)](https://doi.org/10.5281/zenodo.24280053)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**Author:** Aditya Kumar Harishankar Prasad  
**Zenodo Publication:** [https://zenodo.org/records/24280053](https://zenodo.org/records/24280053)  
**Permanent DOI:** [10.5281/zenodo.24280053](https://doi.org/10.5281/zenodo.24280053)  
**Date:** November 2026  
**Artifact Deliverable:** `paper/research_paper_sorting_algorithms.pdf`

---

## 1. Project Overview
This repository contains the experimental benchmarking testbed, idiomatic Rust implementations, measurement datasets, and 30-page research manuscript evaluating 15 sorting algorithms across 5 input scales ($10^2$ to $10^6$ elements) and 6 input distribution patterns.

### Evaluated Algorithms
1. **Bubble Sort** (in-place with early-exit flag)
2. **Selection Sort** (minimum scanning with prefix swap)
3. **Insertion Sort** (in-place linear shifting)
4. **Shell Sort** (extended Ciura sequence: $1, 4, 10, 23, 57, 132, 301, 701, 1750, \dots$)
5. **Merge Sort** (top-down divide-and-conquer with preallocated scratch buffer reuse)
6. **Quick Sort** (median-of-three pivot selection, Hoare partitioning, tail-call recursion elimination)
7. **Heap Sort** (in-place Floyd binary max-heap construction and sift-down extraction)
8. **Tree Sort** (explicit Binary Search Tree `TreeNode` allocation, frequency counting, iterative traversal)
9. **Introsort** (Musser hybrid: Quicksort switching to Heapsort at $2 \lfloor \log_2 N \rfloor$ depth, insertion sort for $N \le 16$)
10. **Timsort** (Peters adaptive hybrid: natural run detection, binary insertion, and stack merge invariants)
11. **Counting Sort** (histogram frequency counting with prefix sums for range $\le 20,000,000$)
12. **Radix Sort (LSD)** (8-pass 8-bit radix sort with double-buffering ping-pong and MSB sign-bit XOR)
13. **Bucket Sort** (overflow-safe 128-bit interval distribution with localized insertion sort per bucket)
14. **`slice::sort`** (Rust standard library stable baseline: Driftsort by Orson Peters and Lukas Bergdoll)
15. **`slice::sort_unstable`** (Rust standard library unstable baseline: IPNSort by Lukas Bergdoll and Orson Peters)

---

## 2. Hardware and Benchmark Environment
- **Processor:** Intel 12th Gen Core i7-12700F (12 cores: 8 P-cores, 4 E-cores, 20 threads, up to 4.90 GHz)
- **Caches:** L1d: 512 KiB, L1i: 512 KiB, L2: 12 MiB, L3: 25 MiB shared Intel Smart Cache
- **System Memory:** 32 GB DDR4 RAM
- **Operating System:** CachyOS Linux x86_64 (Kernel `7.3.4-1-cachyos`)
- **Compiler:** `rustc 1.100.0` / `cargo 1.100.0`
- **Cargo Release Profile:** `opt-level = 3`, `lto = "thin"`, `codegen-units = 1`, `panic = "abort"`
- **Timing Engine:** Monotonic `std::time::Instant` querying Linux `CLOCK_MONOTONIC_RAW`
- **Hardware PMU Profiler:** Linux `perf_event_open` measuring retired cycles, instructions, cache misses, branch misses

---

## 3. Directory Structure
```
algo paper writing/
├── Cargo.toml                                 # Rust workspace package manifest
├── Cargo.lock                                 # Dependency lockfile
├── LICENSE                                    # MIT License
├── README.md                                  # Research overview and reproduction instructions
├── references.bib                             # IEEE-compliant BibTeX bibliography
├── paper/
│   ├── paper.typ                              # Complete Typst manuscript source
│   └── research_paper_sorting_algorithms.pdf  # Compiled 30-page research paper
├── src/
│   ├── lib.rs                                 # Library root & algorithm dispatch enum
│   ├── algorithms/                            # Clean Rust sorting implementations
│   │   ├── mod.rs                             # SortError enum and public re-exports
│   │   ├── bubble.rs                          # Bubble Sort
│   │   ├── selection.rs                       # Selection Sort
│   │   ├── insertion.rs                       # Insertion Sort
│   │   ├── shell.rs                           # Shell Sort
│   │   ├── merge.rs                           # Merge Sort
│   │   ├── quick.rs                           # Quick Sort
│   │   ├── heap.rs                            # Heap Sort
│   │   ├── tree.rs                            # Tree Sort
│   │   ├── intro.rs                           # Introsort
│   │   ├── timsort.rs                         # Timsort
│   │   ├── counting.rs                        # Counting Sort
│   │   ├── radix.rs                           # Radix Sort (LSD)
│   │   ├── bucket.rs                          # Bucket Sort
│   │   └── std_baselines.rs                   # Rust standard library slice sort wrappers
│   └── bin/
│       └── benchmark.rs                       # Benchmark harness & Linux PMU profiler
├── tests/
│   └── correctness_tests.rs                   # Automated unit & property tests
└── results/
    ├── benchmark_results.csv                  # Raw per-trial execution records
    ├── benchmark_summary.csv                  # Aggregated cell statistics (median, IQR, min, max)
    └── hardware_counters.csv                  # Linux PMU hardware counters
```

---

## 4. Reproduction Instructions

### 4.1 Run Automated Correctness Tests
Verify that all 15 sorting algorithms pass unit and property-based correctness tests across empty, single-element, sorted, reverse, duplicate, boundary (`i64::MIN`, `i64::MAX`), and random slices:
```bash
cargo test -- --nocapture
```

### 4.2 Compile and Run Empirical Benchmarks
Execute the full benchmark harness across all sizes ($10^2$ to $10^6$), distribution patterns, and Linux PMU hardware counters:
```bash
cargo run --release --bin benchmark
```
Outputs are written to `results/benchmark_results.csv`, `results/benchmark_summary.csv`, and `results/hardware_counters.csv`.

### 4.3 Recompile Paper PDF
```bash
~/.local/bin/typst compile --root . paper/paper.typ paper/research_paper_sorting_algorithms.pdf
```

---

## 5. Key Empirical Findings
Instruction Level Parallelism: Rust 1.100.0 ipnsort in slice::sort_unstable is the algorithm which provides the greatest throughput for random data (12.64 ms at N = 1,000,000) as a result of sorting by branchless sorting networks reaching IPC of 3.49 and low cache-miss rate of 0.54%.

Branchless non-comparison throughput: The 8-pass LSD Radix Sort demonstrates strict linear scalability (19.74 ms at N = 1,000,000) and a perfect 0.00% branch-misprediction rate. It surpasses Merge Sort in 3.4 times and is faster than Heap Sort 5.2 times.

Adaptive Run detection: For presorted data, sorting with Rust’s slice::sort (0.23 ms) and customized Timsort (0.36 ms at N = 1,000,000) can reach 80x throughput gain for Radix Sort by detecting monotonic runs in linear time.

Cache thrashing in Heap Sort: Floyd’s Binary Heap Sort shows high cache-misses (31.65%) at N = 100,000 caused by non-consecutive index offsets (2i+1, 2i+2) and requires 37.03 million cycles.

Degenerate case of Tree sort: Insertion operation into unbalanced binary search tree turns into the operation on singly linked list (O(N^2)) for presorted input, while 10 keys on duplicate-rich data make depth bounded, allowing Tree sort to complete sorting process in 9.38 ms at N = 1,000,000.
---

## 6. Citation

```bibtex
@article{prasad2026sorting,
  title     = {Comparative Performance Evaluation and Architectural Analysis of Sorting Algorithms in Rust},
  author    = {Prasad, Aditya Kumar Harishankar},
  year      = {2026},
  month     = {November},
  journal   = {Zenodo},
  doi       = {10.5281/zenodo.24280053},
  url       = {https://zenodo.org/records/24280053}
}
```

---

## 7. License

This project is licensed under the [MIT License](LICENSE).
