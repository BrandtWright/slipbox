# Contributing

Thanks for your interest in `snote`. This guide covers how the project is
put together and what a change needs before it is merged. For what `snote`
does, read the [README](README.md); its "Scripting with snote" section is
the specification.

## Design principles

`snote` is deliberately a small building block for scripts and other tools.
Its command-line interface (options, use of stdin, stdout and stderr, exit
statuses, and the `$SLIPBOX/<id>/README.md` layout) is a stable contract.
Any change to it is a breaking change and needs a new major version.

- Data on stdin (only `-s` reads it), control in options, one action per run.
- stdout carries only data, and nothing when a command fails. Messages for
  people go to stderr and are not part of the contract.
- Exit statuses are grouped by how a caller would respond: 0 success, 1 a
  problem with the environment or the system, 2 usage error, 3 no such slip,
  4 invalid input, 5 cache locked. A new failure belongs to one of these
  groups; don't add a status per message.
- There is no delete command, by design: removing a slip stays a deliberate
  act outside `snote`. Likewise no interactive prompts.
- Validation is strict. Don't accommodate malformed slips; report them (for
  example, `-r` skips them with a warning) so they can be fixed.

## Repository layout

| Path | Contents |
|------|----------|
| `src/snote` | The program: a single POSIX shell script |
| `man/snote.1` | The man page (mdoc) |
| `test/cli_tests` | The test runner |
| `test/helpers/` | The scenario DSL, step definitions, and report formats |
| `test/test_cases/` | The specifications, one file per command or concern |
| `Makefile` | Install, lint, and test targets (POSIX make) |
| `.github/workflows/test.yml` | CI on Linux (dash, GNU tools) and macOS (BSD tools) |

## Development setup

You need the runtime requirements from the README, plus:

