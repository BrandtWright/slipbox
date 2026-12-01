# shellcheck shell=sh

################################################################################
# When Steps
################################################################################

a_user_saves_a_slip() {
    # Saves ${slip_contents} (read from stdin) as ${slip_id}; omits the slip
    # id argument when no slip id was given.
    set -- -s
    if [ "${slip_id+set}" = set ]; then
        set -- "$@" "${slip_id}"
    fi
    exercise_sut_with_stdin "${slip_contents-}" "$@"
}

a_user_saves_twenty_slips_at_once() {
    # Run the saves concurrently and record a failure if any save fails.
    i=0
    pids=""
    while [ "${i}" -lt 20 ]; do
        id=$(printf '%08d-0000-4000-8000-000000000000' "${i}")
        printf '# Slip %s\n' "${i}" |
            in_sut_environment "${SUT}" -s "${id}" \
                >>"${SLIPBOX_TEST_STDOUT}" 2>>"${SLIPBOX_TEST_STDERR}" &
        pids="${pids} $!"
        i=$((i + 1))
    done
    status=0
    for pid in ${pids}; do
        wait "${pid}" || status=1
    done
    record_exit_status "${status}"
}

################################################################################
# Input Validation: Slip ID
################################################################################

save_slip_fails_when_the_slip_id_is_missing_test_case() {
    Given no_slip_id
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_a_usage_error
    And it_writes_to_stderr "Error: option -s requires an argument."
}

save_slip_fails_when_the_slip_id_is_empty_test_case() {
    Given an_empty_slip_id
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_MISSING_SLIP_ID}"
}

save_slip_fails_when_the_slip_id_is_invalid_test_case() {
    Given an_invalid_slip_id
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

save_slip_rejects_a_slip_id_followed_by_another_line_test_case() {
    Given an_existing_slipbox
    And a_slip_id_followed_by_another_line
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
    And the_slipbox_is_empty
}

save_slip_rejects_a_slip_id_with_dotdot_path_traversal_test_case() {
    Given a_slip_id_with_dotdot_path_traversal
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

save_slip_rejects_a_slip_id_with_embedded_path_traversal_test_case() {
    Given a_slip_id_with_embedded_path_traversal
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

save_slip_rejects_a_slip_id_with_forward_slashes_test_case() {
    Given a_slip_id_with_forward_slashes
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

save_slip_rejects_a_slip_id_with_backslashes_test_case() {
    Given a_slip_id_with_backslashes
    And valid_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_INVALID_SLIP_ID}"
}

################################################################################
# Input Validation: Slip Contents
################################################################################

save_slip_fails_when_the_front_matter_is_a_list_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_front_matter_that_is_a_list
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_FRONT_MATTER_NOT_A_MAPPING}"
    And the_slipbox_is_empty
}

save_slip_fails_when_the_front_matter_is_plain_text_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_front_matter_that_is_plain_text
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_FRONT_MATTER_NOT_A_MAPPING}"
    And the_slipbox_is_empty
}

save_slip_accepts_front_matter_with_only_a_comment_test_case() {
    Given a_valid_slip_id
    And slip_contents_with_only_a_comment_in_the_front_matter
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Commented Slip" ""
}

save_slip_fails_when_the_slip_has_no_title_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_without_a_title
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_MISSING_TITLE}"
    And the_slipbox_is_empty
}

save_slip_fails_when_the_front_matter_cannot_be_parsed_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_bad_front_matter
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_BAD_FRONT_MATTER}"
    And the_slipbox_is_empty
}

save_slip_fails_when_a_tag_is_not_a_string_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_that_is_not_a_string
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_TAGS_MUST_BE_STRINGS}"
    And the_slipbox_is_empty
}

save_slip_fails_when_the_tags_are_not_a_yaml_sequence_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_tags_that_are_not_a_yaml_sequence
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_to_stderr "${SLIPBOX_CONTENT_TAGS_NOT_A_SEQUENCE}"
    And the_slipbox_is_empty
}

save_slip_fails_when_a_tag_contains_whitespace_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_containing_whitespace
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_a_line_to_stderr_matching '^Error: invalid tag: tag one'
    And the_slipbox_is_empty
}

save_slip_fails_when_a_tag_contains_special_characters_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_containing_special_characters
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_a_line_to_stderr_matching '^Error: invalid tag: \.hash-tag'
    And the_slipbox_is_empty
}

save_slip_fails_when_a_tag_contains_a_comma_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_containing_a_comma
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_a_line_to_stderr_matching '^Error: invalid tag: tag,one$'
    And the_slipbox_is_empty
}

save_slip_fails_when_a_tag_is_empty_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_an_empty_tag
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_a_line_to_stderr_matching '^Error: invalid tag: $'
    And the_slipbox_is_empty
}

