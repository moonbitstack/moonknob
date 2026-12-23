// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "precedence laws" {
  assert_true(@laws.law_equal_inputs_agree_across_wins(7, 7, 1))
  assert_eq(@laws.law_missing_inputs_return_preset(42, true), 42)
  assert_eq(@laws.law_missing_inputs_return_preset(42, false), 42)
}
