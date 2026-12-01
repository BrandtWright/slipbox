# shellcheck shell=sh

################################################################################
# Scenario DSL
#
# Gherkin-style step keywords used by test cases:
#
#   Given <context>      arrange state (a noun phrase: `a_valid_slip_id`)
#   When  <action>       exercise the SUT (`a_user_requests_a_slip`)
#   Then  <outcome>      check an outcome (`it_fails`, `the_file_exists`)
#   And   <step>         repeat the previous keyword
#
# Given/When steps must return non-zero when they cannot do their job; the
# scenario is then aborted and reported as an error rather than a failure.
# Then steps never abort: every outcome is checked and every mismatch is
# reported.
#
# Only steps are checked. A plain command between steps, such as
# `[ "${actual_exit_status}" -eq 1 ]`, does not fail the scenario; write it as
# a Then step instead.
#
# This file is sourced into the subshell that runs a single test case. The
# runner provides SLIPBOX_TEST_CASE_DIR, where the scenario records its steps
# and result for the reporter to read.
################################################################################

dsl_keyword=""
dsl_expectations=0
dsl_failures=0

################################################################################
# Step Keywords
################################################################################

Given() {
    run_arrange_step Given Given "$@"
}

When() {
    run_arrange_step When When "$@"
}

Then() {
    run_expectation Then "$@"
}

And() {
    case "${dsl_keyword}" in
    Given | When) run_arrange_step "${dsl_keyword}" And "$@" ;;
    Then) run_expectation And "$@" ;;
    *) abort_scenario "\`And' used before Given, When, or Then" ;;
    esac
}

################################################################################
# Step Runners
################################################################################

run_arrange_step() {
    # ${1}: semantic keyword (Given|When); ${2}: keyword to display
    if [ "${dsl_keyword}" = "Then" ]; then
        abort_scenario "\`${2} ${3}' follows a Then step"
    fi
    dsl_keyword="${1}"
    dsl_display="${2}"
    shift 2
    dsl_description=$(describe_step "$@")

    if "$@"; then
        record_step "${dsl_display}" "${dsl_description}" ok
    else
        record_step "${dsl_display}" "${dsl_description}" error
        abort_scenario "step failed: ${dsl_display} ${dsl_description}"
    fi
}

run_expectation() {
    dsl_keyword="Then"
    dsl_display="${1}"
    shift
    dsl_description=$(describe_step "$@")
    dsl_expectations=$((dsl_expectations + 1))

    # Each expectation gets a directory for its mismatch details. Run the
    # check in a subshell so it cannot change scenario state.
    SLIPBOX_TEST_EXPECTATION_DIR="${SLIPBOX_TEST_CASE_DIR}/expectations/${dsl_expectations}"
    mkdir -p "${SLIPBOX_TEST_EXPECTATION_DIR}"

    if ("$@") >"${SLIPBOX_TEST_EXPECTATION_DIR}/output" 2>&1; then
        record_step "${dsl_display}" "${dsl_description}" ok
    else
        record_step "${dsl_display}" "${dsl_description}" failed \
            "${dsl_expectations}"
        dsl_failures=$((dsl_failures + 1))
    fi
}

################################################################################
# Recording
################################################################################

describe_step() {
    # Humanized step name followed by its arguments when they are short
    # enough to read inline.
    description=$(humanize "${1}")
    shift
    for arg in "$@"; do
        case "${arg}" in
        *"
"*) candidate="${description} …" ;;
        *) candidate="${description} \"${arg}\"" ;;
        esac
        if [ "${#candidate}" -gt 100 ]; then
            description="${description} …"
            break
        fi
        description="${candidate}"
    done
    printf '%s' "${description}" | tr '[:cntrl:]' ' '
}

record_step() {
    # keyword, description, status (ok|failed|error), expectation number
    printf '%s\t%s\t%s\t%s\n' "${1}" "${2}" "${3}" "${4:-}" \
        >>"${SLIPBOX_TEST_CASE_DIR}/steps"
}

report_mismatch() {
    # Called by Then steps to describe why an expectation was not met.
    printf '%s' "${1}" >"${SLIPBOX_TEST_EXPECTATION_DIR}/expected_label"
    printf '%s' "${2}" >"${SLIPBOX_TEST_EXPECTATION_DIR}/expected"
    printf '%s' "${3}" >"${SLIPBOX_TEST_EXPECTATION_DIR}/actual_label"
    printf '%s' "${4}" >"${SLIPBOX_TEST_EXPECTATION_DIR}/actual"
}

################################################################################
# Scenario Lifecycle
################################################################################

conclude_scenario() {
    # result (pass|fail|error|skip), optional reason
    printf '%s\n' "${1}" >"${SLIPBOX_TEST_CASE_DIR}/result"
    if [ -n "${2:-}" ]; then
        printf '%s\n' "${2}" >"${SLIPBOX_TEST_CASE_DIR}/reason"
    fi
    case "${1}" in
    pass) exit 0 ;;
    fail) exit 1 ;;
    skip) exit 3 ;;
    *) exit 2 ;;
    esac
}

abort_scenario() {
    conclude_scenario error "${1}"
}

skip_scenario() {
    conclude_scenario skip "${1}"
}

finish_scenario() {
    if [ "${dsl_expectations}" -eq 0 ]; then
        conclude_scenario error "no Then step was evaluated"
    elif [ "${dsl_failures}" -gt 0 ]; then
        conclude_scenario fail
    else
        conclude_scenario pass
    fi
}
