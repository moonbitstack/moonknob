// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Where a configuration setting came from in a layered merge.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Origin {
  /// Library default preset.
  Preset
  /// Named environment profile (e.g. `"prod"`).
  Profile(String)
  /// Source file with 1-based line and column coordinates.
  File(path~ : String, line~ : Int32, col~ : Int32)
  /// Environment variable name.
  Env(String)
  /// Configuration record passed at a call site.
  Record(String)
  /// Per-call flat argument with parameter name and call-site location.
  Flat(param~ : String, loc~ : String)
  /// User-defined custom origin label.
  Custom(String)
}

///|
/// Captures a `Record` origin from the current call site.
#callsite(autofill(loc))
pub fn Origin::here_record(loc~ : SourceLoc) -> Origin {
  Record(loc.to_string())
}

///|
/// Captures a `Flat` origin from the current call site.
#callsite(autofill(loc))
pub fn Origin::here_flat(param : String, loc~ : SourceLoc) -> Origin {
  Flat(param~, loc=loc.to_string())
}

///|
/// Concise human-readable label for diagnostics and audit tables.
pub fn Origin::label(self : Origin) -> String {
  match self {
    Preset => "preset"
    Profile(name) => "profile:\{name}"
    File(path~, line~, col~) => "file:\{path}:\{line}:\{col}"
    Env(name) => "env:\{name}"
    Record(loc) => "record:\{loc}"
    Flat(param~, loc~) => "flat:\{param}@\{loc}"
    Custom(tag) => "custom:\{tag}"
  }
}

///|
/// Winning origin and override history for a single configuration key.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct KnobTrace {
  key : String
  winner : Origin
  value_repr : String
  sensitive : Bool
  overridden : Array[Origin]
  clashed : Bool
}

///|
/// Open audit rendering sink for configuration provenance reports.
pub(open) trait ExplainSink {
  fn explain_provenance(Self, Provenance, KnobSchema?) -> String
}

///|
/// Field-level provenance ledger recording winners and overridden origins.
#derive(Eq, Debug, ToJson, FromJson)
struct Provenance {
  entries : Array[KnobTrace]
}

///|
/// Creates an empty provenance ledger.
pub fn Provenance::new() -> Provenance {
  { entries: [], }
}

///|
/// Number of tracked keys in this provenance ledger.
pub fn Provenance::length(self : Provenance) -> Int32 {
  self.entries.length()
}

///|
/// Iterates over tracked key traces in insertion order.
pub fn Provenance::iter(self : Provenance) -> Iter[KnobTrace] {
  self.entries.iter()
}

///|
/// Looks up the trace of `key`, or `None` if absent.
pub fn Provenance::get(self : Provenance, key : String) -> KnobTrace? {
  for entry in self.entries {
    if entry.key == key {
      return Some(entry)
    }
  }
  None
}

///|
/// Returns `true` when `key` has been recorded.
pub fn Provenance::contains(self : Provenance, key : String) -> Bool {
  self.get(key) is Some(_)
}

///|
/// Indexed provenance lookup (`prov["timeout"]`); aborts if missing.
#alias("_[_]")
pub fn Provenance::at(self : Provenance, key : String) -> KnobTrace {
  match self.get(key) {
    Some(trace) => trace
    None => abort("moonknob: missing provenance key '\{key}'")
  }
}

///|
/// Records or updates the winning value and origin for `key`.
pub fn Provenance::record(
  self : Provenance,
  key : String,
  winner : Origin,
  value_repr : String,
  overridden~ : Array[Origin] = [],
  clashed~ : Bool = false,
  sensitive~ : Bool = false,
) -> Unit {
  let stored_repr = if sensitive { "***" } else { value_repr }
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].key == key {
      let prev = self.entries[i]
      let history = prev.overridden.copy()
      for item in overridden {
        history.push(item)
      }
      if prev.winner != winner {
        history.push(prev.winner)
      }
      let is_sens = prev.sensitive || sensitive
      self.entries[i] = {
        key,
        winner,
        value_repr: if is_sens {
          "***"
        } else {
          stored_repr
        },
        sensitive: is_sens,
        overridden: history,
        clashed: prev.clashed || clashed,
      }
      return
    }
  }
  self.entries.push({
    key,
    winner,
    value_repr: stored_repr,
    sensitive,
    overridden: overridden.copy(),
    clashed,
  })
}