- [ShellCheck](https://www.shellcheck.net/) for `make lint`
- `mandoc` (optional) to lint the man page; `make lint` skips it if missing
- `entr` (optional) for `make watch`
- `dash`, `busybox`, or `mksh` (optional) to test with other shells

```sh
make                          # lint and test
make check-deps               # check the runtime requirements
make lint                     # shellcheck, plus mandoc -T lint on the man page
make test                     # the test suite (TAP version 14)
make watch                    # re-run the tests when a tracked file changes

./test/cli_tests -o spec      # grouped, human-readable output
./test/cli_tests -v           # also show passing steps; keep the test run dir
./test/cli_tests -F save_slip # run one test case file
./test/cli_tests -f 'cache'   # run the test cases whose name matches a regex
prove --exec '' test/cli_tests  # run under a TAP harness
```

The tests run `snote` through its `#!/usr/bin/env sh` line, so they use
whichever `sh` comes first on `PATH`. To test `snote` with another shell,
put a directory with an `sh` link to that shell first on `PATH`:

```sh
mkdir -p /tmp/dash-bin && ln -sf "$(command -v dash)" /tmp/dash-bin/sh
PATH="/tmp/dash-bin:$PATH" dash ./test/cli_tests
```

On Linux, also try the uutils implementation of the core utilities (the
default on recent Ubuntu) if you change how `snote` uses them: CI runs on
it, and it differs from GNU in places, such as `mkdir` not being atomic.

## Code conventions

- **POSIX shell only.** `snote`, the Makefile, and the test suite must work
  with dash, bash, busybox sh, and mksh, and with both GNU and BSD
  utilities. No `local`, arrays, `[[ ]]`, `${var//}`, `echo -e`, or
  GNU-only options; where GNU and BSD differ (as `stat` does), try one and
  fall back to the other. macOS runs `/bin/sh` as bash 3.2, which has two traps of its own:
  write `"$@"`, not `"${@}"` (under `set -u` the braced form fails when
  there are no arguments), and inside `$(...)` give `case` patterns an
  opening parenthesis, as in `(a | b)`. `snote` runs under `set -eu`.
- **Constants** live at the top of `src/snote`: messages, limits, exit
  statuses (`SLIPBOX_EXIT_*`), and the usage text. No `readonly`.
- **Names.** `is_*` functions answer a question and return 0 or 1 without
  output. `validate_*` functions exit with a message when a check fails.
  `get_*_or_fail` functions print a value or report an error and return 1.
  Each command is a `handle_<action>` function; the script only defines
  functions until its last line, `main "$@"`.
- **Function headers** describe arguments, globals, output, and return
  value, in the format used throughout the script.
- **Errors** go through `print_error`, or `fail_with`, which also takes the
  exit status. Errors start with `Error:` and warnings with `Warning:`.
- **Writes are atomic.** Slip files and the cache are written to a temporary
  file in the slipbox and renamed into place, with the cache lock held.
  Temporary files are registered with `register_temp_file` so they are
  removed on every exit path.
- **Keep cohesive functions whole.** `get_tags_or_fail`,
  `process_single_slip`, and `write_cache_entry` are longer than most
  because their steps depend on shared state; splitting them would scatter
  one operation across several functions.

## Tests

The tests are behaviour specifications, and every change to `snote` comes
with one. They live in `test/test_cases/*_test_cases.sh`. The runner
executes every function named `*_test_case` in its own subshell, with a
fresh copy of the helpers, its own `TMPDIR`, and a clean environment for
`snote` (`env -i` plus the variables the Given steps arrange). Output is TAP
version 14, or grouped text with `-o spec`.

Scenarios use Given/When/Then/And steps from `test/helpers/dsl.sh`:

```sh
save_slip_fails_when_the_slip_id_is_invalid_test_case() {
    Given an_invalid_slip_id
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}
```

- **Given** steps (`test/helpers/given_steps.sh`) are noun phrases that
  arrange state, and return non-zero if they cannot; the scenario is then
  reported as an error rather than a failure.
- **When** steps describe what a user does and call `exercise_sut` or
  `exercise_sut_with_stdin` (`test/helpers/sut.sh`). Steps used by one file
  only are defined at the top of that file.
- **Then** steps (`test/helpers/then_steps.sh`) check one outcome each and
  call `report_mismatch` before returning non-zero. They start with `it_`
  for the behaviour of `snote` or `the_` for the resulting state. Every
  Then and And step is checked, even after one fails.
- Only steps can fail a scenario. A plain command between steps is not
  checked, so write checks as Then steps.
- Failure steps name the exit status group (`it_fails_with_an_error`,
  `it_fails_with_a_usage_error`, `it_fails_because_there_is_no_such_slip`,
  `it_fails_with_invalid_input`, `it_fails_because_the_cache_is_locked`)
  and also check that stdout is empty.
- The tests write out the exit statuses, the cache record separator, and
  the tag (64) and generator (256) length limits themselves instead of
  reading them from `snote`, so a wrong constant in `snote` is caught.
  Messages are taken from `snote`'s `SLIPBOX_*` constants.
- `interface_contract_test_cases.sh` covers the parts of the contract that
  span commands, such as only `-s` reading stdin.
- Steps that remove permissions skip the scenario when run as root.
- Test runs live in `${TMPDIR:-/tmp}/snote-tests.*` (kept with `-v`); the
  path must not contain whitespace, since `snote` rejects such slipboxes.
- `test/.shellcheckrc` explains the two ShellCheck checks the suite
  disables.

A good test fails when `snote` is broken. When you add one, break the code
it covers on purpose and check that the test catches it.

## Documentation

The contract is written down in three places that must agree: the
"Scripting with snote" section of the README, the man page, and the usage
text in `src/snote` (which the README quotes exactly). A change to one
usually means a change to all three, and a line in the changelog.

## Commits and pull requests

- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/)
  (`fix(snote): ...`, `docs: ...`, `test: ...`); mark a breaking change
  with `!` and explain it in the body.
- Before opening a pull request, run `make`, and the tests with another
  shell if you have one (see above). CI runs the same checks on Linux and
  macOS.
- Add an entry under "Unreleased" in `CHANGELOG.md` for any change a user
  would notice.

## Releases

`snote` follows [Semantic Versioning](https://semver.org/), applied to the
contract described above. To release:

1. Rename "Unreleased" in `CHANGELOG.md` to the new version and date.
2. Set `SLIPBOX_VERSION` in `src/snote` and the `.Dd` date in
   `man/snote.1`.
3. Commit (`chore(release): X.Y.Z`), then tag the commit `vX.Y.Z`.
