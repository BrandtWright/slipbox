# shellcheck shell=sh

################################################################################
# Text Helpers
#
# Shared by the scenario DSL (in each test case subshell) and the reporter
# (in the runner).
################################################################################

humanize() {
    # Turn an identifier such as `a_valid_slip_id` into words.
    printf '%s' "${1}" | tr '_' ' '
}
