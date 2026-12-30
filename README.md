# bquilt

[![CI](https://github.com/plusky/bquilt/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/plusky/bquilt/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/plusky/bquilt)](https://github.com/plusky/bquilt/releases/latest)
[![BloodPkg](https://bloodpkg.org/badge/plusky/bquilt.svg)](https://bloodpkg.org/pkg/plusky/bquilt/)

Manage a reversible patch stack or apply thousands of patches in parallel.
bquilt implements all 31 [GNU quilt](https://savannah.nongnu.org/projects/quilt/)
commands and [rapidquilt](https://github.com/openSUSE/rapidquilt)'s parallel
`push` in one [Blood](https://github.com/anomalyco/blood) executable.
Neither tool needs to be installed.

## Install

Download a [Linux release](https://github.com/plusky/bquilt/releases/latest)
for **x86_64** or **ARM64** and its `.sha256` file. The binaries require
glibc 2.36 or a distribution backport of `DT_RELR`.

- **RPM or DEB:** installs `bquilt`, `quilt` and `rapidquilt`. These
  packages conflict with the original tools.
- **Tar archive:** use this to keep the original tools installed or to
  install without root.

See the [installation guide](docs/install.md) for verification, package
commands, manuals and Bash, Zsh and Fish completions.

## Usage

### Edit a patch stack

Use quilt mode when you want to review, refresh or undo individual
patches. Add each file **before** editing it.

```sh
bquilt new fix-build.patch
bquilt add Makefile
# Edit Makefile, then:
bquilt diff
bquilt refresh
bquilt pop                   # Undo the patch
bquilt push                  # Reapply it
```

### Check a stack before pushing

Version 0.1.4 adds stack checks, reordering, parallel quilt push and
transaction recovery. `check` simulates the remaining series in memory.
Inspect offsets, fuzz, ambiguous matches and possible dependencies.
A reverse match can flag a change that is already upstream.

```sh
bquilt check --strict --report
bquilt check --strict --json > ../stack-report.json   # For CI
bquilt doctor --json > ../stack-health.json          # Metadata and backups
```

`--strict` makes warnings fail the check. The [report](docs/cli.md#check-a-series-before-pushing)
distinguishes a failed patch from later patches blocked by it.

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
  rolls back the whole push on failure. After a process interruption,
  run `bquilt doctor` to inspect the stack and
  [`bquilt recover`](docs/cli.md#recover-an-interrupted-push) to undo
  the journaled push. Recovery stops on unexpected edits. Keep separate
  backups for power loss.

### Apply a large series in rapid mode

With a `series` file in the working directory and patches in `patches/`:

```sh
bquilt --rapid push -a --dry-run
bquilt --rapid push -a --threads 8
```

Rapid mode records progress in `.pc/applied-patches`. By default it
keeps backups only on failure, for up to 100 patches. Add
`-b always --backup-count all` to keep every backup.

`bquilt push` normally selects quilt for `patches/series` and rapid
mode for a top-level `series`. In scripts, use `--quilt` or `--rapid`
before the command to override detection and the executable name.
See the [CLI guide](docs/cli.md) or run `bquilt --help`.

## Benchmarks

bquilt 0.1.3 took less time by median than rapidquilt 0.7.1 in **40/40
configurations** on x86_64 and ARM64. It won **167/168 pairs**, losing
one by 2.6 ms on XFS. Median peak memory was **37–59% lower** across
22 separate kernel comparisons.

On eight AMD EPYC cores and Btrfs, applying 67,062 Linux 6.4 patches
took 1.34 s with bquilt and 1.59 s with rapidquilt. See the
[timings, CPU costs and reproduction instructions](docs/benchmarks-0.1.3.md).

## Architecture

Suppose 20 patches each change a few lines of the same large file.
Rapid mode can keep the unchanged parts as byte ranges, collect the
replacement text and write the final file once. While one worker
handles those 20 edits in order, others can work on unrelated files.
Quilt mode needs all 20 versions for `pop`, so it parallelizes the
preparation and saves each patch in order.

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

Use [Blood 0.0.28](https://github.com/anomalyco/blood/releases/tag/v0.0.28),
Clang 16 or newer and Linux with glibc 2.28 or newer.

```sh
export BLOOD_CPU=generic
blood test --engine native
blood build bquilt.main --release --opt 3 -o ./bquilt
./bquilt --version
```

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT licence](LICENSE)

Derived from rapidquilt, copyright (c) 2018 Michal Srb.
