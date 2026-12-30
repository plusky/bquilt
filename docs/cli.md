# bquilt CLI

```text
bquilt [--quilt | --rapid] [--quiltrc FILE] COMMAND [OPTIONS]
```

`bquilt --help` lists commands. Use `bquilt COMMAND -h` for syntax and
`man bquilt-COMMAND` for options and examples. For example:

```console
$ bquilt --quilt push -h
Usage: bquilt push [-afqvm] [--merge[=diff3]] [--fuzz=N] [--refresh] [--leave-rejects] [--color[=WHEN]] [N|PATCH]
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

| Task | Quilt commands |
|---|---|
| Inspect the stack | `series`, `applied`, `unapplied`, `top`, `next`, `previous`, `files`, `patches` |
| Manage patches | `new`, `push`, `pop`, `delete`, `rename`, `fork`, `import`, `fold`, `refresh` |
| Track files | `add`, `remove`, `edit`, `vi`, `revert`, `snapshot` |
| Review and share | `diff`, `header`, `annotate`, `graph`, `grep`, `mail` |
| Prepare a tree | `setup`, `upgrade` |

Quilt reads settings from the environment and configuration files.
`--quiltrc FILE` selects a file, and `--quiltrc -` disables configuration
files. Settings include `QUILT_PC`, `QUILT_PATCHES`, `QUILT_SERIES`
and `QUILT_<COMMAND>_ARGS`. Stored patch and series paths take priority
when reopening a stack.
See [compatibility notes](compatibility.md#gnu-quilt-069) for the
supported configuration and setup syntax.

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

### Patches in a subdirectory

In quilt mode, a line such as `fix.patch -p1 -d src` in `patches/series`
applies `a/lib.c` to `src/lib.c`. The backup is `.pc/fix.patch/src/lib.c`.
`refresh` keeps the directory option and writes paths relative to `src`.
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

These commands work outside a patch tree. `man` writes roff to stdout.

```sh
bquilt man --list
bquilt man push | man -l -
bquilt completions bash > bquilt.bash
bquilt completions zsh > _bquilt
bquilt completions fish > bquilt.fish
```
