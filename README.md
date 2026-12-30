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

### Apply a series in parallel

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

Rapid mode processes independent files in parallel and keeps edits to
each file in series order. XFS and tmpfs can use up to 64 writers.
On Btrfs, up to four writers divide the work by directory. For large
saves, an experimental [CPU placement policy](docs/architecture.md#placing-btrfs-writers)
tries to keep those writers on cores sharing one L3 cache within the
caller's CPU mask. See [how push works](docs/architecture.md) for the
details, including memory use and recovery.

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

Use [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25),
Clang 16 or newer and Linux with glibc 2.28 or newer.

```sh
export BLOOD_CPU=generic
blood test --engine native
blood build bquilt.main --release --opt 3 -o ./bquilt
./bquilt --version
```

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT licence](LICENSE)

Derived from rapidquilt, copyright (c) 2018 Michal Srb.
