import fixtures/tokens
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
import lusx/s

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
