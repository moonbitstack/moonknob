// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
struct PluginSpec {
  name : String
  enabled : Bool
  weight : Int32
}

///|
test "KB09 ListMerge five strategies including KeyedMerge" {
  let m1 = @moonknob.Merge::new(Extra)
  assert_eq(m1.pick_list("tags", ["a", "b"], Some(["c"]), strategy=Replace), [
    "c",
  ])
  assert_eq(m1.names().to_owned(), ["tags"])

  let m2 = @moonknob.Merge::new(Extra)
  assert_eq(m2.pick_list("tags", ["a", "b"], Some(["c"]), strategy=Append), [
    "a", "b", "c",
  ])
  assert_eq(m2.pick_list("tags", ["a", "b"], Some(["c"]), strategy=Prepend), [
    "c", "a", "b",
  ])
  assert_eq(
    m2.pick_list("tags", ["a", "b", "a"], Some(["b", "c"]), strategy=Dedupe),
    ["a", "b", "c"],
  )

  let m3 = @moonknob.Merge::new(Extra)
  let base_plugins : Array[PluginSpec] = [
    { name: "auth", enabled: true, weight: 10, },
    { name: "cors", enabled: false, weight: 20, },
  ]
  let extra_plugins : Array[PluginSpec] = [
    { name: "cors", enabled: true, weight: 25, },
    { name: "trace", enabled: true, weight: 5, },
  ]
  let merged = m3.pick_list(
    "plugins",
    base_plugins,
    Some(extra_plugins),
    strategy=KeyedMerge(p => p.name, (a, b, m) => {
      name: a.name,
      enabled: m.pick("plugins.\{a.name}.enabled", a.enabled, Some(b.enabled)),
      weight: m.pick("plugins.\{a.name}.weight", a.weight, Some(b.weight)),
    }),
  )
  assert_eq(merged, [
    { name: "auth", enabled: true, weight: 10, },
    { name: "cors", enabled: true, weight: 25, },
    { name: "trace", enabled: true, weight: 5, },
  ])
  assert_eq(m3.names().to_owned(), [
    "plugins.cors.enabled", "plugins.cors.weight",
  ])
}

///|
test "KB10 MapMerge Deep preserves untouched siblings and reports dotted clash paths" {
  let base : Map[String, Json] = {
    "a": Json::object({
      "b": Json::object({ "c": Json(1), "keep": Json("yes") }),
      "sib": Json(true),
    }),
  }
  let extra : Map[String, Json] = {
    "a": Json::object({
      "b": Json::object({ "c": Json(2), "added": Json("ok") }),
    }),
  }
  let m = @moonknob.Merge::new(Extra)
  let merged = m.merge_map_deep(base, extra, mode=Deep)
  assert_eq(m.names().to_owned(), ["a.b.c"])
  match merged.get("a") {
    Some(Object(a_map)) => {
      assert_eq(a_map.get("sib"), Some(Json(true)))
      match a_map.get("b") {
        Some(Object(b_map)) => {
          assert_eq(b_map.get("c"), Some(Json(2)))
          assert_eq(b_map.get("keep"), Some(Json("yes")))
          assert_eq(b_map.get("added"), Some(Json("ok")))
        }
        _ => abort("expected nested object b")
      }
    }
    _ => abort("expected nested object a")
  }

  let m_disjoint = @moonknob.Merge::new(Base)
  let d = m_disjoint.merge_map_deep(
    { "k": Json(1) },
    { "k": Json(1) },
    mode=StrictDisjoint,
  )
  assert_eq(d.get("k"), Some(Json(1)))
  assert_eq(m_disjoint.names().to_owned(), ["k"])
}
