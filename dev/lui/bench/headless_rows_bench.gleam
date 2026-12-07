@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/component.{type Component, type HeadlessComponent}
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host.{type DomNode}
@target(javascript)
import lui/html/hydrate
@target(javascript)
import lui/html/server.{type SsrResult}
@target(javascript)
import lui/part
@target(javascript)
import lui/renderer.{type MountedRoot}
@target(javascript)
import lui/step.{type ReadKey, type SharedKey, type Step}
@target(javascript)
import lui/view.{type Node, type Part}

// =============================================================================
// Domain Types & Shared Channel
// =============================================================================

@target(javascript)
pub type Row {
  Row(id: String, label: String, done: Bool)
}

@target(javascript)
pub type AppMessage {
  Toggle(id: String)
  Reverse
}

@target(javascript)
pub type Flip {
  Flip
}

@target(javascript)
pub type DisclosureParts {
  DisclosureParts(open: Bool, trigger: Part, panel: Part)
}

@target(javascript)
pub type ProviderModel {
  ProviderModel(open: Option(String), touches: Int)
}

@target(javascript)
pub type ProviderMessage {
  Touch
  Open(id: String)
}

@target(javascript)
pub fn provider_key() -> SharedKey(Option(String), ProviderMessage) {
  step.shared_key("provider")
}

// =============================================================================
// Shared App Logic
// =============================================================================

@target(javascript)
fn build_rows(index: Int, acc: List(Row)) -> List(Row) {
  case index < 0 {
    True -> acc
    False -> {
      let suffix = int.to_string(index)
      build_rows(index - 1, [
        Row(id: "r" <> suffix, label: "Row " <> suffix, done: False),
        ..acc
      ])
    }
  }
}

@target(javascript)
fn init_app(count: Int) -> Step(List(Row), AppMessage, Nil) {
  step.stay(build_rows(count - 1, []))
}

@target(javascript)
fn update_app(
  rows: List(Row),
  message: AppMessage,
  _count: Int,
) -> Step(List(Row), AppMessage, Nil) {
  case message {
    Toggle(id) ->
      step.stay(
        list.map(rows, fn(row) {
          case row.id == id {
            True -> Row(..row, done: !row.done)
            False -> row
          }
        }),
      )
    Reverse -> step.stay(list.reverse(rows))
  }
}

@target(javascript)
fn done_label(done: Bool) -> String {
  case done {
    True -> "done"
    False -> "todo"
  }
}

// =============================================================================
// Building-Block Components (NormalRow, Disclosure, WrappedRow, Provider, Poker,
// Body, ReaderRow)
// =============================================================================

@target(javascript)
/// Normal child per row: owns its markup and open state, skips on equal props.
fn make_normal_row() -> Component(Row, Bool, Flip, Nil) {
  component.new(
    name: "Row",
    init: fn(_row) { step.stay(False) },
    update: fn(open, _message, _row) { step.stay(!open) },
    view: fn(ctx, open, row: Row) {
      let panel_id = view.id(ctx, "panel")
      html.li([
        html.button([html.text(row.label)])
          |> html.aria_expanded(open)
          |> html.aria_controls(panel_id)
          |> html.on_click(Flip),
        html.span([html.text(done_label(row.done))]),
        html.div([html.text("details")])
          |> html.id(panel_id)
          |> html.hidden(!open),
      ])
      |> html.class("row")
      |> html.bool_attr("data-done", row.done)
    },
  )
}

@target(javascript)
/// Headless disclosure: owns only the open state and emits trigger/panel parts
/// via the fluent `lui/part` builder.
fn make_disclosure() -> HeadlessComponent(Nil, Bool, Flip, Nil, DisclosureParts) {
  component.new_headless(
    name: "Disclosure",
    init: fn(_props) { step.stay(False) },
    update: fn(open, _message, _props) { step.stay(!open) },
    parts: fn(p, open, _props) {
      let panel_id = component.part_id(p, "panel")
      let trigger =
        part.new()
        |> part.aria_expanded(open)
        |> part.aria_controls(panel_id)
        |> part.on_click(Flip)
        |> part.bind(p)
      let panel =
        part.new()
        |> part.id(panel_id)
        |> part.hidden(!open)
        |> part.bind(p)
      DisclosureParts(open: open, trigger: trigger, panel: panel)
    },
  )
}

