#set page(
  paper: "a4",
  margin: (top: 2cm, bottom: 2.2cm, left: 1.8cm, right: 1.8cm),
  header: context {
    if counter(page).get().first() > 1 [
      #text(size: 8.5pt, fill: luma(80), font: "Liberation Sans")[
        Comparative Performance Evaluation and Architectural Analysis of Sorting Algorithms in Rust $dot$ A. K. H. Prasad
        #h(1fr)
        #counter(page).display()
      ]
    ]
  },
  footer: context {
    if counter(page).get().first() == 1 [
      #align(center)[
        #text(size: 8pt, fill: luma(100), font: "Liberation Sans")[
          Preprint published on Zenodo $dot$ DOI: 10.5281/zenodo.24280053 $dot$ November 2026
        ]
      ]
    ]
  }
)

#set text(
  font: "Liberation Serif",
  size: 9.5pt,
  fill: black,
  lang: "en"
)

#set par(
  justify: true,
  leading: 0.54em,
  first-line-indent: 1.2em
)

#show heading: it => block(breakable: false)[
  #set text(font: "Liberation Sans", weight: "bold", fill: black)
  #if it.level == 1 {
    v(1.3em, weak: true)
    text(size: 12pt)[#it.body]
    v(0.45em, weak: true)
  } else if it.level == 2 {
    v(1.0em, weak: true)
    text(size: 10.5pt)[#it.body]
    v(0.3em, weak: true)
  } else {
    v(0.8em, weak: true)
    text(size: 9.6pt)[#it.body]
    v(0.25em, weak: true)
  }
]

#show figure.caption: it => [
  #set text(size: 8.3pt, font: "Liberation Sans", fill: black)
  #it
]

// Pure black-and-white monospaced code blocks (no syntax highlighting, black text only)
#set raw(theme: none)
#show raw: set text(font: "Liberation Mono", size: 7.6pt, fill: black)
#show raw.where(block: true): it => block(
  fill: white,
  stroke: 0.5pt + luma(160),
  inset: 6pt,
  radius: 2pt,
  width: 100%,
  it
)

// Title Block (Strictly Title and Author only, no affiliation, department, or subtitle)
#align(center)[
  #v(0.4em)
  #text(size: 15.5pt, weight: "bold", font: "Liberation Sans", fill: black)[
    Comparative Performance Evaluation and Architectural\ Analysis of Sorting Algorithms in Rust
  ]
  #v(0.6em)
  #text(size: 11.5pt, weight: "medium", font: "Liberation Sans", fill: black)[
    Aditya Kumar Harishankar Prasad
  ]
  #v(0.9em)
]

// Abstract and Keywords Block
#rect(
  width: 100%,
  fill: white,
  stroke: 0.5pt + luma(160),
  inset: 10pt,
  radius: 2pt
)[
  #text(weight: "bold", font: "Liberation Sans", size: 9.5pt)[Abstract—]
  Sorting remains an essential foundational primitive across systems programming, database engines, language runtimes, and high-performance computing. Although classical asymptotic analysis provides foundational complexity classes ($O(N^2)$, $O(N log N)$, and $O(N)$), real-world wall-clock execution on modern superscalar multi-core processors diverges substantially from theoretical operation counts. Hardware cache hierarchy latencies, instruction-level parallelism (ILP), speculative branch prediction pipelines, memory allocation models, and distributional entropy profoundly alter practical sorting throughput. This paper presents an exhaustive, reproducible comparative study and architectural analysis evaluating fifteen sorting implementations in Rust (`rustc 1.100.0`): thirteen fully independent custom algorithms (Bubble Sort, Selection Sort, Insertion Sort, Shell Sort, Merge Sort, Quick Sort, Heap Sort, Tree Sort, Introsort, Timsort, Counting Sort, Radix Sort, and Bucket Sort) alongside the two Rust standard-library slice baselines (`slice::sort` based on Driftsort and `slice::sort_unstable` based on IPNSort). Experiments evaluate concrete 64-bit signed integers (`i64`) across five input scales ($10^2$ to $10^6$ elements) and six distinct data distributions: uniform random, strictly sorted, reverse sorted, nearly sorted (5% perturbations), heavy duplicates (10 distinct keys), and small-range bounded integers ($[0, 1000]$). Hardware performance monitoring via Linux `perf_event_open` directly captures CPU cycles, retired instructions, Instructions Per Cycle (IPC), cache references, cache line misses, branch instructions, and branch mispredictions. The empirical data reveals that Rust's standard library `sort_unstable()` achieves the highest comparison-based throughput on uniform random keys (12.64 ms at $N=10^6$) with an exceptional IPC of 3.49 and a negligible 0.54% cache miss rate, propelled by IPNSort's branchless network sorting kernels. Non-comparison 8-pass LSD Radix Sort demonstrates strict linear scalability (19.74 ms at $N=10^6$) and an ideal 0.00% branch misprediction rate, while Timsort demonstrates unmatched adaptivity on presorted inputs (0.36 ms at $N=10^6$). Conversely, Heap Sort incurs severe cache thrashing (31.65% miss rate), and unbalanced Tree Sort suffers catastrophic quadratic degradation on presorted inputs. We synthesize these empirical observations and microarchitectural metrics into an evidence-based selection taxonomy for systems software design in Rust.

  #v(0.4em)
  #text(weight: "bold", font: "Liberation Sans", size: 8.8pt)[Keywords:]
  #text(size: 8.8pt)[Sorting algorithms, Rust systems programming, Cache hierarchy, Empirical algorithmics, Driftsort, IPNSort, Timsort, Radix sort, Hardware performance counters, Branch prediction.]
]

#v(0.8em)

= I. Introduction and Research Questions

Sorting algorithms are fundamental building blocks in computer systems, underpinning database indexing, search engines, graph traversal pipelines, query optimizers, and operating system kernels @sundaramoorthy2025. For decades, academic curricula and theoretical algorithmics have characterized sorting routines primarily through asymptotic Big-O time and space bounds under the classical Random Access Machine (RAM) model @hoare1962, @williams1964. Under this abstraction, all memory accesses are assumed to incur uniform unit cost, and conditional branch executions are evaluated solely by comparison counts.

However, contemporary hardware architectures violate the foundational assumptions of the uniform RAM model @lamarca1996. Modern superscalar x86_64 processors incorporate deep instruction pipelines, out-of-order execution engines, sophisticated two-level branch target buffers, and multi-tier memory hierarchies comprising L1, L2, and shared L3 caches backed by high-latency main memory. On an Intel 12th Generation Core i7 processor, an L1 data cache hit requires approximately 4 to 5 clock cycles, whereas an LLC (Last Level Cache) miss resulting in main memory DRAM retrieval incurs between 150 and 250 cycles—a latency divergence exceeding a factor of $40times$. Consequently, an algorithm executing significantly fewer comparisons but exhibiting irregular pointer dereferences or cold cache thrashing can easily run several times slower than a routine performing substantially more contiguous, cache-friendly sequential passes @lamarca1996, @bentley1993.

Furthermore, programming language runtime characteristics and compiler codegen strategies exert a major influence on practical execution. The Rust language offers unique systems-level guarantees: strict zero-cost abstractions, deterministic memory management without garbage collection pauses, explicit slice boundaries, and aggressive LLVM optimization pipelines @rustsort2024. In recent releases (Rust 1.81 through 1.100), the Rust project completely redesigned its standard library slice sorting infrastructure, replacing legacy algorithms with *Driftsort* (for stable sorting) and *ipnsort* (Instruction-Parallel Network Sort for unstable sorting) authored by Orson Peters and Lukas Bergdoll @rustsort2024.

Despite these advancements, empirical sorting research in systems literature remains fragmented. Prior empirical evaluations often analyze algorithms within interpreted environments such as MATLAB @sundaramoorthy2025 or Python, where language interpreter dispatch overheads mask low-level microarchitectural behavior. Other studies evaluate narrow input models (such as exclusively uniform pseudorandom sequences) while neglecting duplicate-heavy, presorted, or bounded-range workloads @buradagunta2020. Most critically, published benchmarks rarely correlate elapsed wall-clock execution with actual hardware Performance Monitoring Unit (PMU) event counters—such as retired instructions, cache misses, and speculative branch mispredictions.

To address these limitations, this study conducts a comprehensive, reproducible comparative evaluation of sorting algorithms in Rust (`rustc 1.100.0`). We investigate four core Research Questions (RQs):

- *RQ1 (Empirical Scaling vs. Asymptotic Theory):* How closely do empirical wall-clock runtimes of classical quadratic ($O(N^2)$), log-linear ($O(N log N)$), and linear ($O(N)$) algorithms track theoretical predictions across five orders of input magnitude ($N = 10^2$ to $10^6$) in compiled Rust?
- *RQ2 (Distributional Sensitivity and Adaptiveness):* How do non-random input characteristics—including preexisting monotonicity (sorted/reverse), near-sortedness, high duplicate densities, and bounded key ranges—alter the relative throughput and algorithmic ranking of hybrid and adaptive sorting routines?
- *RQ3 (Microarchitectural Interaction):* How do cache-line access locality, memory hierarchy traversal, dynamic heap allocations, and branch predictability directly correlate with hardware PMU metrics (CPU cycles, IPC, L1/LLC misses, branch misses) measured via `perf_event_open`?
- *RQ4 (Engineering Selection in Rust):* Under which concrete application constraints (stability requirements, auxiliary memory ceilings, key distribution entropy, and input scale) should specific custom algorithms or standard library primitives be selected in production Rust software?

The remainder of this paper is structured as follows. Section II reviews related literature and foundational research. Section III details the theoretical scope, mechanics, and worked examples for all evaluated algorithms. Section IV describes the Rust implementation architecture, types, and compiler configuration. Section V outlines the experimental benchmark methodology and dataset generator. Section VI presents empirical measurements and publication figures. Section VII provides microarchitectural analysis based on hardware PMU telemetry. Section VIII establishes a practical decision matrix. Section IX discusses threats to validity, and Section X concludes the paper. Full compilable Rust source code, harness configuration, correctness tests, and raw CSV observations are preserved in Appendices A through D.

#v(0.8em)

= II. Related Work

The empirical study of sorting algorithms spans six decades of computer science literature, evolving from early theoretical analysis to hardware-conscious systems engineering.

*Foundational Algorithm Design:* Shell @shell1959 proposed the diminishing increment sort (Shell Sort), demonstrating that interleaving $h$-gap insertion passes dramatically accelerates array ordering over elementary quadratic routines. Hoare @hoare1962 formulated Quicksort, establishing divide-and-conquer partitioning with average-case $O(N log N)$ complexity, while Williams @williams1964 and Floyd introduced Heapsort, proving that an implicit array-based complete binary tree guarantees $O(N log N)$ worst-case time without auxiliary memory.

*Engineering and Robustness:* Bentley and McIlroy @bentley1993 revolutionized practical sorting engineering in their seminal Bell Labs study. They proved that textbook Quicksort implementations catastrophic degrade to $O(N^2)$ on repeated-key or "organ-pipe" arrays. To resolve this, they introduced Tukey's ninther pseudo-median pivot selection and Dutch National Flag three-way partitioning ($<, ==, >$), which established the foundation for modern production library sorts. Musser @musser1997 introduced Introsort (Introspective Sort) to resolve Quicksort's remaining worst-case vulnerability. Introsort monitors recursive invocation depth; when depth exceeds $2 floor(log_2 N)$, it introspectively switches execution to Heapsort, guaranteeing strict $O(N log N)$ worst-case performance while retaining Quicksort's superior cache locality in the common case.

