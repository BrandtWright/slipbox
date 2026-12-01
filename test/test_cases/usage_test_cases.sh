# shellcheck shell=sh

################################################################################
# When Steps
################################################################################

a_user_invokes_it_with_no_arguments() {
    exercise_sut
}

a_user_invokes_it_with() {
    exercise_sut "$@"
}

a_user_asks_for_help() {
    exercise_sut -h
}

a_user_asks_for_the_version() {
    exercise_sut -v
}

################################################################################
# Invalid Invocations
################################################################################

it_fails_with_usage_when_invoked_with_no_arguments_test_case() {
    When a_user_invokes_it_with_no_arguments
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "${SLIPBOX_USAGE_MESSAGE}"
    And it_writes_nothing_to_stdout
}

it_rejects_an_invalid_option_test_case() {
    When a_user_invokes_it_with -z
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "Error: invalid option: -z"
}

it_fails_with_usage_when_given_an_unexpected_operand_test_case() {
    When a_user_invokes_it_with -v unexpected_operand
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "${SLIPBOX_USAGE_MESSAGE}"
}

it_fails_with_usage_when_given_more_than_one_action_test_case() {
    When a_user_invokes_it_with -v -h
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "${SLIPBOX_USAGE_MESSAGE}"
}

################################################################################
# Help
################################################################################

it_prints_usage_to_stdout_when_asked_for_help_test_case() {
    When a_user_asks_for_help
    Then it_succeeds
    And it_writes_to_stdout "${SLIPBOX_USAGE_MESSAGE}"
}

################################################################################
# Version
################################################################################

it_prints_its_version_to_stdout_test_case() {
    When a_user_asks_for_the_version
    Then it_succeeds
    And it_writes_to_stdout "${SUT_NAME} version ${SLIPBOX_VERSION}"
}
