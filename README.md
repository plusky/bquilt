# bquilt

[![CI](https://github.com/plusky/bquilt/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/plusky/bquilt/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/plusky/bquilt)](https://github.com/plusky/bquilt/releases/latest)
[![BloodPkg](https://bloodpkg.org/badge/plusky/bquilt.svg)](https://bloodpkg.org/pkg/plusky/bquilt/)

Use bquilt to edit a stack of patches one at a time or apply thousands
in parallel. One Linux executable implements all 31
[GNU quilt](https://savannah.nongnu.org/projects/quilt/) commands and
[rapidquilt](https://github.com/openSUSE/rapidquilt)'s parallel `push`.
You can use it without installing either tool.

[Install](#install) · [Examples](#usage) · [Troubleshooting](#work-past-a-failed-patch) · [Benchmarks](#benchmarks) · [CLI guide](docs/cli.md)

## Choose a workflow

| I want to… | Typical series file | Apply all patches |
|---|---|---|
| Edit, refresh or undo individual patches | `patches/series` | `bquilt --quilt push -a` |
| Apply a large series in parallel | `series` | `bquilt --rapid push -a` |

**Need to undo a patch later?** Quilt mode saves a backup for each step,
even with parallel workers. Rapid mode keeps backups only on failure by
default, for up to 100 patches.

`bquilt push` usually picks the workflow from the series file. Stack
metadata, environment variables and options can affect
[automatic selection](docs/cli.md#workflow-selection). In scripts, put
`--quilt` or `--rapid` before the command to make the choice explicit.

## Install

Download a [Linux release](https://github.com/plusky/bquilt/releases/latest)
for **x86_64** or **ARM64** and its `.sha256` file. The binaries require
glibc 2.36 or a distribution backport of `DT_RELR`.

- **Tar archive:** choose this to keep the original tools or install without root.
- **RPM or DEB:** installs `bquilt` and the `quilt` and `rapidquilt` aliases.
  These packages conflict with the original tools.

Follow the [verification and installation instructions](docs/install.md),
then run `bquilt --help`. Each build includes
[manual pages and Bash, Zsh and Fish completions](docs/install.md#manuals-and-shell-completions).

## Usage

### Edit a patch stack

Try a complete edit in a temporary directory:

```sh
(
set -e
demo=$(mktemp -d)
cd "$demo"
printf 'before\n' > message.txt
bquilt new greeting.patch
bquilt add message.txt
printf 'after\n' > message.txt
bquilt diff
bquilt refresh
bquilt pop
cat message.txt              # before
bquilt push
cat message.txt              # after
)
```

**Add files before editing.** `add` saves the current contents as the
original. If you've already edited a file, [supply the original
explicitly](docs/cli.md#track-a-file-after-editing).

### Apply a large series in rapid mode

With `series` in the current directory and patches in `patches/`, try
the series first, then apply it with eight workers:

```sh
bquilt --rapid push -a --dry-run
bquilt --rapid push -a --threads 8 --stats
```

`--stats` reports how many files bquilt loaded and their total size.
Add `-A multiapply` to flag hunks that match in more than one place.
To keep every backup, add `-b always --backup-count all` **when applying**.
`bquilt series` and `bquilt unapplied` read `.pc/applied-patches` to
show progress after a rapid push.

### Check a stack before pushing

`check` simulates the remaining patches in either workflow.
[`doctor`](docs/cli.md#inspect-stack-health)
inspects stack metadata, backups and interrupted operations. Both are
read-only.

```sh
bquilt check --report
bquilt check --strict --json > ../stack-report.json   # For CI
bquilt doctor --json > ../stack-health.json
```

The [report](docs/cli.md#check-a-series-before-pushing) distinguishes a
failed patch from later patches blocked by it. `--strict` fails on
warnings, including offsets and ambiguous matches. Use `--fuzz=0` to
require all context lines to match.

### Work past a failed patch

These commands leave the stack unchanged:

```sh
bquilt check --prefix                # Find the first patch that would fail
bquilt check --explain fix.patch     # Inspect the hunk and nearby edits
bquilt reorder                       # Preview a different series order
```

If `fix.patch` fails on `Makefile`, `reorder` can move a clean documentation
patch ahead of it. Another patch touching `Makefile` stays behind it.
Review dependencies across files yourself, then use
[`bquilt reorder --apply`](docs/cli.md#reorder-the-remaining-series)
to update just the series file. The failing patch still needs a fix.

### Choose how to apply an editable series

- **Parallel:** `bquilt --quilt push -a --threads 8` prepares independent
  patches concurrently and saves them in series order. GNU quilt can
  `pop` each patch.
- **Transactional:** `bquilt --quilt push -a --transactional` applies
  patches serially and attempts to undo the whole push on failure.

After an interruption or incomplete rollback, run `bquilt doctor`.
If a transaction is pending, run [bquilt recover](docs/cli.md#recover-an-interrupted-push)
with the **same build and configuration** as the push. Recovery stops on
unexpected edits. Keep separate backups for power loss.

## More patch tasks

- **Editing:** [Track a file after editing](docs/cli.md#track-a-file-after-editing),
  [record executable changes](docs/cli.md#record-executable-changes) or
  [start a patch header](docs/cli.md#start-a-patch-header).
- **Series maintenance:** [Refresh selected patches](docs/cli.md#refresh-selected-patches),
  [combine adjacent patches](docs/cli.md#combine-adjacent-patches) or
  [apply patches in a subdirectory](docs/cli.md#patches-in-a-subdirectory).
- **Diagnosis:** [Collect rejects from one push](docs/cli.md#collect-rejects-from-one-push),
  [try omitting the next patch](docs/cli.md#try-omitting-the-next-patch) or
  [check Debian patches](docs/cli.md#check-debian-patches).

Use `bquilt COMMAND -h` for syntax or `bquilt man check | man -l -`
to read a manual page directly from the executable.

## Benchmarks

In the [0.2.0 benchmarks](docs/benchmarks-0.2.0.md), rapid push took
**5.99–56.84% less time** by median than rapidquilt 0.7.1 across 40 kernel
and synthetic configurations. Peak memory use was lower in all 36 kernel
cases, though six used more CPU time.

In a separate comparison with 0.1.5, applying 67,062 kernel patches on
Btrfs with eight workers took **1.25% longer on x86_64** and **3.89%
longer on ARM64**. One of eight ARM64 rounds included
[swap activity](docs/benchmarks-0.2.0-rapid.md#comparison-with-015),
so the size of that slowdown is uncertain.
For smaller stacks, see [when serial push or selective refresh makes
sense](docs/benchmarks-0.2.0-stacks.md).

Earlier results: [0.1.5](docs/benchmarks-0.1.5.md) · [0.1.4](docs/benchmarks-0.1.4.md)
([editable stacks](docs/benchmarks-0.1.4.md#reversible-quilt-stacks),
[diff and refresh](docs/benchmarks-0.1.4.md#diff-and-refresh)).

## Architecture

When 20 patches edit the same file, rapid mode can apply the changes
in order and write the final file once. Other workers handle unrelated
files. Quilt mode saves each intermediate version for `pop`.
See [how push works](docs/architecture.md#where-push-saves-work) for
details on matching, memory use and filesystem-specific scheduling.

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

Both 0.2.0 builds passed 87/87 rapidquilt fixtures and 1,367/1,371
GNU quilt checks. The four differences come from the `delete` retry
described above. See [reference tests and compatibility details](docs/compatibility.md#reference-tests).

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