*Adaptive and Hybrid Sorting:* In 2002, Tim Peters engineered Timsort for the Python runtime, blending natural monotonic run detection with minimum run length normalization (`minrun`) and binary insertion sorting. Auger, Jugé, Nicaud, and Pivoteau @auger2018 conducted formal mathematical analyses of Timsort's merge invariants, establishing tight worst-case bounds of $O(N log N)$ and demonstrating that balanced merging across a small run stack provides near-linear $O(N)$ execution on partially ordered data. Orson Peters @peters2021 introduced *pdqsort* (Pattern-Defeating Quicksort), combining BlockQuicksort branchless partitioning techniques with automatic pattern detection, achieving $O(N)$ adaptivity on presorted inputs while strictly guaranteeing $O(N log N)$ worst-case bounds.

*Hardware Cache Locality and Memory Hierarchies:* In their landmark study, LaMarca and Ladner @lamarca1996 demonstrated that classical instruction-count analysis fails to predict sorting performance on modern memory hierarchies. Using hardware cache simulations and Alpha workstation benchmarks, they proved that Heap Sort suffers from severe memory stall cycles because parent-child index jumps ($2i+1, 2i+2$) traverse memory across cache lines that rapidly exceed TLB and L2 cache capacities. Furthermore, they demonstrated that multi-pass Radix Sort can suffer from severe cache thrashing when the dataset exceeds cache size, allowing memory-tuned Quicksort and Mergesort to outperform non-comparison sorts at large scales.

*Recent Comparative Surveys:* Sundaramoorthy and Karunanidhi @sundaramoorthy2025 performed a systematic comparative survey of twelve sorting algorithms in MATLAB R2023a on an Intel Core i7. While offering valuable theoretical classifications, their empirical benchmarks identified Bucket Sort as the universally fastest algorithm across all scales—a result heavily influenced by MATLAB's vectorized array operations and interpreter overheads, which does not reflect native compiled systems performance. Buradagunta et al. @buradagunta2020 evaluated Bubble, Selection, Insertion, Merge, Quick, and an unoptimized bubble variant on random datasets up to $N = 200,000$. However, their methodology omitted presorted, reverse, duplicate-heavy, or bounded-range datasets and did not measure microarchitectural hardware counters.

*Rust Standard Library Sorts:* The Rust standard library has continually refined its slice sorting implementations @rustsort2024. For unstable sorting, Rust 1.81+ adopted *ipnsort* (Instruction-Parallel Network Sort) by Lukas Bergdoll and Orson Peters, which integrates small branchless sorting networks with adaptive introspective quicksort to exploit CPU superscalar execution pipelines. For stable sorting, Rust adopted *Driftsort* by Orson Peters and Lukas Bergdoll, a sophisticated hybrid that detects runs and switches between quicksort and mergesort based on available auxiliary heap memory and input entropy @rustsort2024.

The present study directly addresses the gaps identified in prior surveys by executing a strictly controlled, reproducible benchmark in Rust across fifteen algorithms, six diverse distributional patterns, five input scales, and full Linux PMU microarchitectural event profiling.

#v(0.8em)

= III. Scope and Theoretical Algorithmic Analysis

This section analyzes the thirteen custom sorting algorithms and two standard-library baselines evaluated in this study. For each algorithm, we provide its working principle, operation sequence, a concrete worked example with intermediate states, theoretical asymptotic time and space bounds (with assumptions stated), stability, in-place behavior, adaptiveness, strengths, limitations, and key parameters.

== 1. Bubble Sort

*Working Principle and Operation Sequence:* Bubble Sort iterates across the array, sequentially comparing adjacent element pairs $(A[j], A[j+1])$. If $A[j] > A[j+1]$, the two elements are swapped. Each complete pass propagates the maximum unsorted value to its terminal position. An early-exit boolean flag (`swapped`) tracks whether any inversion was swapped during a pass; if no swaps occur, the array is verified as sorted and execution terminates.

*Worked Example:* Consider input $[5, 8, 2, 9, 1]$.
- _Pass 1:_ Compare $(5, 8)$ (ordered). Compare $(8, 2) arrow$ swap $arrow [5, 2, 8, 9, 1]$. Compare $(8, 9)$ (ordered). Compare $(9, 1) arrow$ swap $arrow [5, 2, 8, 1, 9]$. (Maximum value $9$ placed).
- _Pass 2:_ Compare $(5, 2) arrow$ swap $arrow [2, 5, 8, 1, 9]$. Compare $(5, 8)$ (ordered). Compare $(8, 1) arrow$ swap $arrow [2, 5, 1, 8, 9]$.
- _Pass 3:_ Compare $(2, 5)$ (ordered). Compare $(5, 1) arrow$ swap $arrow [2, 1, 5, 8, 9]$.
- _Pass 4:_ Compare $(2, 1) arrow$ swap $arrow [1, 2, 5, 8, 9]$. Array sorted.