@target(javascript)
fn render_headless_row(
  disclosure_comp: HeadlessComponent(Nil, Bool, Flip, Nil, DisclosureParts),
  row: Row,
) -> Node(parent_msg) {
  use disclosure <- component.headless_child_plain(disclosure_comp, row.id, Nil)
  html.li([
    html.button([html.text(row.label)])
      |> html.with_part(disclosure.trigger),
    html.span([html.text(done_label(row.done))]),
    html.div([html.text("details")])
      |> html.with_part(disclosure.panel),
  ])
  |> html.class("row")
  |> html.bool_attr("data-done", row.done)
}

@target(javascript)
/// Normal row component wrapping a headless Disclosure so props skip happens
/// above the headless view closure.
fn make_wrapped_row(
  disclosure_comp: HeadlessComponent(Nil, Bool, Flip, Nil, DisclosureParts),
) -> Component(Row, Nil, Nil, Nil) {
  component.new(
    name: "Row",
    init: fn(_row) { step.stay(Nil) },
    update: fn(model, _message, _row) { step.stay(model) },
    view: fn(_ctx, _model, row: Row) {
      use disclosure <- component.headless_child_plain(
        disclosure_comp,
        "d",
        Nil,
      )
      html.li([
        html.button([html.text(row.label)])
          |> html.with_part(disclosure.trigger),
        html.span([html.text(done_label(row.done))]),
        html.div([html.text("details")])
          |> html.with_part(disclosure.panel),
      ])
      |> html.class("row")
      |> html.bool_attr("data-done", row.done)
    },
  )
}

@target(javascript)
/// Headless shared-state owner: `Touch` mutates model without changing the
/// shared `open` value; `Open` toggles `open` (which is shared with readers).
fn make_provider(
  key: SharedKey(Option(String), ProviderMessage),
) -> HeadlessComponent(Nil, ProviderModel, ProviderMessage, Nil, ProviderModel) {
  component.logic(
    name: "Provider",
    init: fn(_props) { step.stay(ProviderModel(open: None, touches: 0)) },
    update: fn(_ctx, model, message) {
      case message {
        Touch -> step.stay(ProviderModel(..model, touches: model.touches + 1))
        Open(id) ->
          step.stay(
            ProviderModel(..model, open: case model.open {
              Some(current) if current == id -> None
              _ -> Some(id)
            }),
          )
      }
    },
  )
  |> component.with_shares(key, fn(model, _props) { model.open }, fn(message) {
    message
  })
  |> component.with_parts(fn(_p, model, _props) { model })
}

@target(javascript)
/// Sends `Touch` / `Open("r0")` upward to `Provider` via `step.send`.
fn make_poker(
  key: SharedKey(Option(String), ProviderMessage),
) -> Component(Nil, Nil, ProviderMessage, Nil) {
  component.new(
    name: "Poker",
    init: fn(_props) { step.stay(Nil) },
    update: fn(model, message, _props) {
      step.stay(model)
      |> step.send(key, message)
    },
    view: fn(_ctx, _model, _props) {
      html.div([
        html.button([html.text("touch")])
          |> html.class("poke-touch")
          |> html.on_click(Touch),
        html.button([html.text("open")])
          |> html.class("poke-open")
          |> html.on_click(Open("r0")),
      ])
    },
  )
}

@target(javascript)
fn under_provider(
  provider_comp: HeadlessComponent(
    Nil,
    ProviderModel,
    ProviderMessage,
    Nil,
    ProviderModel,
  ),
  poker_comp: Component(Nil, Nil, ProviderMessage, Nil),
  render_rows: fn() -> Node(AppMessage),
) -> Node(AppMessage) {
  use provider <- component.headless_child_plain(provider_comp, "tips", Nil)
  html.div([
    html.span([html.text(int.to_string(provider.touches))])
      |> html.class("touches"),
    html.span([
      html.text(case provider.open {
        Some(id) -> id
        None -> "null"
      }),
    ])
      |> html.class("open"),
    component.child_plain(poker_comp, "poke", Nil),
    render_rows(),
  ])
}

@target(javascript)
/// Normal boundary component directly under Provider holding headless rows.
fn make_body(
  disclosure_comp: HeadlessComponent(Nil, Bool, Flip, Nil, DisclosureParts),
) -> Component(List(Row), Nil, Nil, Nil) {
  component.new(
    name: "Body",
    init: fn(_rows) { step.stay(Nil) },
    update: fn(model, _message, _rows) { step.stay(model) },
    view: fn(_ctx, _model, rows: List(Row)) {
      html.ul(
        list.map(rows, fn(row) { render_headless_row(disclosure_comp, row) }),
      )
    },
  )
}

