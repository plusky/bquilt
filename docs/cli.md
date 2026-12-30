# bquilt CLI

```text
bquilt [--quilt | --rapid] [--quiltrc FILE] COMMAND [OPTIONS]
```

`bquilt --help` lists commands. Use `bquilt COMMAND -h` for syntax and
`man bquilt-COMMAND` for options and examples. For example:

```console
$ bquilt --quilt push -h
Usage: bquilt push [-afqvm] [--merge[=diff3]] [--fuzz=N] [--refresh] [--leave-rejects|--rejects-to DIR] [--color[=WHEN]] [--threads N|--transactional] [N|PATCH] | -a --refresh-only PATCH... | --until-failure
$ bquilt pop -h
Usage: bquilt pop [-afRqv] [--refresh] [N|PATCH]
```

## Workflow selection

1. A leading `--quilt` or `--rapid` wins, including through a symlink.
2. The executable name `quilt` selects the reversible stack commands.
   `rapidquilt` selects parallel `push`.
3. For `bquilt push`, the first matching row below wins. Other stack
   commands such as `pop` and `refresh` always use quilt under `bquilt`.

| Condition, in order | Workflow |
|---|---|
| `--transactional`, `--until-failure`, `--refresh-only` or `--rejects-to` | Quilt |
| `-d` / `--directory` or `-p` / `--patch-directory` | Rapid |
| `.pc/.version` or a nonempty `QUILT_PC`, `QUILT_PATCHES` or `QUILT_SERIES` | Quilt |
| `series` in the current directory | Rapid |
| `patches/series` or a `.pc` directory | Quilt |
| Rapid options such as `--threads`, `--dry-run`, `--stats` or `-F` | Rapid |
| Otherwise | Quilt |

Use an explicit flag in scripts that run in different trees. The RPM and
DEB provide both symlinks. To try the names with a tar installation,
put them in a separate directory and use it for just one command:

```sh
aliases=$(mktemp -d)
ln -s "$(command -v bquilt)" "$aliases/quilt"
ln -s "$(command -v bquilt)" "$aliases/rapidquilt"
PATH="$aliases:$PATH" quilt --version
PATH="$aliases:$PATH" rapidquilt --version
```

## Commands

