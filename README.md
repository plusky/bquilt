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
See the [CLI guide](docs/cli.md) for worked examples and the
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
gh attestation verify bquilt-0.1.0-1.aarch64.rpm -R plusky/bquilt \
  --source-ref refs/tags/v0.1.0 --signer-workflow plusky/bquilt/.github/workflows/ci.yml
```

The same check works for a DEB or tar archive. Each release also includes
`SHA256SUMS` for the six builds and the signed `provenance.jsonl` bundle.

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

On a hunk failure, bquilt saves changes through the last successful patch,
writes `.rej` files and exits with status 1. `.pc/applied-patches` records
where to resume. By default, bquilt saves backups for the last 100 successful
patches only on failure. Use `-b always --backup-count all` if you need to
save the whole series. Choose quilt mode from the start for a reversible
stack with a versioned database.

bquilt normally reads patches in batches and keeps pending changes in memory.
It can reread the series when patches link previously independent paths or
when a failure needs diagnostics. Verbose mode uses the full series from the
start to preserve message order.

On Btrfs, bquilt limits concurrent saves to four. It uses `RENAME_EXCHANGE`
to replace nonempty regular files atomically, avoiding writeback under the
directory lock. If exchange is unavailable, it uses ordinary atomic rename.
Both methods leave other hard links to the original file intact.

## Build

Use [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25)
and Clang 16 or newer. Linux builds require libc with `renameat2`
(glibc 2.28 or newer). From the repository root:

```sh
export BLOOD_CPU=generic
blood test --engine native
blood build bquilt.main --release --opt 3 -o ./bquilt
./bquilt --version
```

The `BLOOD_CPU` setting matches the x86_64 and ARM64 release builds
and avoids relying on optional CPU instructions.

## Benchmarks

Wall time for `push -a -F0 --threads N`, including file writes. Each run
started with a fresh copy of the input tree. Hard links (`cp -al`) share
inodes with the source. Btrfs reflinks (`cp -a --reflink=always`) give
each copy its own inodes. Run order varied across six rounds. Timing
stopped at process exit, without waiting for background writeback.
Setup and tree verification were outside the timer.

| Workload | Threads | bquilt median (range) | rapidquilt median (range) | Time saved |
|---|---:|---:|---:|---:|
| Synthetic, hard links | 1 | 272 ms (268–283) | 299 ms (294–316) | 9.2% |
| Synthetic, hard links | 64 | 121 ms (120–138) | 165 ms (161–172) | 26.5% |
| Linux 6.4, hard links | 64 | 6.49 s (6.22–7.19) | 11.16 s (10.57–11.69) | 41.9% |
| Linux 6.4, reflinks | 64 | 7.60 s (7.02–7.95) | 13.45 s (12.97–14.47) | 43.5% |

bquilt finished first in all 24 full pushes. The advantage depends on
the filesystem and includes Btrfs-specific save optimizations. With
`--dry-run`, rapidquilt finished first in all six kernel comparisons:
0.98 s (0.95–1.00) versus 1.73 s (1.61–1.80) for bquilt at 64 threads.

### Peak memory

On the 67,062-patch kernel series, bquilt used **46% less peak resident
memory** than rapidquilt. Each row is a separate 64-thread run per tool
measured with `/usr/bin/time` (`%M`), outside the six timing rounds.

| Linux 6.4 workload | bquilt peak RSS | rapidquilt peak RSS | Reduction |
|---|---:|---:|---:|
| Hard links | 1.26 GiB | 2.34 GiB | 46.4% |
| Reflinks | 1.28 GiB | 2.35 GiB | 45.5% |
| Dry run | 1.27 GiB | 2.35 GiB | 45.8% |

In the full pushes, 70–73% of bquilt's wall time elapsed between
“Saving modified files” and the final `--stats` output.

### Reproducing the comparison

Measured on a Linux 6.12 KVM guest with 128 AArch64 vCPUs
(Cavium ThunderX2) and Btrfs.
The bquilt 0.1.0 ARM64 binary was built on Ubuntu 24.04 with Blood
0.0.25, `BLOOD_CPU=generic` and `--release --opt 3`.
[rapidquilt 0.7.1 at 3f0242a](https://github.com/openSUSE/rapidquilt/tree/3f0242a)
used `cargo build --release --locked` with rustc 1.100.1.

- **Synthetic, 2,000 patches:** follows [rapidquilt's workload dimensions](https://github.com/openSUSE/rapidquilt/blob/3f0242a/src/rapidquilt/cmd.rs#L35-L44).
  Each patch changes two lines in separate hunks in each of 20 randomly
  selected files out of 200. Each file starts with 128 lines (seed 12345).
- **Kernel, 67,062 patches:** follows the [kernel-source benchmark](https://github.com/openSUSE/rapidquilt/pull/48#issuecomment-7738551477)
  with Linux 6.4 and [SLE15-SP7 kernel-source](https://github.com/SUSE/kernel-source/tree/6120b67f4ae5616f8347655d7492cd79be3bc72b).
  The series was generated with `scripts/guards < series.conf`.

To time a kernel push, start with a disposable Linux source tree and
the kernel-source checkout above. As in `scripts/sequence-patch`, make
the original files read-only before creating the working copy:

```sh
find linux-6.4 -type f -exec chmod a-w,a+r {} +
(cd kernel-source && scripts/guards < series.conf) > linux-6.4/series
cp -al linux-6.4 work
time bquilt push -a -F0 --threads 64 -d work -p "$PWD/kernel-source"
```

Use a new copy for each run. Substitute `rapidquilt` for the comparison
and `cp -a --reflink=always` for independent inodes on Btrfs.

Every run checked exit status, file contents, modes and symlink targets,
including `.pc/`. All 2,204 synthetic paths and 88,521 kernel paths matched.
bquilt also created the empty `drivers/gpu/drm/ci/xfails/virtio_gpu-none-flakes.txt`
requested by a Git patch.

## Compatibility notes

### GNU quilt 0.69

- Configuration files support assignments, quoting, variable expansion,
  defaults, `export`, `unset` and simple guards. bquilt does not run shell
  commands from a configuration file. Use `--quiltrc` for relative paths.
- `setup` reads series files and interprets supported RPM and shell recipe
  directives. It does not execute arbitrary build scripts or shell filters.
  The `obs` spec filter is built in. Links from an unpacked tree to an
  external patch source are read-only to keep writes in the working tree.
- If `delete` cannot read a backup directory, bquilt keeps the patch in
  both the series and `.pc/applied-patches`. GNU quilt can drop the
  applied entry before restoring the files. Fix permissions and retry.
- `push` and `fold` refuse changes to the series, patch sources or stack
  metadata so that the original patch remains available for `pop`.
  Forced folds run without interactive prompts. Quilt uses a zero-length
  backup for a missing file. When the patch lacks creation metadata, an
  originally empty file can be indistinguishable from a missing one.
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

## Contributing

See the [architecture guide](docs/architecture.md) for a source map,
[CONTRIBUTING.md](CONTRIBUTING.md) for tests and releases, and
[SECURITY.md](SECURITY.md) for private vulnerability reports.

## Licence

MIT. Derived from rapidquilt, copyright (c) 2018 Michal Srb. See `LICENSE`.
