# Parallel push benchmarks: bquilt 0.1.3 and rapidquilt 0.7.1

bquilt 0.1.3 had a lower median elapsed time in **all 40 configurations**
on these two hosts. It won 143 of 144 kernel pairs and all 24 synthetic
pairs. The one loss was 2.6 ms on x86_64 XFS. Median peak RSS fell
37–59% in 22 separate kernel comparisons. Total CPU time rose in three
of the ten configurations we profiled.

The [eight-worker Btrfs repeat](#btrfs-with-eight-workers) compares
0.1.3 directly with both previous releases. Its median was 10.6% lower
than 0.1.2's on x86_64 and 16.3% lower on ARM64.

## What changed

Repeated edits to a file can copy much more than the patch changes.
The [worker keeps a sequence of edits](architecture.md#memory-and-replay)
until it needs a contiguous result. On Btrfs, writers claim
[directory lanes](architecture.md#scheduling-writes-and-ranking-errors)
so independent files in the same directory no longer send several
writers to contend for its lock. Renames join the lanes of all their
parents. A single hot directory can therefore limit a save to one writer.

On the EPYC host, the first eight physical cores span two L3 caches.
In an [instrumented experiment](benchmarks-0.1.2.md#placing-btrfs-writers-on-one-l3-cache)
the median save interval was 939 ms on four cores sharing one L3
and 1,093 ms on four cores split across the two. In that experiment an
observer changed every child thread's affinity through exit. In 0.1.3
only the writers [request a smaller mask](architecture.md#placing-btrfs-writers)
and only for large Btrfs saves. The timings below cover the whole command,
including topology lookup and the attempt to restore the writers' masks.

We checked this separately on 4,096-file trees. On x86_64 we sampled
per-thread CPU masks and write counts in `/proc` on eight pushes. The
four writers used one cache on CPUs 0–7, on the same cores with both
SMT threads available, and with a sparse mix of first and second
threads. We also saw placement on a denied save and its retry. All
20 narrowed threads returned to their original masks. With only two
or three allowed physical cores per cache, the mask stayed unchanged.
The ARM64 guest exposes no L3 in sysfs, so its pushes used the ordinary
scheduler.

## Timing and verification

We ran `push -a -F0` on the [67,062-patch Linux 6.4 series](benchmarks.md#kernel-series)
from [SUSE/kernel-source](https://github.com/SUSE/kernel-source/tree/6120b67f4ae5616f8347655d7492cd79be3bc72b).
This measures rapid mode. The quilt workflow saves a reversible stack
one patch at a time.

The [native CI builds](https://github.com/plusky/bquilt/actions/runs/52721429882)
used Blood 0.0.25, `BLOOD_CPU=generic` and
`blood build bquilt.main --release --opt 3`. We used the
[same rapidquilt executables](benchmarks-0.1.2.md#what-we-measured)
as in the 0.1.2 comparison, built in release mode with Rust 1.100.1
from [3f0242a](https://github.com/openSUSE/rapidquilt/tree/3f0242a57df81b5a4c36bf2e6698fc11d1ce0e41).
The x86_64 reference was cross-compiled; the ARM64 reference was built
natively. All timed processes ran natively.

| Executable | Architecture | SHA-256 |
|---|---|---|
| bquilt | x86_64 | `39ae21f3ef965f44c3b3b2149f322c384d81fc7125f1347826c06bd92cbac1bc` |
| bquilt | ARM64 | `f6337a2874022dafd19836a1e38a7dfdde944c3442188afd3823f2598dc8caae` |
| rapidquilt | x86_64 | `bdec3e319a63f9d510eb61c12864228f45be1e02ddae02ac51e6e764a72fca8d` |
| rapidquilt | ARM64 | `acb9a2e30683acad5715d2f9ba5c21a5cc6286c67125eafdd00e5db53f096c1b` |

### Machines and CPU masks

- **x86_64:** Two AMD EPYC 9354s, 64 physical cores, SMT, eight NUMA
  nodes and 755 GiB RAM. Linux 6.4, glibc 2.38. Btrfs on Kingston SATA
  SSD RAID1, XFS on Samsung NVMe RAID10, and tmpfs. The machine also
  hosted VMs. The storage devices differ, so a Btrfs–XFS comparison
  cannot isolate the effect of the filesystem.
- **ARM64:** KVM guest, 128 ThunderX2 vCPUs, one exposed NUMA node and
  122 GiB RAM. Linux 6.12, glibc 2.40. Btrfs with `compress=zstd:1` on
  a virtual disk, and tmpfs. Pinning here selects guest vCPUs.

The worker column gives the requested count. For a plain number N we
allowed CPUs 0 through N−1 before launching the program. On x86_64 each
is a different core. `16 SMT` allows 0–7 and 64–71 on eight cores.
`free` leaves all 128 CPUs available. `Default` also omits `--threads`.
Blood runs up to 64 workers per parallel loop. bquilt uses at most
four writers on a Btrfs root.

### Reproducing a pair

Use the [build and input instructions](benchmarks.md#reproducing-the-comparison)
and put the kernel source, patch tree and working copy on the same
filesystem. For the eight-worker hard-link case, run these commands
as an unprivileged user from the directory containing `linux-6.4/` and
`kernel-source/`. Start with two unused destination names.

```sh
umask 022
cp -al linux-6.4 tree-b
taskset -c 0-7 bquilt push -a -d tree-b -p "$PWD/kernel-source" -F0 --threads 8
cmp linux-6.4/series tree-b/.pc/applied-patches
cp -al linux-6.4 tree-r
taskset -c 0-7 rapidquilt push -a -d tree-r -p "$PWD/kernel-source" -F0 --threads 8
cmp linux-6.4/series tree-r/.pc/applied-patches
```

In the timed runs the harness set affinity before starting the timer.
It used `perf_counter_ns` around `subprocess.run`, capturing stdout and
stderr. Elapsed time includes process startup and writes through exit.
Preparation, verification, cleanup and later writeback are outside the
timer. We used a clean environment with no allocator overrides. Input
validation warmed the page cache. We left caches and host settings in
place. Reflink cases used `cp -a --reflink=always`. Dry runs used hard
links and `--dry-run`.

We checked exit status, paths, modes, file bytes, symlink targets and
`.pc/applied-patches` after each run. All 85,538 original paths had to
remain unchanged on dry runs. Full pushes had to agree on 88,521 paths.
We checked the [additional empty file](compatibility.md#rapidquilt-071)
requested by a Git patch separately, including its 0644 mode.

## Kernel elapsed time

Each cell gives the median (minimum–maximum) in seconds. We rotated
cases within each filesystem. rapidquilt ran first in pairs 1 and 4,
bquilt in 2 and 3. Wins count strict paired comparisons. Percentage
reductions use unrounded medians with rapidquilt as the baseline.

### x86_64

bquilt's median was 6.3–37.6% lower across 22 kernel configurations.
On Btrfs with hard links, going from one worker to eight cut the
median from 4.633 s to 1.342 s. Going from eight to 64 brought it
down to 1.231 s. Both parallel cases use at most four writers.

The only x86_64 loss came in the first 64-worker XFS pair: 573.9 ms
for bquilt and 571.3 ms for rapidquilt. bquilt won the other three by
110–156 ms. This was the only kernel case here with overlapping ranges.

In the unrestricted 64-worker Btrfs tests, host-wide `pswpout` rose
by 834 pages during the first rapidquilt reflink run and `pswpin` by
one during its second hard-link run. Those counters cover the whole
host, including VMs. We kept both pairs. Omitting the affected pair
from each case would leave bquilt's median 30.4% and 31.3% lower,
respectively.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.633 (4.551–4.669) | 4.945 (4.843–5.105) | 4/4 |
| Btrfs | Hard links | 8 | 1.342 (1.289–1.435) | 1.592 (1.571–1.720) | 4/4 |
| Btrfs | Hard links | 16 SMT | 1.311 (1.255–1.377) | 1.661 (1.639–1.881) | 4/4 |
| Btrfs | Hard links | 16 | 1.315 (1.270–1.352) | 1.785 (1.634–2.439) | 4/4 |
| Btrfs | Hard links | 64 | 1.231 (1.193–1.339) | 1.973 (1.925–2.058) | 4/4 |
| Btrfs | Hard links | 64 free | 1.270 (1.239–1.331) | 1.845 (1.824–1.884) | 4/4 |
| Btrfs | Hard links | Default | 1.262 (1.219–1.325) | 1.965 (1.920–1.999) | 4/4 |
| Btrfs | Reflinks | 64 free | 1.923 (1.898–2.543) | 2.797 (2.794–2.821) | 4/4 |
| Btrfs | Dry run | 64 free | 0.344 (0.303–0.353) | 0.452 (0.445–0.465) | 4/4 |
| tmpfs | Hard links | 1 | 2.688 (2.665–2.696) | 3.209 (3.185–3.217) | 4/4 |
| tmpfs | Hard links | 8 | 0.579 (0.570–0.586) | 0.664 (0.660–0.680) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.437 (0.432–0.445) | 0.521 (0.517–0.522) | 4/4 |
| tmpfs | Hard links | 16 | 0.442 (0.437–0.470) | 0.573 (0.540–0.698) | 4/4 |
| tmpfs | Hard links | 64 | 0.446 (0.427–0.470) | 0.539 (0.525–0.556) | 4/4 |
| tmpfs | Hard links | 64 free | 0.433 (0.408–0.470) | 0.509 (0.489–0.514) | 4/4 |
| tmpfs | Hard links | Default | 0.438 (0.418–0.478) | 0.586 (0.582–0.592) | 4/4 |
| tmpfs | Dry run | 1 | 1.912 (1.892–1.920) | 2.274 (2.268–2.285) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.346 (0.339–0.350) | 0.432 (0.424–0.435) | 4/4 |
| tmpfs | Dry run | 64 | 0.368 (0.355–0.377) | 0.492 (0.472–0.511) | 4/4 |
| tmpfs | Dry run | 64 free | 0.354 (0.295–0.370) | 0.438 (0.429–0.448) | 4/4 |
| XFS | Hard links | 16 SMT | 0.505 (0.496–0.513) | 0.605 (0.600–0.732) | 4/4 |
| XFS | Hard links | 64 | 0.476 (0.441–0.574) | 0.585 (0.571–0.601) | 3/4 |

### ARM64

bquilt won all 56 kernel pairs. The smallest median reduction was
3.8% on a single-worker tmpfs dry run. The largest was 60.5% on a
Btrfs reflink copy with 64 unrestricted workers. On hard-linked trees,
moving from one to 64 pinned workers sped up bquilt by 12.6× on tmpfs
and 2.7× on Btrfs. The guest exposes no L3 topology, so these results
also show how bquilt performs without the affinity change.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---|---:|---:|---:|
| Btrfs | Hard links | 1 | 11.830 (11.649–12.096) | 13.706 (13.534–14.527) | 4/4 |
| Btrfs | Hard links | 8 | 4.857 (4.722–5.128) | 7.955 (7.859–8.788) | 4/4 |
| Btrfs | Hard links | 16 | 4.554 (3.825–6.159) | 8.405 (8.102–8.822) | 4/4 |
| Btrfs | Hard links | 64 | 4.462 (4.245–4.587) | 9.472 (9.374–9.560) | 4/4 |
| Btrfs | Hard links | 64 free | 4.868 (4.648–5.058) | 11.857 (11.332–12.142) | 4/4 |
| Btrfs | Reflinks | 64 free | 5.267 (5.039–5.869) | 13.331 (12.917–13.663) | 4/4 |
| Btrfs | Dry run | 64 free | 0.518 (0.500–0.523) | 1.097 (1.092–1.154) | 4/4 |
| tmpfs | Hard links | 1 | 7.764 (7.685–7.800) | 8.949 (8.906–8.987) | 4/4 |
| tmpfs | Hard links | 8 | 1.372 (1.351–1.390) | 1.876 (1.826–1.914) | 4/4 |
| tmpfs | Hard links | 16 | 0.850 (0.840–0.860) | 1.390 (1.274–1.502) | 4/4 |
| tmpfs | Hard links | 64 | 0.617 (0.598–0.632) | 1.093 (1.070–1.114) | 4/4 |
| tmpfs | Dry run | 1 | 5.536 (5.525–5.577) | 5.754 (5.737–5.778) | 4/4 |
| tmpfs | Dry run | 16 | 0.656 (0.637–0.683) | 1.079 (1.055–1.102) | 4/4 |
| tmpfs | Dry run | 64 | 0.490 (0.477–0.501) | 1.002 (0.966–1.067) | 4/4 |

## Synthetic series

The [synthetic workload](benchmarks.md#generating-the-synthetic-series)
uses seed 12345 and applies 2,000 patches to 200 files on Btrfs. We
checked all 2,204 output paths. Each program ran first in three of
six pairs per case, with all CPUs available.

| Host | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|
| x86_64 | 1 free | 0.082 (0.081–0.082) | 0.126 (0.125–0.127) | 6/6 |
| x86_64 | 64 free | 0.040 (0.039–0.041) | 0.067 (0.065–0.074) | 6/6 |
| ARM64 | 1 free | 0.249 (0.245–0.287) | 0.333 (0.314–0.354) | 6/6 |
| ARM64 | 64 free | 0.094 (0.084–0.098) | 0.190 (0.182–0.229) | 6/6 |

bquilt used 25.1–50.6% less time by median across the four synthetic
cases. Together with the kernel comparisons, this gives 84 wins in 84
pairs when bquilt ran first and 83 in 84 when it ran second. In every
configuration the median stayed lower when we split the pairs by
program order and when we dropped any single pair. These checks cover
the samples above. They do not predict every run on other systems.

## Btrfs with eight workers

We repeated the hard-link case separately with both previous releases
and rapidquilt, using CPUs 0–7 on both hosts. In each block of four
rounds, every program occupied each position once and every ordered
pair ran back-to-back once. The table shows seconds, median (range),
over 12 rounds on x86_64 and eight on ARM64.

| Host | 0.1.3 | 0.1.2 | 0.1.1 | rapidquilt |
|---|---:|---:|---:|---:|
| x86_64 | 1.336 (1.269–1.384) | 1.495 (1.333–1.597) | 1.585 (1.470–1.660) | 1.594 (1.539–1.631) |
| ARM64 | 4.673 (4.457–4.864) | 5.583 (5.032–5.635) | 5.818 (5.237–6.054) | 7.999 (7.320–8.737) |

On x86_64, 0.1.3 beat rapidquilt and 0.1.1 in all 12 rounds. It beat
0.1.2 in 11, losing one by 2.3 ms. Its median was 16.2% lower than
rapidquilt's and 10.6% lower than 0.1.2's.

On ARM64, 0.1.3 beat all three other programs in every round. Its
median was 41.6% lower than rapidquilt's and 16.3% lower than 0.1.2's.
These 80 pushes are separate from the 168 pairs above.

### How the preview qualified

Before the full comparison we ran two independent sets on x86_64
Btrfs, with the same hard links, CPUs and worker count. Each set used
12 rounds. Each program occupied each position twice, and each ordered
pair ran back-to-back twice. In each set the preview had to beat the
[control](https://github.com/plusky/bquilt/actions/runs/52705340062)
with the rename fixes in at least ten paired runs, with lower median
and no higher p90, and have a lower median than both releases and
rapidquilt. We evaluated each set separately.

The [prior preview](https://github.com/plusky/bquilt/actions/runs/52705849623)
already grouped writes by directory and deferred worker edits. Comparing
it with the shared-L3 build includes both the affinity changes and how
workers claim whole lanes. The [access-time experiment](benchmarks-0.1.2.md#reading-hard-linked-kernel-trees)
was excluded. Times below are milliseconds, median (range). The p90 is
the 11th sorted time. Earlier and later split wins by whether the
shared-L3 build ran before or after its comparator in that round.

| Set | Program | Elapsed (ms) | p90 (ms) | Preview wins | Earlier | Later |
|---|---|---:|---:|---:|---:|---:|
| First | Shared L3 | 1,385.0 (1,328.3–1,448.2) | 1,416.3 | — | — | — |
| First | Control | 1,517.5 (1,440.6–1,609.1) | 1,603.0 | 12/12 | 6/6 | 6/6 |
| First | Prior preview | 1,469.4 (1,424.1–1,517.0) | 1,509.9 | 11/12 | 6/6 | 5/6 |
| First | 0.1.2 | 1,514.7 (1,451.7–1,680.4) | 1,614.5 | 12/12 | 6/6 | 6/6 |
| First | 0.1.1 | 1,545.1 (1,505.2–1,662.6) | 1,637.9 | 12/12 | 6/6 | 6/6 |
| First | rapidquilt | 1,639.7 (1,563.3–1,792.5) | 1,787.4 | 12/12 | 6/6 | 6/6 |
| Repeat | Shared L3 | 1,406.5 (1,325.0–1,469.9) | 1,451.6 | — | — | — |
| Repeat | Control | 1,571.7 (1,399.7–1,643.0) | 1,588.1 | 12/12 | 6/6 | 6/6 |
| Repeat | Prior preview | 1,461.2 (1,288.8–1,530.9) | 1,501.4 | 11/12 | 6/6 | 5/6 |
| Repeat | 0.1.2 | 1,531.7 (1,401.2–1,677.5) | 1,628.3 | 11/12 | 5/6 | 6/6 |
| Repeat | 0.1.1 | 1,579.0 (1,481.8–1,681.4) | 1,628.2 | 12/12 | 6/6 | 6/6 |
| Repeat | rapidquilt | 1,635.0 (1,516.4–1,825.5) | 1,709.8 | 12/12 | 6/6 | 6/6 |

Both sets met the criteria independently. The preview won every round
against the control and rapidquilt. Its medians were 15.5% and 14.0%
lower than rapidquilt's. Removing any one pair left at least a 13.1%
lead in each set. It lost once to 0.1.2 by 5.5 ms, and twice to the
prior preview by 3.3 and 112.2 ms. All 144 output trees passed and
neither set recorded any swap activity.

## Memory and context switches

These are separate `/usr/bin/time` and `--stats` measurements, two runs
per program per case. Each cell gives medians for **bquilt / rapidquilt**.
Peak RSS counts resident pages, including huge pages. Minor faults need
no disk read. Voluntary and involuntary switches count scheduling events;
neither gives the duration a thread spent waiting.

| Host | Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---|---|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 16 SMT | 1.08 / 1.85 | 267,289 / 453,126 | 71,768 / 326,018.5 | 527 / 485.5 |
| x86_64 | Btrfs | Hard links | 64 | 1.21 / 1.98 | 229,042 / 380,984 | 83,181.5 / 486,516 | 1,406 / 1,040.5 |
| x86_64 | Btrfs | Reflinks | 64 free | 1.20 / 1.91 | 225,947.5 / 406,770 | 126,349.5 / 574,676 | 1,066 / 852 |
| x86_64 | Btrfs | Dry run | 64 free | 1.22 / 1.98 | 227,042 / 400,539 | 3,474.5 / 16,606.5 | 1,457.5 / 968 |
| x86_64 | tmpfs | Hard links | 1 | 0.88 / 1.77 | 197,523.5 / 432,270 | 1 / 1 | 372.5 / 442.5 |
| x86_64 | tmpfs | Hard links | 16 SMT | 1.07 / 1.85 | 260,144.5 / 454,191 | 1,524 / 2,508.5 | 518.5 / 501 |
| x86_64 | tmpfs | Hard links | 64 | 1.23 / 2.00 | 217,072 / 396,572 | 3,836 / 23,812.5 | 1,842 / 1,970.5 |
| x86_64 | tmpfs | Dry run | 1 | 0.84 / 1.77 | 179,808 / 431,238 | 1 / 1 | 275.5 / 315.5 |
| x86_64 | tmpfs | Dry run | 16 SMT | 1.08 / 1.85 | 259,570.5 / 455,012 | 1,477 / 2,008.5 | 381 / 379 |
| x86_64 | tmpfs | Dry run | 64 | 1.22 / 2.00 | 209,953.5 / 380,077 | 3,894.5 / 25,866.5 | 1,290 / 1,713 |
| x86_64 | XFS | Hard links | 16 SMT | 1.09 / 1.84 | 264,453 / 451,232 | 4,209.5 / 4,281.5 | 583.5 / 666 |
| x86_64 | XFS | Hard links | 64 | 1.22 / 1.99 | 215,835.5 / 393,329.5 | 10,375.5 / 35,032.5 | 1,678 / 1,344 |
| ARM64 | Btrfs | Hard links | 16 | 1.13 / 2.19 | 10,702 / 22,289.5 | 110,693.5 / 306,843 | 6,206.5 / 8,876.5 |
| ARM64 | Btrfs | Hard links | 64 | 1.32 / 2.35 | 11,232 / 55,846.5 | 123,374 / 522,857.5 | 5,136 / 4,659 |
| ARM64 | Btrfs | Reflinks | 64 free | 1.32 / 2.35 | 11,041 / 60,068 | 160,951.5 / 622,424.5 | 5,456.5 / 4,513.5 |
| ARM64 | Btrfs | Dry run | 64 free | 1.30 / 2.34 | 11,441 / 59,354 | 2,553.5 / 12,431.5 | 413 / 1,480 |
| ARM64 | tmpfs | Hard links | 1 | 0.90 / 2.07 | 8,200 / 2,656 | 1 / 1 | 233.5 / 294.5 |
| ARM64 | tmpfs | Hard links | 16 | 1.13 / 2.19 | 10,802 / 22,637 | 1,449 / 1,122 | 136.5 / 227.5 |
| ARM64 | tmpfs | Hard links | 64 | 1.30 / 2.35 | 11,379 / 60,883 | 1,850 / 12,125 | 118 / 987 |
| ARM64 | tmpfs | Dry run | 1 | 0.85 / 2.07 | 7,935 / 2,644.5 | 1 / 1 | 79 / 58.5 |
| ARM64 | tmpfs | Dry run | 16 | 1.12 / 2.20 | 10,607.5 / 22,622.5 | 1,291 / 1,155 | 75 / 272.5 |
| ARM64 | tmpfs | Dry run | 64 | 1.31 / 2.33 | 11,214.5 / 58,057 | 1,683 / 11,871.5 | 82.5 / 517.5 |

Median peak RSS was lower in all 22 cases: 0.84–1.32 GiB for bquilt
and 1.77–2.35 GiB for rapidquilt. For the ARM64 tmpfs full push with
one worker, bquilt had 3.1 times as many minor faults despite its
smaller resident set. With 16 workers on the same filesystem it made
29% more voluntary context switches on the full push. Involuntary
switches rose in ten cases across the two hosts. We counted 11 major
faults across bquilt's x86_64 resource runs and zero for rapidquilt.
Neither program recorded a major fault in the ARM64 resource runs.

## Linux profiles

We ran [separate profiles](benchmarks.md#linux-counters) twice per tool
and case. Each cell gives medians for **bquilt / rapidquilt**. CPU time
sums user and system seconds across threads. The hardware counters
cover user space only: instructions and cycles in billions, and branch
misses as a percentage of branches. Queue time sums runnable threads'
delays from `/proc` samples roughly 15 ms apart. It can exceed elapsed
time. The sampler ran on CPUs outside the initial mask when possible;
unrestricted cases shared the machine with the sampler.

| Host | Filesystem | Tree | Workers | CPU (s) | Instructions (B) | Cycles (B) | Branch misses (%) | Queue (s) |
|---|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 8 | 6.37 / 9.32 | 6.52 / 6.36 | 4.37 / 4.47 | 2.67 / 3.64 | 0.05 / 0.06 |
| x86_64 | Btrfs | Hard links | 64 | 15.31 / 20.78 | 6.60 / 6.56 | 6.50 / 6.11 | 2.82 / 3.81 | 0.34 / 1.40 |
| x86_64 | tmpfs | Hard links | 64 | 15.58 / 11.51 | 6.57 / 6.55 | 6.43 / 5.66 | 2.78 / 3.61 | 0.48 / 1.70 |
| x86_64 | tmpfs | Hard links | 64 free | 17.62 / 12.76 | 6.58 / 6.56 | 6.67 / 6.16 | 2.78 / 3.62 | 0.22 / 0.13 |
| x86_64 | tmpfs | Dry run | 16 SMT | 3.33 / 3.61 | 6.38 / 5.44 | 5.47 / 4.72 | 2.64 / 2.84 | 0.04 / 0.06 |
| x86_64 | XFS | Hard links | 64 | 16.39 / 11.88 | 6.57 / 6.56 | 6.52 / 5.83 | 2.81 / 3.67 | 0.57 / 1.43 |
| ARM64 | Btrfs | Hard links | 64 | 31.38 / 62.60 | 6.92 / 6.93 | 14.02 / 16.32 | 4.83 / 8.06 | 1.62 / 3.89 |
| ARM64 | Btrfs | Dry run | 64 free | 13.43 / 20.25 | 6.79 / 5.88 | 12.65 / 12.79 | 4.62 / 5.49 | 0.34 / 0.95 |
| ARM64 | tmpfs | Hard links | 64 | 19.42 / 24.76 | 6.90 / 6.92 | 13.32 / 15.22 | 4.59 / 7.33 | 0.06 / 0.30 |
| ARM64 | tmpfs | Dry run | 16 | 7.15 / 9.64 | 6.71 / 5.59 | 9.35 / 9.92 | 4.45 / 5.37 | 0.03 / 0.44 |

The x86_64 64-worker full pushes on tmpfs (pinned and unrestricted)
and XFS used 35–38% more CPU time in bquilt despite shorter elapsed
times. bquilt used less CPU time in the other three x86_64 profiles.

Most of that extra CPU time was in the kernel. For example, on XFS
bquilt used 14.48 s of system CPU and 1.91 s of user CPU, compared
with 10.02 s and 1.86 s for rapidquilt. On eight-core Btrfs the
relationship reversed: 4.95 s of system CPU versus 7.90 s, with user
CPU near 1.4 s for both. On ARM64 bquilt used 22–50% less total CPU
time across all four cases.

All 160 hardware counter readings ran for the full enabled interval.
The scheduler samples accounted for 94.5–100% of process CPU time
(median 99.2%). In the x86_64 profiles we saw 34 thread samples
blocked in `expand_files` for rapidquilt and zero for bquilt. On
ARM64 we saw 12 and zero. These counts depend on sampling frequency
and the number of threads. See [descriptor allocation](architecture.md#cpu-pinning-and-worker-counts)
for why a parallel opener can have to wait.
