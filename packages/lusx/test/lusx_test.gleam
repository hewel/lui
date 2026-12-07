import fixtures/tokens
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit
import gleeunit/should
import lui
import lui/html
import lui/html/server
import lui/part
import lusx
import lusx/c
import lusx/internal/catalog
import lusx/s
import lusx/var

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn shorthand_expands_and_longhand_overrides_only_target_slot_test() {
  let base = lusx.style([s.p(6)])
  let override = lusx.style([s.pt(0)])
  let expected_pt0 = lusx.slot_class([override], "pt")

  // Base has 4 distinct longhand padding slots
  lusx.active_slot_count([base]) |> should.equal(4)
  let base_pr = lusx.slot_class([base], "pr")
  let base_pb = lusx.slot_class([base], "pb")
  let base_pl = lusx.slot_class([base], "pl")
  let base_pt = lusx.slot_class([base], "pt")

  // Overriding pt(0) changes ONLY pt, preserving pr/pb/pl
  let merged = [base, override]
  lusx.active_slot_count(merged) |> should.equal(4)
  lusx.slot_class(merged, "pt") |> should.equal(expected_pt0)
  { lusx.slot_class(merged, "pt") != base_pt } |> should.be_true
  lusx.slot_class(merged, "pr") |> should.equal(base_pr)
  lusx.slot_class(merged, "pb") |> should.equal(base_pb)
  lusx.slot_class(merged, "pl") |> should.equal(base_pl)
}

pub fn negative_margin_and_px_longhand_override_test() {
  let base = lusx.style([s.m(4), s.px(6)])
  let override = lusx.style([s.mt(-4), s.pl(2)])

  lusx.active_slot_count([base, override]) |> should.equal(6)
  lusx.slot_class([base, override], "mt")
  |> should.equal(lusx.slot_class([lusx.style([s.mt(-4)])], "mt"))
  lusx.slot_class([base, override], "mr")
  |> should.equal(lusx.slot_class([base], "mr"))
  lusx.slot_class([base, override], "pl")
  |> should.equal(lusx.slot_class([lusx.style([s.pl(2)])], "pl"))
  lusx.slot_class([base, override], "pr")
  |> should.equal(lusx.slot_class([base], "pr"))
}

pub fn composite_typography_and_radius_longhand_override_test() {
  let base = lusx.style([s.text_sm, s.rounded_lg])
  let override = lusx.style([s.leading_tight, s.rounded_tl_px(0)])

  lusx.slot_class([base, override], "font_size")
  |> should.equal(lusx.slot_class([base], "font_size"))
  lusx.slot_class([base, override], "line_height")
  |> should.equal(lusx.slot_class([override], "line_height"))
  lusx.slot_class([base, override], "rtl")
  |> should.equal(lusx.slot_class([override], "rtl"))
  lusx.slot_class([base, override], "rtr")
  |> should.equal(lusx.slot_class([base], "rtr"))
}

pub fn unset_tombstone_removes_slot_and_propagates_through_merge_test() {
  let base = lusx.style([s.p(6), s.bg(c.zinc_900)])
  // Wrap unset_pt inside a merged reusable override to verify tombstone propagation
  let override =
    lusx.merge([lusx.style([s.bg(c.blue_600)]), lusx.style([s.unset_pt])])

  let resolved = [base, override]
  // pt was removed: pr, pb, pl, bg remain (4 slots instead of 5)
  lusx.active_slot_count(resolved) |> should.equal(4)
  lusx.slot_class(resolved, "pt") |> should.equal("")
  lusx.slot_class(resolved, "pr")
  |> should.equal(lusx.slot_class([base], "pr"))
  lusx.slot_class(resolved, "bg")
  |> should.equal(lusx.slot_class([lusx.style([s.bg(c.blue_600)])], "bg"))
}

pub fn when_opt_and_empty_helpers_test() {
  let base = lusx.style([s.flex])
  let accent = lusx.style([s.bg(c.blue_600)])

  lusx.active_slot_count([
    base,
    lusx.empty,
    lusx.when(False, accent),
    lusx.opt(None),
  ])
  |> should.equal(1)

  lusx.active_slot_count([
    base,
    lusx.when(True, accent),
    lusx.opt(Some(lusx.style([s.p(2)]))),
  ])
  |> should.equal(6)
}

