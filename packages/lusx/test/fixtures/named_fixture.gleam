import fixtures/tokens
import lui/html
import lui/view
import lusx.{inline, style}
import lusx/c.{blue_600, white}
import lusx/s.{bg, color, flex, hover, p, px, set_color}

pub fn named_import_style(accent: c.Color) -> lusx.Style {
  style([
    flex,
    p(4),
    color(white),
    bg(blue_600),
    hover([bg(accent)]),
    set_color(tokens.surface, accent),
  ])
}

pub fn nested_direct_inline() -> view.Node(Nil) {
  inline(
    html.div([
      inline(html.span([html.text("nested")]), [px(2), color(white)]),
    ]),
    [flex, p(4)],
  )
}
