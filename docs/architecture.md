# Architecture

[`package.blood`](../package.blood) defines one Linux executable,
`bquilt.main`. All source files share the `bquilt` namespace. The
directories group related code; tests live beside it in `*_tests.blood`.
See the [push diagram](../README.md#architecture) for an overview.

## From command line to patch

| Path | Responsibility |
|---|---|
| [`src/main.blood`](../src/main.blood) | Host services, error reporting, version and rapid push entry point |
| [`src/cli/`](../src/cli/) | Workflow selection, command dispatch, syntax, manuals and shell completions |
| [`src/patch/`](../src/patch/) | Unified diff parsing and writing, Git binary patches, hunk placement and filesystem operations |
| [`src/quilt/`](../src/quilt/) | Configuration, stack discovery, metadata, patch formats, merge and replay |
| [`src/quilt/commands/`](../src/quilt/commands/) | Quilt command handlers, grouped by the state they operate on |
| [`src/rapid/`](../src/rapid/) | Series selection, parallel scheduling, backups, rejects and failure analysis |

`run` in `cli/dispatch.blood` chooses a workflow from the arguments,
executable name and current directory. See the [selection order](cli.md#workflow-selection).
`man` and `completions` run before loading configuration or opening a
stack. Both draw on the command syntax and descriptions used for help.

## Reversible stacks

[`quilt/tree.blood`](../src/quilt/tree.blood) discovers the working root
and loads the series and applied list into `Q`. The applied list identifies
the next patch. Even `push -a` advances the stack one patch at a time.

[`qpush_one`](../src/quilt/commands/push.blood) reads the patch and stages
its edits in memory. An unmatched hunk can produce a reject file. By
default the failed patch leaves the stack position unchanged. With `-f`,
bquilt can save the matching hunks and mark the patch for `refresh`.

`qpush_commit` saves the originals under `.pc/<patch>/` before changing
the working files. It updates the applied list last. If a write fails,
`qpush_undo` attempts to restore the files already changed. `pop` uses
the backups to recover prior contents. `diff` and `refresh` use the
same history to distinguish edits to different patches.

When a command needs to reconstruct a file, `qseries_options` interprets
the series entry, `qparse` handles quilt's additional patch formats, and
`qapply_file` applies the change. Keep replay and push consistent when
changing strip counts, reverse application, whitespace or fuzz handling.
For a series entry with `-d`, `qscope_patch` prefixes the stripped names
with the directory. Backups and work files use stack-relative paths.
`refresh` removes the prefix from the patch labels.

## Parallel push

[`rapid`](../src/main.blood) checks the selected range against
`.pc/applied-patches` and passes only the unapplied entries to
[`push`](../src/rapid/push.blood). The unit of parallel work is a group
of related paths. A single patch can contribute edits to several groups.

Consider this series:

| Patch | Changes |
|---|---|
| 1 | Edit `a.c` and `b.c` |
| 2 | Rename `a.c` to `c.c` |
| 3 | Edit `c.c` |

One group applies all three changes to `a.c` and its new name `c.c` in
order. A second group can apply the change to `b.c` independently. If
patch 3 also edited `b.c` and failed on `c.c`, **neither edit from patch
3** would be saved, even if the `b.c` worker finished first.

### CPU pinning and worker counts

Linux decides **where** a worker can run. Blood limits **how many**
tasks can execute Blood code at once. bquilt divides the work again
at each stage. For example, on a machine with 128 logical CPUs:

```sh
lscpu -e=CPU,CORE,SOCKET,NODE,CACHE
taskset -cp $$
taskset -c 0-7 bquilt --rapid push -a -F0 --threads 8 --dry-run
```

`taskset` sets the calling thread's affinity before `exec`. The workers
inherit the mask. Linux can move any of them between CPUs 0–7. bquilt
doesn't bind individual workers to cores, reserve those CPUs or set a
NUMA memory policy. Check the allowed CPUs and sibling pairs on your
machine before copying a mask.

[`rapid`](../src/main.blood) takes the requested count from `--threads`,
then `RAPIDQUILT_THREADS`, then `Tasks.width()`. An explicit zero in the
first two selects one worker. Blood 0.0.25 normally derives the pool width
from the available CPUs and can reduce it for a Linux CPU quota.
`BLOOD_THREADS` overrides the pool default. The count printed at startup
is the request. For example, with `BLOOD_THREADS=4` and `--threads 8`
the banner says eight, but the streaming apply loop can run at most four
groups concurrently.

For a batch of `p` patches with `g` active path groups the streaming
apply loop has this upper bound:

```text
workers = min(g, ceil(p / 8), requested, Tasks.width(), 64)
```

`Tasks.Limited` narrows the width for the loop. Blood's
`par_for_chunks_mut` hands out disjoint, one-group slices via an atomic
fetch-add. A worker that finishes a small file can immediately claim
another. The runtime tracks workers with a 64-bit mask, hence the
per-loop limit. Even with 128 CPUs available, 256 patches allow at most
32 apply workers, and 256 edits to one file keep just one worker busy.
[Saving](#scheduling-writes-and-ranking-errors) has a separate limit.

These are the [benchmark masks](benchmarks-0.1.2.md#hosts-and-cpu-placement)
on the dual EPYC 9354 host. CPU numbers are logical IDs.

| Label | Allowed CPUs | Cores | Sockets | NUMA nodes | L3 caches | `--threads` |
|---|---|---:|---:|---:|---:|---:|
| 1 | `0` | 1 | 1 | 1 | 1 | 1 |
| 8 | `0-7` | 8 | 1 | 1 | 2 | 8 |
| 16 SMT | `0-7,64-71` | 8 | 1 | 1 | 2 | 16 |
| 16 | `0-15` | 16 | 1 | 2 | 4 | 16 |
| 64 | `0-63` | 64 | 2 | 8 | 16 | 64 |
| 64 free | `0-127` | 64 | 2 | 8 | 16 | 64 |
| Default | `0-127` | 64 | 2 | 8 | 16 | omitted |

`taskset -c 0-15` and `taskset -c 0-7,64-71` both allow 16 logical
CPUs. The second mask pairs each core's two SMT siblings and stays on
one NUMA node. Core count and L3 coverage also change, so the comparison
cannot isolate an SMT effect. In
[0.1.2's hard-linked Btrfs runs](benchmarks-0.1.2.md#x86_64), the
medians were 1.394 s and 1.339 s respectively. Going from 16 SMT
threads to 64 pinned cores raised the median to 1.522 s. The same
change on tmpfs lowered it from 0.466 s to 0.455 s. On the ARM64 KVM
guest a mask selects vCPUs; the host controls their physical placement.

The harness calls `sched_setaffinity` before starting the timer and
restores the original mask after the child exits. In separate
[Linux profiles](benchmarks-0.1.2.md#linux-profiles), the sampler reads
per-thread scheduler counters roughly every 15 ms on the remaining CPUs
(`8-127` for the eight-core case). That mask still includes SMT siblings.
With all CPUs allowed, the sampler shares the full mask.

Read `/proc/<pid>/task/<tid>/schedstat` as time running, time runnable
but waiting for a CPU (both in ns), and timeslices. Summed over threads,
queue time can exceed wall time. A thread sleeping on a directory lock
contributes no runnable delay while asleep. `wchan` can show where it
slept, but a 15 ms sample can miss a short wait. Likewise, the
[user-space PMU counters](benchmarks.md#linux-counters) count instructions
and cycles in the patcher and its libraries, excluding the kernel work
in `write`, `renameat2` and `unlinkat`. Compare system CPU time as well.

### Memory and replay

`stream_series` assigns edits to groups in series order. It waits for the
workers to finish a batch before dropping its patch data. The next batch
size depends on the number of file edits and input bytes in the previous
one. It targets at most 256 MiB of patch data and caps the batch at
32,768 patches. This is an estimate: a single large patch or a sudden
increase in patch sizes can still take more memory.
Each group retains file contents, modes and any requested backups across
batches.

Readers can look up unchanged path names in the map from the previous
batch. The scheduler resolves new paths and renames in series order.

A `ReadBlock` owns a byte buffer for up to 16 patches. A parallel reader
initially reserves 2 KiB per patch in the block, up to 64 MiB of capacity
across a 32,768-patch batch. The buffers grow as needed.
[`parse_patch`](../src/patch/unified.blood) validates text hunks and
records their byte ranges. The reader can grow the buffer without invalidating
those offsets. `expand_hunks` builds line tables on the worker applying the
edit, which frees them after use. Binary changes retain their Git object
IDs. Single-worker batches build text hunks immediately. Verbose output
and multiapply analysis keep the full parse, including hunk headings.
Parallel cleanup frees patches in blocks of 16. To reduce allocator
contention, it uses at most half the batch's worker limit. For example,
with `--threads 64`, a 256-patch batch can use up to 32 workers to apply
edits and 16 to free the patches.

For long files, [`exact_edits`](../src/patch/apply.blood) scans forward
and checks nearby lines when the expected position misses. A tie favors
the later line. The next hunk inherits the offset. If the scan cannot
resolve the edit, `apply_indexed` retries against the original file with
a line index for distant matches, overlapping context and fuzz.
When the index is still valid and the replacement lines have the same
byte lengths, `fixed_edits` checks all hunks before updating bytes in
memory. A missing newline on either side invalidates the index.

With one worker, copying a long file after every edit can dominate the
run. For text edits on files of at least 8 KiB, `defer_edits` keeps
ranges of the original bytes and a buffer of inserted text. It replaces
the list of ranges only after every hunk matches. An exact match can
span ranges. If a boundary could hide a better match, bquilt assembles
the file and retries. Renames and requested backups also need the full
file. A successful dry run can discard the ranges.

For at least 256 selected patches and 32 requested workers on Linux,
`rapid` calls `fcntl(root, F_DUPFD_CLOEXEC, 192)` and immediately closes
the duplicate. This grows the descriptor table if needed before the
parallel opens. In Linux 6.4, resizing a shared table can wait for an
[RCU grace period](https://github.com/torvalds/linux/blob/v6.4/fs/file.c#L169-L184).
Other threads needing more slots [wait for the resize](https://github.com/torvalds/linux/blob/v6.4/fs/file.c#L232-L245).
If `RLIMIT_NOFILE` prevents the duplication, bquilt proceeds with the
existing table. It never raises the limit.

For 4,096 or more selected patches, `tune_heap` asks glibc to grow its
arenas in larger steps to reduce page faults and allocator contention.
It sets `M_MMAP_THRESHOLD` to 32 MiB and both `M_TRIM_THRESHOLD` and
`M_TOP_PAD` to 64 MiB with `mallopt`. The trade-off is that an arena
can retain more unused memory between batches. bquilt skips these calls
if `GLIBC_TUNABLES`, `MALLOC_MMAP_THRESHOLD_`,
`MALLOC_TRIM_THRESHOLD_` or `MALLOC_TOP_PAD_` is set. This affects only
the running process. Blood 0.0.25 also sets its own allocation thresholds
early in the process, independently of bquilt.

If a later patch connects two groups that already have separate histories,
the streaming pass discards its in-memory results. The full scheduler
reads the series, joins connected paths before applying any edits and
replays each group in order. Verbose mode uses that scheduler from the
start. It also handles warnings and failures that need earlier patches
for diagnostics.

### What reaches disk

On a hunk failure the full scheduler finds the earliest failed patch,
writes rejects and replays only the successful prefix for saving.
`finish_push` saves the resulting files and requested backups before
updating the applied list. `--dry-run` skips the rejects, saves and log
update. A malformed patch stops parsing before the save phase.

## Shared file operations

Two decisions use the filesystem type. The working **root** sets the
concurrency limit in [`save_states`](../src/rapid/push.blood). The
**destination directory** determines how
[`replace_on_mount`](../src/patch/files.blood) publishes each file.
Quilt and rapid push share the replacement code. Only rapid push
schedules groups of writes in parallel.

| Filesystem | Rapid writer limit at the root | Replacement in a directory on this filesystem |
|---|---:|---|
| Btrfs | `min(threads, 4)` | Try `RENAME_EXCHANGE` for a regular file replacing a nonempty regular file |
| XFS, tmpfs and other filesystems | `min(threads, 64)` | `renameat` |
| Unknown (`fstatfs` failed) | `min(threads, 64)` | `renameat` |

These are upper bounds. The apply loop has its own
[batch limit](#cpu-pinning-and-worker-counts).
For example, `--threads 16` with a large enough batch can use 16 workers
to apply patches on Btrfs, then four to save the results. bquilt makes
no assumptions about the disk behind a mount, RAID layout or compression.

### Resolving a destination

Take `drivers/net/foo.c`. Paths and file data stay as bytes. The
[filesystem layer](../src/patch/files.blood) rejects absolute paths,
NUL bytes and empty, `.` or `..` components. `resolve_parent` opens
`drivers/net` relative to the working directory descriptor with
`openat2(O_PATH | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)` and
`RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS`. The returned descriptor anchors
the operations on `foo.c` and its temporary sibling.

`on_btrfs` compares `fstatfs(fd).f_type` with `BTRFS_SUPER_MAGIC`
(`0x9123683e`). For a single-file replacement below the root,
`save_group` first adds `RESOLVE_NO_XDEV` to the lookup. Success lets it
reuse the root's filesystem type. A mount crossing, including a bind
mount, returns `EXDEV`. The general `save` path resolves the parent
without `NO_XDEV`
and probes the resulting directory. For example, on a Btrfs root with
`drivers/net` on tmpfs, the four-writer cap still applies but `foo.c`
uses `renameat`. In the opposite layout the file can use exchange.

If `openat2` is unavailable or a parent is missing, `parent_dir` walks
one component at a time with `O_NOFOLLOW`. It creates missing directories
only when requested. A symlink at the leaf is data: `append_leaf` uses
`AT_SYMLINK_NOFOLLOW` and reads the link target with `readlinkat`.
Keep the tree stable during a push. There is no tree-wide lock, and the
regular-file reader can stop once it has read the size reported by `fstat`.

### Why Btrfs uses `RENAME_EXCHANGE`

`replace_on_mount` uses `.bquilt.<pid>.<slot>.<attempt>` in the
destination directory. For a regular file it creates a fresh inode
with `O_CREAT | O_EXCL`. `write_regular` writes from the in-memory image,
checks the resulting permission bits when a mode was specified and calls
`fchmod` only if they differ. It checks `close` before publishing.
A symlink replacement uses `symlinkat` to create the temporary link.

The cost of an ordinary overwrite depends on the filesystem. In Linux
6.4 the VFS [locks the parent inode](https://github.com/torvalds/linux/blob/v6.4/fs/namei.c#L3039-L3048)
for a same-directory rename and holds that lock across
[`vfs_rename`](https://github.com/torvalds/linux/blob/v6.4/fs/namei.c#L4941-L5008).
If the source is regular and the destination has nonzero size,
[`btrfs_rename`](https://github.com/torvalds/linux/blob/v6.4/fs/btrfs/inode.c#L8968-L8973)
calls `filemap_flush(old_inode->i_mapping)`. Here `old_inode` is the
**newly written temporary file**. Starting writeback on its dirty pages
adds work inside the directory lock. The kernel uses
[`WB_SYNC_NONE`](https://github.com/torvalds/linux/blob/v6.4/mm/filemap.c#L454-L458);
the call does not wait for all the data to reach storage.

On Btrfs, `exchange_regular` checks the destination without following
symlinks. For an eligible pair, the directory entries change as follows:

| Operation | `foo.c` | Temporary name |
|---|---|---|
| After writing and closing | Original inode | Replacement inode |
| `renameat2(dir, tmp, dir, "foo.c", RENAME_EXCHANGE)` | Replacement inode | Original inode |
| `unlinkat(dir, tmp, 0)` | Replacement inode | Absent |

[`btrfs_rename2`](https://github.com/torvalds/linux/blob/v6.4/fs/btrfs/inode.c#L9145-L9164)
dispatches exchange to a separate implementation that skips that flush.
Exchange still takes locks and adds an unlink. If the destination is
missing, empty or a symlink, or if exchange fails, bquilt uses ordinary
`renameat`. Either method leaves other hard links to the original inode
intact. This matters when the working tree was made with `cp -al`.

The default rapid write chunk is 64 KiB. `RAPIDQUILT_WRITE_BUFFER_SIZE`
changes the maximum slice passed to `write_all`. With a 131,077-byte
image, the default splits it into 65,536, 65,536 and 5 bytes. A larger
chunk saves calls but leaves the per-file metadata operations in place.
In an [eight-core Btrfs test](benchmarks.md#x86_64-repeat-runs), 1 MiB
cut the number of writes from 30,651 to 24,924 and won 8 of 16 pairs.

### Scheduling writes and ranking errors

[`save_index`](../src/rapid/push.blood) interleaves contiguous ranges
of groups, called strips, to spread neighboring files across the save
order. For `n > 0` groups and a writer limit `w`, there are
`s = min(n, 8*w)` strips, or one when `w = 1`. The first `n % s` strips
have one extra group. For zero-based rank `k`:

```text
strip = k % s
start = strip * (n / s) + min(strip, n % s)    # integer division
group = start + k / s
```

Blood's `for_n_bounded` workers claim work dynamically. XFS and tmpfs
use one group per claim. On a Btrfs root, after a successful apply with
multiple writers and `n > s`, `btrfs_runs` batches up to eight neighboring
single-file groups in one strip with the same parent directory. A group
tracking several paths forms a run of its own. A partial save after a
failed apply uses individual groups.
The [writer-count trials](benchmarks-0.1.2.md#why-keep-four-btrfs-writers)
explain the cap: a fifth writer raised median system CPU time during
saving from 4.16 to 5.03 seconds in the profiles and beat the four-writer
control in 9 of 12 separately timed runs.

The rank of offset `j` in a run starting at `k` is `k + j*s`.
With 33 groups and two writers, the 16 strips start at groups
`0, 3, 5, …, 31`. A run starting at group 0 can save groups 0, 1 and 2
at ranks 0, 16 and 32. Group 3 has rank 1. If group 1 fails with `EINVAL`
and group 3 with `ENOENT`, bquilt reports `ENOENT` even if it saw
`EINVAL` first. The writers attempt the remaining groups before returning
the lowest-ranked error. Run the
[save-error test](../src/rapid/push_tests.blood)
[on Btrfs and another filesystem](../CONTRIBUTING.md#contributing)
to exercise both schedules.

### Failure and recovery

- If unlinking the old inode after exchange fails, bquilt attempts to
  rename the temporary entry back over the replacement.
- `save_renames` writes new destinations first. For `a → b` with `b`
  absent, a failed write leaves `a` in place. If removing `a` fails,
  rollback removes the new `b`. Immediately before changing each existing
  path except the last, `save_renames` calls `keep_path` to hard-link the
  original to a `.bquilt.keep.*` name. Failure to create a link or save
  a file starts rollback in reverse order. `release_paths` restores the original
  inodes on failure and drops the links on success. Quilt `refresh`
  uses the same helpers.
- If any target component starts with `.bquilt.`, `save_workers` uses
  one writer while retaining the original ranks. A second writer could
  replace a live rollback link or try to create a directory where that
  link temporarily exists.

Rollback is best effort. A failed restore, cleanup error or interruption
can leave a temporary name behind. Removing new files can leave empty
directories. Atomic replacement covers one path. A failure in another
group or while writing backups can leave updated files with the old
`.pc/applied-patches`. There is no `fsync` barrier for crash durability.

## Distribution

CI builds once per architecture and runs that binary to generate manuals
and completions. [`packaging/linux.sh`](../packaging/linux.sh) builds
the DEB and invokes [`bquilt.spec`](../packaging/bquilt.spec) for the
RPM. Both packages use the same archive and add command and manual
symlinks. On a release tag, CI compares both rebuilt executables with
the SHA-256 hashes in the signed tag before publishing the packages
and their provenance. See [Contributing](../CONTRIBUTING.md#releases).