save_slip_accepts_a_tag_at_the_length_limit_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_at_the_length_limit
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" \
        "Example Zettelkasten Slip" "$(repeat a 64)"
}

save_slip_fails_when_a_tag_is_too_long_test_case() {
    Given an_existing_slipbox
    And a_valid_slip_id
    And slip_contents_with_a_tag_that_is_too_long
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And it_writes_a_line_to_stderr_matching '^Error: invalid tag: a{65}$'
    And the_slipbox_is_empty
}

save_slip_fails_when_yq_is_not_mikefarahs_v4_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And a_yq_that_is_not_mikefarahs_v4
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_YQ_UNSUPPORTED}"
    And the_slipbox_is_empty
}

################################################################################
# Sanity Checks: Slipbox
################################################################################

save_slip_fails_when_the_slipbox_is_not_set_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_unset_slipbox
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_SET}"
}

save_slip_fails_when_the_slipbox_path_contains_shell_metacharacters_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slipbox_path_with_shell_metacharacters
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_INVALID_PATH}"
}

save_slip_fails_when_the_slipbox_is_not_a_directory_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slipbox_that_is_a_file
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_A_DIRECTORY}"
}

save_slip_fails_when_the_slipbox_is_not_writable_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_unwritable_slipbox
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_NOT_WRITABLE}"
}

################################################################################
# Sanity Checks: Slip Directory and File
################################################################################

save_slip_fails_when_the_slip_directory_is_not_a_directory_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slip_directory_that_is_a_file
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_DIR_NOT_A_DIRECTORY}"
}

save_slip_fails_when_the_slip_directory_is_not_writable_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_unwritable_slip_directory
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_NOT_WRITABLE}"
}

save_slip_fails_when_the_slip_file_is_not_a_file_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slip_file_that_is_a_directory
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_FILE_NOT_A_FILE}"
}

save_slip_fails_when_the_slip_file_is_not_writable_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_unwritable_slip_file
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_CONTENT_NOT_WRITABLE}"
}

save_slip_refuses_to_replace_a_symbolically_linked_slip_file_test_case() {
    Given a_valid_slip_id
    And a_slip_file_that_is_a_symbolic_link
    And new_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_FILE_IS_A_LINK}"
    And the_file_is_a_symbolic_link "${SLIPBOX}/${slip_id}/README.md"
}

save_slip_refuses_to_replace_a_hard_linked_slip_file_test_case() {
    Given a_valid_slip_id
    And a_slip_file_that_is_a_hard_link
    And new_slip_contents
    When a_user_saves_a_slip
    Then it_fails_with_an_error
    And it_writes_to_stderr "${SLIPBOX_SLIP_FILE_IS_A_LINK}"
    And the_file_contains_exactly "${TMPDIR}/linked.md" "${original_slip_contents}"
}

################################################################################
# Command Handler: Creating and Overwriting Slips
################################################################################

save_slip_creates_the_slipbox_when_it_does_not_exist_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slipbox_that_does_not_exist
    When a_user_saves_a_slip
    Then it_succeeds
    And the_directory_exists "${SLIPBOX}"
    And the_mode_of "${SLIPBOX}" "drwx------"
}

save_slip_does_not_create_the_slipbox_when_the_save_is_rejected_test_case() {
    Given a_valid_slip_id
    And slip_contents_without_a_title
    And a_slipbox_that_does_not_exist
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And the_file_does_not_exist "${SLIPBOX}"
}

save_slip_removes_every_directory_it_created_when_the_save_is_rejected_test_case() {
    Given a_valid_slip_id
    And slip_contents_without_a_title
    And a_slipbox_inside_directories_that_do_not_exist
    When a_user_saves_a_slip
    Then it_fails_with_invalid_input
    And the_file_does_not_exist "${TMPDIR}/outer"
    And the_directory_exists "${TMPDIR}"
}

save_slip_creates_every_missing_directory_of_the_slipbox_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And a_slipbox_inside_directories_that_do_not_exist
    When a_user_saves_a_slip
    Then it_succeeds
    And the_slipbox_contains_only_the_slips "${slip_id}"
}

save_slip_creates_the_slip_directory_when_it_does_not_exist_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And no_slip_directory
    When a_user_saves_a_slip
    Then it_succeeds
    And the_directory_exists "${SLIPBOX}/${slip_id}"
    And the_mode_of "${SLIPBOX}/${slip_id}" "drwx------"
    And the_mode_of "${SLIPBOX}/${slip_id}/README.md" "-rw-------"
}

