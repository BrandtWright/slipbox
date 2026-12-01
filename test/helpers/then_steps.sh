# shellcheck shell=sh

################################################################################
# Then Steps
#
# Each step checks one outcome and calls `report_mismatch` before returning
# non-zero. Steps about the SUT's behaviour start with `it_`; steps about the
# resulting state of the slipbox start with `the_`:
#
#   Then it_fails
#   And  it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
#   And  the_file_exists "${SLIPBOX}/.cache"
################################################################################

################################################################################
# Helpers
################################################################################

read_exactly() {
    # Read a file into ${contents}, preserving trailing newlines (which
    # command substitution would otherwise strip) by way of a sentinel.
    contents=$(
        cat -- "${1}" 2>/dev/null
        printf x
    )
    contents="${contents%x}"
}

expect_equal() {
    # subject, expected, actual
    if [ "${2}" != "${3}" ]; then
        report_mismatch "${1} to be" "${2}" "${1} was" "${3}"
        return 1
    fi
}

expect_line_matching() {
    # subject, file, extended regular expression
    if ! grep -Eq -- "${3}" "${2}" 2>/dev/null; then
        read_exactly "${2}"
        report_mismatch "${1} to contain a line matching" "${3}" \
            "${1} was" "${contents}"
        return 1
    fi
}

################################################################################
# Exit Status
#
# The statuses are part of snote's command-line contract, so they are written
# out here rather than taken from snote. Every failure also writes nothing to
# stdout: stdout carries only data.
################################################################################

it_exits_with() {
    expect_equal "exit status of ${SUT_NAME}" "${1}" "${actual_exit_status}"
}

expect_failure() {
    # ${1}: expected exit status
    it_exits_with "${1}" || return 1
    read_exactly "${SLIPBOX_TEST_STDOUT}"
    expect_equal "stdout of a failed ${SUT_NAME}" "" "${contents}"
}

it_succeeds() {
    it_exits_with 0
}

it_fails_with_an_error() {
    expect_failure 1
}

it_fails_with_a_usage_error() {
    expect_failure 2
}

it_fails_because_there_is_no_such_slip() {
    expect_failure 3
}

it_fails_with_invalid_input() {
    expect_failure 4
}

it_fails_because_the_cache_is_locked() {
    expect_failure 5
}

################################################################################
# Standard Streams
#
# `it_writes_to_*` compare whole streams, ignoring trailing newlines.
################################################################################

it_writes_to_stdout() {
    expect_equal stdout "${1}" "$(cat -- "${SLIPBOX_TEST_STDOUT}")"
}

it_writes_to_stderr() {
    expect_equal stderr "${1}" "$(cat -- "${SLIPBOX_TEST_STDERR}")"
}

it_writes_nothing_to_stdout() {
    read_exactly "${SLIPBOX_TEST_STDOUT}"
    expect_equal stdout "" "${contents}"
}

it_writes_a_line_to_stdout_matching() {
    expect_line_matching stdout "${SLIPBOX_TEST_STDOUT}" "${1}"
}

it_writes_a_line_to_stderr_matching() {
    expect_line_matching stderr "${SLIPBOX_TEST_STDERR}" "${1}"
}

it_writes_a_valid_slip_id_to_stdout() {
    # an RFC 4122 version 4 UUID, and nothing else
    pattern='^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    read_exactly "${SLIPBOX_TEST_STDOUT}"
    if [ "$(printf '%s' "${contents}" | wc -l)" -ne 1 ] ||
        ! printf '%s' "${contents}" | grep -Eq -- "${pattern}"; then
        report_mismatch "stdout to be" "a single RFC 4122 version 4 UUID" \
            "stdout was" "${contents}"
        return 1
    fi
}

it_writes_the_slip_contents_to_stdout() {
    read_exactly "${SLIPBOX_TEST_STDOUT}"
    expect_equal stdout "${slip_contents}" "${contents}"
}

################################################################################
# Slipbox State
################################################################################

the_directory_exists() {
    if [ ! -d "${1}" ]; then
        report_mismatch "a directory at" "${1}" "path" "no such directory"
        return 1
    fi
}

the_file_exists() {
    if [ ! -f "${1}" ]; then
        report_mismatch "a file at" "${1}" "path" "no such file"
        return 1
    fi
}

the_file_does_not_exist() {
    if [ -e "${1}" ]; then
        report_mismatch "no file at" "${1}" "a file was found at" "${1}"
        return 1
    fi
}

the_slipbox_contains_only_the_slips() {
    # ${@}: the slip directories expected in the slipbox, in sorted order
    expected=$(printf '%s\n' "$@")
    actual=$(cd "${SLIPBOX}" && for entry in *; do
        [ -e "${entry}" ] && printf '%s\n' "${entry}"
    done)
    expect_equal "slipbox entries" "${expected}" "${actual}"
}

