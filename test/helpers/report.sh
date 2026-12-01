# shellcheck shell=sh

################################################################################
# Reporting
#
# Sourced by the runner (not by test cases). Turns the files a scenario
# records in its test case directory into output:
#
#   steps            keyword<TAB>description<TAB>status<TAB>expectation number
#   expectations/N/  expected_label, expected, actual_label, actual
#   result           pass | fail | error | skip
#   reason           why a scenario errored or was skipped
#   exit_status      exit status of the SUT
#   stdout, stderr   output of the SUT
#   log              anything the scenario itself wrote
################################################################################

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    red=$(printf '\033[31m')
    green=$(printf '\033[32m')
    yellow=$(printf '\033[33m')
    blue=$(printf '\033[34m')
    dim=$(printf '\033[2m')
    reset=$(printf '\033[0m')
else
    red="" green="" yellow="" blue="" dim="" reset=""
fi


################################################################################
# Helpers
################################################################################

scenario_title() {
    humanize "${1%_test_case}"
}

feature_title() {
    name=$(basename -- "${1}")
    humanize "${name%_test_cases.sh}"
}

printable() {
    # Show control characters other than tab and newline, which would
    # otherwise corrupt the terminal: the cache's record separator as <RS>,
    # anything else as <0xNN>.
    printf '%s' "${1}" | awk '
        BEGIN {
            for (i = 1; i < 32; i++) code[sprintf("%c", i)] = i
            code[sprintf("%c", 127)] = 127
        }
        {
            line = ""
            n = length($0)
            for (i = 1; i <= n; i++) {
                c = substr($0, i, 1)
                if (c != "\t" && (c in code)) {
                    c = (code[c] == 30) ? "<RS>" : sprintf("<0x%02X>", code[c])
                }
                line = line c
            }
            print line
        }
    '
}

indent() {
    # ${1}: prefix; stdin: text
    sed "s/^/${1}/"
}

show_value() {
    # ${1}: indent prefix; ${2}: value
    if [ -z "${2}" ]; then
        printf '%s%s(empty)%s\n' "${1}" "${dim}" "${reset}"
    else
        printable "${2}" | indent "${1}"
        printf '\n'
    fi
}

read_file() {
    if [ -f "${1}" ]; then cat -- "${1}"; fi
}

################################################################################
# Spec Format
#
# Human-readable output, grouped by feature (test case file).
################################################################################

spec_begin() {
    :
}

spec_begin_feature() {
    printf '\n%s%s%s\n' "${blue}" "$(feature_title "${1}")" "${reset}"
}

spec_steps() {
    # ${1}: test case directory
    [ -f "${1}/steps" ] || return 0
    tab=$(printf '\t')
    while IFS="${tab}" read -r keyword description status number; do
        case "${status}" in
        ok) mark="${green}✔${reset}" ;;
        failed) mark="${red}✘${reset}" ;;
        *) mark="${red}!${reset}" ;;
        esac
        printf '      %s%-5s%s %s %s\n' \
            "${dim}" "${keyword}" "${reset}" "${description}" "${mark}"
        if [ "${status}" = failed ]; then
            spec_mismatch "${1}/expectations/${number}"
        fi
    done <"${1}/steps"
}

spec_mismatch() {
    # ${1}: expectation directory
    if [ -f "${1}/expected_label" ]; then
        printf '            %sexpected %s:%s\n' \
            "${yellow}" "$(cat -- "${1}/expected_label")" "${reset}"
        show_value '              ' "$(read_file "${1}/expected")"
        printf '            %sbut %s:%s\n' \
            "${yellow}" "$(cat -- "${1}/actual_label")" "${reset}"
        show_value '              ' "$(read_file "${1}/actual")"
    fi
    output=$(read_file "${1}/output")
    [ -z "${output}" ] || show_value '            ' "${output}"
}

