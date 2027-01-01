# bquilt 0.2.0 benchmarks

## Rapid push

On the Linux kernel and synthetic series, bquilt finished sooner than
rapidquilt 0.7.1 in **165 of 168 pairs**. Across 40 configurations,
median elapsed time was 5.99–56.84% lower. In the 36 kernel cases,
median peak RSS was 35.3–56.4% lower. Six cases used more CPU time.

The eight-worker kernel push on Btrfs took longer than in 0.1.5:
1.553 vs 1.534 seconds on x86_64 and 4.503 vs 4.335 seconds on ARM64.
The ARM64 estimate is sensitive to which rounds are included.

See [rapid push results and methodology](benchmarks-0.2.0-rapid.md)
for the comparison with 0.1.5, the effect of swap activity and the
checks on all 824 trees. The [full tables](benchmarks-0.2.0-tables.md)
include the timing ranges, CPU, peak RSS and Linux profiles.

## Builds

We tested the Linux executables from [CI run 53124151796](https://github.com/plusky/bquilt/actions/runs/53124151796)
at [6246a67](https://github.com/plusky/bquilt/commit/6246a675ffaedbb25737014e3f3869b875dfd985).
The test suite profiles below use local builds.

| Architecture | Executable SHA-256 |
|---|---|
| ARM64 | `6df4b48785bfcd481b05964a0cc521ec8b94f80e7d536f1d6f062de383bd0481` |
| x86_64 | `e867d88128163991ea4296ff6565ba0ef6dbb2c565737c8b2156987ee766d608` |

## Editable stacks

On ARM64, repeated serial pushes took 1.09–1.21% less time than in 0.1.5.
Rapid push on the same independent files took 6.37% longer than in 0.1.5
and 30.43% less time than rapidquilt. On the series with 21,504 hunks,
rapid push took 4.93% longer than rapidquilt in the repeat run, with
less than half the peak RSS.

See [ordinary commands](benchmarks-0.2.0-stacks.md#ordinary-commands)
and [selective refresh](benchmarks-0.2.0-stacks.md#cost-of-selective-refresh)
for all 726 invocations, including output checks and separate resource runs.

## Test suite profiles

### GNU quilt

The timing run includes 1,371 [public command checks](compatibility.md#reference-tests),
190 helper checks and 38 wrapper checks. GNU quilt 0.69 passed all 1,599.
Both bquilt versions passed 1,595, with the same four differences in
`delete.test`. Both returned identical exit codes for all 714 quilt
invocations.

On ARM64 we rotated the three builds on CPUs 120–127 for three ordinary
runs and three separate monitored runs each. The figures are medians.
Full runs include the runner and helpers. Command rows sum overlapping
intervals across four workers and take the largest individual peak RSS
per run.

| Scope | Build | Elapsed (s) | CPU (s) | Minor / major faults | Peak RSS (KiB) |
|---|---|---:|---:|---:|---:|
| Full suite | GNU 0.69 | 29.928 | 101.069 | 6,529,772 / 24 | 13,472 |
| Full suite | 0.1.5 | 7.256 | 14.590 | 779,290 / 2 | 13,472 |
| Full suite | 0.2.0 | 7.256 | 14.648 | 776,924 / 4 | 13,472 |
| 714 commands | GNU 0.69 | 79.737 | 88.247 | 5,826,673 / 22 | 9,264 |
| 714 commands | 0.1.5 | 2.981 | 2.753 | 91,880 / 1 | 4,224 |
| 714 commands | 0.2.0 | 2.918 | 2.715 | 89,704 / 2 | 4,212 |

The full-suite medians for the two bquilt builds differed by 0.26 ms.
Across the 714 commands, 0.2.0 used 1.4% less CPU time and incurred
2.4% fewer minor faults.

### Blood

We ran `blood test --engine native --release --slowest 20 --json` on
ARM64 CPUs 64–71 with eight jobs, eight threads, `BLOOD_CPU=generic` and
`BLOOD_NO_VERDICT_CACHE=1`. After one warm-up per build we alternated
the order over eight timing pairs and four separate `wait4` pairs with
`BLOOD_TEST_PROFILE=1`. All selected tests ran and passed each time.

| Tests | Build | Elapsed (s) | CPU (s) | Minor / major faults | Peak RSS (KiB) |
|---|---|---:|---:|---:|---:|
| 358 | 0.1.5 | 3.352 | 7.497 | 130,662 / 1 | 180,932 |
| 364 | 0.2.0 | 3.309 | 7.818 | 140,357 / 0 | 190,436 |

The 0.2.0 suite finished sooner in seven of eight pairs. Median elapsed
time fell 1.3%, CPU time rose 4.3% and peak RSS rose 5.3%. Both the test
count and the compiler changed: 0.1.5 used Blood 0.0.28 and 0.2.0 used
Blood 0.0.30.
