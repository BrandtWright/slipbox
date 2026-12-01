# shellcheck shell=sh

################################################################################
# Given Steps
################################################################################

a_cache_with_a_damaged_record() {
    # ${1}: the damaged line, written after a valid record. -l must reject
    # the whole cache, not just skip the line.
    a_valid_slip_id && another_valid_slip_id && a_cache_listing_the_slip &&
        printf '%s\n' "${1}" >>"${SLIPBOX}/.cache"
}

a_cache_written_with_a_literal_separator() {
    # The separator written as the text \x1E instead of the 0x1E byte.
    a_cache_with_a_damaged_record \
        "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13\\x1ELiteral\\x1E"
}

a_cache_with_a_record_missing_a_field() {
    a_cache_with_a_damaged_record \
        "$(printf '%s\036%s' "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "Missing")"
}

a_cache_with_a_record_with_an_extra_field() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "Extra" "")$(
            printf '\036extra')"
}

a_cache_with_a_blank_line() {
    a_cache_with_a_damaged_record ""
}

a_cache_with_a_record_for_an_invalid_slip_id() {
    a_cache_with_a_damaged_record "$(cache_record "not-a-slip" "Invalid" "")"
}

a_cache_with_a_record_for_an_uppercase_slip_id() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0D5D1C6E-3E0F-4B5A-9C51-2F4B0E8A7D13" "Uppercase" "")"
}

a_cache_with_two_records_for_the_slip() {
    a_cache_with_a_damaged_record \
        "$(cache_record "98719a0d-9371-4920-99e8-f86bf98dd9dd" "Duplicate" "")"
}

a_cache_with_a_record_with_an_empty_title() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "" "")"
}

a_cache_with_a_record_with_a_tab_in_the_title() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" \
            "$(printf 'Tabbed\tTitle')" "")"
}

a_cache_with_a_record_with_an_invalid_tag() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "Spaced" \
            "tag one")"
}

a_cache_with_a_record_with_an_empty_tag() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "Empty Tag" \
            "tag-one,,tag_two")"
}

a_cache_with_a_record_with_a_tag_over_the_length_limit() {
    a_cache_with_a_damaged_record \
        "$(cache_record "0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13" "Long Tag" \
            "$(repeat a 65)")"
}

################################################################################
# When Steps
################################################################################

a_user_lists_the_slips() {
    exercise_sut -l
}

a_user_saves_the_slip_and_lists_the_slips() {
    # Round trip through snote's own cache rather than one built by a Given.
    exercise_sut_with_stdin "${slip_contents}" -s "${slip_id}" &&
        [ "${actual_exit_status}" -eq 0 ] &&
        exercise_sut -l
}

################################################################################
# Sanity Checks
################################################################################

list_slips_fails_when_the_slipbox_is_not_set_test_case() {
    Given an_unset_slipbox
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_SET}"
}

list_slips_fails_when_the_slipbox_does_not_exist_test_case() {
    Given a_slipbox_that_does_not_exist
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_PATH_NOT_FOUND}"
}

list_slips_fails_when_the_cache_file_does_not_exist_test_case() {
    Given an_existing_slipbox
    And no_cache_file
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_NOT_FOUND}"
}

list_slips_fails_when_the_cache_file_is_not_readable_test_case() {
    Given an_existing_slipbox
    And an_unreadable_cache_file
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_NOT_READABLE}"
}

################################################################################
# Command Handler
################################################################################

list_slips_prints_each_slip_with_its_title_and_tags_test_case() {
    Given a_valid_slip_id
    And an_existing_slipbox
    And a_cache_listing_the_slip
    When a_user_lists_the_slips
    Then it_succeeds
    And it_writes_to_stdout "$(printf '%s\t%s\t%s' "${slip_id}" \
        "Example Zettelkasten Slip" "#tag-one #tag_two")"
}

list_slips_prints_a_slip_without_tags_test_case() {
    Given a_valid_slip_id
    And an_existing_slipbox
    And a_cache_listing_a_slip_without_tags
    When a_user_lists_the_slips
    Then it_succeeds
    And it_writes_to_stdout "$(printf '%s\t%s\t' "${slip_id}" "Untagged Slip")"
}

list_slips_prints_nothing_when_the_cache_is_empty_test_case() {
    Given an_existing_slipbox
    And an_empty_cache_file
    When a_user_lists_the_slips
    Then it_succeeds
    And it_writes_nothing_to_stdout
}

list_slips_lists_a_slip_after_it_is_saved_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    When a_user_saves_the_slip_and_lists_the_slips
    Then it_succeeds
    And it_writes_to_stdout "$(printf '%s\t%s\t%s' "${slip_id}" \
        "Example Zettelkasten Slip" "#tag-one #tag_two")"
}

list_slips_prints_every_slip_in_the_cache_test_case() {
    Given a_valid_slip_id
    And another_valid_slip_id
    And an_existing_slipbox
    And a_cache_listing_both_slips
    When a_user_lists_the_slips
    Then it_succeeds
    And it_writes_to_stdout "$(
        printf '%s\t%s\t%s\n' "${slip_id}" "First Slip" "#tag-one"
        printf '%s\t%s\t' "${other_slip_id}" "Second Slip"
    )"
}

list_slips_prints_a_tag_at_the_length_limit_test_case() {
    Given a_valid_slip_id
    And an_existing_slipbox
    And a_cache_listing_a_slip_with_a_tag_at_the_length_limit
    When a_user_lists_the_slips
    Then it_succeeds
    And it_writes_to_stdout "$(printf '%s\t%s\t#%s' "${slip_id}" \
        "Long Tag" "$(repeat a 64)")"
}

################################################################################
# A Damaged Cache
#
# Every record is checked before anything is printed. One damaged record
# fails the whole listing (status 1, nothing on stdout); `snote -r` rebuilds
# the cache from the slips.
################################################################################

list_slips_fails_when_the_cache_is_written_with_a_literal_separator_test_case() {
    Given an_existing_slipbox
    And a_cache_written_with_a_literal_separator
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_is_missing_a_field_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_missing_a_field
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_extra_field_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_an_extra_field
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_the_cache_has_a_blank_line_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_blank_line
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_invalid_slip_id_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_for_an_invalid_slip_id
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_uppercase_slip_id_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_for_an_uppercase_slip_id
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_slip_has_two_records_test_case() {
    Given an_existing_slipbox
    And a_cache_with_two_records_for_the_slip
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_empty_title_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_an_empty_title
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_a_tab_in_the_title_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_a_tab_in_the_title
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_invalid_tag_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_an_invalid_tag
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_an_empty_tag_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_an_empty_tag
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}

list_slips_fails_when_a_record_has_a_tag_over_the_length_limit_test_case() {
    Given an_existing_slipbox
    And a_cache_with_a_record_with_a_tag_over_the_length_limit
    When a_user_lists_the_slips
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CACHE_DAMAGED}"
}
