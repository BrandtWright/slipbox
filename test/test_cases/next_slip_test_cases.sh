# shellcheck shell=sh

################################################################################
# Fixtures
################################################################################

injection_marker="${TMPDIR}/injected"
unsafe_generator_error="Error: UUID_GENERATOR contains unsafe characters."

################################################################################
# Given Steps
################################################################################

a_uuid_generator_of() {
    UUID_GENERATOR="${1}"
    export UUID_GENERATOR
}

a_uuid_generator_that_prints() {
    # ${1}: what the generator prints
    generator="${TMPDIR}/fake-uuidgen"
    printf '#!/bin/sh\nprintf "%%s\\n" "%s"\n' "${1}" >"${generator}" &&
        chmod +x "${generator}" &&
        a_uuid_generator_of "${generator}"
}

a_uuid_generator_that_fails() {
    # Prints a valid ID but exits 3, which must not become snote's status.
    generator="${TMPDIR}/failing-uuidgen"
    printf '#!/bin/sh\necho 0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13\nexit 3\n' \
        >"${generator}" &&
        chmod +x "${generator}" &&
        a_uuid_generator_of "${generator}"
}

# The generator length limit is 256 characters. It is written out here rather
# than taken from snote, so that a changed limit in snote is caught.
a_uuid_generator_that_is_too_long() {
    a_uuid_generator_of "$(repeat a 257)"
}

a_uuid_generator_at_the_length_limit() {
    a_uuid_generator_of "$(repeat a 256)"
}

a_uuidgen_that_cannot_generate_random_ids() {
    # Shadow uuidgen with one that fails, so snote uses its own generator.
    mkdir -p "${TMPDIR}/bin" &&
        printf '#!/bin/sh\nexit 1\n' >"${TMPDIR}/bin/uuidgen" &&
        chmod +x "${TMPDIR}/bin/uuidgen" || return 1
    PATH="${TMPDIR}/bin:${PATH}"
}

the_path_to_uuidgen_as_the_uuid_generator() {
    uuidgen_path=$(command -v uuidgen) ||
        skip_scenario "uuidgen is not installed"
    a_uuid_generator_of "${uuidgen_path}"
}

################################################################################
# When Steps
################################################################################

a_user_requests_the_next_slip_id() {
    exercise_sut -n
}

a_user_requests_twenty_slip_ids() {
    : >"${SLIPBOX_TEST_STDOUT}"
    i=0
    while [ "${i}" -lt 20 ]; do
        in_sut_environment "${SUT}" -n \
            >>"${SLIPBOX_TEST_STDOUT}" 2>>"${SLIPBOX_TEST_STDERR}" ||
            { record_exit_status "$?" && return 0; }
        i=$((i + 1))
    done
    record_exit_status 0
}

a_user_requests_the_next_slip_id_with_an_operand() {
    exercise_sut -n "bad arg"
}

################################################################################
# Then Steps
################################################################################

no_injected_command_ran() {
    if [ -e "${injection_marker}" ]; then
        report_mismatch "no file at" "${injection_marker}" \
            "a file was created at" "${injection_marker}"
        return 1
    fi
}

################################################################################
# Next Slip
################################################################################

next_slip_fails_with_usage_when_given_an_operand_test_case() {
    When a_user_requests_the_next_slip_id_with_an_operand
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "${SLIPBOX_USAGE_MESSAGE}"
}

next_slip_prints_a_valid_slip_id_test_case() {
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_a_valid_slip_id_to_stdout
}

next_slip_generates_a_valid_slip_id_without_uuidgen_test_case() {
    Given a_uuidgen_that_cannot_generate_random_ids
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_a_valid_slip_id_to_stdout
}

next_slip_generates_distinct_slip_ids_without_uuidgen_test_case() {
    Given a_uuidgen_that_cannot_generate_random_ids
    When a_user_requests_twenty_slip_ids
    Then it_succeeds
    And it_writes_distinct_valid_slip_ids_to_stdout 20
}

################################################################################
# UUID_GENERATOR: Accepted Values
################################################################################

next_slip_accepts_a_uuid_generator_command_name_test_case() {
    Given a_uuid_generator_of "uuidgen"
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_a_valid_slip_id_to_stdout
}

next_slip_accepts_a_uuid_generator_path_test_case() {
    Given the_path_to_uuidgen_as_the_uuid_generator
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_a_valid_slip_id_to_stdout
}

next_slip_ignores_an_empty_uuid_generator_test_case() {
    Given a_uuid_generator_of ""
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_a_valid_slip_id_to_stdout
}

next_slip_prints_the_id_from_the_uuid_generator_test_case() {
    Given a_uuid_generator_that_prints "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13"
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_to_stdout "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13"
}

next_slip_prints_an_uppercase_generated_id_in_lowercase_test_case() {
    Given a_uuid_generator_that_prints "0D5D1C6E-3E0F-4B5A-9C51-2F4B0E8A7D13"
    When a_user_requests_the_next_slip_id
    Then it_succeeds
    And it_writes_to_stdout "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13"
}

next_slip_fails_when_the_uuid_generator_prints_an_invalid_id_test_case() {
    Given a_uuid_generator_that_prints "not-a-uuid"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "Error: UUID_GENERATOR must return a valid UUID v4."
    And it_writes_nothing_to_stdout
}

next_slip_fails_when_the_uuid_generator_fails_test_case() {
    Given a_uuid_generator_that_fails
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "Error: UUID_GENERATOR failed: ${generator}"
}

next_slip_fails_when_the_uuid_generator_does_not_exist_test_case() {
    Given a_uuid_generator_of "no-such-uuid-generator"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr \
        "Error: UUID_GENERATOR command not found: no-such-uuid-generator"
}

################################################################################
# UUID_GENERATOR: Rejected Values
#
# Each payload would create ${injection_marker} if the generator were ever
# evaluated by a shell, so the scenarios check that it was not, rather than
# relying on the exit status alone.
################################################################################

next_slip_rejects_command_injection_test_case() {
    Given a_uuid_generator_of "uuidgen; touch ${injection_marker}"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_pipe_injection_test_case() {
    Given a_uuid_generator_of "uuidgen | tee ${injection_marker}"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_backtick_injection_test_case() {
    Given a_uuid_generator_of "\`touch ${injection_marker}\`"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_command_substitution_injection_test_case() {
    Given a_uuid_generator_of "\$(touch ${injection_marker})"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_background_process_injection_test_case() {
    Given a_uuid_generator_of "uuidgen & touch ${injection_marker}"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_redirection_injection_test_case() {
    Given a_uuid_generator_of "uuidgen > ${injection_marker}"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And no_injected_command_ran
}

next_slip_rejects_wildcards_test_case() {
    Given a_uuid_generator_of "echo *"
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And it_writes_nothing_to_stdout
}

next_slip_rejects_quotes_test_case() {
    Given a_uuid_generator_of "echo \"test\""
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
    And it_writes_nothing_to_stdout
}

next_slip_accepts_a_uuid_generator_at_the_length_limit_test_case() {
    Given a_uuid_generator_at_the_length_limit
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr \
        "Error: UUID_GENERATOR command not found: $(repeat a 256)"
}

next_slip_rejects_an_overly_long_uuid_generator_test_case() {
    Given a_uuid_generator_that_is_too_long
    When a_user_requests_the_next_slip_id
    Then it_fails_with_an_error
    And it_writes_to_stderr "${unsafe_generator_error}"
}