spec_sut_output() {
    # ${1}: test case directory
    [ -f "${1}/exit_status" ] || return 0
    printf '      %s%s exited with %s%s\n' \
        "${dim}" "${SUT_NAME}" "$(cat -- "${1}/exit_status")" "${reset}"
    stderr=$(read_file "${1}/stderr")
    if [ -n "${stderr}" ]; then
        printf '      %sstderr:%s\n' "${dim}" "${reset}"
        show_value '        ' "${stderr}"
    fi
}

spec_scenario() {
    # ${1}: number; ${2}: function name; ${3}: result; ${4}: test case dir
    title=$(scenario_title "${2}")
    reason=$(read_file "${4}/reason")
    case "${3}" in
    pass)
        printf '  %s✔%s %s\n' "${green}" "${reset}" "${title}"
        if [ "${SLIPBOX_TESTING_VERBOSE}" = true ]; then
            spec_steps "${4}"
        fi
        ;;
    skip)
        printf '  %s-%s %s %s(skipped: %s)%s\n' \
            "${yellow}" "${reset}" "${title}" "${dim}" "${reason}" "${reset}"
        ;;
    fail)
        printf '  %s✘ %s%s\n' "${red}" "${title}" "${reset}"
        spec_steps "${4}"
        spec_sut_output "${4}"
        ;;
    *)
        printf '  %s! %s (error)%s\n' "${red}" "${title}" "${reset}"
        spec_steps "${4}"
        printf '      %s%s%s\n' "${red}" "${reason}" "${reset}"
        log=$(read_file "${4}/log")
        [ -z "${log}" ] || show_value '        ' "${log}"
        spec_sut_output "${4}"
        ;;
    esac
}

spec_end() {
    # ${1}: total; ${2}: passed; ${3}: failed; ${4}: errors; ${5}: skipped
    printf '\n'
    printf '%s%d passed%s' "${green}" "${2}" "${reset}"
    [ "${3}" -eq 0 ] || printf ', %s%d failed%s' "${red}" "${3}" "${reset}"
    [ "${4}" -eq 0 ] || printf ', %s%d errored%s' "${red}" "${4}" "${reset}"
    [ "${5}" -eq 0 ] || printf ', %s%d skipped%s' "${yellow}" "${5}" "${reset}"
    printf ' (%d total)\n' "${1}"
}

spec_bail_out() {
    printf '%sError: %s%s\n' "${red}" "${1}" "${reset}" >&2
}

################################################################################
# TAP Format
#
# Test Anything Protocol, version 14: https://testanything.org
# Failure details are emitted as a YAML diagnostic block. Values are YAML
# double-quoted strings, so newlines and control characters are exact.
################################################################################

tab=$(printf '\t')

yaml_escape() {
    # stdin: text followed by an "x" sentinel, which keeps a final newline
    # visible to awk; stdout: a YAML double-quoted string in which every
    # control character is escaped (YAML forbids them raw).
    awk '
        BEGIN {
            for (i = 1; i < 32; i++) code[sprintf("%c", i)] = i
            code[sprintf("%c", 127)] = 127
        }
        {
            line = ""
            n = length($0)
            for (i = 1; i <= n; i++) {
                c = substr($0, i, 1)
                if (c == "\\") c = "\\\\"
                else if (c == "\"") c = "\\\""
                else if (c == "\t") c = "\\t"
                else if (c in code) c = sprintf("\\x%02X", code[c])
                line = line c
            }
            out = (NR > 1) ? out "\\n" line : line
        }
        END {
            sub(/x$/, "", out)
            printf "\"%s\"", out
        }
    '
}

yaml_quote() {
    printf '%sx' "${1}" | yaml_escape
}

yaml_quote_file() {
    {
        if [ -f "${1}" ]; then cat -- "${1}"; fi
        printf x
    } | yaml_escape
}

tap_begin() {
    printf 'TAP version 14\n'
}

tap_begin_feature() {
    printf '# %s\n' "$(feature_title "${1}")"
}

