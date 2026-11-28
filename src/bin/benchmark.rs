use rand::Rng;
use rand_chacha::rand_core::SeedableRng;
use rand_chacha::ChaCha8Rng;
use sorting_algorithms_research::{AlgorithmId, SortError};
use std::fs::{create_dir_all, File};
use std::hint::black_box;
use std::io::Write;
use std::time::Instant;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DatasetPattern {
    Random,
    Sorted,
    Reverse,
    NearlySorted,
    DuplicateHeavy,
    SmallRange,
}

impl DatasetPattern {
    pub const ALL: [DatasetPattern; 6] = [
        DatasetPattern::Random,
        DatasetPattern::Sorted,
        DatasetPattern::Reverse,
        DatasetPattern::NearlySorted,
        DatasetPattern::DuplicateHeavy,
        DatasetPattern::SmallRange,
    ];

    pub fn name(&self) -> &'static str {
        match self {
            DatasetPattern::Random => "random",
            DatasetPattern::Sorted => "sorted",
            DatasetPattern::Reverse => "reverse",
            DatasetPattern::NearlySorted => "nearly_sorted",
            DatasetPattern::DuplicateHeavy => "duplicate_heavy",
            DatasetPattern::SmallRange => "small_range",
        }
    }

    pub fn generate(&self, n: usize, seed: u64) -> Vec<i64> {
        let mut rng = ChaCha8Rng::seed_from_u64(seed);
        match self {
            DatasetPattern::Random => (0..n)
                .map(|_| rng.gen_range(-1_000_000_000i64..=1_000_000_000i64))
                .collect(),
            DatasetPattern::Sorted => (0..n).map(|i| i as i64).collect(),
            DatasetPattern::Reverse => (0..n).rev().map(|i| i as i64).collect(),
            DatasetPattern::NearlySorted => {
                let mut data: Vec<i64> = (0..n).map(|i| i as i64).collect();
                let swaps = (n as f64 * 0.05).max(1.0) as usize;
                for _ in 0..swaps {
                    let i = rng.gen_range(0..n);
                    let j = rng.gen_range(0..n);
                    data.swap(i, j);
                }
                data
            }
            DatasetPattern::DuplicateHeavy => {
                (0..n).map(|_| rng.gen_range(-5i64..=4i64)).collect()
            }
            DatasetPattern::SmallRange => {
                (0..n).map(|_| rng.gen_range(0i64..=1000i64)).collect()
            }
        }
    }
}

struct PerfCounterGroup {
    fd_cycles: i32,
    fd_instructions: i32,
    fd_cache_refs: i32,
    fd_cache_misses: i32,
    fd_branches: i32,
    fd_branch_misses: i32,
}

impl PerfCounterGroup {
    fn open_hw(config: u64) -> i32 {
        #[repr(C)]
        struct PerfEventAttr {
            type_: u32,
            size: u32,
            config: u64,
            sample_period_or_freq: u64,
            sample_type: u64,
            read_format: u64,
            flags: u64,
            wakeup_events_or_watermark: u32,
            bp_type: u32,
            bp_addr_or_config1: u64,
            bp_len_or_config2: u64,
            branch_sample_type: u64,
            sample_regs_user: u64,
            sample_stack_user: u32,
            clockid: i32,
            sample_regs_intr: u64,
            aux_watermark: u32,
            sample_max_stack: u16,
            reserved: u16,
        }

        const PERF_TYPE_HARDWARE: u32 = 0;
        let mut attr: PerfEventAttr = unsafe { std::mem::zeroed() };
        attr.type_ = PERF_TYPE_HARDWARE;
        attr.size = std::mem::size_of::<PerfEventAttr>() as u32;
        attr.config = config;
        attr.flags = (1 << 0) | (1 << 5) | (1 << 6);

        unsafe {
            libc::syscall(
                libc::SYS_perf_event_open,
                &attr as *const _ as *const libc::c_void,
                0 as libc::pid_t,
                -1 as libc::c_int,
                -1 as libc::c_int,
                0 as libc::c_ulong,
            ) as i32
        }
    }

