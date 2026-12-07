import fixtures/tokens
import gleam/option.{type Option}
import lui
import lui/html
import lui/html/server
import lui/part
import lui/view
import lusx
import lusx/c
import lusx/s

pub fn card_style() -> lusx.Style {
  lusx.style([
    s.set_color(tokens.surface, c.zinc_900),
    s.flex,
    s.flex_col,
    s.gap(4),
    s.p(6),
    s.rounded_var(tokens.radius_card),
    s.bg(c.var(tokens.surface)),
    s.color(tokens.brand),
    s.border,
    s.border_color(c.zinc_800),
    // Deliberately declare out of priority order to test deterministic CSS sorting
    s.lg([s.p(10)]),
    s.sm([s.p(4)]),
    s.md([s.p(8), s.hover([s.bg(c.zinc_700)])]),
    s.disabled([s.opacity(40)]),
    s.active([s.bg(c.zinc_600)]),
    s.focus_visible([s.border_color(c.blue_500)]),
    s.focus([s.border_color(c.blue_400)]),
    s.hover([s.bg(c.zinc_800)]),
    s.before([s.content("*")]),
    s.data("state", "open", [s.border_color(c.emerald_500)]),
    s.aria_expanded([s.shadow_md]),
    s.dark([s.bg(c.zinc_950)]),
  ])
}

pub fn compact_override() -> lusx.Style {
  lusx.style([s.pt(0), s.unset_pb])
}

pub fn progress_style(percent: Float, accent: c.Color, pad: Int) -> lusx.Style {
  lusx.style([
    s.h(2),
    s.rounded_full,
    s.w_pct(percent),
    s.px(pad),
    s.bg(accent),
    s.hover([s.bg(c.alpha(accent, 85))]),
  ])
}

pub fn render_progress_html(
  percent: Float,
  accent: c.Color,
  pad: Int,
  override: Option(lusx.Style),
) -> String {
  let comp =
    lui.simple(
      name: "ProgressFixture",
      init: fn() { lui.stay(Nil) },
      update: fn(m, _msg: Nil) { lui.stay(m) },
      view: fn(_ctx, _m) {
        html.div([
          html.span([html.text("inline-btn")])
          |> lusx.inline([s.px(4), s.py(2), s.rounded_md, s.bg(c.blue_600)]),
        ])
        |> lusx.apply([
          progress_style(percent, accent, pad),
          lusx.opt(override),
        ])
      },
    )
  server.render_to_html(comp, Nil).html
}

pub fn make_full_override() -> lusx.Style {
  lusx.style([s.w_full, s.pl(0)])
}

pub fn make_unset_override() -> lusx.Style {
  lusx.style([s.unset_w])
}

pub fn render_dynamic_inline_html(width_px: Int, pad: Int) -> String {
  let comp =
    lui.simple(
      name: "DynInlineFixture",
      init: fn() { lui.stay(Nil) },
      update: fn(m, _msg: Nil) { lui.stay(m) },
      view: fn(_ctx, _m) {
        html.div([html.text("dyn")])
        |> lusx.inline([s.flex, s.w_px(width_px), s.px(pad)])
      },
    )
  server.render_to_html(comp, Nil).html
}

pub fn render_card_html(override: Option(lusx.Style)) -> String {
  let comp =
    lui.simple(
      name: "CardFixture",
      init: fn() { lui.stay(Nil) },
      update: fn(m, _msg: Nil) { lui.stay(m) },
      view: fn(_ctx, _m) {
        html.div([html.text("card")])
        |> lusx.apply([card_style(), lusx.opt(override)])
      },
    )
  server.render_to_html(comp, Nil).html
}

pub fn static_part_builder() -> part.PartBuilder(Nil) {
  part.new()
  |> part.role("button")
  |> lusx.part_inline([s.flex, s.items_center, s.px(4)])
}

pub fn static_inline_only_node() -> view.Node(Nil) {
  html.button([html.text("OnlyInline")])
  |> lusx.inline([s.flex, s.px(4), s.py(2), s.rounded_md])
}