tap_steps() {
    # ${1}: test case directory; ${2}: indent
    [ -f "${1}/steps" ] || return 0
    printf '%ssteps:\n' "${2}"
    while IFS="${tab}" read -r keyword description status number; do
        printf '%s  - %s\n' "${2}" "$(yaml_quote "${keyword} ${description}")"
    done <"${1}/steps"
}

tap_failures() {
    # ${1}: test case directory
    [ -f "${1}/steps" ] || return 0
    grep -q "${tab}failed${tab}" "${1}/steps" || return 0
    printf '  failures:\n'
    while IFS="${tab}" read -r keyword description status number; do
        [ "${status}" = failed ] || continue
        dir="${1}/expectations/${number}"
        printf '    - step: %s\n' "$(yaml_quote "${keyword} ${description}")"
        if [ -f "${dir}/expected_label" ]; then
            printf '      wanted: %s\n' \
                "$(yaml_quote "$(cat -- "${dir}/expected_label")")"
            printf '      expected: %s\n' "$(yaml_quote_file "${dir}/expected")"
            printf '      found: %s\n' \
                "$(yaml_quote "$(cat -- "${dir}/actual_label")")"
            printf '      actual: %s\n' "$(yaml_quote_file "${dir}/actual")"
        fi
        output=$(read_file "${dir}/output")
        if [ -n "${output}" ]; then
            printf '      output: %s\n' "$(yaml_quote "${output}")"
        fi
    done <"${1}/steps"
}

tap_sut_output() {
    # ${1}: test case directory
    [ -f "${1}/exit_status" ] || return 0
    printf '  exit_status: %s\n' "$(cat -- "${1}/exit_status")"
    printf '  stdout: %s\n' "$(yaml_quote_file "${1}/stdout")"
    printf '  stderr: %s\n' "$(yaml_quote_file "${1}/stderr")"
}

tap_scenario() {
    # ${1}: number; ${2}: function name; ${3}: result; ${4}: test case dir;
    # ${5}: test case file
    title=$(scenario_title "${2}")
    reason=$(read_file "${4}/reason")
    case "${3}" in
    pass)
        printf 'ok %d - %s\n' "${1}" "${title}"
        if [ "${SLIPBOX_TESTING_VERBOSE}" = true ]; then
            printf '  ---\n'
            tap_steps "${4}" '  '
            printf '  ...\n'
        fi
        ;;
    skip)
        printf 'ok %d - %s # SKIP %s\n' "${1}" "${title}" "${reason}"
        ;;
    fail)
        printf 'not ok %d - %s\n' "${1}" "${title}"
        printf '  ---\n'
        printf '  message: %s\n' "$(yaml_quote "an expectation was not met")"
        printf '  severity: fail\n'
        printf '  file: %s\n' "$(yaml_quote "test/test_cases/$(basename -- "${5}")")"
        tap_steps "${4}" '  '
        tap_failures "${4}"
        tap_sut_output "${4}"
        printf '  ...\n'
        ;;
    *)
        printf 'not ok %d - %s\n' "${1}" "${title}"
        printf '  ---\n'
        printf '  message: %s\n' "$(yaml_quote "${reason}")"
        printf '  severity: error\n'
        printf '  file: %s\n' "$(yaml_quote "test/test_cases/$(basename -- "${5}")")"
        tap_steps "${4}" '  '
        tap_failures "${4}"
        log=$(read_file "${4}/log")
        if [ -n "${log}" ]; then
            printf '  log: %s\n' "$(yaml_quote "${log}")"
        fi
        tap_sut_output "${4}"
        printf '  ...\n'
        ;;
    esac
}

tap_end() {
    # ${1}: total; ${2}: passed; ${3}: failed; ${4}: errors; ${5}: skipped
    printf '1..%d\n' "${1}"
    printf '# passed: %d, failed: %d, errored: %d, skipped: %d\n' \
        "${2}" "${3}" "${4}" "${5}"
}

tap_bail_out() {
    printf 'Bail out! %s\n' "${1}"
}
