# shellcheck shell=sh

################################################################################
# Exercising the System Under Test
#
# When steps call these to run the SUT. Output is captured in the test case
# directory so Then steps and the reporter can inspect it.
#
# The SUT runs with an empty environment apart from PATH, a private HOME and
# TMPDIR, and the variables that Given steps arrange. Variables inherited
# from the developer's shell are discarded so they cannot change a result.
################################################################################

# Only Given steps decide whether these are set.
unset SLIPBOX UUID_GENERATOR

SLIPBOX_TEST_STDOUT="${SLIPBOX_TEST_CASE_DIR}/stdout"
SLIPBOX_TEST_STDERR="${SLIPBOX_TEST_CASE_DIR}/stderr"
actual_exit_status=""

record_exit_status() {
    actual_exit_status="${1}"
    printf '%s\n' "${actual_exit_status}" >"${SLIPBOX_TEST_CASE_DIR}/exit_status"
}

in_sut_environment() {
    # Run a command with the SUT's environment.
    if [ "${SLIPBOX+set}" = set ]; then
        set -- "SLIPBOX=${SLIPBOX}" "$@"
    fi
    if [ "${UUID_GENERATOR+set}" = set ]; then
        set -- "UUID_GENERATOR=${UUID_GENERATOR}" "$@"
    fi
    env -i PATH="${PATH}" HOME="${TMPDIR}" TMPDIR="${TMPDIR}" "$@"
}

exercise_sut() {
    in_sut_environment "${SUT}" "$@" \
        >"${SLIPBOX_TEST_STDOUT}" \
        2>"${SLIPBOX_TEST_STDERR}"
    record_exit_status "${?}"
}

exercise_sut_with_stdin() {
    input="${1}"
    shift
    # The exit status of a pipeline is that of its last command: the SUT.
    printf '%s' "${input}" | in_sut_environment "${SUT}" "$@" \
        >"${SLIPBOX_TEST_STDOUT}" \
        2>"${SLIPBOX_TEST_STDERR}"
    record_exit_status "${?}"
}
