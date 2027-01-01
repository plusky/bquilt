# Contributing

Use the Blood version pinned in `package.blood` and Clang 18+ on ARM64
or Clang 16+ on x86_64.
The tests also use GNU coreutils, diffutils, grep, tar, gzip, bzip2, xz
and zstd. They run without quilt or rapidquilt.
See [architecture](docs/architecture.md) for the source layout. Run
these checks from the repository root:

```sh
export BLOOD_CPU=generic
blood check
blood lint
blood test --engine native
blood test --engine native --release
blood test --engine native --guard
```

For a bug fix, include a small regression test with a hand-written patch.
Check the exit status, file bytes, modes, symlinks, backups and rejects
where relevant. For a speed improvement, report the workload, filesystem,
thread count and timings before and after the change.

For rapid writer changes, run the save-error test on Btrfs to exercise
batching and on another filesystem to check the fallback. This example
assumes `/var/tmp` is on Btrfs and `/tmp` is on tmpfs. Substitute writable
directories on your system that allow execution.

```sh
TMPDIR=/var/tmp blood test --engine native --release --guard -k 'a save error still'
TMPDIR=/tmp blood test --engine native --release --guard -k 'a save error still'
```

When adding a command or option, update `qsyntax` in `src/cli/dispatch.blood`,
the metadata in `src/cli/manual.blood` and the [CLI guide](docs/cli.md).
Check `bquilt man COMMAND | man -l -` and generated completions. CI builds
these from the release binary on each architecture.

## Packaging

The Linux jobs build a tar archive, RPM and DEB for each architecture.
Run `bash packaging/linux.sh VERSION ARCHIVE.tar.gz` from a clean checkout
with a matching native archive and its `.sha256` file. This needs
`rpmbuild`, `rpm2cpio`, `cpio`, `dpkg`, `dpkg-deb` and standard GNU utilities.
It creates `dist/`, compares extracted payloads against the archive and
exercises `quilt` and `rapidquilt` through the packaged symlinks. Move any
previous `dist/` aside before rerunning it.
Test installation in disposable systems: both packages conflict with
the original tools.

## Releases

1. `bash scripts/version.sh` checks that `package.blood` and `src/main.blood`
   agree. Pass `X.Y.Z` to update both. A compiler change also requires
   both archive checksums in `.github/workflows/ci.yml`.
2. Wait for `main` CI to build and verify all six packages. A manual
   dispatch runs the same checks and leaves a `release` artifact without
   publishing or bumping the version. Extract both archives from the
   verified artifact. Include the output of
   `sha256sum bquilt-X.Y.Z-linux-{arm64,x86_64}/bquilt` in a fenced code
   block in the release notes, in that order. CI checks the rebuilt
   executables against these hashes before publishing.
3. On the tip of `main`, run `git tag -s vX.Y.Z` using an SSH signing key
   registered with the repository owner. Use `bquilt vX.Y.Z` as the
   subject, then a blank line and the release notes. Verify the signature
   with `git verify-tag vX.Y.Z` and push just that tag with
   `git push origin refs/tags/vX.Y.Z`.
4. The tag workflow verifies the tag, rebuilds, checks the complete asset
   set and signs the provenance with GitHub Actions. Check the published
   tag notes, `sha256sum -c SHA256SUMS` and `gh attestation verify` as
   shown in the [installation instructions](docs/install.md#verify-the-download).
5. Review the next patch version on `release/bump-X.Y.Z`. With a
   `RELEASE_BUMP_TOKEN` scoped to contents and pull requests (write),
   CI opens the PR. Without one, download the `version-bump` artifact,
   create the branch from the release commit and run `git am -S bump.patch`.

For detached OpenPGP signatures in addition to the signed provenance,
set `GPG_PUBLIC_KEY` as a repository variable and `GPG_PRIVATE_KEY`,
`GPG_PASSPHRASE` and `GPG_SIGNING_FINGERPRINT` as Actions secrets.
Use a dedicated passphrase-protected signing subkey. When the public
key is set, missing or invalid signatures block publication.
