# Parallel push benchmarks: bquilt 0.1.1 and rapidquilt 0.7.1

For the newer release with Btrfs write batching, see the
[0.1.2 results](benchmarks-0.1.2.md).

In the original comparison, bquilt had a lower median elapsed time
in **all 40 configurations**.
It finished first in 141 of 144 kernel pairs and all 24 synthetic pairs.
On the kernel series, the median reduction ranged from 1.6% on eight
x86_64 cores with Btrfs to 51.5% on ARM64 Btrfs with reflinks and 64
unpinned workers. All three individual losses in that comparison were
on x86_64. In [repeat runs](#x86_64-repeat-runs) the eight-core Btrfs
result stayed close. In a [later comparison](#writer-scheduling),
rapidquilt had a 14 ms median lead there.

The kernel workload applies 67,062 patches to Linux 6.4. The patches
contain 413,617,421 bytes. Both tools report loading 89,154 files
totaling 1,063,834,823 bytes. A smaller synthetic series makes repeated
edits to 200 files. These measurements cover rapid mode. Quilt mode
saves a reversible stack one patch at a time and does different work.

- [Kernel elapsed time](#kernel-series-elapsed-time) shows how the same
  series scales with worker count and storage.
- [Peak memory, faults and switches](#kernel-series-memory-faults-and-context-switches)
  and [Linux counters](#what-the-linux-counters-explain) cover the separate
  instrumented runs.
- [Synthetic series](#synthetic-series) measures repeated edits to a small
  set of files. [Local builds](#local-build-comparison) give a second
  comparison using a different build environment.
- [Reproduction instructions](#reproducing-the-comparison) identify the
  inputs, build settings and commands.

## Hosts and filesystems

| Host | CPU and memory | Kernel and libc | Filesystem and storage |
|---|---|---|---|
| x86_64 bare metal | Two AMD EPYC 9354s, 64 cores, 128 hardware threads, 8 NUMA nodes, 755 GiB | Linux 6.4, glibc 2.38 | Btrfs on Kingston SATA SSD RAID1; XFS on Samsung NVMe RAID10; tmpfs in RAM |
| ARM64 KVM guest | ThunderX2, 128 vCPUs, 1 exposed NUMA node, 122 GiB | Linux 6.12, glibc 2.40 | Btrfs with `compress=zstd:1` on a virtual disk; tmpfs in RAM |

The original source, working tree and patches were on the filesystem
named in each row. The Btrfs and XFS tests on x86_64 used different
devices and RAID layouts. The bare-metal machine also ran VMs during
the tests. Comparing hosts changes the CPU, kernel, storage and
virtualization together. The tmpfs runs help isolate time spent on
storage, but still include filesystem calls, page faults and memory copies.

**CPU placement.** A number alone means that many workers pinned as a
group to the first N CPUs. On x86_64 these are distinct physical cores
through 64. `16 SMT` uses CPUs 0–7 and 64–71, both threads of eight
cores on one NUMA node. `1 free` and `64 free` request one or 64 workers
with the scheduler free to use any of the 128 CPUs. `Default` omits
`--threads`; both tools reported 128. These are requested worker counts.
Blood 0.0.25 runs up to 64 workers per parallel loop. bquilt also limits
concurrent [Btrfs writes](architecture.md#shared-file-operations).

## How to read the results

Each timing is the median and full range of elapsed seconds. The last
column counts pairs in which bquilt finished first. Small differences
with overlapping ranges can change order on a repeat run. The timer
covered process startup through exit, including writes on full pushes.
It excluded copying, verification, cleanup and any writeback after exit.
The kernel input checks read the trees before each set of trials, warming the
page cache. We did not flush caches or change host settings.

- **Hard links:** `cp -al` shares inodes with a read-only source tree.
  Replacing a file leaves the original inode intact.
- **Reflinks:** `cp -a --reflink=always` gives each copy its own inodes
  on Btrfs while initially sharing the data extents.
- **Dry run:** `--dry-run` on a fresh hard-linked tree skips file saves,
  rejects, backups and the applied list.

The original kernel tests used four pairs per configuration. In each
set, rapidquilt ran first in pairs 1 and 4, bquilt in pairs 2 and 3.
The order of configurations rotated. The synthetic tests used six pairs
with each tool starting three times.

Peak RSS and kernel counters come from separate runs with `--stats`.
Each value is the median of two measurements over the whole process
with `/usr/bin/time`.
RSS counts resident memory, including any transparent huge pages. Minor
faults count page faults handled without reading a page from storage.
A voluntary switch can occur when a thread waits for work, a lock or I/O.
An involuntary switch means the scheduler preempted the thread. Neither
counter measures how long the thread waited.

## Kernel series: elapsed time

The main tables use the native [CI builds](https://github.com/plusky/bquilt/actions/runs/52605782744).
Each row covers the same 67,062 patches. Compare rows with the same
tree preparation and CPU placement to see how worker count affects
elapsed time.

### x86_64

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.587 (4.552–4.629) | 4.958 (4.869–5.001) | 4/4 |
| Btrfs | Hard links | 8 | 1.548 (1.508–1.609) | 1.573 (1.562–1.654) | 3/4 |
| Btrfs | Hard links | 16 SMT | 1.469 (1.441–1.523) | 1.643 (1.591–1.724) | 4/4 |
| Btrfs | Hard links | 16 | 1.558 (1.479–1.618) | 1.780 (1.585–2.074) | 4/4 |
| Btrfs | Hard links | 64 | 1.567 (1.506–1.649) | 1.928 (1.886–1.985) | 4/4 |
| Btrfs | Hard links | 64 free | 1.568 (1.462–1.656) | 1.856 (1.774–1.898) | 4/4 |
| Btrfs | Hard links | Default | 1.482 (1.370–1.577) | 1.966 (1.933–1.992) | 4/4 |
| Btrfs | Reflinks | 64 free | 2.285 (2.126–2.370) | 2.825 (2.754–2.837) | 4/4 |
| Btrfs | Dry run | 64 free | 0.372 (0.347–0.390) | 0.458 (0.446–0.466) | 4/4 |
| tmpfs | Hard links | 1 | 2.742 (2.740–2.749) | 3.243 (3.238–3.249) | 4/4 |
| tmpfs | Hard links | 8 | 0.599 (0.591–0.617) | 0.673 (0.665–0.722) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.454 (0.447–0.459) | 0.525 (0.521–0.537) | 4/4 |
| tmpfs | Hard links | 16 | 0.453 (0.437–0.520) | 0.524 (0.486–0.598) | 3/4 |
| tmpfs | Hard links | 64 | 0.480 (0.466–0.496) | 0.559 (0.554–0.578) | 4/4 |
| tmpfs | Hard links | 64 free | 0.458 (0.436–0.474) | 0.506 (0.496–0.528) | 4/4 |
| tmpfs | Hard links | Default | 0.464 (0.458–0.485) | 0.601 (0.584–0.637) | 4/4 |
| tmpfs | Dry run | 1 | 1.960 (1.956–1.967) | 2.298 (2.298–2.304) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.369 (0.362–0.394) | 0.440 (0.428–0.458) | 4/4 |
| tmpfs | Dry run | 64 | 0.391 (0.386–0.394) | 0.487 (0.477–0.507) | 4/4 |
| tmpfs | Dry run | 64 free | 0.377 (0.371–0.390) | 0.450 (0.441–0.454) | 4/4 |
| XFS | Hard links | 16 SMT | 0.569 (0.513–0.652) | 0.608 (0.597–0.708) | 3/4 |
| XFS | Hard links | 64 | 0.501 (0.492–0.510) | 0.607 (0.571–0.744) | 4/4 |

On Btrfs, eight cores with SMT gave bquilt its shortest median for a
full push, 3.1 times as fast as one worker. Increasing the limit to 64
physical cores cost both programs time. With eight workers on eight
cores, the median gap was just 25 ms. In the second pair rapidquilt
finished 37 ms ahead of bquilt.

On tmpfs, moving from one to 16 workers cut the median from 2.742 to
0.453 seconds. Using both threads of eight cores was within 1 ms of
using 16 physical cores. The other two pairs that rapidquilt won were
the fourth on tmpfs with 16 physical cores (34 ms) and the first on
XFS with 16 SMT threads (9 ms). Across all 22 configurations, bquilt
led by 1.6–24.6% on median elapsed time and won 85 of 88 pairs.

#### x86_64 repeat runs

We repeated just the three configurations where rapidquilt won a pair.
We used the same executables, host, CPU masks and fresh hard-linked
trees. We timed one configuration at a time without instrumentation.
Each ran for four blocks of four pairs. In each block, rapidquilt
started first in pairs 1 and 4, bquilt in pairs 2 and 3. These results
are separate from the original comparison. Times are medians (ranges)
in seconds, bquilt first.

- **Btrfs, 8 workers on 8 cores:** 1.556 (1.432–1.676) vs 1.582 (1.484–1.678).
  bquilt won 9/16 pairs.
- **tmpfs, 16 workers on 16 cores:** 0.453 (0.406–0.552) vs 0.514 (0.473–0.649).
  bquilt won 16/16 pairs.
- **XFS, 16 SMT threads:** 0.507 (0.484–0.669) vs 0.596 (0.587–0.768).
  bquilt won 12/16 pairs.

On Btrfs, bquilt's median was 1.7% lower over all 16 pairs. In the
third block of four pairs its median was 1.7% higher. A short run on
this filesystem can put either tool first.

We also [profiled](#linux-counters) eight more pairs per configuration.
bquilt reached `Saving` first in all 24 pairs. It finished second twice,
once on Btrfs and once on XFS. The interval from `Saving` to exit took
bquilt 68 ms and 85 ms longer, respectively. We counted 264 thread
samples in `xfs_buf_lock` during bquilt's slowest XFS save and 239
during rapidquilt's. The other XFS saves had at most 51 each.
The original timed runs had no sampler, so we cannot tell which waits
occurred in those runs.

We tested a larger write buffer on the same eight-core Btrfs workload.
Raising `RAPIDQUILT_WRITE_BUFFER_SIZE` from `65536` to `1048576`
reduced bquilt's `write` calls during saving from 30,651 to 24,924
in eight instrumented pairs. In 16 separate pairs without instrumentation,
the larger buffer won eight times. Median elapsed time was 1.606 seconds
at 64 KiB and 1.609 seconds at 1 MiB. We kept the 64 KiB default.

### Writer scheduling

We tested whether saving neighboring files on the same worker would
reduce contention. Each of 12 rounds on x86_64 timed four programs:
the published bquilt 0.1.1 binary, the original rapidquilt 0.7.1
build, a local cross-build of the bquilt 0.1.1 tag, and a
prototype built the same way with only the write schedule changed.
Each ran once per round on a fresh hard-linked tree. We rotated the
order so that each program ran first, second, third and fourth three
times each. The timing runs had no instrumentation.

These are the same two executables as in the main table, including
the native CI build of bquilt. On Btrfs with eight cores the original
medians were 1.548 vs 1.573 seconds. The order reversed here, and
the change in bquilt's median exceeded the gap between the tools.
Times below are medians (ranges) in seconds, bquilt first.

- **Btrfs, 8 workers on 8 cores:** 1.603 (1.451–1.650) vs 1.589
  (1.492–1.705). bquilt won 4/12 rounds against rapidquilt.
- **XFS, 16 SMT threads:** 0.496 (0.485–0.606) vs 0.592 (0.582–0.726).
  bquilt won 11/12 rounds against rapidquilt.

We tested a different scheduling change on each filesystem, comparing
each prototype with the local build of the tag:

- **Btrfs:** To limit contention within a directory, each of four
  writers took up to eight adjacent single-file groups sharing a
  directory. The prototype took 1.494 (1.380–1.552) vs
  1.536 (1.410–1.638) seconds. It beat both original binaries in
  all 12 rounds but beat the local build in only 9/12.
- **XFS:** To test batching alone, each of 16 writers took up to eight
  adjacent groups across directory boundaries. The prototype took
  0.507 (0.487–0.618) vs 0.491 (0.482–0.614) seconds and beat the
  local build in 5/12 rounds.

We profiled four more rounds per filesystem. Each prototype shortened
the interval from `Saving` to `Arena` in two of four rounds compared
with its local control. On XFS, we counted 250 thread samples in
`xfs_buf_lock` during the slowest prototype save (269 ms).

We repeated the Btrfs test with just the prototype and the local
0.1.1 build on each host. Both used eight workers pinned to CPUs 0–7.
In each block of four pairs the prototype ran first in pairs 2 and 3.
These are separate, uninstrumented runs, prototype first below:

- **x86_64:** 1.505 (1.428–1.622) vs 1.548 (1.406–1.693) seconds,
  23/32 wins. The prototype had a lower median in all eight blocks.
- **ARM64:** 5.510 (5.266–5.948) vs 5.827 (5.587–6.207) seconds,
  7/8 wins.

The prototype reduced median elapsed time by 2.8% on x86_64 and 5.4%
on ARM64. This change is absent from the published 0.1.1 binaries.

### ARM64

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 11.890 (11.669–12.881) | 13.513 (13.154–16.243) | 4/4 |
| Btrfs | Hard links | 8 | 5.710 (5.603–5.794) | 8.265 (7.948–9.807) | 4/4 |
| Btrfs | Hard links | 16 | 5.343 (5.095–5.399) | 8.077 (8.010–8.235) | 4/4 |
| Btrfs | Hard links | 64 | 5.626 (5.465–5.745) | 9.577 (9.245–10.497) | 4/4 |
| Btrfs | Hard links | 64 free | 6.330 (5.842–6.876) | 11.368 (11.049–14.972) | 4/4 |
| Btrfs | Reflinks | 64 free | 6.773 (6.592–7.953) | 13.958 (13.202–17.452) | 4/4 |
| Btrfs | Dry run | 64 free | 0.520 (0.504–0.647) | 1.045 (1.033–1.166) | 4/4 |
| tmpfs | Hard links | 1 | 7.792 (7.638–7.949) | 8.817 (8.747–8.877) | 4/4 |
| tmpfs | Hard links | 8 | 1.413 (1.402–1.419) | 1.852 (1.802–1.944) | 4/4 |
| tmpfs | Hard links | 16 | 0.863 (0.858–0.867) | 1.331 (1.238–1.446) | 4/4 |
| tmpfs | Hard links | 64 | 0.606 (0.596–0.621) | 1.071 (1.061–1.114) | 4/4 |
| tmpfs | Dry run | 1 | 5.430 (5.401–5.494) | 5.595 (5.591–5.659) | 4/4 |
| tmpfs | Dry run | 16 | 0.657 (0.653–0.671) | 1.084 (1.027–1.135) | 4/4 |
| tmpfs | Dry run | 64 | 0.494 (0.488–0.500) | 0.935 (0.917–0.966) | 4/4 |

Both tools were fastest on Btrfs with 16 pinned workers in full pushes.
With 64 unpinned workers, bquilt's median rose from 0.520 seconds for
a dry run to 6.330 seconds when saving changes to a hard-linked tree.
Changing to reflinks added 0.44 seconds for bquilt and 2.59 seconds
for rapidquilt.

On tmpfs, moving from one to 64 pinned workers sped up the full push
by a factor of 12.9 for bquilt and 8.2 for rapidquilt. The smallest
ARM64 lead was 3.0% in the single-worker dry run. bquilt finished first
in all 56 ARM64 kernel pairs.

## Kernel series: memory, faults and context switches

Each cell gives the median for **bquilt / rapidquilt**. The kernel
charges each task for faults and context switches. A program can
have fewer faults but more resident memory when its allocations use
larger pages. The [huge-page comparison](#minor-faults-and-huge-pages)
changes one setting in each child process to measure this effect.

### x86_64 resource use

| Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---:|---:|---:|---:|---:|
| Btrfs | Hard links | 16 SMT | 1.11 / 1.84 | 284,257 / 465,254 | 71,206 / 324,052 | 558 / 573 |
| Btrfs | Hard links | 64 | 1.25 / 1.92 | 260,291 / 413,486 | 56,661 / 491,867 | 1,476 / 1,132 |
| Btrfs | Reflinks | 64 free | 1.23 / 1.86 | 292,734 / 435,454 | 114,660 / 571,904 | 986 / 935 |
| Btrfs | Dry run | 64 free | 1.25 / 1.88 | 255,731 / 428,914 | 3,451 / 18,515 | 1,342 / 831 |
| tmpfs | Hard links | 1 | 0.88 / 1.76 | 215,429 / 446,932 | 1 / 1 | 388 / 460 |
| tmpfs | Hard links | 16 SMT | 1.11 / 1.84 | 282,106 / 467,624 | 1,460 / 2,516 | 542 / 583 |
| tmpfs | Hard links | 64 | 1.28 / 1.94 | 275,315 / 433,972 | 4,122 / 27,171 | 1,738 / 3,182 |
| tmpfs | Dry run | 1 | 0.84 / 1.76 | 199,552 / 446,408 | 1 / 1 | 275 / 320 |
| tmpfs | Dry run | 16 SMT | 1.10 / 1.84 | 280,994 / 467,592 | 1,503 / 2,122 | 406 / 400 |
| tmpfs | Dry run | 64 | 1.28 / 1.91 | 271,702 / 431,867 | 3,714 / 26,900 | 1,357 / 1,712 |
| XFS | Hard links | 16 SMT | 1.12 / 1.84 | 286,590 / 466,636 | 4,070 / 4,236 | 586 / 610 |
| XFS | Hard links | 64 | 1.27 / 1.93 | 272,158 / 427,489 | 10,202 / 34,484 | 1,657 / 1,728 |

bquilt used 33–52% less peak memory and recorded 33–55% fewer minor
faults across these 12 comparisons. Voluntary switches fell or stayed
the same, while involuntary switches rose in four cases. Across the
48 resource runs, bquilt recorded seven major faults on XFS and one in
a tmpfs dry run, both with 16 SMT threads. rapidquilt recorded none.

### ARM64 resource use

| Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---:|---:|---:|---:|---:|
| Btrfs | Hard links | 16 | 1.14 / 2.19 | 10,772 / 21,796 | 122,496 / 291,256 | 7,865 / 8,679 |
| Btrfs | Hard links | 64 | 1.36 / 2.35 | 11,074 / 60,274 | 131,596 / 515,608 | 5,859 / 4,882 |
| Btrfs | Reflinks | 64 free | 1.37 / 2.35 | 11,148 / 61,342 | 182,144 / 603,166 | 6,770 / 5,156 |
| Btrfs | Dry run | 64 free | 1.34 / 2.34 | 11,196 / 57,995 | 2,475 / 12,161 | 1,029 / 1,736 |
| tmpfs | Hard links | 1 | 0.90 / 2.07 | 7,417 / 2,654 | 1 / 1 | 212 / 291 |
| tmpfs | Hard links | 16 | 1.15 / 2.19 | 10,744 / 21,676 | 1,341 / 1,280 | 120 / 368 |
| tmpfs | Hard links | 64 | 1.36 / 2.34 | 11,236 / 61,138 | 1,786 / 12,966 | 85 / 1,343 |
| tmpfs | Dry run | 1 | 0.86 / 2.07 | 8,330 / 2,648 | 1 / 1 | 50 / 64 |
| tmpfs | Dry run | 16 | 1.14 / 2.19 | 10,838 / 23,435 | 1,294 / 1,248 | 56 / 317 |
| tmpfs | Dry run | 64 | 1.35 / 2.35 | 11,416 / 58,906 | 1,581 / 11,656 | 78 / 312 |

Across these ten comparisons, bquilt used 41–59% less peak memory.
The single-worker tmpfs runs still recorded 2.8 times as many minor
faults on a full push and 3.1 times as many on a dry run. With 16
workers on tmpfs, voluntary switches were 4.8% higher on a full push
and 3.7% higher on a dry run. With 64 workers on the same filesystem,
they fell by about 86% in both cases. Involuntary switches rose in two
Btrfs comparisons. Neither tool incurred major faults on ARM64.

### Stress test: repeated empty patches

The kernel memory savings did not carry over to every workload. In a
separate ARM64 Btrfs dry run, the series named the same zero-byte patch
65,536 times. We measured resources over four pairs per setting with
`--stats`. This test had no elapsed-time comparison.

- With one worker on two vCPUs, median peak RSS was 11.0 MiB for bquilt
  and 15.2 MiB for rapidquilt.
- With **32 workers on those two vCPUs**, bquilt used **85.1 vs 46.8 MiB**
  and recorded 261.5 vs 162.5 voluntary switches.
- With 32 workers on 32 vCPUs, peak RSS was 139.8 vs 146.4 MiB and
  voluntary switches were 281.5 vs 877.5.

## Synthetic series

These are repeated fixed-width substitutions. Once bquilt indexes a
file, it can reuse the line offsets and [update it in memory](architecture.md#memory-and-replay).
This series exercises that case heavily. With `--threads 64`, the first
256-patch batch can use up to 32 applying workers. Subsequent full batches
of 204 patches use up to 26. The Btrfs writer limit is four.

| Host | Filesystem | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---|---:|---:|---:|
| x86_64 | Btrfs | 1 free | 0.082 (0.081–0.083) | 0.123 (0.121–0.124) | 6/6 |
| x86_64 | Btrfs | 64 free | 0.043 (0.041–0.045) | 0.068 (0.066–0.125) | 6/6 |
| ARM64 | Btrfs | 1 free | 0.251 (0.244–0.257) | 0.323 (0.320–0.343) | 6/6 |
| ARM64 | Btrfs | 64 free | 0.101 (0.097–0.109) | 0.175 (0.172–0.182) | 6/6 |

## What the Linux counters explain

### Minor faults and huge pages

An earlier dry run on ARM64 with 64 pinned workers and tmpfs reproduced
the high minor-fault count. bquilt **0.1.0** used less peak memory than
rapidquilt (1.24 vs 2.35 GiB) but took **259,840 vs 53,366 minor faults**
in two-run medians. On x86_64 the same comparison went the other way:
321,728 vs 478,001. One fault can populate a whole huge page, so the
fault count alone is a poor estimate of memory use.

To isolate that effect, we repeated the tmpfs dry runs with the host's
transparent huge page policy and with `PR_SET_THP_DISABLE` set in the
child before `exec`. Both hosts had the `always` policy and 4 KiB base
pages. We used the original read-only tree directly and verified it after
each run. At the `Arena Statistics` message we recorded `AnonHugePages`
from `/proc/self/smaps_rollup` and cumulative faults and context switches
from `getrusage`. The huge-page value is a snapshot. Backing can vary
between runs, even on the same host with the same policy.

The two counter columns show **host policy / huge pages disabled** for
the program on that row. The huge-page column shows GiB under the host
policy. With huge pages disabled, every snapshot read zero. Each cell
uses two runs per setting.

| Host | Workers | Program | Anonymous huge pages (GiB) | Minor faults | Voluntary switches |
|---|---:|---|---:|---:|---:|
| x86_64 | 16 SMT | bquilt 0.1.0 | 0.08 | 273,657 / 294,935 | 37,790 / 38,368 |
| x86_64 | 16 SMT | bquilt 0.1.1 | 0.07 | 280,667 / 301,642 | 777 / 784 |
| x86_64 | 16 SMT | rapidquilt | 0.09 | 462,423 / 479,093 | 1,934 / 1,926 |
| x86_64 | 64 | bquilt 0.1.0 | 0.16 | 306,448 / 337,434 | 66,836 / 62,074 |
| x86_64 | 64 | bquilt 0.1.1 | 0.21 | 284,206 / 334,161 | 3,179 / 3,726 |
| x86_64 | 64 | rapidquilt | 0.19 | 452,648 / 484,016 | 27,179 / 25,864 |
| ARM64 | 16 | bquilt 0.1.0 | 0.26 | 207,950 / 295,497 | 37,798 / 40,170 |
| ARM64 | 16 | bquilt 0.1.1 | 1.13 | 10,723 / 301,372 | 630 / 960 |
| ARM64 | 16 | rapidquilt | 2.08 | 21,302 / 479,344 | 1,156 / 2,487 |
| ARM64 | 64 | bquilt 0.1.0 | 0.29 | 259,134 / 333,274 | 38,934 / 40,220 |
| ARM64 | 64 | bquilt 0.1.1 | 1.33 | 11,142 / 335,234 | 1,448 / 5,515 |
| ARM64 | 64 | rapidquilt | 2.07 | 59,156 / 484,125 | 11,178 / 25,166 |

With 64 ARM64 workers, disabling huge pages reversed the minor-fault
comparison between bquilt 0.1.0 and rapidquilt. In 0.1.1, the kernel
backed 1.33 GiB of bquilt's allocations with huge pages, up from
0.29 GiB. Without them the two bquilt versions recorded nearly the
same number of faults. The large drop under the host policy therefore
depends on how the kernel backs those allocations.

### Voluntary switches

At the `Arena Statistics` message on x86_64 with 16 SMT threads and the
host huge-page policy, bquilt went from 37,790 voluntary switches in
0.1.0 to 777 in 0.1.1. rapidquilt recorded 1,934. Sampling identified
two sources of contention: growing the file descriptor table during
parallel opens and freeing many small allocations at batch boundaries.
Version 0.1.1 grows the table before large parallel pushes and frees
patch data in blocks with fewer workers. The effect on switch counts
depends on the worker count and the filesystem.

### CPU time and instructions

The figures below come from two separately instrumented runs per tool
and configuration. Each cell shows **bquilt / rapidquilt**. CPU time
adds user and system time across threads. The processor counters cover
user space only. The branch miss rate is the percentage of branches
the CPU mispredicted.

The last column divides CPU time by elapsed time between the `Saving`
and `Arena Statistics` messages. It estimates the average number of
CPUs busy during that interval. A thread blocked on I/O consumes little
CPU time. Dry runs skip the save phase.

| Host | Filesystem | Tree | Workers | CPU seconds | Billion instructions | Branch misses (%) | CPUs during save |
|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | tmpfs | Dry run | 16 SMT | 3.60 / 3.60 | 6.90 / 5.45 | 2.49 / 2.85 | — |
| x86_64 | tmpfs | Hard links | 64 | 16.65 / 12.40 | 7.08 / 6.56 | 2.62 / 3.63 | 50.00 / 48.71 |
| x86_64 | tmpfs | Hard links | 64 free | 17.27 / 13.13 | 7.09 / 6.56 | 2.61 / 3.62 | 50.54 / 54.13 |
| x86_64 | Btrfs | Hard links | 64 | 17.12 / 20.11 | 7.09 / 6.56 | 2.65 / 3.80 | 3.60 / 7.45 |
| x86_64 | Btrfs | Hard links | 8 | 7.13 / 8.93 | 7.01 / 6.36 | 2.52 / 3.68 | 3.59 / 5.22 |
| x86_64 | XFS | Hard links | 64 | 16.73 / 12.71 | 7.08 / 6.55 | 2.63 / 3.68 | 32.43 / 42.59 |
| ARM64 | tmpfs | Dry run | 16 | 7.46 / 9.59 | 7.61 / 5.58 | 4.02 / 5.32 | — |
| ARM64 | tmpfs | Hard links | 64 | 20.03 / 24.50 | 7.80 / 6.93 | 4.19 / 7.31 | 43.94 / 40.02 |
| ARM64 | Btrfs | Hard links | 64 | 32.52 / 60.52 | 7.80 / 6.86 | 4.39 / 8.08 | 2.04 / 4.00 |
| ARM64 | Btrfs | Dry run | 64 free | 14.26 / 19.37 | 7.68 / 5.84 | 4.18 / 5.60 | — |

On x86_64 with 64 pinned workers, bquilt averaged 3.6 CPUs while saving
on Btrfs, 32 on XFS and 50 on tmpfs. With the four-writer Btrfs limit
it used fewer CPU seconds than rapidquilt. On XFS and tmpfs it finished
sooner while using more CPU seconds. On all six x86_64 profiles bquilt
retired more user-space instructions and had a lower branch miss rate.

On ARM64, bquilt used fewer CPU seconds in all four profiles despite
retiring more user-space instructions. With 64 workers the Btrfs save
averaged just two busy CPUs for bquilt and four for rapidquilt. The
same push on tmpfs kept about 44 and 40 CPUs busy, respectively.

### Where one ARM64 worker spent its time

We also sampled user-space cycles during a single-worker tmpfs dry run
with `perf record -F 813 -e cycles:u --call-graph fp`. This used a
separate build with symbols at [78f8ba5](https://github.com/plusky/bquilt/commit/78f8ba5dd57577230bce20ef6ae5b4b93f9fb405).
Its machine code differs from the packaged executable, so the profile
is a guide to where the work goes.

Counting bytes accounted for 13.6% of sampled cycles, mostly counting
newlines while locating successive edits. Finding the end of a line
accounted for 12.3%, largely while parsing hunks. `memcpy` accounted for
10.8%, including 4.4% of total cycles spent assembling files from saved
ranges. Matching text across range boundaries lets bquilt postpone that
copy when a later hunk overlaps earlier edits.

## Local build comparison

We also tested an [earlier build](https://github.com/plusky/bquilt/commit/78f8ba5dd57577230bce20ef6ae5b4b93f9fb405)
made on the ARM64 host and cross-linked for x86_64. This build predates
the final quilt replay fixes. It used the same parallel push code and
rapidquilt executables. These separate runs include normal run-to-run
variation as well as any effects of compiling and linking elsewhere.
The local build led all 36 kernel and four synthetic medians. It won
142/144 kernel pairs and 24/24 synthetic pairs. Both losses came in
close comparisons: eight cores on x86_64 Btrfs and a single-worker
ARM64 dry run on tmpfs.

An [independent native CI build](https://github.com/plusky/bquilt/actions/runs/52589962014)
of that earlier commit also led all 40 medians, winning 140/144 kernel
pairs and 24/24 synthetic pairs. rapidquilt was faster once each on
x86_64 Btrfs with eight and 16 physical cores, x86_64 XFS with 64 cores,
and the single-worker ARM64 tmpfs dry run.

<details>
<summary>Local builds: elapsed seconds, peak memory and scheduler counters</summary>

### Local x86_64 build

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.616 (4.575–4.658) | 5.085 (4.952–5.259) | 4/4 |
| Btrfs | Hard links | 8 | 1.532 (1.501–1.635) | 1.573 (1.505–1.650) | 3/4 |
| Btrfs | Hard links | 16 SMT | 1.493 (1.346–1.541) | 1.620 (1.435–1.871) | 4/4 |
| Btrfs | Hard links | 16 | 1.500 (1.460–1.644) | 1.754 (1.711–1.972) | 4/4 |
| Btrfs | Hard links | 64 | 1.578 (1.522–1.629) | 1.917 (1.885–1.951) | 4/4 |
| Btrfs | Hard links | 64 free | 1.533 (1.464–1.614) | 1.833 (1.768–1.874) | 4/4 |
| Btrfs | Hard links | Default | 1.580 (1.526–1.641) | 1.978 (1.912–2.006) | 4/4 |
| Btrfs | Reflinks | 64 free | 2.250 (2.166–2.354) | 2.764 (2.752–2.775) | 4/4 |
| Btrfs | Dry run | 64 free | 0.357 (0.340–0.365) | 0.444 (0.433–0.454) | 4/4 |
| tmpfs | Hard links | 1 | 2.747 (2.743–2.749) | 3.242 (3.234–3.259) | 4/4 |
| tmpfs | Hard links | 8 | 0.589 (0.585–0.602) | 0.669 (0.667–0.671) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.454 (0.442–0.470) | 0.523 (0.521–0.527) | 4/4 |
| tmpfs | Hard links | 16 | 0.459 (0.413–0.490) | 0.548 (0.532–0.631) | 4/4 |
| tmpfs | Hard links | 64 | 0.460 (0.444–0.478) | 0.553 (0.542–0.569) | 4/4 |
| tmpfs | Hard links | 64 free | 0.453 (0.427–0.464) | 0.503 (0.484–0.505) | 4/4 |
| tmpfs | Hard links | Default | 0.435 (0.397–0.470) | 0.571 (0.562–0.584) | 4/4 |
| tmpfs | Dry run | 1 | 1.960 (1.954–1.963) | 2.292 (2.291–2.296) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.362 (0.356–0.365) | 0.428 (0.424–0.434) | 4/4 |
| tmpfs | Dry run | 64 | 0.369 (0.360–0.384) | 0.483 (0.471–0.514) | 4/4 |
| tmpfs | Dry run | 64 free | 0.371 (0.341–0.375) | 0.436 (0.430–0.440) | 4/4 |
| XFS | Hard links | 16 SMT | 0.522 (0.499–0.617) | 0.723 (0.615–0.742) | 4/4 |
| XFS | Hard links | 64 | 0.473 (0.454–0.480) | 0.599 (0.577–0.715) | 4/4 |

Each cell below shows bquilt / rapidquilt.

| Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---:|---:|---:|---:|---:|
| Btrfs | Hard links | 16 SMT | 1.10 / 1.85 | 288,078 / 464,719 | 88,792 / 330,560 | 555 / 647 |
| Btrfs | Hard links | 64 | 1.29 / 1.96 | 259,223 / 408,104 | 65,716 / 486,532 | 1,463 / 2,432 |
| Btrfs | Reflinks | 64 free | 1.27 / 1.92 | 264,970 / 411,980 | 78,728 / 578,787 | 968 / 790 |
| Btrfs | Dry run | 64 free | 1.27 / 1.92 | 250,212 / 425,003 | 3,297 / 17,490 | 1,357 / 832 |
| tmpfs | Hard links | 1 | 0.88 / 1.77 | 208,342 / 439,807 | 1 / 1 | 396 / 456 |
| tmpfs | Hard links | 16 SMT | 1.11 / 1.84 | 278,051 / 465,484 | 1,520 / 2,008 | 536 / 556 |
| tmpfs | Hard links | 64 | 1.29 / 1.99 | 230,028 / 402,378 | 3,896 / 26,109 | 1,762 / 1,397 |
| tmpfs | Dry run | 1 | 0.84 / 1.77 | 189,996 / 439,136 | 1 / 4 | 272 / 314 |
| tmpfs | Dry run | 16 SMT | 1.11 / 1.85 | 278,676 / 463,700 | 1,484 / 2,340 | 414 / 460 |
| tmpfs | Dry run | 64 | 1.27 / 1.94 | 236,240 / 394,358 | 3,382 / 25,354 | 1,286 / 984 |
| XFS | Hard links | 16 SMT | 1.14 / 1.85 | 288,759 / 464,699 | 4,345 / 4,949 | 610 / 594 |
| XFS | Hard links | 64 | 1.30 / 1.95 | 224,728 / 406,626 | 9,828 / 34,976 | 1,580 / 1,698 |

### Local ARM64 build

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 12.156 (11.409–12.269) | 13.289 (12.863–13.657) | 4/4 |
| Btrfs | Hard links | 8 | 5.772 (5.634–5.929) | 7.323 (7.181–7.707) | 4/4 |
| Btrfs | Hard links | 16 | 5.259 (4.906–5.442) | 7.892 (7.419–8.084) | 4/4 |
| Btrfs | Hard links | 64 | 5.675 (5.346–6.002) | 9.621 (9.474–9.796) | 4/4 |
| Btrfs | Hard links | 64 free | 6.140 (5.921–6.281) | 11.608 (10.754–12.098) | 4/4 |
| Btrfs | Reflinks | 64 free | 7.941 (6.770–8.843) | 13.850 (13.118–15.606) | 4/4 |
| Btrfs | Dry run | 64 free | 0.522 (0.506–0.630) | 1.029 (1.004–1.065) | 4/4 |
| tmpfs | Hard links | 1 | 7.725 (7.676–7.756) | 8.866 (8.756–8.941) | 4/4 |
| tmpfs | Hard links | 8 | 1.429 (1.419–1.444) | 1.909 (1.824–1.945) | 4/4 |
| tmpfs | Hard links | 16 | 0.882 (0.871–0.904) | 1.379 (1.290–1.431) | 4/4 |
| tmpfs | Hard links | 64 | 0.617 (0.607–0.649) | 1.153 (1.125–1.193) | 4/4 |
| tmpfs | Dry run | 1 | 5.456 (5.442–5.645) | 5.603 (5.578–5.715) | 3/4 |
| tmpfs | Dry run | 16 | 0.680 (0.666–0.692) | 1.118 (1.015–1.148) | 4/4 |
| tmpfs | Dry run | 64 | 0.493 (0.484–0.499) | 0.963 (0.948–1.001) | 4/4 |

Each cell below shows bquilt / rapidquilt.

| Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---:|---:|---:|---:|---:|
| Btrfs | Hard links | 16 | 1.16 / 2.20 | 10,946 / 22,589 | 126,446 / 293,599 | 7,858 / 8,272 |
| Btrfs | Hard links | 64 | 1.37 / 2.35 | 11,264 / 60,948 | 142,273 / 520,520 | 5,972 / 3,755 |
| Btrfs | Reflinks | 64 free | 1.37 / 2.34 | 11,066 / 58,409 | 178,280 / 600,920 | 6,308 / 5,504 |
| Btrfs | Dry run | 64 free | 1.36 / 2.35 | 11,422 / 58,286 | 2,790 / 11,500 | 782 / 1,094 |
| tmpfs | Hard links | 1 | 0.90 / 2.07 | 8,340 / 2,700 | 1 / 2 | 194 / 283 |
| tmpfs | Hard links | 16 | 1.15 / 2.20 | 10,760 / 22,270 | 1,284 / 1,448 | 123 / 572 |
| tmpfs | Hard links | 64 | 1.34 / 2.35 | 11,258 / 61,394 | 1,983 / 12,732 | 252 / 716 |
| tmpfs | Dry run | 1 | 0.86 / 2.07 | 8,358 / 2,647 | 1 / 2 | 69 / 72 |
| tmpfs | Dry run | 16 | 1.17 / 2.19 | 10,266 / 22,756 | 1,332 / 1,209 | 52 / 295 |
| tmpfs | Dry run | 64 | 1.37 / 2.34 | 11,326 / 60,740 | 1,932 / 12,765 | 98 / 1,666 |

With one worker on ARM64 tmpfs, the local build used less than half the
peak memory but recorded about three times as many minor faults. With
16 workers it also recorded more voluntary switches in the dry run.

### Synthetic series with local builds

| Host | Filesystem | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| x86_64 | Btrfs | 1 free | 0.084 (0.083–0.085) | 0.090 (0.090–0.092) | 6/6 |
| x86_64 | Btrfs | 64 free | 0.043 (0.041–0.044) | 0.069 (0.065–0.072) | 6/6 |
| ARM64 | Btrfs | 1 free | 0.249 (0.242–0.256) | 0.315 (0.307–0.340) | 6/6 |
| ARM64 | Btrfs | 64 free | 0.106 (0.099–0.112) | 0.175 (0.166–0.181) | 6/6 |

</details>

## Reproducing the comparison

Use the [bquilt release source](https://github.com/plusky/bquilt/tree/v0.1.1)
and [rapidquilt 3f0242a](https://github.com/openSUSE/rapidquilt/tree/3f0242a57df81b5a4c36bf2e6698fc11d1ce0e41).
Build bquilt with Blood 0.0.25, `BLOOD_CPU=generic` and
`blood build bquilt.main --release --opt 3 -o ./bquilt`. For rapidquilt
we used Rust 1.100.1 and `cargo build --release --locked` with a native
ARM64 build and an x86_64 cross-build linked with Zig 0.12.0. Use
independent executables: the `rapidquilt` alias in a bquilt package
runs bquilt.

[CI](https://github.com/plusky/bquilt/actions/runs/52605782744) built
stripped position-independent executables natively on Ubuntu 24.04 for
both architectures. The [earlier local build](#local-build-comparison)
used the ARM64 host, with Clang 21 and Zig 0.12.0 to cross-link for
x86_64 and glibc 2.34. That x86_64 executable was unstripped and non-PIE.

Both hosts used 4 KiB pages. rapidquilt used its usual tikv-jemalloc
allocator (`LG_PAGE=12`, `LG_VADDR=48`). The x86_64 runner started with a
clean environment. The ARM64 runner inherited the user's environment.
Neither set allocator overrides. For bquilt, `GLIBC_TUNABLES` or an
explicit glibc mmap, trim or top-padding setting disables the
[large-series heap adjustments](architecture.md#memory-and-replay).

### Kernel series

This follows the [kernel-source workload](https://github.com/openSUSE/rapidquilt/pull/48#issuecomment-7738551477).
Use a pristine `linux-6.4/` and a checkout of
[SLE15-SP7 kernel-source](https://github.com/SUSE/kernel-source/tree/6120b67f4ae5616f8347655d7492cd79be3bc72b)
in `kernel-source/`. Put both on the filesystem under test, including
for tmpfs. To prepare the disposable input once:

```sh
umask 022
find linux-6.4 -type f -exec chmod a-w,a+r {} +
(cd kernel-source && scripts/guards < series.conf) > linux-6.4/series
chmod 0644 linux-6.4/series
wc -l linux-6.4/series
sha256sum linux-6.4/series
find linux-6.4 kernel-source -name .git -prune -o -type f -exec sha256sum {} + >/dev/null
```

The series had 67,062 lines and SHA-256
`a5feedf2fd65ec7625caf15aaa19bc7367983fa37f074685cdab5856c8177c90`.
The harness set `umask 022` and ran both commands as an unprivileged user.
For each trial, use a fresh `work/` and select the executable under test.
This example uses 64 pinned workers:

```sh
cp -al linux-6.4 work
time taskset -c 0-63 ./bquilt push -a -F0 --threads 64 -d work -p "$PWD/kernel-source"
cmp linux-6.4/series work/.pc/applied-patches
```

Change the copy command for reflinks and omit `taskset` for unrestricted
scheduling. For a dry run, skip `cmp` and check that the tree is unchanged.
For a separate resource measurement on another fresh copy:

```sh
taskset -c 0-63 /usr/bin/time -f 'RSS_KiB=%M minor=%R major=%F voluntary=%w involuntary=%c' \
  ./bquilt push -a -F0 --threads 64 --stats -d work -p "$PWD/kernel-source"
```

Each run checked the exit status, paths, modes, file contents and symlink
targets, including `.pc/`. The dry runs left all 85,538 paths unchanged.
The full pushes matched on 88,521 paths and the exact applied list.
bquilt also created the empty mode-0644 file
`drivers/gpu/drm/ci/xfails/virtio_gpu-none-flakes.txt` requested by a
[Git mode-only patch](../README.md#rapidquilt-071). That file was checked
separately. The harness also verified the original and patch trees before
and after each set of runs.

### Linux counters

For a separate CPU profile, run on another fresh tree. This example
uses the `perf` command where user-space hardware counters are available:

```sh
taskset -c 0-63 perf stat -e cycles:u,instructions:u,branches:u,branch-misses:u \
  ./bquilt push -a -F0 --threads 64 -d work -p "$PWD/kernel-source"
```

We used `perf_event_open` with inheritance enabled for the command's
threads. The counters exclude kernel code. CPU seconds from `wait4`
include user and system time across threads. We sampled each thread's
`stat`, `schedstat` and `wchan` under `/proc`, waiting 15 ms between
scans in the original comparison. For the x86_64 repeat profiles we
ran the sampler on the other CPU socket and waited 5 ms between scans.
We recorded `getrusage` and `/proc/self/io` at progress messages.
Sampling can miss short waits and short-lived threads.
The interval between the saving and arena messages includes writing
the applied list in bquilt. rapidquilt writes it after the arena
message. Whole-process measurements cover both.

To see whether transparent huge pages explain a difference in minor
faults on your machine, run the same dry run twice. The second command
disables huge pages just for the child process and its descendants.
`/usr/bin/time` starts after the Python wrapper, so its counts cover
the whole push. They can differ from the snapshots at `Arena Statistics`.

```sh
compare_thp() {
  set -- /usr/bin/time -f 'RSS_KiB=%M minor=%R voluntary=%w' \
    "$1" push -a -F0 --threads 64 --dry-run --stats -d work -p "$PWD/kernel-source"
  taskset -c 0-63 "$@"
  taskset -c 0-63 python3 -c '
import ctypes, os, sys
libc = ctypes.CDLL(None, use_errno=True)
if libc.prctl(41, 1, 0, 0, 0):  # PR_SET_THP_DISABLE
    raise OSError(ctypes.get_errno(), "PR_SET_THP_DISABLE")
os.execvp(sys.argv[1], sys.argv[1:])
' "$@"
}
compare_thp ./bquilt
compare_thp ./rapidquilt
```

### Generating the synthetic series

The smaller series follows [rapidquilt's workload dimensions](https://github.com/openSUSE/rapidquilt/blob/3f0242a/src/rapidquilt/cmd.rs#L35-L44).
Each of 200 files starts with 128 lines. For each of 2,000 patches,
Python's `random.Random(12345)` samples 20 distinct files from the
ordered file list. For each file it picks two zero-based line numbers
with `randrange(3, 60)` and `randrange(68, 125)`. Files are named
`source-000.txt` through `source-199.txt`. The first line of the first
file is `file 000 line 000 revision 0000` followed by a newline.
Each hunk sets the revision to the four-digit patch number, starting
at `0001`, with three lines of context on each side. The original,
patches and hard-linked working copy were on Btrfs. All 2,204 output
paths matched.
