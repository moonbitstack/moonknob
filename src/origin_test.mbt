// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
struct CustomSink {
  tag : String
}

///|
impl @moonknob.ExplainSink for CustomSink with fn explain_provenance(
  self,
  prov,
  _schema,
) {
  "[\{self.tag}] count=\{prov.length()} clashes=\{prov.clashes().length()}"
}

///|
test "KB06 Wins flip/default/json and KnobMeta sensitive/deprecated" {
  let d : @moonknob.Wins = Default::default()
  assert_eq(d, Extra)
  assert_eq(d.flip(), Base)
  assert_eq(d.flip().flip(), Extra)
  let j = @json.ToJson::to_json(d)
  let parsed : @moonknob.Wins = @json.from_json(j)
  assert_eq(parsed, Extra)

  let schema = @moonknob.KnobSchema::new([
    @moonknob.KnobMeta::new(
      "api_key",
      type_name="String",
      default_repr="super-secret",
      doc="Secret API token",
      required=true,
      sensitive=true,
    ),
    @moonknob.KnobMeta::new(
      "old_timeout",
      type_name="Int32",
      default_repr="30",
      doc="Legacy timeout",
      deprecated="timeout_ms",
    ),
  ])
  let sj = @json.ToJson::to_json(schema)
  let round : @moonknob.KnobSchema = @json.from_json(sj)
  assert_eq(round, schema)
  assert_eq(schema.deprecation_warnings(["api_key", "old_timeout"]), [
    "knob 'old_timeout' is deprecated; use 'timeout_ms' instead",
  ])
}

///|
test "KB07 KB08 Origin provenance tracking and sensitive masking" {
  let merge = @moonknob.Merge::new(Extra)
  let prov = @moonknob.Provenance::new()
  let o_preset : @moonknob.Origin = Preset
  let o_profile : @moonknob.Origin = Profile("prod")
  let o_file : @moonknob.Origin = File(path="app.toml", line=12, col=3)
  let o_env : @moonknob.Origin = Env("APP_TIMEOUT")
  let v1 = merge.pick_traced(prov, "timeout", 30, o_preset, Some(20), o_profile)
  let v2 = merge.pick_traced(prov, "timeout", v1, o_profile, Some(15), o_file)
  let v3 = merge.pick_traced(prov, "timeout", v2, o_file, Some(10), o_env)
  assert_eq(v3, 10)
  let trace = prov["timeout"]
  assert_eq(trace.winner, o_env)
  assert_eq(trace.clashed, true)
  assert_eq(trace.overridden.contains(o_preset), true)
  assert_eq(trace.overridden.contains(o_profile), true)
  assert_eq(trace.overridden.contains(o_file), true)

  let secret = merge.pick_traced(
    prov,
    "token",
    "plain-default",
    o_preset,
    Some("real-secret-999"),
    Env("API_TOKEN"),
    sensitive=true,
  )
  assert_eq(secret, "real-secret-999")
  assert_eq(prov["token"].value_repr, "***")
  let table = prov.to_table()
  assert_eq(table.contains("real-secret-999"), false)
  assert_eq(table.contains("***"), true)
  assert_eq(table.contains("env:APP_TIMEOUT"), true)

  let json_sink = @moonknob.JsonExplain::{ }
  let jout = prov.explain(json_sink)
  assert_eq(jout.contains("real-secret-999"), false)
  assert_eq(jout.contains("***"), true)

  let custom : CustomSink = { tag: "audit", }
  assert_eq(prov.explain(custom), "[audit] count=2 clashes=2")
}

///|
test "KB08 schema-marked sensitive key is masked in ExplainSink" {
  let prov = @moonknob.Provenance::new()
  prov.record("db_pass", Env("DB_PASS"), "hunter2")
  let schema = @moonknob.KnobSchema::new([
    @moonknob.KnobMeta::new("db_pass", sensitive=true),
  ])
  let table = prov.to_table(schema~)
  assert_eq(table.contains("hunter2"), false)
  assert_eq(table.contains("***"), true)
}

///|
test "panic Provenance::at aborts on missing key" {
  let prov = @moonknob.Provenance::new()
  prov["absent"] |> ignore
}
