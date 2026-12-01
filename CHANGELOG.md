# Changelog

All notable changes to `snote` are listed here. The project follows
[Semantic Versioning](https://semver.org/), applied to the command-line
contract in the README ("Scripting with snote") and the man page; changes to
that contract are marked **Breaking**.

## Unreleased

## 1.0.0 - 2026-12-01

The first public release.

- `snote -n`, `-g`, `-s`, `-l`, and `-r` create slip IDs, and print, save,
  list, and re-index slips kept as `$SLIPBOX/<id>/README.md`.
- A documented command-line contract: only `-s` reads stdin, stdout carries
  only data, and exit statuses group failures by how a caller would respond
  (1 environment or system, 2 usage, 3 no such slip, 4 invalid input,
  5 cache locked).
- Strict validation of slip IDs, titles, front matter, and tags. `-r` skips
  and reports slips that fail it, and `-l` refuses to list from a damaged
  cache.
- Atomic writes of slips and the cache, with a lock so that concurrent saves
  and re-indexing do not lose cache entries.
- A man page, and a Makefile that installs both system-wide or into a user
  prefix such as `~/.local`.
- A behaviour-driven test suite with TAP output, run in CI on Linux and
  macOS.