pub fn conditions_occupy_distinct_slots_and_override_independently_test() {
  let base =
    lusx.style([
      s.bg(c.zinc_900),
      s.hover([s.bg(c.zinc_800)]),
      s.md([s.hover([s.bg(c.zinc_700)])]),
    ])
  let override = lusx.style([s.hover([s.bg(c.blue_600)])])

  lusx.active_slot_count([base, override]) |> should.equal(3)
  lusx.slot_class([base, override], "bg")
  |> should.equal(lusx.slot_class([base], "bg"))
  lusx.slot_class([base, override], "hover|bg")
  |> should.equal(lusx.slot_class([override], "hover|bg"))
  lusx.slot_class([base, override], "md>hover|bg")
  |> should.equal(lusx.slot_class([base], "md>hover|bg"))
}

pub fn deterministic_class_names_and_theme_tokens_test() {
  let s1 = lusx.style([s.bg(c.var(tokens.surface)), s.p(4)])
  let s2 = lusx.style([s.bg(c.var(tokens.surface)), s.p(4)])

  lusx.to_class_string([s1]) |> should.equal(lusx.to_class_string([s2]))
  { lusx.slot_class([s1], "bg") != "" } |> should.be_true
}

pub fn lui_node_and_part_integration_test() {
  let trigger_style = lusx.style([s.flex, s.px(4)])
  let override = lusx.style([s.pl(0)])

  let headless =
    lui.new_headless(
      name: "StyledHeadless",
      init: fn(_props: Nil) { lui.stay(Nil) },
      update: fn(m, _msg: Nil, _props: Nil) { lui.stay(m) },
      parts: fn(p, _m, _props) {
        part.new()
        |> part.role("button")
        |> lusx.part([trigger_style, override])
        |> part.bind(p)
      },
    )

  let app =
    lui.simple(
      name: "App",
      init: fn() { lui.stay(Nil) },
      update: fn(m, _msg: Nil) { lui.stay(m) },
      view: fn(_ctx, _m) {
        html.div([
          lui.headless_child_plain(headless, "btn", Nil, fn(trigger_part) {
            html.button([html.text("Click")])
            |> html.with_part(trigger_part)
          }),
          html.span([html.text("Inline")])
            |> lusx.inline([s.text_sm, s.color(c.white)]),
        ])
        |> lusx.apply([lusx.style([s.p(6)]), lusx.style([s.pt(0)])])
      },
    )

  let out = server.render_to_html(app, Nil).html
  let expected_pl0 = lusx.slot_class([override], "pl")
  let expected_pt0 = lusx.slot_class([lusx.style([s.pt(0)])], "pt")
  let expected_pt6 = lusx.slot_class([lusx.style([s.p(6)])], "pt")

  string.contains(out, expected_pl0) |> should.be_true
  string.contains(out, expected_pt0) |> should.be_true
  // Overridden pt(6) class MUST NOT be emitted into HTML!
  string.contains(out, expected_pt6) |> should.be_false
  string.contains(out, "role=\"button\"") |> should.be_true
}

