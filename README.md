# bquilt

[![CI](https://github.com/plusky/bquilt/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/plusky/bquilt/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/plusky/bquilt)](https://github.com/plusky/bquilt/releases/latest)
[![BloodPkg](https://bloodpkg.org/badge/plusky/bquilt.svg)](https://bloodpkg.org/pkg/plusky/bquilt/)

Manage a reversible patch stack or apply thousands of patches in parallel.
bquilt implements all 31 [GNU quilt](https://savannah.nongnu.org/projects/quilt/)
commands and [rapidquilt](https://github.com/openSUSE/rapidquilt)'s parallel
`push` in one [Blood](https://github.com/anomalyco/blood) executable.
Neither tool needs to be installed.

## What bquilt adds

| Task | Command | What happens |
|---|---|---|
| [Check a series in CI](#check-a-stack-before-pushing) | `bquilt check --strict --json` | Simulates unapplied patches and fails on warnings or errors. |
| [Explain a failed hunk](#work-past-a-failed-patch) | `bquilt check --explain fix.patch` | Shows the expected location, nearby lines and earlier edits. |
| [Find the first failure](#work-past-a-failed-patch) | `bquilt check --prefix` | Lists how far a push would get and which later patches could move ahead. |
| [Reorder automatically](docs/cli.md#reorder-the-remaining-series) | `bquilt reorder` | Previews the order. Add `--apply` to verify it and rewrite only the series file. |
| [Keep parallel pushes reversible](#choose-how-to-apply-an-editable-series) | `bquilt --quilt push -a --threads 8` | Stages independent patches in parallel and keeps each step reversible with `pop`. |
| [Roll back a failed push](docs/cli.md#recover-an-interrupted-push) | `bquilt --quilt push -a --transactional` | Journals a serial push and attempts to undo it on failure. |
| [Inspect a stack](docs/cli.md#inspect-stack-health) | `bquilt doctor --json` | Reports broken metadata, missing backups and interrupted operations. |
| [Undo an interrupted transaction](docs/cli.md#recover-an-interrupted-push) | `bquilt recover` | Restores files and stack metadata from the journal. Use the build that started the push. |

`check`, `doctor` and the default `reorder` are read-only. Before applying
a proposed order, review dependencies across files that bquilt cannot infer.

### New in 0.1.5

| Task | Start with | Next step |
|---|---|---|
| [Track a file after editing](docs/cli.md#track-a-file-after-editing) | `bquilt add --from original file` | Review the diff, repeat with `--apply`, then refresh. Use `--new` only for a new file: `pop` removes it. |
| [Record a chmod](docs/cli.md#record-executable-changes) | `bquilt add script` before `chmod +x script` | Run `bquilt refresh --record-exec --preview`, then omit `--preview` to save. |
| [Refresh selected patches](docs/cli.md#refresh-selected-patches) | `bquilt check --refresh-plan` | `bquilt push -a --refresh-only fix.patch` keeps other patches intact. |
| [Separate this run's rejects](docs/cli.md#collect-rejects-from-one-push) | `bquilt push -a --rejects-to run-1` | Inspect the failed hunks and JSON manifest. |
| [Combine adjacent patches](docs/cli.md#combine-adjacent-patches) | `bquilt fold --next --headers=both` | Review the combined diff and series change, then repeat with `--apply`. |
| [Seed an empty header](docs/cli.md#start-a-patch-header) | `bquilt header -e --dep3` | Use `--template FILE` for project-specific text. |
| [Check Debian patch assumptions](docs/cli.md#check-debian-patches) | `QUILT_PATCHES=debian/patches bquilt check --profile=dpkg-source` | Review the warnings before running the package build. |
| [Try omitting a patch](docs/cli.md#try-omitting-the-next-patch) | `bquilt check --omit-next` | Inspect the remaining series without editing it. |

## Install

Download a [Linux release](https://github.com/plusky/bquilt/releases/latest)
for **x86_64** or **ARM64** and its `.sha256` file. The binaries require
glibc 2.36 or a distribution backport of `DT_RELR`.

- **RPM or DEB:** installs `bquilt`, `quilt` and `rapidquilt`. These
  packages conflict with the original tools.
- **Tar archive:** use this to keep the original tools installed or to
  install without root.

See the [installation guide](docs/install.md) for verification and package
commands. Each build includes **38 man pages** and
[Bash, Zsh and Fish completions](docs/install.md#manuals-and-shell-completions).
The executable can generate them even outside a patch tree:

```sh
bquilt man --list             # List the 37 command pages
bquilt man check | man -l -   # Read one without installing it
bquilt completions bash       # Print the script; also accepts zsh or fish
```

## Usage

### Edit a patch stack

Use quilt mode when you want to review, refresh or undo individual
patches. Add each file **before** editing it.
If you already edited a file, ordinary `add` will save the edited bytes
as the original. Use [an explicit original](docs/cli.md#track-a-file-after-editing)
in that case.

```sh
bquilt new fix-build.patch
bquilt add Makefile
# Edit Makefile, then:
bquilt diff
bquilt refresh
bquilt pop                   # Undo the patch
bquilt push                  # Reapply it
```

For a patch relative to a [subdirectory](docs/cli.md#patches-in-a-subdirectory),
put `fix.patch -p1 -d src` in `patches/series`. Both `push` and `refresh`
use the recorded directory.

### Check a stack before pushing

Run `check` on a quilt or rapid stack to inspect offsets, fuzz, ambiguous
matches and possible dependencies. A reverse match can flag a change
that is already upstream.

```sh
bquilt check --strict --report
bquilt check --strict --json > ../stack-report.json   # For CI
bquilt doctor --json > ../stack-health.json          # Metadata and backups
```

The [report](docs/cli.md#check-a-series-before-pushing) distinguishes a
failed patch from later patches blocked by it. Use `--fuzz=0` to require
all context lines to match. Add `--strict` to fail on any warning,
including offsets and ambiguous matches.

### Work past a failed patch

```sh
bquilt check --prefix                # How far would push get?
bquilt check --explain fix-build.patch
bquilt reorder                       # Preview a longer applicable prefix
```

`bquilt push --until-failure` is another spelling of `check --prefix`.
Both are read-only. For example, if `fix-build.patch` fails on `Makefile`,
`reorder` can move a clean documentation patch ahead of it. An edit that
also touches `Makefile` stays behind it. Check for dependencies across
files, then use [`bquilt reorder --apply`](docs/cli.md#reorder-the-remaining-series)
to update just the series. The failing patch still needs a fix.

### Choose how to apply an editable series

- `bquilt --quilt push -a --threads 16` stages independent patches in
  parallel and saves them in series order. GNU quilt can pop each patch,
  even when several patches change the same file.
- `bquilt --quilt push -a --transactional` applies patches serially and
  attempts to roll back the whole push on failure. After an interruption or
  incomplete rollback, run `bquilt doctor`. If a transaction is pending, run
  [`bquilt recover`](docs/cli.md#recover-an-interrupted-push) with the same
  build and configuration as the push. Recovery stops on unexpected edits.
  Keep separate backups for power loss.

### Apply a large series in rapid mode

With a `series` file in the working directory and patches in `patches/`:

```sh
bquilt --rapid push -a --dry-run
bquilt --rapid push -a --threads 8 --stats
```

Add `-A multiapply` to report hunks with more than one possible match.
`--stats` prints the number and total size of files loaded.

Rapid mode records progress in `.pc/applied-patches`. By default it
keeps backups only on failure, for up to 100 patches. Add
`-b always --backup-count all` to keep every backup.
Starting with 0.1.5, `bquilt series` and `bquilt unapplied` read this
log so the shell can complete patch names after a rapid push.

`bquilt push` normally selects quilt for `patches/series` and rapid
mode for a top-level `series`. In scripts, use `--quilt` or `--rapid`
before the command to override detection and the executable name.
See the [CLI guide](docs/cli.md) or run `bquilt --help`.

## Benchmarks

### bquilt 0.1.5

On the Linux kernel and synthetic series, rapid push finished sooner
than rapidquilt 0.7.1 in **167/168 pairs** on x86_64 and ARM64.
Median time was **5.3–59.8% lower** across 40 configurations. On
the kernel series, median peak RSS was **36.6–58.8% lower**. Six
64-worker cases on x86_64 used 22–43% more CPU under GNU time.
Compared with bquilt 0.1.4, the eight-worker kernel push on Btrfs
took 0.45% longer on x86_64 and 0.30% less time on ARM64.

On three clean series on ARM64, `check --refresh-plan --json` took
2.58–3.25 times as long as `check --json`. Even with no patch files
to rewrite, a selected refresh took 1.28–1.77 times as long as a
transactional push with normal output. With 21,504 hunks, peak RSS
rose from 4,130 to 98,340 KiB. See the
[measurements and test profiles](docs/benchmarks-0.1.5.md).

### bquilt 0.1.4

In rapid mode, bquilt 0.1.4 finished sooner than rapidquilt 0.7.1 in
**168/168 pairs** on x86_64 and ARM64. Median time was **2.7–56.8%
lower** across 40 configurations. On the kernel series, median peak
RSS was **37–59% lower**. Six 64-worker cases on x86_64 used more CPU.

On eight AMD EPYC cores and Btrfs, applying 67,062 Linux 6.4 patches
took 1.30 s with bquilt and 1.55 s with rapidquilt. A separate repeat
showed little change from bquilt 0.1.3. See the
[timings, resource use and reproduction instructions](docs/benchmarks-0.1.4.md).

For [reversible stacks](docs/benchmarks-0.1.4.md#reversible-quilt-stacks),
`--threads 8` cut median push time by 5–8% on 512 independent patches.
The serial default was faster for repeated edits to the same files
and for the series with 112 hunks per patch. `--transactional` took
2.0–3.8 times as long as serial push.

Across 714 commands in the GNU quilt test suite on ARM64, bquilt used
6.3% less CPU than 0.1.3 and incurred 3.2% fewer minor page faults.
Most savings came from [handling small additions and deletions in process](docs/benchmarks-0.1.4.md#diff-and-refresh).

## Architecture

Suppose 20 patches each change a few lines of the same large file.
Rapid mode can keep the unchanged parts as byte ranges, collect the
replacement text and write the final file once. While one worker
handles those 20 edits in order, others can work on unrelated files.
Quilt mode saves all 20 versions in order for `pop`. With `--threads`,
workers can prepare independent patches in parallel.

The fastest way to apply patches can be a poor way to write them.
On Btrfs, several writers renaming files in one directory compete for
the same lock. bquilt gives that directory to one writer and uses up
to four across directories. XFS and tmpfs can use up to 64.
See [where push saves work](docs/architecture.md#where-push-saves-work)
for the matching, memory and scheduling decisions behind these limits.

## Compatibility notes

### GNU quilt 0.69

If `delete` cannot read a backup, bquilt keeps the patch applied so you
can fix permissions and retry. Configuration files and setup recipes
never run arbitrary shell commands.

### rapidquilt 0.7.1

bquilt honors mode-only Git patches that create empty files. It writes
a new rename destination before removing the source. Renames that reuse
existing paths may need temporary hard links for rollback.

### Reference tests

On both architectures bquilt passed **87/87 rapidquilt fixtures** and
**1,367/1,371 GNU quilt checks**. All four differences follow from the
same failed `delete`. See [test results and compatibility details](docs/compatibility.md).

## Build

Use [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30)
on Linux with glibc 2.28 or newer. The minimum Clang version is 18 on
ARM64 and 16 on x86_64.

```sh
export BLOOD_CPU=generic
blood test --engine native
blood build bquilt.main --release --opt 3 -o ./bquilt
./bquilt --version
```

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT licence](LICENSE)

Derived from rapidquilt, copyright (c) 2018 Michal Srb.
