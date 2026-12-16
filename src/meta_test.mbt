// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "KnobSchema metadata lookup and bracket indexing" {
  let schema = @moonknob.KnobSchema::new([
    @moonknob.KnobMeta::new(
      "timeout",
      type_name="Int32",
      default_repr="30",
      doc="Request timeout in seconds",
    ),
    @moonknob.KnobMeta::new(
      "retries",
      type_name="Int32",
      default_repr="3",
      required=true,
    ),
  ])
  assert_eq(schema.length(), 2)
  assert_eq(schema.contains("timeout"), true)
  assert_eq(schema.contains("missing"), false)
  assert_eq(schema["timeout"].default_repr, "30")
  assert_eq(schema["retries"].required, true)
  assert_eq(schema.get("missing"), None)
  let names = schema.iter().map(fn(m) { m.name }).collect()
  assert_eq(names, ["timeout", "retries"])
}

///|
test "panic KnobSchema::at aborts on unknown knob" {
  let schema = @moonknob.KnobSchema::new([@moonknob.KnobMeta::new("depth")])
  ignore(schema["unknown"])
}