pub fn canonical_float_parity_test() {
  let neg_zero = -0.0
  let v = var.len_var("test-len")

  // Percent formatting: 0.0, -0.0, 50.0, 1.0e-7
  lusx.slot_class([lusx.style([s.w_pct(0.0)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0%")])], "w"))
  lusx.slot_class([lusx.style([s.w_pct(neg_zero)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0%")])], "w"))
  lusx.slot_class([lusx.style([s.w_pct(50.0)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("50%")])], "w"))
  lusx.slot_class([lusx.style([s.w_pct(1.0e-7)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("1e-7%")])], "w"))

  // Rem formatting: 0.0, -0.0, 2.0, 1.0e-7
  lusx.slot_class([lusx.style([s.w_rem(0.0)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0")])], "w"))
  lusx.slot_class([lusx.style([s.w_rem(neg_zero)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0")])], "w"))
  lusx.slot_class([lusx.style([s.w_rem(2.0)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("2rem")])], "w"))
  lusx.slot_class([lusx.style([s.w_rem(1.0e-7)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("1e-7rem")])], "w"))

  // Fraction formatting: 1/2 -> 50%, nonpositive denominator -> 0%
  lusx.slot_class([lusx.style([s.w_frac(1, 2)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("50%")])], "w"))
  lusx.slot_class([lusx.style([s.w_frac(1, 0)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0%")])], "w"))
  lusx.slot_class([lusx.style([s.w_frac(1, -2)])], "w")
  |> should.equal(lusx.slot_class([lusx.style([s.w_raw("0%")])], "w"))

  // LenVar setter rem formatting: 0.0, -0.0, 2.0, 1.0e-7
  lusx.slot_class([lusx.style([s.set_len_rem(v, 0.0)])], "var:--test-len")
  |> should.equal(lusx.slot_class(
    [lusx.style([s.set_len_raw(v, "0")])],
    "var:--test-len",
  ))
  lusx.slot_class([lusx.style([s.set_len_rem(v, neg_zero)])], "var:--test-len")
  |> should.equal(lusx.slot_class(
    [lusx.style([s.set_len_raw(v, "0")])],
    "var:--test-len",
  ))
  lusx.slot_class([lusx.style([s.set_len_rem(v, 2.0)])], "var:--test-len")
  |> should.equal(lusx.slot_class(
    [lusx.style([s.set_len_raw(v, "2rem")])],
    "var:--test-len",
  ))
  lusx.slot_class([lusx.style([s.set_len_rem(v, 1.0e-7)])], "var:--test-len")
  |> should.equal(lusx.slot_class(
    [lusx.style([s.set_len_raw(v, "1e-7rem")])],
    "var:--test-len",
  ))

  // OKLCH canonical float formatting
  c.to_css(c.oklch(0.7, 0.0, 250.0))
  |> should.equal("oklch(0.7 0 250)")
  c.to_css(c.oklch(0.7, neg_zero, 250.0))
  |> should.equal("oklch(0.7 0 250)")
  c.to_css(c.oklch(1.0e-7, 0.0, 0.0))
  |> should.equal("oklch(1e-7 0 0)")
}

pub fn border_w_zero_vs_nonzero_test() {
  let zero = lusx.style([s.border_w(0)])
  let two = lusx.style([s.border_w(2)])
  let base_border = lusx.style([s.border])

  // border_w(0) sets 4 widths without touching border_style
  lusx.active_slot_count([zero]) |> should.equal(4)
  lusx.slot_class([zero], "border_style") |> should.equal("")

  // border_w(2) sets 4 widths + border-style: solid
  lusx.active_slot_count([two]) |> should.equal(5)
  lusx.slot_class([two], "border_style")
  |> should.equal(lusx.slot_class([base_border], "border_style"))

  // border_w(0) after s.border leaves prior border-style intact while overriding widths
  let overridden = [base_border, zero]
  lusx.active_slot_count(overridden) |> should.equal(5)
  lusx.slot_class(overridden, "border_style")
  |> should.equal(lusx.slot_class([base_border], "border_style"))
  lusx.slot_class(overridden, "btw")
  |> should.equal(lusx.slot_class([zero], "btw"))
  {
    lusx.slot_class(overridden, "btw") != lusx.slot_class([base_border], "btw")
  }
  |> should.be_true
}

pub fn catalog_ssot_and_exclusions_test() {
  catalog.catalog_version |> should.equal(1)

  let slots = catalog.slot_order()
  list.length(slots) |> should.equal(68)
  catalog.slot_index("display") |> should.equal(Some(1))
  catalog.slot_index("flex") |> should.equal(Some(5))
  catalog.slot_index("pt") |> should.equal(Some(23))
  catalog.slot_index("content") |> should.equal(Some(68))
  catalog.slot_index("nonexistent_slot") |> should.equal(None)

  catalog.is_shorthand("flex") |> should.be_true
  catalog.is_shorthand("overflow") |> should.be_true
  catalog.is_shorthand("pt") |> should.be_false
  catalog.is_shorthand("display") |> should.be_false

  // Dynamic exclusions from spec/lusx-catalog.json
  catalog.lookup_dynamic_exclusion("border_w")
  |> should.equal(Some("conditional_border_style_depends_on_zero_check"))
  catalog.lookup_dynamic_exclusion("w_var")
  |> should.equal(Some("len_var_token_must_be_static_const"))
  catalog.lookup_dynamic_exclusion("h_var")
  |> should.equal(Some("len_var_token_must_be_static_const"))
  catalog.lookup_dynamic_exclusion("rounded_var")
  |> should.equal(Some("len_var_token_must_be_static_const"))
  catalog.lookup_dynamic_exclusion("p") |> should.equal(None)

  let assert Some(bw_spec) = catalog.lookup_param_util("border_w")
  bw_spec.dynamic_supported |> should.be_false
  bw_spec.exclusion_reason
  |> should.equal(Some("conditional_border_style_depends_on_zero_check"))

  let assert Some(p_spec) = catalog.lookup_param_util("p")
  p_spec.dynamic_supported |> should.be_true
  p_spec.exclusion_reason |> should.equal(None)

  // Static lookups
  catalog.lookup_static("flex")
  |> should.equal(Some([catalog.AtomSpec("display", "display", "flex")]))
  catalog.lookup_static("text_sm")
  |> should.equal(
    Some([
      catalog.AtomSpec("font_size", "font-size", "0.875rem"),
      catalog.AtomSpec("line_height", "line-height", "calc(1.25 / 0.875)"),
    ]),
  )
  catalog.lookup_static("rounded_sm")
  |> should.equal(
    Some([
      catalog.AtomSpec("rtl", "border-top-left-radius", "0.25rem"),
      catalog.AtomSpec("rtr", "border-top-right-radius", "0.25rem"),
      catalog.AtomSpec("rbr", "border-bottom-right-radius", "0.25rem"),
      catalog.AtomSpec("rbl", "border-bottom-left-radius", "0.25rem"),
    ]),
  )
  catalog.lookup_static("unknown_const") |> should.equal(None)

  // Condition lookups
  let assert Some(hover_spec) = catalog.lookup_condition("hover")
  hover_spec.selector |> should.equal(":hover")
  hover_spec.tier |> should.equal(304)

  let assert Some(md_spec) = catalog.lookup_condition("md")
  md_spec.query |> should.equal("(min-width: 48rem)")
  md_spec.tier |> should.equal(520)

  let assert Some(aria_exp) = catalog.lookup_condition("aria_expanded")
  aria_exp.kind |> should.equal("aria")
  aria_exp.preset |> should.equal(Some(#("expanded", "true")))
  catalog.lookup_condition("unknown_cond") |> should.equal(None)

  // Unset lookups
  catalog.lookup_unset("unset_p")
  |> should.equal(Some(["pt", "pr", "pb", "pl"]))
  catalog.lookup_unset("unset_border")
  |> should.equal(Some(["btw", "brw", "bbw", "blw", "border_style"]))
  catalog.lookup_unset("unknown_unset") |> should.equal(None)
}

pub fn frozen_v4_golden_hash_vectors_test() {
  // Tailwind v4 preset class hashes + invariant UTF-16 hashes
  // (V1 golden hash vectors live in `lusx_core_test.golden_utf16_hash_vectors_test`).
  lusx.slot_class([lusx.style([s.flex])], "display")
  |> should.equal("xyqma3hy")
  lusx.slot_class(
    [lusx.style([s.md([s.hover([s.bg(c.zinc_700)])])])],
    "md>hover|bg",
  )
  |> should.equal("xxgzrjyr")
  lusx.slot_class([lusx.style([s.text_sm])], "line_height")
  |> should.equal("xiv4sf0o")
  lusx.slot_class([lusx.style([s.dark([s.bg(c.zinc_950)])])], "dark|bg")
  |> should.equal("xub595ux")
  lusx.slot_class([lusx.style([s.before([s.content("★")])])], "before|content")
  |> should.equal("xd6zme72")
  lusx.slot_class([lusx.style([s.content("日本語")])], "content")
  |> should.equal("xksmr3kf")
  lusx.slot_class([lusx.style([s.content("🚀")])], "content")
  |> should.equal("xiylf73b")
  // Escaped data attribute golden vector: [Data("label", "a\"b\\c")] + content: "\"x\""
  lusx.slot_class(
    [lusx.style([s.data("label", "a\"b\\c", [s.content("x")])])],
    "data:label=a\"b\\c|content",
  )
  |> should.equal("xjfdza83")
}

pub fn uncompiled_color_alpha_and_frac_parity_test() {
  let dyn_like = lusx.style([s.bg(c.alpha(c.blue_600, 85)), s.w_frac(1, 2)])
  let raw_equiv =
    lusx.style([
      s.bg(c.hex(
        "color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
      )),
      s.w_raw("50%"),
    ])

  lusx.slot_class([dyn_like], "bg")
  |> should.equal("xde5agpe")
  lusx.slot_class([dyn_like], "bg")
  |> should.equal(lusx.slot_class([raw_equiv], "bg"))
  lusx.slot_class([dyn_like], "w")
  |> should.equal(lusx.slot_class([raw_equiv], "w"))
}
