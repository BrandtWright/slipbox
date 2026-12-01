# shellcheck shell=sh

################################################################################
# When Steps
################################################################################

a_user_regenerates_the_cache() {
    exercise_sut -r
}

################################################################################
# Sanity Checks
################################################################################

regenerate_cache_fails_when_the_slipbox_is_not_set_test_case() {
    Given an_unset_slipbox
    When a_user_regenerates_the_cache
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_SET}"
}

regenerate_cache_fails_when_the_slipbox_does_not_exist_test_case() {
    Given a_slipbox_that_does_not_exist
    When a_user_regenerates_the_cache
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_PATH_NOT_FOUND}"
}

regenerate_cache_fails_when_the_slipbox_is_not_writable_test_case() {
    Given an_unwritable_slipbox
    When a_user_regenerates_the_cache
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_WRITABLE}"
}

regenerate_cache_fails_when_yq_is_not_mikefarahs_v4_test_case() {
    Given an_existing_slipbox
    And a_yq_that_is_not_mikefarahs_v4
    When a_user_regenerates_the_cache
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_YQ_UNSUPPORTED}"
}

################################################################################
# Command Handler
################################################################################

regenerate_cache_warns_when_the_slipbox_has_no_slips_test_case() {
    Given an_existing_slipbox
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_to_stderr "Warning: no slips found to regenerate.
Regeneration complete. 0 slip(s) processed."
    And the_cache_contains_exactly ""
}

regenerate_cache_adds_an_entry_for_every_slip_test_case() {
    Given a_valid_slip_id
    And another_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And another_existing_slip_file
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_to_stderr "Regeneration complete. 2 slip(s) processed."
    And the_cache_has_entries 2
    And the_slipbox_contains_no_temporary_files
    And the_cache_contains_an_entry "${slip_id}" \
        "Example Zettelkasten Slip" "tag-one,tag_two"
    And the_cache_contains_an_entry "${other_slip_id}" \
        "Another Slip" "tag-three"
}

regenerate_cache_removes_entries_for_deleted_slips_test_case() {
    Given a_valid_slip_id
    And another_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_cache_with_an_entry_for_a_deleted_slip
    When a_user_regenerates_the_cache
    Then it_succeeds
    And the_cache_has_no_entry_for "${other_slip_id}"
    And the_cache_contains_an_entry "${slip_id}" \
        "Example Zettelkasten Slip" "tag-one,tag_two"
}

regenerate_cache_skips_directories_that_are_not_slips_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_directory_that_is_not_a_slip
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_a_line_to_stderr_matching '^Warning: skipping invalid slip ID: not-a-slip$'
    And it_writes_a_line_to_stderr_matching '^Regeneration complete\. 1 slip\(s\) processed\.$'
    And the_cache_has_entries 1
}

regenerate_cache_skips_a_slip_directory_whose_name_has_a_second_line_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_slip_directory_whose_name_has_a_second_line
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_a_line_to_stderr_matching \
        "^Warning: skipping invalid slip ID: ${slip_id}\$"
    And it_writes_a_line_to_stderr_matching \
        '^Regeneration complete\. 1 slip\(s\) processed\.$'
    And the_cache_has_entries 1
}

regenerate_cache_skips_slip_directories_that_are_not_lowercase_test_case() {
    Given a_valid_slip_id
    And an_uppercase_slip_directory
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_a_line_to_stderr_matching \
        '^Warning: skipping slip ID that is not lowercase: 98719A0D-9371-4920-99E8-F86BF98DD9DD$'
    And the_cache_has_entries 0
}

regenerate_cache_ignores_hidden_directories_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_hidden_directory_in_the_slipbox
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_to_stderr "Regeneration complete. 1 slip(s) processed."
}

regenerate_cache_skips_a_slip_without_a_title_and_continues_test_case() {
    Given a_valid_slip_id
    And another_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_slip_without_a_title
    When a_user_regenerates_the_cache
    Then it_succeeds
    And it_writes_a_line_to_stderr_matching \
        '^Warning: skipping slip without a title: .*/0d5d1c6e-3e0f-4b5a-9c51-2f4b0e8a7d13/README\.md$'
    And it_writes_a_line_to_stderr_matching '^Regeneration complete\. 1 slip\(s\) processed\.$'
    And the_cache_has_entries 1
    And the_cache_has_no_entry_for "${other_slip_id}"
}

regenerate_cache_keeps_the_permissions_of_the_cache_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_cache_with_mode 640
    When a_user_regenerates_the_cache
    Then it_succeeds
    And the_mode_of "${SLIPBOX}/.cache" "-rw-r-----"
}

regenerate_cache_fails_when_the_cache_stays_locked_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And a_cache_lock_left_by_another_process
    And a_sleep_that_returns_immediately
    When a_user_regenerates_the_cache
    Then it_fails_because_the_cache_is_locked
    And the_file_does_not_exist "${SLIPBOX}/.cache"
}
