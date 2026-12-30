# Installing bquilt

Download one Linux build and its matching `.sha256` file from the
[latest release](https://github.com/plusky/bquilt/releases/latest).
Each build includes `bquilt`, its manual pages and Bash, Zsh and Fish
completions.

| `uname -m` | openSUSE / Fedora | Debian / Ubuntu | Tar archive |
|---|---|---|---|
| `x86_64` | `.x86_64.rpm` | `_amd64.deb` | `-linux-x86_64.tar.gz` |
| `aarch64` | `.aarch64.rpm` | `_arm64.deb` | `-linux-arm64.tar.gz` |

The RPM, DEB and tar archive for each architecture contain the same
executable. We build with `BLOOD_CPU=generic` to avoid optional CPU
instructions. The binaries require glibc with `DT_RELR` support (2.36 or
a distribution backport). On older systems, [build from source](../README.md#build).

## Verify the download

In a directory containing just the downloaded build and its checksum, run:

```sh
sha256sum -c ./*.sha256
```

The standalone RPM has no embedded RPM signature. Before accepting
the package manager's prompt, verify the release provenance with
[GitHub CLI](https://cli.github.com/). Substitute the filename and tag
for your download:

```sh
gh attestation verify bquilt-0.1.5-1.aarch64.rpm -R plusky/bquilt \
  --source-ref refs/tags/v0.1.5 --signer-workflow plusky/bquilt/.github/workflows/ci.yml
```

The same check works for a DEB or tar archive. Each release includes
`SHA256SUMS` for all six builds and the signed `provenance.jsonl` bundle.
Starting with 0.1.1, the signed tag also records the SHA-256 hashes of
the two executables. CI checks those hashes before publishing.

## RPM or DEB

Both packages install `/usr/bin/bquilt` and the symlinks `quilt` and
`rapidquilt`. They conflict with the original packages. To keep another
implementation installed, use the [tar archive](#tar-archive).

Run the command for your distribution:

```sh
# openSUSE
sudo zypper install ./bquilt-*.rpm
# Fedora
sudo dnf install ./bquilt-*.rpm
# Debian or Ubuntu
sudo apt install ./bquilt_*.deb
```

## Tar archive

Install `bquilt` and its manuals for your account:

```sh
tar -xzf bquilt-*.tar.gz
cd bquilt-*-linux-*/
install -Dm755 bquilt "$HOME/.local/bin/bquilt"
install -Dm644 -t "$HOME/.local/share/man/man1" share/man/man1/*.1
export PATH="$HOME/.local/bin:$PATH"
bquilt --version
```

Keep `$HOME/.local/bin` on your `PATH` in future shells.

## Manuals and shell completions

Use `man bquilt` for an overview and `man bquilt-push` for both push
workflows. Each command has its own page, including `bquilt-check`,
`bquilt-reorder`, `bquilt-doctor` and `bquilt-recover`. The binary can
also generate the pages without installing them:

```sh
bquilt man | man -l -
bquilt man check | man -l -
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

## Tools used by individual commands

Some operations need standard Linux tools: GNU diffutils and coreutils
(`pwd`, `date`) for diffs, `diffstat` for statistics, `grep` for searches,
Graphviz for rendering and reduction, an editor for interactive edits,
and a sendmail transport for `mail --send`. Archives and compressed
patches use `tar`, `gzip`, `bzip2`, `xz`, `lzip` and `zstd` as needed.
Install `bsdtar` for archives containing links and for ZIP or 7z files.
