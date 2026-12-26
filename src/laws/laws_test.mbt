// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "moonknob laws sanity check" {
  assert_eq(@laws.law_equal_inputs_agree_across_wins(10, 10, 5), true)
  assert_eq(@laws.law_missing_inputs_return_preset(42, true), 42)
  assert_eq(@laws.law_missing_inputs_return_preset(42, false), 42)
  assert_eq(@laws.law_idempotent_same_value_no_clash(7, 1, true), true)
  assert_eq(@laws.law_idempotent_same_value_no_clash(7, 1, false), true)
  assert_eq(@laws.law_cascade_associative(1, true, 2, true, 3), true)
  assert_eq(@laws.law_cascade_associative(1, true, 2, false, 3), true)
  assert_eq(@laws.law_priority_force_dominates_normal(9, 1, true), true)
  assert_eq(@laws.law_priority_force_dominates_normal(9, 1, false), true)
  assert_eq(
    @laws.law_provenance_winner_matches_value(true, 10, true, 20, 5, true),
    true,
  )
  assert_eq(
    @laws.law_provenance_winner_matches_value(true, 10, true, 20, 5, false),
    true,
  )
}
