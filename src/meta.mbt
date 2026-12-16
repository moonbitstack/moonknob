// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Declarative metadata descriptor for a single configuration knob (`__annotations__` / schema introspection).
#derive(Eq, Debug)
pub(all) struct KnobMeta {
  name : String
  type_name : String
  default_repr : String
  doc : String
  required : Bool
}

///|
pub fn KnobMeta::new(
  name : String,
  type_name~ : String = "String",
  default_repr~ : String = "",
  doc~ : String = "",
  required~ : Bool = false,
) -> KnobMeta {
  { name, type_name, default_repr, doc, required, }
}

///|
/// Ordered schema of configuration knobs with O(n) key lookup and `schema["name"]` indexing.
#derive(Eq, Debug)
pub struct KnobSchema {
  priv fields : Array[KnobMeta]
}

///|
pub fn KnobSchema::new(fields : Array[KnobMeta]) -> KnobSchema {
  { fields: fields.copy(), }
}

///|
pub fn KnobSchema::fields(self : KnobSchema) -> ArrayView[KnobMeta] {
  self.fields[:]
}

///|
pub fn KnobSchema::length(self : KnobSchema) -> Int32 {
  self.fields.length()
}

///|
pub fn KnobSchema::iter(self : KnobSchema) -> Iter[KnobMeta] {
  self.fields.iter()
}

///|
pub fn KnobSchema::get(self : KnobSchema, name : String) -> KnobMeta? {
  for field in self.fields {
    if field.name == name {
      return Some(field)
    }
  }
  None
}

///|
pub fn KnobSchema::contains(self : KnobSchema, name : String) -> Bool {
  self.get(name) is Some(_)
}

///|
/// Indexed knob lookup (`schema["timeout"]`); aborts if missing.
#alias("_[_]")
pub fn KnobSchema::at(self : KnobSchema, name : String) -> KnobMeta {
  match self.get(name) {
    Some(meta) => meta
    None => abort("moonknob: missing knob '\{name}'")
  }
}
