# shellcheck shell=sh

################################################################################
# The command-line contract (README, "Scripting with snote") that is not
# covered by a single command's specifications: only `-s` reads stdin, `-g`
# and `-s` round-trip a slip exactly, and commands that produce no data leave
# stdout empty.
################################################################################

################################################################################
# Given Steps
################################################################################

input_on_stdin() {
    printf '# Not For snote\n\nThis input should be left unread.\n' \
        >"${TMPDIR}/stdin"
}

a_uuid_generator_that_reads_stdin() {
    generator="${TMPDIR}/greedy-uuidgen"
    printf '#!/bin/sh\ncat >/dev/null\necho %s\n' \
        "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" >"${generator}" &&
        chmod +x "${generator}" || return 1
    UUID_GENERATOR="${generator}"
    export UUID_GENERATOR
}

slip_contents_with_blank_lines_at_both_ends() {
    slip_contents='

---
tags:
  - tag-one
---


# Spacious Slip


Body text.



'
}

slip_contents_without_a_final_newline() {
    slip_contents='# Unterminated Slip

The last line has no newline.'
}

################################################################################
# When Steps
################################################################################

a_user_runs_it_with_input_on_stdin() {
    # Run the SUT with ${TMPDIR}/stdin on stdin, then keep whatever the SUT
    # did not read, so a Then step can check it was left alone.
    {
        in_sut_environment "${SUT}" "$@" \
            >"${SLIPBOX_TEST_STDOUT}" 2>"${SLIPBOX_TEST_STDERR}"
        status=$?
        cat >"${TMPDIR}/unread"
    } <"${TMPDIR}/stdin"
    record_exit_status "${status}"
}

a_user_saves_what_get_prints() {
    # snote -g <id> | snote -s <id>
    in_sut_environment "${SUT}" -g "${slip_id}" 2>"${SLIPBOX_TEST_STDERR}" |
        in_sut_environment "${SUT}" -s "${slip_id}" \
            >"${SLIPBOX_TEST_STDOUT}" 2>>"${SLIPBOX_TEST_STDERR}"
    record_exit_status "$?"
}

################################################################################
# Then Steps
################################################################################

it_leaves_stdin_unread() {
    read_exactly "${TMPDIR}/stdin"
    expected="${contents}"
    read_exactly "${TMPDIR}/unread"
    expect_equal "stdin left unread" "${expected}" "${contents}"
}

################################################################################
# Only -s Reads stdin
################################################################################

next_slip_leaves_stdin_unread_test_case() {
    Given input_on_stdin
    When a_user_runs_it_with_input_on_stdin -n
    Then it_succeeds
    And it_leaves_stdin_unread
}

next_slip_keeps_stdin_from_the_uuid_generator_test_case() {
    Given input_on_stdin
    And a_uuid_generator_that_reads_stdin
    When a_user_runs_it_with_input_on_stdin -n
    Then it_succeeds
    And it_leaves_stdin_unread
}

get_slip_leaves_stdin_unread_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And input_on_stdin
    When a_user_runs_it_with_input_on_stdin -g "${slip_id}"
    Then it_succeeds
    And it_leaves_stdin_unread
}

list_slips_leaves_stdin_unread_test_case() {
    Given an_existing_slipbox
    And an_empty_cache_file
    And input_on_stdin
    When a_user_runs_it_with_input_on_stdin -l
    Then it_succeeds
    And it_leaves_stdin_unread
}

regenerate_cache_leaves_stdin_unread_and_stdout_empty_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And input_on_stdin
    When a_user_runs_it_with_input_on_stdin -r
    Then it_succeeds
    And it_leaves_stdin_unread
    And it_writes_nothing_to_stdout
}

help_leaves_stdin_unread_test_case() {
    Given input_on_stdin
    When a_user_runs_it_with_input_on_stdin -h
    Then it_succeeds
    And it_leaves_stdin_unread
}

version_leaves_stdin_unread_test_case() {
    Given input_on_stdin
    When a_user_runs_it_with_input_on_stdin -v
    Then it_succeeds
    And it_leaves_stdin_unread
}

################################################################################
# -g and -s Round-Trip a Slip Exactly
################################################################################

saving_what_get_prints_keeps_blank_lines_test_case() {
    Given a_valid_slip_id
    And slip_contents_with_blank_lines_at_both_ends
    And an_existing_slip_file
    When a_user_saves_what_get_prints
    Then it_succeeds
    And it_writes_nothing_to_stdout
    And the_slip_file_contains_exactly "${slip_contents}"
}

saving_what_get_prints_keeps_a_missing_final_newline_test_case() {
    Given a_valid_slip_id
    And slip_contents_without_a_final_newline
    And an_existing_slip_file
    When a_user_saves_what_get_prints
    Then it_succeeds
    And it_writes_nothing_to_stdout
    And the_slip_file_contains_exactly "${slip_contents}"
}
