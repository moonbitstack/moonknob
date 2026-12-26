// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
struct PoolCfg {
  min_conns : Int32
  max_conns : Int32
}

///|
impl @moonknob.Mergeable for PoolCfg with fn merge_into(
  self,
  extra,
  merge,
  prefix,
) {
  {
    min_conns: merge.pick(
      @moonknob.Merge::scoped_name(prefix, "min_conns"),
      self.min_conns,
      Some(extra.min_conns),
    ),
    max_conns: merge.pick(
      @moonknob.Merge::scoped_name(prefix, "max_conns"),
      self.max_conns,
      Some(extra.max_conns),
    ),
  }
}

///|
#derive(Eq, Debug)
struct SrvCfg {
  pool : PoolCfg
  timeout : Int32
}

///|
impl @moonknob.Mergeable for SrvCfg with fn merge_into(
  self,
  extra,
  merge,
  prefix,
) {
  {
    pool: merge.combine(
      self.pool,
      extra.pool,
      prefix=@moonknob.Merge::scoped_name(prefix, "pool"),
    ),
    timeout: merge.pick(
      @moonknob.Merge::scoped_name(prefix, "timeout"),
      self.timeout,
      Some(extra.timeout),
    ),
  }
}

///|
test "KB11 Priority Force dominates Normal and Force vs Force clashes" {
  let m1 = @moonknob.Merge::new(Extra)
  let locked = @moonknob.Weighted::mk_force(true, origin=Env("SEC_TLS"))
  let caller = @moonknob.Weighted::mk_normal(false, origin=Profile("dev"))
  let res = m1.pick_ranked("tls", locked, Some(caller))
  assert_eq(res.value, true)
  assert_eq(res.priority, Force)
  assert_eq(m1.names().length(), 0)

  let m2 = @moonknob.Merge::new(Extra)
  let f2 = @moonknob.Weighted::mk_force(false, origin=Custom("policy2"))
  let res2 = m2.pick_ranked("tls", locked, Some(f2))
  assert_eq(res2.value, false)
  assert_eq(m2.names().to_owned(), ["tls"])

  assert_eq(@moonknob.Priority::Force.stronger_than(Normal), true)
  assert_eq(@moonknob.Priority::Override.stronger_than(Default), true)
}

///|
test "KB12 KB13 KB14 Mergeable nested combine, Chain cascade, and Guard fault origins" {
  let m = @moonknob.Merge::new(Extra)
  let base : SrvCfg = { pool: { min_conns: 2, max_conns: 50, }, timeout: 30, }
  let extra : SrvCfg = { pool: { min_conns: 4, max_conns: 50, }, timeout: 15, }
  let combined = m.combine(base, extra)
  assert_eq(combined, { pool: { min_conns: 4, max_conns: 50, }, timeout: 15, })
  assert_eq(m.names().to_owned(), ["pool.min_conns", "timeout"])

  let (final_cfg, prov) = @moonknob.Chain::of(base)
    .profile("staging", active=false, (c, mg, pr) => {
      let t = mg.pick_traced(
        pr,
        "timeout",
        c.timeout,
        Preset,
        Some(999),
        Profile("staging"),
      )
      { ..c, timeout: t, }
    })
    .layer(File(path="prod.toml", line=8, col=1), (c, mg, pr) => {
      let mn = mg.pick_traced(
        pr,
        "min_conns",
        c.pool.min_conns,
        Preset,
        Some(20),
        File(path="prod.toml", line=8, col=1),
      )
      { ..c, pool: { ..c.pool, min_conns: mn, }, }
    })
    .layer(Env("POOL_MAX"), (c, mg, pr) => {
      let mx = mg.pick_traced(
        pr,
        "max_conns",
        c.pool.max_conns,
        Preset,
        Some(10),
        Env("POOL_MAX"),
      )
      { ..c, pool: { ..c.pool, max_conns: mx, }, }
    })
    .settle()
  assert_eq(final_cfg.pool.min_conns, 20)
  assert_eq(final_cfg.pool.max_conns, 10)
  assert_eq(final_cfg.timeout, 30)

  let gm = @moonknob.Merge::new(Extra)
  let fault = gm.check(
    final_cfg.pool.min_conns <= final_cfg.pool.max_conns,
    keys=["min_conns", "max_conns"],
    reason="min_conns must not exceed max_conns",
    prov~,
  )
  match fault {
    Some(f) => {
      assert_eq(f.origins.length(), 2)
      let msg = Show::to_string(f)
      assert_eq(msg.contains("file:prod.toml:8:1"), true)
      assert_eq(msg.contains("env:POOL_MAX"), true)
    }
    None => abort("expected guard fault")
  }

  let raised = try {
    gm.ensure(false, keys=["min_conns", "max_conns"], reason="min > max", prov~)
    false
  } catch {
    @moonknob.InvalidKnobs(_) => true
  }
  assert_eq(raised, true)
}

///|
test "KB15 KnobSchema exports JSON Schema, Markdown table, and .env template safely" {
  let schema = @moonknob.KnobSchema::new([
    @moonknob.KnobMeta::new(
      "pool.max_conns",
      type_name="Int32",
      default_repr="16",
      doc="Maximum open connections",
      required=true,
    ),
    @moonknob.KnobMeta::new(
      "auth.secret",
      type_name="String",
      default_repr="top-secret-value",
      doc="Signing secret",
      sensitive=true,
    ),
    @moonknob.KnobMeta::new(
      "legacy_mode",
      type_name="Bool",
      default_repr="false",
      doc="Old toggle",
      deprecated="mode",
    ),
  ])
  let js = schema.to_json_schema(title="Server")
  assert_eq(js.contains("https://json-schema.org/draft/2020-12/schema"), true)
  assert_eq(js.contains("\"type\": \"integer\""), true)
  assert_eq(js.contains("\"deprecated\": true"), true)
  assert_eq(js.contains("top-secret-value"), false)
  assert_eq(js.contains("***"), true)

  let md = schema.to_markdown_table()
  assert_eq(
    md.contains("| :---: | :---: | :---: | :---: | :---: | :---: |"),
    true,
  )
  assert_eq(md.contains("top-secret-value"), false)
  assert_eq(md.contains("`***`"), true)

  let env = schema.to_env_template(prefix="APP")
  assert_eq(env.contains("APP_POOL_MAX_CONNS=16"), true)
  assert_eq(env.contains("APP_AUTH_SECRET=\n"), true)
  assert_eq(env.contains("top-secret-value"), false)
  assert_eq(env.contains("# DEPRECATED: use mode"), true)
}
