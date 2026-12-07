@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/json
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/string
import gleeunit
@target(javascript)
import gleeunit/should
@target(javascript)
import lui
@target(javascript)
import lui/codec
@target(javascript)
import lui/component
@target(javascript)
import lui/feature
@target(javascript)
import lui/head.{
  BodyClass, BodyData, Dir, HtmlClass, HtmlData, JsonLd, Lang, Link, Meta, Rtl,
  Title, TitleTemplate,
}
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host.{type DomNode}
@target(javascript)
import lui/html/hydrate
@target(javascript)
import lui/html/server
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/renderer
@target(javascript)
import lui/route
@target(javascript)
import lui/router
@target(javascript)
import lui/step
@target(javascript)
import lui/testing/play
@target(javascript)
import lui/testing/scene
@target(javascript)
import lui/testing/story
@target(javascript)
import lui/testing/test_host
@target(javascript)
import lui/view.{
  Attribute, EmptyPayload, EventOptions, PreventAlways, PreventOnHandled,
}

pub fn main() {
  gleeunit.main()
}

// --- Node DOM Shim FFI (test-only) ---

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_fresh_document")
fn dom_install(
  html_attrs: String,
  body_attrs: String,
  head_html: String,
  body_html: String,
) -> DomNode

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_inner_html")
fn dom_inner_html(node: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_document_title")
fn dom_title() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_html_attr")
fn dom_html_attr(name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_body_attr")
fn dom_body_attr(name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_head_html")
fn dom_head_html() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "add_shell_html_class")
fn dom_add_shell_html_class(cls: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "query_in")
fn dom_query(container: DomNode, selector: String) -> DomNode

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "same_dom_node")
fn dom_same(a: DomNode, b: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_click")
fn dom_click(el: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_ctrl_click")
fn dom_ctrl_click(el: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_input")
fn dom_input(el: DomNode, value: String) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_value")
fn dom_prop_value(el: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_checked")
fn dom_prop_checked(el: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_attr")
fn dom_get_attr(el: DomNode, name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_error")
fn throw_error(message: String) -> Nil

@target(javascript)
fn mount_ssr_doc(ssr: server.SsrResult) -> DomNode {
  let hm = server.render_head_markup(ssr.head)
  dom_install(hm.html_attrs, hm.body_attrs, hm.head_html, ssr.html)
}

// =============================================================================
// 1. Normal Components: SSR + Hydration, State Codec, Special-Char Paths, Props
// =============================================================================

@target(javascript)
type CounterMsg {
  Inc
  SetText(String)
  ToggleCheck
}

@target(javascript)
type CounterModel {
  CounterModel(count: Int, note: String, done: Bool)
}

@target(javascript)
pub fn normal_component_ssr_and_hydrate_test() {
  let counter_codec =
    codec.json(
      encode: fn(m: CounterModel) {
        json.object([
          #("count", json.int(m.count)),
          #("note", json.string(m.note)),
          #("done", json.bool(m.done)),
        ])
      },
      decode: {
        use count <- decode.field("count", decode.int)
        use note <- decode.field("note", decode.string)
        use done <- decode.field("done", decode.bool)
        decode.success(CounterModel(count: count, note: note, done: done))
      },
    )

  // Include path-special chars (`/`, `[`, `]`, `%`) to verify SSR <-> runtime path escaping parity
  let counter =
    component.logic(
      name: "app/counter[v1]%25",
      init: fn(initial: Int) {
        lui.stay(CounterModel(count: initial, note: "hello", done: True))
      },
      update: fn(_ctx, model, msg) {
        case msg {
          Inc -> lui.stay(CounterModel(..model, count: model.count + 1))
          SetText(s) -> lui.stay(CounterModel(..model, note: s))
          ToggleCheck -> lui.stay(CounterModel(..model, done: !model.done))
        }
      },
    )
    |> component.with_state_codec(counter_codec)
    |> component.with_view(fn(ctx, model, _props) {
      html.div([
        html.span([html.text(int.to_string(model.count))])
          |> html.id(view.id(ctx, "count")),
        html.button([html.text("Add")])
          |> html.id("inc-btn")
          |> html.on_click(Inc),
        html.textarea()
          |> html.id("note")
          |> html.value(model.note)
          |> html.on_input(SetText),
        html.input()
          |> html.id("flag")
          |> html.type_("checkbox")
          |> html.checked(model.done)
          |> html.on_checked(fn(_) { ToggleCheck }),
      ])
      |> html.id("root-box")
      |> html.class("panel")
    })

  let ssr_opts =
    server.default_options()
    |> server.with_root_key("k/1[a]")

  let ssr = server.render_to_html_with(counter, 42, ssr_opts)
  string.contains(ssr.html, ">42</span>") |> should.be_true
  string.contains(ssr.html, "<textarea id=\"note\">hello</textarea>")
  |> should.be_true
  string.contains(ssr.html, " checked") |> should.be_true

  let container = mount_ssr_doc(ssr)
  let root_before = dom_query(container, "#root-box")
  let btn_before = dom_query(container, "#inc-btn")
  let ta_before = dom_query(container, "#note")
  let cb_before = dom_query(container, "#flag")

  // Pass a DIFFERENT prop (0) on client so we prove state was restored from state_json (42)!
  let root = hydrate.hydrate(counter, 0, container, ssr.state_json)
  lui.is_adopted(root) |> should.be_true

  // Exact DOM node identity preserved (adopted in-place, not recreated)
  dom_same(root_before, dom_query(container, "#root-box")) |> should.be_true
  dom_same(btn_before, dom_query(container, "#inc-btn")) |> should.be_true
  dom_same(ta_before, dom_query(container, "#note")) |> should.be_true
  dom_same(cb_before, dom_query(container, "#flag")) |> should.be_true

  // Restored state & controlled props active after hydration
  string.contains(dom_inner_html(container), ">42</span>") |> should.be_true
  dom_prop_value(ta_before) |> should.equal("hello")
  dom_prop_checked(cb_before) |> should.be_true

  // Live DOM interactions update state and DOM cleanly
  let _ = dom_click(btn_before)
  lui.flush_sync(root)
  string.contains(dom_inner_html(container), ">43</span>") |> should.be_true

  let _ = dom_input(ta_before, "updated")
  lui.flush_sync(root)
  dom_prop_value(ta_before) |> should.equal("updated")

  lui.dispose(root)
}

@target(javascript)
pub fn restore_false_skips_state_serialization_test() {
  let comp =
    component.logic(
      name: "NoRestore",
      init: fn(_: Nil) { step.stay(99) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_restore(False)
    |> component.with_state_codec(codec.int())
    |> component.with_view(fn(_ctx, m, _p) {
      html.span([html.text(int.to_string(m))])
    })

  let ssr = server.render_to_html(comp, Nil)
  let assert Ok(parsed) = hydrate.parse_state(ssr.state_json)
  hydrate.state_count(parsed) |> should.equal(0)
}

// =============================================================================
// 2. Headless `parts`: SSR + Hydration, BoundEvent Layering, PreventDefault
// =============================================================================

@target(javascript)
type ToggleParts {
  ToggleParts(is_open: Bool, trigger: lui.Part, panel: lui.Part)
}

@target(javascript)
type ToggleMsg {
  Toggle
}

@target(javascript)
type HostMsg {
  ParentClicked
  Toggled(Bool)
}

@target(javascript)
pub fn headless_parts_ssr_and_hydrate_test() {
  let disclosure =
    component.logic(
      name: "Disclosure",
      init: fn(initial_open: Bool) { step.stay(initial_open) },
      update: fn(_ctx, is_open, msg) {
        case msg {
          Toggle -> {
            let next = !is_open
            step.stay(next) |> step.emit(next)
          }
        }
      },
    )
    |> component.with_state_codec(codec.bool())
    |> component.with_parts(fn(ctx, is_open, _props) {
      let panel_id = component.part_id(ctx, "panel")
      let trigger =
        component.enhance_full(
          ctx,
          "headless-trigger",
          [
            Attribute("aria-expanded", case is_open {
              True -> "true"
              False -> "false"
            }),
            Attribute("aria-controls", panel_id),
          ],
          [],
          [
            view.static_handler(
              "click",
              EventOptions(
                ..view.default_event_options(),
                prevent_default: PreventAlways,
              ),
              Toggle,
            ),
          ],
          [],
        )
      let panel =
        component.enhance_full(
          ctx,
          "headless-panel",
          [Attribute("id", panel_id), Attribute("role", "region")],
          [],
          [],
          [],
        )
      ToggleParts(is_open: is_open, trigger: trigger, panel: panel)
    })

  let host_comp =
    component.simple(
      name: "HostPage",
      init: fn() { step.stay(#(0, False)) },
      update: fn(state, msg) {
        let #(clicks, last_open) = state
        case msg {
          ParentClicked -> step.stay(#(clicks + 1, last_open))
          Toggled(v) -> step.stay(#(clicks, v))
        }
      },
      view: fn(_ctx, state) {
        let #(clicks, _) = state
        html.div([
          component.headless_child(
            disclosure,
            "d1",
            False,
            fn(v) { Some(Toggled(v)) },
            fn(parts) {
              html.div([
                html.button([html.text("Toggle")])
                  |> html.id("trig")
                  |> html.class("consumer-btn")
                  |> html.on_click(ParentClicked)
                  |> html.with_part(parts.trigger),
                html.div([
                  html.text(case parts.is_open {
                    True -> "OPEN:" <> int.to_string(clicks)
                    False -> "CLOSED:" <> int.to_string(clicks)
                  }),
                ])
                  |> html.with_part(parts.panel),
              ])
            },
          ),
        ])
        |> html.id("wrap")
      },
    )

  let ssr = server.render_to_html(host_comp, Nil)
  string.contains(ssr.html, "aria-expanded=\"false\"") |> should.be_true
  string.contains(ssr.html, "headless-trigger") |> should.be_true
  string.contains(ssr.html, "consumer-btn") |> should.be_true
  string.contains(ssr.html, "CLOSED:0") |> should.be_true

  let container = mount_ssr_doc(ssr)
  let trig_before = dom_query(container, "#trig")
  let root = hydrate.hydrate(host_comp, Nil, container, ssr.state_json)

  dom_same(trig_before, dom_query(container, "#trig")) |> should.be_true

  // Clicking trigger invokes BOTH headless BoundEvent (with PreventAlways) AND consumer click
  let prevented = dom_click(trig_before)
  lui.flush_sync(root)
  prevented |> should.be_true
  dom_get_attr(trig_before, "aria-expanded") |> should.equal("true")
  string.contains(dom_inner_html(container), "OPEN:1") |> should.be_true

  lui.dispose(root)
}

// =============================================================================
// 3. `shares` / `reads` / `step.send` & `feature` (Registry + FeatureChild SSR)
// =============================================================================

@target(javascript)
type ThemeMsg {
  SetTheme(String)
}

@target(javascript)
type ReaderMsg {
  RequestDark
  ThemeObserved(String)
}

@target(javascript)
pub fn shares_reads_and_features_ssr_and_hydrate_test() {
  let theme_key: step.SharedKey(String, ThemeMsg) =
    step.shared_key("test:theme")
  let theme_read = step.to_read_key(theme_key)
  let badge_feat: feature.FeatureKey(String, Nil) = feature.define("Badge")

  let badge_impl =
    component.new(
      name: "BadgeImpl",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg, _p) { step.stay(m) },
      view: fn(_ctx, _m, label: String) {
        html.span([html.text("FEAT:" <> label)]) |> html.id("feat-badge")
      },
    )

  let reader_child =
    component.logic(
      name: "ThemeReader",
      init: fn(_: Nil) { step.stay("") },
      update: fn(_ctx, _seen, msg) {
        case msg {
          RequestDark -> step.stay("") |> step.send(theme_key, SetTheme("dark"))
          ThemeObserved(t) -> step.stay(t)
        }
      },
    )
    |> component.with_read_on_change(theme_read, fn(next) {
      Some(ThemeObserved(next))
    })
    |> component.with_view(fn(ctx, seen, _props) {
      let current = view.read_or(ctx, theme_read, "missing")
      html.div([
        html.span([html.text(current <> "|" <> seen)]) |> html.id("theme-val"),
        html.button([html.text("Dark")])
          |> html.id("go-dark")
          |> html.on_click(RequestDark),
      ])
      |> html.id("reader")
    })

  let app =
    component.logic(
      name: "SharedApp",
      init: fn(initial_theme: String) { step.stay(initial_theme) },
      update: fn(_ctx, _m, msg) {
        case msg {
          SetTheme(next) -> step.stay(next)
        }
      },
    )
    |> component.with_shares(theme_key, fn(m, _p) { m }, fn(msg) { msg })
    |> component.with_view(fn(_ctx, _theme, _props) {
      html.div([
        component.child_plain(reader_child, "r1", Nil),
        feature.render_mounted_feature(
          badge_feat,
          "b1",
          "Pro",
          fn(_) { None },
          fn() { html.span([html.text("...")]) |> html.id("feat-loading") },
          fn(err) { html.span([html.text(err)]) |> html.id("feat-err") },
        ),
      ])
    })

  // SSR WITHOUT feature registered -> defers FeatureChild and renders loading fallback
  let ssr = server.render_to_html(app, "light")
  string.contains(ssr.html, "light|") |> should.be_true
  string.contains(ssr.html, "feat-loading") |> should.be_true

  let assert Ok(parsed) = hydrate.parse_state(ssr.state_json)
  hydrate.deferred_count(parsed) |> should.equal(1)

  // Hydrate WITH feature registered -> FeatureChild resolves deferred path & adopts!
  let container = mount_ssr_doc(ssr)
  let adopted_called = ffi.new_ref(False)
  let h_opts =
    hydrate.default_options()
    |> hydrate.with_state_json(ssr.state_json)
    |> hydrate.with_feature(badge_feat, badge_impl)
  let root = hydrate.hydrate_with(app, "light", container, h_opts)
  renderer.on_adopted(root, fn() { ffi.set_ref(adopted_called, True) })

  renderer.is_adopted(root) |> should.be_true
  ffi.get_ref(adopted_called) |> should.be_true
  string.contains(dom_inner_html(container), "FEAT:Pro") |> should.be_true

  // Clicking child button sends `SetTheme("dark")` up via `step.send`, updates owner,
  // marks reader dirty + fires `on_change`!
  let _ = dom_click(dom_query(container, "#go-dark"))
  renderer.flush_sync(root)
  string.contains(dom_inner_html(container), "dark|dark") |> should.be_true

  renderer.dispose(root)
}

// =============================================================================
// 4. `slots`: Named Slots, Forwarded Slots, Slot inside Headless, Slot Paths
// =============================================================================

@target(javascript)
pub fn slots_forwarded_and_headless_ssr_hydrate_test() {
  let inner_box =
    component.new(
      name: "InnerBox",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg, _p) { step.stay(m) },
      view: fn(_ctx, _m, _p) {
        html.section([view.slot("body")]) |> html.class("inner")
      },
    )

  let outer_frame =
    component.new(
      name: "OuterFrame",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg, _p) { step.stay(m) },
      view: fn(_ctx, _m, _p) {
        html.div([
          html.header([view.slot("title")]),
          // Forward OuterFrame's "content" slot into InnerBox's "body" slot!
          component.child_with(
            inner_box,
            Nil,
            component.child_options("in")
              |> component.with_slots([#("body", view.slot("content"))]),
          ),
        ])
        |> html.class("outer")
      },
    )

  let slot_leaf =
    component.logic(
      name: "SlotLeaf",
      init: fn(_: Nil) { step.stay(7) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_state_codec(codec.int())
    |> component.with_view(fn(ctx, m, _p) {
      html.span([html.text(int.to_string(m))])
      |> html.id("leaf-path")
      |> html.data("path", view.path(ctx))
    })

  let root_comp =
    component.simple(
      name: "SlotHost",
      init: fn() { step.stay(0) },
      update: fn(n, _msg: Nil) { step.stay(n + 1) },
      view: fn(_ctx, n) {
        component.child_with(
          outer_frame,
          Nil,
          component.child_options("frame")
            |> component.with_slots([
              #("title", html.h1([html.text("Header")])),
              #(
                "content",
                html.div([
                  component.child_plain(slot_leaf, "leaf", Nil),
                  html.button([html.text("Clicks:" <> int.to_string(n))])
                    |> html.id("slot-btn")
                    |> html.on_click(Nil),
                ]),
              ),
            ]),
        )
      },
    )

  let ssr = server.render_to_html(root_comp, Nil)
  string.contains(ssr.html, "<h1>Header</h1>") |> should.be_true
  string.contains(ssr.html, "Clicks:0") |> should.be_true

  let container = mount_ssr_doc(ssr)
  let ssr_leaf_path =
    dom_get_attr(dom_query(container, "#leaf-path"), "data-path")
  let btn_before = dom_query(container, "#slot-btn")

  let root = hydrate.hydrate(root_comp, Nil, container, ssr.state_json)
  let client_leaf_path =
    dom_get_attr(dom_query(container, "#leaf-path"), "data-path")

  // Forwarded slot path MUST match identically between SSR and client runtime!
  client_leaf_path |> should.equal(ssr_leaf_path)
  string.contains(client_leaf_path, "/[body]/[content]/") |> should.be_true

  // Clicking button inside forwarded slot dispatches to SlotHost declarer!
  dom_same(btn_before, dom_query(container, "#slot-btn")) |> should.be_true
  let _ = dom_click(btn_before)
  renderer.flush_sync(root)
  string.contains(dom_inner_html(container), "Clicks:1") |> should.be_true

  renderer.dispose(root)
}

// =============================================================================
// 5. `lazy`: `view.lazy` Memoization & `LazyComponent` Deferred SSR -> Hydration
// =============================================================================

@target(javascript)
pub fn lazy_deferred_ssr_and_hydration_settlement_test() {
  let resolve_ref: ffi.Ref(
    Option(fn(component.Component(String, Int, Nil, Nil)) -> Nil),
  ) = ffi.new_ref(None)

  let lazy_widget =
    component.lazy_load("AsyncWidget", fn(on_ok, _on_err) {
      ffi.set_ref(resolve_ref, Some(on_ok))
    })

  let real_widget =
    component.new(
      name: "AsyncWidget",
      init: fn(_p: String) { step.stay(5) },
      update: fn(n, _msg: Nil, _p) { step.stay(n + 1) },
      view: fn(_ctx, n, label) {
        html.div([html.text(label <> ":" <> int.to_string(n))])
        |> html.id("async-ready")
      },
    )

  let memo_runs = ffi.new_ref(0)
  let host =
    component.simple(
      name: "LazyPage",
      init: fn() { step.stay(#("v1", 0)) },
      update: fn(state, _msg: Nil) { step.stay(#(state.0, state.1 + 1)) },
      view: fn(_ctx, state) {
        html.div([
          html.lazy("memo", state.0, fn(tag) {
            ffi.set_ref(memo_runs, ffi.get_ref(memo_runs) + 1)
            html.p([html.text("MEMO:" <> tag)]) |> html.id("memo-p")
          }),
          component.lazy_child(
            lazy_widget,
            "w1",
            "Loaded",
            fn(_) { None },
            fn() {
              html.div([html.text("Loading...")])
              |> html.id("loading-box")
              |> html.class("skeleton")
            },
            fn(err) { html.div([html.text(err)]) |> html.id("lazy-err") },
          ),
          html.span([html.text(int.to_string(state.1))]) |> html.id("tick"),
        ])
      },
    )

  // SSR renders loading fallback and records deferred path
  let ssr = server.render_to_html(host, Nil)
  string.contains(ssr.html, "Loading...") |> should.be_true
  string.contains(ssr.html, "MEMO:v1") |> should.be_true
  let assert Ok(parsed) = hydrate.parse_state(ssr.state_json)
  hydrate.deferred_count(parsed) |> should.equal(1)

  // Hydrate before lazy resolves: adopts loading fallback, `is_adopted` is False!
  let container = mount_ssr_doc(ssr)
  let loading_before = dom_query(container, "#loading-box")
  let adopted_fired = ffi.new_ref(False)

  let root = hydrate.hydrate(host, Nil, container, ssr.state_json)
  renderer.on_adopted(root, fn() { ffi.set_ref(adopted_fired, True) })

  dom_same(loading_before, dom_query(container, "#loading-box"))
  |> should.be_true
  renderer.is_adopted(root) |> should.be_false
  ffi.get_ref(adopted_fired) |> should.be_false

  // Dispatching a re-render with unchanged `state.0` skips `view.lazy` re-execution!
  let runs_after_hydrate = ffi.get_ref(memo_runs)
  renderer.send(root, Nil)
  renderer.flush_sync(root)
  ffi.get_ref(memo_runs) |> should.equal(runs_after_hydrate)

  // Now resolve the async lazy loader -> real widget mounts, deferred path settles!
  let assert Some(finish_load) = ffi.get_ref(resolve_ref)
  finish_load(real_widget)
  renderer.flush_sync(root)

  renderer.is_adopted(root) |> should.be_true
  ffi.get_ref(adopted_fired) |> should.be_true
  string.contains(dom_inner_html(container), "Loaded:5") |> should.be_true
  string.contains(dom_inner_html(container), "Loading...") |> should.be_false

  renderer.dispose(root)
}

// =============================================================================
// 6. `keep_alive`: SSR + Hydration + Parking/Restoring + `KeepWhen` Eviction
// =============================================================================

@target(javascript)
type TabMsg {
  SwitchTab(String)
  DropTabA
}

@target(javascript)
pub fn keep_alive_ssr_hydrate_park_restore_and_evict_test() {
  let tab_panel =
    component.new(
      name: "TabPanel",
      init: fn(label: String) { step.stay(#(label, 0)) },
      update: fn(state, _msg: Nil, _p) { step.stay(#(state.0, state.1 + 1)) },
      view: fn(_ctx, state, _p) {
        html.div([
          html.button([html.text(state.0 <> "=" <> int.to_string(state.1))])
          |> html.id("bump-" <> state.0)
          |> html.on_click(Nil),
        ])
        |> html.id("panel-" <> state.0)
      },
    )

  let allow_a_ref = ffi.new_ref(True)

  let tabs_app =
    component.simple(
      name: "TabsApp",
      init: fn() { step.stay(#("a", 0)) },
      update: fn(state, msg) {
        let #(active, rev) = state
        case msg {
          SwitchTab(t) -> step.stay(#(t, rev))
          DropTabA -> {
            ffi.set_ref(allow_a_ref, False)
            step.stay(#(active, rev + 1))
          }
        }
      },
      view: fn(_ctx, state) {
        let #(active, _rev) = state
        html.div([
          case active {
            "a" ->
              // Element-wrapped KeepWhen child verifies `find_primary_instance` + `sweep_owner_kept_evictions`!
              view.keep_alive_when(
                "tab-a",
                fn(_k) { ffi.get_ref(allow_a_ref) },
                html.div([component.child_plain(tab_panel, "a", "A")])
                  |> html.class("tab-shell"),
              )
            _ ->
              view.keep_alive(
                "tab-b",
                component.child_plain(tab_panel, "b", "B"),
              )
          },
        ])
        |> html.id("tabs-root")
      },
    )

  let ssr = server.render_to_html(tabs_app, Nil)
  string.contains(ssr.html, "A=0") |> should.be_true

  let container = mount_ssr_doc(ssr)
  let panel_a_dom = dom_query(container, "#panel-A")
  let root = hydrate.hydrate(tabs_app, Nil, container, ssr.state_json)
  dom_same(panel_a_dom, dom_query(container, "#panel-A")) |> should.be_true

  // Bump Tab A counter to 2
  let _ = dom_click(dom_query(container, "#bump-A"))
  renderer.flush_sync(root)
  let _ = dom_click(dom_query(container, "#bump-A"))
  renderer.flush_sync(root)
  string.contains(dom_inner_html(container), "A=2") |> should.be_true

  // Switch to Tab B -> parks Tab A off-screen
  renderer.send(root, SwitchTab("b"))
  renderer.flush_sync(root)
  string.contains(dom_inner_html(container), "B=0") |> should.be_true
  string.contains(dom_inner_html(container), "A=2") |> should.be_false

  // Switch back to Tab A -> restores EXACT parked DOM node & count=2!
  renderer.send(root, SwitchTab("a"))
  renderer.flush_sync(root)
  dom_same(panel_a_dom, dom_query(container, "#panel-A")) |> should.be_true
  string.contains(dom_inner_html(container), "A=2") |> should.be_true

  // Park Tab A again, then flip KeepWhen predicate to False while parked -> sweep evicts Tab A!
  renderer.send(root, SwitchTab("b"))
  renderer.flush_sync(root)
  renderer.send(root, DropTabA)
  renderer.flush_sync(root)

  // Re-opening Tab A must mount a FRESH instance (count=0, new DOM node)
  ffi.set_ref(allow_a_ref, True)
  renderer.send(root, SwitchTab("a"))
  renderer.flush_sync(root)
  dom_same(panel_a_dom, dom_query(container, "#panel-A")) |> should.be_false
  string.contains(dom_inner_html(container), "A=0") |> should.be_true

  renderer.dispose(root)
}

// =============================================================================
// 7. `head`: TitleTemplate, Meta, Link Attr Cleanup, Html/Body Classes & Data
// =============================================================================

@target(javascript)
type HeadMsg {
  SwitchPage
}

@target(javascript)
pub fn head_ssr_hydrate_and_cleanup_test() {
  let child_page =
    component.logic(
      name: "ArticlePage",
      init: fn(_: Bool) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_head(fn(_m, dark) {
      case dark {
        True -> [
          Title("Deep Dive"),
          Meta("description", "Dark mode article"),
          Link(
            "canonical",
            "https://example.com/dark",
            [#("hreflang", "en")],
            None,
          ),
          HtmlClass("theme-dark"),
          BodyClass("body-dark"),
          HtmlData("data-theme", "dark"),
          BodyData("data-view", "article"),
          JsonLd("{\"@type\":\"Article\"}", Some("article")),
        ]
        False -> [
          Title("Overview"),
          Meta("description", "Light mode overview"),
          // Drop `hreflang` on update to verify stale link attributes are removed!
          Link("canonical", "https://example.com/light", [], None),
        ]
      }
    })
    |> component.with_view(fn(_ctx, _m, dark: Bool) {
      html.article([
        html.text(case dark {
          True -> "Dark Article"
          False -> "Light Article"
        }),
      ])
    })

  let shell_app =
    component.logic(
      name: "DocShell",
      init: fn(_: Nil) { step.stay(True) },
      update: fn(_ctx, dark, msg) {
        case msg {
          SwitchPage -> step.stay(!dark)
        }
      },
    )
    |> component.with_head(fn(_m, _p) {
      [TitleTemplate("%s | Lui"), Lang("en"), Dir(Rtl)]
    })
    |> component.with_view(fn(_ctx, dark, _p) {
      html.main_el([component.child_plain(child_page, "page", dark)])
    })

  let ssr = server.render_to_html(shell_app, Nil)
  ssr.head.title |> should.equal(Some("Deep Dive | Lui"))
  let hm = server.render_head_markup(ssr.head)
  string.contains(hm.head_html, "<title>Deep Dive | Lui</title>")
  |> should.be_true
  string.contains(hm.head_html, "hreflang=\"en\"") |> should.be_true
  string.contains(hm.html_attrs, "theme-dark") |> should.be_true
  string.contains(hm.body_attrs, "body-dark") |> should.be_true

  let container = mount_ssr_doc(ssr)
  // Add an unrelated shell class on <html> that must NEVER be removed by lui!
  dom_add_shell_html_class("shell-permanent")

  let root = hydrate.hydrate(shell_app, Nil, container, ssr.state_json)
  dom_title() |> should.equal("Deep Dive | Lui")
  string.contains(dom_html_attr("class"), "theme-dark") |> should.be_true
  string.contains(dom_html_attr("class"), "shell-permanent") |> should.be_true

  // Switch page -> updates title, removes SSR-rendered `theme-dark` and `body-dark`,
  // removes stale `hreflang` attr on `<link>`, and preserves `shell-permanent`!
  renderer.send(root, SwitchPage)
  renderer.flush_sync(root)

  dom_title() |> should.equal("Overview | Lui")
  string.contains(dom_html_attr("class"), "theme-dark") |> should.be_false
  string.contains(dom_html_attr("class"), "shell-permanent") |> should.be_true
  string.contains(dom_body_attr("class"), "body-dark") |> should.be_false
  string.contains(dom_head_html(), "hreflang=") |> should.be_false
  string.contains(dom_head_html(), "https://example.com/light")
  |> should.be_true

  renderer.dispose(root)
}

// =============================================================================
// 8. Error Boundaries: SSR Rollback + In-Place Hydration Adoption + Missing Read
// =============================================================================

@target(javascript)
pub fn error_boundary_ssr_rollback_and_hydrate_adoption_test() {
  let missing_key: step.SharedKey(String, Nil) = step.shared_key("missing:key")
  let missing_read = step.to_read_key(missing_key)
  let never_loaded = component.lazy_load("NeverLoaded", fn(_, _) { Nil })

  let bad_reader =
    component.logic(
      name: "NeedsMissingKey",
      init: fn(_: Nil) { step.stay("ok") },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_read(missing_read)
    |> component.with_view(fn(_ctx, m, _p) { html.div([html.text(m)]) })

  let crashing_child =
    component.logic(
      name: "BoomChild",
      init: fn(_: Nil) { step.stay("should-rollback") },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_state_codec(codec.string())
    |> component.with_view(fn(_ctx, _m, _p) {
      // Throws inside `html.lazy` AFTER encoding BoomChild's state and pushing a deferred child!
      html.div([
        component.lazy_child(
          never_loaded,
          "lz",
          Nil,
          fn(_) { None },
          fn() { html.span([html.text("pending")]) },
          fn(e) { html.span([html.text(e)]) },
        ),
        html.lazy("boom", 1, fn(_) {
          let _ = throw_error("kaboom")
          html.empty()
        }),
      ])
    })
    |> component.with_on_error(fn(err) {
      html.div([html.text("RECOVERED:" <> err)]) |> html.id("boom-fb")
    })

  let failing_headless =
    component.new_headless(
      name: "BadHeadless",
      init: fn(_) {
        let _ = throw_error("headless-boom")
        step.stay(Nil)
      },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      parts: fn(_ctx, _m, _p) { Nil },
    )

  let app =
    component.simple(
      name: "BoundaryApp",
      init: fn() { step.stay(Nil) },
      update: fn(m, _msg: Nil) { step.stay(m) },
      view: fn(_ctx, _m) {
        html.div([
          html.span([html.text("BEFORE")]) |> html.id("before"),
          component.child_plain(crashing_child, "c1", Nil),
          component.child_with(
            bad_reader,
            Nil,
            component.child_options("r1")
              |> component.with_fallback(fn(err) {
                html.span([html.text("NO_READ:" <> err)]) |> html.id("read-fb")
              }),
          ),
          component.headless_child_with(
            failing_headless,
            Nil,
            component.headless_options("h1")
              |> component.with_headless_fallback(fn(err) {
                html.span([html.text("HL:" <> err)]) |> html.id("hl-fb")
              }),
            fn(_) { html.div([]) },
          ),
          html.span([html.text("AFTER")]) |> html.id("after"),
        ])
        |> html.id("boundary-root")
      },
    )

  let ssr = server.render_to_html(app, Nil)
  string.contains(ssr.html, "RECOVERED:kaboom") |> should.be_true
  string.contains(ssr.html, "NO_READ:Missing required shared state owner")
  |> should.be_true
  string.contains(ssr.html, "HL:headless-boom") |> should.be_true
  string.contains(ssr.html, "BEFORE") |> should.be_true
  string.contains(ssr.html, "AFTER") |> should.be_true
  string.contains(ssr.html, "pending") |> should.be_false

  // Crucially: failed subtree's state AND deferred path were ROLLED BACK in state_json!
  let assert Ok(parsed) = hydrate.parse_state(ssr.state_json)
  hydrate.state_count(parsed) |> should.equal(0)
  hydrate.deferred_count(parsed) |> should.equal(0)

  // Hydrate: error boundaries adopt SSR fallback DOM in-place in exact sibling order!
  let container = mount_ssr_doc(ssr)
  let before_dom = dom_query(container, "#before")
  let read_fb_dom = dom_query(container, "#read-fb")
  let hl_fb_dom = dom_query(container, "#hl-fb")
  let after_dom = dom_query(container, "#after")

  let reported = ffi.vec_new()
  let h_opts =
    hydrate.default_options()
    |> hydrate.with_state_json(ssr.state_json)
    |> hydrate.with_on_error(fn(path, phase, err) {
      ffi.vec_push(reported, path <> ":" <> phase <> ":" <> err)
    })

  let root = hydrate.hydrate_with(app, Nil, container, h_opts)

  // Adopted cleanly (no stuck deferred paths!) and siblings stay in exact order
  renderer.is_adopted(root) |> should.be_true
  dom_same(before_dom, dom_query(container, "#before")) |> should.be_true
  dom_same(read_fb_dom, dom_query(container, "#read-fb")) |> should.be_true
  dom_same(hl_fb_dom, dom_query(container, "#hl-fb")) |> should.be_true
  dom_same(after_dom, dom_query(container, "#after")) |> should.be_true
  { ffi.vec_length(reported) >= 3 } |> should.be_true

  let final_html = dom_inner_html(container)
  string.contains(final_html, "RECOVERED:kaboom") |> should.be_true
  string.contains(final_html, "BEFORE") |> should.be_true
  string.contains(final_html, "AFTER") |> should.be_true

  renderer.dispose(root)
}

@target(javascript)
pub fn failed_root_fallback_child_preserves_head_test() {
  let fb_page =
    component.logic(
      name: "ErrorPage",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_head(fn(_, _) { [Title("Error 500")] })
    |> component.with_view(fn(_ctx, _m, _p) { html.div([html.text("Oops")]) })

  let broken_root =
    component.simple(
      name: "BrokenRoot",
      init: fn() {
        let _ = throw_error("root-crash")
        step.stay(Nil)
      },
      update: fn(m, _msg: Nil) { step.stay(m) },
      view: fn(_ctx, _m) { html.empty() },
    )
    |> component.with_on_error(fn(_) {
      component.child_plain(fb_page, "err", Nil)
    })

  let ssr = server.render_to_html(broken_root, Nil)
  ssr.head.title |> should.equal(Some("Error 500"))

  let p = play.mount(broken_root, Nil)
  play.head(p).title |> should.equal(Some("Error 500"))
  play.dispose(p)
}

// =============================================================================
// 9. Testing Pyramid (`Play`, `Scene`, `Story`) & `Router` + `RouteStack`
// =============================================================================

@target(javascript)
type AppRoute {
  Home
  Item(Int)
}

@target(javascript)
type RouterMsg {
  LocChanged(router.Location(AppRoute))
  ExtraClick
}

@target(javascript)
pub fn router_stack_eviction_and_ctrl_click_test() {
  let routes =
    route.one_of([
      route.map(route.root(), fn(_) { Home }, fn(rt) {
        case rt {
          Home -> Some(Nil)
          _ -> None
        }
      }),
      route.map(
        route.slash_lit(route.root(), "items") |> route.slash_int("id"),
        Item,
        fn(rt) {
          case rt {
            Item(id) -> Some(id)
            _ -> None
          }
        },
      ),
    ])

  let r = router.memory(routes, "/", Home)

  let screen_comp =
    component.new(
      name: "Screen",
      init: fn(id: Int) { step.stay(id * 10) },
      update: fn(n, _msg: Nil, _id) { step.stay(n + 1) },
      view: fn(_ctx, n, id) {
        html.div([
          html.text("S" <> int.to_string(id) <> ":" <> int.to_string(n)),
        ])
        |> html.id("scr-" <> int.to_string(id))
      },
    )

  let app =
    component.logic(
      name: "RouterApp",
      init: fn(_: Nil) {
        step.stay(#(router.stack_init(router.current(r).route), 0))
      },
      update: fn(_ctx, state, msg) {
        let #(stack, clicks) = state
        case msg {
          LocChanged(loc) ->
            step.stay(#(router.stack_follow(routes, stack, loc), clicks))
          ExtraClick -> step.stay(#(stack, clicks + 1))
        }
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.subscription(r, LocChanged)
    })
    |> component.with_view(fn(_ctx, state, _p) {
      let #(stack, clicks) = state
      html.div([
        router.render_stack(stack, fn(entry) {
          // Wrap in div to verify element-wrapped KeepWhen works!
          html.div([
            case entry.route {
              Home -> component.child_plain(screen_comp, "home", 0)
              Item(id) ->
                component.child_plain(screen_comp, int.to_string(id), id)
            },
          ])
          |> html.class("screen-wrap")
        }),
        // Link with an additional NeverPrevent click handler: Ctrl-click must NOT preventDefault!
        {
          let assert Ok(item2_href) = router.link_href(routes, Item(2))
          html.a([html.text("Go:" <> int.to_string(clicks))])
          |> html.id("nav-link")
          |> html.href(item2_href)
        }
          |> view.with_event(
            view.on(
              "click",
              EventOptions(
                ..view.default_event_options(),
                prevent_default: PreventOnHandled,
              ),
              fn(payload) {
                case router.should_intercept_click(payload) {
                  True -> {
                    let _ = router.push(r, Item(2))
                    None
                  }
                  False -> None
                }
              },
            ),
          )
          |> html.on_click(ExtraClick),
      ])
    })

  let container = dom_install("", "", "", "")
  let root = lui.mount(app, Nil, container)
  lui.flush_sync(root)
  string.contains(dom_inner_html(container), "S0:0") |> should.be_true

  // Ctrl-click on link: ExtraClick handles it (NeverPrevent), link returns None -> defaultPrevented MUST be False!
  let prevented = dom_ctrl_click(dom_query(container, "#nav-link"))
  lui.flush_sync(root)
  prevented |> should.be_false
  string.contains(dom_inner_html(container), "Go:1") |> should.be_true

  // Push Item(1), Push Item(2), then go(-2) back to Home -> must evict parked Item(1) too!
  let _ = router.push(r, Item(1))
  lui.flush_sync(root)
  let _ = router.push(r, Item(2))
  lui.flush_sync(root)
  string.contains(dom_inner_html(container), "S2:20") |> should.be_true

  let _ = router.go(r, -2)
  lui.flush_sync(root)
  string.contains(dom_inner_html(container), "S0:0") |> should.be_true

  lui.dispose(root)
  router.dispose(r)
}

@target(javascript)
pub fn testing_pyramid_play_scene_story_consistency_test() {
  let comp =
    component.simple(
      name: "Widget-A/1",
      init: fn() { step.stay(#(True, 0)) },
      update: fn(st, msg: Int) {
        case msg {
          0 -> step.stay(#(False, st.1))
          n -> step.stay(#(st.0, st.1 + n))
        }
      },
      view: fn(ctx, st) {
        html.div([
          html.span([html.text(view.path(ctx))]) |> html.id("path-out"),
          case st.0 {
            True ->
              html.button([html.text("Child")])
              |> html.id("inner-btn")
              |> html.on_click(0)
              |> html.on("mouseenter", view.default_event_options(), fn(_) {
                Some(1)
              })
            False -> html.empty()
          },
        ])
        |> html.id("outer")
        |> html.on("mouseenter", view.default_event_options(), fn(_) {
          Some(10)
        })
      },
    )

  // Path formatting matches identically across Play (runtime) and Scene!
  let p = play.mount(comp, Nil)
  let sc = scene.render(comp, Nil)
  let assert Some(play_path_node) = play.query_by_id(p, "path-out")
  let play_path = test_host.text_content(play_path_node)
  let assert Some(scene_path_el) = scene.query_by_id(sc, "path-out")
  scene_path_el.text |> should.equal(play_path)

  // `mouseenter` must NOT bubble to `#outer` in either Play or Scene!
  let assert Ok(True) =
    play.fire_by_id(p, "inner-btn", "mouseenter", EmptyPayload)
  let assert Ok(m_enter) = play.model(p)
  m_enter.1 |> should.equal(1)

  let assert Ok(sc2) =
    scene.fire_by_id(sc, "inner-btn", "mouseenter", EmptyPayload)
  scene.model(sc2).1 |> should.equal(1)

  // Removed TestNode must NOT dispatch stale events after unmounting!
  let assert Some(btn_ref) = play.query_by_id(p, "inner-btn")
  let assert Ok(True) = play.click_by_id(p, "inner-btn")
  let assert Ok(m_click) = play.model(p)
  m_click.0 |> should.be_false
  let stale = test_host.fire_event_detailed(btn_ref, "click", EmptyPayload)
  stale.handled |> should.be_false

  // Story exercises pure state-machine transitions
  let st = story.start(comp, Nil) |> story.send(5)
  story.model(st).1 |> should.equal(5)

  play.dispose(p)
}

// =============================================================================
// 10. FeatureRegistry Provider, Headless Slot, LazyLoaded/Failed & Head Reducer
// =============================================================================

@target(javascript)
pub fn feature_registry_headless_slot_and_lazy_states_ssr_hydrate_test() {
  let banner_key: feature.FeatureKey(String, Nil) = feature.define("Banner")
  let ok_lazy_key: feature.FeatureKey(String, Nil) = feature.define("OkLazy")
  let bad_lazy_key: feature.FeatureKey(String, Nil) = feature.define("BadLazy")

  let banner_impl =
    component.new(
      name: "BannerImpl",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      view: fn(_ctx, _m, msg: String) {
        html.div([html.text("BANNER:" <> msg)]) |> html.id("reg-banner")
      },
    )

  let ok_lazy_impl =
    component.new(
      name: "OkLazyImpl",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      view: fn(_ctx, _m, msg: String) {
        html.span([html.text("LAZY_OK:" <> msg)]) |> html.id("ok-lazy")
      },
    )

  let preloaded =
    component.lazy_load("OkLazyImpl", fn(on_ok, _on_err) { on_ok(ok_lazy_impl) })
  component.preload(preloaded)

  let failed_lazy =
    component.lazy_load("BadLazyImpl", fn(_on_ok, on_err) {
      on_err("chunk-404")
    })
  component.preload(failed_lazy)

  let registry =
    feature.empty()
    |> feature.provide(banner_key, banner_impl)
    |> feature.provide_lazy(ok_lazy_key, preloaded)
    |> feature.provide_lazy(bad_lazy_key, failed_lazy)

  let wrapper_headless =
    component.new_headless(
      name: "SlotWrapper",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      parts: fn(ctx, _m, _p) {
        component.enhance_full(
          ctx,
          "hl-shell",
          [Attribute("data-hl-path", component.part_path(ctx))],
          [],
          [],
          [],
        )
      },
    )

  let consumer =
    component.logic(
      name: "FeatureConsumer",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _m, _p) {
      html.div([
        feature.render_plain(ctx, banner_key, "b", "Welcome", fn() {
          html.text("no-banner")
        }),
        feature.render_plain(ctx, ok_lazy_key, "l1", "Ready", fn() {
          html.text("loading-l1")
        }),
        feature.render_plain(ctx, bad_lazy_key, "l2", "Ignored", fn() {
          html.span([html.text("FAILED_LAZY_FALLBACK")])
          |> html.id("bad-lazy-fb")
        }),
        component.headless_child_plain(
          wrapper_headless,
          "hw",
          Nil,
          fn(shell_part) {
            html.section([view.slot("extra")])
            |> html.id("hl-slot-sec")
            |> html.with_part(shell_part)
          },
        ),
      ])
    })

  let slot_child =
    component.new(
      name: "InHlSlot",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      view: fn(ctx, _m, _p) {
        html.span([html.text("IN_HL_SLOT")])
        |> html.id("in-hl-slot")
        |> html.data("path", view.path(ctx))
      },
    )

  let root_app =
    component.logic(
      name: "RegRoot",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_head(fn(_, _) { [Title("Base")] })
    |> component.with_head_reducer(fn(_, _, resolved) {
      head.ResolvedHead(
        ..resolved,
        title: option.map(resolved.title, fn(t) { "[REDUCED] " <> t }),
      )
    })
    |> component.with_view(fn(_ctx, _m, _p) {
      component.child_with(
        feature.provider(),
        registry,
        component.child_options("fp")
          |> component.with_slots([
            #(
              "default",
              component.child_with(
                consumer,
                Nil,
                component.child_options("c")
                  |> component.with_slots([
                    #("extra", component.child_plain(slot_child, "s", Nil)),
                  ]),
              ),
            ),
          ]),
      )
    })

  let ssr = server.render_to_html(root_app, Nil)
  ssr.head.title |> should.equal(Some("[REDUCED] Base"))
  string.contains(ssr.html, "BANNER:Welcome") |> should.be_true
  string.contains(ssr.html, "LAZY_OK:Ready") |> should.be_true
  string.contains(ssr.html, "FAILED_LAZY_FALLBACK") |> should.be_true
  string.contains(ssr.html, "IN_HL_SLOT") |> should.be_true

  let container = mount_ssr_doc(ssr)
  let ssr_slot_path =
    dom_get_attr(dom_query(container, "#in-hl-slot"), "data-path")
  let banner_before = dom_query(container, "#reg-banner")

  // Hydrate via `hydrate.hydrate_by_id`!
  let assert Ok(root) =
    hydrate.hydrate_by_id(root_app, Nil, "app", ssr.state_json)
  lui.is_adopted(root) |> should.be_true
  lui.current_head(root).title |> should.equal(Some("[REDUCED] Base"))
  dom_title() |> should.equal("[REDUCED] Base")
  dom_same(banner_before, dom_query(container, "#reg-banner"))
  |> should.be_true

  // Slot path inside Headless matches identically between SSR and client runtime!
  let client_slot_path =
    dom_get_attr(dom_query(container, "#in-hl-slot"), "data-path")
  client_slot_path |> should.equal(ssr_slot_path)

  lui.dispose(root)
}
