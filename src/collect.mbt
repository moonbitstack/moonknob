// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Merge strategy for array/list configuration knobs.
pub(all) enum ListMerge[T] {
  /// Whole-list replacement decided by `Wins` (clashes if lists differ).
  Replace
  /// Keeps `base` elements followed by `given` elements.
  Append
  /// Places `given` elements before `base` elements.
  Prepend
  /// Keeps `base` elements in order and appends unseen `given` elements.
  Dedupe
  /// Matches items by key and merges matching items in place, appending new keys.
  KeyedMerge((T) -> String, (T, T, Merge) -> T)
}

///|
/// Merges two list settings according to `strategy`.
pub fn[T : Eq] Merge::pick_list(
  self : Merge,
  name : String,
  base : Array[T],
  given : Array[T]?,
  strategy~ : ListMerge[T] = Replace,
) -> Array[T] {
  match given {
    None => base.copy()
    Some(extra) =>
      match strategy {
        Replace => self.pick(name, base, Some(extra)).copy()
        Append => {
          let out = base.copy()
          for item in extra {
            out.push(item)
          }
          out
        }
        Prepend => {
          let out = extra.copy()
          for item in base {
            out.push(item)
          }
          out
        }
        Dedupe => {
          let out : Array[T] = []
          for item in base {
            if !out.contains(item) {
              out.push(item)
            }
          }
          for item in extra {
            if !out.contains(item) {
              out.push(item)
            }
          }
          out
        }
        KeyedMerge(key_of, merge_item) => {
          let out = base.copy()
          let keys : Array[String] = base.map(key_of)
          for item in extra {
            let k = key_of(item)
            let mut found = -1
            for i = 0; i < keys.length(); i = i + 1 {
              if keys[i] == k {
                found = i
                break
              }
            }
            if found >= 0 {
              if out[found] != item {
                out[found] = merge_item(out[found], item, self)
              }
            } else {
              keys.push(k)
              out.push(item)
            }
          }
          out
        }
      }
  }
}

///|
/// Merge mode for nested configuration maps.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum MapMerge {
  /// Top-level keys only; nested objects are replaced atomically.
  Shallow
  /// Recursively merges nested JSON objects and reports dotted clash paths (`"a.b.c"`).
  Deep
  /// Any shared key across both maps is recorded as a clash even when values match.
  StrictDisjoint
}

///|
pub impl Default for MapMerge with fn default() -> MapMerge {
  Deep
}

///|
/// Recursively merges two JSON maps according to `mode`, reporting leaf clash
/// paths prefixed by `prefix` (joined with `"."`) into `self`.
pub fn Merge::merge_map_deep(
  self : Merge,
  base : Map[String, Json],
  extra : Map[String, Json],
  mode~ : MapMerge = Deep,
  prefix~ : String = "",
) -> Map[String, Json] {
  let out = base.copy()
  for key, extra_val in extra {
    let full = if prefix == "" { key } else { "\{prefix}.\{key}" }
    match base.get(key) {
      None => out[key] = extra_val
      Some(base_val) =>
        match mode {
          Deep =>
            match (base_val, extra_val) {
              (Object(bm), Object(em)) =>
                out[key] = Json::object(
                  self.merge_map_deep(bm, em, mode=Deep, prefix=full),
                )
              _ => out[key] = self.pick(full, base_val, Some(extra_val))
            }
          Shallow => out[key] = self.pick(full, base_val, Some(extra_val))
          StrictDisjoint => {
            self.names.push(full)
            out[key] = match self.wins {
              Extra => extra_val
              Base => base_val
            }
          }
        }
    }
  }
  out
}
