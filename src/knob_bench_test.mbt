// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "bench Merge::pick" (b : @bench.T) {
  b.bench(fn() {
    let m = @moonknob.Merge::new(Extra)
    let v = m.pick("timeout", 30, Some(10))
    b.keep(v)
  })
}

///|
test "bench Merge::union" (b : @bench.T) {
  let base : Map[String, Int32] = { "a": 1, "b": 2, "c": 3, "d": 4 }
  let extra : Map[String, Int32] = { "c": 30, "e": 5 }
  b.bench(fn() {
    let m = @moonknob.Merge::new(Extra)
    b.keep(m.union(base, extra))
  })
}