the_mode_of() {
    # ${1}: path; ${2}: expected mode as shown by `ls -l` (e.g. -rw-r-----)
    # Only the mode column is read, so ls is safe here.
    # shellcheck disable=SC2012
    actual=$(ls -ld -- "${1}" 2>/dev/null | cut -c1-10)
    expect_equal "mode of ${1}" "${2}" "${actual}"
}

the_slipbox_is_empty() {
    # Nothing at all, hidden entries included: no slip, cache, lock, or
    # temporary file.
    entries=$(cd "${SLIPBOX}" && for entry in * .*; do
        case "${entry}" in (. | ..) continue ;; esac
        [ -e "${entry}" ] && printf '%s\n' "${entry}"
    done)
    expect_equal "slipbox entries" "" "${entries}"
}

it_writes_distinct_valid_slip_ids_to_stdout() {
    # ${1}: how many
    pattern='^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    valid=$(grep -Ec -- "${pattern}" "${SLIPBOX_TEST_STDOUT}")
    distinct=$(sort -u "${SLIPBOX_TEST_STDOUT}" | wc -l | tr -d ' ')
    lines=$(wc -l <"${SLIPBOX_TEST_STDOUT}" | tr -d ' ')
    if [ "${valid}" -ne "${1}" ] || [ "${distinct}" -ne "${1}" ] ||
        [ "${lines}" -ne "${1}" ]; then
        read_exactly "${SLIPBOX_TEST_STDOUT}"
        report_mismatch "stdout to be" \
            "${1} distinct RFC 4122 version 4 UUIDs, one per line" \
            "stdout (${valid} valid, ${distinct} distinct) was" "${contents}"
        return 1
    fi
}

the_slipbox_contains_no_temporary_files() {
    leftovers=$(cd "${SLIPBOX}" 2>/dev/null &&
        for entry in .snote.* tmp.*; do
            [ -e "${entry}" ] && printf '%s\n' "${entry}"
        done)
    expect_equal "temporary files in the slipbox" "" "${leftovers}"
}

the_file_is_a_symbolic_link() {
    if [ ! -L "${1}" ]; then
        report_mismatch "a symbolic link at" "${1}" "path" "not a symbolic link"
        return 1
    fi
}

the_file_contains_exactly() {
    # ${1}: path; ${2}: expected contents
    read_exactly "${1}"
    expect_equal "contents of ${1}" "${2}" "${contents}"
}

the_slip_file_contains_exactly() {
    read_exactly "${SLIPBOX}/${slip_id}/README.md"
    expect_equal "slip file" "${1}" "${contents}"
}

expect_the_cache_exists() {
    # Cache steps fail outright when there is no cache, rather than treating
    # a missing file as empty.
    if [ ! -f "${SLIPBOX}/.cache" ]; then
        report_mismatch "a cache at" "${SLIPBOX}/.cache" "path" "no such file"
        return 1
    fi
}

the_cache_contains_a_line_matching() {
    expect_the_cache_exists || return 1
    expect_line_matching cache "${SLIPBOX}/.cache" "${1}"
}

the_cache_contains_exactly() {
    expect_the_cache_exists || return 1
    read_exactly "${SLIPBOX}/.cache"
    expect_equal cache "${1}" "${contents}"
}

the_cache_contains_exactly_one_entry_for_the_slip() {
    expect_the_cache_exists || return 1
    count=$(grep -c -- "^${slip_id}${cache_record_separator}" \
        "${SLIPBOX}/.cache")
    expect_equal "number of cache entries for ${slip_id}" 1 "${count}"
}

the_cache_contains_an_entry() {
    # ${1}: slip id; ${2}: title; ${3}: comma-separated tags
    expect_the_cache_exists || return 1
    record=$(cache_record "${1}" "${2}" "${3}")
    if ! grep -Fqx -- "${record}" "${SLIPBOX}/.cache" 2>/dev/null; then
        read_exactly "${SLIPBOX}/.cache"
        report_mismatch "cache to contain the entry" "${record}" \
            "cache was" "${contents}"
        return 1
    fi
}

the_cache_has_no_entry_for() {
    # ${1}: slip id
    expect_the_cache_exists || return 1
    if grep -q -- "^${1}" "${SLIPBOX}/.cache"; then
        read_exactly "${SLIPBOX}/.cache"
        report_mismatch "cache to have no entry for" "${1}" \
            "cache was" "${contents}"
        return 1
    fi
}

the_cache_has_entries() {
    # ${1}: number of entries
    expect_the_cache_exists || return 1
    expect_equal "number of cache entries" "${1}" \
        "$(wc -l <"${SLIPBOX}/.cache" | tr -d ' ')"
}
