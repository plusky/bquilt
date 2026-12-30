# bquilt 0.1.4 benchmarks

In rapid mode, bquilt finished sooner than rapidquilt 0.7.1 in **168
of 168 pairs** across 40 configurations. Median elapsed time was
**2.7–56.8% lower**. The closest case was a single-worker ARM64 dry
run on tmpfs. The largest difference was on the same host applying
the kernel series to a Btrfs reflink copy with 64 workers.

The [comparison with 0.1.3](#comparison-with-earlier-releases) showed
little change in eight-worker rapid push. For the cost of keeping a
stack you can pop, see [reversible quilt stacks](#reversible-quilt-stacks).
We also [profiled both test suites](#test-suite-profiles) and measured
the [journal and diff optimizations](#what-the-profiles-changed).

## Builds and machines

We tested [47ba043](https://github.com/plusky/bquilt/commit/47ba0439f27ed4b58bc220fc43867e950b378e25)
from [CI run 52785778223](https://github.com/plusky/bquilt/actions/runs/52785778223).
Both builds used Blood 0.0.28, `BLOOD_CPU=generic` and
`blood build bquilt.main --release --opt 3`. The reference was
[rapidquilt 0.7.1](https://github.com/openSUSE/rapidquilt/tree/3f0242a57df81b5a4c36bf2e6698fc11d1ce0e41),
built in release mode with Rust 1.100.1. All timings used native binaries.

| Executable | Architecture | SHA-256 |
|---|---|---|
| bquilt | x86_64 | `b24ad17636dafaa49f76e084b4b4e0f48b5ea1e3dd427c86535ed1e56de763a1` |
| bquilt | ARM64 | `489b80d53fd5a1243cf877cd8470376dfbaaf04516f315e25b38758904327840` |
| rapidquilt | x86_64 | `bdec3e319a63f9d510eb61c12864228f45be1e02ddae02ac51e6e764a72fca8d` |
| rapidquilt | ARM64 | `acb9a2e30683acad5715d2f9ba5c21a5cc6286c67125eafdd00e5db53f096c1b` |

We used the [same two machines](benchmarks-0.1.3.md#machines-and-cpu-masks)
as for 0.1.3. The dual EPYC 9354 host also ran VMs. Its Btrfs uses SATA
SSD RAID1 and XFS uses NVMe RAID10, so comparing the two also changes
the storage. The ARM64 machine is a 128-vCPU ThunderX2 guest with Btrfs
on a virtual disk. Both machines also ran cases on tmpfs.

For N workers we allowed CPUs 0 through N−1. On x86_64, `16 SMT` uses
0–7 and 64–71 on eight cores. `free` allows all 128 CPUs. `Default`
allows all CPUs and omits `--threads`. Blood runs up to 64 workers per
parallel loop; bquilt uses up to four Btrfs writers.

## Rapid push

We ran `push -a -F0` on the [67,062-patch Linux 6.4 series](benchmarks.md#kernel-series)
from [SUSE/kernel-source](https://github.com/SUSE/kernel-source/tree/6120b67f4ae5616f8347655d7492cd79be3bc72b).
To repeat a pair, follow the [hard-link example](benchmarks-0.1.3.md#reproducing-a-pair).
Use `cp -a --reflink=always` for reflinks and add `--dry-run` on a
hard-linked tree for a dry run.

Each command started with a fresh tree. We checked the inputs first,
warming the page cache. We timed process startup through exit, capturing
both output streams. Setup, verification, cleanup and any later writeback
were outside the timer. We left caches, VMs and host settings alone.

After each push we checked status, the applied series, paths, types,
modes, file contents and symlink targets. Both programs had to agree on
88,521 paths. bquilt also had to create the requested empty mode-0644
`drivers/gpu/drm/ci/xfails/virtio_gpu-none-flakes.txt` from a mode-only
Git patch. A dry run had to preserve all 85,538 original paths.

The tables give seconds as median (minimum–maximum). Each kernel case
used four pairs. rapidquilt ran first in pairs 1 and 4, bquilt in 2
and 3. We counted a win when bquilt finished sooner in that pair,
using unrounded times. We measured resource use in separate runs.

### x86_64

On Btrfs with hard links, increasing the worker count from one to
eight cut bquilt's median from 4.514 s to 1.299 s. Going to 64 saved
another 35 ms. The two programs' ranges overlapped only on XFS with
64 workers. In the slowest bquilt pair, bquilt took 634 ms and
rapidquilt took 658 ms.

| FS | Tree | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.514 (4.448–4.575) | 4.920 (4.872–4.977) | 4/4 |
| Btrfs | Hard links | 8 | 1.299 (1.272–1.358) | 1.546 (1.466–1.571) | 4/4 |
| Btrfs | Hard links | 16 SMT | 1.251 (1.214–1.289) | 1.643 (1.509–1.719) | 4/4 |
| Btrfs | Hard links | 16 | 1.262 (1.217–1.279) | 1.774 (1.635–2.062) | 4/4 |
| Btrfs | Hard links | 64 | 1.264 (1.246–1.279) | 1.911 (1.878–1.942) | 4/4 |
| Btrfs | Hard links | 64 free | 1.297 (1.235–1.316) | 1.855 (1.850–1.889) | 4/4 |
| Btrfs | Hard links | Default | 1.229 (1.198–1.280) | 1.959 (1.928–2.011) | 4/4 |
| Btrfs | Reflinks | 64 free | 1.965 (1.942–1.972) | 2.812 (2.761–3.509) | 4/4 |
| Btrfs | Dry run | 64 free | 0.355 (0.333–0.373) | 0.449 (0.422–0.455) | 4/4 |
| tmpfs | Hard links | 1 | 2.784 (2.761–2.796) | 3.310 (3.278–3.333) | 4/4 |
| tmpfs | Hard links | 8 | 0.590 (0.582–0.595) | 0.676 (0.671–0.683) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.440 (0.435–0.445) | 0.527 (0.521–0.573) | 4/4 |
| tmpfs | Hard links | 16 | 0.452 (0.440–0.458) | 0.547 (0.498–0.659) | 4/4 |
| tmpfs | Hard links | 64 | 0.466 (0.459–0.481) | 0.567 (0.545–0.572) | 4/4 |
| tmpfs | Hard links | 64 free | 0.459 (0.407–0.465) | 0.504 (0.498–0.513) | 4/4 |
| tmpfs | Hard links | Default | 0.470 (0.462–0.476) | 0.596 (0.587–0.609) | 4/4 |
| tmpfs | Dry run | 1 | 1.987 (1.959–1.994) | 2.336 (2.326–2.340) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.354 (0.350–0.354) | 0.430 (0.426–0.440) | 4/4 |
| tmpfs | Dry run | 64 | 0.374 (0.358–0.382) | 0.499 (0.482–0.504) | 4/4 |
| tmpfs | Dry run | 64 free | 0.345 (0.328–0.346) | 0.449 (0.433–0.458) | 4/4 |
| XFS | Hard links | 16 SMT | 0.508 (0.485–0.523) | 0.604 (0.596–0.701) | 4/4 |
| XFS | Hard links | 64 | 0.474 (0.453–0.634) | 0.632 (0.608–0.658) | 4/4 |

Host-wide swap counters moved in three timing pairs. The two
unrestricted Btrfs cases recorded 185 pages out (dry run, pair 1)
and 77 out, three in (reflinks, pair 4). The single-worker tmpfs
dry run recorded two pages in (pair 2). The counters include VMs.
We retained all samples. Omitting those pairs would leave bquilt's
medians 20.9%, 29.3% and 15.1% lower, respectively.

### ARM64

| FS | Tree | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 12.534 (12.350–12.951) | 14.011 (13.866–14.346) | 4/4 |
| Btrfs | Hard links | 8 | 4.804 (4.615–4.978) | 8.030 (7.441–8.568) | 4/4 |
| Btrfs | Hard links | 16 | 4.435 (4.419–4.555) | 8.226 (8.164–8.405) | 4/4 |
| Btrfs | Hard links | 64 | 4.356 (4.045–4.390) | 9.429 (9.315–9.708) | 4/4 |
| Btrfs | Hard links | 64 free | 4.769 (4.733–4.851) | 10.734 (10.479–11.197) | 4/4 |
| Btrfs | Reflinks | 64 free | 5.602 (5.297–5.858) | 12.974 (12.885–13.396) | 4/4 |
| Btrfs | Dry run | 64 free | 0.515 (0.500–0.517) | 1.044 (1.017–1.078) | 4/4 |
| tmpfs | Hard links | 1 | 8.033 (7.970–8.162) | 9.282 (9.163–9.482) | 4/4 |
| tmpfs | Hard links | 8 | 1.440 (1.431–1.450) | 1.904 (1.838–2.054) | 4/4 |
| tmpfs | Hard links | 16 | 0.889 (0.871–0.896) | 1.426 (1.305–1.534) | 4/4 |
| tmpfs | Hard links | 64 | 0.646 (0.634–0.659) | 1.160 (1.114–1.201) | 4/4 |
| tmpfs | Dry run | 1 | 5.695 (5.607–5.722) | 5.852 (5.826–6.192) | 4/4 |
| tmpfs | Dry run | 16 | 0.658 (0.656–0.682) | 1.111 (1.085–1.141) | 4/4 |
| tmpfs | Dry run | 64 | 0.492 (0.485–0.501) | 0.980 (0.926–1.038) | 4/4 |

### Synthetic series

The [synthetic workload](benchmarks.md#generating-the-synthetic-series)
applied 2,000 patches to 200 files on Btrfs, using seed 12345. Both
programs had all CPUs available. Each ran first in three of six pairs
per case. We checked all 2,204 output paths.

| Host | Workers | bquilt (s) | rapidquilt (s) | Wins |
|---|---|---:|---:|---:|
| x86_64 | 1 free | 0.082 (0.080–0.085) | 0.092 (0.089–0.132) | 6/6 |
| x86_64 | 64 free | 0.041 (0.039–0.049) | 0.069 (0.067–0.072) | 6/6 |
| ARM64 | 1 free | 0.257 (0.254–0.261) | 0.328 (0.316–0.336) | 6/6 |
| ARM64 | 64 free | 0.093 (0.091–0.110) | 0.176 (0.169–0.190) | 6/6 |

Across all 36 kernel and four synthetic configurations, bquilt won
84 pairs running first and 84 running second. Each median stayed
lower when we split the pairs by order and when we dropped any
single pair. These comparisons cover the two machines tested.

### Comparison with earlier releases

We repeated the eight-worker Btrfs hard-link case on CPUs 0–7 with
two earlier bquilt releases and rapidquilt. Each program ran in every
position once per block of four rounds, and each ordered pair ran
back-to-back once. We kept these 12 rounds on x86_64 and eight on
ARM64 separate from the primary comparison.

| Host | 0.1.4 | 0.1.3 | 0.1.2 | rapidquilt |
|---|---:|---:|---:|---:|
| x86_64 | 1.325 (1.283–1.378) | 1.332 (1.238–1.364) | 1.501 (1.405–1.575) | 1.549 (1.507–1.602) |
| ARM64 | 4.795 (4.644–4.978) | 4.831 (4.548–4.969) | 5.704 (5.484–6.000) | 8.049 (7.089–8.845) |

On x86_64, 0.1.4 beat rapidquilt and 0.1.2 in all 12 rounds. The
comparison with 0.1.3 was inconclusive. The median fell 0.54%, but
each version won six rounds. The median paired difference was 0.24 ms
in favor of 0.1.3, and the largest loss for 0.1.4 was 112.9 ms.

The host swapped in 15 pages during this repeat. Three fell between
the snapshots around the 0.1.2 run in round 10. We retained that round.
Omitting it would leave 0.1.4 ahead of rapidquilt in 11/11 rounds and
ahead of 0.1.3 in 6/11.

On ARM64, 0.1.4 beat rapidquilt and 0.1.2 in all eight rounds. It won
five against 0.1.3 and lost three by 430, 218 and 175 ms. The median
fell 0.75%, but dropping a single round could reverse that result.
Neither machine showed a consistent advantage over 0.1.3.

## Rapid push resource use

We collected GNU time counters separately for each configuration.
The kernel commands included `--stats` and ran twice per program.
The synthetic commands ran six times per program. The tables give
median values for **bquilt / rapidquilt**. CPU adds user and system
time. Peak RSS is the maximum resident set in each run. A minor
fault needs no disk read; the number of faults can also depend on
page size and huge-page use. The block counters use 512-byte units
and can be zero on cached reads or tmpfs.

On the kernel series, median peak RSS was **36.9–58.8% lower** in
all 36 configurations. CPU time fell in 30 and minor faults fell in
33. The four synthetic cases used less CPU and memory and incurred
fewer minor faults. In total we checked 648 rapid-mode trees: 336
for primary timings, 80 for the four-way repeat, 192 under GNU time
and 40 in the Linux profiles below. Of the 192 GNU time runs, the
first 88 covered 22 kernel configurations. We added 104 runs to cover
the other 14 kernel configurations (56 runs) and the four synthetic
configurations (48 runs).

- **CPU:** Six x86_64 cases used 18–37% more CPU, all with 64 workers.
  On tmpfs with hard links, 16 pinned workers gave bquilt a slightly
  lower elapsed median than 64 (0.452 vs 0.466 s) at about a quarter
  of the CPU cost (4.10 vs 16.45 CPU seconds).
- **Minor faults:** With one worker on ARM64, bquilt incurred 2.9–3.0
  times as many faults as rapidquilt despite lower RSS. For example,
  a Btrfs push used 0.90 vs 2.07 GiB. Both hosts used 4 KiB base
  pages with transparent huge pages enabled. These counters do not
  tell us how many bytes each fault brought into memory.
- **Major faults:** bquilt recorded seven on the second x86_64 Btrfs
  `16 SMT` run, two on the first XFS `16 SMT` run and one on the
  second eight-worker tmpfs push. rapidquilt recorded none. The
  first 88 GNU time runs saw five host-wide swap-ins, all during
  x86_64 tmpfs dry runs. Neither host swapped during the 104 added runs.

<details>
<summary>GNU time medians for all 40 configurations</summary>

CPU readings have 0.01 s resolution. With two or six samples, medians
can include half-counts. Voluntary and involuntary columns count
context switches.

| Host | Tree | Workers | Peak GiB | CPU (s) | Minor | Major | Voluntary | Involuntary | Blocks in | Blocks out |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| x86_64 | Btrfs · Hard links | 1 | 0.882 / 1.776 | 4.490 / 4.980 | 193,255 / 429,326 | 0 / 0 | 3,328 / 5,021.5 | 547.5 / 582 | 0 / 0 | 1,729,008 / 1,831,040 |
| x86_64 | Btrfs · Hard links | 8 | 1.041 / 1.825 | 5.805 / 8.605 | 256,668.5 / 443,098 | 0 / 0 | 70,491.5 / 181,668 | 443 / 454 | 0 / 0 | 1,627,840 / 1,689,552 |
| x86_64 | Btrfs · Hard links | 16 SMT | 1.083 / 1.843 | 6.760 / 11.650 | 259,331 / 446,219 | 3.5 / 0 | 76,795.5 / 325,861 | 628 / 487.5 | 0 / 0 | 1,626,960 / 1,628,784 |
| x86_64 | Btrfs · Hard links | 16 | 1.077 / 1.842 | 6.110 / 11.830 | 252,914 / 441,012.5 | 0 / 0 | 66,069.5 / 322,228.5 | 472.5 / 373 | 0 / 0 | 1,627,056 / 1,626,144 |
| x86_64 | Btrfs · Hard links | 64 | 1.239 / 1.976 | 15.005 / 22.055 | 248,067 / 394,635.5 | 0 / 0 | 74,970.5 / 488,297 | 1,444.5 / 1,555.5 | 0 / 0 | 1,627,168 / 1,626,384 |
| x86_64 | Btrfs · Hard links | 64 free | 1.204 / 1.909 | 15.035 / 22.690 | 238,864 / 414,593 | 0 / 0 | 69,339 / 475,313.5 | 1,417 / 833.5 | 0 / 0 | 1,627,200 / 1,634,384 |
| x86_64 | Btrfs · Hard links | Default | 1.211 / 2.049 | 15.520 / 27.515 | 238,187 / 442,800.5 | 0 / 0 | 75,154.5 / 519,345 | 1,393.5 / 2,758.5 | 0 / 0 | 1,660,400 / 1,626,896 |
| x86_64 | Btrfs · Reflinks | 64 free | 1.216 / 1.960 | 13.385 / 24.340 | 239,384 / 421,043 | 0 / 0 | 114,371 / 571,772.5 | 1,060 / 861.5 | 1,349,264 / 1,349,264 | 1,630,048 / 1,630,000 |
| x86_64 | Btrfs · Dry run | 64 free | 1.211 / 1.979 | 12.315 / 9.860 | 213,960.5 / 412,649.5 | 0 / 0 | 3,057 / 16,647 | 1,369 / 819.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 1 | 0.883 / 1.778 | 2.660 / 3.195 | 186,042.5 / 424,721.5 | 0 / 0 | 20 / 1 | 386 / 455.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 8 | 1.050 / 1.828 | 3.475 / 3.800 | 244,347.5 / 439,418.5 | 0.5 / 0 | 1,219.5 / 1,240 | 413 / 521 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 16 SMT | 1.064 / 1.846 | 4.405 / 4.865 | 248,075 / 445,546 | 0 / 0 | 1,515 / 2,278.5 | 538.5 / 539.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 16 | 1.082 / 1.849 | 4.095 / 4.200 | 241,277 / 438,384.5 | 0 / 0 | 1,431.5 / 2,122.5 | 456.5 / 417.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 64 | 1.188 / 1.944 | 16.450 / 11.985 | 204,546 / 383,930 | 0 / 0 | 3,369.5 / 25,457.5 | 1,819 / 1,450.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | 64 free | 1.208 / 1.919 | 16.870 / 12.755 | 231,719 / 414,527 | 0 / 0 | 3,405.5 / 17,483 | 1,852.5 / 1,201 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Hard links | Default | 1.199 / 1.994 | 17.050 / 19.535 | 228,880.5 / 430,433 | 0 / 0 | 5,165.5 / 51,199.5 | 1,841 / 3,303 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 1 | 0.840 / 1.780 | 1.905 / 2.275 | 170,736.5 / 423,699 | 0 / 0 | 1 / 1 | 276.5 / 329 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 16 SMT | 1.071 / 1.843 | 3.355 / 3.630 | 251,938 / 450,351.5 | 0 / 0 | 1,434.5 / 2,102 | 397.5 / 372.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 64 | 1.203 / 1.938 | 11.250 / 9.505 | 211,286.5 / 387,340 | 0 / 0 | 3,090 / 24,152.5 | 1,228.5 / 1,391.5 | 0 / 0 | 0 / 0 |
| x86_64 | tmpfs · Dry run | 64 free | 1.185 / 1.915 | 11.615 / 9.685 | 229,762.5 / 433,923.5 | 0 / 0 | 3,240 / 18,364.5 | 1,228.5 / 789 | 0 / 0 | 0 / 0 |
| x86_64 | XFS · Hard links | 16 SMT | 1.081 / 1.850 | 5.230 / 5.995 | 253,350 / 448,011 | 1 / 0 | 4,186 / 4,688.5 | 560 / 596 | 0 / 0 | 1,612,304 / 1,612,304 |
| x86_64 | XFS · Hard links | 64 | 1.191 / 1.939 | 16.280 / 12.455 | 222,753.5 / 380,649.5 | 0 / 0 | 10,079 / 32,537 | 1,605.5 / 1,405.5 | 0 / 0 | 1,612,304 / 1,612,304 |
| ARM64 | Btrfs · Hard links | 1 | 0.897 / 2.072 | 11.360 / 12.810 | 7,940 / 2,675.5 | 0 / 0 | 98 / 341 | 4,888 / 5,358 | 0 / 0 | 1,633,264 / 1,642,448 |
| ARM64 | Btrfs · Hard links | 8 | 1.051 / 2.155 | 15.425 / 20.270 | 10,570.5 / 12,612 | 0 / 0 | 101,898 / 225,668.5 | 7,001 / 11,350 | 0 / 0 | 1,690,352 / 1,696,576 |
| ARM64 | Btrfs · Hard links | 16 | 1.112 / 2.193 | 16.585 / 23.420 | 10,981.5 / 24,201.5 | 0 / 0 | 112,391 / 295,493 | 6,410.5 / 9,382 | 0 / 0 | 1,658,896 / 1,703,728 |
| ARM64 | Btrfs · Hard links | 64 | 1.307 / 2.353 | 22.205 / 42.505 | 11,221.5 / 59,387.5 | 0 / 0 | 108,311.5 / 520,445 | 4,951 / 4,496 | 0 / 0 | 1,632,928 / 1,717,808 |
| ARM64 | Btrfs · Hard links | 64 free | 1.321 / 2.350 | 23.700 / 46.765 | 11,156.5 / 57,720 | 0 / 0 | 135,025 / 543,546.5 | 4,390 / 3,222 | 0 / 0 | 1,633,792 / 1,766,336 |
| ARM64 | Btrfs · Reflinks | 64 free | 1.319 / 2.347 | 23.260 / 52.355 | 11,310.5 / 60,013.5 | 0 / 0 | 172,088 / 620,451 | 5,193.5 / 4,324.5 | 358,336 / 358,336 | 1,640,160 / 1,705,328 |
| ARM64 | Btrfs · Dry run | 64 free | 1.302 / 2.343 | 13.900 / 20.250 | 11,171.5 / 57,063.5 | 0 / 0 | 2,440 / 11,564 | 507 / 1,561 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 1 | 0.896 / 2.072 | 8.090 / 9.205 | 7,779 / 2,676.5 | 0 / 0 | 1 / 1 | 226.5 / 314.5 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 8 | 1.043 / 2.154 | 9.375 / 11.900 | 10,521.5 / 11,452.5 | 0 / 0 | 1,141.5 / 435 | 156 / 563.5 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 16 | 1.126 / 2.191 | 9.980 / 13.470 | 10,543 / 21,812.5 | 0 / 0 | 1,424.5 / 1,146 | 124.5 / 444 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Hard links | 64 | 1.305 / 2.354 | 21.435 / 25.705 | 11,081 / 55,298 | 0 / 0 | 1,825.5 / 11,290 | 196 / 692 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 1 | 0.855 / 2.073 | 5.830 / 5.850 | 7,985.5 / 2,647.5 | 0 / 0 | 1 / 1 | 75 / 77 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 16 | 1.111 / 2.194 | 7.300 / 9.995 | 10,793 / 23,971 | 0 / 0 | 1,354 / 1,330.5 | 52 / 455 | 0 / 0 | 0 / 0 |
| ARM64 | tmpfs · Dry run | 64 | 1.299 / 2.341 | 14.215 / 18.955 | 11,486 / 60,873.5 | 0 / 0 | 1,690 / 12,522 | 98.5 / 1,017 | 0 / 0 | 0 / 0 |
| x86_64 | Synthetic | 1 free | 0.005 / 0.092 | 0.070 / 0.090 | 752.5 / 13,021 | 0 / 0 | 2.5 / 1.5 | 9.5 / 13.5 | 0 / 0 | 1,744 / 1,744 |
| x86_64 | Synthetic | 64 free | 0.026 / 0.201 | 0.205 / 1.010 | 2,932.5 / 20,055 | 0 / 0 | 850.5 / 3,328 | 6 / 82 | 0 / 0 | 1,744 / 1,744 |
| ARM64 | Synthetic | 1 free | 0.004 / 0.093 | 0.235 / 0.300 | 721 / 2,008.5 | 0 / 0 | 1.5 / 1 | 158.5 / 160.5 | 0 / 0 | 1,808 / 1,776 |
| ARM64 | Synthetic | 64 free | 0.003 / 0.317 | 0.405 / 1.990 | 3,294.5 / 3,479 | 0 / 0 | 1,110.5 / 2,487 | 70 / 928.5 | 0 / 0 | 1,808 / 1,792 |

</details>

### Linux profiles

In another two pairs per case, we collected user-space hardware
counters and sampled thread scheduling every 15 ms. We scaled the
counters by time enabled divided by time running. Instructions and
cycles are in billions. CPU seconds include system time. Queue seconds
add runnable wait time across threads and can exceed wall time.

The sampler used CPUs outside the initial mask when possible.
The [hardware counters](benchmarks.md#linux-counters) ran for 100%
of their enabled time. Thread samples covered 95.0–100% of CPU time.

| Host | FS | Tree | Workers | CPU (s) | Instructions (B) | Cycles (B) | Branch misses (%) | Queue (s) |
|---|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 8 | 6.30 / 9.10 | 6.68 / 6.36 | 4.44 / 4.46 | 2.66 / 3.66 | 0.05 / 0.05 |
| x86_64 | Btrfs | Hard links | 64 | 15.73 / 20.63 | 6.77 / 6.57 | 6.58 / 6.15 | 2.77 / 3.81 | 0.43 / 1.44 |
| x86_64 | tmpfs | Hard links | 64 | 17.10 / 11.83 | 6.74 / 6.56 | 6.50 / 5.68 | 2.75 / 3.61 | 0.50 / 1.32 |
| x86_64 | tmpfs | Hard links | 64 free | 16.93 / 12.75 | 6.75 / 6.56 | 6.72 / 6.23 | 2.74 / 3.64 | 0.20 / 0.13 |
| x86_64 | tmpfs | Dry run | 16 SMT | 3.46 / 3.66 | 6.56 / 5.45 | 5.49 / 4.71 | 2.60 / 2.85 | 0.06 / 0.05 |
| x86_64 | XFS | Hard links | 64 | 15.49 / 11.58 | 6.74 / 6.58 | 6.57 / 5.95 | 2.76 / 3.68 | 0.41 / 1.82 |
| ARM64 | Btrfs | Hard links | 64 | 31.43 / 61.38 | 6.85 / 6.92 | 14.30 / 15.90 | 4.82 / 8.05 | 1.60 / 4.12 |
| ARM64 | Btrfs | Dry run | 64 free | 13.87 / 20.87 | 6.72 / 5.85 | 13.15 / 12.77 | 4.65 / 5.55 | 0.29 / 0.89 |
| ARM64 | tmpfs | Hard links | 64 | 20.96 / 26.43 | 6.83 / 6.90 | 14.11 / 15.39 | 4.63 / 7.39 | 0.07 / 0.85 |
| ARM64 | tmpfs | Dry run | 16 | 7.34 / 10.51 | 6.65 / 5.59 | 9.37 / 10.72 | 4.54 / 5.37 | 0.02 / 0.32 |

As in [0.1.3](benchmarks-0.1.3.md#linux-profiles), bquilt finished sooner
but used more CPU in three 64-worker configurations on x86_64. On
tmpfs, bquilt spent 4.46 extra seconds of system CPU in the apply
phase when pinned and 3.25 extra seconds when unrestricted.

On XFS the apply phase used 4.71 extra CPU seconds, including 4.22
extra seconds of system time (9.36 vs 5.14 s). The other phases
together saved 0.80 CPU seconds, leaving a 3.91 s increase for the
whole command. All three configurations had fewer minor faults than rapidquilt.
The user-space counters cannot identify the kernel function responsible
for the extra work.

The 40 Linux runs recorded one major fault, on the first pinned
64-worker bquilt push on x86_64 tmpfs.

## Reversible quilt stacks

Rapid mode can write a file once after many edits. A quilt push must
save intermediate versions so `pop` can restore them. We measured the
cost of this [ordered commit](architecture.md#reversible-stacks) using
three series:

| Series | Patches | Files | Lines per file | Hunks per patch |
|---|---:|---:|---:|---:|
| Independent | 512 | 512 | 512 | 1 |
| Chains | 512 | 8 | 512 | 1 |
| Many hunks | 192 | 192 | 3,584 | 112 |

Each patch changes one line per hunk with three lines of context on
each side. Chains cycle through the same eight files, 64 edits each.
The last series has 21,504 hunks and keeps each patch under 64 KiB.

We compared `bquilt --quilt push -a -q` from 0.1.3 and 0.1.4 with
0.1.4's `--threads 8`, `--threads 16` and `--transactional`. Only
`--threads 16` used CPUs 0–15. All other commands used 0–7, so the
16-worker results measure scaling with twice the CPU allocation.

We also timed `check --strict` alone, with `--report` and with `--json`
on unapplied stacks. `doctor` inspected fully applied stacks. Each
command ran once for validation, ten times for elapsed time and twice
under GNU time. We rotated the commands and reversed their order in
each pair of rounds. We checked input and output trees, backups and
command output outside each timing.

### Push with and without a journal

The default serial push had a lower median than 0.1.3 in all 15 cases
and won 135 of 150 pairs. Median reductions ranged from 0.2% to 5.2%.
The smallest difference depended on order. For the ARM64 Btrfs chains,
0.1.4 took 0.22% longer when it ran first and 0.34% less time when
it ran second.

Eight workers helped on the independent series, winning 49/50 pairs
and cutting median time by 5.1–7.8% compared with serial 0.1.4.
They lost one pair on XFS. The chains were 3.5–7.5% slower by median
and the many-hunk series 0.9–5.2% slower. Doubling the allocation
to 16 workers left the same five cases ahead of serial push.

`--transactional` took 2.04–3.79 times as long as serial push.
It writes and verifies a journal so an interrupted operation can
restore the original stack. The [journal optimization](#transactional-push)
reduced that cost, especially for long series.

The table gives median milliseconds. Parentheses count wins against
the 0.1.4 serial push in the same round.

| Host | FS | Series | 0.1.3 | Serial | 8 | 16 | Transaction |
|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Independent | 202.9 | 199.0 | 188.8 (10/10) | 192.3 (8/10) | 406.5 (0/10) |
| x86_64 | Btrfs | Chains | 205.5 | 198.9 | 205.9 (1/10) | 205.1 (1/10) | 410.0 (0/10) |
| x86_64 | Btrfs | Many hunks | 133.5 | 131.9 | 133.1 (2/10) | 134.7 (1/10) | 499.5 (0/10) |
| x86_64 | tmpfs | Independent | 99.8 | 94.7 | 88.7 (10/10) | 89.7 (10/10) | 213.2 (0/10) |
| x86_64 | tmpfs | Chains | 97.4 | 92.3 | 98.3 (0/10) | 98.1 (0/10) | 211.2 (0/10) |
| x86_64 | tmpfs | Many hunks | 86.3 | 83.3 | 87.6 (1/10) | 88.2 (1/10) | 187.0 (0/10) |
| x86_64 | XFS | Independent | 150.1 | 145.5 | 135.0 (9/10) | 137.5 (9/10) | 298.8 (0/10) |
| x86_64 | XFS | Chains | 144.3 | 140.0 | 147.0 (2/10) | 147.1 (2/10) | 293.9 (0/10) |
| x86_64 | XFS | Many hunks | 108.8 | 106.7 | 110.6 (2/10) | 111.3 (0/10) | 320.7 (0/10) |
| ARM64 | Btrfs | Independent | 487.3 | 478.8 | 451.1 (10/10) | 448.6 (9/10) | 1091.2 (0/10) |
| ARM64 | Btrfs | Chains | 472.1 | 471.1 | 492.0 (1/10) | 494.9 (1/10) | 1084.6 (0/10) |
| ARM64 | Btrfs | Many hunks | 349.8 | 346.7 | 360.2 (3/10) | 355.2 (2/10) | 986.6 (0/10) |
| ARM64 | tmpfs | Independent | 261.3 | 251.9 | 232.2 (10/10) | 229.5 (10/10) | 571.4 (0/10) |
| ARM64 | tmpfs | Chains | 251.4 | 245.0 | 263.3 (0/10) | 260.3 (0/10) | 558.6 (0/10) |
| ARM64 | tmpfs | Many hunks | 249.9 | 246.2 | 258.5 (2/10) | 248.7 (4/10) | 520.5 (0/10) |

### Checking a stack

`check` reuses in-memory images of files it has already seen.
The 512 patches in the chains touched only eight files,
making them cheaper to simulate than 512 independent patches. `doctor`
inspected backups for every applied patch in both series. Adding
`--json` to the strict check raised median time by 0.6–9.0%.
The table gives median milliseconds.

| Host | FS | Series | Check | Report | JSON | Doctor |
|---|---|---|---:|---:|---:|---:|
| x86_64 | Btrfs | Independent | 30.7 | 30.9 | 31.1 | 53.5 |
| x86_64 | Btrfs | Chains | 14.0 | 14.2 | 14.5 | 53.7 |
| x86_64 | Btrfs | Many hunks | 56.8 | 57.0 | 60.1 | 27.7 |
| x86_64 | tmpfs | Independent | 30.6 | 30.6 | 30.9 | 49.5 |
| x86_64 | tmpfs | Chains | 13.7 | 14.0 | 14.3 | 50.2 |
| x86_64 | tmpfs | Many hunks | 57.3 | 57.3 | 60.6 | 26.0 |
| x86_64 | XFS | Independent | 31.2 | 31.5 | 31.4 | 47.1 |
| x86_64 | XFS | Chains | 13.9 | 14.1 | 14.5 | 47.0 |
| x86_64 | XFS | Many hunks | 58.6 | 58.6 | 62.0 | 25.6 |
| ARM64 | Btrfs | Independent | 91.4 | 92.7 | 94.4 | 117.8 |
| ARM64 | Btrfs | Chains | 41.8 | 43.9 | 45.5 | 117.4 |
| ARM64 | Btrfs | Many hunks | 192.5 | 192.8 | 208.3 | 80.9 |
| ARM64 | tmpfs | Independent | 90.4 | 89.8 | 92.6 | 99.6 |
| ARM64 | tmpfs | Chains | 40.5 | 42.1 | 44.1 | 99.7 |
| ARM64 | tmpfs | Many hunks | 193.6 | 191.2 | 205.6 | 74.4 |

### Memory and scheduling

Parallel push stages several patches at once. On the many-hunk
series, eight workers used 33–39 MiB at peak, compared with 2–4 MiB
for serial push. The checks kept all 192 file images in memory and
peaked at 48–50 MiB. On x86_64, serial push used about 1 MiB more
than 0.1.3 on all three filesystems.

Serial push incurred 5.5–17 more minor faults than 0.1.3 at the
median. Eight workers cost an extra 20–190 ms of CPU time and
476–23,737.5 more minor faults than 0.1.4 serial push. No command
incurred a major fault in the 290 resource runs, including the stale
hunk tests below.

The ranges cover the 15 per-case medians for each command. GNU time
records user and system time in 10 ms increments, so zero can mean
less than 10 ms in each. The last two columns count blocks in and out.

| Method | CPU (ms) | RSS (MiB) | Minor | Major | Voluntary | Involuntary | In | Out |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.1.3 | 70–505 | 2–3 | 138–341 | 0 | 1–444 | 9.5–523.5 | 0 | 0–188,384 |
| Serial | 65–440 | 2–4 | 144–348 | 0 | 0.5–526 | 8–524 | 0 | 0–188,320 |
| 8 | 105–535 | 3.1–39.4 | 652.5–24,082 | 0 | 142.5–1,249.5 | 12–528.5 | 0 | 0–188,368 |
| 16 | 125–555 | 2.6–49.1 | 912.5–24,550 | 0 | 311.5–2,586 | 8.5–539 | 0 | 0–188,336 |
| Transaction | 175–1,055 | 2–5 | 227–459.5 | 0 | 1–1,781 | 21.5–1,047.5 | 0–93,696 | 0–121,104 |
| Check | 0–185 | 2–50 | 247–12,052 | 0 | 0–1 | 0.5–8 | 0 | 0 |
| Report | 0–180 | 2.1–50 | 265.5–12,055 | 0 | 0.5–1 | 0.5–8 | 0 | 0 |
| JSON | 0–185 | 2.1–50 | 273.5–12,108.5 | 0 | 2.5–28 | 0–7 | 0 | 0 |
| Doctor | 15–110 | 2–4 | 144.5–203 | 0 | 0.5–1 | 1–7.5 | 0 | 0 |

<details>
<summary>Median peak RSS in MiB by command</summary>

| Host | FS | Series | 0.1.3 | Serial | 8 | 16 | Transaction | Check | Report | JSON | Doctor |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Independent | 3.0 | 4.0 | 8.4 | 18.4 | 4.0 | 21.0 | 22.0 | 21.5 | 4.0 |
| x86_64 | Btrfs | Chains | 3.0 | 4.0 | 8.4 | 13.4 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 |
| x86_64 | Btrfs | Many hunks | 3.0 | 4.0 | 39.3 | 45.6 | 5.0 | 50.0 | 50.0 | 50.0 | 4.0 |
| x86_64 | tmpfs | Independent | 3.0 | 4.0 | 9.4 | 10.4 | 4.0 | 21.0 | 22.0 | 22.0 | 4.0 |
| x86_64 | tmpfs | Chains | 3.0 | 4.0 | 10.4 | 13.8 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 |
| x86_64 | tmpfs | Many hunks | 3.0 | 4.0 | 39.4 | 46.1 | 5.0 | 50.0 | 50.0 | 50.0 | 4.0 |
| x86_64 | XFS | Independent | 3.0 | 4.0 | 9.4 | 14.4 | 4.0 | 21.0 | 22.0 | 22.0 | 4.0 |
| x86_64 | XFS | Chains | 3.0 | 4.0 | 10.4 | 14.5 | 4.0 | 4.0 | 4.0 | 4.0 | 4.0 |
| x86_64 | XFS | Many hunks | 3.0 | 4.0 | 38.4 | 49.1 | 5.0 | 50.0 | 50.0 | 50.0 | 4.0 |
| ARM64 | Btrfs | Independent | 2.0 | 2.0 | 4.1 | 3.1 | 2.0 | 19.0 | 19.0 | 20.0 | 2.1 |
| ARM64 | Btrfs | Chains | 2.0 | 2.0 | 3.1 | 2.6 | 2.0 | 2.0 | 2.1 | 2.1 | 2.0 |
| ARM64 | Btrfs | Many hunks | 2.0 | 2.0 | 33.0 | 32.6 | 3.0 | 48.1 | 48.0 | 48.0 | 2.0 |
| ARM64 | tmpfs | Independent | 2.0 | 2.1 | 8.1 | 2.6 | 2.1 | 19.0 | 19.1 | 20.0 | 2.1 |
| ARM64 | tmpfs | Chains | 2.0 | 2.0 | 3.6 | 3.1 | 2.0 | 2.1 | 2.1 | 2.1 | 2.1 |
| ARM64 | tmpfs | Many hunks | 2.0 | 2.0 | 33.3 | 32.3 | 3.1 | 48.0 | 48.1 | 48.0 | 2.1 |

</details>

### One stale hunk

On ARM64 Btrfs we changed the line that `p0128.patch` expects to remove
from `static …` to `obsolete …`. The first 128 patches still applied.
With independent files, all 383 later patches could move ahead of the
failure, giving a prefix of 511. In the chains, 47 more edits to the
same file had to stay behind. The other 336 could advance, giving 464.

We checked the proposed order against those exact patch lists. Only
`reorder --apply` could change the series. `check --explain p0128.patch`
had to identify both the expected and actual text. `doctor --json`
still reported a healthy stack: it checks metadata and backups, so
use `check` to find a stale hunk.

Previewing the new order took 232 ms for independent patches and
133 ms for the chains. Applying it, including validation, took
236 and 138 ms respectively. As above, elapsed times are medians
of ten runs and the counters come from two separate runs.

| Series | Command | Elapsed (ms) | CPU (ms) | RSS (MiB) | Minor | Major | Voluntary | Involuntary | In | Out |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Independent | `check --prefix` | 100.25 | 90 | 19.1 | 4,676.5 | 0 | 1 | 1.5 | 0 | 0 |
| Independent | `check --explain p0128.patch` | 31.42 | 20 | 6 | 1,318.5 | 0 | 1 | 1 | 0 | 0 |
| Independent | `reorder` | 232.34 | 220 | 20.1 | 4,733.5 | 0 | 1 | 1 | 0 | 0 |
| Independent | `reorder --apply` | 235.99 | 235 | 21.1 | 4,736.5 | 0 | 1 | 6.5 | 0 | 16 |
| Independent | `doctor --json` | 11.30 | 0 | 2.1 | 134.5 | 0 | 1 | 1 | 0 | 0 |
| Chains | `check --prefix` | 42.11 | 30 | 2.1 | 246.5 | 0 | 1 | 0 | 0 | 0 |
| Chains | `check --explain p0128.patch` | 19.36 | 10 | 2.1 | 247.5 | 0 | 1 | 1.5 | 0 | 0 |
| Chains | `reorder` | 132.59 | 120 | 2.1 | 295.5 | 0 | 1 | 2 | 0 | 0 |
| Chains | `reorder --apply` | 137.76 | 125 | 3.1 | 299.5 | 0 | 1 | 1.5 | 0 | 16 |
| Chains | `doctor --json` | 10.68 | 0 | 2 | 134 | 0 | 1 | 0 | 0 | 0 |

## Test suite profiles

### GNU quilt 0.69

On ARM64 we rotated the order of three builds on CPUs 120–127. Each
had three ordinary runs and three separate runs with a native monitor
around every quilt command. The 60 public files cover 1,371 checks.
Three helper files add 190 and `patch-wrapper.test` adds 38. GNU quilt
passed all 1,599. Both bquilt versions passed 1,595, with the same
[four differences on a failed delete](compatibility.md#reference-tests).

The full suite took **7.333 s** with 0.1.4 and **7.349 s** with 0.1.3.
Their ranges overlapped (7.204–7.357 and 7.316–7.426 s). Together,
`diff` and `refresh` used 18.4% less CPU and incurred 16.4% fewer
minor faults. Their peak RSS rose by 1,072 KiB.
Across the 714 monitored commands, CPU fell 6.3% and
minor faults fell 3.2%. Across the full suite, including the test
harness, the reductions were 0.7% and 0.2% respectively.

| Scope | Build | Elapsed (s) | CPU (s) | Minor / major faults | Peak KiB | Voluntary / involuntary switches | Blocks in / out |
|---|---|---:|---:|---:|---:|---:|---:|
| Full suite | GNU 0.69 | 30.076 | 103.542 | 6,547,547 / 15 | 13,468 | 69,493 / 7,798 | 0 / 17,056 |
| Full suite | 0.1.3 | 7.349 | 15.096 | 775,596 / 1 | 13,472 | 8,140 / 855 | 0 / 10,856 |
| Full suite | 0.1.4 | 7.333 | 14.993 | 774,025 / 3 | 13,472 | 7,784 / 880 | 0 / 10,848 |
| Public tests | GNU 0.69 | 25.189 | 99.701 | 6,312,458 / 15 | 13,464 | 66,927 / 7,719 | 0 / 16,008 |
| Public tests | 0.1.3 | 3.270 | 12.099 | 608,723 / 1 | 13,472 | 6,417 / 795 | 0 / 9,896 |
| Public tests | 0.1.4 | 3.234 | 12.019 | 606,075 / 3 | 13,472 | 6,076 / 814 | 0 / 10,016 |
| 714 commands | GNU 0.69 | 81.063 | 91.159 | 5,867,820 / 15 | 9,312 | 63,487 / 6,857 | 0 / 13,648 |
| 714 commands | 0.1.3 | 3.206 | 2.962 | 93,575 / 2 | 4,220 | 2,270 / 317 | 0 / 6,784 |
| 714 commands | 0.1.4 | 3.003 | 2.776 | 90,568 / 1 | 4,188 | 1,929 / 280 | 0 / 7,040 |
| `diff` + `refresh` | GNU 0.69 | 36.311 | 40.875 | 2,442,008 / 8 | 9,312 | 25,348 / 2,878 | 0 / 4,272 |
| `diff` + `refresh` | 0.1.3 | 1.374 | 1.295 | 39,559 / 0 | 2,108 | 1,341 / 87 | 0 / 1,360 |
| `diff` + `refresh` | 0.1.4 | 1.111 | 1.057 | 33,058 / 0 | 3,180 | 993 / 60 | 0 / 1,392 |

Cells are medians. The full suite and public test rows come from the
ordinary runs. They include Python, Perl and setup. The full suite
also includes two one-second sleeps. Python determines its peak RSS.
The monitored runs cover 707 public invocations and seven wrapper
invocations, including their children. The command rows sum
overlapping intervals across four workers before
taking the median, so elapsed time can exceed suite wall time. Peak
RSS is the largest individual peak. We cross-checked the native
monitor's suite RSS against GNU time. The last three rows cover 72
`diff` and 109 `refresh` calls.

### Blood native release tests

We ran `blood test --engine native --release` on ARM64 CPUs 80–87
with `BLOOD_CPU=generic`, `BLOOD_THREADS=8`, `BLOOD_JOBS=8` and
`BLOOD_NO_VERDICT_CACHE=1`. Each build had a warm-up, three plain
timings and three separate `wait4` runs with `BLOOD_TEST_PROFILE=1`.
The totals include compilation, linking and test helpers.

| Build | Tests | Elapsed (s) | CPU (s) | Minor / major faults | Peak KiB | Voluntary / involuntary switches | Blocks in / out |
|---|---:|---:|---:|---:|---:|---:|---:|
| `7939462` | 282 | 2.689 | 5.790 | 103,817 / 0 | 169,696 | 23,927 / 1,920 | 96 / 24,808 |
| `47ba043` | 287 | 2.791 | 5.938 | 104,279 / 0 | 169,492 | 23,655 / 1,584 | 96 / 28,128 |
| `7939462`, common tests | 275 | 2.639 | 5.787 | 101,886 / 0 | 168,204 | 23,103.5 / 1,541.5 | 96 / 23,808 |
| `47ba043`, common tests | 275 | 2.650 | 5.632 | 102,086.5 / 0 | 169,754 | 22,623 / 1,646.5 | 96 / 23,968 |

The expanded suite took 3.8% longer and incurred 462 more minor faults
at the median. One of its three resource runs had one major fault.
To compare identical tests, we used the earlier test files with each
build's production sources, omitting the transaction tests because
their private interface changed. Over eight alternating pairs the newer
build won four, with a 0.4% higher median elapsed time. Across four
resource pairs its CPU time fell 2.7%, while minor faults rose 0.2%
and peak RSS rose 0.9%. We saw no consistent wall-time improvement.

A separate `perf` recording of each full suite counted user-mode minor
faults. The test executable accounted for 33,358 → 34,289, `blood`
25,047 → 26,702, `ld.bfd` 15,624 → 16,817 and external `diff`
4,475 → 3,952. These counts have a different scope from `wait4`.

## What the profiles changed

We tested each optimization separately on ARM64 during development,
starting from [7939462](https://github.com/plusky/bquilt/commit/79394627e67847b336ced08371354c4ad959550c).
We checked the resulting files and backups outside the timed interval.
The [suite profiles](#test-suite-profiles) above cover the combined build.

### Transactional push

On tmpfs, reading the journal accounted for 62% of sampled user cycles
when pushing 512 patches over eight files. Each patch decoded all earlier
records again. [2b76174](https://github.com/plusky/bquilt/commit/2b76174ca49dfd4b965c59dcf81b866eb3655abc)
keeps the decoded records and checks the published journal's identity,
header and digest before reusing them. A separate `recover` still reads
and decodes the journal independently. After the change, loading took
28% of sampled cycles and publishing took 37%.

We ran `--quilt push --transactional -a` on fresh trees on CPUs 64–71.
The table gives median milliseconds over eight pairs and median minor
faults over four separate pairs. Wins count faster elapsed times.

| Filesystem | Patches | Before (ms) | After (ms) | Wins | Minor faults before / after |
|---|---:|---:|---:|---:|---:|
| Btrfs | 1 | 5.74 | 5.54 | 4/8 | 106.5 / 106.5 |
| Btrfs | 8 | 16.00 | 16.54 | 4/8 | 108 / 108.5 |
| Btrfs | 64 | 102.19 | 101.98 | 5/8 | 123.5 / 117 |
| Btrfs | 512 | 1,073.67 | 886.28 | 7/8 | 230 / 197 |
| tmpfs | 1 | 3.94 | 3.93 | 4/8 | 106 / 107 |
| tmpfs | 8 | 8.00 | 7.85 | 6/8 | 108 / 108.5 |
| tmpfs | 64 | 41.04 | 39.24 | 7/8 | 123 / 117.5 |
| tmpfs | 512 | 519.26 | 365.92 | 8/8 | 229 / 196.5 |

With 512 edits the median fell 17% on Btrfs and 30% on tmpfs, with
about 14% fewer minor faults and peak RSS near 3 MiB. Short stacks
showed little benefit. The eight-patch Btrfs median rose 3.4%.

In a separate case one patch created 512 files. Reusing the last
creation-mode check within a patch and under the same existing parent
reduced probes from 513 to two. Median time fell from 162 to 132 ms on
Btrfs and 77 to 63 ms on tmpfs, with all ten pairs faster on each.

### Diff and refresh

GNU quilt's tests include many additions and deletions. The old code
launched `diff` for each one. The [direct writer](architecture.md#reversible-stacks)
can emit small one-sided unified text diffs in process. We compared it
with the old code in 87 targeted cases, including byte paths, binary
files and custom options. All 87 matched. Of 73 cases also compared
with GNU quilt, 67 matched it exactly. The six existing differences
concerned dash and backslash paths, executable creation and whitespace
trimming.

For 96 files on CPUs 94–95 the separate medians over nine timings and
nine resource runs per command were:

| Command | Elapsed (ms) before / after | CPU (ms) before / after | Minor faults before / after |
|---|---:|---:|---:|
| `diff` | 164.44 / 11.90 | 170.92 / 11.65 | 5,834 / 98 |
| `refresh` | 165.06 / 12.30 | 168.72 / 11.26 | 5,856 / 113 |

For a 1 MiB addition, median `diff` time fell from 15.86 to 9.41 ms
while peak RSS rose from 5,156 to 6,180 KiB. A file one byte larger
still used external `diff` (13.81 to 13.91 ms), as did a two-sided
edit (4.37 to 4.47 ms).

Across 181 `diff` and `refresh` calls in the full GNU suite, median
combined CPU time fell from 1.314 to 1.066 s and minor faults from
40,633 to 32,782 over three runs. A separate trace counted 167 labeled
`diff` invocations, down from 298.