///|
/// Returns all recorded entries where two layers disagreed with different values.
pub fn Provenance::clashes(self : Provenance) -> Array[KnobTrace] {
  let out : Array[KnobTrace] = []
  for entry in self.entries {
    if entry.clashed {
      out.push(entry)
    }
  }
  out
}

///|
fn is_entry_sensitive(entry : KnobTrace, schema : KnobSchema?) -> Bool {
  if entry.sensitive {
    return true
  }
  match schema {
    Some(s) =>
      match s.get(entry.key) {
        Some(meta) => meta.sensitive
        None => false
      }
    None => false
  }
}

///|
fn masked_value(entry : KnobTrace, schema : KnobSchema?) -> String {
  if is_entry_sensitive(entry, schema) {
    "***"
  } else {
    entry.value_repr
  }
}

///|
/// Built-in tabular `ExplainSink` for `--explain-config` diagnostics.
#derive(Eq, Default, Debug)
pub(all) struct TableExplain {}

///|
pub impl ExplainSink for TableExplain with fn explain_provenance(
  _self,
  prov,
  schema,
) {
  let buf = StringBuilder()
  buf.write_string("KEY | VALUE | WINNER | OVERRIDDEN | CLASH\n")
  for entry in prov.entries {
    let val = masked_value(entry, schema)
    let prev = entry.overridden.map(o => o.label()).join(", ")
    let clash_tag = if entry.clashed { "yes" } else { "no" }
    buf.write_string(
      "\{entry.key} | \{val} | \{entry.winner.label()} | \{prev} | \{clash_tag}\n",
    )
  }
  buf.to_string()
}

///|
/// Built-in JSON `ExplainSink` masking all sensitive entries.
#derive(Eq, Default, Debug)
pub(all) struct JsonExplain {}

///|
pub impl ExplainSink for JsonExplain with fn explain_provenance(
  _self,
  prov,
  schema,
) {
  let arr : Array[Json] = []
  for entry in prov.entries {
    let masked = is_entry_sensitive(entry, schema)
    let safe_entry : KnobTrace = {
      key: entry.key,
      winner: entry.winner,
      value_repr: if masked {
        "***"
      } else {
        entry.value_repr
      },
      sensitive: masked,
      overridden: entry.overridden,
      clashed: entry.clashed,
    }
    arr.push(@json.ToJson::to_json(safe_entry))
  }
  encode_json(Json::array(arr))
}

///|
/// Renders this provenance ledger through any `ExplainSink`.
pub fn Provenance::explain(
  self : Provenance,
  sink : &ExplainSink,
  schema? : KnobSchema,
) -> String {
  sink.explain_provenance(self, schema)
}

///|
/// Convenience tabular audit output masking sensitive keys.
pub fn Provenance::to_table(self : Provenance, schema? : KnobSchema) -> String {
  let sink = TableExplain::{ }
  self.explain(sink, schema?)
}

///|
/// Picks one setting like `Merge::pick` while recording its winning and
/// overridden origins into `prov`.
pub fn[V : Eq + Debug] Merge::pick_traced(
  self : Merge,
  prov : Provenance,
  name : String,
  base : V,
  base_origin : Origin,
  given : V?,
  given_origin : Origin,
  sensitive~ : Bool = false,
) -> V {
  match given {
    None => {
      prov.record(
        name,
        base_origin,
        Debug::to_repr(base).to_string(),
        sensitive~,
      )
      base
    }
    Some(value) if value == base => {
      prov.record(
        name,
        base_origin,
        Debug::to_repr(base).to_string(),
        sensitive~,
      )
      base
    }
    Some(value) => {
      self.names.push(name)
      match self.wins {
        Extra => {
          prov.record(
            name,
            given_origin,
            Debug::to_repr(value).to_string(),
            overridden=[base_origin],
            clashed=true,
            sensitive~,
          )
          value
        }
        Base => {
          prov.record(
            name,
            base_origin,
            Debug::to_repr(base).to_string(),
            overridden=[given_origin],
            clashed=true,
            sensitive~,
          )
          base
        }
      }
    }
  }
}
