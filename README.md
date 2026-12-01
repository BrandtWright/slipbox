# Slipbox

A small command-line tool for keeping a slipbox: a collection of short
Markdown notes, in the spirit of a Zettelkasten.

`snote` keeps each note (a *slip*) as Markdown in its own directory, named by a
UUIDv4, and maintains a cache of titles and tags for fast listing. It is a
single POSIX shell script, meant to be used on its own or as a building block
for scripts and tools such as `fzf`.

## Requirements

- A POSIX shell (`/bin/sh`) and the standard utilities (`awk`, `sed`, `tr`,
  `find`, `mktemp`, and so on). GNU and BSD versions both work.
- [`yq`](https://github.com/mikefarah/yq) **v4, by Mike Farah**, for saving
  slips and rebuilding the cache. Another program is also packaged as `yq` (a
  Python wrapper around `jq`) and will not work. Check with `yq --version`,
  which should mention `mikefarah/yq`.
- `uuidgen` (optional; without it `snote -n` generates IDs from
  `/dev/urandom`)
- `make`, to install

Run `make check-deps` to check them.

## Install

```sh
make install                          # /usr/local/bin/snote (may need sudo)
make install PREFIX="$HOME/.local"    # ~/.local/bin/snote
make uninstall PREFIX="$HOME/.local"  # remove it again
```

This also installs the man page, `snote(1)`, under `$PREFIX/share/man`.
`BINDIR` and `MANDIR` override those directories directly, and `DESTDIR`
stages the install for packaging (`make install DESTDIR="$pkgdir" PREFIX=/usr`).

## Setup

Point `SLIPBOX` at the directory that holds your slips. `snote -s` creates it
on first use.

```sh
export SLIPBOX="$HOME/notes"
```

The path may not contain spaces or shell metacharacters; see
[Environment](#environment).

## Usage

```text
Usage: snote -h | -v | -n | -g <id> | -s <id> | -r | -l

Options (exactly one):
  -h        Show this help message
  -v        Show version information
  -n        Generate a new UUIDv4 slip ID
  -g <id>   Print the slip with the given ID
  -s <id>   Save a slip with the given ID from stdin
  -r        Regenerate the slip cache
  -l        List slips
```

Create a slip, list slips, and read one back:

```console
$ id=$(snote -n)
$ snote -s "$id" <<'EOF'
---
tags:
  - zettelkasten
  - reading
---

# How to Take Smart Notes

Notes on Ahrens.
EOF
$ snote -l
e4b0e38c-26ee-4d9d-a3b7-e67272f227be	How to Take Smart Notes	#zettelkasten #reading
$ snote -g "$id"
```

## Scripting with snote

`snote` is a building block for scripts and other tools. Its command-line
interface is a stable contract. `snote` follows
[Semantic Versioning](https://semver.org/): a change to anything in this
section is a breaking change, made only in a new major version and listed in
the [changelog](CHANGELOG.md). The same contract is in the man page,
`snote(1)`.

### Principles

- **Data on stdin, control in options.** Only `-s` reads stdin; every other
  command leaves it unread. Each invocation performs exactly one action.
- **stdout is for data, stderr is for people.** stdout carries only what you
  asked for, and nothing at all when a command fails. Errors, warnings, and
  progress go to stderr, and their wording may change: don't parse stderr,
  use the exit status.
- **Nothing is deleted.** `snote` has no delete command, by design, and never
  removes a slip.

### Commands

| Command   | Reads stdin    | stdout on success              | stderr on success |
|-----------|----------------|--------------------------------|-------------------|
| `-n`      | no             | one new slip ID and a newline  | nothing |
| `-g <id>` | no             | the slip, byte for byte        | nothing |
| `-s <id>` | the whole slip | nothing                        | nothing |
| `-l`      | no             | one line per slip (see below)  | nothing |
| `-r`      | no             | nothing                        | messages about skipped slips, then `Regeneration complete. N slip(s) processed.` |
| `-h`      | no             | the usage text                 | nothing |
| `-v`      | no             | `snote version X.Y.Z`          | nothing |

### Slip IDs

Slip IDs are RFC 4122 version 4 UUIDs. `snote` accepts them in either case and
always stores and prints them in lowercase.

### Listing format

- `-l` prints one line per slip with exactly three fields, separated by single
  tabs: the slip ID, the title, and the tags. Each line ends with a newline.
- The title never contains a tab or another ASCII control character.
- The tags are separated by spaces, each prefixed with `#`
  (`#zettelkasten #reading`). The field is empty when a slip has no tags, so
  the line ends with a tab.
- The order of the lines is unspecified. Sort them if you need an order, for
  example by title: `snote -l | sort -t "$(printf '\t')" -k 2`.
- `-l` reads the cache. A slip changed outside `snote` is listed correctly
  after `snote -r`.
- In a slipbox that has never been saved to or regenerated there is no cache
  yet, and `-l` fails with status 1. Once there is a cache, an empty slipbox
  lists nothing and `-l` succeeds.
- `-l` checks the whole cache before printing anything. If any record is
  damaged (edited by hand, or written by another program), it prints nothing
  and fails with status 1; `snote -r` rebuilds the cache from the slips.

### Saving and editing

- `-s` reads all of stdin and validates it (a title, valid tags) before
  writing anything; a rejected save changes nothing.
- An existing slip is replaced atomically: a reader sees the old slip or the
  new one, never part of either. `-s` refuses to replace a slip file that is
  a symbolic or hard link.
- `snote -g "$id" | snote -s "$id"` leaves a slip byte for byte unchanged, so
  a slip is edited by reading it into a temporary copy, changing the copy,
  and saving it back. Saving with `-s` validates the slip and updates the
  cache:

  ```sh
  tmp=$(mktemp)
  snote -g "$id" >"$tmp" && "$EDITOR" "$tmp" && snote -s "$id" <"$tmp"
  rm -f "$tmp"
  ```

- Saves and `-r` may run concurrently; they take turns on a lock. If `snote`
  is killed while holding the lock, the next save or `-r` waits about ten
  seconds, then fails with status 5 and names the lock file to remove.

### Exit status

| Status | Meaning |
|--------|---------|
| 0 | Success |
| 1 | A problem with the environment or the system: `SLIPBOX` unset or unusable, missing permissions, an unsupported `yq`, an unusable or failing `UUID_GENERATOR`, a missing or damaged cache (`-l`), a slip file that is a link (`-s`), or a failed write |
| 2 | Usage error: no option, an unknown option, a missing option argument, more than one action, or an extra operand |
| 3 | No such slip (`-g`) |
| 4 | Invalid input: a missing, malformed, or unsafe slip ID, or slip contents that fail validation |
| 5 | The cache is locked by another `snote` process; try again |

### Environment

- `SLIPBOX` (required): the slipbox directory. The path may not contain
  spaces, tabs, newlines, or shell metacharacters
  (`` $ ` * ? [ ] { } | & ; < > ( ) ' " ``). A path that does not exist yet
  may not contain `.` or `..` components.
- `UUID_GENERATOR` (optional): a command for `-n` to run instead of `uuidgen`,
  named by letters, digits, `_`, `-`, `.`, and `/`. It must print a version 4
  UUID.

### On-disk layout

- Stable: each slip is `$SLIPBOX/<id>/README.md`, where `<id>` is its
  lowercase slip ID. A slipbox or slip directory that `-s` creates gets mode
  700, and a new slip file mode 600; a slip file that is replaced keeps its
  mode.
- Internal: `$SLIPBOX/.cache`, the lock file `$SLIPBOX/.cache.lock`, and
  temporary files named `$SLIPBOX/.snote.*` are not part of the contract and
  may change; use `-l` rather than reading the cache.
- Other entries are left alone. Hidden entries and plain files in the slipbox
  are ignored, `-r` warns about (and skips) directories that are not slips,
  and files next to `README.md` in a slip directory, such as attachments, are
  never read or changed.

### Syncing a slipbox

A slipbox is plain files, so it can be synced between machines (for example
with Syncthing or a git repository). The lock only works between `snote`
processes on one machine, so:

- Exclude `.cache.lock` and `.snote.*` from syncing. A synced lock file
  makes `snote` on the other machine wait and fail with status 5.
- Either sync `.cache` too and run `snote -r` after a sync brings in changed
  slips, or exclude it and run `snote -r` on each machine.

## Slip Format

- Slips are text with LF (Unix) line endings. With CRLF line endings the
  front matter is not recognised.
- A slip must have a title: the first line outside fenced code blocks that
  starts with `#` and a space or tab (`# Title`). That line must have text;
  indented and underlined (`===`) headings are not titles. A closing
  sequence (`# Title #`) is not part of the title, tabs in a title become
  spaces, and other ASCII control characters are dropped.
- Optional YAML front matter between `---` lines at the top is a mapping
  (`key: value` lines), or empty apart from comments. Its `tags` key, if
  present, is a sequence of strings of 1 to 64 letters, digits, underscores,
  or hyphens. YAML reads a tag made only of digits as a number, so quote it
  (`- "2024"`). Other keys are kept but not read.

## Development

```sh
make          # lint and test
make test     # test/cli_tests; see its -h for output formats and filters
make lint     # shellcheck, and mandoc -T lint on the man page if installed
make watch    # re-run tests on change (needs entr)
```

The tests are behaviour specifications written as Given/When/Then scenarios.
See [CONTRIBUTING.md](CONTRIBUTING.md) for the design principles, code and
test conventions, and how to propose a change.

## License

[MIT](LICENSE)
