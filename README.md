# bquilt

[![CI](https://github.com/plusky/bquilt/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/plusky/bquilt/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/plusky/bquilt)](https://github.com/plusky/bquilt/releases/latest)
[![BloodPkg](https://bloodpkg.org/badge/plusky/bquilt.svg)](https://bloodpkg.org/pkg/plusky/bquilt/)

bquilt manages patch stacks and applies large patch series in parallel.
It implements the commands of [GNU quilt](https://savannah.nongnu.org/projects/quilt/)
and the parallel `push` of [rapidquilt](https://github.com/openSUSE/rapidquilt)
in [Blood](https://github.com/anomalyco/blood). Both workflows run without
an installed copy of either tool.

Use `bquilt new` to start a patch, `bquilt push` to apply the next one,
or `bquilt --rapid push -a` to apply a whole series in parallel.
See the [CLI guide](docs/cli.md) for worked examples, the
[architecture](#architecture) for how `push` works and the
[benchmarks](#benchmarks) for time and memory comparisons.

## Install

Download one Linux build and its matching `.sha256` file from the
[latest release](https://github.com/plusky/bquilt/releases/latest).
Each includes the binary, 34 manual pages and Bash, Zsh and Fish completions.

| `uname -m` | openSUSE / Fedora | Debian / Ubuntu | Tar archive |
|---|---|---|---|
| `x86_64` | `.x86_64.rpm` | `_amd64.deb` | `-linux-x86_64.tar.gz` |
| `aarch64` | `.aarch64.rpm` | `_arm64.deb` | `-linux-arm64.tar.gz` |

All release builds use `BLOOD_CPU=generic` for portability across CPUs
of the same architecture. The RPM, DEB and tar archive for each
architecture contain the same executable. They require glibc with
`DT_RELR` support (glibc 2.36 or a distribution backport). For older
systems, see [Build](#build).

### RPM or DEB

Both packages install `/usr/bin/bquilt` and the symlinks `quilt` and
`rapidquilt`. They conflict with the original packages. To keep another
implementation installed, use the [tar archive](#tar-archive).

In a directory containing just the downloaded package and its checksum,
verify the download, then run the command for your distribution:

```sh
sha256sum -c ./*.sha256

# openSUSE
sudo zypper install ./bquilt-*.rpm
# Fedora
sudo dnf install ./bquilt-*.rpm
# Debian or Ubuntu
sudo apt install ./bquilt_*.deb
```

The standalone RPM has no embedded RPM signature. Before accepting
the package manager's prompt, verify the release provenance with
[GitHub CLI](https://cli.github.com/) (replace the filename and tag
for your download):

```sh
gh attestation verify bquilt-0.1.2-1.aarch64.rpm -R plusky/bquilt \
  --source-ref refs/tags/v0.1.2 --signer-workflow plusky/bquilt/.github/workflows/ci.yml
```

The same check works for a DEB or tar archive. Each release also includes
`SHA256SUMS` for the six builds and the signed `provenance.jsonl` bundle.
Starting with 0.1.1, the signed tag also records the SHA-256 hashes of
the two executables. CI checks those hashes before publishing.

### Tar archive

Install `bquilt` and its manuals for your account:

```sh
sha256sum -c bquilt-*.tar.gz.sha256
tar -xzf bquilt-*.tar.gz
cd bquilt-*-linux-*/
install -Dm755 bquilt "$HOME/.local/bin/bquilt"
install -Dm644 -t "$HOME/.local/share/man/man1" share/man/man1/*.1
export PATH="$HOME/.local/bin:$PATH"
bquilt --version
```

Keep `$HOME/.local/bin` on your `PATH` in future shells.

### Manuals and shell completions

Use `man bquilt` for an overview or `man bquilt-push` for the two push
workflows. The binary can also generate the pages without installing them:

```sh
bquilt man | man -l -
bquilt man refresh | man -l -
bquilt man --list
```

The RPM and DEB install the completion scripts system-wide. For a tar
install, run the matching command from the extracted directory:

```sh
# Bash (with bash-completion)
install -Dm644 share/bash-completion/completions/bquilt \
  "$HOME/.local/share/bash-completion/completions/bquilt"
# Zsh
install -Dm644 share/zsh/site-functions/_bquilt \
  "$HOME/.local/share/zsh/site-functions/_bquilt"
# Fish
install -Dm644 share/fish/vendor_completions.d/bquilt.fish \
  "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/bquilt.fish"
```

For a local Zsh install, put `fpath=("$HOME/.local/share/zsh/site-functions" $fpath)`
before `compinit` in `.zshrc`. Start a new shell to load completions.
For a source build, `bquilt completions bash`, `bquilt completions zsh`
and `bquilt completions fish` write the corresponding scripts to stdout.

## Usage

`bquilt push` detects the workflow. A `patches/series` stack normally
uses quilt; a top-level `series` normally selects rapidquilt. The names
`quilt` and `rapidquilt` select their respective workflows. An explicit
`--quilt` or `--rapid` before the command takes precedence over both.
See [workflow selection](docs/cli.md#workflow-selection) for the full order.

### Quilt

```sh
bquilt new fix-build.patch
bquilt add Makefile
# Edit Makefile, then review and record the change.
bquilt diff
bquilt refresh
bquilt pop
bquilt push
```

Quilt mode keeps a backup for every changed file and records version 2
metadata in `.pc/`. The default maximum fuzz is two lines. A failed
patch leaves the last successful patch on top. `push --leave-rejects`
keeps rejects, and `push -f` keeps successful hunks and marks the patch
for refresh. Use `--merge` or `--merge=diff3` to merge overlapping changes.

See the [command reference](docs/cli.md#commands) or run `bquilt COMMAND -h`
for syntax. `--quiltrc FILE` selects a configuration
file and `--quiltrc -` disables configuration files. Quilt settings include
`QUILT_PC`, `QUILT_PATCHES`, `QUILT_SERIES`, and `QUILT_<COMMAND>_ARGS`.
Settings recorded in the tree take precedence over patch and series locations
from the environment.

Some operations need standard Linux tools: GNU diffutils and coreutils
(`pwd`, `date`) for diffs, `diffstat` for statistics, `grep` for searches,
Graphviz for rendering and reduction, an editor for interactive edits,
and a sendmail transport for `mail --send`. Archives and compressed
patches use `tar`, `gzip`, `bzip2`, `xz`, `lzip` and `zstd` as needed.
Install `bsdtar` for archives containing links and for ZIP or 7z files.

### Parallel push

```sh
bquilt --rapid push --dry-run -a       # Check the whole series
bquilt --rapid push                    # Apply the next patch
bquilt --rapid push 3                  # Apply up to three more
bquilt --rapid push fix-build.patch    # Apply through a named patch
bquilt --rapid push -a -b always --backup-count all
```

In rapid mode, bquilt reads `series` and `patches/` in the working directory.
Use `-d DIR` to select the working tree and `-p DIR` to select the patch
directory. Each series entry can specify a strip count (`-p1` by default)
and `-R` for reverse application.

bquilt supports unified diffs, Git binary patches, renames, mode changes
and symlinks. `-F N` allows up to N lines of fuzz; `-A multiapply` reports
hunks that match in more than one place. `--threads N` overrides
`RAPIDQUILT_THREADS`. `RAPIDQUILT_WRITE_BUFFER_SIZE` sets the write buffer
size in bytes. See `bquilt --rapid push --help` for all options.

On a hunk failure, bquilt writes `.rej` files, saves changes through the
last successful patch and exits with status 1. It skips a reject if its
parent directory does not yet exist. `.pc/applied-patches` records
where to resume. By default, bquilt saves backups for the last 100 successful
patches only on failure. Use `-b always --backup-count all` if you need to
save the whole series. Choose quilt mode from the start for a reversible
stack with a versioned database.

## Architecture

One executable handles both workflows. For `push`, bquilt checks for an
explicit flag, then a `quilt` or `rapidquilt` executable name, then
[detects the workflow](docs/cli.md#workflow-selection).
Both paths share a byte-oriented patch parser, hunk matcher and filesystem
operations. They differ in how they schedule work and keep backups.

```mermaid
flowchart TD
    cli["push: select workflow"]
    cli -->|Quilt| stack["Read the next patch"]
    cli -->|Rapid| series["Read unapplied patches in batches"]
    stack --> stage["Stage one patch in memory"]
    series --> groups["Apply independent path groups in parallel"]
    stage --> quilt["Back up originals and save the patch"]
    groups --> rapid["Save through the last successful patch"]
    quilt --> log["Update .pc/applied-patches"]
    rapid --> log
```

**Quilt** repeats this cycle one patch at a time. The backups let `pop`
restore the previous version and give `refresh` a baseline for local edits.

**Rapid** keeps each file's edits in series order. For example, if two
patches edit `a.c` and a third edits `b.c`, a worker can process `b.c`
while another applies both edits to `a.c`. A rename connects the two
paths. If it joins groups already processed independently, bquilt replays
the series before saving. `--dry-run` skips all writes.

The [filesystem policy](docs/architecture.md#shared-file-operations)
separates CPU work from writes. A rapid push with `--threads 16` can
apply edits on 16 workers but saves with at most four writers on a
Btrfs root. XFS and tmpfs can use all 16. The destination mount
determines how each file is replaced, even across a bind mount.

The [architecture guide](docs/architecture.md) covers
[CPU pinning and SMT](docs/architecture.md#cpu-pinning-and-worker-counts),
[memory use](docs/architecture.md#memory-and-replay),
[Btrfs writeback](docs/architecture.md#why-btrfs-uses-rename_exchange)
and [recovery after a failed save](docs/architecture.md#failure-and-recovery).

## Build

Use [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25)
and Clang 16 or newer. Linux builds use `renameat2` and `mallopt`
from glibc 2.28 or newer. From the repository root:

```sh
export BLOOD_CPU=generic
blood test --engine native
blood build bquilt.main --release --opt 3 -o ./bquilt
./bquilt --version
```

The `BLOOD_CPU` setting matches the x86_64 and ARM64 release builds
and avoids relying on optional CPU instructions.

## Benchmarks

We compared the native Linux release builds of bquilt 0.1.2 with
[rapidquilt 0.7.1](https://github.com/openSUSE/rapidquilt/tree/3f0242a)
on two systems. We built rapidquilt natively on ARM64 and cross-compiled
it for x86_64. Each run kept the source, patches and working copy on the
same filesystem.

- **x86_64 bare metal:** two AMD EPYC 9354s, 64 cores with SMT. Btrfs
  on SATA SSD RAID1, XFS on NVMe RAID10, and tmpfs.
- **ARM64 KVM guest:** 128 ThunderX2 vCPUs. Btrfs with `compress=zstd:1`
  on a virtual disk, and tmpfs.

bquilt had a lower median elapsed time in **40/40 configurations** and
finished first in **167/168 pairs**. On the 67,062-patch Linux 6.4 series
it took 7.2–53.7% less time by median across 36 configurations.

| Host | Filesystem | Workers | bquilt | rapidquilt |
|---|---|---|---:|---:|
| x86_64 | Btrfs | 8 cores, 8 threads | 1.432 s | 1.544 s |
| x86_64 | Btrfs | 8 cores, 16 threads | 1.339 s | 1.583 s |
| x86_64 | XFS | 64 pinned | 0.491 s | 0.607 s |
| ARM64 | Btrfs | 16 pinned | 5.061 s | 8.360 s |
| ARM64 | tmpfs | 64 pinned | 0.629 s | 1.165 s |

These are medians of four runs per tool on hard-linked kernel trees.
rapidquilt won one eight-worker x86_64 Btrfs pair by 13 ms. In a
[separate repeat](docs/benchmarks-0.1.2.md#btrfs-with-eight-workers)
there, bquilt won 10 of 12 rounds, with a 2.7% lower median. In an
[earlier comparison of 0.1.1](docs/benchmarks.md#writer-scheduling)
on those eight cores, bquilt took 1.603 seconds on Btrfs and rapidquilt
took 1.589.

In [19 further sets on those eight cores](docs/benchmarks-0.1.2.md#limiting-affinity-to-the-writers),
the published 0.1.2 binary had a lower median than rapidquilt in every
set and won **208/228 pairs**. Its largest loss was 161 ms.

In 22 separate kernel comparisons, **median peak RSS was 34–59% lower**
with bquilt (0.84–1.36 vs 1.77–2.33 GiB). On ARM64 tmpfs, bquilt had up
to 3.1 times as many minor faults with one worker and 3.9% more voluntary
context switches with 16 on a full push. On x86_64 tmpfs and XFS,
64-worker pushes used [more CPU time](docs/benchmarks-0.1.2.md#linux-profiles)
despite finishing sooner.

On the 2,000-patch synthetic series on Btrfs, bquilt finished first in
all 24 pairs. With `--threads 64`, median times were 43 vs 70 ms on
x86_64 and 108 vs 175 ms on ARM64.

Every `push -a -F0` started from a fresh tree. Timings include process
startup and writes through exit. Setup and verification were outside the
timer. All 2,204 synthetic paths and 88,521 kernel paths matched,
including modes, symlinks and `.pc/`. bquilt also created one empty
file requested by a Git patch, checked separately.

See the [full benchmark results](docs/benchmarks-0.1.2.md) for worker
counts, CPU placement, ranges, memory, faults, context switches and
[reproduction instructions](docs/benchmarks-0.1.2.md#timing-and-verification).

## Compatibility notes

### GNU quilt 0.69

- Configuration files support assignments, quoting, variable expansion,
  defaults, `export`, `unset` and simple guards. bquilt does not run shell
  commands from a configuration file. Use `--quiltrc` for relative paths.
- `setup` reads series files and interprets supported RPM and shell recipe
  directives. It does not execute arbitrary build scripts or shell filters.
  The `obs` spec filter is built in. Links from an unpacked tree to an
  external patch source are read-only to keep writes in the working tree.
- A quilt series entry can use [`-d DIR`](docs/cli.md#patches-in-a-subdirectory)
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
  refuses whitespace stripping when a newer patch shadows the file.
- `mail` rejects conflicting delivery modes and refuses to send without
  recipients. Use `--mbox FILE` to review messages before delivery.

### rapidquilt 0.7.1

- Git can create or delete an empty file using mode metadata alone. bquilt
  honors those changes even without a text hunk. For binary changes, a
  zero Git object ID denotes an absent file.
- With fuzz, ignored context can extend before the first line. bquilt edits
  the lines that actually matched. In this case rapidquilt 3f0242a can
  replace the following line or panic.
- A reverse rename moves the file back to its original name. If neither
  name exists, bquilt reports a missing source and leaves both names absent.
- A rename to a new path writes the destination before removing the
  source. For a reused path, bquilt keeps the original inode available
  for rollback. rapidquilt can lose the source on a failed destination
  write, even with backups requested.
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

GNU quilt 0.69 (`cf91eb1`) passed all 1,371 command checks in 60 suites.
The packaged bquilt 0.1.2 executables each passed **1,367/1,371** checks and
**59/60** suites, on ARM64 natively and x86_64 under QEMU. The unmodified
runner reports four failures in `delete.test` for a single failed pop:

| Line | Command | What bquilt does |
|---|---|---|
| 77 | `delete test3` | Reports the unreadable backup before announcing removal. |
| 88 | `applied` | Still lists `test3`. |
| 94 | `delete` | Restores the files and deletes the patch after permissions are fixed. |
| 97 | `delete test3` | Reports an empty series because the retry succeeded. |

Separate recovery tests check the working files, backups and applied log
after failure and retry. Both implementations passed all 38 checks in the
optional GNU `patch-wrapper.test`, using GNU's wrapper for that test.
The disabled `basedir.no-test` is outside those totals. Run separately,
it passed 14/14 checks with bquilt and 13/14 with GNU quilt.

The [rapidquilt fixtures](https://github.com/openSUSE/rapidquilt/tree/3f0242a/testdata)
cover 15 parsing cases, 59 application cases and 13 series. All passed
with bquilt. In a separate CLI check, 39 successful pushes round-tripped
through `upgrade` and `pop`, and 20 expected failures preserved the
inputs. We also compared series output and diagnostics against an
independently built rapidquilt. In 32 reject scenarios per architecture
we checked exit status, output, backups, rejects and the resulting tree.
We allowed parallel progress lines to arrive in a different order, as
they did between rapidquilt runs. The upstream Rust suite passed 88/88
tests on that reference checkout.

### Blood verification

For 0.1.2 we ran 219 tests in development, release and guarded builds
on each architecture. Five guarded properties each passed 1,024 cases.
A separate guarded test checked all 18,434 layouts of one to ten groups
split between two directories at every strip count. It checked the
batch boundaries and that every group and error rank occurred once.

For 0.1.1 we tested the matcher in a separate build with Blood contracts
on byte bounds and offsets. A direct scan checked nearby matches in
227,316 cases: up to eight lines drawn from two values, one- or two-line
patterns, every target and cursor up to that target, and both fixed and
movable hunks. Blood's VM ran 1,024 generated cases against the line
index and cursor.

Blood's [`verify`](https://github.com/anomalyco/blood/tree/v0.0.25/pkg/verify)
explored all 13,966 states of a small [scheduler model](docs/architecture.md#parallel-push).
It checked path grouping, edit order and when streaming must fall back
to the full scheduler. The model covered up to three file actions on
three names, including a non-UTF-8 name, with every patch boundary.
It caught all three deliberately introduced errors. The result applies
to this finite set of inputs. It excludes thread interleavings and I/O.

## Contributing

See the [architecture guide](docs/architecture.md) for a source map,
[CONTRIBUTING.md](CONTRIBUTING.md) for tests and releases, and
[SECURITY.md](SECURITY.md) for private vulnerability reports.

## Licence

MIT. Derived from rapidquilt, copyright (c) 2018 Michal Srb. See `LICENSE`.
