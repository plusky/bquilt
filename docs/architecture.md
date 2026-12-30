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

### Memory and replay

`stream_series` assigns edits to groups in series order. It waits for the
workers to finish a batch before dropping its patch data. The next batch
size depends on the number of file edits and input bytes in the previous
one. It targets at most 256 MiB of patch data and caps the batch at
32,768 patches. This is an estimate: a single large patch or a sudden
increase in patch sizes can still take more memory.
Each group retains file contents, modes and any requested backups across
batches.

Workers take one group at a time because neighboring files can have
very different edit costs. For each batch, `Tasks.Limited` caps the
apply loop at the smaller of the requested worker count and the number
of patches divided by eight, rounded up. Blood 0.0.25 runs up to 64
workers per parallel loop. Readers can look up unchanged path names
in the map from the previous batch. The scheduler resolves new paths
and renames in series order.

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

For text edits on files of at least 8 KiB, `defer_edits` keeps
ranges of the original bytes and a buffer of inserted text. It replaces
the list of ranges only after every hunk matches. An exact match can
span ranges. If a boundary could hide a better match, bquilt assembles
the file and retries. Renames and requested backups also need the full
file. A single worker can carry ranges across batches and discard them
after a successful dry run. With several workers, a worker combines
edits only when a file has multiple actions in its batch. It assembles
the result before the next batch can hand the file to another worker.

On Linux, when at least 256 patches and 32 workers are requested, bquilt
temporarily duplicates the working directory descriptor at a high number.
This lets the kernel grow the descriptor table before workers start
opening files together. A low descriptor limit simply skips this step.

For 4,096 or more selected patches, `tune_heap` asks glibc to grow its
arenas in larger steps to reduce page faults and allocator contention.
It leaves the settings alone if `GLIBC_TUNABLES`, `MALLOC_MMAP_THRESHOLD_`,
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

Keep the series, patches and working files stable while a command runs.
bquilt can finish a read as soon as it has the file size reported by
`fstat`. It does not lock the tree against edits by other processes.

Paths, patch text and file contents stay as bytes. The
[filesystem layer](../src/patch/files.blood) resolves parent directories
relative to an open directory descriptor and rejects symlink traversal.
On Linux it can resolve a parent in one `openat2` call with
`RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS`. For rapid saves it can reuse the
root filesystem type when `RESOLVE_NO_XDEV` confirms the lookup stayed on
the same mount. Across mounts it checks the actual destination directory.
If `openat2` is unavailable or a parent is missing, bquilt walks the
components with `O_NOFOLLOW`, creating directories only when requested.
It writes a replacement beside its destination and renames it into place,
so other hard links still point to the original inode.

Rapid push writes new names in a rename group first. For a rename to
a new path, removing the source is the last step. When several existing
paths change, bquilt keeps a temporary hard link to each original except
the last. If a link or save fails, it tries to undo the group's changes
in reverse order with the original inodes. A failed restore, cleanup
error or interruption can leave a `.bquilt.keep.*` link beside the
original. Rolling back a new file can leave empty parent directories.
If any target path component starts with `.bquilt.`, one writer handles
the saves. A live temporary file could otherwise block a new directory
or be replaced by another writer.

Rapid push interleaves groups during saving to spread writes across
directories. It uses at most four concurrent writers on Btrfs and 64
elsewhere, subject to the requested worker count. For parallel Btrfs
saves, bquilt divides the groups into up to eight strips per writer.
After a successful apply it can batch up to eight adjacent single-file
groups from the same directory within a strip. Partial saves and strips
of length one use single-group runs.
Runs with the same parent path go to one writer, including
directories connected by renames. This can serialize a whole push.
The scheduler compares path bytes, so it cannot identify aliases
through bind mounts. If a write fails, writers still attempt the
remaining files. bquilt reports the first error in the original
interleaved order.

For at least 4,096 groups, four independent Btrfs lanes and a worker
pool wide enough to run four writers,
[`placement.blood`](../src/rapid/placement.blood) tries to keep the
writers on cores that share one L3 cache. The dispatching thread calls
`sched_getcpu` and checks that Linux reports `cache/index3` as a unified
level-three cache. It intersects `shared_cpu_map` with its allowed CPUs
and uses `topology/core_cpus` to count physical cores. SMT siblings count
once. A missing attribute, a mask wider than 1,024 bits or fewer than
four available cores in that cache disables the hint.

Each writer checks that the proposed mask fits its own affinity before
calling `sched_setaffinity(0, ...)`. It claims directory lanes with a
relaxed atomic fetch-add. Only the lane index needs to be unique: the
inputs are immutable and the task join publishes the error ranks.
On exit the writer tries to restore its previous mask if the current
mask still matches the hint. Affinity failures do not fail a save.
Parsing and applying use the original worker pool.

On Btrfs, exchanging a nonempty regular file with its replacement avoids
starting writeback under the directory lock. If cleanup fails after an exchange,
bquilt tries to put the original back. Ordinary rename handles
filesystems without exchange support. Atomic replacement covers one path;
an I/O failure during a parallel save can leave some files updated before
the applied list changes.

## Distribution

CI builds once per architecture and runs that binary to generate manuals
and completions. [`packaging/linux.sh`](../packaging/linux.sh) builds
the DEB and invokes [`bquilt.spec`](../packaging/bquilt.spec) for the
RPM. Both packages use the same archive and add command and manual
symlinks. On a release tag, CI compares both rebuilt executables with
the SHA-256 hashes in the signed tag before publishing the packages
and their provenance. See [Contributing](../CONTRIBUTING.md#releases).
