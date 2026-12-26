// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn json_schema_type(type_name : String) -> String {
  if type_name == "Int" ||
    type_name == "Int32" ||
    type_name == "Int64" ||
    type_name == "UInt" ||
    type_name == "UInt32" ||
    type_name == "UInt64" {
    "integer"
  } else if type_name == "Double" || type_name == "Float" {
    "number"
  } else if type_name == "Bool" {
    "boolean"
  } else if type_name.has_prefix("Array") {
    "array"
  } else if type_name.has_prefix("Map") {
    "object"
  } else {
    "string"
  }
}

///|
fn env_key(prefix : String, name : String) -> String {
  let raw = if prefix == "" { name } else { "\{prefix}_\{name}" }
  let buf = StringBuilder()
  for ch in raw {
    if ch == '.' || ch == '-' || ch == ' ' || ch == '/' {
      buf.write_char('_')
    } else if ch >= 'a' && ch <= 'z' {
      buf.write_char((ch.to_int() - 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn escape_md_cell(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    if ch == '|' {
      buf.write_string("\\|")
    } else if ch == '\n' {
      buf.write_char(' ')
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Renders this `KnobSchema` as a zero-dependency JSON Schema Draft 2020-12 document.
/// Sensitive knob defaults are masked as `"***"`.
pub fn KnobSchema::to_json_schema(
  self : KnobSchema,
  title~ : String = "Config",
) -> String {
  let props : Map[String, Json] = Map([])
  let req : Array[Json] = []
  for field in self.fields {
    let entry : Map[String, Json] = Map([])
    entry["type"] = Json(json_schema_type(field.type_name))
    if field.doc != "" {
      entry["description"] = Json(field.doc)
    }
    if field.sensitive {
      entry["default"] = Json("***")
      entry["writeOnly"] = Json(true)
    } else if field.default_repr != "" {
      entry["default"] = Json(field.default_repr)
    }
    match field.deprecated {
      Some(_) => entry["deprecated"] = Json(true)
      None => ()
    }
    props[field.name] = Json::object(entry)
    if field.required {
      req.push(Json(field.name))
    }
  }
  let root : Map[String, Json] = Map([])
  root["$schema"] = Json("https://json-schema.org/draft/2020-12/schema")
  root["title"] = Json(title)
  root["type"] = Json("object")
  root["properties"] = Json::object(props)
  if !req.is_empty() {
    root["required"] = Json::array(req)
  }
  root["additionalProperties"] = Json(false)
  Json::object(root).stringify(indent=2)
}

///|
/// Renders this `KnobSchema` as a centered Markdown reference table.
/// Sensitive defaults are masked as `"***"`.
pub fn KnobSchema::to_markdown_table(self : KnobSchema) -> String {
  let buf = StringBuilder()
  buf.write_string(
    "| Name | Type | Default | Required | Status | Description |\n",
  )
  buf.write_string("| :---: | :---: | :---: | :---: | :---: | :---: |\n")
  for field in self.fields {
    let def_text = if field.sensitive {
      "`***`"
    } else if field.default_repr == "" {
      "—"
    } else {
      "`\{escape_md_cell(field.default_repr)}`"
    }
    let req_text = if field.required { "yes" } else { "no" }
    let status = match field.deprecated {
      Some(repl) =>
        if repl == "" {
          "deprecated"
        } else {
          "deprecated -> `\{escape_md_cell(repl)}`"
        }
      None => if field.sensitive { "sensitive" } else { "active" }
    }
    let desc = if field.doc == "" { "—" } else { escape_md_cell(field.doc) }
    buf.write_string(
      "| `\{escape_md_cell(field.name)}` | `\{escape_md_cell(field.type_name)}` | \{def_text} | \{req_text} | \{status} | \{desc} |\n",
    )
  }
  buf.to_string()
}

///|
/// Renders this `KnobSchema` as a `.env.example` template with comments.
/// Sensitive keys omit real defaults.
pub fn KnobSchema::to_env_template(
  self : KnobSchema,
  prefix~ : String = "",
) -> String {
  let buf = StringBuilder()
  for field in self.fields {
    if field.doc != "" {
      buf.write_string("# \{field.doc}\n")
    }
    match field.deprecated {
      Some(repl) =>
        if repl == "" {
          buf.write_string("# DEPRECATED\n")
        } else {
          buf.write_string("# DEPRECATED: use \{repl}\n")
        }
      None => ()
    }
    let key = env_key(prefix, field.name)
    if field.sensitive {
      buf.write_string("\{key}=\n")
    } else {
      buf.write_string("\{key}=\{field.default_repr}\n")
    }
  }
  buf.to_string()
}
