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
#proof_pure
fn clashed_law(
  has_rec : Bool,
  rec_val : Int32,
  has_flat : Bool,
  flat_val : Int32,
) -> Bool {
  has_rec && has_flat && rec_val != flat_val
}

///|
#proof_pure
fn layer_apply(cur : Int32, has : Bool, value : Int32) -> Int32 {
  if has {
    value
  } else {
    cur
  }
}

///|
#proof_pure
fn rank_pick(
  base_val : Int32,
  base_rank : Int32,
  given_val : Int32,
  given_rank : Int32,
  wins_extra : Bool,
) -> Int32 {
  if base_rank < given_rank {
    base_val
  } else if given_rank < base_rank {
    given_val
  } else if wins_extra {
    given_val
  } else {
    base_val
  }
}

///|
#proof_pure
fn winner_tag(
  has_rec : Bool,
  rec_val : Int32,
  has_flat : Bool,
  flat_val : Int32,
  wins_extra : Bool,
) -> Int32 {
  // 0 = preset, 1 = record, 2 = flat
  if !has_rec && !has_flat {
    0
  } else if has_rec && !has_flat {
    1
  } else if !has_rec && has_flat {
    2
  } else if rec_val == flat_val {
    1
  } else if wins_extra {
    2
  } else {
    1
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

///|
pub fn law_idempotent_same_value_no_clash(
  value : Int32,
  preset : Int32,
  wins_extra : Bool,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  pick_law(true, value, true, value, preset, wins_extra) == value &&
  !clashed_law(true, value, true, value)
}

///|
pub fn law_cascade_associative(
  preset : Int32,
  has1 : Bool,
  v1 : Int32,
  has2 : Bool,
  v2 : Int32,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  let seq = layer_apply(layer_apply(preset, has1, v1), has2, v2)
  let composed_has = has1 || has2
  let composed_val = if has2 { v2 } else { v1 }
  seq == layer_apply(preset, composed_has, composed_val)
}

///|
pub fn law_priority_force_dominates_normal(
  base_val : Int32,
  given_val : Int32,
  wins_extra : Bool,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  rank_pick(base_val, 0, given_val, 100, wins_extra) == base_val &&
  rank_pick(given_val, 100, base_val, 0, wins_extra) == base_val
}

///|
pub fn law_provenance_winner_matches_value(
  has_rec : Bool,
  rec_val : Int32,
  has_flat : Bool,
  flat_val : Int32,
  preset : Int32,
  wins_extra : Bool,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  let v = pick_law(has_rec, rec_val, has_flat, flat_val, preset, wins_extra)
  let tag = winner_tag(has_rec, rec_val, has_flat, flat_val, wins_extra)
  let expected = if tag == 0 {
    preset
  } else if tag == 1 {
    rec_val
  } else {
    flat_val
  }
  v == expected
}
