import fixtures/tokens
import lui
import lui/html
import lui/html/server
import lui/view
import lusx
import lusx/c
import lusx/s

pub fn inline_spread_style() -> lusx.Style {
  lusx.style([s.p(4), s.flex, ..[s.bg(c.blue_600), s.text_sm]])
}

pub fn split_chunk_b_html() -> String {
  let node: view.Node(Nil) =
    html.div([html.text("chunk-b")])
    |> lusx.inline([s.bg(tokens.brand), s.p(2)])
  let comp =
    server.render_to_html(
      lui.simple(
        name: "SplitB",
        init: fn() { lui.stay(Nil) },
        update: fn(m, _msg: Nil) { lui.stay(m) },
        view: fn(_ctx, _m) { node },
      ),
      Nil,
    )
  comp.html
}
