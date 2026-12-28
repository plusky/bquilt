# bquilt

Implement GNU quilt commands and rapidquilt's parallel `push` in Blood.
Both workflows must run without either reference tool or its scripts.
See [architecture](docs/architecture.md) for the source layout and
[CLI](docs/cli.md) for workflow selection, command groups and examples.

## Development

- Use the toolchain pinned in `package.blood`. Ask before changing it.
  For a user install, `export PATH="$HOME/.blood/bin:$PATH"`.
  Check syntax and signatures in `~/.blood/default/share/skill/SKILL.md`,
  `blood guide`, `blood guide std` and `blood show --sig`.
- Use `BLOOD_CPU=generic` as in CI. Run `blood test --engine native`
  while editing. Before committing, run `blood check`, `blood lint`
  and the native tests. See [CONTRIBUTING.md](CONTRIBUTING.md) for
  release and guarded tests, CLI documentation changes and releases.
- Keep each regression test beside the affected code in `*_tests.blood`.
  Write small fixtures by hand. Keep generated manuals and completions
  in the release archives; the binary generates both.
- For packaging changes, check the RPM and DEB built from each archive.
  Both packages provide `quilt` and `rapidquilt` symlinks and conflict
  with the original packages. Test installation in disposable systems.

## Correctness

- Keep paths, patch input and file contents as bytes throughout. Never
  round-trip them through `str`. Treat malformed patches as recoverable
  errors. Confine writes to the working tree, reject symlink traversal
  and preserve other hard links on replacement.
- Protect patch sources and stack metadata. Test both successful and
  failed operations, including retry and rollback. Configuration files
  and setup recipes must never run arbitrary shell commands.
- For changes to shared code, check both workflows. Compare exit status,
  diagnostics, contents, modes, symlinks, `.pc/` and rejects. Verify
  quilt stacks can round-trip through GNU quilt. Document intentional
  differences and their rationale in the README; keep upstream bugs fixed.

## Reference checks and performance

- When available, use read-only checkouts of rapidquilt (`3f0242a`) and
  GNU quilt 0.69 (`cf91eb1`) under `../bquilt-workspace/`. Run the parsing,
  patching and series cases from rapidquilt's `testdata/` in place.
  Its patches come from the Linux kernel and must stay outside this repo.
- Keep comparison tools, benchmark inputs and scratch builds outside
  the repository. In the local workspace, update `STATE.md` with results
  and open questions. Put minimal Blood reproducers in `notes/` there.
- Establish correctness first. Measure performance changes before and
  after on the same host against rapidquilt, using the
  [benchmark conditions](README.md#benchmarks). Check every output tree.
  Report peak RSS separately from uninstrumented timings.

Use conventional commits that explain why. Omit AI attribution and
co-author trailers. Get explicit permission before creating a remote,
pushing, publishing a release or reporting a compiler bug upstream.