@target(javascript)
/// Wrapped row that also subscribes to Provider's read-only shared `open` value.
fn make_reader_row(
  disclosure_comp: HeadlessComponent(Nil, Bool, Flip, Nil, DisclosureParts),
  read_key: ReadKey(Option(String)),
) -> Component(Row, Nil, Nil, Nil) {
  component.logic(
    name: "Row",
    init: fn(_row) { step.stay(Nil) },
    update: fn(_ctx, model, _message) { step.stay(model) },
  )
  |> component.with_read(read_key)
  |> component.with_view(fn(ctx, _model, row: Row) {
    let is_open = case view.read_or(ctx, read_key, None) {
      Some(open_id) -> open_id == row.id
      None -> False
    }
    use disclosure <- component.headless_child_plain(disclosure_comp, "d", Nil)
    html.li([
      html.button([html.text(row.label)])
        |> html.with_part(disclosure.trigger),
      html.span([html.text(done_label(row.done))]),
      html.div([html.text("details")])
        |> html.with_part(disclosure.panel),
    ])
    |> html.class("row")
    |> html.bool_attr("data-done", row.done)
    |> html.bool_attr("data-open", is_open)
  })
}

// =============================================================================
// All 8 Benchmark Variants
// =============================================================================

@target(javascript)
/// 1. `lui-plain`: rows as plain elements of the list's own view.
pub fn plain() -> Component(Int, List(Row), AppMessage, Nil) {
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(ctx, rows, _count) {
      html.ul(
        list.map(rows, fn(row) {
          let panel_id = view.id_keyed(ctx, "panel", row.id)
          html.li([
            html.button([html.text(row.label)])
              |> html.aria_expanded(False)
              |> html.aria_controls(panel_id)
              |> html.on_click(Toggle(row.id)),
            html.span([html.text(done_label(row.done))]),
            html.div([html.text("details")])
              |> html.id(panel_id)
              |> html.hidden(True),
          ])
          |> html.key(row.id)
          |> html.class("row")
          |> html.bool_attr("data-done", row.done)
        }),
      )
    },
  )
}

@target(javascript)
/// 2. `lui-normal`: one normal child component per row.
pub fn normal() -> Component(Int, List(Row), AppMessage, Nil) {
  let normal_row_comp = make_normal_row()
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      html.ul(
        list.map(rows, fn(row) {
          component.child_plain(normal_row_comp, row.id, row)
        }),
      )
    },
  )
}

@target(javascript)
/// 3. `lui-headless`: headless Disclosure per row directly in the list's view.
pub fn headless() -> Component(Int, List(Row), AppMessage, Nil) {
  let disclosure_comp = make_disclosure()
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      html.ul(
        list.map(rows, fn(row) { render_headless_row(disclosure_comp, row) }),
      )
    },
  )
}

@target(javascript)
/// 4. `lui-wrapped`: normal row component wrapping a headless Disclosure.
pub fn wrapped() -> Component(Int, List(Row), AppMessage, Nil) {
  let disclosure_comp = make_disclosure()
  let wrapped_row_comp = make_wrapped_row(disclosure_comp)
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      html.ul(
        list.map(rows, fn(row) {
          component.child_plain(wrapped_row_comp, row.id, row)
        }),
      )
    },
  )
}

@target(javascript)
/// 5. `lui-owner-headless`: headless rows directly inside Provider's closure.
pub fn owner_headless() -> Component(Int, List(Row), AppMessage, Nil) {
  let key = provider_key()
  let disclosure_comp = make_disclosure()
  let provider_comp = make_provider(key)
  let poker_comp = make_poker(key)
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      under_provider(provider_comp, poker_comp, fn() {
        html.ul(
          list.map(rows, fn(row) { render_headless_row(disclosure_comp, row) }),
        )
      })
    },
  )
}

@target(javascript)
/// 6. `lui-owner-wrapped`: wrapped rows inside Provider's closure.
pub fn owner_wrapped() -> Component(Int, List(Row), AppMessage, Nil) {
  let key = provider_key()
  let disclosure_comp = make_disclosure()
  let wrapped_row_comp = make_wrapped_row(disclosure_comp)
  let provider_comp = make_provider(key)
  let poker_comp = make_poker(key)
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      under_provider(provider_comp, poker_comp, fn() {
        html.ul(
          list.map(rows, fn(row) {
            component.child_plain(wrapped_row_comp, row.id, row)
          }),
        )
      })
    },
  )
}

