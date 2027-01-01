# Compatibility and reference tests

bquilt implements the [quilt commands and parallel push](cli.md#commands)
in Blood. The differences below matter when exchanging stacks or relying
on the behavior of a particular version.

## GNU quilt 0.69

- Configuration files support assignments, quoting, variable expansion,
  defaults, `export`, `unset` and simple guards. bquilt does not run shell
  commands from a configuration file. Use `--quiltrc` for relative paths.
- `setup` reads series files and interprets supported RPM and shell recipe
  directives. It does not execute arbitrary build scripts or shell filters.
  The `obs` spec filter is built in. Links from an unpacked tree to an
  external patch source are read-only to keep writes in the working tree.
- A quilt series entry can use [`-d DIR`](cli.md#patches-in-a-subdirectory)
  to apply a patch below the stack root. The directory must exist when
  `push` starts. bquilt rejects `-d` in `QUILT_PATCH_OPTS` so replay
  always uses the directory recorded in the series. GNU quilt 0.69
  can lose track of a relative patch path when it changes directories.
- If `delete` cannot read a backup directory, bquilt keeps the patch in
  both the series and `.pc/applied-patches`. GNU quilt can drop the
  applied entry before restoring the files. Fix permissions and retry
  `delete`. This accounts for all four differences in
  [the GNU command tests](#reference-tests).
- `push` and `fold` refuse changes to the series, patch sources or stack
  metadata so that the original patch remains available for `pop`.
  Forced folds run without interactive prompts. Quilt uses a zero-length
  backup for a missing file. When the patch lacks creation metadata, an
  originally empty file can be indistinguishable from a missing one.
  bquilt uses Git object IDs, explicit modes and renames to restore empty
  originals that GNU quilt can remove during `pop`.
- Patch updates use atomic replacement to protect other hard links. Refresh
  refuses to overwrite another patch or a tracked working file through a
  shared source or backup path. It also refuses whitespace stripping when
  a newer patch shadows the file.
- In 0.1.5, [late file tracking](cli.md#track-a-file-after-editing),
  [executable-bit recording](cli.md#record-executable-changes),
  [selective refresh](cli.md#refresh-selected-patches),
  [adjacent folding](cli.md#combine-adjacent-patches) and
  [per-push rejects](cli.md#collect-rejects-from-one-push) require explicit
  bquilt options. `refresh --preview` and `header -e --template FILE`
  are also bquilt extensions. `header -e --dep3` uses a built-in template;
  Debian ships a similar extension to GNU quilt. Check Git mode lines before
  refreshing such patches with GNU quilt 0.69: it can omit them.
- `check`, `reorder`, `doctor`, `recover`, `push --until-failure`,
  `push --threads` and `push --transactional` are bquilt extensions.
  Successful quilt pushes still produce version 2 stacks.
  Leave GNU quilt idle during reordering and until any interrupted
  transaction has been recovered. It ignores bquilt's lock and journal.
  If you tested a development build, finish recovery with the build that
  created the journal. The format changed during 0.1.4 development.
  Both bquilt workflows reserve `.bquilt-journal` as a top-level patch
  name or directory. Rename any such patch with GNU quilt before switching.
- On Linux, Git's `120000` symlink mode and the reported `120777`
  describe the same file type. `pop` checks a link's target bytes and
  treats a substituted file or edited link as a local change.
- `mail` rejects conflicting delivery modes and refuses to send without
  recipients. Use `--mbox FILE` to review messages before delivery.

## rapidquilt 0.7.1

- Git can create or delete an empty file using mode metadata alone. bquilt
  honors those changes even without a text hunk. For binary changes, a
  zero Git object ID denotes an absent file.
- With fuzz, ignored context can extend before the first line. bquilt edits
  the lines that actually matched. In this case rapidquilt 3f0242a can
  replace the following line or panic.
- A reverse rename moves the file back to its original name. If neither
  name exists, bquilt reports a missing source and leaves both names absent.
- Rapid push writes a new rename destination before removing the source.
  If several existing paths change, bquilt needs permission to create
  temporary hard links so it can restore the original inodes on failure.
  rapidquilt can lose the source on a failed destination write, even
  with backups requested. See [recovery limits](architecture.md#failure-and-recovery).
- If a reverse edit removes a newline, the next patch sees the joined line
  even when both edits run in a single push. rapidquilt can retain the old
  line boundary until the file is reopened.
- When resuming, bquilt separates the new entry from an unterminated last
  line in `.pc/applied-patches` so the two names stay distinct.
- `--mmap` accepts empty files without requesting a zero-length mapping.
  Keep the inputs unchanged during a mapped run.
- Patch targets must be relative to the working tree. bquilt refuses parent
  traversal, symlinks in parent directories and targets under `.pc/` to
  protect files outside the tree and quilt's bookkeeping.
- A file-type mismatch reports the expected mode first. rapidquilt 3f0242a
  interchanges the two modes in that message.
- bquilt rejects invalid numbers for fuzz and strip counts so a typo cannot
  silently select a different patch target. Git binary hunks and delta
  results are limited to 256 MiB each.

## Reference tests

We tested both 0.2.0 executables from [CI run 53124151796](https://github.com/plusky/bquilt/actions/runs/53124151796)
on ARM64 natively and x86_64 under QEMU. The [benchmark report](benchmarks-0.2.0.md)
lists the executable hashes.

GNU quilt 0.69 (`cf91eb1`) passed all 1,371 command checks in 60 suites.
Each bquilt 0.2.0 executable passed **1,367/1,371** checks and **59/60**
suites. The unmodified runner reports four failures in `delete.test`
for a single failed pop:

| Line | Command | What bquilt does |
|---|---|---|
| 77 | `delete test3` | Reports the unreadable backup before announcing removal. |
| 88 | `applied` | Still lists `test3`. |
| 94 | `delete` | Restores the files and deletes the patch after permissions are fixed. |
| 97 | `delete test3` | Reports an empty series because the retry succeeded. |

Separate recovery tests check the working files, backups and applied log
after failure and retry. Both implementations passed all 38 checks in the
optional GNU `patch-wrapper.test`, using GNU's wrapper for that test.
The disabled `basedir.no-test` is outside those totals. Both bquilt
0.2.0 executables passed 14/14 checks. We last ran this test with
GNU quilt in the 0.1.3 comparison, when it passed 13/14.

On each architecture we tested two mixed GNU quilt and bquilt stacks,
retrying `delete` after correcting file permissions. We also interrupted
`push --transactional`, verified that recovery refused to overwrite a
subsequent edit, recovered the original prefix and popped it with GNU
quilt.

The [rapidquilt fixtures](https://github.com/openSUSE/rapidquilt/tree/3f0242a/testdata)
cover 15 parsing cases, 59 application cases and 13 series. All 87 passed
on both architectures. For the parsing cases we compared dry-run
diagnostics and checked that the input trees stayed unchanged. ARM64
also ran the internal parser tests. In the CLI checks, 39 successful
pushes round-tripped through `upgrade` and `pop`, and 20 expected
failures preserved the inputs. We compared output and diagnostics
against an independently built rapidquilt. In 32 reject scenarios per architecture
we checked exit status, output, backups, rejects and the resulting tree.
We allowed parallel progress lines to arrive in a different order, as
they did between rapidquilt runs. The upstream Rust suite passed 88/88
tests on that reference checkout.

For 0.2.0, the [Debian profile](cli.md#check-debian-patches) matched
cached `dpkg-source -x` 1.22.22 results for all 144 source packages
on each architecture: 24 applied and 120 failed. The cases varied
context, direction, offsets, line endings, target paths and series
options. This comparison covers patch application; it cannot predict
whether the package will build.

### Additional 0.1.5 coverage

On each architecture we also ran 2,100 generated push/pop cases and
16 mixed GNU quilt and bquilt stacks. We pushed the longer prefix
after `reorder --apply` and popped it with GNU quilt.

On each packaged executable, 697 commands exercised the eight
[0.1.5 extensions](https://github.com/plusky/bquilt/blob/v0.1.5/README.md#new-in-015), including plain and gzip
patches, editor cancellation, retries and GNU quilt replay. We checked
all 38 manual pages and tested completions in Bash, Zsh and Fish.

## Blood verification

For 0.2.0, [CI](https://github.com/plusky/bquilt/actions/runs/53124151796)
ran 364 tests in development, release and guarded builds on each
architecture. See the [test suite profiles](benchmarks-0.2.0.md#test-suite-profiles)
for the cost of running the release tests on ARM64.

For 0.1.5, [CI](https://github.com/plusky/bquilt/actions/runs/52848315586)
ran 358 tests in development, release and guarded builds on each
architecture. On ARM64 five guarded properties each passed 1,024 cases.
All 358 tests also passed there in guarded release builds
with guards on either side of the allocation, with AddressSanitizer
and with UndefinedBehaviorSanitizer. ThreadSanitizer covered 97 targeted
tests. See the [test suite profiles](benchmarks-0.1.5.md#test-suite-profiles).

On ARM64 we compared 256 reversible pushes on Btrfs and tmpfs and
checked 24 reorderings against an independent model and GNU quilt.
We interrupted transactional push at 68 points and recovery at 40,
then checked the restored stack. At 86 more interruption points during
selective refresh, we inspected patch sources and verified recovery,
retry, pop and replay at zero fuzz. Separate tests exercised inherited
permissions, modification times, interrupted temporary files and the
fallback when the filesystem cannot create unnamed probe files.

The [CPU map tests](../src/rapid/placement_tests.blood) run without a
specific cache topology. We last ran the ARM64 trace tests for 0.1.3.
The 24 cases used synthetic sysfs data to cover missing topology,
SMT siblings, small worker pools and denied affinity calls. Three additional
tests checked that a writer rejects a wider mask, restores its original mask
and respects an intervening change. See [writer placement](architecture.md#placing-btrfs-writers)
for the conditions and limits.

For 0.1.2 a separate guarded test checked all 18,434 layouts of one to
ten groups split between two directories at every strip count. It checked
the batch boundaries and that every group and error rank occurred once.

For 0.1.1 we tested the matcher in a separate build with Blood contracts
on byte bounds and offsets. A direct scan checked nearby matches in
227,316 cases: up to eight lines drawn from two values, one- or two-line
patterns, every target and cursor up to that target, and both fixed and
movable hunks. Blood's VM ran 1,024 generated cases against the line
index and cursor.

Blood's [`verify`](https://github.com/anomalyco/blood/tree/v0.0.25/pkg/verify)
explored all 13,966 states of a small [scheduler model](architecture.md#parallel-push).
It checked path grouping, edit order and when streaming must fall back
to the full scheduler. The model covered up to three file actions on
three names, including a non-UTF-8 name, with every patch boundary.
It caught all three deliberately introduced errors. The result applies
to this finite set of inputs. It excludes thread interleavings and I/O.