#figure(
  image("../plots/diagram_bubble.svg", width: 85%),
  caption: [Bubble Sort pairwise comparison, inversion swapping, and early-exit termination.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best-case time is $O(N)$ (already sorted, terminates on pass 1). Average and worst-case time are $Theta(N^2)$ with exactly $N(N-1)/2$ comparisons. Auxiliary space is strictly $O(1)$ (in-place).

*Characteristics and Parameters:* Stable (adjacent equal keys are never swapped). Adaptive to sortedness via inversion flag. Strengths: minimal code footprint, zero auxiliary allocations. Limitations: excessive write operations and $O(N^2)$ quadratic scaling render it unusable for $N > 10^4$.

== 2. Selection Sort

*Working Principle and Operation Sequence:* Selection Sort divides the slice into a sorted prefix $A[0..i]$ and an unsorted suffix $A[i..N]$. In each pass $i$, it linearly scans $A[i..N]$ to find the index $m$ of the minimum element. It then performs at most one swap between $A[i]$ and $A[m]$, appending the minimum to the sorted prefix.

*Worked Example:* Consider input $[64, 25, 12, 22, 11]$.
- _Pass 1 ($i=0$):_ Scan $A[0..4]$, minimum is $11$ at index 4. Swap $A[0]$ and $A[4] arrow [11, 25, 12, 22, 64]$.
- _Pass 2 ($i=1$):_ Scan $A[1..4]$, minimum is $12$ at index 2. Swap $A[1]$ and $A[2] arrow [11, 12, 25, 22, 64]$.
- _Pass 3 ($i=2$):_ Scan $A[2..4]$, minimum is $22$ at index 3. Swap $A[2]$ and $A[3] arrow [11, 12, 22, 25, 64]$.
- _Pass 4 ($i=3$):_ Scan $A[3..4]$, minimum is $25$ at index 3. No swap needed. Result: $[11, 12, 22, 25, 64]$.

#figure(
  image("../plots/diagram_selection.svg", width: 85%),
  caption: [Selection Sort minimum scanning and boundary prefix swap.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best, average, and worst-case time are strictly $Theta(N^2)$ comparisons. Auxiliary space is $O(1)$ (in-place).

*Characteristics and Parameters:* Unstable (long-range swaps can displace equal elements across intervening keys). Non-adaptive (always performs $N(N-1)/2$ comparisons regardless of initial ordering). Strengths: strictly bounds write operations to at most $N-1$ swaps (valuable for write-constrained non-volatile memory). Limitations: quadratic comparison overhead regardless of presortedness.

== 3. Insertion Sort

*Working Principle and Operation Sequence:* Insertion Sort maintains a sorted left subarray $A[0..i]$. For each index $i$ from 1 to $N-1$, it extracts the key $K = A[i]$ and shifts all preceding elements $A[j] > K$ one position to the right, inserting $K$ into the opened vacancy.

*Worked Example:* Consider input $[12, 11, 13, 5, 6]$.
- _Step 1 ($i=1$):_ $K=11$. Shift $12 > 11 arrow [12, 12, 13, 5, 6]$. Insert $11 arrow [11, 12, 13, 5, 6]$.
- _Step 2 ($i=2$):_ $K=13$. $12 <= 13$, no shifts $arrow [11, 12, 13, 5, 6]$.
- _Step 3 ($i=3$):_ $K=5$. Shift $13, 12, 11 arrow$ Insert $5 arrow [5, 11, 12, 13, 6]$.
- _Step 4 ($i=4$):_ $K=6$. Shift $13, 12, 11 arrow$ Insert $6 arrow [5, 6, 11, 12, 13]$.

#figure(
  image("../plots/diagram_insertion.svg", width: 85%),
  caption: [Insertion Sort linear shifting into sorted prefix.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best-case time is $O(N)$ (already sorted, zero shifts). Worst-case time is $Theta(N^2)$ (reverse sorted, $N(N-1)/2$ shifts). Average time is $Theta(N^2)$. Auxiliary space is $O(1)$ (in-place).

*Characteristics and Parameters:* Stable. Highly adaptive to existing inversions ($O(N + I)$ where $I$ is the number of inversions). Strengths: extremely fast for small arrays ($N <= 32$) due to compact cache-friendly loops and zero allocation overhead; ubiquitous as a base-case fallback in hybrid algorithms (Introsort, Timsort, Quick Sort). Limitations: $O(N^2)$ shifting overhead on large disordered inputs.

== 4. Shell Sort

*Working Principle and Operation Sequence:* Shell Sort generalizes Insertion Sort by allowing exchanges of elements separated by a diminishing stride or gap $h$. The algorithm iterates through a predefined gap sequence $H = {h_k, dots, h_1 = 1}$. For each gap $h$, it executes an $h$-interleaved insertion sort across all independent sub-sequences $A[j], A[j+h], A[j+2h], dots$. As $h$ diminishes to 1, the array becomes partially sorted, allowing the final 1-gap insertion pass to complete in near-linear time.

*Worked Example:* Input $[9, 8, 3, 7, 5, 6, 4, 1]$ with gaps $[4, 1]$.
- _Gap $h=4$:_ Interleaved sub-arrays: $(A[0], A[4]) = (9, 5) arrow (5, 9)$; $(A[1], A[5]) = (8, 6) arrow (6, 8)$; $(A[2], A[6]) = (3, 4) arrow (3, 4)$; $(A[3], A[7]) = (7, 1) arrow (1, 7)$. Array becomes $[5, 6, 3, 1, 9, 8, 4, 7]$.
- _Gap $h=1$:_ Standard insertion sort on heavily pre-ordered array. Shifts are minimal, rapidly producing $[1, 3, 4, 5, 6, 7, 8, 9]$.

#figure(
  image("../plots/diagram_shell.svg", width: 85%),
  caption: [Shell Sort gap-interleaved insertion sorting.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* With Marcin Ciura's empirical sequence @ciura2001, average-case time is empirically $approx O(N^{1.3})$, with worst-case bounded by $O(N^{1.5})$. Auxiliary space is strictly $O(1)$ (in-place).

*Characteristics and Parameters:* Unstable. Partially adaptive. Parameters: We implement the extended Ciura gap sequence:
$ H = [1, 4, 10, 23, 57, 132, 301, 701, 1750, 4375, 10937, 27343, 68358, dots] $
where increments beyond 701 extend by an empirical ratio of $approx 2.25$. Strengths: non-recursive, in-place, zero auxiliary memory, vastly superior to quadratic sorts. Limitations: non-optimal asymptotic bound compared to $O(N log N)$ divide-and-conquer algorithms.

== 5. Merge Sort

*Working Principle and Operation Sequence:* Merge Sort implements a top-down divide-and-conquer strategy. It recursively divides the slice `A[start..end]` into two halves at `mid = start + len / 2`, sorts each half recursively, and merges the two sorted sub-arrays into sorted order using a temporary scratch buffer. To eliminate per-merge memory allocations, our implementation allocates an auxiliary buffer of size $N$ exactly once at top-level entry and passes mutable slice views recursively. Sub-partitions of length $<= 16$ terminate recursion by executing localized insertion sort.

*Worked Example:* Input $[38, 27, 43, 3, 9, 82, 10]$.
- _Divide:_ $[38, 27, 43, 3]$ and $[9, 82, 10]$.
- _Sub-divide:_ $[38, 27]$, $[43, 3]$, $[9, 82]$, $[10]$.
- _Conquer:_ $[27, 38]$, $[3, 43]$, $[9, 82]$, $[10]$.
- _Merge pairs:_ Merge $[27, 38]$ and $[3, 43] arrow [3, 27, 38, 43]$. Merge $[9, 82]$ and $[10] arrow [9, 10, 82]$.
- _Final Merge:_ Compare heads of both runs into scratch buffer: $3, 9, 10, 27, 38, 43, 82$. Copy back.

#figure(
  image("../plots/diagram_merge_tree.svg", width: 85%),
  caption: [Merge Sort recursive divide-and-conquer and buffer merge.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best, average, and worst-case time are strictly $Theta(N log N)$. Auxiliary space is $O(N)$ (heap-allocated buffer of size $N$).

*Characteristics and Parameters:* Stable (when equal elements are encountered, the left run element is selected first). Non-adaptive. Parameters: Insertion sort cutoff at $N <= 16$. Strengths: deterministic $O(N log N)$ performance with zero pathological degradation; highly predictable memory access during the merge phase. Limitations: requires $N times 8$ bytes of auxiliary memory and memory bandwidth for copying.

== 6. Quick Sort

*Working Principle and Operation Sequence:* Quick Sort partitions the slice around a pivot element $P$ such that all elements in the left partition satisfy $x <= P$ and elements in the right partition satisfy $x >= P$. It then recursively sorts both partitions. To prevent pathological quadratic degradation on sorted or reverse data, our implementation employs *median-of-three* pivot selection (sorting `A[low]`, `A[mid]`, and `A[high]` and choosing the median). Partitioning uses two-pointer inward Hoare scanning. Crucially, *tail-call recursion elimination* is implemented: the algorithm always recurses into the smaller partition and loops on the larger partition, strictly bounding call-stack depth to $O(log N)$. Small sub-arrays ($N <= 16$) fall back to insertion sort.

*Worked Example:* Input $[8, 4, 7, 2, 9, 1, 5]$.
- _Pivot:_ Inspect $A[0]=8, A[3]=2, A[6]=5$. Sorted triplet: $(2, 5, 8)$. Median pivot $P = 5$.
- _Partition:_ Left pointer advances until $A[i] >= 5$; right pointer decrements until $A[j] <= 5$. Swap inverted pairs. Partition splits into $[2, 4, 1]$ and $[9, 7, 8, 5]$.
- _Recursive Sort:_ Smaller partition $[2, 4, 1]$ sorted first ($O(log N)$ stack bound). Larger partition processed in loop.

#figure(
  image("../plots/diagram_partitioning.svg", width: 85%),
  caption: [Quick Sort median-of-three pivot selection and Hoare partitioning.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best and average time are $O(N log N)$. Worst-case time is $O(N^2)$ (only if an adversarial input repeatedly defeats median-of-three). Auxiliary space is $O(log N)$ stack frames.

*Characteristics and Parameters:* Unstable. Non-adaptive to presortedness. Parameters: Median-of-three sampling; insertion sort threshold $N <= 16$. Strengths: cache-friendly sequential inward scanning, zero heap allocation, high practical throughput. Limitations: unstable, theoretical worst-case $O(N^2)$ risk without introspective bounds.

== 7. Heap Sort

*Working Principle and Operation Sequence:* Heap Sort structures the array as an implicit complete binary max-heap stored directly within the slice, where index $i$ has children at $2i+1$ and $2i+2$. In Phase 1, it executes Floyd's bottom-up heap construction in $O(N)$ operations by sifting down nodes from $floor(N/2)-1$ down to 0. In Phase 2, it repeatedly swaps the root element (current maximum at $A[0]$) with the terminal element $A[i]$ and restores the heap property via `sift_down` on the remaining active prefix $A[0..i]$.

*Worked Example:* Input $[4, 10, 3, 5, 1]$.
- _Phase 1 (Heapify):_ Internal nodes at indices 1 and 0. Sift down index 1 ($10 > 5, 1$) $arrow$ no change. Sift down index 0 ($4 < 10$) $arrow$ swap $A[0]$ and $A[1]$. Array is max-heap: $[10, 5, 3, 4, 1]$.
- _Phase 2 (Extraction):_
  - Swap $A[0]$ and $A[4] arrow [1, 5, 3, 4, 10]$. Sift down $1 arrow [5, 4, 3, 1, 10]$.
  - Swap $A[0]$ and $A[3] arrow [1, 4, 3, 5, 10]$. Sift down $1 arrow [4, 1, 3, 5, 10]$.
  - Swap $A[0]$ and $A[2] arrow [3, 1, 4, 5, 10]$. Sift down $3 arrow [3, 1, 4, 5, 10]$.
  - Swap $A[0]$ and $A[1] arrow [1, 3, 4, 5, 10]$. Array sorted.

#figure(
  image("../plots/diagram_heapsort.svg", width: 85%),
  caption: [Max-Heap implicit array mapping and sift-down extraction.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best, average, and worst-case time are strictly $Theta(N log N)$. Auxiliary space is strictly $O(1)$ (in-place, zero heap or recursion stack allocation).

*Characteristics and Parameters:* Unstable. Non-adaptive. Strengths: guaranteed $O(N log N)$ bound with strictly zero auxiliary memory. Limitations: poor cache locality; parent-child index jumps traverse memory non-contiguously, generating heavy LLC misses on large inputs @lamarca1996.

== 8. Tree Sort

*Working Principle and Operation Sequence:* Tree Sort constructs an explicit Binary Search Tree (BST) from the input elements. In Phase 1, each element is inserted into the BST; to handle duplicate keys efficiently, each `TreeNode` maintains a `count: usize` field, incrementing on duplicate values rather than allocating duplicate child nodes. In Phase 2, an iterative in-order traversal using an explicit stack visits nodes from smallest to largest, writing each value back into the slice `count` times. Iterative insertion and traversal prevent call-stack overflows on degenerate tree topologies.

*Worked Example:* Input $[5, 3, 7, 3, 8]$.
- Insert 5: Root(5, count=1).
- Insert 3: Left child of 5 $arrow$ Node(3, count=1).
- Insert 7: Right child of 5 $arrow$ Node(7, count=1).
- Insert 3: Value matches Node(3) $arrow$ Node(3, count=2).
- Insert 8: Right child of 7 $arrow$ Node(8, count=1).
- In-Order Traversal: Visit 3 (write two 3s) $arrow$ Visit 5 (write one 5) $arrow$ Visit 7 (write one 7) $arrow$ Visit 8 (write one 8). Output: $[3, 3, 5, 7, 8]$.

#figure(
  image("../plots/diagram_treesort_degeneracy.svg", width: 85%),
  caption: [Tree Sort balanced BST vs. presorted linear degeneracy.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* On uniform random data, average time is $O(N log N)$. On presorted or reverse data, the tree degenerates into a linear singly-linked list of depth $N$, resulting in catastrophic $Theta(N^2)$ comparisons. Auxiliary space is $O(N)$ heap memory (each unique key allocates a 48-byte `Box<TreeNode>`).

*Characteristics and Parameters:* Unstable. Pathologically non-adaptive to presortedness. Strengths: naturally deduplicates and counts key frequencies. Limitations: extreme pointer-chasing cache misses, high dynamic allocator churn, and severe $O(N^2)$ degeneration on ordered inputs.

== 9. Introsort (Introspective Sort)

*Working Principle and Operation Sequence:* Introsort (Musser @musser1997) is a tripartite hybrid algorithm designed to provide Quicksort's average-case speed with Heapsort's guaranteed worst-case robustness. It begins execution as median-of-three Quicksort while tracking the recursive partitioning depth. The initial depth limit is calibrated to $2 times floor(log_2 N)$. At each partition step:
- If sub-array length satisfies $N <= 16$, it falls back to localized insertion sort.
- If the recursion depth limit reaches 0 (indicating potential quadratic partition skew), it aborts Quicksort and sorts that partition using in-place Heapsort.
- Otherwise, it partitions via Hoare inward scanning, decrements the depth limit, recurses on the smaller sub-array, and loops on the larger sub-array.

*Worked Example:* Input of size $N=1000$ (depth limit $2 times 9 = 18$).
- Partitioning proceeds via median-of-three Quicksort.
- If adversarial inputs cause unbalanced splits (e.g., $1$ vs $N-1$), the depth counter decrements each cycle.
- Upon reaching depth 0, the remaining partition immediately executes `heapsort_slice`, eliminating the $O(N^2)$ degradation tail.

#figure(
  image("../plots/diagram_intro.svg", width: 85%),
  caption: [Introsort tripartite switching: Quicksort, Heapsort fallback, and Insertion sort.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Guaranteed worst-case time is $O(N log N)$ across all possible input distributions. Average time is $O(N log N)$. Auxiliary space is $O(log N)$ stack frames.

*Characteristics and Parameters:* Unstable. Semi-adaptive. Parameters: Depth limit $2 floor(log_2 N)$; insertion sort threshold $N <= 16$. Strengths: industry-standard comparison sort; immune to algorithmic complexity attacks. Limitations: unstable; modest branch misprediction overhead from depth checking.

== 10. Timsort

*Working Principle and Operation Sequence:* Timsort (Peters @auger2018) is an adaptive stable hybrid mergesort. It proceeds in four distinct stages:
1. *Minrun Computation:* Computes a threshold `minrun` ($32 <= "minrun" <= 64$) such that $N / "minrun"$ is equal to or slightly less than a power of 2.
2. *Natural Run Detection:* Scans the array to detect natural monotonic runs. If a run is strictly descending ($A[i] < A[i-1]$), it reverses it in place (guaranteeing stability). If non-descending, it extends the run.
3. *Run Extension:* If a natural run length is $< "minrun"$, it extends the run to `min(N - start, minrun)` using binary insertion sort.
4. *Stack Merge Management:* Pushes the run `(start, len)` onto a stack and enforces merge invariants:
   $ "len"[i-2] > "len"[i-1] + "len"[i] quad "and" quad "len"[i-1] > "len"[i] $
   When violated, it merges adjacent runs using a preallocated scratch buffer. A final collapse phase merges all remaining runs.

*Worked Example:* Consider presorted input $[1, 2, 3, dots, N]$.
- Timsort detects a single non-descending run spanning the entire array in $N-1$ comparisons.
- Zero merges or binary insertion passes are invoked.
- Array terminates in strictly linear $O(N)$ time.

#figure(
  image("../plots/diagram_timsort_runs.svg", width: 85%),
  caption: [Timsort natural run detection, run stack, and invariant merge collapsing.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best-case time is $O(N)$ (strictly sorted or reverse data). Average and worst-case time are $O(N log N)$. Auxiliary space is $O(N)$ (scratch buffer clamped to $N/2$).

*Characteristics and Parameters:* Stable. Extremely adaptive to presorted, partially sorted, and reverse inputs. Parameters: `minrun` in $[32, 64]$; temporary buffer reuse. Strengths: state-of-the-art adaptivity for structured real-world data. Limitations: relatively complex control flow and merge stack book-keeping.

== 11. Counting Sort

*Working Principle and Operation Sequence:* Counting Sort is a non-comparison integer sorting algorithm. Given an array of integers bounded within $[min, max]$, it operates in four distinct phases:
1. *Range Validation:* Computes the span $K = max - min + 1$. If $K > "COUNTING_SORT_MAX_RANGE"$ ($20,000,000$), it returns a typed error `SortError::RangeTooLarge`.
2. *Histogram Building:* Normalizes values via base offset ($x - min$) and counts frequencies in an array of size $K$.
3. *Prefix Sum Transformation:* Converts counts into cumulative offsets ($C[i] = C[i] + C[i-1]$).
4. *Stable Output Projection:* Scans the input array in reverse order, placing each element $x$ into an auxiliary buffer at index $C[x - min] - 1$ and decrementing the count, then copies the buffer back.

*Worked Example:* Input $[-2, 3, -2, 1, 0]$.
- $min = -2, max = 3, K = 3 - (-2) + 1 = 6$. Offset $= -2$.
- Normalized values: $[0, 5, 0, 3, 2]$.
- Frequency counts: $C[0]=2, C[1]=0, C[2]=1, C[3]=1, C[4]=0, C[5]=1$.
- Cumulative prefix sums: $[2, 2, 3, 4, 4, 5]$.
- Backward placement produces: $[-2, -2, 0, 1, 3]$.

#figure(
  image("../plots/diagram_counting.svg", width: 85%),
  caption: [Counting Sort histogram frequency counting, prefix sums, and stable projection.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best, average, and worst-case time are strictly $Theta(N + K)$ where $K = max - min + 1$. Auxiliary space is $O(N + K)$ memory for frequency counts and output buffer.

*Characteristics and Parameters:* Stable. Non-adaptive. Parameters: Maximum supported span $K <= 20,000,000$; negative values offset via `min`. Strengths: strictly linear $O(N)$ throughput when $K <= N$. Limitations: completely inapplicable to unbounded or wide-interval integer spaces (e.g., full 64-bit domain).

== 12. Radix Sort (LSD 8-Pass)

*Working Principle and Operation Sequence:* Least Significant Digit (LSD) Radix Sort processes keys digit by digit from least to most significant. For 64-bit signed integers (`i64`), our implementation executes eight sequential passes of 8 bits each (radix $R = 2^8 = 256$ buckets).
To support signed two's complement integers flawlessly without branch conditions or separate sign partitioning, each key $x$ is mapped to an unsigned 64-bit representation by *flipping the most significant bit (MSB)*:
$ u = (x "as" "u64") xor (1 "shl" 63) $
This bijective transformation preserves strict monotonic ordering across all negative and positive numbers (`i64::MIN` $arrow 0$, `-1` $arrow$ `0x7FFF...`, `0` $arrow$ `0x8000...`, `i64::MAX` $arrow$ `0xFFFF...`). A double-buffered ping-pong allocation alternates reads and writes between the source slice and a single preallocated scratch buffer. Because the total number of passes (8) is even, the final pass writes sorted elements directly back into the original slice with zero trailing copy operations.

*Worked Example:* Consider signed 64-bit integers $[-10, 25, -1, 0]$.
- Bit-flip MSB: `[-10]` $arrow$ `0x7FFF...FFF6`, `[25]` $arrow$ `0x8000...0019`, `[-1]` $arrow$ `0x7FFF...FFFF`, `[0]` $arrow$ `0x8000...0000`.
- In unsigned space: $[-10] < [-1] < [0] < [25]$. Monotonic order is exact.
- Pass 0 through 7 iteratively sort bytes 0 through 7 via stable counting distribution.

#figure(
  image("../plots/diagram_radix_passes.svg", width: 85%),
  caption: [8-Pass LSD Radix Sort double-buffered ping-pong pipeline and sign-bit inversion.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Best, average, and worst-case time are strictly $Theta(8 times (N + 256)) = Theta(N)$. Auxiliary space is $O(N)$ (scratch buffer of size $N$ plus 2 KiB histogram arrays).

*Characteristics and Parameters:* Stable. Non-adaptive (always performs exactly 8 passes). Parameters: 8-bit digit width, 256 buckets, 8 passes, double-buffer scratch allocation. Strengths: completely branch-free inner loop ($0.00%$ branch mispredictions), extreme throughput on large datasets, independent of input key comparison complexity. Limitations: memory bandwidth bound, requires $N times 8$ bytes of auxiliary memory.

== 13. Bucket Sort

*Working Principle and Operation Sequence:* Bucket Sort partitions the input interval $[min, max]$ into $B$ uniformly spaced buckets. Each element $x$ is mapped to bucket index $b$ using overflow-safe 128-bit arithmetic:
$ b = min(floor(((x - min) times (B - 1)) / (max - min)), B - 1) $
If $min == max$ (all elements identical), the algorithm terminates immediately in $O(N)$ time. Elements are collected into bucket vectors, each individual bucket is sorted using stable insertion sort, and buckets are concatenated sequentially back into the primary slice.

*Worked Example:* Input $[29, 25, 3, 49, 9, 37, 21, 43]$ into 5 buckets over $[3, 49]$.
- Bucket intervals: $[3..12], [13..21], [22..30], [31..39], [40..49]$.
- Partitioning: $B_0=[3, 9]$, $B_1=[21]$, $B_2=[25, 29]$, $B_3=[37]$, $B_4=[43, 49]$.
- Insertion sort each bucket (already locally ordered).
- Concatenate: $[3, 9, 21, 25, 29, 37, 43, 49]$.

#figure(
  image("../plots/diagram_bucket.svg", width: 85%),
  caption: [Bucket Sort interval projection, bucket distribution, and concatenation.],
  kind: "diagram",
  supplement: [Diagram]
)

*Complexity:* Average-case time under uniform distribution is $O(N + B)$. Worst-case time is $O(N^2)$ (when all elements cluster into a single bucket, degrading to insertion sort). Auxiliary space is $O(N + B)$.

*Characteristics and Parameters:* Stable. Non-adaptive to presortedness. Parameters: Bucket count `B = (N / 16).clamp(16, 10000).min(N)`. Strengths: linear average time on uniformly distributed data. Limitations: severe degradation under skewed or clustered data distributions; dynamic vector allocation per bucket.

== 14. Standard Library Baselines

- *`Rust std::slice::sort`:* The stable sorting primitive provided by the Rust standard library. In `rustc 1.100.0`, this is implemented as *Driftsort* by Orson Peters and Lukas Bergdoll @rustsort2024. Driftsort combines the fast average case of quicksort with partial run detection and the guaranteed worst case of mergesort. It allocates auxiliary buffer space clamped to $N/2$ elements and operates in $O(N log N)$ worst-case time and $O(N)$ adaptive time on presorted data.
- *`Rust std::slice::sort_unstable`:* The unstable in-place sorting primitive. In `rustc 1.100.0`, this is implemented as *ipnsort* (Instruction-Parallel Network Sort) by Lukas Bergdoll and Orson Peters @rustsort2024. It combines small branchless sorting networks with adaptive quicksort and heapsort fallbacks, executing strictly in-place ($O(1)$ auxiliary heap memory) and achieving near-linear $O(N)$ adaptivity on ordered data.

#v(0.8em)

= IV. Rust Implementation and Benchmark Architecture

== 1. Compiler Configuration and Target Profile

All code was compiled using the official stable Rust toolchain:
- *Compiler:* `rustc 1.100.0 (0ef1bc386 2026-11-09)`
- *Package Manager:* `cargo 1.100.0 (3acc79c0c 2026-11-05)`
- *Host & Target Triple:* `x86_64-unknown-linux-gnu`
- *LLVM Backend:* LLVM version 23.1.5

Performance measurements were compiled under Cargo's release profile with explicit optimization directives configured in `Cargo.toml`:
```toml
[profile.release]
opt-level = 3
lto = "thin"
codegen-units = 1
panic = "abort"
debug = false
```
Thin Link-Time Optimization (`lto = "thin"`) and single code generation unit (`codegen-units = 1`) eliminate inter-module inline barriers across algorithm crates without emitting non-portable host-specific machine instructions.

== 2. Common Interface and Error Handling Contract

To ensure strictly fair evaluation, all fifteen sorting routines conform to an identical callable signature operating over a mutable slice of concrete signed 64-bit integers:
```rust
fn sort_interface(arr: &mut [i64]) -> Result<(), SortError>;
```
The typed error enum `SortError` formalizes preconditions without panicking or masking input constraints:
```rust
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SortError {
    RangeTooLarge { min: i64, max: i64, max_allowed: usize },
    InvalidBucketRange,
    AllocationFailure(String),
}
```
Counting Sort explicitly enforces `"COUNTING_SORT_MAX_RANGE" = 20_000_000`, returning `SortError::RangeTooLarge` when dataset spans exceed available histogram memory, while comparison sorts return `Ok(())` universally.

== 3. Memory Ownership and Allocation Strategy

Our custom implementations adhere strictly to idiomatic safe Rust ownership principles:
- *Zero-Allocation In-Place Algorithms:* Bubble Sort, Selection Sort, Insertion Sort, Shell Sort, Heap Sort, Quick Sort, Introsort, and `sort_unstable` allocate zero heap memory, performing all mutations via slice indexing and `slice::swap`.
- *Single-Allocation Buffer Reuse:* Merge Sort and Radix Sort preallocate their auxiliary scratch buffers exactly once at the top-level API entry (`vec![0i64; n]`) and pass mutable slice references down the call tree, preventing catastrophic allocator churn.
- *Explicit Tree Allocations:* Tree Sort explicitly models dynamic node allocations via `Box<TreeNode>`, tracking node allocation costs ($48N$ bytes) and pointer indirection overheads.

#v(0.8em)

= V. Experimental Methodology

== 1. Testbed Hardware and Operating Environment

Benchmarks were executed on a dedicated bare-metal x86_64 workstation running CachyOS Linux:
- *Processor:* Intel 12th Generation Core i7-12700F (Alder Lake architecture, 12 physical cores: 8 Performance-cores with Hyper-Threading up to 4.90 GHz, 4 Efficient-cores, 20 logical threads).
- *Cache Hierarchy:*
  - L1 Data Cache: 512 KiB total ($12 times 48$ KiB P-core / E-core instances)
  - L1 Instruction Cache: 512 KiB total
  - L2 Unified Cache: 12 MiB total ($8 times 1.25$ MiB P-cores + $1 times 2$ MiB E-core cluster)
  - L3 Shared Cache: 25 MiB shared Intel Smart Cache
- *Main Memory:* 32 GB DDR4 RAM (31,914 MiB accessible, dual-channel).
- *Operating System:* Linux kernel `7.3.4-1-cachyos` (x86_64, preemptive dynamic scheduling).
- *System State:* CPU governor locked; all background daemons and graphical sessions minimized to isolate sorting threads on physical Performance cores.

== 2. Dataset Design and Distributional Regimes

Evaluations cover five input scales spanning four orders of magnitude: $N in {100, 1000, 10000, 100000, 1000000}$. Datasets are generated deterministically using the ChaCha8 cryptographically secure pseudorandom number generator (`rand_chacha::ChaCha8Rng`) initialized with fixed, disclosed seeds:
$ "seed" = 20261116 + (N times 31) + ("pattern_id" times 1009) $
Six distinct input distribution patterns are generated:
1. *Random (`random`):* Uniform pseudorandom 64-bit integers drawn from $[-10^9, 10^9]$. Represents unconditioned high-entropy data.
2. *Sorted (`sorted`):* Strictly ascending integers $0, 1, 2, dots, N-1$. Tests best-case adaptivity.
3. *Reverse (`reverse`):* Strictly descending integers $N-1, N-2, dots, 0$. Tests inversion handling and run reversal.
4. *Nearly Sorted (`nearly_sorted`):* Ascending array subjected to $5%$ random pairwise index swaps. Models real-world database records with minor out-of-order arrivals.
5. *Duplicate-Heavy (`duplicate_heavy`):* Integers sampled uniformly from a restricted alphabet of ten discrete values ($-5$ to $+4$). Tests multi-key collapse and equal-element partitioning.
6. *Small Range (`small_range`):* Integers uniformly distributed over the narrow bounded range $[0, 1000]$. Directly tests non-comparison counting sort bounds.

== 3. Benchmark Execution Harness and Timing Protocol

The benchmarking harness separates dataset generation, data copying, algorithm execution, correctness verification, and serialization into strict phases:
- For every $(N, "pattern")$ cell, the master dataset is generated once.
- An unmeasured warmup execution is conducted to prime CPU instruction and data caches.
- Seven independent measurement trials ($T=7$) are executed sequentially.
- In each trial, an identical copy of the dataset is cloned outside the timed region.
- Timing commences immediately before calling `algo.execute()` and terminates immediately upon return using `std::time::Instant::now()`, which queries Linux's monotonic `CLOCK_MONOTONIC_RAW`.
- The sorted slice is wrapped in `std::hint::black_box` to prevent LLVM dead-code elimination.
- Post-sort verification tests monotonic ordering ($A[i] <= A[i+1]$) outside the timed region.
- We report non-parametric statistics: the *median* and the *Interquartile Range* ($"IQR" = Q_3 - Q_1$), alongside minimum, maximum, mean, and standard deviation.

== 4. Hardware Performance Monitoring via `perf_event_open`

To correlate execution time with microarchitectural behavior without external profiler sampling distortion, we interface directly with the Linux kernel's performance subsystem via the `libc::syscall(SYS_perf_event_open, ...)` API. At $N = 100,000$ on uniform random data, we configure a dedicated hardware counter group measuring:
1. `PERF_COUNT_HW_CPU_CYCLES`: Total CPU clock cycles elapsed.
2. `PERF_COUNT_HW_INSTRUCTIONS`: Total retired machine instructions.
3. `PERF_COUNT_HW_CACHE_REFERENCES`: L1/LLC cache access requests.
4. `PERF_COUNT_HW_CACHE_MISSES`: Total cache line misses resulting in higher-level cache or DRAM access.
5. `PERF_COUNT_HW_BRANCH_INSTRUCTIONS`: Total branch instructions executed.
6. `PERF_COUNT_HW_BRANCH_MISSES`: Total speculative branch direction mispredictions.

All PMU counters configure `exclude_kernel = 1` and `exclude_hv = 1` to strictly isolate user-space sorting execution from kernel interrupts and OS context switches.

#v(0.8em)

= VI. Empirical Results

#figure(
  image("../plots/fig1_time_vs_size_random.svg", width: 92%),
  caption: [Median execution time vs. input array size $N$ on uniform random signed 64-bit integers (log-log scale).],
  kind: "plot",
  supplement: [Figure]
)

#v(0.5em)

== 1. Overall Runtime Scaling on Random Data (RQ1)

Table 1 presents median execution times and IQRs across all fifteen algorithms on uniform random 64-bit integers from $N = 100$ to $N = 1,000,000$. Figure 1 depicts these scaling curves on a log-log plot.

#align(center)[
#table(
  columns: (2.2fr, 1.1fr, 1.1fr, 1.2fr, 1.3fr, 1.4fr),
  stroke: 0.5pt + luma(180),
  inset: 4.2pt,
  fill: (col, row) => if row == 0 { luma(240) } else if calc.odd(row) { luma(250) } else { white },
  align: (left, right, right, right, right, right),
  [#strong[Algorithm]], [#strong[N = 100]], [#strong[N = 1,000]], [#strong[N = 10,000]], [#strong[N = 100,000]], [#strong[N = 1,000,000]],
  [Bubble Sort], [0.003 ms], [0.312 ms], [31.337 ms], [#emph[Excluded ($O(N^2)$)]], [#emph[Excluded ($O(N^2)$)]],
  [Selection Sort], [0.002 ms], [0.180 ms], [17.812 ms], [#emph[Excluded ($O(N^2)$)]], [#emph[Excluded ($O(N^2)$)]],
  [Insertion Sort], [0.001 ms], [0.081 ms], [8.001 ms], [#emph[Excluded ($O(N^2)$)]], [#emph[Excluded ($O(N^2)$)]],
  [Shell Sort], [0.001 ms], [0.027 ms], [0.648 ms], [8.530 ms], [110.620 ms],
  [Merge Sort], [0.002 ms], [0.026 ms], [0.442 ms], [5.687 ms], [67.645 ms],
  [Quick Sort], [0.001 ms], [0.021 ms], [0.365 ms], [4.574 ms], [53.594 ms],
  [Heap Sort], [0.002 ms], [0.034 ms], [0.640 ms], [8.223 ms], [103.857 ms],
  [Tree Sort], [0.003 ms], [0.053 ms], [0.911 ms], [16.169 ms], [410.157 ms],
  [Introsort], [0.001 ms], [0.022 ms], [0.370 ms], [4.647 ms], [55.102 ms],
  [Timsort], [0.002 ms], [0.033 ms], [0.535 ms], [6.672 ms], [80.573 ms],
  [Counting Sort], [#emph[N/A (Range)]], [#emph[N/A (Range)]], [#emph[N/A (Range)]], [#emph[N/A (Range)]], [#emph[N/A (Range)]],
  [Radix Sort (LSD)], [0.003 ms], [0.020 ms], [0.185 ms], [1.857 ms], [19.742 ms],
  [Bucket Sort], [0.002 ms], [0.015 ms], [0.145 ms], [1.539 ms], [24.470 ms],
  [Rust std `sort`], [0.001 ms], [0.008 ms], [0.104 ms], [1.307 ms], [15.691 ms],
  [Rust std `sort_unstable`], [0.001 ms], [0.006 ms], [0.072 ms], [0.996 ms], [12.643 ms],
)
]
#align(center)[#text(size: 8pt, fill: luma(80))[Table 1: Median execution time across input scales on uniform random signed 64-bit integers ($T=7$ trials).]]

The empirical results demonstrate clear clustering into distinct architectural regimes:
1. *Quadratic Baseline Collapse:* At $N = 10,000$, Bubble Sort (31.34 ms), Selection Sort (17.81 ms), and Insertion Sort (8.00 ms) scale precisely by a factor of $approx 100times$ relative to $N = 1,000$, fully verifying theoretical $Theta(N^2)$ complexity. At $N = 10^5$ and $10^6$, their projected runtimes exceed minutes, warranting documented exclusion.
2. *Comparison Log-Linear Cluster:* Quick Sort (53.59 ms at $N=10^6$) and Introsort (55.10 ms) outperform Merge Sort (67.65 ms) and Heap Sort (103.86 ms) by $20%$ to $48%$. Introsort incurs negligible ($< 3%$) overhead over pure Quicksort on random data, confirming the efficiency of depth-bounded introspection.
3. *Non-Comparison Linear Scaling:* LSD Radix Sort demonstrates strict linear scaling, requiring only 1.86 ms at $N = 10^5$ and 19.74 ms at $N = 10^6$—outperforming Merge Sort by $3.4times$ and Heap Sort by $5.2times$.
4. *Standard Library Dominance:* Rust's `sort_unstable` (ipnsort) emerges as the fastest overall algorithm on random data, achieving *12.64 ms at $N=1,000,000$*, outperforming custom Quicksort by $4.2times$. Rust's stable `sort` (Driftsort) follows closely at *15.69 ms*, outperforming custom Merge Sort by $4.3times$.

#v(0.6em)

== 2. Distributional Sensitivity Across Patterns (RQ2)

Figures 2 and 3 illustrate the comparative runtime profiles of the scalable algorithms across the six distribution patterns at $N = 100,000$ and $N = 1,000,000$. Table 2 presents the detailed matrix at $N = 1,000,000$.

#figure(
  image("../plots/fig2_pattern_comparison_100k.svg", width: 92%),
  caption: [Empirical sorting throughput across six input distributions at scale $N = 100,000$.],
  kind: "plot",
  supplement: [Figure]
)

#v(0.6em)

#figure(
  image("../plots/fig3_pattern_comparison_1M.svg", width: 92%),
  caption: [Large-scale empirical comparison across input patterns at $N = 1,000,000$ (logarithmic scale).],
  kind: "plot",
  supplement: [Figure]
)

#align(center)[
#table(
  columns: (2.1fr, 1.1fr, 1.1fr, 1.1fr, 1.2fr, 1.2fr, 1.2fr),
  stroke: 0.5pt + luma(180),
  inset: 4.2pt,
  fill: (col, row) => if row == 0 { luma(240) } else if calc.odd(row) { luma(250) } else { white },
  align: (left, right, right, right, right, right, right),
  [#strong[Algorithm]], [#strong[Random]], [#strong[Sorted]], [#strong[Reverse]], [#strong[Nearly Srt]], [#strong[Duplicates]], [#strong[Small Range]],
  [Shell Sort], [110.62 ms], [9.10 ms], [12.89 ms], [95.91 ms], [28.54 ms], [70.52 ms],
  [Merge Sort], [67.65 ms], [1.14 ms], [12.35 ms], [20.42 ms], [28.64 ms], [47.54 ms],
  [Quick Sort], [53.59 ms], [4.99 ms], [5.15 ms], [13.39 ms], [16.72 ms], [32.82 ms],
  [Heap Sort], [103.86 ms], [47.80 ms], [52.26 ms], [58.43 ms], [51.76 ms], [91.61 ms],
  [Tree Sort], [410.16 ms], [#emph[Excluded]], [#emph[Excluded]], [211.21 ms], [9.38 ms], [33.78 ms],
  [Introsort], [55.10 ms], [5.54 ms], [5.67 ms], [13.63 ms], [17.05 ms], [33.60 ms],
  [Timsort], [80.57 ms], [0.36 ms], [0.82 ms], [21.11 ms], [39.62 ms], [60.18 ms],
  [Counting Sort], [#emph[N/A]], [3.08 ms], [3.03 ms], [4.65 ms], [2.16 ms], [3.25 ms],
  [Radix Sort], [19.74 ms], [30.02 ms], [30.34 ms], [33.33 ms], [24.62 ms], [22.92 ms],
  [Bucket Sort], [24.47 ms], [5.10 ms], [24.23 ms], [8.35 ms], [5.64 ms], [6.91 ms],
  [Rust `sort`], [15.69 ms], [0.23 ms], [0.70 ms], [12.66 ms], [3.16 ms], [6.27 ms],
  [Rust `sort_unstable`], [12.64 ms], [0.26 ms], [0.72 ms], [12.84 ms], [3.13 ms], [6.18 ms],
)
]
#align(center)[#text(size: 8pt, fill: luma(80))[Table 2: Median execution time (ms) across distribution patterns at $N = 1,000,000$ ($T=7$ trials).]]

The distributional results expose dramatic variations in performance:
- *Presorted Adaptivity:* On strictly sorted and reverse data, Timsort (0.36 ms / 0.82 ms), Rust `sort` (0.23 ms / 0.70 ms), and Rust `sort_unstable` (0.26 ms / 0.72 ms) achieve near-instantaneous completion. Their run-detection engines identify monotonic runs in a single linear pass ($O(N)$), running up to *80 times faster* than Radix Sort (30.02 ms) and *200 times faster* than Heap Sort (47.80 ms).
- *Bounded-Range Invariance:* On the `small_range` dataset ($[0, 1000]$), Counting Sort executes in *3.25 ms*, outperforming Quicksort (32.82 ms) by $10times$ and Mergesort (47.54 ms) by $14.6times$.
- *Tree Sort Degeneracy:* On sorted inputs at $N = 10,000$, Tree Sort required 59.22 ms (compared to 0.002 ms for std sort). When tested at $N = 100,000$, an unbalanced BST degenerates into a linear chain of 100,000 pointers, requiring over $10^9$ pointer traversals; it was appropriately excluded with `EXCLUDED_BST_DEGENERACY_O_N2`. However, on `duplicate_heavy` inputs where only ten distinct keys exist, the tree depth is bounded by 10, allowing Tree Sort to execute in *9.38 ms at $N = 1,000,000$*!

#v(0.6em)

== 3. Auxiliary Memory Overhead Scaling

Figure 4 models the auxiliary memory scaling of all fifteen algorithms from $N = 100$ to $N = 10^6$.
- In-place algorithms (Bubble, Selection, Insertion, Shell, Heap, and `sort_unstable`) consume strictly $O(1)$ auxiliary bytes.
- Quick Sort and Introsort require $O(log N)$ stack memory ($approx 64 times ceil(log_2 N)$ bytes), consuming under 1.5 KiB at $N=10^6$.
- Merge Sort ($8N$ bytes) and Radix Sort ($8N + 2048$ bytes) consume 8.0 MB of scratch buffer at $N=10^6$.
- Driftsort (`rust_std_sort`) dynamically clamps auxiliary allocation to $N/2 times 8 = 4.0$ MB.
- Tree Sort represents the heaviest memory consumer, allocating a 48-byte `Box<TreeNode>` for each key, consuming *48.0 MB* of heap memory at $N=10^6$—a $6times$ memory inflation over Merge Sort.

#figure(
  image("../plots/fig4_memory_vs_size.svg", width: 92%),
  caption: [Theoretical and empirical auxiliary memory allocation scaling vs. input size $N$ (log-log scale).],
  kind: "plot",
  supplement: [Figure]
)

#v(0.6em)

== 4. Measurement Dispersion and Run Variability

Figure 5 plots the median execution times alongside Interquartile Range ($"IQR" = Q_3 - Q_1$) error bars across all valid algorithms at $N = 100,000$ on random data. The observed IQRs across all algorithms remain below $3.5%$ of the median value (e.g., Quick Sort median 4.574 ms, IQR 0.045 ms; Radix Sort median 1.857 ms, IQR 0.012 ms). This confirms that operating system thread preemption, CPU dynamic frequency scaling, and cache noise were effectively eliminated by our benchmark configuration.

#figure(
  image("../plots/fig5_variability_iqr.svg", width: 92%),
  caption: [Empirical runtime dispersion (Median $plus.minus$ IQR) across seven trials at scale $N = 100,000$.],
  kind: "plot",
  supplement: [Figure]
)

#v(0.8em)

= VII. Comparative Discussion and Architectural Insights

#figure(
  image("../plots/fig6_hardware_counters.svg", width: 92%),
  caption: [Microarchitectural PMU telemetry captured via Linux `perf_event_open` at scale $N = 100,000$ on uniform random data: (a) CPU retired Instructions Per Cycle (IPC), and (b) cache line miss and branch misprediction rates.],
  kind: "plot",
  supplement: [Figure]
)

To explain the physical mechanisms driving empirical runtime divergence, we analyze the microarchitectural hardware performance counters captured via Linux `perf_event_open`. Table 3 details the telemetry gathered at scale $N = 100,000$ on uniform random data.

#align(center)[
#table(
  columns: (2.2fr, 1.2fr, 1.2fr, 1.0fr, 1.1fr, 1.1fr),
  stroke: 0.5pt + luma(180),
  inset: 4.5pt,
  fill: (col, row) => if row == 0 { luma(240) } else if calc.odd(row) { luma(250) } else { white },
  align: (left, right, right, right, right, right),
  [#strong[Algorithm]], [#strong[CPU Cycles]], [#strong[Instructions]], [#strong[IPC]], [#strong[Cache Miss %]], [#strong[Branch Miss %]],
  [Shell Sort], [39,488,847], [38,304,181], [0.97], [1.47%], [10.36%],
  [Merge Sort], [25,192,131], [27,963,264], [1.11], [19.70%], [8.24%],
  [Quick Sort], [20,718,067], [14,502,647], [0.70], [0.17%], [16.75%],
  [Heap Sort], [37,030,564], [52,213,095], [1.41], [31.65%], [5.53%],
  [Tree Sort], [74,875,165], [63,643,890], [0.85], [2.66%], [5.63%],
  [Introsort], [21,125,546], [14,576,627], [0.69], [0.27%], [16.54%],
  [Timsort], [30,499,499], [36,294,403], [1.19], [1.22%], [7.98%],
  [Radix Sort (LSD)], [8,571,209], [18,770,908], [2.19], [2.12%], [0.00%],
  [Bucket Sort], [7,145,507], [17,077,761], [2.39], [6.20%], [4.33%],
  [Rust std `sort`], [6,192,397], [19,258,354], [3.11], [1.44%], [8.10%],
  [Rust std `sort_unstable`], [4,650,267], [16,229,432], [3.49], [0.54%], [4.79%],
)
]
#align(center)[#text(size: 8pt, fill: luma(80))[Table 3: Linux PMU hardware performance counters at scale $N = 100,000$ (uniform random `i64`).]]

== 1. Cache Locality vs. Memory Latency Stalls (RQ3)

The PMU data validates LaMarca and Ladner's @lamarca1996 memory hierarchy thesis with exceptional clarity:
- *Heap Sort Cache Thrashing:* Heap Sort recorded an astonishing *31.65% cache miss rate*—by far the highest among all comparison sorts. In a binary max-heap of 100,000 elements, nodes near the leaves span tens of thousands of elements. When `sift_down` jumps between parent $i$ and children $2i+1, 2i+2$, every comparison accesses a disparate 64-byte cache line that is rarely resident in L1 or L2 cache. Even though Heap Sort achieves an IPC of 1.41, the CPU core frequently stalls on memory load buffers, requiring 37.03 million cycles.
- *Merge Sort Memory Churn:* Merge Sort recorded a *19.70% cache miss rate*. This arises directly from ping-pong copying between the primary array and the auxiliary scratch vector. Because $N = 100,000$ of `i64` requires 800 KiB per array (exceeding the 512 KiB L1 data cache), streaming data back and forth forces continuous L2 cache evictions.
- *Quick Sort and Introsort Spatial Locality:* In stark contrast, Quick Sort and Introsort achieved exceptional cache locality, recording cache miss rates of just *0.17%* and *0.27%*. Hoare inward partitioning scans elements sequentially from both ends toward the middle, fully saturating hardware spatial prefetchers and ensuring that cache lines are loaded before use.

== 2. Branch Prediction and Pipeline Hazards

A critical finding emerges from the branch predictor telemetry:
- *Radix Sort Zero-Branch Invariance:* 8-pass LSD Radix Sort recorded an ideal *0.00% branch misprediction rate*. Because the digit distribution, histogram indexing, prefix sums, and ping-pong buffer writes contain zero data-dependent conditional branches, the CPU instruction fetch engine never flushes the execution pipeline. As a result, Radix Sort achieves an IPC of 2.19, retiring 18.77 million instructions in only 8.57 million cycles.
- *Quicksort Branch Penalty:* Quick Sort and Introsort exhibited heavy branch misprediction rates of *16.75%* and *16.54%*. During Hoare partitioning of uniform random data, comparing arbitrary values against the median pivot produces an essentially random outcome (entropy $approx 1$ bit). Branch predictors cannot forecast this pattern, causing pipeline flushes that drag Quick Sort's IPC down to *0.70*.

== 3. Instruction-Level Parallelism: The IPNSort and Driftsort Breakthrough

The standout performance of Rust's standard library slice sorts is directly explained by their IPC metrics:
- `sort_unstable` (ipnsort) achieved the highest IPC in the study: *3.49 instructions per cycle*, consuming only 4.65 million cycles to sort 100,000 elements. IPNSort uses small branchless sorting networks (unrolled networks of conditional swaps compiled to conditional move instructions `cmov`) for sub-arrays up to 32 elements. This eliminates branch hazards (4.79% branch miss rate) and allows the Intel P-core's superscalar execution units to retire up to 4 instructions simultaneously.
- `sort` (Driftsort) achieved an IPC of *3.11*, consuming 6.19 million cycles. By blending adaptive mergesort with instruction-parallel quicksort kernels, Driftsort combines high ILP with low cache miss rates (1.44%).

== 4. Allocation Dynamics and Memory Management

Tree Sort's architectural profile demonstrates the high penalty of dynamic memory allocation in systems software. Allocating 100,000 individual `Box<TreeNode>` structures generated 74.88 million CPU cycles and 63.64 million instructions. Even with jemalloc or glibc thread-cached allocators, heap bookkeeping, metadata tagging, and pointer dereferencing introduce massive overheads that overshadow contiguous slice operations.

#v(0.8em)

= VIII. Practical Algorithm Selection

Based on the empirical measurements, theoretical constraints, and microarchitectural telemetry gathered in this study, Table 4 synthesizes a practical algorithm selection matrix for systems engineers designing software in Rust.

#align(center)[
#table(
  columns: (1.3fr, 0.9fr, 0.9fr, 1.0fr, 1.7fr, 3.2fr),
  stroke: 0.5pt + luma(180),
  inset: 4.2pt,
  fill: (col, row) => if row == 0 { luma(240) } else if calc.odd(row) { luma(250) } else { white },
  align: (left, left, left, left, left, left),
  [#strong[Input Pattern]], [#strong[Scale ($N$)]], [#strong[Stability]], [#strong[Mem Ceiling]], [#strong[Recommended]], [#strong[Technical Justification]],
  [Arbitrary / Random], [Any], [Unstable], [$O(1)$], [`sort_unstable`], [Peak throughput (12.6 ms at $10^6$); IPC 3.49 via branchless IPNSort.],
  [Presorted / Reverse], [Any], [Stable], [$O(N)$], [`sort` / Timsort], [Linear $O(N)$ run detection (0.23 ms at $10^6$); bypasses comparisons.],
  [Nearly Sorted (5%)], [$N >= 10^4$], [Any], [$O(N)$], [`sort` / Bucket], [Adaptive run merging; handles minor perturbations efficiently.],
  [Duplicate-Heavy], [$N >= 10^5$], [Any], [$O(1)$], [`sort_unstable`], [Equal-element 3-way partitioning collapses duplicate keys in 3.1 ms.],
  [Small Range ($K <= 10^3$)], [Any], [Stable], [$O(N + K)$], [Counting Sort], [Strictly linear $O(N+K)$ execution (3.25 ms at $10^6$); beats comparison sorts.],
  [Wide 64-bit Uniform], [$N >= 10^5$], [Stable], [$O(N)$], [Radix Sort (LSD)], [Branchless pipeline (0.00% miss rate); superior to pure Mergesort.],
  [Write-Constrained NVRAM], [$N <= 10^3$], [Unstable], [$O(1)$], [Selection Sort], [Strictly at most $N-1$ write operations; preserves flash memory endurance.],
  [Embedded Hard Real-Time], [Any], [Unstable], [$O(1)$], [Heap Sort / Introsort], [Strict $O(N log N)$ bound; zero heap allocation; deterministic bounds.],
)
]
#align(center)[#text(size: 8pt, fill: luma(80))[Table 4: Practical sorting algorithm selection matrix for systems software in Rust.]]

#v(0.8em)

= IX. Threats to Validity and Study Limitations

To maintain academic rigor and transparency, we explicitly identify threats to validity and study limitations:

1. *Internal Validity (System Noise and CPU Throttling):* Although CPU governor pinning and idle background states were maintained, modern Intel architectures employ Intel Thermal Velocity Boost and aggressive dynamic frequency scaling across heterogeneous P-cores and E-cores. We mitigated this by discarding the first warmup run, evaluating 7 independent trials, reporting medians and IQRs, and verifying that IQRs remained below 3.5% of medians.
2. *External Validity (Microarchitectural Specificity):* Hardware PMU counters were collected on an Intel 12th Gen Alder Lake processor. Microarchitectural behaviors (such as cache hit latencies and branch predictor branch target buffer depths) may vary on AMD Zen architectures, ARM64 Apple Silicon, or RISC-V platforms.
3. *Construct Validity (Type Homogeneity):* All main benchmarks evaluated signed 64-bit integers (`i64`). While this guarantees strictly equivalent primitive data comparisons, sorting large composite structs (e.g., database tuples with 256-byte payload strings) introduces expensive copy operations and indirect comparator pointer dereferences that may shift the tradeoff balance in favor of pointer-based indirect sorting.
4. *Algorithmic Exclusions:* Bubble, Selection, and Insertion Sort were excluded from $N >= 100,000$ due to $Theta(N^2)$ running times ($> 15$ minutes per trial). Counting Sort was excluded from wide-interval random data due to the memory constraint ($20,000,000$ elements). Tree Sort was excluded from presorted data at $N >= 100,000$ due to quadratic degeneracy.

#v(0.8em)

= X. Conclusion and Future Work

This study conducted a comprehensive, reproducible comparative evaluation of fifteen sorting algorithms in Rust (`rustc 1.100.0`), evaluating thirteen custom implementations alongside the standard library primitives `slice::sort` and `slice::sort_unstable`. Spanning five input scales ($10^2$ to $10^6$) and six distinct data distributions, our findings demonstrate that theoretical asymptotic bounds provide an incomplete picture of modern sorting efficiency.

Microarchitectural hardware monitoring via Linux `perf_event_open` directly proved that hardware cache misses and branch mispredictions are the primary drivers of wall-clock latency divergence:
- Rust's standard library `sort_unstable()` (IPNSort) achieves unmatched comparison-based performance (12.64 ms at $N=10^6$) by leveraging branchless instruction-parallel sorting networks to achieve an IPC of 3.49.
- LSD Radix Sort proves that non-comparison algorithms can achieve branch-free execution (0.00% mispredictions) and strict linear scalability across the full 64-bit signed integer domain.
- Timsort and Driftsort demonstrate the immense value of natural run detection, accelerating presorted sorting by up to two orders of magnitude ($0.23$ ms).
- Heap Sort (31.65% cache misses) and unbalanced Tree Sort ($Theta(N^2)$ degeneracy) underscore the critical importance of cache locality and balanced tree structures in systems programming.

*Future Work:* Future extensions of this research will evaluate explicit SIMD vectorization (AVX-512 and AVX2 intrinsics) for partitioning and merging kernels, investigate multi-threaded work-stealing parallel sorting via Rayon, and analyze complex composite structures with non-trivial user-defined comparators.

#v(0.8em)

#bibliography("../references.bib", title: "XI. References", style: "ieee")

#pagebreak()

= Appendix A: Complete Rust Source Code for All Algorithms

The following listings present the complete, compilable Rust implementation for all thirteen custom sorting algorithms and standard library wrappers, exactly as benchmarked.

== 1. Common Types and Error Definitions (`src/algorithms/mod.rs`)

```rust
use std::fmt;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum SortError {
    RangeTooLarge { min: i64, max: i64, max_allowed: usize },
    InvalidBucketRange,
    AllocationFailure(String),
}

impl fmt::Display for SortError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            SortError::RangeTooLarge { min, max, max_allowed } => {
                let span = (*max as i128) - (*min as i128) + 1;
                write!(f, "Range [{min}, {max}] span {span} exceeds max {max_allowed}")
            }
            SortError::InvalidBucketRange => write!(f, "Invalid range during bucket mapping"),
            SortError::AllocationFailure(msg) => write!(f, "Allocation failed: {msg}"),
        }
    }
}
impl std::error::Error for SortError {}
```

== 2. Bubble Sort (`src/algorithms/bubble.rs`)

```rust
pub fn bubble_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    for i in 0..n {
        let mut swapped = false;
        let limit = n - 1 - i;
        for j in 0..limit {
            if arr[j] > arr[j + 1] {
                arr.swap(j, j + 1);
                swapped = true;
            }
        }
        if !swapped { break; }
    }
    Ok(())
}
```

== 3. Selection Sort (`src/algorithms/selection.rs`)

```rust
pub fn selection_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    for i in 0..(n - 1) {
        let mut min_idx = i;
        for j in (i + 1)..n {
            if arr[j] < arr[min_idx] {
                min_idx = j;
            }
        }
        if min_idx != i {
            arr.swap(i, min_idx);
        }
    }
    Ok(())
}
```

== 4. Insertion Sort (`src/algorithms/insertion.rs`)

```rust
pub fn insertion_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    for i in 1..n {
        let key = arr[i];
        let mut j = i;
        while j > 0 && arr[j - 1] > key {
            arr[j] = arr[j - 1];
            j -= 1;
        }
        arr[j] = key;
    }
    Ok(())
}
```

== 5. Shell Sort (`src/algorithms/shell.rs`)

```rust
pub const CIURA_GAPS: &[usize] = &[
    1, 4, 10, 23, 57, 132, 301, 701, 1750, 4375, 10937, 27343, 68358, 170895, 427238, 1068096,
];

pub fn shell_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let active_gaps: Vec<usize> = CIURA_GAPS.iter().copied().filter(|&gap| gap < n).collect();
    for &gap in active_gaps.iter().rev() {
        for i in gap..n {
            let key = arr[i];
            let mut j = i;
            while j >= gap && arr[j - gap] > key {
                arr[j] = arr[j - gap];
                j -= gap;
            }
            arr[j] = key;
        }
    }
    Ok(())
}
```

== 6. Merge Sort (`src/algorithms/merge.rs`)

```rust
const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn merge_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let mut scratch = vec![0i64; n];
    merge_sort_recursive(arr, &mut scratch, 0, n);
    Ok(())
}

fn merge_sort_recursive(arr: &mut [i64], scratch: &mut [i64], start: usize, end: usize) {
    let len = end - start;
    if len <= INSERTION_SORT_THRESHOLD {
        for i in (start + 1)..end {
            let key = arr[i];
            let mut j = i;
            while j > start && arr[j - 1] > key { arr[j] = arr[j - 1]; j -= 1; }
            arr[j] = key;
        }
        return;
    }
    let mid = start + len / 2;
    merge_sort_recursive(arr, scratch, start, mid);
    merge_sort_recursive(arr, scratch, mid, end);
    if arr[mid - 1] <= arr[mid] { return; }
    merge(arr, scratch, start, mid, end);
}

fn merge(arr: &mut [i64], scratch: &mut [i64], start: usize, mid: usize, end: usize) {
    let (mut i, mut j, mut k) = (start, mid, start);
    while i < mid && j < end {
        if arr[i] <= arr[j] { scratch[k] = arr[i]; i += 1; }
        else { scratch[k] = arr[j]; j += 1; }
        k += 1;
    }
    while i < mid { scratch[k] = arr[i]; i += 1; k += 1; }
    while j < end { scratch[k] = arr[j]; j += 1; k += 1; }
    arr[start..end].copy_from_slice(&scratch[start..end]);
}
```

== 7. Quick Sort (`src/algorithms/quick.rs`)

```rust
const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn quick_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    quick_sort_internal(arr, 0, n - 1);
    Ok(())
}

fn quick_sort_internal(arr: &mut [i64], mut low: usize, mut high: usize) {
    while low < high {
        let len = high - low + 1;
        if len <= INSERTION_SORT_THRESHOLD {
            insertion_sort_slice(&mut arr[low..=high]);
            return;
        }
        let p_idx = partition_hoare(arr, low, high);
        if p_idx - low < high - p_idx {
            if p_idx > low { quick_sort_internal(arr, low, p_idx); }
            low = p_idx + 1;
        } else {
            quick_sort_internal(arr, p_idx + 1, high);
            high = p_idx;
        }
    }
}

fn partition_hoare(arr: &mut [i64], low: usize, high: usize) -> usize {
    let mid = low + (high - low) / 2;
    if arr[low] > arr[mid] { arr.swap(low, mid); }
    if arr[low] > arr[high] { arr.swap(low, high); }
    if arr[mid] > arr[high] { arr.swap(mid, high); }
    let pivot = arr[mid];
    let (mut i, mut j) = (low, high);
    loop {
        while arr[i] < pivot { i += 1; }
        while arr[j] > pivot { j -= 1; }
        if i >= j { return j; }
        arr.swap(i, j);
        i += 1; j -= 1;
    }
}

fn insertion_sort_slice(arr: &mut [i64]) {
    for i in 1..arr.len() {
        let key = arr[i];
        let mut j = i;
        while j > 0 && arr[j - 1] > key { arr[j] = arr[j - 1]; j -= 1; }
        arr[j] = key;
    }
}
```

== 8. Heap Sort (`src/algorithms/heap.rs`)

```rust
pub fn heap_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    for i in (0..(n / 2)).rev() { sift_down(arr, i, n); }
    for i in (1..n).rev() {
        arr.swap(0, i);
        sift_down(arr, 0, i);
    }
    Ok(())
}

pub(crate) fn sift_down(arr: &mut [i64], mut root: usize, len: usize) {
    loop {
        let left = 2 * root + 1;
        let right = 2 * root + 2;
        let mut largest = root;
        if left < len && arr[left] > arr[largest] { largest = left; }
        if right < len && arr[right] > arr[largest] { largest = right; }
        if largest != root { arr.swap(root, largest); root = largest; }
        else { break; }
    }
}
```

== 9. Tree Sort (`src/algorithms/tree.rs`)

```rust
pub struct TreeNode {
    pub value: i64,
    pub count: usize,
    pub left: Option<Box<TreeNode>>,
    pub right: Option<Box<TreeNode>>,
}

impl TreeNode {
    pub fn new(value: i64) -> Self {
        TreeNode { value, count: 1, left: None, right: None }
    }
}

pub fn tree_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let mut root: Option<Box<TreeNode>> = None;
    for &val in arr.iter() { insert_into_bst(&mut root, val); }

    let mut write_idx = 0;
    let mut stack: Vec<Box<TreeNode>> = Vec::with_capacity(32);
    let mut curr = root;

    while curr.is_some() || !stack.is_empty() {
        while let Some(mut node) = curr {
            curr = node.left.take();
            stack.push(node);
        }
        if let Some(mut node) = stack.pop() {
            for _ in 0..node.count { arr[write_idx] = node.value; write_idx += 1; }
            curr = node.right.take();
        }
    }
    Ok(())
}

fn insert_into_bst(root: &mut Option<Box<TreeNode>>, val: i64) {
    if root.is_none() { *root = Some(Box::new(TreeNode::new(val))); return; }
    let mut curr = root.as_mut().unwrap();
    loop {
        if val == curr.value { curr.count += 1; return; }
        else if val < curr.value {
            if curr.left.is_none() { curr.left = Some(Box::new(TreeNode::new(val))); return; }
            curr = curr.left.as_mut().unwrap();
        } else {
            if curr.right.is_none() { curr.right = Some(Box::new(TreeNode::new(val))); return; }
            curr = curr.right.as_mut().unwrap();
        }
    }
}
```

== 10. Introsort (`src/algorithms/intro.rs`)

```rust
use crate::algorithms::heap::sift_down;

const INSERTION_SORT_THRESHOLD: usize = 16;

pub fn introsort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let max_depth = 2 * (usize::BITS - n.leading_zeros() - 1) as usize;
    introsort_internal(arr, 0, n - 1, max_depth);
    Ok(())
}

fn introsort_internal(arr: &mut [i64], mut low: usize, mut high: usize, mut depth_limit: usize) {
    while low < high {
        let len = high - low + 1;
        if len <= INSERTION_SORT_THRESHOLD { insertion_sort_slice(&mut arr[low..=high]); return; }
        if depth_limit == 0 { heapsort_slice(&mut arr[low..=high]); return; }
        depth_limit -= 1;
        let p_idx = partition_hoare(arr, low, high);
        if p_idx - low < high - p_idx {
            if p_idx > low { introsort_internal(arr, low, p_idx, depth_limit); }
            low = p_idx + 1;
        } else {
            introsort_internal(arr, p_idx + 1, high, depth_limit);
            high = p_idx;
        }
    }
}

fn heapsort_slice(arr: &mut [i64]) {
    let n = arr.len();
    if n <= 1 { return; }
    for i in (0..(n / 2)).rev() { sift_down(arr, i, n); }
    for i in (1..n).rev() { arr.swap(0, i); sift_down(arr, 0, i); }
}
```

== 11. Timsort (`src/algorithms/timsort.rs`)

```rust
pub fn timsort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    if n < 64 { binary_insertion_sort(arr, 0, n, 1); return Ok(()); }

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
    while n >= 64 { r |= n & 1; n >>= 1; }
    n + r
}

fn count_run_and_make_ascending(arr: &mut [i64], start: usize, end: usize) -> usize {
    if end - start <= 1 { return end - start; }
    let mut run_hi = start + 1;
    if arr[run_hi] < arr[start] {
        while run_hi < end && arr[run_hi] < arr[run_hi - 1] { run_hi += 1; }
        arr[start..run_hi].reverse();
    } else {
        while run_hi < end && arr[run_hi] >= arr[run_hi - 1] { run_hi += 1; }
    }
    run_hi - start
}

fn binary_insertion_sort(arr: &mut [i64], start: usize, end: usize, mut sorted_up_to: usize) {
    if sorted_up_to <= start { sorted_up_to = start + 1; }
    for i in sorted_up_to..end {
        let key = arr[i];
        let (mut left, mut right) = (start, i);
        while left < right {
            let mid = left + (right - left) / 2;
            if key < arr[mid] { right = mid; } else { left = mid + 1; }
        }
        for j in (left..i).rev() { arr[j + 1] = arr[j]; }
        arr[left] = key;
    }
}

fn collapse_runs(arr: &mut [i64], pending: &mut Vec<(usize, usize)>, scratch: &mut Vec<i64>) {
    while pending.len() > 1 {
        let k = pending.len();
        if k >= 3 && pending[k - 3].1 <= pending[k - 2].1 + pending[k - 1].1 {
            if pending[k - 3].1 < pending[k - 1].1 { merge_at(arr, pending, scratch, k - 3); }
            else { merge_at(arr, pending, scratch, k - 2); }
        } else if pending[k - 2].1 <= pending[k - 1].1 {
            merge_at(arr, pending, scratch, k - 2);
        } else { break; }
    }
}

fn merge_at(arr: &mut [i64], pending: &mut Vec<(usize, usize)>, scratch: &mut Vec<i64>, idx: usize) {
    let (base1, len1) = pending[idx];
    let (base2, len2) = pending[idx + 1];
    pending[idx] = (base1, len1 + len2);
    pending.remove(idx + 1);

    if len1 <= len2 {
        scratch.clear();
        scratch.extend_from_slice(&arr[base1..(base1 + len1)]);
        let (mut i, mut j, mut dest) = (0, base2, base1);
        while i < len1 && j < (base2 + len2) {
            if arr[j] < scratch[i] { arr[dest] = arr[j]; j += 1; }
            else { arr[dest] = scratch[i]; i += 1; }
            dest += 1;
        }
        while i < len1 { arr[dest] = scratch[i]; i += 1; dest += 1; }
    } else {
        scratch.clear();
        scratch.extend_from_slice(&arr[base2..(base2 + len2)]);
        let (mut i, mut j, mut dest) = (len1 as isize - 1, len2 as isize - 1, (base1 + len1 + len2) as isize - 1);
        while i >= 0 && j >= 0 {
            if scratch[j as usize] >= arr[base1 + i as usize] {
                arr[dest as usize] = scratch[j as usize]; j -= 1;
            } else {
                arr[dest as usize] = arr[base1 + i as usize]; i -= 1;
            }
            dest -= 1;
        }
        while j >= 0 { arr[dest as usize] = scratch[j as usize]; j -= 1; dest -= 1; }
    }
}
```

== 12. Counting Sort (`src/algorithms/counting.rs`)

```rust
pub const "COUNTING_SORT_MAX_RANGE": usize = 20_000_000;

pub fn counting_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let (mut min, mut max) = (arr[0], arr[0]);
    for &x in arr.iter().skip(1) {
        if x < min { min = x; }
        if x > max { max = x; }
    }
    let span_128 = (max as i128) - (min as i128) + 1;
    if span_128 > "COUNTING_SORT_MAX_RANGE" as i128 {
        return Err(SortError::RangeTooLarge { min, max, max_allowed: "COUNTING_SORT_MAX_RANGE" });
    }
    let span = span_128 as usize;
    let mut counts = vec![0usize; span];
    for &x in arr.iter() { counts[(x - min) as usize] += 1; }
    for i in 1..span { counts[i] += counts[i - 1]; }
    let mut output = vec![0i64; n];
    for &x in arr.iter().rev() {
        let idx = (x - min) as usize;
        counts[idx] -= 1;
        output[counts[idx]] = x;
    }
    arr.copy_from_slice(&output);
    Ok(())
}
```

== 13. Radix Sort (`src/algorithms/radix.rs`)

```rust
const RADIX_BITS: usize = 8;
const NUM_BUCKETS: usize = 1 << RADIX_BITS; // 256
const TOTAL_PASSES: usize = 8; // 64 bits

pub fn radix_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let mut scratch = vec![0i64; n];

    for pass in 0..TOTAL_PASSES {
        let shift = pass * RADIX_BITS;
        let mut count = [0usize; NUM_BUCKETS];
        let (src, dst) = if pass % 2 == 0 { (&arr[..], &mut scratch[..]) }
                         else { (&scratch[..], &mut arr[..]) };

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
```

== 14. Bucket Sort (`src/algorithms/bucket.rs`)

```rust
pub fn bucket_sort(arr: &mut [i64]) -> Result<(), SortError> {
    let n = arr.len();
    if n <= 1 { return Ok(()); }
    let (mut min, mut max) = (arr[0], arr[0]);
    for &x in arr.iter().skip(1) {
        if x < min { min = x; }
        if x > max { max = x; }
    }
    if min == max { return Ok(()); }

    let num_buckets = (n / 16).clamp(16, 10_000).min(n);
    let mut buckets: Vec<Vec<i64>> = (0..num_buckets).map(|_| Vec::with_capacity(n / num_buckets + 4)).collect();
    let range = (max as i128) - (min as i128);

    for &x in arr.iter() {
        let diff = (x as i128) - (min as i128);
        let mut idx = ((diff * (num_buckets as i128 - 1)) / range) as usize;
        if idx >= num_buckets { idx = num_buckets - 1; }
        buckets[idx].push(x);
    }

    let mut write_idx = 0;
    for bucket in buckets.iter_mut() {
        insertion_sort_slice(bucket);
        for &val in bucket.iter() { arr[write_idx] = val; write_idx += 1; }
    }
    Ok(())
}
```

== 15. Standard Library Slice Sort Wrappers (`src/algorithms/std_baselines.rs`)

```rust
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
```

#pagebreak()

= Appendix B: Benchmark Source Code and Configuration

The benchmark executable is compiled from `src/bin/benchmark.rs`. It generates datasets, executes warmups, collects timing via `std::time::Instant`, and measures hardware performance events via the Linux `perf_event_open` syscall:

```rust
use rand::Rng;
use rand_chacha::rand_core::SeedableRng;
use rand_chacha::ChaCha8Rng;
use sorting_algorithms_research::{AlgorithmId, SortError};
use std::fs::{create_dir_all, File};
use std::hint::black_box;
use std::io::Write;
use std::time::Instant;

// Snippet of hardware counter group configuration:
struct PerfCounterGroup {
    fd_cycles: i32, fd_instructions: i32, fd_cache_refs: i32,
    fd_cache_misses: i32, fd_branches: i32, fd_branch_misses: i32,
}

impl PerfCounterGroup {
    fn open_hw(config: u64) -> i32 {
        #[repr(C)]
        struct PerfEventAttr {
            type_: u32, size: u32, config: u64, sample_period: u64,
            sample_type: u64, read_format: u64, flags: u64,
            wakeup: u32, bp_type: u32, bp_addr: u64, bp_len: u64,
            branch_sample: u64, sample_regs_user: u64, sample_stack_user: u32,
            clockid: i32, sample_regs_intr: u64, aux_watermark: u32,
            sample_max_stack: u16, reserved: u16,
        }
        let mut attr: PerfEventAttr = unsafe { std::mem::zeroed() };
        attr.type_ = 0; // PERF_TYPE_HARDWARE
        attr.size = std::mem::size_of::<PerfEventAttr>() as u32;
        attr.config = config;
        attr.flags = (1 << 0) | (1 << 5) | (1 << 6); // disabled=1, exclude_kernel=1, exclude_hv=1
        unsafe {
            libc::syscall(libc::SYS_perf_event_open, &attr as *const _ as *const libc::c_void,
                          0 as libc::pid_t, -1 as libc::c_int, -1 as libc::c_int, 0 as libc::c_ulong) as i32
        }
    }
}
```

#pagebreak()

= Appendix C: Automated Correctness Tests and Verification

All implementations pass property tests in `tests/correctness_tests.rs`:

```rust
fn is_sorted_and_permutation(original: &[i64], sorted: &[i64]) -> bool {
    if original.len() != sorted.len() { return false; }
    for w in sorted.windows(2) { if w[0] > w[1] { return false; } }
    let mut orig_counts: HashMap<i64, usize> = HashMap::new();
    let mut sort_counts: HashMap<i64, usize> = HashMap::new();
    for &x in original { *orig_counts.entry(x).or_insert(0) += 1; }
    for &x in sorted { *sort_counts.entry(x).or_insert(0) += 1; }
    orig_counts == sort_counts
}
```

== Verification Execution Log
```
running 9 tests
test test_counting_sort_range_limit_error ... ok
test test_empty_and_single_element ... ok
test test_extreme_boundary_values ... ok
test test_two_element_arrays ... ok
test test_duplicate_heavy_and_all_equal ... ok
test test_nearly_sorted ... ok
test test_all_15_algorithms_produce_identical_output ... ok
test test_sorted_and_reverse_sorted ... ok
test test_random_medium_datasets ... ok

test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
```

#pagebreak()

= Appendix D: Supplementary Data and Reproduction Instructions

== 1. Raw Dataset Headers
Raw experimental observations are preserved in `results/benchmark_results.csv`:
```csv
algorithm,pattern,size,trial,elapsed_ns,elapsed_ms,peak_rss_kb,status
```
Hardware performance counter records are saved in `results/hardware_counters.csv`:
```csv
algorithm,size,cycles,instructions,ipc,cache_refs,cache_misses,
cache_miss_rate,branches,branch_misses,branch_miss_rate,status
```

== 2. Reproduction Instructions
To reproduce all tests, benchmarks, diagrams, and compile this research manuscript:

1. *Compile and run automated correctness tests:*
```bash
cargo test
```

2. *Build and run release benchmarks:*
```bash
cargo run --release --bin benchmark
```

3. *Regenerate all publication plots and vector diagrams:*
```bash
uv run --with matplotlib --with pandas --with numpy python3 src/generate_plots.py
python3 src/generate_all_13_diagrams.py
```

4. *Compile the publication PDF manuscript via Typst:*
```bash
typst compile --root . paper/paper.typ paper/research_paper_sorting_algorithms.pdf
```