@target(javascript)
/// 7. `lui-owner-boundary`: one normal Body component under Provider holding headless rows.
pub fn owner_boundary() -> Component(Int, List(Row), AppMessage, Nil) {
  let key = provider_key()
  let disclosure_comp = make_disclosure()
  let body_comp = make_body(disclosure_comp)
  let provider_comp = make_provider(key)
  let poker_comp = make_poker(key)
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      under_provider(provider_comp, poker_comp, fn() {
        component.child_plain(body_comp, "body", rows)
      })
    },
  )
}

@target(javascript)
/// 8. `lui-owner-readers`: wrapped rows that each read Provider's shared `open`.
pub fn owner_readers() -> Component(Int, List(Row), AppMessage, Nil) {
  let key = provider_key()
  let read_key = step.to_read_key(key)
  let disclosure_comp = make_disclosure()
  let reader_row_comp = make_reader_row(disclosure_comp, read_key)
  let provider_comp = make_provider(key)
  let poker_comp = make_poker(key)
  component.new(
    name: "App",
    init: init_app,
    update: update_app,
    view: fn(_ctx, rows, _count) {
      under_provider(provider_comp, poker_comp, fn() {
        html.ul(
          list.map(rows, fn(row) {
            component.child_plain(reader_row_comp, row.id, row)
          }),
        )
      })
    },
  )
}

// =============================================================================
// Variant Dispatch & JS Benchmark Harness Helpers (Mount, SSR, Hydrate)
// =============================================================================

@target(javascript)
pub fn variant_component(
  name: String,
) -> Result(Component(Int, List(Row), AppMessage, Nil), String) {
  case name {
    "lui-plain" | "plain" -> Ok(plain())
    "lui-normal" | "normal" -> Ok(normal())
    "lui-headless" | "headless" -> Ok(headless())
    "lui-wrapped" | "wrapped" -> Ok(wrapped())
    "lui-owner-headless" | "owner-headless" -> Ok(owner_headless())
    "lui-owner-wrapped" | "owner-wrapped" -> Ok(owner_wrapped())
    "lui-owner-boundary" | "owner-boundary" -> Ok(owner_boundary())
    "lui-owner-readers" | "owner-readers" -> Ok(owner_readers())
    _ -> Error("Unknown headless-rows variant: " <> name)
  }
}

@target(javascript)
pub fn mount_component(
  comp: Component(Int, List(Row), AppMessage, Nil),
  count: Int,
  container: DomNode,
) -> MountedRoot(AppMessage) {
  browser_host.mount(comp, count, container)
}

@target(javascript)
pub fn render_component_to_html(
  comp: Component(Int, List(Row), AppMessage, Nil),
  count: Int,
) -> SsrResult {
  server.render_to_html(comp, count)
}

@target(javascript)
pub fn hydrate_component(
  comp: Component(Int, List(Row), AppMessage, Nil),
  count: Int,
  container: DomNode,
  state_json: String,
) -> MountedRoot(AppMessage) {
  hydrate.hydrate(comp, count, container, state_json)
}

@target(javascript)
pub fn mount_variant(
  name: String,
  count: Int,
  container: DomNode,
) -> MountedRoot(AppMessage) {
  case variant_component(name) {
    Ok(comp) -> mount_component(comp, count, container)
    Error(err) -> panic as err
  }
}

@target(javascript)
pub fn render_variant_to_html(name: String, count: Int) -> SsrResult {
  case variant_component(name) {
    Ok(comp) -> render_component_to_html(comp, count)
    Error(err) -> panic as err
  }
}

@target(javascript)
pub fn hydrate_variant(
  name: String,
  count: Int,
  container: DomNode,
  state_json: String,
) -> MountedRoot(AppMessage) {
  case variant_component(name) {
    Ok(comp) -> hydrate_component(comp, count, container, state_json)
    Error(err) -> panic as err
  }
}

@target(javascript)
pub fn send_toggle(root: MountedRoot(AppMessage), id: String) -> Nil {
  renderer.send(root, Toggle(id))
}

@target(javascript)
pub fn send_reverse(root: MountedRoot(AppMessage)) -> Nil {
  renderer.send(root, Reverse)
}

@target(javascript)
pub fn dispose_root(root: MountedRoot(AppMessage)) -> Nil {
  renderer.dispose(root)
}

@target(javascript)
pub fn on_adopted(root: MountedRoot(AppMessage), cb: fn() -> Nil) -> Nil {
  renderer.on_adopted(root, cb)
}

@target(javascript)
pub fn is_adopted(root: MountedRoot(AppMessage)) -> Bool {
  renderer.is_adopted(root)
}

@internal
pub type JsOnlyTarget
