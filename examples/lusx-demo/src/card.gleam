import gleam/option.{type Option}
import lui.{type Node}
import lui/html
import lusx
import lusx/c
import lusx/s
import tokens

fn base_card() -> lusx.Style {
  lusx.style([
    s.flex,
    s.flex_col,
    s.gap(3),
    s.p(6),
    s.rounded_var(tokens.radius_card),
    s.bg(c.var(tokens.bg_card)),
    s.color(c.var(tokens.fg_primary)),
    s.border,
    s.border_color(c.var(tokens.border_subtle)),
    s.shadow_sm,
    s.transition_colors,
  ])
}

/// Reusable card accepting a caller `Option(lusx.Style)` override.
/// Thanks to StyleX longhand expansion, passing `lusx.style([s.pt(0)])` overrides
/// only `padding-top` while preserving `pr`, `pb`, and `pl`.
pub fn view(
  title: String,
  subtitle: String,
  override: Option(lusx.Style),
  body: List(Node(msg)),
) -> Node(msg) {
  html.section([
    html.div([
      html.h2([html.text(title)])
        |> lusx.inline([s.m(0), s.text_lg, s.font_semibold, s.tracking_tight]),
      html.p([html.text(subtitle)])
        |> lusx.inline([
          s.m(0),
          s.text_sm,
          s.color(c.var(tokens.fg_muted)),
        ]),
    ])
      |> lusx.inline([s.flex, s.flex_col, s.gap(1)]),
    ..body
  ])
  |> lusx.apply([base_card(), lusx.opt(override)])
}