save_slip_writes_the_slip_file_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_file_exists "${SLIPBOX}/${slip_id}/README.md"
    And the_slip_file_contains_exactly "${slip_contents}"
    And it_writes_nothing_to_stdout
    And the_slipbox_contains_no_temporary_files
}

save_slip_overwrites_an_existing_slip_file_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And new_slip_contents
    When a_user_saves_a_slip
    Then it_succeeds
    And the_slip_file_contains_exactly "${slip_contents}"
}

save_slip_keeps_the_permissions_of_a_slip_it_overwrites_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file_with_mode 640
    And new_slip_contents
    When a_user_saves_a_slip
    Then it_succeeds
    And the_mode_of "${SLIPBOX}/${slip_id}/README.md" "-rw-r-----"
    And the_slip_file_contains_exactly "${slip_contents}"
}

save_slip_accepts_a_slip_without_front_matter_test_case() {
    Given a_valid_slip_id
    And slip_contents_without_front_matter
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_slip_file_contains_exactly "${slip_contents}"
    And the_cache_contains_an_entry "${slip_id}" "Untagged Slip" ""
}

save_slip_stores_an_uppercase_slip_id_in_lowercase_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slip_file
    And the_slip_id_in_uppercase
    When a_user_saves_a_slip
    Then it_succeeds
    And the_slipbox_contains_only_the_slips "98719a0d-9371-4920-99e8-f86bf98dd9dd"
}

################################################################################
# Command Handler: Titles
################################################################################

save_slip_keeps_hash_characters_inside_the_title_test_case() {
    Given a_valid_slip_id
    And slip_contents_titled "Notes on C# and F#" tag-one
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Notes on C# and F#" "tag-one"
}

save_slip_removes_a_closing_sequence_from_the_title_test_case() {
    Given a_valid_slip_id
    And slip_contents_titled "Closed Title ##" tag-one
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Closed Title" "tag-one"
}

save_slip_ignores_headings_inside_fenced_code_blocks_test_case() {
    Given a_valid_slip_id
    And slip_contents_with_a_heading_in_a_code_block
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Real Title" ""
}

save_slip_replaces_tabs_in_the_title_with_spaces_test_case() {
    Given a_valid_slip_id
    And slip_contents_titled "$(printf 'Tabbed\tTitle')" tag-one
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Tabbed Title" "tag-one"
}

save_slip_drops_control_characters_from_the_title_test_case() {
    Given a_valid_slip_id
    And slip_contents_titled "$(printf 'Bell\007 and Escape\033 Title')" tag-one
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Bell and Escape Title" "tag-one"
}

save_slip_ignores_comments_in_the_front_matter_when_finding_the_title_test_case() {
    Given a_valid_slip_id
    And slip_contents_with_a_comment_in_the_front_matter
    And an_existing_slipbox
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_an_entry "${slip_id}" "Real Title" "tag-one"
}


################################################################################
# Command Handler: Cache
################################################################################

save_slip_creates_the_cache_when_it_does_not_exist_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And no_cache_file
    When a_user_saves_a_slip
    Then it_succeeds
    And the_file_exists "${SLIPBOX}/.cache"
}

save_slip_keeps_the_permissions_of_the_cache_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And a_cache_with_mode 640
    When a_user_saves_a_slip
    Then it_succeeds
    And the_mode_of "${SLIPBOX}/.cache" "-rw-r-----"
}

save_slip_replaces_a_stale_cache_entry_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And a_cache_with_a_stale_entry_for_the_slip
    When a_user_saves_a_slip
    Then it_succeeds
    And the_cache_contains_exactly_one_entry_for_the_slip
    And the_cache_contains_exactly "$(cache_record "${slip_id}" \
        "Example Zettelkasten Slip" "tag-one,tag_two")
"
}

################################################################################
# Command Handler: Concurrency
################################################################################

save_slip_keeps_every_cache_entry_when_slips_are_saved_concurrently_test_case() {
    Given an_existing_slipbox
    When a_user_saves_twenty_slips_at_once
    Then it_succeeds
    And the_cache_has_entries 20
    And the_slipbox_contains_no_temporary_files
    And the_file_does_not_exist "${SLIPBOX}/.cache.lock"
}

save_slip_fails_when_the_cache_stays_locked_test_case() {
    Given a_valid_slip_id
    And valid_slip_contents
    And an_existing_slipbox
    And a_cache_lock_left_by_another_process
    And a_sleep_that_returns_immediately
    When a_user_saves_a_slip
    Then it_fails_because_the_cache_is_locked
    And it_writes_a_line_to_stderr_matching \
        '^Error: the cache is locked by another snote process\. If none is running, remove .*/\.cache\.lock$'
    And the_file_exists "${SLIPBOX}/.cache.lock"
    And the_slipbox_contains_only_the_slips
}
