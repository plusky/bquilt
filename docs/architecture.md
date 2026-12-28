# Architecture

`package.blood` defines one Linux executable, `bquilt.main`. All source
files share the `bquilt` namespace. The directories group related code;
tests live beside it in `*_tests.blood`.

## From command line to patch

| Path | Responsibility |
|---|---|
| [`src/main.blood`](../src/main.blood) | Host services, error reporting, version and rapid push entry point |
| [`src/cli/`](../src/cli/) | Workflow selection, command dispatch, syntax, manuals and shell completions |
| [`src/patch/`](../src/patch/) | Unified diff parsing and writing, Git binary patches, hunk placement and filesystem operations |
| [`src/quilt/`](../src/quilt/) | Configuration, stack discovery, metadata, patch formats, merge and replay |
| [`src/quilt/commands/`](../src/quilt/commands/) | Quilt command handlers, grouped by the state they operate on |
| [`src/rapid/`](../src/rapid/) | Series selection, parallel scheduling, backups, rejects and failure analysis |

`run` in `cli/dispatch.blood` chooses a workflow from the arguments,
executable name and current directory. See the [selection order](cli.md#workflow-selection).
`man` and `completions` run before loading configuration or opening a
stack. Both draw on the command syntax and descriptions used for help.

## Reversible stacks

`quilt/tree.blood` discovers the working root and loads the series and
applied list into `Q`. `quilt/commands/push.blood` stages a patch before
saving files, backups and stack metadata. `pop.blood` uses the backups
to recover prior contents. `diff.blood` compares the recorded file
versions with the working tree for `diff` and `refresh`.

When a command needs to reconstruct a file, `qseries_options` interprets
the series entry, `qparse` handles quilt's additional patch formats, and
`qapply_file` applies the change. Keep replay and push consistent when
changing strip counts, reverse application, whitespace or fuzz handling.

## Parallel push

`rapid/push.blood` groups edits by the paths they touch. Edits to one
file run in series order; disjoint groups can run concurrently. A rename
connects its source and destination. `stream_series` reads bounded batches,
retaining file images across batches. When a patch joins groups that have
already run independently, the full scheduler can replay the series.
Verbose output and detailed failure analysis also use the full series.

Saving follows the last successful patch. The filesystem layer in
`patch/files.blood` traverses parent directories by descriptor and
replaces files atomically, preserving other hard links. On Btrfs,
parallel push limits concurrent writers and uses exchange where available.
Paths and patch contents stay as bytes throughout both workflows.

## Distribution

CI builds once per architecture and runs that binary to generate manuals
and completions. [`packaging/linux.sh`](../packaging/linux.sh) builds
the DEB and invokes [`bquilt.spec`](../packaging/bquilt.spec) for the
RPM. Both packages use the same archive and add command and manual
symlinks. See [Contributing](../CONTRIBUTING.md) for release checks.
