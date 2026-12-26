// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Multi-layer traced configuration cascade (`Preset < Profile < File < Env < Record < Flat`).
struct Chain[T] {
  preset : T
  preset_origin : Origin
  steps : Array[(Origin, (T, Merge, Provenance) -> T)]
}

///|
/// Starts a cascade chain from `preset`.
pub fn[T] Chain::of(preset : T, origin~ : Origin = Preset) -> Chain[T] {
  { preset, preset_origin: origin, steps: [], }
}

///|
/// Appends a layer patch tagged with `origin`.
pub fn[T] Chain::layer(
  self : Chain[T],
  origin : Origin,
  patch : (T, Merge, Provenance) -> T,
) -> Chain[T] {
  let next = self.steps.copy()
  next.push((origin, patch))
  { preset: self.preset, preset_origin: self.preset_origin, steps: next, }
}

///|
/// Conditionally appends a named `Profile` layer when `active` is `true`.
pub fn[T] Chain::profile(
  self : Chain[T],
  name : String,
  active~ : Bool,
  patch : (T, Merge, Provenance) -> T,
) -> Chain[T] {
  if active {
    self.layer(Profile(name), patch)
  } else {
    self
  }
}

///|
/// Executes every layer in order and settles clashes, returning `(value, provenance)`.
#callsite(autofill(loc))
pub fn[T] Chain::settle(
  self : Chain[T],
  wins~ : Wins = Extra,
  clash~ : OnClash[T] = Ignore,
  site~ : String = "moonknob.chain",
  loc~ : SourceLoc,
) -> (T, Provenance) {
  let merge = Merge::new(wins)
  let prov = Provenance::new()
  let mut cur = self.preset
  for step in self.steps {
    let (_, apply) = step
    cur = apply(cur, merge, prov)
  }
  let settled = merge.settle(clash, self.preset, cur, site, loc~)
  (settled, prov)
}