    fn new() -> Option<Self> {
        const PERF_COUNT_HW_CPU_CYCLES: u64 = 0;
        const PERF_COUNT_HW_INSTRUCTIONS: u64 = 1;
        const PERF_COUNT_HW_CACHE_REFERENCES: u64 = 2;
        const PERF_COUNT_HW_CACHE_MISSES: u64 = 3;
        const PERF_COUNT_HW_BRANCH_INSTRUCTIONS: u64 = 4;
        const PERF_COUNT_HW_BRANCH_MISSES: u64 = 5;

        let fd_cycles = Self::open_hw(PERF_COUNT_HW_CPU_CYCLES);
        let fd_instructions = Self::open_hw(PERF_COUNT_HW_INSTRUCTIONS);
        let fd_cache_refs = Self::open_hw(PERF_COUNT_HW_CACHE_REFERENCES);
        let fd_cache_misses = Self::open_hw(PERF_COUNT_HW_CACHE_MISSES);
        let fd_branches = Self::open_hw(PERF_COUNT_HW_BRANCH_INSTRUCTIONS);
        let fd_branch_misses = Self::open_hw(PERF_COUNT_HW_BRANCH_MISSES);

        if fd_cycles > 0 && fd_instructions > 0 && fd_cache_misses > 0 && fd_branch_misses > 0 {
            Some(PerfCounterGroup {
                fd_cycles,
                fd_instructions,
                fd_cache_refs,
                fd_cache_misses,
                fd_branches,
                fd_branch_misses,
            })
        } else {
            for &fd in &[
                fd_cycles,
                fd_instructions,
                fd_cache_refs,
                fd_cache_misses,
                fd_branches,
                fd_branch_misses,
            ] {
                if fd > 0 {
                    unsafe { libc::close(fd) };
                }
            }
            None
        }
    }

    fn start(&self) {
        const PERF_EVENT_IOC_ENABLE: libc::c_ulong = 0x2400;
        const PERF_EVENT_IOC_RESET: libc::c_ulong = 0x2403;
        for &fd in &[
            self.fd_cycles,
            self.fd_instructions,
            self.fd_cache_refs,
            self.fd_cache_misses,
            self.fd_branches,
            self.fd_branch_misses,
        ] {
            if fd > 0 {
                unsafe {
                    libc::ioctl(fd, PERF_EVENT_IOC_RESET, 0);
                    libc::ioctl(fd, PERF_EVENT_IOC_ENABLE, 0);
                }
            }
        }
    }

    fn stop_and_read(&self) -> (u64, u64, u64, u64, u64, u64) {
        const PERF_EVENT_IOC_DISABLE: libc::c_ulong = 0x2401;
        for &fd in &[
            self.fd_cycles,
            self.fd_instructions,
            self.fd_cache_refs,
            self.fd_cache_misses,
            self.fd_branches,
            self.fd_branch_misses,
        ] {
            if fd > 0 {
                unsafe {
                    libc::ioctl(fd, PERF_EVENT_IOC_DISABLE, 0);
                }
            }
        }

        let read_val = |fd: i32| -> u64 {
            if fd <= 0 {
                return 0;
            }
            let mut val: u64 = 0;
            unsafe {
                libc::read(
                    fd,
                    &mut val as *mut _ as *mut libc::c_void,
                    std::mem::size_of::<u64>(),
                );
            }
            val
        };

        (
            read_val(self.fd_cycles),
            read_val(self.fd_instructions),
            read_val(self.fd_cache_refs),
            read_val(self.fd_cache_misses),
            read_val(self.fd_branches),
            read_val(self.fd_branch_misses),
        )
    }
}

impl Drop for PerfCounterGroup {
    fn drop(&mut self) {
        for &fd in &[
            self.fd_cycles,
            self.fd_instructions,
            self.fd_cache_refs,
            self.fd_cache_misses,
            self.fd_branches,
            self.fd_branch_misses,
        ] {
            if fd > 0 {
                unsafe { libc::close(fd) };
            }
        }
    }
}

fn get_peak_rss_kb() -> i64 {
    let mut usage: libc::rusage = unsafe { std::mem::zeroed() };
    let res = unsafe { libc::getrusage(libc::RUSAGE_SELF, &mut usage) };
    if res == 0 {
        usage.ru_maxrss
    } else {
        0
    }
}

