# TODO

Open work. None of it changes the command-line contract.

## Tests

- [ ] Hostile input to every command: unusual bytes in slip IDs, titles, and
  tags, and YAML that tries to smuggle in other types or documents
- [ ] Very large slips, and slipboxes with thousands of slips

## Code comments

- [ ] Explain the `awk` programs (title extraction, cache listing) step by
  step
- [ ] Note the remaining POSIX workarounds where they are used

## Ideas

Worth doing only if re-indexing becomes slow in practice; both add
complexity.

- Read every slip's title and front matter in one `awk` pass and check all
  front matter with one `yq` call, instead of one `yq` call per slip that
  has front matter. Malformed front matter must still skip only that slip.
- Re-index in parallel, with a progress indicator, for very large slipboxes.
