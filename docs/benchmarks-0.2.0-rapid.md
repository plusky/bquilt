# bquilt 0.2.0: rapid push

Against rapidquilt 0.7.1, bquilt 0.2.0 finished sooner in **165/168 pairs** and had a lower median in **40/40 cases**. [Full results and Linux profiles](benchmarks-0.2.0-tables.md).

Median elapsed time fell by 5.99–56.84%. All 40 medians stayed lower when we dropped any single pair. Splitting by run order changed one result: on x86_64 XFS with 64 pinned workers, rapidquilt had the lower median when it ran first.

The three x86_64 losses occurred on tmpfs with 64 unrestricted workers and on XFS with 16 SMT or 64 pinned workers. In eight additional pairs per case, bquilt won 6, 6 and 8 respectively. These repeats are separate from the primary results.

## Kernel push against rapidquilt

Selected Btrfs hard-link runs. The last number in each case is the worker count. Each cell shows **bquilt / rapidquilt**. CPU and peak RSS come from separate runs.

| Case | Elapsed (s) | CPU (s) | Peak GiB |
| --- | --- | --- | --- |
| x86_64 · Btrfs · Hard links · 1 | 5.609 / 5.966 | 5.780 / 6.220 | 0.880 / 1.740 |
| x86_64 · Btrfs · Hard links · 8 | 1.501 / 1.760 | 6.805 / 9.940 | 1.014 / 1.807 |
| x86_64 · Btrfs · Hard links · 64 | 1.288 / 1.911 | 16.250 / 22.085 | 1.160 / 1.815 |
| ARM64 · Btrfs · Hard links · 1 | 12.023 / 14.160 | 11.010 / 13.035 | 0.897 / 1.959 |
| ARM64 · Btrfs · Hard links · 8 | 4.396 / 8.223 | 15.355 / 20.235 | 1.047 / 1.925 |
| ARM64 · Btrfs · Hard links · 64 | 4.710 / 9.595 | 21.360 / 40.255 | 1.298 / 2.066 |

Of 36 kernel cases, bquilt used less peak memory in 36 and less CPU time in 30. Median peak RSS fell by 35.3–56.4%. The largest relative CPU increase came on x86_64 tmpfs with 64 pinned workers: 17.655 / 12.365 CPU seconds for 0.516 / 0.583 seconds elapsed.

## Comparison with 0.1.5

We reran 0.1.5 alongside 0.2.0. Use these same-session measurements
to compare releases. Host load varies between sessions, so comparing
the primary medians from different release reports can be misleading.

Each pair shows **0.2.0 / 0.1.5**. Changes use unrounded elapsed medians. The kernel comparison used a separate set of runs with eight workers on Btrfs and hard links. Synthetic workers could use any CPU.

| Host | Series | Workers | Elapsed (s) | Change | CPU (s) | Peak MiB |
| --- | --- | --- | --- | --- | --- | --- |
| x86_64 | Kernel | 8 | 1.553 / 1.534 | +1.25% | 6.905 / 6.905 | 1049.494 / 1046.186 |
| x86_64 | Synthetic | 1 free | 0.080 / 0.079 | +1.22% | 0.065 / 0.070 | 5.000 / 6.000 |
| x86_64 | Synthetic | 64 free | 0.041 / 0.041 | +0.09% | 0.200 / 0.200 | 4.000 / 7.010 |
| ARM64 | Kernel | 8 | 4.503 / 4.335 | +3.89% | 14.950 / 14.880 | 1087.742 / 1077.727 |
| ARM64 | Synthetic | 1 free | 0.250 / 0.259 | -3.75% | 0.235 / 0.230 | 4.008 / 5.051 |
| ARM64 | Synthetic | 64 free | 0.096 / 0.097 | -1.16% | 0.380 / 0.400 | 3.008 / 3.051 |

On x86_64, 0.2.0 finished ahead of 0.1.5 in 4/12 kernel rounds; the median paired difference was +16.3 ms.

On ARM64, 0.2.0 finished ahead of 0.1.5 in 3/8 kernel rounds; the median paired difference was +77.9 ms.
Median [minor page faults](benchmarks-0.2.0-tables.md#release-comparisons)
rose from 22,882 to 28,164 on ARM64, a 23% increase.

The x86_64 host swapped in 100 pages during rounds 3, 4 and 7. The ARM64 guest swapped in 61 pages during round 5. Excluding those rounds changes the median slowdown to 1.00% and 7.71%, respectively. We kept all rounds. With only eight ARM64 rounds, the size of the slowdown is uncertain.

## Method

See the [build hashes](benchmarks-0.2.0.md#builds), [kernel inputs](benchmarks.md#kernel-series)
and [commands to reproduce a pair](benchmarks-0.1.3.md#reproducing-a-pair).
For reflinks use `cp -a --reflink=always`. For a dry run add `--dry-run`
on a hard-linked tree.

We tested the native Linux binaries from [CI run 53124151796](https://github.com/plusky/bquilt/actions/runs/53124151796) on a dual EPYC 9354 host with other VMs and a 128-vCPU ThunderX2 guest. We left caches and host settings alone. The x86_64 Btrfs and XFS volumes use different storage.

Each kernel run applied or simulated 67,062 patches to Linux 6.4 with `push -a -F0`. The synthetic series applied 2,000 patches to 200 files (seed 12345). We timed startup through exit on fresh trees with warm inputs, excluding setup, verification and cleanup.

The primary comparison with rapidquilt used four pairs per kernel case
and six per synthetic case. Each program ran first equally often.
The separate release comparison used 12 kernel rounds on x86_64 and
eight on ARM64, plus six pairs per synthetic case on each host.

The four-way kernel repeat rotated 0.2.0, 0.1.5, 0.1.4 and rapidquilt through every position in each four-round block. Separate GNU time runs with `--stats` measured user plus system CPU and peak RSS: two runs per kernel case and program, four for the four-way comparison and six for each synthetic comparison.

We checked **824 trees**, including 48 independent repeat runs. We verified exit status, applied lists, contents, modes and symlink targets. Kernel pushes matched on 88,521 paths, with a separate check for bquilt’s empty mode-0644 file. Dry runs preserved all 85,538 original paths. Synthetic outputs matched on 2,204 paths.
