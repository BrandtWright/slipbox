# shellcheck shell=sh

################################################################################
# When Steps
################################################################################

a_user_requests_a_slip() {
    if [ "${slip_id+set}" = set ]; then
        exercise_sut -g "${slip_id}"
    else
        exercise_sut -g
    fi
}

################################################################################
# Input Validation: Slip ID
################################################################################

get_slip_fails_when_the_slip_id_is_missing_test_case() {
    Given no_slip_id
    When a_user_requests_a_slip
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "Error: option -g requires an argument."
}

get_slip_fails_when_the_slip_id_is_empty_test_case() {
    Given an_empty_slip_id
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_MISSING_SLIP_ID}"
}

get_slip_fails_when_the_slip_id_is_invalid_test_case() {
    Given an_invalid_slip_id
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

get_slip_rejects_a_slip_id_followed_by_another_line_test_case() {
    Given a_slip_id_followed_by_another_line
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

get_slip_rejects_a_slip_id_with_dotdot_path_traversal_test_case() {
    Given a_slip_id_with_dotdot_path_traversal
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

get_slip_rejects_a_slip_id_with_embedded_path_traversal_test_case() {
    Given a_slip_id_with_embedded_path_traversal
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

get_slip_rejects_a_slip_id_with_forward_slashes_test_case() {
    Given a_slip_id_with_forward_slashes
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

get_slip_rejects_a_slip_id_with_backslashes_test_case() {
    Given a_slip_id_with_backslashes
    When a_user_requests_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

################################################################################
# Sanity Checks: Slipbox
################################################################################

get_slip_fails_when_the_slipbox_is_not_set_test_case() {
    Given a_valid_slip_id
    And an_unset_slipbox
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_SET}"
}

get_slip_fails_when_the_slipbox_path_contains_shell_metacharacters_test_case() {
    Given a_valid_slip_id
    And a_slipbox_path_with_shell_metacharacters
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_INVALID_PATH}"
}

get_slip_fails_when_the_slipbox_does_not_exist_test_case() {
    Given a_valid_slip_id
    And a_slipbox_that_does_not_exist
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_PATH_NOT_FOUND}"
}

get_slip_fails_when_the_slipbox_is_not_readable_test_case() {
    Given a_valid_slip_id
    And an_unreadable_slipbox
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_READABLE}"
}

get_slip_fails_when_the_slipbox_is_not_traversable_test_case() {
    Given a_valid_slip_id
    And an_untraversable_slipbox
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_TRAVERSABLE}"
}

################################################################################
# Sanity Checks: Slip Directory
################################################################################

get_slip_fails_when_the_slip_directory_does_not_exist_test_case() {
    Given a_valid_slip_id
    And an_existing_slipbox
    And no_slip_directory
    When a_user_requests_a_slip
    Then it_fails_because_there_is_no_such_slip
    And it_writes_to_stderr "${SLIPBOX_SLIP_NOT_FOUND}"
}

get_slip_fails_when_the_slip_directory_is_not_readable_test_case() {
    Given a_valid_slip_id
    And an_unreadable_slip_directory
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_NOT_READABLE}"
}

get_slip_fails_when_the_slip_directory_is_not_traversable_test_case() {
    Given a_valid_slip_id
    And an_untraversable_slip_directory
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_NOT_TRAVERSABLE}"
}

################################################################################
# Sanity Checks: Slip File
################################################################################

get_slip_fails_when_the_slip_file_does_not_exist_test_case() {
    Given a_valid_slip_id
    And an_existing_slip_directory
    And no_slip_file
    When a_user_requests_a_slip
    Then it_fails_because_there_is_no_such_slip
    And it_writes_to_stderr "${SLIPBOX_CONTENT_NOT_FOUND}"
}

get_slip_fails_when_the_slip_file_is_not_readable_test_case() {
    Given a_valid_slip_id
    And an_unreadable_slip_file
    When a_user_requests_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CONTENT_NOT_READABLE}"
}

################################################################################
# Command Handler
################################################################################

get_slip_prints_the_slip_contents_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    When a_user_requests_a_slip
    Then it_succeeds
    And it_writes_the_slip_contents_to_stdout
}

get_slip_finds_a_slip_by_its_id_in_uppercase_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And the_slip_id_in_uppercase
    When a_user_requests_a_slip
    Then it_succeeds
    And it_writes_the_slip_contents_to_stdout
}
