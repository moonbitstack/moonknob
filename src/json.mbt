// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Compact local RFC 8259 JSON encoder for provenance output.

///|
fn write_json_str(buf : StringBuilder, s : String) -> Unit {
  buf.write_char('"')
  for ch in s {
    match ch {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\b' => buf.write_string("\\b")
      '\u{0c}' => buf.write_string("\\f")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      c if c.to_int() < 0x20 => {
        let code = c.to_int()
        let hex = "0123456789abcdef"
        buf.write_string("\\u00")
        buf.write_char(hex[(code >> 4) & 0x0f].to_int().unsafe_to_char())
        buf.write_char(hex[code & 0x0f].to_int().unsafe_to_char())
      }
      c => buf.write_char(c)
    }
  }
  buf.write_char('"')
}

///|
fn write_json(buf : StringBuilder, value : Json) -> Unit {
  match value {
    Null => buf.write_string("null")
    True => buf.write_string("true")
    False => buf.write_string("false")
    Number(n, repr~) =>
      match repr {
        Some(r) => buf.write_string(r)
        None =>
          if n.is_finite() {
            buf.write_string(n.to_string())
          } else {
            buf.write_string("null")
          }
      }
    String(s) => write_json_str(buf, s)
    Array(items) => {
      buf.write_char('[')
      for i, item in items {
        if i > 0 {
          buf.write_char(',')
        }
        write_json(buf, item)
      }
      buf.write_char(']')
    }
    Object(map) => {
      buf.write_char('{')
      let mut first = true
      map.each(fn(k, v) {
        if !first {
          buf.write_char(',')
        }
        first = false
        write_json_str(buf, k)
        buf.write_char(':')
        write_json(buf, v)
      })
      buf.write_char('}')
    }
  }
}

///|
fn encode_json(value : Json) -> String {
  let buf = StringBuilder()
  write_json(buf, value)
  buf.to_string()
}
