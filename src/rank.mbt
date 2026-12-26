// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Explicit authority rank (`Force` < `Override` < `Normal` < `Default`).
/// Lower numeric rank strictly dominates higher numeric rank regardless of `Wins`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Priority {
  /// Soft default (rank 1000).
  Default
  /// Standard value (rank 100).
  Normal
  /// Elevated override (rank 50).
  Override
  /// Hard policy lock (rank 0).
  Force
  /// Custom numeric rank (lower number = stronger authority).
  Custom(Int32)
}

///|
/// Numeric authority rank (lower dominates).
pub fn Priority::rank(self : Priority) -> Int32 {
  match self {
    Force => 0
    Override => 50
    Normal => 100
    Default => 1000
    Custom(r) => r
  }
}

///|
/// Returns `true` if `self` strictly dominates `other`.
pub fn Priority::stronger_than(self : Priority, other : Priority) -> Bool {
  self.rank() < other.rank()
}

///|
/// A configuration value paired with its explicit priority rank and origin.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Weighted[T] {
  value : T
  priority : Priority
  origin : Origin
}

///|
/// Constructs a `Weighted` value with explicit priority and origin.
pub fn[T] Weighted::new(
  value : T,
  priority~ : Priority = Normal,
  origin~ : Origin = Preset,
) -> Weighted[T] {
  { value, priority, origin, }
}

///|
/// Soft default value (`Priority::Default`).
pub fn[T] Weighted::mk_default(
  value : T,
  origin~ : Origin = Preset,
) -> Weighted[T] {
  { value, priority: Default, origin, }
}

///|
/// Standard priority value (`Priority::Normal`).
pub fn[T] Weighted::mk_normal(
  value : T,
  origin~ : Origin = Preset,
) -> Weighted[T] {
  { value, priority: Normal, origin, }
}

///|
/// Elevated override value (`Priority::Override`).
pub fn[T] Weighted::mk_override(
  value : T,
  origin~ : Origin = Preset,
) -> Weighted[T] {
  { value, priority: Override, origin, }
}

///|
/// Hard policy lock value (`Priority::Force`).
pub fn[T] Weighted::mk_force(
  value : T,
  origin~ : Origin = Preset,
) -> Weighted[T] {
  { value, priority: Force, origin, }
}

///|
/// Merges two rank-weighted values. A strictly stronger priority wins without
/// recording a clash; equal priority with different values records a clash and
/// resolves by `self.wins`.
pub fn[V : Eq] Merge::pick_ranked(
  self : Merge,
  name : String,
  base : Weighted[V],
  given : Weighted[V]?,
) -> Weighted[V] {
  match given {
    None => base
    Some(cand) => {
      let br = base.priority.rank()
      let cr = cand.priority.rank()
      if cand.value == base.value {
        if cr < br {
          cand
        } else {
          base
        }
      } else if br < cr {
        base
      } else if cr < br {
        cand
      } else {
        self.names.push(name)
        match self.wins {
          Extra => cand
          Base => base
        }
      }
    }
  }
}