| Task | Commands |
|---|---|
| Inspect the stack | `series`, `applied`, `unapplied`, `top`, `next`, `previous`, `files`, `patches` |
| Manage patches | `new`, `push`, `pop`, `delete`, `rename`, `fork`, `import`, `fold`, `refresh` |
| Track files | `add`, `remove`, `edit`, `vi`, `revert`, `snapshot` |
| Review and share | `diff`, `header`, `annotate`, `graph`, `grep`, `mail` |
| Prepare a tree | `setup`, `upgrade` |
| Analyse and recover (bquilt extensions) | `check`, `reorder`, `doctor`, `recover` |
| [Generate documentation](#generate-documentation) | `man`, `completions` |

Quilt reads settings from the environment and configuration files.
`--quiltrc FILE` selects a file, and `--quiltrc -` disables configuration
files. Settings include `QUILT_PC`, `QUILT_PATCHES`, `QUILT_SERIES`
and `QUILT_<COMMAND>_ARGS`. To see the arguments after defaults are
applied, put `--trace` before the command, for example
`bquilt --quilt --trace check --report`. The trace goes to stderr.
Stored patch and series paths take priority when reopening a stack.
See [compatibility notes](compatibility.md#gnu-quilt-069) for the
supported configuration and setup syntax.

The new 0.1.5 options below require explicit arguments. bquilt ignores
the command's `QUILT_<COMMAND>_ARGS` if either the command line or that
variable requests one of these extensions. This keeps defaults from
authorizing a write, selecting other patches or forcing a failed push.
Pass backup and formatting flags explicitly. A configured `--preview`
in `QUILT_REFRESH_ARGS` stops ordinary `refresh`, `push --refresh` and
`pop --refresh` before they write. Move `--preview` to the command line.

### Create, refresh and undo a patch

Run this example in an empty directory. `add` records the original file,
so run it before changing the contents.

```sh
export QUILTRC=-
printf 'before\n' > message
bquilt new greeting.patch
bquilt add message
printf 'after\n' > message
bquilt diff
bquilt refresh --no-timestamps
bquilt pop
printf 'before\n' | cmp - message
bquilt push
printf 'after\n' | cmp - message
```

Quilt mode keeps per-patch backups and a version 2 `.pc` database.
The default fuzz limit is two lines. If a patch fails, `bquilt top`
shows the last applied patch. Use `push --leave-rejects` to inspect
rejected hunks. With `push -f`, resolve rejects and run `refresh`
before continuing. Use `push --merge` or `push --merge=diff3` to merge
overlapping changes.

### Track a file after editing

```sh
bquilt add --new scripts/build             # Preview creation
bquilt add --new --apply scripts/build
bquilt refresh
```

Use `--new` only if the file really was absent: **pop will remove it**.
For an existing file, supply an original that matches the tree just
before this patch. bquilt cannot reconstruct the old bytes from the edit.

```sh
bquilt add --from original/Makefile Makefile
bquilt add --from original/Makefile --apply Makefile
bquilt refresh
```

Both forms preview by default and require a local patch directory.
`--apply` records the baseline in the top patch and leaves the working
files as you wrote them. Use untracked, nonempty regular text files
inside the tree, without other hard links.
`--new` can register several files together. `--from` takes one original
and one edited file. Use `refresh --record-exec` for a change between
`0644` and `0755`. For other permission changes, `--from` warns if
there are text edits to keep and refuses mode-only edits.

If you already ran ordinary `add`, save your edits separately
before using `remove`: it restores the backup. A snapshot only covers
previously tracked files.

### Record executable changes

```sh
bquilt add scripts/build
chmod +x scripts/build
bquilt diff --record-exec
bquilt refresh --record-exec --preview
bquilt refresh --record-exec
```

Use `--record-exec` to include a change between `0644` and `0755` on
an existing regular file, even when its contents are identical. Git
mode lines record executability. They cannot represent arbitrary Unix
permissions or ACLs. `refresh --preview` writes the proposed patch,
including the header, to stdout, before compression. It leaves the saved
patch untouched. Use a local patch file when refreshing and omit `-z`
with either option. For `diff --record-exec`, also omit `-R`,
`--snapshot`, `--combine` and `--diff`.

Quilt uses an empty backup for a missing file. If you add text and an
executable bit to an originally empty, non-executable file, the backup
alone cannot distinguish that edit from creating a new file. Check for
`new file mode` in the preview before saving. If both files are empty
and there is no Git metadata to settle this, `--record-exec` refuses
to guess whether the executable should be created.

### Start a patch header

```sh
bquilt header -e --template packaging/header.txt
bquilt header -e --dep3 fix.patch
```

Choose one template when editing an empty header. `--dep3` supplies
Debian patch fields; fill in the author, date and other relevant fields
before saving. `--template` reads a regular file inside the working tree.
Shell commands and variables in that text stay literal. If the patch
already has a header, the editor opens that header instead. A failed
editor or empty result cancels the edit.

### Combine adjacent patches

```sh
bquilt fold --next --headers=both
bquilt fold --next --headers=both --apply
```

Start with the first patch on top and the second next in the series.
Review the combined patch and series change. The default, `both`, keeps
both headers. `old` keeps the top header and `new` keeps the incoming one. `edit`
previews both headers and opens them together in `$EDITOR` on `--apply`.
Empty output or a failed editor cancels the fold. With
`--apply`, bquilt folds the incoming changes into the top patch and
removes the incoming entry from the series. Its patch file stays on
disk. Pop now undoes both sets of edits. Without `--next`, `fold`
continues to read a patch from standard input.

Use a clean top and local patch files. Both entries must have the same
strip level (`-p0` or `-p1`), direction, directory, whitespace (`-l`)
and empty-file (`-E`) options. An empty top needs a zero-byte patch
file (measured after decompression) and no backups. The incoming patch
and combined diff must be nonempty.

The combined patch records creation modes, using the current umask and
directory defaults when a mode is implicit. bquilt refuses binary patches,
hard-linked inputs, linked patch sources, changes of file type and
ambiguous empty originals. Reported write failures roll back. Back up
the stack before folding: `recover` cannot undo an interrupted fold.

### Check a series before pushing

```sh
bquilt check --report
bquilt check --strict --json > ../stack-report.json
bquilt check --prefix
bquilt check --explain fix.patch
```

`check` reads the current tree and simulates the remaining patches in
order. It leaves files, rejects and `.pc` untouched. It accepts both
`patches/series` and a top-level `series`, including a rapid applied
list. Matching follows quilt's defaults; use `--fuzz=0` to require all
context lines. A matching hunk can still land at an offset.

Use `--report` for details or `--json` for CI. A previous edit to the
same file indicates a possible dependency. A successful reverse match
suggests that a change may already be present. Review the matching code
before dropping or reordering a patch. Failures and blocked patches
give a nonzero exit status. `--strict` also fails on warnings such as
offsets, fuzz and ambiguous matches.

`check --prefix` shows how many remaining patches could apply before the
first failure and which later exact matches could move ahead of it.
`--strict` stops the prefix at the first warning too. The simulation
continues after the stop to find independent work. `push --until-failure`
is a **read-only** shorthand for `check --prefix`; use it alone. It
ignores `QUILT_PUSH_ARGS`. Use `--quilt push N` to apply the first `N`.

`check --explain PATCH` simulates through one unapplied patch and reports
its hunk locations, nearby context on failure and earlier edits to the
same paths. Its exit status refers to that patch. For up to eight failed
hunks it looks within 128 lines of the expected location, adjusted for
the previous offset. These locations are estimates. It indexes up to
8 MiB of input for excerpts and lists up to twelve recent touches per
path. Use `--strict` or `--fuzz=N` as needed. Omit `--prefix`, `--report`
and `--json`.

The JSON object includes the unapplied `patches` in series order and
a `summary`. Each patch has a one-based `index` in the full series,
`status` (`passed`, `warning`,
`failed` or `blocked`), `dependencies` and `files`. Matched hunks
include `expected_line`, `line`, `offset`, `fuzz` and, when found,
`alternative_line`. String values preserve path bytes one for one:
after parsing JSON in Python, use `name.encode("latin-1")` to recover
the original bytes. An invalid stack can fail before a report starts.
Dependencies on an already applied patch come from its backup paths.
A rapid push that kept no backups leaves no such history. An empty
dependency list alone is insufficient reason to reorder the series.
With `--prefix`, the extra `prefix` object contains `count` (excluding
already applied patches), `stop_index` (`null` on success) and
`independent` (one-based series indices, in order).

### Check Debian patches

```sh
QUILT_PATCHES=debian/patches bquilt check --profile=dpkg-source --json
```

The `dpkg-source` profile checks pending patches in the forward direction
with `-p1` and zero fuzz. It ignores `QUILT_PATCH_OPTS` and warns about
series options it ignores, edits under `debian/` and offsets. Use
`--strict` to fail on warnings. A match with an offset can still match
all context. When a hunk fails, bquilt tries up to two lines of fuzz
for diagnosis only. A relaxed match stays a failure.

`--json` adds `profile`, `profile_note` and, where applicable, patch
`ignored_series_options`, file `debian_target` and hunk `forbidden_fuzz`.
Run the real package build too: the check cannot reproduce the source
unpack, packaging overlay or build rules.

### Try omitting the next patch

```sh
bquilt check --omit-next
```

Preview the removal of the first unapplied entry and simulate the
rest in order. The applied prefix, patch sources, series and working
tree stay unchanged. Even a clean replay and a successful reverse
match cannot establish that the change was merged upstream.

`--json` adds `omitted` with the original `index`, `name`, `series`,
line number `line` and exact `removed_line` bytes. The summary excludes
this entry; subsequent patches retain their original indices. Both
`--omit-next` and `--profile` accept `--report`, `--json` and `--strict`.
Choose one mode: `--omit-next`, `--profile`, `--prefix`, `--explain` or
`--refresh-plan`.

### Refresh selected patches

```sh
bquilt check --refresh-plan
bquilt push -a --refresh-only fix.patch
```

`check --refresh-plan` shows exact, offset and fuzzy matches and stops
at the first blocker. Review the proposed ranges, context and edits,
especially for fuzzy matches. Add `--json` for the proposed `replacement`
bytes and the first blocked `stop_index` (or `null`). File labels,
timestamps, paths, modes and patch headers stay intact.

Repeat `--refresh-only PATCH` for each distinct, exact unapplied name.
Include every patch that needs fuzz. bquilt verifies that the entire
pending series replays with zero fuzz to the same result before writing.
It computes each replacement at that patch's position in the series.
Unselected sources keep their original bytes. Use local, unlinked
patches. If `.pc` already exists, it must contain quilt version metadata.
Rewrites need uncompressed unified diffs with one section per file and
no special permission bits on the patch source. Ordinary
`push -a --refresh` refreshes every patch.

Keep a copy of the patch directory. An ordinary failure rolls back the
push and source replacements. After a process interruption, `recover`
restores the working files and stack; check the patch sources separately.

### Inspect stack health

```sh
bquilt doctor
bquilt doctor --json > ../stack-health.json
```

`doctor` checks metadata and backup paths without replaying the patches.
Use `check` to find out whether the remaining patches apply. If `doctor`
reports a pending transaction, follow the [recovery steps](#recover-an-interrupted-push)
before running other stack commands.

`check`, `reorder` and quilt-mode `doctor` read plain, gzip and zstd patches
in-process. On rapid stacks `doctor` reads raw patch bytes like rapid push.
Compressed input has a 256 MiB decompressed limit. Other compression
formats require a separate decompressor and cannot be inspected this way.
`doctor` refuses linked patch directories, including those from `setup`.
If a file in the working root looks like an interrupted write, `doctor`
may read the whole series to see whether a patch targets that name.
Inspect any `interrupted_operation` finding before removing a file.

`doctor --json` writes a single object to stdout and exits with status 1
on findings. `summary` gives `healthy`, the number of `findings`, the
`layout` (`quilt`, `rapid` or `uninitialized`), `applied` and `total`.
Unavailable layout and counts are `null`. The `findings` array is sorted
by path bytes, `kind` and `message`. Check `kind` in scripts, for example
`pending_transaction`, `missing_backup`, `orphan_backup`, `broken_series`
or `inspection_error`. Decode each `path` using the same Latin-1 rule as
for `check`. A healthy report has an empty `findings` array.

### Reorder the remaining series

```sh
bquilt reorder                 # Preview old and new series positions
bquilt reorder --apply         # Recompute, verify and replace the series
```

Suppose `one` is applied, `two` fails on `f`, `three` edits `f`, and
`four` and `five` edit `g` in order. If both edits to `g` apply exactly,
the proposed order is `one four five two three`. The applied prefix stays
fixed. The two groups keep their internal order. Offsets, fuzz, ambiguous
matches, possible duplicates and multiply linked targets prevent a patch
from moving forward.
Check for dependencies across files, such as a caller that needs a new
function. The simulation cannot infer those.

Reordering requires a regular series with one hard link and no special
permission bits. Patch sources must be local and readable. It refuses
linked sources, malformed input and unexpected backups for unapplied
patches. `--apply` must be explicit;
`QUILT_REORDER_ARGS` is ignored. Leave other tools idle while it runs.
Only the series changes. Options and inline comments travel with each
entry. Standalone comments, blank lines and line endings stay in place.
Success means the proposal was verified or no moves were available.
Run `check` again to see what still needs fixing.

### Apply a series with editable backups

```sh
bquilt --quilt push -a --threads 16
bquilt pop
bquilt push
```

Workers can stage independent patches concurrently. The stack advances
in series order, with an original for every file changed by each patch.
If two patches edit one file, popping the second restores the result of
the first. A failed patch stops the push at the same point as a serial
run. The default is one worker. `--refresh` always runs serially.

### Collect rejects from one push

```sh
bquilt push -a --rejects-to run-1
```

Choose an unused relative path with an existing parent inside the
working tree. If text hunks fail, read `run-1/manifest.json`. It records
`patch`, `reverse` and a `rejects` array. Each entry gives the `target`,
numbered `.rej` file and `hunks` with their original `number` and
diagnostic `line`. Names use the same byte encoding as `check --json`.
Existing `.rej` files stay untouched. Successful earlier patches remain
applied and the failed patch stays pending. Fix it and retry with a new
directory. A clean push, parse error or binary-only failure creates no
report.

Use local patch sources and a serial push. Omit `-f`, `--leave-rejects`,
`--merge`, `--transactional`, `--refresh` and `--refresh-only`.

### Recover an interrupted push

Start a serial push with `bquilt --quilt push -a --transactional`.
If a patch fails, bquilt attempts to undo the entire invocation. You
can also select a count or a patch name. The journal requires extra
space under `.pc`. Omit `-f`, `--leave-rejects`, `--refresh` and
multiple workers when using this option. Transactions refuse files
with special permission bits or without owner read permission. They
also refuse to edit both a path and one of its descendants.

If the process stops unexpectedly or reports an incomplete rollback:

1. Keep the tree and patches unchanged. Recover with the same bquilt
   build, `QUILT_PC` and configuration as for the push. The journal
   format changed during 0.1.4 development.
2. Run `bquilt doctor` to inspect the stack without writing anything.
3. If an unfinished transaction is reported, run `bquilt recover`.
   Save any intervening edits separately before resolving conflicts.
   Run `doctor` again before retrying the push.

Recovery requires the journal. Ordinary pushes and rapid pushes do
not create one. A transaction protects against process interruption;
power loss can also destroy unsynced journal data. Keep separate backups.
The journal lives under `QUILT_PC`, at `.pc/.bquilt-journal` by default.
While it exists, only `doctor` and `recover` can open the stack. Keep
other tools idle and leave the journal and backups in place. Recovery checks the
series, file contents and modes and refuses unexpected changes. It
does not recreate hard-link relationships. A newly initialized `.pc`
can remain after rollback. An interruption can leave `.bquilt.*`
temporary files. `doctor` checks the root and stack directories. Also
look in the directories of edited files, since it skips unrelated
subtrees. Inspect temporary files before removing any: they may
contain an earlier file version.

### Patches in a subdirectory

In quilt mode, a line such as `fix.patch -p1 -d src` in `patches/series`
applies `a/lib.c` to `src/lib.c`. The backup is `.pc/fix.patch/src/lib.c`.
`refresh` keeps the directory option and writes paths relative to `src`.
It can shorten the entry to `fix.patch -d src` because `-p1` is the default.
When adding files from the stack root, use their full paths, for example
`bquilt add src/helper.c`.

Use `-d DIR`, `-dDIR`, `--directory DIR` or `--directory=DIR` once per
entry. For names starting with `-` or `#`, attach the value, for example
`--directory=-drafts`. The directory must exist under the stack root before `push`
starts. Symlinks, parent traversal and stack metadata are refused.
Putting a subdirectory in `QUILT_PATCH_OPTS` would make replay depend
on the current environment, so bquilt rejects it. If an old stack has
backups outside the recorded directory, even `pop -f` stops. Check the
series against the backup paths before retrying.

### Apply a large series

For a tree in `work/` with `work/series` and patch files under `patches/`:

```sh
bquilt --rapid push -d work -p "$PWD/patches" --threads 8 -a --dry-run
bquilt --rapid push -d work -p "$PWD/patches" --threads 8 -a --stats
```

Replace `-a` with a count or patch name to stop earlier. Without `-d`
and `-p`, bquilt reads `series` and `patches/` in the current directory.
Each series entry can specify a strip count (`-p1` by default) and `-R`
for reverse application. `-F N` allows up to N lines of fuzz (default
zero). `-A multiapply` reports hunks that match in more than one place.
`--stats` prints the number and total size of files loaded. `--mmap`
maps input files into memory. Keep those files unchanged during the run.
`--threads N` overrides `RAPIDQUILT_THREADS`. `RAPIDQUILT_WRITE_BUFFER_SIZE`
sets the write buffer size in bytes.

On a hunk failure, bquilt exits with status 1. Successful patches stay
applied, `.pc/applied-patches` records progress, and `.rej` files show
what failed. bquilt skips a reject if its parent directory does not yet
exist. Correct the patch and repeat the push to resume.

By default, rapid mode only saves backups on failure, for up to 100
patches. `-b always --backup-count all` keeps backups on success too.
For a stack you intend to edit and pop, start with `--quilt`.

### Generate documentation

These commands work outside a patch tree. `bquilt man` writes the main
page in roff to stdout. `--list` prints the 37 command names, including
`man` and `completions`. Pass a name to read that command's page.

```sh
bquilt man --list
bquilt man check | man -l -
bquilt man push | man -l -
bquilt completions bash > bquilt.bash
bquilt completions zsh > _bquilt
bquilt completions fish > bquilt.fish
```

The [installed manuals and completions](install.md#manuals-and-shell-completions)
come from the same executable. `man bquilt-push` covers both workflows.
For workflow-specific suggestions, type `bquilt --quilt push --` or
`bquilt --rapid push --` and press Tab. After `bquilt check --explain`
or `bquilt push -a --refresh-only` and a space, Tab suggests unapplied
patches. Completion calls `series` or
`unapplied` with `--quiltrc -`, so it skips configuration files. Both queries
can read a top-level `series` and `.pc/applied-patches` after a rapid push.
With bquilt 0.1.4, type the patch name yourself after a rapid push.
