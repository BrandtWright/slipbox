# shellcheck shell=sh

################################################################################
# Given Steps
#
# Each step arranges one piece of context and is named as a noun phrase so
# that it reads as `Given a_valid_slip_id`. Steps arrange state rather than
# assume it, and return non-zero when they cannot.
################################################################################

################################################################################
# Helpers
################################################################################

restrict_permissions() {
    # ${1}: octal mode; ${2}: path
    # Root bypasses file permissions, so these scenarios cannot be arranged.
    if [ "$(id -u)" -eq 0 ]; then
        skip_scenario "permissions are not enforced for root"
    fi
    chmod "${1}" "${2}"
}

# The cache separates fields with the ASCII record separator (0x1E). Define
# it here rather than reuse snote's constant, so a broken constant in snote
# is caught instead of being mirrored by the tests.
cache_record_separator=$(printf '\036')

repeat() {
    # ${1}: character; ${2}: count
    printf "%${2}s" "" | tr ' ' "${1}"
}

cache_record() {
    # ${1}: slip id; ${2}: title; ${3}: comma-separated tags
    printf '%s%s%s%s%s' \
        "${1}" "${cache_record_separator}" \
        "${2}" "${cache_record_separator}" \
        "${3}"
}

################################################################################
# Tools
################################################################################

a_yq_that_is_not_mikefarahs_v4() {
    # Put a `yq` that reports itself as the Python jq wrapper first on PATH.
    mkdir -p "${TMPDIR}/bin" &&
        printf '#!/bin/sh\necho "yq 3.4.3"\n' >"${TMPDIR}/bin/yq" &&
        chmod +x "${TMPDIR}/bin/yq" || return 1
    PATH="${TMPDIR}/bin:${PATH}"
}

a_sleep_that_returns_immediately() {
    # Lets lock waits run through their attempts without waiting.
    mkdir -p "${TMPDIR}/bin" &&
        printf '#!/bin/sh\nexit 0\n' >"${TMPDIR}/bin/sleep" &&
        chmod +x "${TMPDIR}/bin/sleep" || return 1
    PATH="${TMPDIR}/bin:${PATH}"
}

################################################################################
# Slip IDs
################################################################################

a_valid_slip_id() {
    slip_id="98719a0d-9371-4920-99e8-f86bf98dd9dd"
}

another_valid_slip_id() {
    other_slip_id="0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13"
}

the_slip_id_in_uppercase() {
    slip_id=$(printf '%s' "${slip_id:?}" | tr 'a-f' 'A-F')
}

an_uppercase_slip_directory() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    uppercase_slip_id=$(printf '%s' "${slip_id:?}" | tr 'a-f' 'A-F')
    mkdir -p "${SLIPBOX}/${uppercase_slip_id}" &&
        printf '# Uppercase Slip\n' >"${SLIPBOX}/${uppercase_slip_id}/README.md"
}

an_invalid_slip_id() {
    slip_id="bad_slip_id"
}

a_slip_id_with_dotdot_path_traversal() {
    slip_id="../../../etc/passwd"
}

a_slip_id_with_embedded_path_traversal() {
    slip_id="98719a0d-9371-4920-99e8-f86bf98dd9dd/../../../etc/passwd"
}

a_slip_id_with_forward_slashes() {
    slip_id="98719a0d/9371/4920/99e8/f86bf98dd9dd"
}

a_slip_id_with_backslashes() {
    slip_id="98719a0d\\9371\\4920\\99e8\\f86bf98dd9dd"
}

a_slip_id_followed_by_another_line() {
    # Checked line by line (as `grep` does), the first line alone would pass.
    slip_id="98719a0d-9371-4920-99e8-f86bf98dd9dd
extra"
}

an_empty_slip_id() {
    slip_id=""
}

no_slip_id() {
    unset slip_id
}

################################################################################
# Slip Contents (stdin for the save action)
################################################################################

slip_contents_titled() {
    # ${1}: title; remaining arguments: tags
    title="${1}"
    shift
    slip_contents=$(
        printf '\n---\ntags:\n'
        for tag in "$@"; do
            printf '  - %s\n' "${tag}"
        done
        printf -- '---\n\n# %s\n\nThis slip is used for testing purposes.\n' \
            "${title}"
    )
    # Command substitution strips trailing newlines; restore one.
    slip_contents="${slip_contents}
"
}

valid_slip_contents() {
    slip_contents_titled "Example Zettelkasten Slip" tag-one tag_two
}

new_slip_contents() {
    slip_contents='---
tags:
  - replacement
---

# Replacement Slip

The contents
span several lines.
'
}

