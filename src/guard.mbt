// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Cross-knob post-merge invariant violation paired with each involved key's winning origin.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct KnobFault {
  keys : Array[String]
  reason : String
  origins : Array[(String, Origin)]
}

///|
/// Error raised when a post-merge configuration invariant fails.
#derive(Eq, Debug)
pub(all) suberror KnobGuardError {
  InvalidKnobs(KnobFault)
}

///|
pub impl Show for KnobFault with fn output(self, logger) {
  logger.write_string("knob guard failed (")
  logger.write_string(self.keys.join(", "))
  logger.write_string("): ")
  logger.write_string(self.reason)
  if !self.origins.is_empty() {
    logger.write_string(" [")
    for i = 0; i < self.origins.length(); i = i + 1 {
      if i > 0 {
        logger.write_string(", ")
      }
      let (k, o) = self.origins[i]
      logger.write_string("\{k}=\{o.label()}")
    }
    logger.write_string("]")
  }
}

///|
pub impl Show for KnobGuardError with fn output(self, logger) {
  match self {
    InvalidKnobs(fault) => Show::output(fault, logger)
  }
}

///|
/// Evaluates a post-merge cross-knob invariant, returning `None` when satisfied
/// or a `KnobFault` populated with each involved key's winning origin from `prov`.
pub fn Merge::check(
  self : Merge,
  ok : Bool,
  keys~ : Array[String],
  reason~ : String,
  prov? : Provenance,
) -> KnobFault? {
  ignore(self)
  if ok {
    return None
  }
  let origins : Array[(String, Origin)] = []
  match prov {
    Some(p) =>
      for k in keys {
        match p.get(k) {
          Some(trace) => origins.push((k, trace.winner))
          None => ()
        }
      }
    None => ()
  }
  Some({ keys: keys.copy(), reason, origins, })
}

///|
/// Raises `KnobGuardError::InvalidKnobs` if `ok` is `false`.
pub fn Merge::ensure(
  self : Merge,
  ok : Bool,
  keys~ : Array[String],
  reason~ : String,
  prov? : Provenance,
) -> Unit raise KnobGuardError {
  match self.check(ok, keys~, reason~, prov?) {
    None => ()
    Some(fault) => raise InvalidKnobs(fault)
  }
}
