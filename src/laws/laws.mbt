// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#proof_pure
fn pick_law(
  has_rec : Bool,
  rec_val : Int32,
  has_flat : Bool,
  flat_val : Int32,
  preset : Int32,
  wins_extra : Bool,
) -> Int32 {
  if wins_extra {
    if has_flat {
      flat_val
    } else if has_rec {
      rec_val
    } else {
      preset
    }
  } else if has_rec {
    rec_val
  } else if has_flat {
    flat_val
  } else {
    preset
  }
}

///|
pub fn law_equal_inputs_agree_across_wins(
  rec_val : Int32,
  flat_val : Int32,
  preset : Int32,
) -> Bool where {
  proof_require: rec_val == flat_val,
  proof_ensure: res => res == true,
} {
  pick_law(true, rec_val, true, flat_val, preset, true) ==
  pick_law(true, rec_val, true, flat_val, preset, false)
}

///|
pub fn law_missing_inputs_return_preset(
  preset : Int32,
  wins_extra : Bool,
) -> Int32 where {
  proof_ensure: res => res == preset,
} {
  pick_law(false, 0, false, 0, preset, wins_extra)
}