slip_contents_with_a_heading_in_a_code_block() {
    slip_contents='```sh
# install dependencies
```

# Real Title
'
}

slip_contents_with_a_comment_in_the_front_matter() {
    slip_contents='---
# Not The Title
tags:
  - tag-one
---

# Real Title
'
}

slip_contents_with_front_matter_that_is_a_list() {
    slip_contents='---
- tag-one
---

# Listed Slip
'
}

slip_contents_with_front_matter_that_is_plain_text() {
    slip_contents='---
just some text
---

# Plain Slip
'
}

slip_contents_with_only_a_comment_in_the_front_matter() {
    slip_contents='---
# nothing here yet
---

# Commented Slip
'
}

slip_contents_without_front_matter() {
    slip_contents='# Untagged Slip

This slip has no front matter.
'
}

slip_contents_without_a_title() {
    slip_contents='
---
tags:
  - tag-one
---

This slip is used for testing purposes.
'
}

slip_contents_with_bad_front_matter() {
    slip_contents='
---
tags:
  - "tag_one
  - tag_two
---

# Example Zettelkasten Slip
'
}

slip_contents_with_a_tag_that_is_not_a_string() {
    slip_contents_titled "Example Zettelkasten Slip" 1 tag_two
}

slip_contents_with_tags_that_are_not_a_yaml_sequence() {
    slip_contents='
---
tags: tag_one
---

# Example Zettelkasten Slip
'
}

slip_contents_with_a_tag_containing_whitespace() {
    slip_contents_titled "Example Zettelkasten Slip" "tag one"
}

slip_contents_with_a_tag_containing_a_comma() {
    slip_contents_titled "Example Zettelkasten Slip" '"tag,one"'
}

slip_contents_with_an_empty_tag() {
    slip_contents_titled "Example Zettelkasten Slip" '""' tag_two
}

slip_contents_with_a_tag_containing_special_characters() {
    slip_contents_titled "Example Zettelkasten Slip" ".hash-tag"
}

# The documented tag limit is 64 characters. It is written out here rather
# than taken from snote, so that a changed limit in snote is caught.
slip_contents_with_a_tag_that_is_too_long() {
    slip_contents_titled "Example Zettelkasten Slip" "$(repeat a 65)"
}

slip_contents_with_a_tag_at_the_length_limit() {
    slip_contents_titled "Example Zettelkasten Slip" "$(repeat a 64)"
}

################################################################################
# Slipbox
################################################################################

an_unset_slipbox() {
    unset SLIPBOX
}

a_slipbox_inside_directories_that_do_not_exist() {
    # TMPDIR exists; outer, inner, and the slipbox do not.
    mkdir -p "${TMPDIR}" || return 1
    SLIPBOX="${TMPDIR}/outer/inner/slipbox"
    export SLIPBOX
}

a_slipbox_that_does_not_exist() {
    SLIPBOX="${TMPDIR}/slipbox"
    export SLIPBOX
    rm -rf "${SLIPBOX}"
}

an_existing_slipbox() {
    a_slipbox_that_does_not_exist && mkdir -p "${SLIPBOX}"
}

a_slipbox_that_is_a_file() {
    a_slipbox_that_does_not_exist && touch "${SLIPBOX}"
}

an_unreadable_slipbox() {
    an_existing_slipbox && restrict_permissions 300 "${SLIPBOX}"
}

an_untraversable_slipbox() {
    an_existing_slipbox && restrict_permissions 600 "${SLIPBOX}"
}

an_unwritable_slipbox() {
    an_existing_slipbox && restrict_permissions 500 "${SLIPBOX}"
}

a_slipbox_path_with_shell_metacharacters() {
    SLIPBOX="${TMPDIR}/slip;box"
    export SLIPBOX
}

################################################################################
# Slip Directory
################################################################################

no_slip_directory() {
    rm -rf "${SLIPBOX:?}/${slip_id:?}"
}

an_existing_slip_directory() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    mkdir -p "${SLIPBOX}/${slip_id:?}"
}

a_slip_directory_that_is_a_file() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    touch "${SLIPBOX}/${slip_id:?}"
}

an_unreadable_slip_directory() {
    an_existing_slip_directory &&
        restrict_permissions 300 "${SLIPBOX}/${slip_id}"
}

an_untraversable_slip_directory() {
    an_existing_slip_directory &&
        restrict_permissions 600 "${SLIPBOX}/${slip_id}"
}

an_unwritable_slip_directory() {
    an_existing_slip_directory &&
        restrict_permissions 500 "${SLIPBOX}/${slip_id}"
}

################################################################################
# Slip File
################################################################################

no_slip_file() {
    rm -f "${SLIPBOX:?}/${slip_id:?}/README.md"
}

an_existing_slip_file() {
    an_existing_slip_directory &&
        printf '%s' "${slip_contents:?}" >"${SLIPBOX}/${slip_id}/README.md"
}

another_existing_slip_file() {
    # A second slip, saved as ${other_slip_id}
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    mkdir -p "${SLIPBOX}/${other_slip_id:?}" &&
        printf -- '---\ntags:\n  - tag-three\n---\n\n# Another Slip\n' \
            >"${SLIPBOX}/${other_slip_id}/README.md"
}

a_slip_without_a_title() {
    # A second slip, saved as ${other_slip_id}, whose file has no title
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    mkdir -p "${SLIPBOX}/${other_slip_id:?}" &&
        printf 'No heading here.\n' >"${SLIPBOX}/${other_slip_id}/README.md"
}

a_directory_that_is_not_a_slip() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    mkdir -p "${SLIPBOX}/not-a-slip"
}

a_slip_directory_whose_name_has_a_second_line() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    two_line_dir="${SLIPBOX}/${slip_id:?}
extra"
    mkdir -p "${two_line_dir}" &&
        printf '# Two-Line Slip\n' >"${two_line_dir}/README.md"
}

an_existing_slip_file_with_mode() {
    # ${1}: octal mode for the slip file
    an_existing_slip_file && chmod "${1}" "${SLIPBOX}/${slip_id}/README.md"
}

a_hidden_directory_in_the_slipbox() {
    [ -d "${SLIPBOX:-}" ] || an_existing_slipbox || return 1
    mkdir -p "${SLIPBOX}/.git"
}

a_slip_file_that_is_a_directory() {
    an_existing_slip_directory && mkdir -p "${SLIPBOX}/${slip_id}/README.md"
}

an_unreadable_slip_file() {
    an_existing_slip_directory &&
        touch "${SLIPBOX}/${slip_id}/README.md" &&
        restrict_permissions 300 "${SLIPBOX}/${slip_id}/README.md"
}

a_slip_file_that_is_a_symbolic_link() {
    valid_slip_contents &&
        an_existing_slip_directory &&
        printf '%s' "${slip_contents}" >"${TMPDIR}/linked.md" &&
        ln -s "${TMPDIR}/linked.md" "${SLIPBOX}/${slip_id}/README.md"
}

a_slip_file_that_is_a_hard_link() {
    valid_slip_contents &&
        an_existing_slip_file &&
        ln "${SLIPBOX}/${slip_id}/README.md" "${TMPDIR}/linked.md" || return 1
    # shellcheck disable=SC2034 # read by the scenario
    original_slip_contents="${slip_contents}"
}

an_unwritable_slip_file() {
    an_existing_slip_directory &&
        touch "${SLIPBOX}/${slip_id}/README.md" &&
        restrict_permissions 400 "${SLIPBOX}/${slip_id}/README.md"
}

################################################################################
# Cache File
################################################################################

no_cache_file() {
    rm -f "${SLIPBOX:?}/.cache"
}

a_cache_lock_left_by_another_process() {
    : >"${SLIPBOX:?}/.cache.lock"
}

an_empty_cache_file() {
    : >"${SLIPBOX:?}/.cache"
}

a_cache_with_mode() {
    # ${1}: octal mode for the cache file
    a_cache_listing_the_slip && chmod "${1}" "${SLIPBOX}/.cache"
}

an_unreadable_cache_file() {
    touch "${SLIPBOX:?}/.cache" &&
        restrict_permissions 300 "${SLIPBOX}/.cache"
}

a_cache_listing_the_slip() {
    printf '%s\n' \
        "$(cache_record "${slip_id:?}" "Example Zettelkasten Slip" "tag-one,tag_two")" \
        >"${SLIPBOX:?}/.cache"
}

a_cache_listing_a_slip_without_tags() {
    printf '%s\n' "$(cache_record "${slip_id:?}" "Untagged Slip" "")" \
        >"${SLIPBOX:?}/.cache"
}

a_cache_listing_both_slips() {
    {
        printf '%s\n' "$(cache_record "${slip_id:?}" "First Slip" "tag-one")"
        printf '%s\n' "$(cache_record "${other_slip_id:?}" "Second Slip" "")"
    } >"${SLIPBOX:?}/.cache"
}

a_cache_listing_a_slip_with_a_tag_at_the_length_limit() {
    printf '%s\n' "$(cache_record "${slip_id:?}" "Long Tag" "$(repeat a 64)")" \
        >"${SLIPBOX:?}/.cache"
}

a_cache_with_an_entry_for_a_deleted_slip() {
    printf '%s\n' "$(cache_record "${other_slip_id:?}" "Deleted Slip" "")" \
        >"${SLIPBOX:?}/.cache"
}

a_cache_with_a_stale_entry_for_the_slip() {
    printf '%s\n' \
        "$(cache_record "${slip_id:?}" "Old Slip" "old_tag_one,old_tag_two")" \
        >"${SLIPBOX:?}/.cache"
}