fn calculate_statistics(mut samples: Vec<f64>) -> (f64, f64, f64, f64, f64, f64) {
    if samples.is_empty() {
        return (0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let n = samples.len();
    let min = samples[0];
    let max = samples[n - 1];

    let median = if n % 2 == 1 {
        samples[n / 2]
    } else {
        (samples[n / 2 - 1] + samples[n / 2]) / 2.0
    };

    let q1_idx = n / 4;
    let q3_idx = (3 * n) / 4;
    let q1 = samples[q1_idx];
    let q3 = samples[q3_idx];
    let iqr = q3 - q1;

    let mean = samples.iter().sum::<f64>() / n as f64;
    let variance = samples
        .iter()
        .map(|x| (x - mean).powi(2))
        .sum::<f64>()
        / n as f64;
    let stddev = variance.sqrt();

    (median, iqr, mean, stddev, min, max)
}

fn should_skip(algo: AlgorithmId, pattern: DatasetPattern, n: usize) -> Option<&'static str> {
    if algo.is_quadratic() && n > 10_000 {
        if algo == AlgorithmId::InsertionSort
            && (pattern == DatasetPattern::Sorted || pattern == DatasetPattern::NearlySorted)
            && n <= 100_000
        {
            return None;
        } else {
            return Some("EXCLUDED_QUADRATIC_LIMIT");
        }
    }

    if algo == AlgorithmId::TreeSort
        && (pattern == DatasetPattern::Sorted || pattern == DatasetPattern::Reverse)
        && n >= 50_000
    {
        return Some("EXCLUDED_BST_DEGENERACY_O_N2");
    }

    if algo == AlgorithmId::CountingSort && pattern == DatasetPattern::Random {
        return Some("EXCLUDED_RANGE_TOO_LARGE");
    }

    None
}

fn main() {
    println!("==========================================================================");
    println!(" Rust Sorting Algorithms Empirical Benchmark Suite");
    println!(" Rust Edition (rustc 1.100.0, x86_64)");
    println!("==========================================================================");

    create_dir_all("results").expect("Failed to create results directory");

    let raw_csv_path = "results/benchmark_results.csv";
    let summary_csv_path = "results/benchmark_summary.csv";
    let hardware_csv_path = "results/hardware_counters.csv";

    let mut raw_file = File::create(raw_csv_path).expect("Cannot create benchmark_results.csv");
    let mut summary_file =
        File::create(summary_csv_path).expect("Cannot create benchmark_summary.csv");
    let mut hw_file = File::create(hardware_csv_path).expect("Cannot create hardware_counters.csv");

    writeln!(
        raw_file,
        "algorithm,pattern,size,trial,elapsed_ns,elapsed_ms,peak_rss_kb,status"
    )
    .unwrap();
    writeln!(
        summary_file,
        "algorithm,pattern,size,trials,median_ms,iqr_ms,mean_ms,stddev_ms,min_ms,max_ms,status"
    )
    .unwrap();
    writeln!(
        hw_file,
        "algorithm,size,cycles,instructions,ipc,cache_refs,cache_misses,cache_miss_rate,branches,branch_misses,branch_miss_rate,status"
    )
    .unwrap();

    let sizes: &[usize] = &[100, 1_000, 10_000, 100_000, 1_000_000];
    let num_trials = 7;
    let base_seed = 20261116u64;

    println!(
        "\n[Phase 1] Running Runtime Benchmarks across {} algorithms, {} sizes, {} patterns...",
        AlgorithmId::ALL.len(),
        sizes.len(),
        DatasetPattern::ALL.len()
    );

    for &size in sizes {
        println!("\n>>> Benchmarking Input Size N = {} <<<", size);
        for &pattern in &DatasetPattern::ALL {
            let seed = base_seed + (size as u64) * 31 + (pattern as usize as u64) * 1009;
            let dataset = pattern.generate(size, seed);

            for &algo in &AlgorithmId::ALL {
                if let Some(reason) = should_skip(algo, pattern, size) {
                    writeln!(
                        summary_file,
                        "{},{},{},0,0.000000,0.000000,0.000000,0.000000,0.000000,0.000000,{}",
                        algo.name(),
                        pattern.name(),
                        size,
                        reason
                    )
                    .unwrap();
                    continue;
                }

                {
                    let mut warmup_data = dataset.clone();
                    let _ = black_box(algo.execute(black_box(&mut warmup_data)));
                }

                let mut trial_ms: Vec<f64> = Vec::with_capacity(num_trials);

                for trial in 1..=num_trials {
                    let mut arr = dataset.clone();
                    let start = Instant::now();
                    let res = algo.execute(black_box(&mut arr));
                    let elapsed = start.elapsed();
                    let elapsed_ns = elapsed.as_nanos();
                    let elapsed_ms = elapsed.as_secs_f64() * 1000.0;
                    let peak_rss = get_peak_rss_kb();

                    let status = match res {
                        Ok(()) => "OK",
                        Err(SortError::RangeTooLarge { .. }) => "ERR_RANGE_TOO_LARGE",
                        Err(SortError::InvalidBucketRange) => "ERR_INVALID_BUCKET",
                        Err(SortError::AllocationFailure(_)) => "ERR_ALLOCATION_FAIL",
                    };

                    if res.is_ok() {
                        debug_assert!(arr.windows(2).all(|w| w[0] <= w[1]));
                    }

                    trial_ms.push(elapsed_ms);

                    writeln!(
                        raw_file,
                        "{},{},{},{},{},{:.6},{},{}",
                        algo.name(),
                        pattern.name(),
                        size,
                        trial,
                        elapsed_ns,
                        elapsed_ms,
                        peak_rss,
                        status
                    )
                    .unwrap();
                }

                let (median, iqr, mean, stddev, min, max) = calculate_statistics(trial_ms);
                writeln!(
                    summary_file,
                    "{},{},{},{},{:.6},{:.6},{:.6},{:.6},{:.6},{:.6},OK",
                    algo.name(),
                    pattern.name(),
                    size,
                    num_trials,
                    median,
                    iqr,
                    mean,
                    stddev,
                    min,
                    max
                )
                .unwrap();

                if size >= 10_000 {
                    println!(
                        "  [{:>26}] {:>14} | N={:>7}: median = {:>10.3} ms | IQR = {:>8.3} ms",
                        algo.name(),
                        pattern.name(),
                        size,
                        median,
                        iqr
                    );
                }
            }
        }
    }

    println!("\n[Phase 2] Profiling Linux Hardware Performance Counters (PMU) at N = 100,000...");
    let pmu_size = 100_000;
    let pmu_seed = 987654321u64;
    let pmu_data = DatasetPattern::Random.generate(pmu_size, pmu_seed);

    if let Some(perf) = PerfCounterGroup::new() {
        println!("  -> Linux PMU initialized successfully via perf_event_open.");
        for &algo in &AlgorithmId::ALL {
            if algo.is_quadratic() || algo == AlgorithmId::CountingSort {
                continue;
            }

            let mut arr = pmu_data.clone();
            perf.start();
            let _ = black_box(algo.execute(black_box(&mut arr)));
            let (cycles, instructions, cache_refs, cache_misses, branches, branch_misses) =
                perf.stop_and_read();

            let ipc = if cycles > 0 {
                instructions as f64 / cycles as f64
            } else {
                0.0
            };
            let cache_miss_rate = if cache_refs > 0 {
                cache_misses as f64 / cache_refs as f64 * 100.0
            } else {
                0.0
            };
            let branch_miss_rate = if branches > 0 {
                branch_misses as f64 / branches as f64 * 100.0
            } else {
                0.0
            };

            writeln!(
                hw_file,
                "{},{},{},{},{:.4},{},{},{:.2}%,{},{},{:.2}%,OK",
                algo.name(),
                pmu_size,
                cycles,
                instructions,
                ipc,
                cache_refs,
                cache_misses,
                cache_miss_rate,
                branches,
                branch_misses,
                branch_miss_rate
            )
            .unwrap();

            println!(
                "  [{:>26}] Cycles: {:>11} | IPC: {:>5.2} | L1/LLC Miss: {:>6.2}% | Branch Miss: {:>5.2}%",
                algo.name(),
                cycles,
                ipc,
                cache_miss_rate,
                branch_miss_rate
            );
        }
    } else {
        println!("  -> [Note] PMU performance counters restricted by kernel security policy (perf_event_open unavailable). Documented in reproduction notes.");
        writeln!(
            hw_file,
            "ALL,100000,0,0,0.0,0,0,0.0%,0,0,0.0%,UNAVAILABLE_PERF_RESTRICTION"
        )
        .unwrap();
    }

    println!("\n==========================================================================");
    println!(" Benchmark Suite Completed Successfully!");
    println!(" Raw per-trial records:   {}", raw_csv_path);
    println!(" Cell summary statistics: {}", summary_csv_path);
    println!(" Hardware PMU telemetry:  {}", hardware_csv_path);
    println!("==========================================================================");
}
