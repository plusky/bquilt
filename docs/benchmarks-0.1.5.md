# bquilt 0.1.5 benchmarks

On the Linux kernel and synthetic series, bquilt took **5.3–59.8%
less time** than rapidquilt 0.7.1 by median across 40 configurations.
It finished sooner in **167 of 168 pairs**. In the [comparison with
0.1.4](#comparison-with-earlier-releases), the eight-worker kernel
push changed by less than 0.5% on each machine.

For editable stacks, [selective refresh](#cost-of-selective-refresh)
used up to 98,340 KiB of memory on the series tested. We also measured
[ordinary commands](#ordinary-commands) and the [GNU quilt and Blood
test suites](#test-suite-profiles).

## Rapid push

We tested the Linux executables from [CI run 52848315586](https://github.com/plusky/bquilt/actions/runs/52848315586)
on [the same machines as 0.1.4](benchmarks-0.1.4.md#builds-and-machines).
The reference was the same native build of rapidquilt 0.7.1 on each
machine. The dual EPYC 9354 host ran other VMs during testing. Its
Btrfs and XFS volumes use different storage. The ARM64 machine was
a 128-vCPU ThunderX2 guest. We left caches and host settings alone.

| Executable | SHA-256 |
|---|---|
| bquilt 0.1.5, x86_64 | `80152cccc2d65c67eac417f12e2e28fbba9bedb20d2e3a773842fc960f5cb35b` |
| bquilt 0.1.5, ARM64 | `4e7e65426f0af06b11d210821b9c782630092684f84cc4fe4560af16b7190882` |

Each kernel run applied or simulated [67,062 patches to Linux 6.4](benchmarks.md#kernel-series)
using `push -a -F0` with a top-level `series`. To repeat a pair, follow
the [hard-link example](benchmarks-0.1.3.md#reproducing-a-pair).
For reflinks use `cp -a --reflink=always`. For a dry run add `--dry-run`
on a hard-linked tree.

We timed each process from startup through exit on a fresh tree with
warm input files. Creating the tree, checking it, removing it and any
later writeback were outside the timer. We checked exit status, the
applied list, modes, file contents and symlink targets on every run.
Both programs had to agree on 88,521 paths. We separately checked the
empty mode-0644 file [created by a mode-only patch](benchmarks-0.1.4.md#rapid-push)
in bquilt. Dry runs had to leave all 85,538 original paths unchanged.

The tables give median seconds (minimum–maximum). Each kernel case
used four pairs. bquilt ran first in pairs 2 and 3. A win means bquilt
finished sooner in that pair. We computed percentages from unrounded
medians. Resource figures come from separate runs.

With N workers we allowed CPUs 0 through N−1. `16 SMT` uses CPUs
0–7 and 64–71 on eight x86_64 cores. `free` allows all 128 CPUs.
`Default` allows all CPUs and omits `--threads`.

### x86_64

On Btrfs with hard links, increasing the worker count from one to
eight cut median time from 4.556 to 1.319 s. Going from eight to 64
saved another 67 ms. In the separate Linux profiles, CPU time more
than doubled between eight and 64 workers.

On tmpfs with 16 pinned cores, bquilt took 27 ms longer than
rapidquilt in the fourth pair. bquilt finished sooner in all eight
additional pairs. Across those eight, bquilt's median was 0.426 s
and rapidquilt's was 0.505 s. The table keeps the first four pairs.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.556 (4.534–4.610) | 4.974 (4.849–5.008) | 4/4 |
| Btrfs | Hard links | 8 | 1.319 (1.297–1.412) | 1.563 (1.508–1.607) | 4/4 |
| Btrfs | Hard links | 16 SMT | 1.280 (1.264–1.299) | 1.704 (1.624–1.759) | 4/4 |
| Btrfs | Hard links | 16 | 1.276 (1.256–1.418) | 1.772 (1.699–1.890) | 4/4 |
| Btrfs | Hard links | 64 | 1.252 (1.250–1.285) | 1.887 (1.871–1.959) | 4/4 |
| Btrfs | Hard links | 64 free | 1.230 (1.197–1.239) | 1.849 (1.781–1.903) | 4/4 |
| Btrfs | Hard links | Default | 1.240 (1.239–1.315) | 1.961 (1.931–1.965) | 4/4 |
| Btrfs | Reflinks | 64 free | 1.987 (1.915–2.037) | 2.764 (2.750–2.792) | 4/4 |
| Btrfs | Dry run | 64 free | 0.346 (0.332–0.351) | 0.442 (0.431–0.446) | 4/4 |
| tmpfs | Hard links | 1 | 2.756 (2.750–2.774) | 3.286 (3.276–3.296) | 4/4 |
| tmpfs | Hard links | 8 | 0.582 (0.577–0.585) | 0.678 (0.672–0.682) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.443 (0.436–0.446) | 0.526 (0.520–0.527) | 4/4 |
| tmpfs | Hard links | 16 | 0.490 (0.443–0.558) | 0.629 (0.531–0.683) | 3/4 |
| tmpfs | Hard links | 64 | 0.456 (0.440–0.467) | 0.559 (0.554–0.569) | 4/4 |
| tmpfs | Hard links | 64 free | 0.438 (0.416–0.456) | 0.514 (0.507–0.515) | 4/4 |
| tmpfs | Hard links | Default | 0.444 (0.398–0.461) | 0.610 (0.585–0.655) | 4/4 |
| tmpfs | Dry run | 1 | 1.980 (1.963–1.989) | 2.342 (2.338–2.450) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.350 (0.345–0.354) | 0.431 (0.425–0.439) | 4/4 |
| tmpfs | Dry run | 64 | 0.358 (0.348–0.372) | 0.493 (0.473–0.502) | 4/4 |
| tmpfs | Dry run | 64 free | 0.329 (0.307–0.343) | 0.448 (0.430–0.458) | 4/4 |
| XFS | Hard links | 16 SMT | 0.499 (0.492–0.506) | 0.614 (0.601–0.778) | 4/4 |
| XFS | Hard links | 64 | 0.471 (0.455–0.475) | 0.590 (0.532–0.623) | 4/4 |

### ARM64

On Btrfs, 16 pinned workers gave the lowest median time with hard
links. On tmpfs, moving from 16 to 64 pinned workers cut another
quarter off the median time. On this machine bquilt finished sooner
in all 56 kernel pairs.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 12.022 (11.989–12.463) | 13.655 (13.405–13.798) | 4/4 |
| Btrfs | Hard links | 8 | 4.723 (4.566–4.880) | 7.763 (7.383–8.237) | 4/4 |
| Btrfs | Hard links | 16 | 4.379 (4.127–4.435) | 8.448 (7.894–8.651) | 4/4 |
| Btrfs | Hard links | 64 | 4.548 (4.212–4.787) | 9.516 (9.217–9.834) | 4/4 |
| Btrfs | Hard links | 64 free | 4.520 (4.281–5.099) | 11.247 (10.701–11.601) | 4/4 |
| Btrfs | Reflinks | 64 free | 5.652 (5.538–5.790) | 13.254 (12.909–14.088) | 4/4 |
| Btrfs | Dry run | 64 free | 0.508 (0.490–0.520) | 1.029 (1.015–1.101) | 4/4 |
| tmpfs | Hard links | 1 | 8.109 (8.030–8.140) | 9.358 (9.289–9.382) | 4/4 |
| tmpfs | Hard links | 8 | 1.397 (1.388–1.423) | 1.988 (1.858–2.076) | 4/4 |
| tmpfs | Hard links | 16 | 0.864 (0.857–0.882) | 1.384 (1.303–1.427) | 4/4 |
| tmpfs | Hard links | 64 | 0.648 (0.635–0.670) | 1.135 (1.098–1.196) | 4/4 |
| tmpfs | Dry run | 1 | 5.639 (5.625–5.685) | 5.953 (5.868–5.991) | 4/4 |
| tmpfs | Dry run | 16 | 0.654 (0.642–0.672) | 1.079 (1.026–1.125) | 4/4 |
| tmpfs | Dry run | 64 | 0.487 (0.485–0.492) | 0.988 (0.955–1.119) | 4/4 |

### Synthetic series

We also applied [2,000 patches to 200 files](benchmarks.md#generating-the-synthetic-series)
on Btrfs with hard links and seed 12345. Both programs could use all
128 CPUs. Each ran first in three of six pairs. We verified all 2,204
paths in each result.

| Host | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---:|---:|---:|
| x86_64 | 1 free | 0.082 (0.081–0.082) | 0.126 (0.111–0.127) | 6/6 |
| x86_64 | 64 free | 0.041 (0.040–0.042) | 0.070 (0.065–0.073) | 6/6 |
| ARM64 | 1 free | 0.255 (0.248–0.264) | 0.319 (0.316–0.390) | 6/6 |
| ARM64 | 64 free | 0.095 (0.091–0.103) | 0.180 (0.172–0.183) | 6/6 |

Across the kernel and synthetic series, bquilt won 84 of 84 pairs
when it ran first and 83 of 84 when it ran second. Every median
remained lower when we split the pairs by order and when we dropped
any single pair. These results cover the two machines tested.

### Comparison with earlier releases

We repeated the eight-worker kernel push on Btrfs with hard links and
CPUs 0–7. The four programs ran in each position once per block of
four rounds. Each program followed every other program once per block.
We timed 12 rounds on x86_64 and eight on ARM64. For the synthetic
series we ran six new pairs against 0.1.4. We measured resources in
four further kernel rounds and six separate synthetic pairs.

On x86_64, 0.1.5 took **0.45% longer** than 0.1.4 by median on the
kernel series and finished sooner in five of 12 rounds. The host
swapped out four pages during the fastest 0.1.4 run. Omitting that
round would reduce the difference to 0.24%. We kept all rounds.

On ARM64, 0.1.5 took **0.30% less time** by median and finished sooner
in four of eight rounds. The median of the paired differences went
the other way: 0.1.5 took 22 ms longer. On both machines the median
favored whichever bquilt version ran first relative to the other.
These runs show no consistent speed change between the releases.

In the separate kernel runs against 0.1.4, CPU time rose 0.25% on
x86_64 and 1.55% on ARM64. Peak RSS rose 0.50% and 1.25% respectively.
The one-worker synthetic series on ARM64 used 1,020 KiB more peak
memory. Its slowest 0.1.5 run took 392 ms against a median of 253 ms.

| Host | Series | Workers | Build | Elapsed (s) | CPU (s) | Peak KiB | Minor faults | Major faults |
|---|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Kernel | 8 | 0.1.5 | 1.344 (1.296–1.392) | 5.950 | 1,081,114 | 247,584.5 | 1 |
| x86_64 | Kernel | 8 | 0.1.4 | 1.338 (1.287–1.371) | 5.935 | 1,075,714 | 241,857 | 0 |
| x86_64 | Kernel | 8 | 0.1.3 | 1.334 (1.285–1.369) | 5.780 | 1,094,980 | 241,706 | 0 |
| x86_64 | Kernel | 8 | rapidquilt | 1.573 (1.448–1.649) | 8.585 | 1,916,126 | 431,605.5 | 0 |
| x86_64 | Synthetic | 1 free | 0.1.5 | 0.078 (0.078–0.079) | 0.070 | 6,144 | 754.5 | 0 |
| x86_64 | Synthetic | 1 free | 0.1.4 | 0.082 (0.080–0.083) | 0.075 | 6,144 | 753 | 0 |
| x86_64 | Synthetic | 64 free | 0.1.5 | 0.041 (0.040–0.046) | 0.200 | 27,518 | 3,009.5 | 0.5 |
| x86_64 | Synthetic | 64 free | 0.1.4 | 0.041 (0.039–0.042) | 0.200 | 27,954 | 2,986.5 | 0 |
| ARM64 | Kernel | 8 | 0.1.5 | 4.756 (4.600–5.149) | 15.715 | 1,122,004 | 10,664 | 0 |
| ARM64 | Kernel | 8 | 0.1.4 | 4.770 (4.308–5.218) | 15.475 | 1,108,100 | 10,985.5 | 0 |
| ARM64 | Kernel | 8 | 0.1.3 | 4.781 (4.153–5.127) | 15.465 | 1,109,048 | 11,009.5 | 0 |
| ARM64 | Kernel | 8 | rapidquilt | 8.154 (7.107–8.512) | 20.280 | 2,270,010 | 12,062.5 | 0 |
| ARM64 | Synthetic | 1 free | 0.1.5 | 0.253 (0.250–0.392) | 0.230 | 5,168 | 721 | 0 |
| ARM64 | Synthetic | 1 free | 0.1.4 | 0.257 (0.252–0.263) | 0.235 | 4,148 | 721 | 0 |
| ARM64 | Synthetic | 64 free | 0.1.5 | 0.093 (0.089–0.099) | 0.400 | 4,152 | 3,119.5 | 0 |
| ARM64 | Synthetic | 64 free | 0.1.4 | 0.095 (0.091–0.104) | 0.410 | 4,204 | 3,071.5 | 0 |

## Rapid push resource use

We ran each kernel configuration twice per program and each synthetic
configuration six times under GNU time with `--stats`. The figures
are medians for **bquilt / rapidquilt**. CPU time adds user and system
time, each reported to 0.01 s. Small differences on the synthetic
series can fall below that precision. Peak RSS is the maximum resident
set per run. Minor and major faults are counts.

On the kernel series, median peak RSS was **36.6–58.8% lower** than
rapidquilt in all 36 configurations. CPU time fell in 30 and minor
faults fell in 33. With one worker on ARM64, bquilt incurred about
three times as many minor faults in all three cases. On the synthetic
series with 64 workers on ARM64, minor faults rose 1.5%. Across the
144 kernel runs in this table, GNU time recorded 19 major faults in
eight x86_64 bquilt runs and none in the other runs.

On x86_64, six configurations with 64 workers used **22–43% more CPU**
than rapidquilt. For example, on tmpfs with hard links and 64 pinned
workers, bquilt took 0.456 s against 0.559 s but used 16.33 CPU seconds
against 12.81. With 16 pinned workers bquilt used 3.885 CPU seconds
and took 0.490 s.

| Host | Tree | Workers | CPU (s) | Peak GiB | Minor faults | Major faults |
|---|---|---|---:|---:|---:|---:|
| x86_64 | Btrfs · Hard links | 1 | 4.470 / 4.910 | 0.883 / 1.783 | 183,746.5 / 420,341.5 | 0 / 0 |
| x86_64 | Btrfs · Hard links | 8 | 5.970 / 8.645 | 1.047 / 1.826 | 243,824.5 / 429,340 | 0.5 / 0 |
| x86_64 | Btrfs · Hard links | 16 SMT | 6.840 / 12.105 | 1.078 / 1.852 | 249,323 / 440,811.5 | 2 / 0 |
| x86_64 | Btrfs · Hard links | 16 | 6.315 / 12.145 | 1.075 / 1.848 | 233,882.5 / 427,188.5 | 2 / 0 |
| x86_64 | Btrfs · Hard links | 64 | 14.765 / 19.955 | 1.237 / 2.014 | 198,029.5 / 366,667.5 | 0 / 0 |
| x86_64 | Btrfs · Hard links | 64 free | 15.450 / 21.775 | 1.229 / 2.009 | 187,723.5 / 388,563 | 0 / 0 |
| x86_64 | Btrfs · Hard links | Default | 15.070 / 28.370 | 1.224 / 2.153 | 192,390 / 427,216.5 | 0.5 / 0 |
| x86_64 | Btrfs · Reflinks | 64 free | 12.600 / 23.400 | 1.239 / 1.956 | 202,166.5 / 412,745 | 0 / 0 |
| x86_64 | Btrfs · Dry run | 64 free | 12.305 / 10.070 | 1.220 / 1.978 | 202,090.5 / 412,054.5 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 1 | 2.690 / 3.260 | 0.883 / 1.783 | 183,526 / 421,977 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 8 | 3.450 / 3.820 | 1.020 / 1.825 | 227,500.5 / 427,992.5 | 3 / 0 |
| x86_64 | tmpfs · Hard links | 16 SMT | 4.360 / 4.890 | 1.073 / 1.843 | 243,141 / 442,042 | 0.5 / 0 |
| x86_64 | tmpfs · Hard links | 16 | 3.885 / 4.100 | 1.075 / 1.846 | 229,278 / 428,303.5 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 64 | 16.330 / 12.810 | 1.245 / 2.007 | 189,730.5 / 370,530 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 64 free | 16.870 / 12.625 | 1.235 / 1.961 | 200,047 / 384,666 | 0 / 0 |
| x86_64 | tmpfs · Hard links | Default | 16.320 / 19.335 | 1.216 / 2.123 | 202,490 / 421,976.5 | 1 / 0 |
| x86_64 | tmpfs · Dry run | 1 | 1.950 / 2.310 | 0.841 / 1.783 | 166,941.5 / 420,112.5 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 16 SMT | 3.365 / 3.665 | 1.092 / 1.846 | 247,823 / 442,788 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 64 | 11.815 / 8.255 | 1.252 / 1.997 | 194,928 / 380,135.5 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 64 free | 12.630 / 9.225 | 1.204 / 1.962 | 207,247 / 385,614 | 0 / 0 |
| x86_64 | XFS · Hard links | 16 SMT | 5.230 / 6.015 | 1.073 / 1.847 | 242,352 / 439,332 | 0 / 0 |
| x86_64 | XFS · Hard links | 64 | 15.360 / 11.785 | 1.233 / 2.035 | 204,839 / 374,743.5 | 0 / 0 |
| ARM64 | Btrfs · Hard links | 1 | 11.855 / 12.795 | 0.896 / 2.072 | 8,285.5 / 2,668.5 | 0 / 0 |
| ARM64 | Btrfs · Hard links | 8 | 15.620 / 20.780 | 1.040 / 2.162 | 11,162.5 / 11,479.5 | 0 / 0 |
| ARM64 | Btrfs · Hard links | 16 | 15.975 / 23.095 | 1.102 / 2.187 | 10,816 / 22,893.5 | 0 / 0 |
| ARM64 | Btrfs · Hard links | 64 | 22.315 / 41.150 | 1.318 / 2.350 | 11,093.5 / 59,787 | 0 / 0 |
| ARM64 | Btrfs · Hard links | 64 free | 22.310 / 50.050 | 1.312 / 2.359 | 10,955 / 58,133 | 0 / 0 |
| ARM64 | Btrfs · Reflinks | 64 free | 23.880 / 52.080 | 1.309 / 2.343 | 11,269.5 / 56,951 | 0 / 0 |
| ARM64 | Btrfs · Dry run | 64 free | 13.660 / 19.545 | 1.300 / 2.337 | 11,019.5 / 59,582 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 1 | 8.185 / 9.355 | 0.896 / 2.074 | 8,093 / 2,658 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 8 | 9.045 / 11.440 | 1.069 / 2.157 | 10,470 / 13,042.5 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 16 | 9.750 / 13.840 | 1.123 / 2.192 | 10,697 / 21,059 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 64 | 21.465 / 25.150 | 1.306 / 2.354 | 11,184 / 59,047 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 1 | 5.665 / 5.805 | 0.855 / 2.073 | 8,228 / 2,650.5 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 16 | 7.215 / 9.865 | 1.117 / 2.184 | 10,970.5 / 22,526 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 64 | 14.215 / 18.370 | 1.304 / 2.345 | 11,050.5 / 57,251 | 0 / 0 |
| x86_64 | Synthetic | 1 free | 0.070 / 0.075 | 0.006 / 0.093 | 754.5 / 3,561 | 0 / 0 |
| x86_64 | Synthetic | 64 free | 0.200 / 0.990 | 0.018 / 0.236 | 3,102 / 19,985.5 | 0 / 0 |
| ARM64 | Synthetic | 1 free | 0.230 / 0.300 | 0.005 / 0.092 | 721.5 / 2,137.5 | 0 / 0 |
| ARM64 | Synthetic | 64 free | 0.400 / 2.280 | 0.004 / 0.326 | 3,179 / 3,131.5 | 0 / 0 |

### Linux profiles

In two more pairs per case we collected [hardware counters](benchmarks.md#linux-counters)
in user space and sampled scheduling every 15 ms. CPU seconds include
system time. Instructions and cycles are in billions. Queue seconds
sum the time runnable threads spent waiting for a CPU. The sampler
ran outside the worker CPU mask when possible. Hardware counters ran
for 100% of their enabled time. Thread samples covered 94.5–100% of
CPU time. Each cell shows **bquilt / rapidquilt**.

| Host | FS | Tree | Workers | CPU (s) | Instructions (B) | Cycles (B) | Branch misses (%) | Queue (s) |
|---|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 8 | 6.23 / 8.93 | 6.51 / 6.37 | 4.38 / 4.48 | 2.74 / 3.65 | 0.05 / 0.09 |
| x86_64 | Btrfs | Hard links | 64 | 14.90 / 21.09 | 6.60 / 6.59 | 6.45 / 6.20 | 2.86 / 3.79 | 0.28 / 1.29 |
| x86_64 | tmpfs | Hard links | 64 | 16.43 / 9.80 | 6.57 / 6.56 | 6.42 / 5.66 | 2.83 / 3.61 | 0.43 / 2.15 |
| x86_64 | tmpfs | Hard links | 64 free | 16.87 / 13.27 | 6.58 / 6.60 | 6.59 / 6.29 | 2.83 / 3.61 | 0.22 / 0.11 |
| x86_64 | tmpfs | Dry run | 16 SMT | 3.42 / 3.66 | 6.38 / 5.45 | 5.44 / 4.72 | 2.70 / 2.84 | 0.05 / 0.05 |
| x86_64 | XFS | Hard links | 64 | 16.24 / 10.88 | 6.57 / 6.55 | 6.51 / 5.76 | 2.85 / 3.68 | 0.54 / 1.98 |
| ARM64 | Btrfs | Hard links | 64 | 31.44 / 61.21 | 6.82 / 6.92 | 13.82 / 15.92 | 5.15 / 8.04 | 1.25 / 4.04 |
| ARM64 | Btrfs | Dry run | 64 free | 13.79 / 20.48 | 6.68 / 5.86 | 13.43 / 12.79 | 4.90 / 5.54 | 0.41 / 0.80 |
| ARM64 | tmpfs | Hard links | 64 | 20.48 / 26.20 | 6.79 / 6.90 | 13.59 / 15.34 | 4.88 / 7.61 | 0.20 / 1.11 |
| ARM64 | tmpfs | Dry run | 16 | 7.12 / 9.97 | 6.61 / 5.58 | 9.24 / 9.97 | 4.73 / 5.39 | 0.03 / 0.68 |

In total we verified **792 trees** for the native rapid comparisons:
336 for the primary timings, 16 for the tmpfs repeat, 80 for the
four-way kernel repeat, 48 for synthetic timings against 0.1.4,
272 under GNU time and 40 for the Linux profiles.

## Cost of selective refresh

`check --refresh-plan --json` took **2.58–3.25 times** as long as
`check --json` on three clean series. It verifies a second replay at
zero fuzz even when no patch needs rewriting. If you only need
to know whether the patches apply, use `check`.

Our first comparison used `bquilt --quilt push -a -q --transactional`
and `bquilt push -a --refresh-only PATCH`. We selected `p0256.patch`
on the first two series and `p0096.patch` on the third. The selected
push took **1.36–1.76 times** as long as the quiet transactional push.
This includes the cost of printing file names: `--refresh-only` rejects
`-q`. With 21,504 hunks, peak RSS rose from 4,132 to 98,340 KiB.
All selected patches matched exactly, so these figures exclude the
cost of publishing changed patch sources.

| Series | Command | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB |
|---|---|---:|---:|---:|---:|
| Independent | JSON check | 92.4 | 85 | 4,704.5 / 0 | 21,540 |
| Independent | Debian profile | 92.3 | 90 | 4,703 / 0 | 21,540 |
| Independent | Refresh plan | 238.6 | 245 | 9,190 / 0 | 38,948 |
| Independent | Transactional push | 1,501.6 | 1,115 | 276.5 / 0 | 3,100 |
| Independent | Selected refresh | 2,043.3 | 1,600 | 9,355.5 / 0 | 39,972 |
| Chains | JSON check | 49.4 | 35 | 276 / 0 | 3,098 |
| Chains | Debian profile | 48.5 | 45 | 271.5 / 0 | 3,104 |
| Chains | Refresh plan | 160.5 | 155 | 326.5 / 0 | 3,108 |
| Chains | Transactional push | 1,312.8 | 1,100 | 233.5 / 0 | 3,106 |
| Chains | Selected refresh | 1,792.8 | 1,435 | 488.5 / 0 | 4,128 |
| Many hunks | JSON check | 205.4 | 200 | 12,081 / 0 | 50,206 |
| Many hunks | Debian profile | 209.3 | 195 | 12,107 / 0 | 50,204 |
| Many hunks | Refresh plan | 573.6 | 550 | 23,806.5 / 0 | 97,300 |
| Many hunks | Transactional push | 1,299.4 | 785 | 419.5 / 0.5 | 4,132 |
| Many hunks | Selected refresh | 2,292.2 | 1,755 | 23,944.5 / 0 | 98,340 |

We used the [three reversible stacks from 0.1.4](benchmarks-0.1.4.md#reversible-quilt-stacks)
on ARM64, Btrfs, CPUs 0–7. The independent patches each edit a separate
file. Chains cycle through eight files. Both have 512 patches. The
third stack has 192 patches with 112 hunks each. Each hunk changes a
single line and retains three lines of context on each side.

For each command we checked one run, timed four runs, then collected two
separate GNU time samples for CPU, faults and peak RSS. The table gives
medians. One sample had a single major fault. We reversed command order
on alternate rounds and verified every output tree, including backups.
The Debian check used `check --json --profile=dpkg-source`.

We repeated the comparison with normal progress output for both
commands: `bquilt --quilt push -a --transactional` and
`bquilt --quilt push -a --refresh-only PATCH`. We used the same
selections and sample counts. The nonblank progress lines matched
and we verified all 42 trees. The selected push took **1.28–1.77 times**
as long as the transactional push. Both commands ran faster in this
session, so the change in ratios cannot be attributed to `-q` alone.

| Series | Command | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB |
|---|---|---:|---:|---:|---:|
| Independent | Transactional | 1,348.5 | 1,010 | 275.5 / 0 | 3,108 |
| Independent | Selected | 1,775.3 | 1,485 | 9,356 / 0 | 39,972 |
| Chains | Transactional | 1,232.3 | 1,000 | 232 / 0 | 3,090 |
| Chains | Selected | 1,580.2 | 1,320 | 489.5 / 0 | 4,126 |
| Many hunks | Transactional | 1,199.6 | 750 | 478.5 / 0 | 4,130 |
| Many hunks | Selected | 2,123.9 | 1,750 | 23,960 / 0 | 98,340 |

## Ordinary commands

We compared [the build before the eight extensions](https://github.com/plusky/bquilt/commit/4e8c441397320ba3eac1d6c49358de35a1caee88)
with [the integrated build](https://github.com/plusky/bquilt/commit/3b47d3cacdb987a12ae1f62488a6638dfc34531a).
These ARM64 measurements and the selective refresh figures above use
local builds. Both revisions used Blood 0.0.28 and
`BLOOD_CPU=generic blood build bquilt.main --release --opt 3`.
The change in median `check --strict` time ranged from −0.63% to
+2.39% across the three series over ten rounds.

In ten rounds, median serial `--quilt push -a -q` time rose 1.63%
for independent patches (517.54 to 525.99 ms), 0.71% for chains
(495.29 to 498.83 ms) and 9.16% for many hunks (396.34 to 432.64 ms).

The elapsed column below shows a **separate repeat of twelve alternating
pairs**. The increases were 0.30%, 0.15% and 0.93% respectively.
CPU, faults and peak RSS come from six additional runs per build.
`strace -f -c` counted the same number of file and descriptor calls
in both builds on each series.

| Series | Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB |
|---|---|---:|---:|---:|---:|
| Independent | Before | 556.37 | 515 | 146 / 0 | 3,108 |
| Independent | Integrated | 558.06 | 520 | 149 / 0 | 3,108 |
| Chains | Before | 506.26 | 465 | 146 / 0 | 3,108 |
| Chains | Integrated | 507.02 | 480 | 149 / 0 | 3,108 |
| Many hunks | Before | 363.76 | 375 | 316.5 / 0 | 3,108 |
| Many hunks | Integrated | 367.14 | 380 | 320 / 0 | 3,106 |

For rapid mode we moved `patches/series` to `series` at the root of
each fresh tree, leaving the patches in `patches/`. We ran
`bquilt --rapid push -a -q --threads 8 -F0 --backup=never` or
`rapidquilt push -a -q --threads 8 -F0 --backup=never`.
In six rounds bquilt took 31.4% less time than
rapidquilt 0.7.1 on independent patches and 12.2% less on chains.
The many-hunk series took **32.9% longer** than rapidquilt and 28.1%
longer than the earlier bquilt build. Individual times ranged from
144 to 693 ms across all three programs.

We repeated the many-hunk comparison with all six possible orders three
times. bquilt finished sooner than rapidquilt in 6 of 18 rounds and
took **2.3% longer** by median. It used about half the peak memory
but incurred three times as many minor faults. Against the earlier
bquilt build the result reversed: the integrated build took 0.95%
less time and won 9 of 18 rounds. The two samples show no consistent
change between bquilt builds. Resource figures come from six additional
runs per program.

| Build | Elapsed (ms) | CPU (ms) | Minor / major faults | Peak KiB |
|---|---:|---:|---:|---:|
| Before | 158.471 | 415 | 16,859.5 / 0 | 64,548 |
| Integrated | 156.968 | 425 | 16,979.5 / 0 | 64,548 |
| rapidquilt | 153.435 | 405 | 5,568.5 / 0 | 133,336 |

## Test suite profiles

The [GNU quilt 0.69 suite](compatibility.md#reference-tests) had the
same four differences in both builds. We used the
[0.1.4 test procedure](benchmarks-0.1.4.md#test-suite-profiles) on
ARM64, with three ordinary runs and three separate runs monitoring
each of the 714 quilt invocations. Whole-suite figures include the
runner and helper scripts. CPU time across the monitored commands
rose 1.94% and minor faults rose 1.4%.

| Scope | Build | Elapsed (s) | CPU (s) | Minor / major faults | Peak KiB |
|---|---|---:|---:|---:|---:|
| Full suite | GNU 0.69 | 31.441 | 105.337 | 6,537,597 / 25 | 13,472 |
| Full suite | Before | 7.759 | 15.524 | 772,384 / 4 | 13,472 |
| Full suite | Integrated | 7.609 | 15.434 | 772,744 / 3 | 13,472 |
| 714 commands | GNU 0.69 | 86.977 | 93.866 | 5,857,315 / 17 | 9,296 |
| 714 commands | Before | 3.304 | 2.902328 | 90,833 / 2 | 4,216 |
| 714 commands | Integrated | 3.460 | 2.958689 | 92,090 / 2 | 4,216 |

The command rows sum times for concurrent processes, so they can exceed
the full suite's elapsed time. The first attempt stopped on a missing
`foo.orig` in the earlier build's `patch-wrapper.test`. We reproduced
the race using GNU's wrapper alone: `ln` can run before GNU patch moves
the backup into place. We repeated the complete comparison.

The Blood suite grew from 287 to 358 tests. Median elapsed time rose
26.9% and CPU time rose 35.1%. With the same 287 tests on both builds,
elapsed time fell 2.4% and peak RSS rose 2.1%. For the common set, both
trees used the same shell completion assertion: it looks for the
`check:--explain` pattern without requiring it to end a `case` arm.

We timed the full and common sets in separate sessions. The earlier
build's median for 287 tests varied from 2.726 to 3.278 seconds between
sessions, so compare builds within each pair of rows.

| Tests | Build | Elapsed (s) | CPU (s) | Minor / major faults | Peak KiB |
|---|---|---:|---:|---:|---:|
| Full, 287 | Before | 2.726 | 5.723 | 105,134 / 0 | 169,546 |
| Full, 358 | Integrated | 3.460 | 7.731 | 130,436 / 2 | 181,482 |
| Common, 287 | Before | 3.278 | 6.011 | 105,002 / 1 | 170,988 |
| Common, 287 | Integrated | 3.199 | 5.991 | 105,515.5 / 0 | 174,664 |

We ran `blood test --engine native --release --slowest 20 --json`
with eight CPUs, eight jobs, eight threads, `BLOOD_CPU=generic` and
`BLOOD_NO_VERDICT_CACHE=1`. Each comparison used warm builds, eight
alternating timing pairs and four separate resource pairs. A preliminary
three-run sample had a 7.84 s outlier and a 44.7% rise in median time.
Separate `perf` samples attributed 10,311 additional minor faults to
the test executable and 5,765 to `diff` in the expanded suite.
