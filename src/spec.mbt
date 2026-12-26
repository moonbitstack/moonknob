// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Open structured configuration contract enabling recursive nested config merges.
pub(open) trait Mergeable {
  fn merge_into(Self, Self, Merge, String) -> Self
}

///|
/// Joins a parent prefix and child field name with `"."` when `prefix` is non-empty.
pub fn Merge::scoped_name(prefix : String, field : String) -> String {
  if prefix == "" {
    field
  } else {
    "\{prefix}.\{field}"
  }
}

///|
/// Combines two `Mergeable` configurations under optional dotted `prefix`.
pub fn[T : Mergeable] Merge::combine(
  self : Merge,
  base : T,
  extra : T,
  prefix~ : String = "",
) -> T {
  base.merge_into(extra, self, prefix)
}
