# Parallel push benchmarks: bquilt 0.1.2 and rapidquilt 0.7.1

bquilt had a lower median elapsed time in **all 40 configurations**.
It finished first in 143 of 144 kernel pairs and all 24 synthetic pairs.
The closest result was on x86_64 Btrfs with eight workers. There,
bquilt took 7.2% less time by median in the main comparison and 2.7%
less in a [separate repeat](#btrfs-with-eight-workers).

Median peak memory use fell by 34–59% across 22 kernel configurations.
[CPU time](#linux-profiles) went up in three of the ten configurations
we profiled. These results describe the machines and workloads below.

## What we measured

We ran `push -a -F0` on the same [Linux 6.4 series](benchmarks.md#kernel-series)
as in the [0.1.1 comparison](benchmarks.md). It applies 67,062 patches
from [SUSE/kernel-source](https://github.com/SUSE/kernel-source/tree/6120b67f4ae5616f8347655d7492cd79be3bc72b).
Both tools reported loading 89,154 files totaling 1,063,834,823 bytes.
Quilt mode saves a reversible stack one patch at a time and is outside
these timings.

The [native CI builds](https://github.com/plusky/bquilt/actions/runs/52640054967)
used Blood 0.0.25, `BLOOD_CPU=generic` and
`blood build bquilt.main --release --opt 3`. We built
[rapidquilt](https://github.com/openSUSE/rapidquilt/tree/3f0242a57df81b5a4c36bf2e6698fc11d1ce0e41)
with Rust 1.100.1 in release mode. The x86_64 executable is the same
Zig-linked cross-build used for 0.1.1. The original ARM64 reference
executable was unavailable. Two clean native rebuilds produced the
same new executable. All ARM64 comparisons below use that rebuild.
For reproduction, use the [0.1.2 release](https://github.com/plusky/bquilt/releases/tag/v0.1.2)
and the [rapidquilt build instructions](benchmarks.md#reproducing-the-comparison).

| Executable | Architecture | SHA-256 |
|---|---|---|
| bquilt | x86_64 | `02be96fd78fac9ff06ee56ce5c4727a0c614c58dd0f167563913acfa9d56c26b` |
| bquilt | ARM64 | `48685c18e2a6414f491274446adb28ecdab5bc1bd344e20828b46c9279b036c1` |
| rapidquilt | x86_64 | `bdec3e319a63f9d510eb61c12864228f45be1e02ddae02ac51e6e764a72fca8d` |
| rapidquilt | ARM64 | `acb9a2e30683acad5715d2f9ba5c21a5cc6286c67125eafdd00e5db53f096c1b` |

### Hosts and CPU placement

- **x86_64:** Two AMD EPYC 9354s, 64 cores, SMT, eight NUMA nodes and
  755 GiB RAM. Linux 6.4, glibc 2.38. Btrfs on Kingston SATA SSD RAID1,
  XFS on Samsung NVMe RAID10, and tmpfs. The machine also ran VMs.
- **ARM64:** KVM guest with 128 ThunderX2 vCPUs, one exposed NUMA node
  and 122 GiB RAM. Linux 6.12, glibc 2.40. Btrfs with `compress=zstd:1`
  on a virtual disk, and tmpfs.

Worker counts are requests. A plain number pins the process to the
first N CPUs, one per core on x86_64. `16 SMT` uses CPUs 0–7 and 64–71
on eight physical cores. `free` allows all 128 CPUs. `Default` omits
`--threads`; both programs reported 128. Blood runs up to 64 workers per
parallel loop. bquilt limits [Btrfs writes](architecture.md#shared-file-operations)
to four workers.

### Timing and verification

We used the [same commands and tree preparation](benchmarks.md#kernel-series)
on both machines, with a clean environment and no allocator overrides.
Inputs and work trees shared the tested filesystem. Each command got a
fresh hard-linked tree (`cp -al`) or a Btrfs reflink copy
(`cp -a --reflink=always`). Dry runs used hard links. Input checks
warmed the page cache. We left host settings and caches in place.

Times are medians (full ranges) in seconds from process launch through
exit, including writes. Copying, validation, cleanup and any later disk
writeback fall outside the timer. We used Python's `perf_counter_ns`
around `subprocess.run`, with stdout and stderr captured. We set CPU
affinity before starting the timer. We rotated the kernel cases on each
filesystem. rapidquilt ran first in pairs 1 and 4, bquilt in 2 and 3.
The last column counts pairs in which bquilt took less time. Percentage
reductions use unrounded medians and rapidquilt as the baseline.

We checked exit status, paths, modes, contents, symlink targets and
`.pc/`, including the exact applied list. All 85,538 paths stayed
unchanged in dry runs. Full pushes matched on 88,521 paths. We checked
the additional empty mode-0644 file requested by a
[Git mode-only patch](../README.md#rapidquilt-071) separately.

## Kernel elapsed time

### x86_64

bquilt took 7.2–29.0% less time by median across 22 configurations.
It finished first in 87 of 88 pairs. In the second eight-core Btrfs
pair, rapidquilt finished 12.7 ms earlier.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 4.507 (4.455–4.548) | 4.893 (4.853–4.933) | 4/4 |
| Btrfs | Hard links | 8 | 1.432 (1.352–1.560) | 1.544 (1.525–1.560) | 3/4 |
| Btrfs | Hard links | 16 SMT | 1.339 (1.287–1.367) | 1.583 (1.515–1.610) | 4/4 |
| Btrfs | Hard links | 16 | 1.394 (1.380–1.425) | 1.713 (1.624–2.318) | 4/4 |
| Btrfs | Hard links | 64 | 1.522 (1.460–1.559) | 1.919 (1.874–1.962) | 4/4 |
| Btrfs | Hard links | 64 free | 1.422 (1.342–1.529) | 1.839 (1.836–1.862) | 4/4 |
| Btrfs | Hard links | Default | 1.550 (1.511–1.590) | 1.972 (1.943–1.999) | 4/4 |
| Btrfs | Reflinks | 64 free | 2.157 (2.087–2.293) | 2.812 (2.737–3.483) | 4/4 |
| Btrfs | Dry run | 64 free | 0.347 (0.332–0.352) | 0.437 (0.436–0.444) | 4/4 |
| tmpfs | Hard links | 1 | 2.707 (2.700–2.711) | 3.216 (3.206–3.229) | 4/4 |
| tmpfs | Hard links | 8 | 0.591 (0.584–0.599) | 0.665 (0.661–0.670) | 4/4 |
| tmpfs | Hard links | 16 SMT | 0.466 (0.452–0.484) | 0.518 (0.514–0.528) | 4/4 |
| tmpfs | Hard links | 16 | 0.483 (0.445–0.487) | 0.581 (0.490–0.603) | 4/4 |
| tmpfs | Hard links | 64 | 0.455 (0.451–0.473) | 0.549 (0.526–0.556) | 4/4 |
| tmpfs | Hard links | 64 free | 0.455 (0.446–0.460) | 0.513 (0.493–0.517) | 4/4 |
| tmpfs | Hard links | Default | 0.417 (0.394–0.464) | 0.588 (0.570–0.601) | 4/4 |
| tmpfs | Dry run | 1 | 1.930 (1.925–1.933) | 2.269 (2.267–2.271) | 4/4 |
| tmpfs | Dry run | 16 SMT | 0.368 (0.363–0.379) | 0.430 (0.424–0.442) | 4/4 |
| tmpfs | Dry run | 64 | 0.357 (0.345–0.375) | 0.485 (0.477–0.492) | 4/4 |
| tmpfs | Dry run | 64 free | 0.355 (0.351–0.367) | 0.436 (0.423–0.446) | 4/4 |
| XFS | Hard links | 16 SMT | 0.510 (0.504–0.535) | 0.603 (0.595–0.609) | 4/4 |
| XFS | Hard links | 64 | 0.491 (0.442–0.703) | 0.607 (0.565–0.751) | 4/4 |

With hard links on Btrfs, bquilt was fastest with 16 SMT threads,
3.37 times as fast as with one worker. Going to 64 pinned workers
increased the median by 183 ms. On tmpfs the default was fastest,
6.48 times as fast as one worker.

### ARM64

bquilt took 7.3–53.7% less time by median and finished first in all
56 pairs. With hard links the fastest Btrfs push used 16 workers,
2.32 times as fast as one worker. On tmpfs the fastest used 64 workers,
12.52 times as fast as one worker.

| Filesystem | Tree | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|---:|
| Btrfs | Hard links | 1 | 11.743 (11.690–12.212) | 13.729 (13.068–14.047) | 4/4 |
| Btrfs | Hard links | 8 | 5.330 (5.066–5.538) | 7.803 (7.588–8.549) | 4/4 |
| Btrfs | Hard links | 16 | 5.061 (4.783–5.251) | 8.360 (8.227–8.533) | 4/4 |
| Btrfs | Hard links | 64 | 5.445 (5.325–5.868) | 9.547 (9.473–9.896) | 4/4 |
| Btrfs | Hard links | 64 free | 5.495 (5.370–5.625) | 10.643 (10.466–11.509) | 4/4 |
| Btrfs | Reflinks | 64 free | 6.319 (5.931–6.448) | 12.896 (12.452–13.164) | 4/4 |
| Btrfs | Dry run | 64 free | 0.520 (0.516–0.535) | 1.123 (1.066–1.155) | 4/4 |
| tmpfs | Hard links | 1 | 7.880 (7.808–7.941) | 9.431 (9.110–9.769) | 4/4 |
| tmpfs | Hard links | 8 | 1.432 (1.404–1.441) | 1.942 (1.892–2.134) | 4/4 |
| tmpfs | Hard links | 16 | 0.902 (0.873–0.927) | 1.398 (1.379–1.598) | 4/4 |
| tmpfs | Hard links | 64 | 0.629 (0.615–0.643) | 1.165 (1.117–1.271) | 4/4 |
| tmpfs | Dry run | 1 | 5.565 (5.538–5.648) | 6.001 (5.753–6.295) | 4/4 |
| tmpfs | Dry run | 16 | 0.679 (0.668–0.682) | 1.196 (1.053–1.233) | 4/4 |
| tmpfs | Dry run | 64 | 0.511 (0.505–0.517) | 0.976 (0.932–1.013) | 4/4 |

## Btrfs with eight workers

In [earlier tests](benchmarks.md#writer-scheduling) the lead changed
hands on x86_64 Btrfs. We repeated this case separately on both hosts
with eight workers on CPUs 0–7. Each round timed four executables on
fresh hard-linked trees:

- **0.1.2** groups up to eight neighboring single-file saves in the same
  directory on one Btrfs writer.
- The [control build](https://github.com/plusky/bquilt/actions/runs/52639226804)
  from [`b925421`](https://github.com/plusky/bquilt/commit/b9254217deeb930c59aeb359803e41972e3a4e4e)
  has the same code except for the scheduling change and its tests.
  Both builds used native CI with the same settings.
- **0.1.1** is the previous release. **rapidquilt** is the same executable
  used in this host's main comparison.

The first round ran the control, 0.1.2, rapidquilt and 0.1.1 in that
order. In each block of four rounds, each program ran once in each
position. Counting only transitions within rounds, each program
immediately preceded each of the other three once.
These runs had no instrumentation. Times are medians (ranges) in seconds.

| Host | 0.1.2 | Control | 0.1.1 | rapidquilt |
|---|---:|---:|---:|---:|
| x86_64 | 1.508 (1.425–1.578) | 1.525 (1.332–1.637) | 1.555 (1.394–1.642) | 1.549 (1.474–1.688) |
| ARM64 | 5.570 (4.987–6.677) | 5.909 (5.350–5.982) | 5.802 (5.419–6.404) | 7.685 (6.950–8.315) |

On x86_64, 0.1.2 beat rapidquilt in 10/12 rounds, 0.1.1 in 9/12 and
the control in 7/12. Its median was 2.7% lower than rapidquilt's and
1.2% lower than the control's. Omitting any one four-round block kept
the lead over rapidquilt. Omitting the middle block put the control
0.2% ahead of 0.1.2. The benefit of batching alone was less clear here
than in the [32-pair cross-build test](benchmarks.md#writer-scheduling).

On ARM64, 0.1.2 beat rapidquilt in 8/8 rounds, 0.1.1 in 5/8 and the
control in 6/8. Its median was 27.5% lower than rapidquilt's and 5.7%
lower than the control's. In the slowest round relative to the control,
0.1.2 took 695 ms longer.

These 80 pushes used the same output checks as the main comparison.
We kept the results separate from the 40-configuration total.

### Why keep four Btrfs writers?

After release we repeated the x86_64 hard-link test on CPUs 0–7.
We collected 12 additional pairs of [Linux profiles](#linux-profiles)
to locate delays. The sampler ran on CPUs 8–127 at roughly 15 ms
intervals. We excluded these runs from the speed comparison.
In the one pair where bquilt took longer (23.5 ms), it spent 71.9 ms
more between `Saving` and `Arena` and 48.4 ms less outside that interval.
The messages mark different work: bquilt writes its applied list before
`Arena`, rapidquilt after. Some rapidquilt workers may already be saving
when the first one prints `Saving`.

In four more pairs we timed individual libc calls during saving with
a monotonic clock. Each bquilt push made 21,262 `RENAME_EXCHANGE`
calls. Those exchanges accounted for 43% of the time summed across
measured calls. Temporary file creation accounted for 19%, unlinking
for 16% and writes for 14%. The totals include waits, overlap across
writers and exclude direct `openat2` calls.

We tried three changes to batched Btrfs saves. All used 32 strips,
even with three or five writers. A strip is a contiguous range of file
groups. The scheduler takes turns across strips, keeping up to eight
adjacent saves in one directory together. Only the concurrency limit
changed in the three- and five-writer trials.

We cross-built the trials and an unchanged 0.1.2 control with the same
Blood settings as above, Clang 21.1.8 and Zig 0.12.0. Use this control
to isolate each change. The published executable came from native CI.

Each six-program comparison used the same control (SHA-256
`451ada5c960eb5563d3c223b2f48eaa45b8885ba3948c06b9ab6724b51e432d0`).
In each block of six rounds every program ran once in each position and
immediately preceded each other program once within rounds.

We required at least 10 wins in 12 rounds, a lower median and no
increase in the 90th percentile (p90, the 11th fastest time) against
the control. A trial also had to beat the medians of both published
0.1.2 and rapidquilt before advancing to independent confirmation.

Times are medians (ranges) in seconds from **12 uninstrumented rounds**.
The `vs` columns count wins against each reference. We calculated
time differences before rounding the medians for the tables.

| Build | Elapsed (s) | vs control | vs rapidquilt | p90 (s) |
|---|---:|---:|---:|---:|
| Published 0.1.2 | 1.499 (1.432–1.587) | 10/12 | 12/12 | 1.583 |
| Control (four writers) | 1.548 (1.438–1.664) | — | 9/12 | 1.633 |
| Five writers | 1.522 (1.338–1.588) | 9/12 | 11/12 | 1.578 |
| Three writers | 1.678 (1.499–1.738) | 3/12 | 4/12 | 1.733 |
| Four writers, reuse the parent directory descriptor | 1.542 (1.384–1.595) | 8/12 | 11/12 | 1.587 |
| rapidquilt | 1.651 (1.555–1.927) | 3/12 | — | 1.694 |

Five writers beat the matched control in 9/12 rounds and lowered the
median by 26 ms. In six separate profiled rounds, adding a fifth writer
raised median system CPU time during saving from 4.16 to 5.03 seconds.
With directory descriptor reuse, median elapsed time was 6 ms lower
than the control's in the uninstrumented runs.

The published binary had a 49 ms lower median than the unchanged
cross-build. Five writers won only 6/12 rounds against the published
binary and fell one win short of the threshold against the control.

#### Repeating the comparison with different preparation

We compared the published 0.1.2 binary with the same rapidquilt build
in 16 more uninstrumented pairs. We interleaved two ways of preparing
fresh hard-linked trees. Each program ran first four times per method.
Times are medians (ranges) in seconds, with all preparation and
verification outside the timer.

| Before each push | 0.1.2 (s) | rapidquilt (s) | bquilt wins |
|---|---:|---:|---:|
| Usual `cp -al` | 1.581 (1.466–1.687) | 1.657 (1.590–1.760) | 5/8 |
| `cp -al`, then hash the work tree and patches | 1.519 (1.437–1.669) | 1.631 (1.577–1.743) | 8/8 |

With the usual preparation, bquilt lost three pairs by 29.5–37.0 ms.
This head-to-head run followed the first six-program comparison
(three and five writers). The bquilt median rose by 82 ms and the
rapidquilt median by 6 ms. We could not isolate the cause of the shift.
Hashing both trees added a median 3.50 s before each launch and reread
the inputs. This test cannot separate the effects of cache state,
background writeback and the extra time between pushes. The median
lead held in both groups, but individual wins varied.

#### Where the writers spent time

We traced two more pushes of the published x86_64 binary. For each
regular file the probe recorded the parent directory's inode and timed
the operations from temporary creation through replacement and cleanup.
It sampled the calling thread's CPU clock around each exchange and
wrote the records after `Arena`. These probes add overhead.

In the two traces, 73 and 70 of the 21,262 exchanges per push overlapped
another exchange in the same directory. Counting the whole replacement
from creation through cleanup, 205 and 198 of 24,766 regular files
overlapped another in the same directory. Summed thread CPU time during
exchanges was about 92% of their summed elapsed time. This includes kernel
work and any spinning. The probe cannot distinguish lock waits from
other delays or rule out contention on shared filesystem metadata.

The four writers finished their last tracked regular files within
0.1 ms of each other. Creation of the temporary file for the applied
list started 23.2 and 19.6 ms later. The probe did not measure what
each worker did during this gap.

#### Testing three more ways to save files

In a separate session we repeated the six-program comparison on fresh
hard-linked trees. We kept four writers in all three trials:

- Try the first file's temporary names for each regular file in a
  batch. Keep exclusive creation and fall back to the file's own
  names on `EEXIST`.
- Group up to eight existing regular files from the same directory
  across nearby runs in one strip.
- Split the save queue after three quarters of the runs. Wait for
  those runs to finish, then free their buffers and trim the heap
  while the writers save the last quarter.

The table gives medians (ranges) and p90 from 12 uninstrumented rounds.

| Build | Elapsed (s) | p90 (s) | vs control | vs 0.1.2 | vs rapidquilt |
|---|---:|---:|---:|---:|---:|
| Published 0.1.2 | 1.560 (1.503–1.662) | 1.653 | 5/12 | — | 11/12 |
| Unchanged cross-build | 1.561 (1.468–1.711) | 1.650 | — | 7/12 | 10/12 |
| Reuse a temporary name | 1.564 (1.393–1.635) | 1.633 | 4/12 | 4/12 | 11/12 |
| Group nearby replacements | 1.581 (1.502–1.642) | 1.619 | 6/12 | 5/12 | 12/12 |
| Free buffers during saving | 1.558 (1.488–1.636) | 1.614 | 6/12 | 6/12 | 12/12 |
| rapidquilt | 1.679 (1.593–1.950) | 1.745 | 2/12 | 1/12 | — |

Published 0.1.2 lost round 10 by 60.5 ms. Its second slowest push
coincided with rapidquilt's fastest. Two trials beat rapidquilt in every
round, but neither beat the matched control more than half the time.

The published binary's median was now just 0.45 ms lower than the
cross-build's, and it won 5/12 rounds against that control, down from
10/12. Both binaries were unchanged. We cannot attribute the earlier
49 ms gap to the build alone.

We traced the control and the two directory changes in all six orders.
With 9,820 reuses of a temporary name per push, median creation time
summed across writers fell from 878 to 797 ms. We also counted how often
a writer saved its next file in the same directory. Grouping nearby
files raised the median count per push from 9,844 to 11,167. Neither
change reduced median elapsed time in the uninstrumented runs.

Reusing names also changed error handling. On both architectures a
test wrapper used its own process ID to occupy all 128 temporary names
for the second file in a batch, then executed the binary with that ID.
Published 0.1.2 returned `EEXIST` and kept the applied list unchanged.
The trial used the first file's slot and recorded success.

In six separate Linux profiles per build, freeing buffers early reduced
the median time from `Arena` to exit from 73.1 to 31.3 ms. The median
for the whole command in the uninstrumented rounds fell by just 2.2 ms
against the same control.

We checked where the time went in 12 more pairs without `--stats` or
preloaded probes. A separate process on CPUs 8–127 timed receipt of
`Saving`, the inotify event for creating `.pc` and the process exit
notification. With early freeing, the interval from `.pc` creation to
exit was shorter in every pair (median saving 39.5 ms). The preceding
interval from `Saving` to `.pc` creation took a median 47.0 ms longer.
These are paired differences. The trial won only 6/12 complete pushes
against the control. We kept the original save path.

#### Freeing buffers without trimming the heap

We reused the previous table's “Free buffers during saving” binary
and built a second version with just the explicit heap trim removed.
Both trials kept the same queue split. We repeated the eight-worker
x86_64 Btrfs test for 12 uninstrumented rounds on fresh hard-linked
trees.

| Build | Elapsed (s) | p90 (s) | vs control | vs 0.1.2 | vs rapidquilt |
|---|---:|---:|---:|---:|---:|
| Published 0.1.2 | 1.553 (1.417–1.621) | 1.615 | 3/12 | — | 11/12 |
| Published 0.1.1 | 1.596 (1.514–1.706) | 1.688 | 1/12 | 3/12 | 7/12 |
| Unchanged cross-build | 1.514 (1.464–1.607) | 1.544 | — | 9/12 | 12/12 |
| Free early and trim | 1.452 (1.390–1.619) | 1.591 | 9/12 | 10/12 | 11/12 |
| Free early without trimming | 1.511 (1.398–1.653) | 1.599 | 6/12 | 7/12 | 12/12 |
| rapidquilt | 1.649 (1.519–1.692) | 1.673 | 0/12 | 1/12 | — |

Both the unchanged control and the trial without trimming beat
rapidquilt in every round. Published 0.1.2 lost round 2 by 42.3 ms,
again when rapidquilt recorded its fastest time of the session.
The trial without trimming beat the one with trimming in 2/12 rounds.
Neither trial reached 10 wins against the control, and both had a
higher p90. Published 0.1.2 now had a 39.0 ms higher median than the
cross-build, reversing the order seen in both earlier sessions.

We then timed the control and both trials with the separate observer
in all six orders twice. Median paired differences (without trim
minus with trim) were −39.8 ms from `Saving` to `.pc` creation
(shorter in 10/12 rounds) and +36.1 ms from there to exit (longer
in all 12). At the `.pc` notification, the observer read `/proc` and
found median anonymous resident memory of 1,087 MiB without trimming
and 347 MiB with it.

The whole push without trimming won 7/12 observed rounds against the
trimming build. The median paired difference went from +39.5 ms in
the uninstrumented rounds to −4.8 ms under observation. The phase
measurements cannot explain this reversal across runs.

Six separate Linux profiles per build showed the same trade-off.
Removing the trim shortened `Saving` to `Arena` by a paired median
39.8 ms and lengthened `Arena` to exit by 37.6 ms. In four additional
traced pairs, the trim itself took a median 87.4 ms. Writers completed
1,283–1,578 file exchanges during each call. That overlap means the
call duration alone cannot tell us how much time trimming added.

All 134 pushes in this session passed the main comparison's output
checks.

#### Freeing buffers on each writer

We repeated the eight-worker x86_64 Btrfs test with the original
queue and four writers. Each writer freed the final file buffers after
saving a group, keeping the paths and original contents for backups.
The timings include moving each group into its own mutex before
dispatch and restoring the metadata in order afterwards. We reran
“Free early without trimming” from the previous table as “Split queue”
below. Neither trial explicitly trimmed the heap.

| Build | Elapsed (s) | p90 (s) | vs control | vs split queue | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---:|---:|---:|---:|---:|---:|---:|
| Published 0.1.2 | 1.522 (1.420–1.686) | 1.671 | 6/12 | 6/12 | — | 10/12 | 12/12 |
| Published 0.1.1 | 1.618 (1.499–1.678) | 1.671 | 1/12 | 4/12 | 2/12 | — | 8/12 |
| Unchanged cross-build | 1.542 (1.417–1.620) | 1.609 | — | 7/12 | 6/12 | 11/12 | 11/12 |
| Split queue | 1.560 (1.444–1.642) | 1.623 | 5/12 | — | 6/12 | 8/12 | 11/12 |
| Free on each writer | 1.546 (1.389–1.648) | 1.625 | 6/12 | 7/12 | 5/12 | 11/12 | 10/12 |
| rapidquilt | 1.670 (1.562–1.765) | 1.762 | 1/12 | 1/12 | 0/12 | 4/12 | — |

Freeing buffers on each writer beat the control in 6/12 rounds.
Its median was 4.1 ms higher and its p90 was 16.4 ms higher. It lost
to rapidquilt by 7.0 ms in round 3 and 16.4 ms in round 9. The trial
missed the criteria for a repeat. We kept the released save path.

On a separate Btrfs tree we traced 4,096 files, each 72 KiB after
patching. In the new trial, the writer passed the address from the
first `write` for each file to `free` after exchanging the file and
unlinking the old one. This happened before the next file at all
3,584 transitions within the 512 eight-file runs. We saw no such
calls at those transitions in the control or the split queue.

We timed the control and both trials separately with the observer
in all six orders twice. Compared with the control, freeing buffers
on each writer shortened the interval from `.pc` creation to exit in
all 12 rounds (median paired difference −3.6 ms). The whole push
was faster in just 6/12. In six Linux profiles per build, median peak
RSS was 1,092 MiB for the new trial and 1,091 MiB for the control.
All 126 kernel pushes in this session passed the main comparison's
output checks.

Published 0.1.2 beat rapidquilt in all 12 rounds here. Across the first four
six-program comparisons on eight-worker x86_64 Btrfs, it won 46/48
rounds. These results are separate from the 40-configuration total.

#### One active save run per directory

The next trial assigned all runs for a directory to one writer, even
across strips. A rename touching two directories tied them to the same
writer. The scheduler compared parent paths as bytes, so it could miss
aliases through bind mounts. It kept the four-writer limit, each file's
temporary slot and the original interleaved order for reporting errors.

We ran two independent sets of 12 rounds. The second used different
balanced orders and the same thresholds. Both included the earlier
trial that grouped nearby replacements within a strip.

| Session | Build | Elapsed (s) | p90 (s) | vs control | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---|---:|---:|---:|---:|---:|---:|
| First | Published 0.1.2 | 1.537 (1.457–1.646) | 1.628 | 6/12 | — | 9/12 | 11/12 |
| First | Published 0.1.1 | 1.604 (1.548–1.708) | 1.688 | 5/12 | 3/12 | — | 6/12 |
| First | Unchanged cross-build | 1.568 (1.456–1.632) | 1.628 | — | 6/12 | 7/12 | 11/12 |
| First | Group nearby replacements | 1.553 (1.473–1.607) | 1.605 | 6/12 | 9/12 | 9/12 | 12/12 |
| First | One writer per directory | 1.510 (1.404–1.542) | 1.532 | 12/12 | 9/12 | 12/12 | 12/12 |
| First | rapidquilt | 1.621 (1.559–1.911) | 1.701 | 1/12 | 1/12 | 6/12 | — |
| Repeat | Published 0.1.2 | 1.538 (1.446–1.619) | 1.556 | 5/12 | — | 9/12 | 12/12 |
| Repeat | Published 0.1.1 | 1.606 (1.465–1.673) | 1.652 | 1/12 | 3/12 | — | 10/12 |
| Repeat | Unchanged cross-build | 1.506 (1.431–1.623) | 1.610 | — | 7/12 | 11/12 | 12/12 |
| Repeat | Group nearby replacements | 1.566 (1.448–1.619) | 1.613 | 4/12 | 3/12 | 9/12 | 11/12 |
| Repeat | One writer per directory | 1.533 (1.435–1.600) | 1.578 | 6/12 | 7/12 | 10/12 | 12/12 |
| Repeat | rapidquilt | 1.682 (1.618–1.743) | 1.707 | 0/12 | 0/12 | 2/12 | — |

The new scheduler beat rapidquilt in all 24 rounds. It beat the
matched control 12/12 times in the first session, with a 57.6 ms
lower median. **The improvement did not repeat.** The trial won
only 6/12 against the control, three times in each running order.
Its median was 26.7 ms higher and its p90 was 31.8 ms lower. We
kept the existing scheduler.

Published 0.1.2 lost the first round by 20.8 ms to rapidquilt.
It won the other 23, bringing its total across the six comparisons
to 69/72. All 180 kernel pushes passed the main output checks:
144 uninstrumented runs, 18 file traces and 18 Linux profiles.

The file traces covered the control and both directory schedulers
in all six orders. Each push used the same 24,766 regular-file
slots in 3,015 directories and made 21,262 exchanges. We measured
each replacement from temporary file creation through cleanup and
counted each file once if it overlapped another in the same directory.
The control had 191–213 such files per push, nearby grouping had
163–187 and the new scheduler had none. Every trace still showed
four simultaneous replacements. The median number of times a writer's
next replacement was in the same directory rose from 9,842 to 21,751.
For the control, same-directory overlaps covered a median of 18 ms
per push.

In the Linux profiles, the new scheduler finished saving sooner
than the control in five of six rounds. Median save time
fell from 1,296 to 1,202 ms and voluntary context switches during saving
from 79,063 to 74,541. Median peak RSS fell from 1,107 to 1,081 MiB,
but only three of six pairs used less memory.

During both the profiles and the file traces, a separate sampler read
sleeping threads' wait channels (`wchan`) in `/proc` about every 15 ms.
Samples showing a Btrfs tree lock during saving fell from 27 to 8 in the
profiles and rose from 10 to 26 alongside the traces. The schedule
changed both directory reuse and contention, so the timings cannot
isolate the cost of overlap.

On ARM64 Btrfs we separately timed one patch replacing 4,096 hard
links to a single file with eight workers. In one directory the trial
beat rapidquilt in 7/8 rounds (median 886 vs 960 ms). Spread over 32
directories it won 4/8 (745 vs 734 ms). In a second test on those 32
directories, each of eight rounds included both hard links and
independent input files. We alternated which layout ran first.
The trial won 3/8 with links (736 vs 739 ms) and 8/8 with independent
files (799 vs 1,047 ms). A lower median can coincide with fewer wins
because the medians do not preserve the pairing between runs.

All these kernel and ARM64 stress tests are separate from the 40
release configurations.

#### Btrfs tree locks and large writes

We tested whether spreading large writes among metadata operations
would reduce contention on eight x86_64 cores. One of four writers
preferred runs containing an existing regular file whose replacement
exceeded 64 KiB. Only single-file groups could give a run priority.
The other three writers preferred the remaining runs. Each writer
could drain either queue. The trial kept each file's temporary slot
and the original order for reporting errors.

| Build | Elapsed (s) | p90 (s) | vs control | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---:|---:|---:|---:|---:|---:|
| Published 0.1.2 | 1.600 (1.433–1.675) | 1.659 | 5/12 | — | 10/12 | 10/12 |
| Published 0.1.1 | 1.616 (1.527–1.707) | 1.680 | 2/12 | 2/12 | — | 10/12 |
| Unchanged cross-build | 1.557 (1.462–1.650) | 1.644 | — | 7/12 | 10/12 | 12/12 |
| One writer per directory | 1.462 (1.404–1.582) | 1.571 | 10/12 | 11/12 | 12/12 | 12/12 |
| Separate large writes | 1.530 (1.455–1.691) | 1.631 | 7/12 | 5/12 | 9/12 | 11/12 |
| rapidquilt | 1.701 (1.575–1.784) | 1.764 | 0/12 | 2/12 | 2/12 | — |

**We kept the existing scheduler.** In 12 uninstrumented rounds the
trial lowered the control's median by 27.5 ms and p90 by 13.6 ms, but
won only 7/12 pairs. It needed 10 wins to advance. The directory
scheduler was fastest in this session. Its three results against the
same control were 12/12, 6/12 and 10/12. The middle result was the
independent confirmation, so the improvement remains unconfirmed.

Published 0.1.2 lost to rapidquilt by 10.5 and 4.6 ms in rounds 3
and 11. Across the seven six-program comparisons on eight-worker
Btrfs, published 0.1.2 beat rapidquilt in **79/84** rounds.

The trial spread out large replacements as intended. We traced the
control, the directory scheduler and the trial in all six orders.
In each of the 18 pushes, 1,914 of 24,766 regular file replacements
exceeded 64 KiB. We timed each from temporary file creation through
cleanup, then counted only intervals with four replacements in progress.
Within those intervals, the time with at least two large replacements
fell in all six pairs, from a median of 69.1 ms for the control to
17.7 ms for the trial. Time with exactly one rose from 309 to 417 ms.
This did not consistently shorten the push.

We profiled saving in two separate sets of 34 pushes. Each set included
four rounds with the control, both releases and rapidquilt, then six
rounds with the control, the directory scheduler and the new trial.
For lock and writeback counts, we used the first and last counter
snapshots fully inside each save phase. The median sampling interval
was 10.3 ms with tracepoints and 15.9 ms without. Save times came
from the phase markers and peak RSS covered the whole push.

- **Tree locks.** We counted Btrfs read and write lock acquisitions
  by the push process and its descendants using Linux tracepoints.
  At a threshold of 100 µs, the median count was 143 for published
  0.1.2 and 11,439 for rapidquilt. In the six trial rounds, the
  medians were 110 for the control and 128 for the trial. Latency includes
  scheduling delays. These counts cannot tell us how long a thread
  held a lock.
- **Writeback.** No push task reported a `balance_dirty_pages` or
  `writeback_wait` event in the tracepoint runs. In the other 34 pushes,
  the host wrote 137–345 MiB of pages during saving. The first
  sample after exit still showed 230–555 MiB in writeback. These
  host-wide counters include unrelated work. With this lighter sampling,
  the trial finished saving sooner in 3/6 pairs and used less peak
  memory in 2/6 (median 1,094 vs 1,089 MiB for the control).

The probes affected the workload. Median save time for published 0.1.2
was 1.834 s with tracepoints and 1.213 s with lighter sampling. We
observed 513 pages swapped out on the host during one 0.1.1 tracepoint
run and no swap activity during the uninstrumented pushes. All 158
kernel pushes passed the output checks. Only the 72 uninstrumented
pushes contributed to the table.

On ARM64 Btrfs, we tested the cutoff separately with eight workers.
One patch changed the first line of 1,024 files across 32 directories,
each file linked to a separate original. We varied the size of 256
of those files by one byte. We alternated which size ran first and
rotated the trial, control, both releases and rapidquilt through
each position twice per size. All 100 pushes passed the output checks.

At 65,536 bytes no run qualified for priority, yet the trial beat the
control 6/10 times (median 286 vs 310 ms). At 65,537 bytes it won 3/10
(299 vs 286 ms). Published 0.1.2 beat rapidquilt in 7/10 and 8/10
rounds respectively. The extra byte can also change the number of
pages and write calls, so compare builds at the same size. These
experiments are separate from the 40 release configurations.

#### Limiting concurrent Btrfs exchanges

We let four writers prepare files but only three exchange them at
once. A semaphore covered the no-follow file check and `RENAME_EXCHANGE`.
Writes, fallback renames, cleanup and rollback ran outside it. A second
build used four permits to measure the cost of the same code without
limiting the writers. On each architecture the two semaphore builds
differed by just one byte: the permit count. The unchanged cross-build
remained the control. We required a lower median than both releases
and rapidquilt. The extra check against 0.1.1 made no difference here:
0.1.2 was faster.

| Build | Elapsed (s) | p90 (s) | vs control | vs 4 permits | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---:|---:|---:|---:|---:|---:|---:|
| Published 0.1.2 | 1.536 (1.482–1.655) | 1.638 | 4/12 | 7/12 | — | 9/12 | 11/12 |
| Published 0.1.1 | 1.622 (1.539–1.664) | 1.660 | 2/12 | 3/12 | 3/12 | — | 9/12 |
| Unchanged cross-build | 1.557 (1.478–1.614) | 1.608 | — | 9/12 | 8/12 | 10/12 | 11/12 |
| Four permits | 1.578 (1.499–1.671) | 1.627 | 3/12 | — | 5/12 | 9/12 | 11/12 |
| Three permits | 1.554 (1.424–1.632) | 1.616 | 5/12 | 6/12 | 7/12 | 10/12 | 10/12 |
| rapidquilt | 1.687 (1.591–1.857) | 1.735 | 1/12 | 1/12 | 1/12 | 3/12 | — |

**We kept the existing four writers without a semaphore.** In 12
uninstrumented kernel rounds on eight x86_64 cores, the three-permit
build won only 5/12 pairs against the control. Its median was 2.9 ms
lower and its p90 was 8.0 ms higher. Against four permits, its median
and p90 were both lower (by 24.1 and 11.4 ms respectively), but it won
only 6/12 pairs. Its median was 18.6 ms slower than published 0.1.2.
It did not qualify for confirmation.

Published 0.1.2 lost to rapidquilt by 64.0 ms in round 3. Across the
eight six-program Btrfs comparisons, 0.1.2 beat rapidquilt in **90/96**
rounds: 43/48 when it ran before rapidquilt and 47/48 when it ran
after. These comparisons are separate from the release matrix.

We checked the limit in 18 separate kernel traces, running the
control and both semaphore builds in all six orders. All three reached
four active writers. Each push made 21,262 exchanges. Four exchange
calls overlapped for a median 40.2 ms in the control and 42.6 ms with
four permits. With three permits, the traces confirmed the expected
limit of three simultaneous calls. This check measures concurrency;
it cannot tell us how long the filesystem held a lock.

Writers took longer to reach the exchange with three permits. We
timed each exchanged file from successful temporary file creation to
the start of the exchange. We took the nearest-rank p90 across files
within each push. The median of these six p90s was 51.7 µs with
three permits, 44.1 µs in the control and 43.8 µs with four permits.
For 6–8% of exchanged files, three other exchanges were
in progress when creation finished. In that subset the figures were
76.8, 44.8 and 42.2 µs respectively. The subset varied by run. The interval
includes writing, closing, file checks, scheduling and probe overhead,
so it cannot isolate time waiting for a permit.

With file tracing, the three-permit build saved faster than the control
in 1/6 rounds and faster than four permits in 1/6. With Linux phase
profiling alone in 18 separate pushes in the same orders, it won 4/6
against the control and 2/6 against four permits. All 108 kernel pushes
passed the output checks. Only the 72 uninstrumented pushes contributed
to the table.

On both architectures, after 128 injected `EOPNOTSUPP` errors, the
next 129 exchanges succeeded. In a separate test, we forced cleanup to
fail on four files. Both builds restored all four original hard links
and completed the other 253 writes. After we restored the inputs, all
257 succeeded on retry.

On ARM64 Btrfs we separately tested a patch replacing 1,024 nine-byte
files across 32 directories, each hard-linked to an original. We used
the same six programs, eight workers and 12 balanced rounds. All 72
pushes passed the output and hard-link checks. Three permits beat the
unchanged build in 7/12 pairs and the four-permit build in 7/12.
Both the trial (median 221 ms) and published 0.1.2 (214 ms) beat
rapidquilt (262 ms) in 12/12 pairs.

### Combining repeated edits before saving

**The trial beat rapidquilt in all 24 full pushes but missed the
confirmation threshold.** It beat the unchanged build in 11/12 rounds
on the first run and 8/12 on the repeat. We required at least 10 wins
in each set. We kept the existing implementation.

In each of the eight six-program Btrfs comparisons, we ran six
different orders twice each. For every round where published 0.1.2
lost to rapidquilt, we found a win in the same comparison with the
same program order. Comparing each loss with its matched win,
rapidquilt ran faster in all six (median change −105.3 ms).
0.1.2 ran slower in five (median change +109.6 ms). In four pairs,
changing either program's time alone would have left 0.1.2 ahead.

The absolute change in the gap between the programs had a median of
223.7 ms in those six pairs and 75.4 ms in the other 42, where 0.1.2
won both rounds. Selecting pairs where the winner changed favors
large swings. Matching the order still left 278–464 seconds between
starts of the same program. Host writeback and CPU counters include
other activity, and the timed pushes had no phase instrumentation.
We cannot attribute the losses to one phase.

We looked for work we could remove before saving. In 12 earlier
profiled pairs, 0.1.2 used a median 1,346 ms of user CPU between the
`Applying` and `Saving` messages, against 984 ms for rapidquilt. This
includes reading and parsing patches. When a worker applies several
patches to one large file, it can build a new copy after every patch.
We tried keeping the changes as slices of original and added text.
The same worker assembled the result at the end of its batch or
earlier if the next edit needed the full file.

We counted full-file results in two separate ARM64 kernel pushes.
Of 127,509 file edits, the trial deferred 80,287 and assembled the
pending changes 18,819 times. The summed lengths of full-file results
fell from 7.39 GB to 2.60 GB. These figures measure logical file sizes.
They exclude temporary fragments and do not measure memory traffic
or disk writes. Both pushes produced the expected trees.

On ARM64 Btrfs we then ran the kernel series with `--dry-run` and
eight workers. With saving disabled, the trial beat all five other
builds in every round. Its median was 1.115 s, against 1.185 s for the
unchanged build, 1.181 s for the [directory scheduler](#one-active-save-run-per-directory),
1.187 s for 0.1.2, 1.174 s for 0.1.1 and 1.616 s for rapidquilt. All 36 runs
left the 85,538 input paths unchanged.

On x86_64 we profiled the trial, the unchanged control and the earlier
directory scheduler in all six orders. The trial reached `Saving` sooner
after `Applying` than the control in 5/6 rounds (medians 385.6 ms
and 403.4 ms). Whole-process user instructions fell from a median
7.08 billion to 6.73 billion and peak RSS from 1,080 to 1,061 MiB.
In all six pairs the trial had more user-space branch misses over
the whole push and more voluntary context switches during application.
We excluded these 18 profiles from the timing comparison.

For the full eight-worker pushes on x86_64 Btrfs, we also required
a lower median and no higher p90 against the unchanged cross-build,
plus lower medians than both releases and rapidquilt. The two sets
used different balanced orders. The earlier directory scheduler was
included for comparison only. Elapsed times are medians (min–max).
Each win count compares the row with the named column in the same
round.

| Session | Build | Elapsed (s) | p90 (s) | vs control | vs directory scheduler | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| First | Published 0.1.2 | 1.562 (1.397–1.680) | 1.590 | 7/12 | 3/12 | — | 8/12 | 11/12 |
| First | Published 0.1.1 | 1.670 (1.519–1.740) | 1.722 | 4/12 | 1/12 | 4/12 | — | 7/12 |
| First | Unchanged cross-build | 1.578 (1.523–1.663) | 1.624 | — | 3/12 | 5/12 | 8/12 | 10/12 |
| First | One writer per directory | 1.524 (1.438–1.582) | 1.572 | 9/12 | — | 9/12 | 11/12 | 12/12 |
| First | Combined edits | 1.543 (1.487–1.586) | 1.579 | 11/12 | 6/12 | 9/12 | 10/12 | 12/12 |
| First | rapidquilt | 1.662 (1.575–1.906) | 1.761 | 2/12 | 0/12 | 1/12 | 5/12 | — |
| Repeat | Published 0.1.2 | 1.576 (1.461–1.745) | 1.715 | 5/12 | 3/12 | — | 8/12 | 12/12 |
| Repeat | Published 0.1.1 | 1.652 (1.432–1.730) | 1.717 | 4/12 | 3/12 | 4/12 | — | 12/12 |
| Repeat | Unchanged cross-build | 1.552 (1.494–1.655) | 1.648 | — | 3/12 | 7/12 | 8/12 | 12/12 |
| Repeat | One writer per directory | 1.544 (1.446–1.594) | 1.585 | 9/12 | — | 9/12 | 9/12 | 12/12 |
| Repeat | Combined edits | 1.539 (1.446–1.616) | 1.595 | 8/12 | 5/12 | 9/12 | 10/12 | 12/12 |
| Repeat | rapidquilt | 1.701 (1.650–1.891) | 1.862 | 0/12 | 0/12 | 0/12 | 0/12 | — |

The trial met the median and p90 requirements both times. On the
repeat, its median was 12.3 ms lower than the control's and its p90
was 53.1 ms lower. The four losses to the control cost 72.6, 7.2, 5.3
and 68.7 ms in rounds 5, 10, 11 and 12. All 144 timed pushes and
18 profiles passed the output checks.

Published 0.1.2 lost to rapidquilt by 24.1 ms in round 11 of the
first set. Against round 1, with the same order, 0.1.2 took 116.4 ms
longer and rapidquilt ran 250.1 ms faster. Neither change alone would
have erased the 342.4 ms lead in round 1. Across all ten six-program
comparisons on eight-worker Btrfs, 0.1.2 beat rapidquilt in **113/120**
rounds. These comparisons are separate from the release matrix.

### Combining the directory scheduler and worker edits

The two changes together passed both eight-worker Btrfs comparisons.
The [scheduler](#one-active-save-run-per-directory) limits concurrent
saves in the same directory. [Combining edits](#combining-repeated-edits-before-saving)
reduces the number of times a worker assembles a file. We merged
the two earlier trials on the same 0.1.2 source without tuning either
one. Only the combined build was eligible. The scheduler alone remained
in the comparison to help distinguish the effects.

We required at least 10/12 wins, a lower median and no higher
nearest-rank p90 against the unchanged cross-build, plus lower medians
than both releases and rapidquilt. Each set had to pass independently.
We used different balanced orders for the two sets. Times are medians
(min–max) for full kernel pushes on x86_64. Each win count compares
the row with the named column in the same round.

| Session | Build | Elapsed (s) | p90 (s) | vs control | vs directory scheduler | vs 0.1.2 | vs 0.1.1 | vs rapidquilt |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| First | Published 0.1.2 | 1.547 (1.458–1.635) | 1.612 | 5/12 | 5/12 | — | 10/12 | 12/12 |
| First | Published 0.1.1 | 1.615 (1.484–1.745) | 1.724 | 3/12 | 2/12 | 2/12 | — | 9/12 |
| First | Unchanged cross-build | 1.567 (1.403–1.667) | 1.606 | — | 2/12 | 7/12 | 9/12 | 12/12 |
| First | One writer per directory | 1.511 (1.419–1.565) | 1.556 | 10/12 | — | 7/12 | 10/12 | 12/12 |
| First | Both changes | 1.505 (1.360–1.591) | 1.562 | 10/12 | 7/12 | 8/12 | 11/12 | 12/12 |
| First | rapidquilt | 1.687 (1.667–1.856) | 1.763 | 0/12 | 0/12 | 0/12 | 3/12 | — |
| Repeat | Published 0.1.2 | 1.528 (1.446–1.689) | 1.634 | 9/12 | 2/12 | — | 6/12 | 11/12 |
| Repeat | Published 0.1.1 | 1.568 (1.462–1.659) | 1.644 | 7/12 | 1/12 | 6/12 | — | 10/12 |
| Repeat | Unchanged cross-build | 1.561 (1.367–1.664) | 1.660 | — | 2/12 | 3/12 | 5/12 | 10/12 |
| Repeat | One writer per directory | 1.499 (1.411–1.528) | 1.526 | 10/12 | — | 10/12 | 11/12 | 12/12 |
| Repeat | Both changes | 1.500 (1.401–1.549) | 1.531 | 10/12 | 8/12 | 8/12 | 9/12 | 12/12 |
| Repeat | rapidquilt | 1.630 (1.538–1.846) | 1.735 | 2/12 | 0/12 | 1/12 | 2/12 | — |

The combined build cut the control median by 62.0 ms and 60.5 ms.
It beat rapidquilt in **24/24** rounds and 0.1.2 in **16/24**.
The scheduler alone had a slightly lower p90 both times and a
0.9 ms lower median on the repeat. Published 0.1.2 lost to rapidquilt
by 50.5 ms in repeat round 8, bringing its record across the twelve
six-program comparisons to **136/144**.

We profiled all four combinations separately in eight balanced rounds.
In order (unchanged, worker edits, scheduler, both), median application
times were 393.9, 378.5, 391.9 and 380.2 ms. Combining edits reduced
application time in 8/8 pairs with either schedule. Median save times
were 1,166.4, 1,241.7, 1,158.7 and 1,152.5 ms. The scheduler reduced
save time in 6/8 pairs with either edit policy. Median peak RSS fell
from 1,107 MiB to 1,049 MiB with both changes. All 144 timed pushes
and 32 profiles passed the output checks.

To see whether the effects added up, we subtracted both single-change
times from the combined time and added back the control in each round.
The median difference was −5.3 ms (−18.6 to 25.2) for application and
−37.9 ms (−140.4 to 156.1) for saving. Both ranges cross zero, so the
profiles give little evidence of a consistent extra gain from combining
the changes.

On ARM64 Btrfs the combined kernel dry run took a median 1.138 s
against 1.194 s for the control and 1.576 s for rapidquilt. We also
tested two patches touching 4,096 small files. A single parent directory
limits the scheduler to one writer. With one directory the combined
build took 929.6 ms against rapidquilt's 933.2 ms; with 32 directories,
747.8 ms against 748.9 ms. It won only **3/6** pairs in each layout.
These small files exercise scheduling without triggering deferred edits.

### Native builds with rename recovery

We repeated the six-program comparison on the [dual EPYC 9354 host](#hosts-and-cpu-placement)
using generic x86_64 CI builds, `--threads 8`, CPUs 0–7 and fresh
hard-linked Btrfs trees. We ran two sets of 12 balanced rounds with the
[first preview](https://github.com/plusky/bquilt/actions/runs/52703471789)
and its [control](https://github.com/plusky/bquilt/actions/runs/52702710228).
Both preserved the source inode on a failed rename.

In a separate ARM64 test, a patch created `.bquilt.keep.<pid>.0.0.0/x`
while another writer held a temporary rollback link at the parent path.
With eight workers, both builds failed with `ENOTDIR` in 8 of 10 attempts
each (five on Btrfs, five on tmpfs). Both passed all ten with one worker.
We discarded the first preview and ran a fresh kernel comparison with
the [corrected preview](https://github.com/plusky/bquilt/actions/runs/52705849623)
and [corrected control](https://github.com/plusky/bquilt/actions/runs/52705340062).

Each cell gives the median / nearest-rank p90 in milliseconds. The
combined cross-build from the previous experiment is diagnostic only.

| Set | Preview | Control | Combined cross-build | 0.1.2 | 0.1.1 | rapidquilt |
|---|---:|---:|---:|---:|---:|---:|
| First | 1,460.1 / 1,551.1 | 1,550.1 / 1,615.3 | 1,502.4 / 1,535.6 | 1,564.6 / 1,604.7 | 1,621.7 / 1,707.5 | 1,647.2 / 1,775.1 |
| First, repeat | 1,495.9 / 1,524.3 | 1,567.6 / 1,640.7 | 1,462.4 / 1,547.5 | 1,599.8 / 1,649.2 | 1,564.9 / 1,662.7 | 1,637.7 / 1,742.9 |
| Corrected | 1,496.4 / 1,553.1 | 1,548.8 / 1,586.8 | 1,457.2 / 1,524.8 | 1,527.2 / 1,618.7 | 1,630.4 / 1,724.2 | 1,670.8 / 1,757.9 |

| Set | Preview vs control | vs cross-build | vs 0.1.2 | vs 0.1.1 | vs rapidquilt | 0.1.2 vs rapidquilt |
|---|---:|---:|---:|---:|---:|---:|
| First | 10/12 | 7/12 | 9/12 | 10/12 | 12/12 | 11/12 |
| First, repeat | 11/12 | 5/12 | 10/12 | 10/12 | 12/12 | 9/12 |
| Corrected | 9/12 | 5/12 | 8/12 | 12/12 | 12/12 | 12/12 |

Published 0.1.2 beat rapidquilt in 32 of these 36 rounds, bringing
its record across the first 15 six-program comparisons to **168/180**.
All 216 kernel pushes in the three new sets passed the output checks.

The first preview passed both timing checks. The corrected preview cut
the control median by 52.3 ms and beat rapidquilt in every round.
It won all six pairs in which it ran before the control and three of
six when it ran later. That fell short of the required 10/12, so we
stopped before confirmation and the release matrix. The earlier
preview's results cannot qualify a different executable.

### Reading hard-linked kernel trees

**Skipping access-time updates helped the ARM64 dry run. On both
hosts the prior build had a lower median for a full push.**

`cp -al` gives the working tree new names for the original inodes.
Creating each link advances `ctime`. Linux's
[`relatime` check](https://github.com/torvalds/linux/blob/v6.4/fs/inode.c#L1805-L1836)
compares `atime` with `ctime` as well as `mtime`. The next read can
therefore dirty an inode even when the file is in the page cache.
On [Btrfs](https://github.com/torvalds/linux/blob/v6.4/fs/btrfs/inode.c#L5926-L5978)
that update can join a transaction.

On both hosts a dry run of the corrected preview changed 22,093 of
80,283 regular-file access times, including `series`. On x86_64,
rapidquilt changed the same 22,093 names. Hashing the copy **before**
the dry run reduced the preview's count to zero: verification had
already updated `atime`. We normally hash the source before making
copies and check each copy after the command exits.

We tried `O_NOATIME` for reads of multiply linked regular files.
The trial left all 80,283 access times unchanged on both hosts.
It retried without the flag on `EPERM`, `EINVAL` or `ENOTSUP`.
We checked this separately with non-owner reads and injected errors.

We used two local generic ARM64 builds differing only in the reader.
Each pair used fresh hard-linked Btrfs trees, CPUs 0–7 and eight workers.
Each build went first in half the pairs. Times are medians (min–max),
excluding preparation and verification.

| ARM64, eight vCPUs | Prior build (ms) | Trial (ms) | Trial wins |
|---|---:|---:|---:|
| Dry run | 1,131.9 (1,089.6–1,184.5) | 1,047.1 (1,018.8–1,159.0) | 7/8 |
| Dry run after hashing | 1,041.6 (1,018.9–1,110.0) | 1,024.0 (999.1–1,054.0) | 3/4 |
| Full push | 4,764.8 (4,615.3–5,005.6) | 4,828.8 (4,664.3–5,019.6) | 4/8 |

The fresh dry-run median fell 7.5%. On full pushes, which include
replacing files and unlinking old names, the median rose 1.3%.

We repeated the six-program comparison on the dual EPYC 9354, again
using CPUs 0–7 and eight workers. The [control](https://github.com/plusky/bquilt/actions/runs/52705340062)
has the rename fixes. The [prior preview](https://github.com/plusky/bquilt/actions/runs/52705849623)
also groups Btrfs writes by directory and defers repeated edits on the
worker. The [new preview](https://github.com/plusky/bquilt/actions/runs/52711968799)
adds the access-time change. Only the comparison with the prior preview
isolates that change.

Each program occupied each position twice per set of 12 rounds. Each
ordered pair ran back-to-back twice. **Earlier** and **Later** count
wins when the new preview ran before or after the named program in
the same round. The p90 is the 11th sorted time.

| Set | Program | Elapsed (ms) | p90 (ms) | Preview wins | Earlier | Later |
|---|---|---:|---:|---:|---:|---:|
| First | New preview | 1,464.2 (1,395.1–1,541.9) | 1,533.1 | — | — | — |
| First | Control | 1,525.3 (1,490.1–1,630.4) | 1,627.3 | 10/12 | 5/6 | 5/6 |
| First | Prior preview | 1,459.4 (1,323.5–1,554.0) | 1,538.8 | 5/12 | 2/6 | 3/6 |
| First | 0.1.2 | 1,565.1 (1,454.8–1,667.4) | 1,649.7 | 11/12 | 5/6 | 6/6 |
| First | 0.1.1 | 1,588.3 (1,551.3–1,734.6) | 1,643.5 | 12/12 | 6/6 | 6/6 |
| First | rapidquilt | 1,642.8 (1,574.4–1,774.3) | 1,751.0 | 12/12 | 6/6 | 6/6 |
| Repeat | New preview | 1,500.0 (1,389.8–1,597.2) | 1,565.1 | — | — | — |
| Repeat | Control | 1,547.7 (1,402.0–1,645.1) | 1,617.3 | 9/12 | 5/6 | 4/6 |
| Repeat | Prior preview | 1,487.6 (1,394.7–1,525.8) | 1,517.6 | 6/12 | 3/6 | 3/6 |
| Repeat | 0.1.2 | 1,549.0 (1,478.8–1,636.8) | 1,599.5 | 9/12 | 5/6 | 4/6 |
| Repeat | 0.1.1 | 1,622.2 (1,501.1–1,718.9) | 1,701.6 | 11/12 | 5/6 | 6/6 |
| Repeat | rapidquilt | 1,633.5 (1,546.3–1,713.9) | 1,702.9 | 10/12 | 5/6 | 5/6 |

The repeat missed the required 10 wins against the control. The new
preview lost three times by 102.0, 53.5 and 2.3 ms. It lost twice to
rapidquilt by 18.8 and 37.6 ms. Against the prior preview its medians
rose 0.33% and 0.84%. We dropped the change.

All 40 ARM64 and 144 x86_64 outputs passed verification. In the repeat,
the host's `pswpin` counter rose by two pages during a 0.1.1 run and
two during a prior-preview run, plus 14 between runs. We kept every
sample. There were no swap-outs.

Published 0.1.2 won 10/12 and 9/12 against rapidquilt. Across the first
17 six-program sets it had a lower median every time, winning **187/204**
pairs (92/102 earlier, 95/102 later). Its largest loss was 74.2 ms.

### Placing Btrfs writers on one L3 cache

We ran the same [corrected preview](https://github.com/plusky/bquilt/actions/runs/52705849623)
18 times on fresh hard-linked Btrfs trees. All pushes began on CPUs 0–7
of one EPYC NUMA node with eight workers. CPUs 0–3 share one L3 cache
and 4–7 share another. Each CPU in this range is a distinct physical core.

When bquilt's rapid workflow printed
[`Saving modified files...`](https://github.com/plusky/bquilt/blob/4064942ab65652f29375bb74b2a64aef1b79f353/src/rapid/push.blood#L488),
an external observer set the affinity of **all nine threads in the child**
until exit. It used the same calls even when keeping the original mask.
We ran each permutation of three placements once. In the first three
rounds we used CPUs 0–3
for one cache and 0,1,4,5 for two. In the last three we used 4–7 and
2,3,6,7 respectively. The observer could run on CPUs 8–127, including
the SMT siblings of the measured cores (64–71).

| Allowed CPUs during Save | Save, median (range), ms | Whole push, median (range), ms | System CPU, median, ms |
|---|---:|---:|---:|
| All eight | 1,059.0 (984.0–1,135.7) | 1,534.6 (1,454.3–1,613.9) | 5,255 |
| Four sharing one L3 | 939.0 (923.1–984.6) | 1,415.4 (1,396.2–1,464.8) | 4,698 |
| Two per L3 | 1,093.1 (1,038.1–1,125.3) | 1,566.7 (1,516.5–1,610.1) | 5,312 |

Save ends when `inotify` reports the creation of `.pc`. These successful
pushes used the default backup policy, so the first write there was the
[applied list](https://github.com/plusky/bquilt/blob/4064942ab65652f29375bb74b2a64aef1b79f353/src/rapid/push.blood#L837-L844)
after the writers joined. The interval includes the observer's first
sample and affinity calls (median 0.81–0.86 ms across the three
placements). Sampling per-thread `schedstat` about every 15 ms showed
four threads each consuming over
100 ms of CPU during Save in every run. System CPU covers the whole
process, summed across threads.

One L3 gave the shortest Save in all six rounds. The median paired
reduction was 133.7 ms against all eight CPUs and 139.6 ms against
the four split across two caches. The second comparison keeps core
count constant. We did not count cache misses, so the timings alone
cannot attribute the gain to fewer misses. All 18 output trees passed.
These instrumented runs are separate from release timings.

### Limiting affinity to the writers

The [0.1.3 preview](https://github.com/plusky/bquilt/actions/runs/52721429882)
beat rapidquilt in **24/24 paired kernel pushes**. This result covers
one configuration: eight EPYC cores on Btrfs. The
[40-configuration comparison](#what-we-measured) covers released 0.1.2.

The preview builds on the [directory scheduler and deferred edits](#combining-the-directory-scheduler-and-worker-edits)
with [rename recovery](#native-builds-with-rename-recovery). It keeps the
ordinary read flags. Four writers [claim directory lanes](https://github.com/plusky/bquilt/blob/4bae2e1c26ba37b86ff7ac7f0eeec09440b03a13/src/rapid/push.blood#L512-L542)
with a relaxed atomic fetch-add. Each writer sets affinity at most once
before its loop and attempts to restore it on exit. The comparison with
the prior preview includes both the loop change and CPU placement.

The [L3 check](https://github.com/plusky/bquilt/blob/4bae2e1c26ba37b86ff7ac7f0eeec09440b03a13/src/rapid/placement.blood#L46-L87)
requires four Btrfs writers, at least 4,096 file groups, at least four
lanes and a worker pool of four or more. For the dispatching CPU,
it intersects `cache/index3/shared_cpu_map` with the allowed CPUs and uses
`topology/core_cpus` to check for four distinct physical cores. With
`taskset -c 0-7` on this host, dispatch on CPU 2 selects 0–3 and dispatch
on CPU 6 selects 4–7. With only two cores and their SMT siblings per
cache, the mask stays unchanged. A writer skips a mask that would widen
its own and checks that the mask still matches before restoring it.
In eight separate 4,096-file tests, we observed all 20 narrowed threads
return to their original masks, including on a denied save and its retry.

We ran two fresh sets of [12 balanced rounds](#reading-hard-linked-kernel-trees)
on CPUs 0–7, with eight workers and no external affinity changes. The
[control](https://github.com/plusky/bquilt/actions/runs/52705340062) has
the rename fixes. The [prior preview](https://github.com/plusky/bquilt/actions/runs/52705849623)
also groups writes by directory and defers repeated edits. Times cover
the whole push, including topology lookup. Cells give the median
and nearest-rank p90 in milliseconds. Wins count pairs in which the new
preview finished sooner than the named program.

| Program | First, median / p90 | Preview wins | Repeat, median / p90 | Preview wins |
|---|---:|---:|---:|---:|
| Shared L3 preview | 1,385.0 / 1,416.3 | — | 1,406.5 / 1,451.6 | — |
| Control | 1,517.5 / 1,603.0 | 12/12 | 1,571.7 / 1,588.1 | 12/12 |
| Prior preview | 1,469.4 / 1,509.9 | 11/12 | 1,461.2 / 1,501.4 | 11/12 |
| 0.1.2 | 1,514.7 / 1,614.5 | 12/12 | 1,531.7 / 1,628.3 | 11/12 |
| 0.1.1 | 1,545.1 / 1,637.9 | 12/12 | 1,579.0 / 1,628.2 | 12/12 |
| rapidquilt | 1,639.7 / 1,787.4 | 12/12 | 1,635.0 / 1,709.8 | 12/12 |

The preview's median was 15.5% and 14.0% lower than rapidquilt's.
It lost to 0.1.2 once by 5.5 ms and to the prior preview by 3.3 and
112.2 ms. All 144 trees passed verification. Neither set saw swap I/O.

**Published 0.1.2** won 11/12 and 10/12 against rapidquilt here. Across
all 19 six-program sets, the same two binaries ran on the same host,
CPUs and workload. The 0.1.2 median was 2.3–9.2% lower in each set.
It won **208/228 pairs** (102/114 running earlier, 106/114 later).
Its largest loss was 161.1 ms.

## Synthetic series

This [2,000-patch series](benchmarks.md#generating-the-synthetic-series)
repeatedly edits 200 files on Btrfs. The harness checked that all 128 CPUs were
available before starting and left scheduling unrestricted. Each program
ran first in three of six pairs. All 2,204 paths matched across 48 trees.

| Host | Workers | bquilt (s) | rapidquilt (s) | bquilt wins |
|---|---|---:|---:|---:|
| x86_64 | 1 free | 0.081 (0.080–0.082) | 0.122 (0.121–0.124) | 6/6 |
| x86_64 | 64 free | 0.043 (0.038–0.044) | 0.070 (0.064–0.072) | 6/6 |
| ARM64 | 1 free | 0.249 (0.247–0.269) | 0.318 (0.307–0.329) | 6/6 |
| ARM64 | 64 free | 0.108 (0.088–0.115) | 0.175 (0.167–0.181) | 6/6 |

## Memory and context switches

We made two additional runs per program and configuration with
`/usr/bin/time` and `--stats`. Each cell lists medians for **bquilt /
rapidquilt**. Peak RSS includes resident huge pages. Minor faults need
no disk read. Switch counts measure how often a thread yielded or was
preempted; they do not measure wait time.

| Host | Filesystem | Tree | Workers | Peak RSS (GiB) | Minor faults | Voluntary switches | Involuntary switches |
|---|---|---|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 16 SMT | 1.12 / 1.85 | 272,674 / 449,316.5 | 63,641 / 320,713 | 570 / 699 |
| x86_64 | Btrfs | Hard links | 64 | 1.27 / 2.03 | 212,979 / 351,551 | 83,232 / 486,688 | 1,490.5 / 1,411 |
| x86_64 | Btrfs | Reflinks | 64 free | 1.27 / 1.96 | 219,909 / 364,577.5 | 98,186.5 / 573,361.5 | 992 / 829.5 |
| x86_64 | Btrfs | Dry run | 64 free | 1.28 / 2.02 | 196,188.5 / 360,290 | 3,611 / 16,304 | 1,279.5 / 868 |
| x86_64 | tmpfs | Hard links | 1 | 0.88 / 1.77 | 196,912.5 / 431,538.5 | 1 / 1 | 382 / 452 |
| x86_64 | tmpfs | Hard links | 16 SMT | 1.13 / 1.85 | 265,331.5 / 450,475.5 | 1,473.5 / 2,372.5 | 551 / 512.5 |
| x86_64 | tmpfs | Hard links | 64 | 1.29 / 2.02 | 186,043.5 / 335,621.5 | 3,682 / 24,702.5 | 1,983.5 / 2,703.5 |
| x86_64 | tmpfs | Dry run | 1 | 0.84 / 1.77 | 180,856 / 431,677.5 | 1 / 1 | 271 / 313.5 |
| x86_64 | tmpfs | Dry run | 16 SMT | 1.10 / 1.85 | 257,948 / 449,259.5 | 1,328.5 / 2,370 | 405 / 373.5 |
| x86_64 | tmpfs | Dry run | 64 | 1.30 / 2.01 | 202,650 / 329,250.5 | 3,735.5 / 24,462.5 | 1,224 / 3,545 |
| x86_64 | XFS | Hard links | 16 SMT | 1.11 / 1.85 | 265,909 / 451,594 | 4,153.5 / 4,655.5 | 622.5 / 632 |
| x86_64 | XFS | Hard links | 64 | 1.29 / 2.04 | 190,256.5 / 350,521.5 | 10,482 / 32,407 | 1,685 / 1,188 |
| ARM64 | Btrfs | Hard links | 16 | 1.15 / 1.96 | 30,774.5 / 204,571 | 114,460.5 / 302,876 | 7,149.5 / 8,135 |
| ARM64 | Btrfs | Hard links | 64 | 1.31 / 2.03 | 50,105 / 242,857 | 123,198 / 526,006 | 4,962.5 / 3,663 |
| ARM64 | Btrfs | Reflinks | 64 free | 1.34 / 2.03 | 46,935 / 237,948 | 166,010 / 634,309.5 | 6,132.5 / 4,621.5 |
| ARM64 | Btrfs | Dry run | 64 free | 1.32 / 2.01 | 50,656 / 242,818 | 2,353.5 / 17,059 | 936.5 / 1,717 |
| ARM64 | tmpfs | Hard links | 1 | 0.90 / 2.07 | 8,275.5 / 2,651.5 | 1 / 1 | 226.5 / 305 |
| ARM64 | tmpfs | Hard links | 16 | 1.16 / 2.17 | 11,086 / 31,013.5 | 1,407 / 1,354.5 | 100.5 / 314 |
| ARM64 | tmpfs | Hard links | 64 | 1.34 / 2.33 | 11,616.5 / 62,609.5 | 1,859 / 11,258 | 65.5 / 676 |
| ARM64 | tmpfs | Dry run | 1 | 0.86 / 2.07 | 7,882 / 2,647 | 1 / 1 | 70 / 57 |
| ARM64 | tmpfs | Dry run | 16 | 1.16 / 2.16 | 10,806.5 / 28,874.5 | 1,212.5 / 1,351.5 | 43.5 / 223 |
| ARM64 | tmpfs | Dry run | 64 | 1.36 / 2.33 | 11,419 / 65,059.5 | 1,674 / 11,248.5 | 65 / 347.5 |

On ARM64 tmpfs, bquilt had about three times as many minor faults with
one worker despite using less than half the memory. The
[huge-page experiments](benchmarks.md#what-the-linux-counters-explain)
show how a single fault can bring in different amounts of memory.
With 16 workers on the same filesystem, bquilt had 3.9% more voluntary
switches on a full push. It had more involuntary switches in nine of
the 22 configurations.

Across these 88 resource runs, bquilt recorded four major faults, all
on x86_64 with 16 SMT threads. rapidquilt recorded none. Separately,
the x86_64 host swapped in one page during a 64-worker rapidquilt
timing on Btrfs. The host counters cover all processes.

## Linux profiles

We ran [separate profiles](benchmarks.md#linux-counters) twice per
program and configuration. Each cell lists medians for **bquilt /
rapidquilt**. CPU seconds sum user and system time across threads.
Hardware counters cover user space only. Instructions and cycles are
in billions. The branch miss rate is misses divided by branches.
Queue time sums runnable threads' delays from `/proc` samples taken
roughly every 15 ms. It can exceed elapsed time.

| Host | Filesystem | Tree | Workers | CPU (s) | Instructions (B) | Cycles (B) | Branch misses (%) | Queue (s) |
|---|---|---|---:|---:|---:|---:|---:|---:|
| x86_64 | Btrfs | Hard links | 8 | 6.60 / 8.88 | 7.06 / 6.36 | 4.88 / 4.48 | 2.51 / 3.64 | 0.06 / 0.06 |
| x86_64 | Btrfs | Hard links | 64 | 17.12 / 20.73 | 7.14 / 6.56 | 6.91 / 6.01 | 2.62 / 3.80 | 0.28 / 1.24 |
| x86_64 | tmpfs | Hard links | 64 | 16.75 / 11.22 | 7.12 / 6.58 | 6.87 / 5.78 | 2.59 / 3.61 | 0.34 / 1.75 |
| x86_64 | tmpfs | Hard links | 64 free | 16.48 / 12.79 | 7.13 / 6.55 | 7.06 / 6.07 | 2.58 / 3.62 | 0.22 / 0.12 |
| x86_64 | tmpfs | Dry run | 16 SMT | 3.51 / 3.55 | 6.94 / 5.45 | 6.17 / 4.69 | 2.47 / 2.84 | 0.06 / 0.05 |
| x86_64 | XFS | Hard links | 64 | 15.09 / 11.68 | 7.12 / 6.56 | 6.88 / 5.77 | 2.60 / 3.66 | 0.51 / 1.51 |
| ARM64 | Btrfs | Hard links | 64 | 31.86 / 60.96 | 7.82 / 6.90 | 14.90 / 15.68 | 4.39 / 8.04 | 1.88 / 2.51 |
| ARM64 | Btrfs | Dry run | 64 free | 14.24 / 20.21 | 7.70 / 5.84 | 14.84 / 12.61 | 4.14 / 5.53 | 0.24 / 0.66 |
| ARM64 | tmpfs | Hard links | 64 | 19.26 / 23.62 | 7.81 / 6.93 | 15.24 / 15.09 | 4.11 / 7.36 | 0.03 / 0.96 |
| ARM64 | tmpfs | Dry run | 16 | 7.55 / 9.46 | 7.62 / 5.59 | 10.49 / 9.52 | 3.98 / 5.35 | 0.26 / 0.46 |

All 160 hardware counters ran for the full enabled interval. The
scheduler samples covered at least 94.7% of CPU time in every profile.
Profiling itself can be costly. On ARM64 Btrfs with 64 pinned workers,
the profiled medians were 10.01 and 12.29 seconds, compared with 5.45
and 9.55 without instrumentation. Unpinned workers could share CPUs
with the sampler. We used only uninstrumented runs to compare speed.

bquilt executed more instructions and had a lower branch miss rate in
all ten configurations. Across 40 profiles, sampling caught no bquilt
threads waiting in `expand_files` and 57 rapidquilt thread samples
there. The [descriptor table change](benchmarks.md#what-the-linux-counters-explain)
in 0.1.1 targeted that wait. Short waits can fall between samples.

Finishing sooner sometimes cost more CPU time. On x86_64 with 64 pinned
workers, bquilt used 16.75 vs 11.22 CPU-seconds on tmpfs and 15.09 vs
11.68 on XFS. On Btrfs the order reversed. Between the `Saving` and
`Arena` messages alone, bquilt used 4.68 vs 12.28 CPU-seconds there.
That interval includes writing the applied list in bquilt. rapidquilt
writes its list after `Arena`.
