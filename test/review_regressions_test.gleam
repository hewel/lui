@target(javascript)
import gleam/dict
@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/json
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import lui
@target(javascript)
import lui/codec
@target(javascript)
import lui/command
@target(javascript)
import lui/component
@target(javascript)
import lui/feature
@target(javascript)
import lui/head
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host.{type DomNode}
@target(javascript)
import lui/html/hydrate
@target(javascript)
import lui/html/server
@target(javascript)
import lui/internal/attribute
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/internal/instance
@target(javascript)
import lui/internal/kernel
@target(javascript)
import lui/query
@target(javascript)
import lui/renderer
@target(javascript)
import lui/route
@target(javascript)
import lui/router
@target(javascript)
import lui/step
@target(javascript)
import lui/subscription
@target(javascript)
import lui/testing/play
@target(javascript)
import lui/view
@target(javascript)
import lui/virtualizer

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_fresh_document")
fn install_document(
  html: String,
  body: String,
  head: String,
  content: String,
) -> DomNode

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_inner_html")
fn inner_html(node: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_attr")
fn attr(node: DomNode, name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "has_attr")
fn has_attr(node: DomNode, name: String) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "same_dom_node")
fn same_node(a: DomNode, b: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_click")
fn click(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_ctrl_click")
fn ctrl_click(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_input")
fn input(node: DomNode, value: String) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_value")
fn input_value(node: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "define_custom_element")
fn define_custom_element(tag: String, light_dom: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_head_html")
fn head_html() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_document_title")
fn document_title() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_html_attr")
fn html_attr(name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_body_attr")
fn body_attr(name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_scroll")
fn scroll(node: DomNode) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "listener_count")
fn listener_count(node: DomNode, event: String) -> Int

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "namespace_uri")
fn namespace_uri(node: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_history")
fn install_history() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_history_at")
fn install_history_at(initial_url: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_push_native_pop")
fn history_push_native_pop(url: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "scroll_log")
fn scroll_log() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "clear_scroll_log")
fn clear_scroll_log() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "document_click_listener_count")
fn document_click_listener_count() -> Int

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_turn")
fn history_turn() -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "fail_next_history_go")
fn fail_next_history_go() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_push_foreign")
fn history_push_foreign(url: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_state_stamp")
fn history_state_stamp() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_current_pathname")
fn history_current_pathname() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_null_proto")
fn throw_null_proto() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_error")
fn throw_error(message: String) -> a

@target(javascript)
fn client_with_clock(now: fn() -> Int) -> query.QueryClient {
  query.new_client_with_options(
    query.default_client_options() |> query.with_clock(now),
  )
}

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_selected")
fn option_selected(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "set_option_selected")
fn set_option_selected(node: DomNode, selected: Bool) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_href")
fn prop_href(node: DomNode) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "upgrade_custom_element_around")
fn upgrade_custom_element_around(
  tag: String,
  class_name: String,
  prepend_html: String,
  between_html: String,
  append_html: String,
) -> Nil

@target(javascript)
fn by_id(id: String) -> DomNode {
  browser_host.get_element_by_id(id) |> should.be_some
}

@target(javascript)
fn send(root: renderer.MountedRoot(msg), msg: msg) -> Nil {
  renderer.send(root, msg)
  renderer.flush_sync(root)
}

@target(javascript)
fn static_view(name: String, render: fn(props) -> view.Node(Nil)) {
  component.new(
    name: name,
    init: fn(_: props) { step.stay(Nil) },
    update: fn(_, _, _) { step.stay(Nil) },
    view: fn(_, _, props) { render(props) },
  )
}

// 1. Attribute, URL, and head-link validation

@target(javascript)
pub fn ssr_rejects_invalid_attribute_style_and_tag_names_test() {
  let invalid = [
    "data-bad space", "data-bad\tname", "data-bad\"name", "data-bad'name",
    "data-bad=name", "data-bad/name", "data-bad>name", "data-bad<name",
    "data-bad`name", "data-bad\u{0001}name",
  ]
  let box =
    static_view("AttributeNames", fn(_) {
      use node, name <- list.fold(
        invalid,
        html.div([html.text("kept")])
          |> html.attr("data-valid", "yes")
          |> html.style("color", "red")
          |> html.style("--theme", "dark")
          |> html.style("color;background", "discard")
          |> html.style("margin:left", "discard"),
      )
      node |> html.attr(name, "discard") |> html.style(name, "discard")
    })
  server.render_to_html(box, Nil).html
  |> should.equal(
    "<div data-valid=\"yes\" style=\"color:red;--theme:dark\">kept</div>",
  )

  let tagged =
    static_view("TagName", fn(tag) { html.el(tag, []) })
    |> component.with_on_error(html.text)
  list.each(
    ["div invalid", "div/", "div=", "div\"", "div>", "div\u{0001}"],
    fn(tag) {
      server.render_to_html(tagged, tag).html
      |> should.equal(view_error_html(tag))
    },
  )
}

@target(javascript)
fn view_error_html(tag: String) -> String {
  // The SSR error reaches the public boundary and is escaped as fallback text.
  "Invalid tag name: "
  <> case tag {
    "div>" -> "div&gt;"
    _ -> tag
  }
}

@target(javascript)
pub fn blocked_href_is_absent_on_ssr_mount_and_update_test() {
  let link =
    component.new(
      name: "UrlAttribute",
      init: step.stay,
      update: fn(_, url, _) { step.stay(url) },
      view: fn(_, url, _) {
        html.a([html.text("read")]) |> html.id("url") |> html.attr("HREF", url)
      },
    )
  list.each(
    [
      "javascript:alert(1)", " \tJaVa\nScRiPt:alert(1)\r ",
      "\u{007f} Vb\tScRiPt:alert(1) ",
    ],
    fn(blocked) {
      server.render_to_html(link, blocked).html
      |> should.equal("<a id=\"url\">read</a>")
      let container = install_document("", "", "", "")
      let root = lui.mount(link, blocked, container)
      let node = by_id("url")
      has_attr(node, "HREF") |> should.be_false
      has_attr(node, "href") |> should.be_false
      send(root, "/read")
      attr(node, "HREF") |> should.equal("/read")
      send(root, blocked)
      same_node(node, by_id("url")) |> should.be_true
      has_attr(node, "HREF") |> should.be_false
      has_attr(node, "href") |> should.be_false
      lui.dispose(root)
    },
  )
}

@target(javascript)
pub fn head_links_filter_unsafe_targets_and_extra_attributes_test() {
  let unsafe = " \tJaVa\nScRiPt:alert(1) "
  let extras = [
    #("rEL", "alternate"),
    #("HREF", "/override"),
    #("DATA-EUI", "override"),
    #("bad attr", "discard"),
    #("sRC", unsafe),
    #("media", "print"),
  ]
  let entries = [
    head.Link("preload", unsafe, [], Some("blocked")),
    head.Link("stylesheet", "/app.css", extras, Some("sheet")),
  ]
  let safe_link =
    head.LinkTag("link key:sheet", "stylesheet", "/app.css", [
      #("media", "print"),
    ])
  head.fold_head(entries).links |> should.equal([safe_link])
  let expected =
    "<link rel=\"stylesheet\" href=\"/app.css\" media=\"print\" data-eui=\"link key:sheet\">"
  let app =
    component.logic(
      name: "LinkHead",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, _) { step.stay(Nil) },
    )
    |> component.with_head(fn(_, _) { entries })
    |> component.with_view(fn(_, _, _) { html.empty() })
  let serialized =
    server.render_head_markup(server.render_to_html(app, Nil).head).head_html
  serialized |> should.equal(expected)
  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  renderer.head(root).links |> should.equal([safe_link])
  let assert Some(link) = browser_host.query_selector("link")
  attr(link, "href") |> should.equal("/app.css")
  attr(link, "media") |> should.equal("print")
  lui.dispose(root)

  // ResolvedHead is public: callers can bypass folding and go straight to either host.
  let raw =
    head.ResolvedHead(..head.empty_resolved(), links: [
      head.LinkTag("blocked", "preload", unsafe, []),
      head.LinkTag(..safe_link, attrs: extras),
    ])
  let serialized = server.render_head_markup(raw).head_html
  serialized |> should.equal(expected)
  let host = browser_host.make_host(container)
  host.apply_head(raw)
  head_html()
  |> should.equal(
    "<link data-eui=\"link key:sheet\" rel=\"stylesheet\" href=\"/app.css\" media=\"print\">",
  )
  host.dispose_host()
}

// 2. Sync feature identity and reactive provider updates

@target(javascript)
type ModelA {
  ModelA(count: Int)
}

@target(javascript)
type ModelB {
  ModelB(label: String, count: Int)
}

@target(javascript)
pub fn feature_swap_replaces_incompatible_model_and_disposes_previous_impl_test() {
  let key = feature.define("counter")
  let cleaned = ffi.vec_new()
  let impl_a =
    component.logic(
      name: "ImplA",
      init: fn(_: String) { step.stay(ModelA(1)) },
      update: fn(_ctx, model, _msg: Nil) { step.stay(ModelA(model.count + 1)) },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("implementation-a", "", fn(_) {
        fn() { ffi.vec_push(cleaned, "A") }
      })
    })
    |> component.with_view(fn(_, model, label) {
      html.button([
        html.text("A:" <> label <> ":" <> int.to_string(model.count)),
      ])
      |> html.id("counter")
      |> html.on_click(Nil)
    })
  let impl_b =
    component.logic(
      name: "ImplB",
      init: fn(label) { step.stay(ModelB(label, 40)) },
      update: fn(_ctx, model, _msg: Nil) {
        step.stay(ModelB(..model, count: model.count + 2))
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("implementation-b", "", fn(_) {
        fn() { ffi.vec_push(cleaned, "B") }
      })
    })
    |> component.with_view(fn(_, model, _) {
      html.button([
        html.text("B:" <> model.label <> ":" <> int.to_string(model.count)),
      ])
      |> html.id("counter")
      |> html.on_click(Nil)
    })
  let registry_a = feature.provide(feature.empty(), key, impl_a)
  let registry_b = feature.provide(registry_a, key, impl_b)
  let reader =
    component.logic(
      name: "FeatureReader",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _, _) {
      feature.render_plain(ctx, key, "same-child-key", "fixed", fn() {
        html.text("missing")
      })
    })
  let app =
    component.logic(
      name: "FeatureScope",
      init: step.stay,
      update: fn(_, _, registry) { step.stay(registry) },
    )
    |> feature.with_dynamic_features(fn(registry, _) { registry })
    |> component.with_view(fn(_, _, _) {
      component.child_plain(reader, "reader", Nil)
    })
  let ssr_a = server.render_to_html(app, registry_a).html
  let ssr_b = server.render_to_html(app, registry_b).html
  ssr_a |> should.equal("<button id=\"counter\">A:fixed:1</button>")
  ssr_b |> should.equal("<button id=\"counter\">B:fixed:40</button>")

  let container = install_document("", "", "", "")
  let root = lui.mount(app, registry_a, container)
  inner_html(container) |> should.equal(ssr_a)
  let old_button = by_id("counter")
  let _ = click(old_button)
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("A:fixed:2")
  send(root, registry_b)
  inner_html(container) |> should.equal(ssr_b)
  ffi.vec_to_list(cleaned) |> should.equal(["A"])
  let new_button = by_id("counter")
  same_node(old_button, new_button) |> should.be_false
  let _ = click(new_button)
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("B:fixed:42")
  lui.dispose(root)
  ffi.vec_to_list(cleaned) |> should.equal(["A", "B"])
}

// 3. Router stack keep-alive from a cold engine

@target(javascript)
type Page {
  Home
  Detail(Int)
  Unroutable
}

@target(javascript)
fn routes() -> route.Route(Page) {
  route.one_of([
    route.map(route.root(), fn(_) { Home }, fn(page) {
      case page {
        Home -> Some(Nil)
        _ -> None
      }
    }),
    route.map(route.lit("items") |> route.slash_int("id"), Detail, fn(page) {
      case page {
        Detail(id) -> Some(id)
        _ -> None
      }
    }),
  ])
}

@target(javascript)
pub fn cold_render_stack_parks_restores_and_evicts_screen_instances_test() {
  // The JS engine registry is module-global, not reset by mounting a new root.
  // Restore its startup state regardless of which keep-alive tests ran first.
  let assert Ok(js_null) = ffi.json_parse("null")
  ffi.register_ka_engine(js_null, js_null, js_null, js_null)

  let routes = routes()
  let nav = router.memory(routes, "/", Home)
  let cleaned = ffi.vec_new()
  let screen =
    component.new(
      name: "StackScreen",
      init: fn(page) {
        step.stay(0)
        |> step.run(
          command.task_cancellable("screen lifetime", fn(_, _) {
            fn() { ffi.vec_push(cleaned, page) }
          }),
        )
      },
      update: fn(count, _msg: Nil, _) { step.stay(count + 1) },
      view: fn(_, count, page) {
        let label = case page {
          Home -> "home"
          Detail(id) -> int.to_string(id)
          Unroutable -> "unroutable"
        }
        html.button([html.text(label <> ":" <> int.to_string(count))])
        |> html.id("screen")
        |> html.on_click(Nil)
      },
    )
  let app =
    component.logic(
      name: "StackRoot",
      init: fn(_: Nil) { step.stay(router.stack_init(Home)) },
      update: fn(_ctx, stack, location) {
        step.stay(router.stack_follow(routes, stack, location))
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.subscription(nav, fn(loc) { loc })
    })
    |> component.with_view(fn(_, stack, _) {
      router.render_stack(stack, fn(entry) {
        component.child_plain(screen, int.to_string(entry.id), entry.route)
      })
    })
  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  let home_button = by_id("screen")
  let _ = click(home_button)
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("home:1")

  router.push(nav, Detail(1)) |> should.equal(Ok(router.Navigated))
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("1:0")
  ffi.vec_to_list(cleaned) |> should.equal([])
  router.push(nav, Detail(2)) |> should.equal(Ok(router.Navigated))
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("2:0")
  router.replace(nav, Detail(3)) |> should.equal(Ok(router.Navigated))
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("3:0")
  ffi.vec_to_list(cleaned) |> should.equal([Detail(2)])

  router.go(nav, -2) |> should.equal(Ok(router.Navigated))
  lui.flush_sync(root)
  browser_host.text_content(container) |> should.equal("home:1")
  same_node(home_button, by_id("screen")) |> should.be_true
  let assert [Detail(2), first, second] = ffi.vec_to_list(cleaned)
  {
    first == Detail(1)
    && second == Detail(3)
    || first == Detail(3)
    && second == Detail(1)
  }
  |> should.be_true
  lui.dispose(root)
  ffi.vec_to_list(cleaned) |> should.equal([Detail(2), first, second, Home])
  router.dispose(nav)
}

// 4. Hydration adoption and state recovery

@target(javascript)
pub fn hydration_removes_stale_server_disabled_attribute_in_place_test() {
  let button =
    static_view("DisabledButton", fn(disabled) {
      html.button([html.text("Continue")])
      |> html.id("continue")
      |> html.disabled(disabled)
    })
  let ssr = server.render_to_html(button, True)
  let container = install_document("", "", "", ssr.html)
  let before = by_id("continue")
  has_attr(before, "disabled") |> should.be_true
  let root = hydrate.hydrate(button, False, container, ssr.state_json)
  same_node(before, by_id("continue")) |> should.be_true
  has_attr(before, "disabled") |> should.be_false
  lui.dispose(root)
}

@target(javascript)
pub fn hydration_preserves_custom_element_owned_light_dom_and_attributes_test() {
  let widget =
    static_view("CustomWidget", fn(server_side) {
      let owned = html.span([html.text("declared")]) |> html.id("declared")
      let el =
        html.custom_element("my-widget", case server_side {
          True -> [
            owned,
            html.span([html.text("SSRed extra")]) |> html.id("ssr-extra"),
          ]
          False -> [owned]
        })
        |> html.id("widget")
      case server_side {
        True -> html.attr(el, "data-widget-state", "server")
        False -> el
      }
    })
  let ssr = server.render_to_html(widget, True)
  let container = install_document("", "", "", ssr.html)
  define_custom_element(
    "my-widget",
    "<span id=\"upgrade-extra\">upgraded</span>",
  )
  let before = by_id("widget")
  let ssr_extra = by_id("ssr-extra")
  let upgrade_extra = by_id("upgrade-extra")
  let root = hydrate.hydrate(widget, False, container, ssr.state_json)
  same_node(before, by_id("widget")) |> should.be_true
  same_node(ssr_extra, by_id("ssr-extra")) |> should.be_true
  same_node(upgrade_extra, by_id("upgrade-extra")) |> should.be_true
  attr(before, "data-widget-state") |> should.equal("server")
  browser_host.text_content(before)
  |> should.equal("declaredSSRed extraupgraded")
  lui.dispose(root)
}

@target(javascript)
pub fn hydration_preserves_dirty_input_until_model_writes_a_new_value_test() {
  let field =
    component.simple(
      name: "ControlledField",
      init: fn() { step.stay("baseline") },
      update: fn(_, next) { step.stay(next) },
      view: fn(_, value) {
        html.input() |> html.id("field") |> html.value(value)
      },
    )
  let ssr = server.render_to_html(field, Nil)
  let container = install_document("", "", "", ssr.html)
  let before = by_id("field")
  input_value(before) |> should.equal("baseline")
  let _ = input(before, "typed before hydration")
  let root = hydrate.hydrate(field, Nil, container, ssr.state_json)
  same_node(before, by_id("field")) |> should.be_true
  input_value(before) |> should.equal("typed before hydration")
  send(root, "new model value")
  input_value(before) |> should.equal("new model value")
  send(root, "baseline")
  input_value(before) |> should.equal("baseline")
  lui.dispose(root)
}

@target(javascript)
pub fn hydration_without_a_codec_reports_saved_state_and_uses_init_props_test() {
  let app_logic =
    component.logic(
      name: "SavedCounter",
      init: step.stay,
      update: fn(_ctx, count, _msg: Nil) { step.stay(count + 1) },
    )
  let render = fn(_, count, _) {
    html.span([html.text(int.to_string(count))]) |> html.id("saved")
  }
  let app = app_logic |> component.with_view(render)
  let server_codec =
    codec.json(
      encode: fn(count) {
        json.array([json.int(count), json.string("wire format")], of: fn(x) {
          x
        })
      },
      decode: decode.failure(0, "the client has no decoder"),
    )
  let server_app =
    app_logic
    |> component.with_state_codec(server_codec)
    |> component.with_view(render)
  let ssr = server.render_to_html(server_app, 99)
  let container = install_document("", "", "", ssr.html)
  let before = by_id("saved")
  let errors = ffi.vec_new()
  let diagnostics = ffi.vec_new()
  let opts =
    hydrate.default_options()
    |> hydrate.with_state_json(ssr.state_json)
    |> hydrate.with_on_error(fn(path, phase, error) {
      ffi.vec_push(errors, #(path, phase, error))
    })
    |> hydrate.with_codec_diagnostic(fn(diag) {
      ffi.vec_push(diagnostics, diag)
    })
  let root = hydrate.hydrate_with(app, 7, container, opts)
  let assert [#(path, "hydrate_decode", error)] = ffi.vec_to_list(errors)
  path |> should.equal("SavedCounter[]")
  error |> should.equal("missing codec")
  let assert [
    codec.CodecDiagnostic(phase: codec.Decode, message: "missing codec", ..),
  ] = ffi.vec_to_list(diagnostics)
  same_node(before, by_id("saved")) |> should.be_true
  browser_host.text_content(container) |> should.equal("7")
  send(root, Nil)
  browser_host.text_content(container) |> should.equal("8")
  lui.dispose(root)
}

// 5. Error boundaries and scheduler containment

@target(javascript)
pub fn failed_lazy_child_without_error_fallback_disappears_and_keeps_siblings_live_test() {
  let reject = ffi.new_ref(None)
  let lazy =
    component.lazy_load("OfflineChild", fn(_, fail) {
      ffi.set_ref(reject, Some(fail))
    })
  let errors = ffi.vec_new()
  let app =
    component.simple(
      name: "LazyBoundary",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.stay(count + 1) },
      view: fn(_, count) {
        html.div([
          component.lazy_child_with(
            lazy,
            Nil,
            component.child_options("")
              |> component.with_loading(fn() { html.text("loading") }),
          ),
          html.span([html.text(int.to_string(count))]),
        ])
      },
    )
  let p =
    play.mount_with(
      app,
      Nil,
      renderer.default_mount_options()
        |> renderer.with_on_error(fn(_, phase, error) {
          ffi.vec_push(errors, #(phase, error))
        }),
    )
  play.text(p) |> should.equal("loading0")
  let assert Some(fail) = ffi.get_ref(reject)
  fail("offline")
  play.flush(p)
  play.text(p) |> should.equal("0")
  ffi.vec_to_list(errors) |> should.equal([#("lazy", "offline")])
  play.send(p, Nil)
  play.text(p) |> should.equal("1")
  play.dispose(p)
}

@target(javascript)
pub fn throwing_props_comparator_is_contained_and_later_dispatches_flush_test() {
  let errors = ffi.vec_new()
  let child =
    component.logic(
      name: "ComparatorChild",
      init: fn(_: String) { step.stay(Nil) },
      update: fn(_, _, _) { step.stay(Nil) },
    )
    |> component.with_props_equal(fn(_, _) { throw_error("comparison failed") })
    |> component.with_view(fn(_, _, label) { html.text(label) })
    |> component.with_on_error(fn(error) { html.text("caught: " <> error) })
  let app =
    component.simple(
      name: "ComparatorRoot",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.stay(count + 1) },
      view: fn(_, count) {
        html.div([
          component.child_plain(child, "faulty", case count {
            0 -> "initial"
            _ -> "changed"
          }),
          html.button([html.text(" sibling:" <> int.to_string(count))])
            |> html.id("tick")
            |> html.on_click(Nil),
        ])
      },
    )
  let p =
    play.mount_with(
      app,
      Nil,
      renderer.default_mount_options()
        |> renderer.with_on_error(fn(_, phase, error) {
          ffi.vec_push(errors, #(phase, error))
        }),
    )
  play.text(p) |> should.equal("initial sibling:0")
  let assert Ok(True) = play.click_by_id(p, "tick")
  play.text(p) |> should.equal("caught: comparison failed sibling:1")
  let assert Ok(True) = play.click_by_id(p, "tick")
  play.text(p) |> should.equal("caught: comparison failed sibling:2")
  ffi.vec_to_list(errors)
  |> should.equal([#("props_equal", "comparison failed")])
  play.dispose(p)
}

// 6. Query cancellation, reentrancy, and overlapping writes

@target(javascript)
fn held_query() {
  let started = ffi.vec_new()
  let cancelled = ffi.vec_new()
  let def =
    query.define(
      name: "reports",
      key_fn: fn(key) { key },
      fetch: fn(key, resolve) {
        let resolve: fn(Result(String, String)) -> Nil = resolve
        ffi.vec_push(started, #(key, resolve))
        fn() { ffi.vec_push(cancelled, key) }
      },
    )
    |> query.with_tags(["dashboard"])
    |> query.with_stale_ms(1000)
  #(def, started, cancelled)
}

@target(javascript)
pub fn superseded_query_fetch_settles_both_command_waiters_test() {
  let client = client_with_clock(fn() { 10 })
  let #(def, started, cancelled) = held_query()
  let plain = ffi.vec_new()
  let typed = ffi.vec_new()
  let fail = fn(error) { throw_error(error) }
  let assert command.Task(run: run_plain, ..) =
    query.fetch_command(client, def, "one", fn(value) { value })
  let assert command.Task(run: run_typed, ..) =
    query.fallible_fetch_command(client, def, "one")
    |> command.match(Ok, Error)
  let _ = run_plain(fn(value) { ffi.vec_push(plain, value) }, fail)
  let _ = run_typed(fn(value) { ffi.vec_push(typed, value) }, fail)
  let assert [#("one", old_resolve)] = ffi.vec_to_list(started)
  ffi.vec_to_list(plain) |> should.equal([])
  ffi.vec_to_list(typed) |> should.equal([])

  let refetched = ffi.vec_new()
  let _ =
    query.refetch(client, def, "one", fn(outcome) {
      ffi.vec_push(refetched, outcome)
    })
  ffi.vec_to_list(cancelled) |> should.equal(["one"])
  ffi.vec_to_list(plain) |> should.equal([None])
  ffi.vec_to_list(typed) |> should.equal([Some(Error(query.FetchCancelled))])
  let assert [_, #("one", new_resolve)] = ffi.vec_to_list(started)
  old_resolve(Ok("obsolete"))
  new_resolve(Ok("fresh"))
  ffi.vec_to_list(plain) |> should.equal([None])
  ffi.vec_to_list(typed) |> should.equal([Some(Error(query.FetchCancelled))])
  ffi.vec_to_list(refetched) |> should.equal([Ok("fresh")])
  query.dispose(client)
}

@target(javascript)
pub fn subscriber_removing_query_during_notification_prevents_stale_fetch_test() {
  let client = client_with_clock(fn() { 10 })
  let #(def, started, _) = held_query()
  let subscribe_and_remove = fn(key) {
    query.subscribe(client, def, key, fn(state) {
      case query.is_waiting(state) {
        True -> query.remove_data(client, def, key)
        False -> Nil
      }
    })
  }
  let stop_initial = subscribe_and_remove("initial")
  query.has_key(client, query.cache_key(def, "initial")) |> should.be_false
  ffi.vec_to_list(started) |> should.equal([])

  let _ = query.set_data(client, def, "cached", "cached value")
  let stop_cached = subscribe_and_remove("cached")
  query.has_key(client, query.cache_key(def, "cached")) |> should.be_true
  query.invalidate_entry(client, def, "cached")
  query.has_key(client, query.cache_key(def, "cached")) |> should.be_false
  ffi.vec_to_list(started) |> should.equal([])
  stop_initial()
  stop_cached()
  query.dispose(client)
}

@target(javascript)
pub fn stale_optimistic_rollback_preserves_newer_writes_and_fetch_results_test() {
  let client = client_with_clock(fn() { 10 })
  let #(def, started, _) = held_query()
  let _ = query.set_data(client, def, "one", "old")
  let first = query.set_data(client, def, "one", "draft")
  let second = query.update_data(client, def, "one", fn(_) { "saved" })
  query.rollback(first)
  query.value(query.peek(client, def, "one")) |> should.equal(Some("saved"))

  let _ = query.refetch(client, def, "one", fn(_) { Nil })
  let assert [#("one", resolve)] = ffi.vec_to_list(started)
  resolve(Ok("server revision"))
  query.rollback(second)
  query.peek(client, def, "one")
  |> should.equal(query.Success("server revision", False, 10))
  query.dispose(client)
}

@target(javascript)
pub fn overlapping_invalidation_keys_cancel_and_refetch_each_match_once_test() {
  let client = client_with_clock(fn() { 10 })
  let #(def, started, cancelled) = held_query()
  let stop_one = query.subscribe(client, def, "one", fn(_) { Nil })
  let stop_two = query.subscribe(client, def, "two", fn(_) { Nil })
  let assert [#("one", old_one), #("two", old_two)] = ffi.vec_to_list(started)
  let exact = query.cache_key(def, "one")
  query.invalidate_keys(client, [
    exact,
    "reports",
    "q:reports:*",
    "tag:dashboard",
    exact,
  ])
  ffi.vec_to_list(cancelled)
  |> list.sort(by: string.compare)
  |> should.equal(["one", "two"])
  let assert [_, _, third, fourth] = ffi.vec_to_list(started)
  let restarted = [third, fourth]
  list.map(restarted, fn(run) { run.0 })
  |> list.sort(by: string.compare)
  |> should.equal(["one", "two"])
  old_one(Ok("stale"))
  old_two(Ok("stale"))
  list.each(restarted, fn(run) { run.1(Ok("fresh:" <> run.0)) })
  query.value(query.peek(client, def, "one")) |> should.equal(Some("fresh:one"))
  query.value(query.peek(client, def, "two")) |> should.equal(Some("fresh:two"))
  stop_one()
  stop_two()
  query.dispose(client)
}

// 7. Native history and fallible printing

@target(javascript)
pub fn native_history_traversal_blocks_undo_echo_and_publishes_failed_undo_test() {
  let _ = install_document("", "", "", "")
  install_history()
  let assert Ok(nav) =
    router.make(routes(), router.browser_history(), Unroutable)
  let published = ffi.vec_new()
  let unlisten =
    router.listen(nav, fn(loc) {
      ffi.vec_push(published, #(loc.action, loc.route))
    })
  router.current(nav).route |> should.equal(Home)
  router.push(nav, Detail(1)) |> should.equal(Ok(router.Navigated))
  router.push(nav, Detail(2)) |> should.equal(Ok(router.Navigated))
  router.replace(nav, Detail(3)) |> should.equal(Ok(router.Navigated))
  router.current_browser_url() |> should.equal("/items/3")
  router.current(nav).index |> should.equal(2)
  history_turn() |> should.be_false

  router.back(nav) |> should.equal(Ok(router.Requested))
  router.current(nav).route |> should.equal(Detail(3))
  history_turn() |> should.be_true
  router.current(nav).route |> should.equal(Detail(1))
  router.forward(nav) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  router.current(nav).route |> should.equal(Detail(3))
  router.go(nav, -2) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  router.current(nav).route |> should.equal(Home)
  router.go(nav, 2) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  let at_three = router.current(nav)
  at_three.route |> should.equal(Detail(3))
  let before_block = ffi.vec_to_list(published)
  before_block
  |> should.equal([
    #(router.NavPush, Detail(1)),
    #(router.NavPush, Detail(2)),
    #(router.NavReplace, Detail(3)),
    #(router.NavPop, Detail(1)),
    #(router.NavPop, Detail(3)),
    #(router.NavPop, Home),
    #(router.NavPop, Detail(3)),
  ])

  let attempts = ffi.vec_new()
  let unblock =
    router.block(nav, "dirty form", fn(attempt) {
      ffi.vec_push(attempts, attempt)
    })
  router.back(nav) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  router.current_browser_url() |> should.equal("/items/1")
  router.current(nav) |> should.equal(at_three)
  history_turn() |> should.be_true
  router.current_browser_url() |> should.equal("/items/3")
  router.current(nav) |> should.equal(at_three)
  ffi.vec_to_list(published) |> should.equal(before_block)
  ffi.vec_to_list(attempts) |> should.equal([router.AttemptGo(1)])

  router.back(nav) |> should.equal(Ok(router.Requested))
  fail_next_history_go()
  history_turn() |> should.be_true
  history_turn() |> should.be_false
  ffi.vec_to_list(attempts)
  |> should.equal([router.AttemptGo(1), router.AttemptGo(1)])
  let actual = router.current(nav)
  actual.url |> should.equal(router.current_browser_url())
  actual.route |> should.equal(Detail(1))
  actual.action |> should.equal(router.NavPop)
  ffi.vec_to_list(published)
  |> should.equal(list.append(before_block, [#(router.NavPop, Detail(1))]))
  unblock()
  unlisten()
  router.dispose(nav)
}

@target(javascript)
pub fn unprintable_routes_never_navigate_to_the_base_url_test() {
  let routes = route.set_base(routes(), "/app")
  route.print_url(routes, Unroutable)
  |> should.equal(Error(route.NoMatchingEncoder))
  route.print_path(routes, Unroutable)
  |> should.equal(Error(route.NoMatchingEncoder))
  let expected = Error(router.Unprintable(route.NoMatchingEncoder))
  router.link_href(routes, Unroutable) |> should.equal(expected)
  let nav = router.memory(routes, "/app/items/1", Home)
  let before = router.current(nav)
  router.push(nav, Unroutable)
  |> should.equal(Error(router.Unprintable(route.NoMatchingEncoder)))
  router.replace(nav, Unroutable)
  |> should.equal(Error(router.Unprintable(route.NoMatchingEncoder)))
  router.current(nav) |> should.equal(before)
  router.back(nav) |> should.equal(Ok(router.Blocked))
  router.current(nav) |> should.equal(before)
  router.dispose(nav)
}

// 8. Prepared virtualizer geometry and pending scroll

@target(javascript)
fn measured_model() -> virtualizer.Model {
  virtualizer.init(1, 2.0, False)
  |> virtualizer.on_measured(0, [#(0, 10.0), #(1, 30.0)])
}

@target(javascript)
pub fn prepared_measured_layout_is_reusable_until_measurements_change_test() {
  let model = measured_model()
  let layout = virtualizer.prepare_for_model(model, 5, 99.0)
  let total = virtualizer.prepared_total_size(layout)
  total |> should.equal(108.0)
  let scrolled =
    list.fold(
      [
        #(0.0, virtualizer.VirtualItem(0, 0, 0, 0.0, 10.0, 10.0)),
        #(14.0, virtualizer.VirtualItem(1, 1, 0, 12.0, 30.0, 42.0)),
        #(46.0, virtualizer.VirtualItem(2, 2, 0, 44.0, 20.0, 64.0)),
        #(68.0, virtualizer.VirtualItem(3, 3, 0, 66.0, 20.0, 86.0)),
      ],
      model,
      fn(model, row) {
        let #(offset, item) = row
        let next = virtualizer.on_scroll(model, offset, 8.0, total)
        let plan = virtualizer.plan_with_layout(layout, next, 0)
        #(plan.first_visible, plan.last_visible, plan.items)
        |> should.equal(#(item.index, item.index, [item]))
        next
      },
    )
  let measured = virtualizer.on_measured(scrolled, scrolled.epoch, [#(1, 50.0)])
  // A prepared snapshot is independent of subsequent measurements; reprepare explicitly.
  virtualizer.plan_with_layout(layout, measured, 0).items
  |> should.equal([virtualizer.VirtualItem(3, 3, 0, 66.0, 20.0, 86.0)])
  let refreshed = virtualizer.prepare_for_model(measured, 5, 99.0)
  let plan = virtualizer.plan_with_layout(refreshed, measured, 0)
  #(plan.total_size, plan.first_visible, plan.last_visible, plan.items)
  |> should.equal(
    #(158.0, 2, 2, [virtualizer.VirtualItem(2, 2, 0, 64.0, 30.0, 94.0)]),
  )
}

@target(javascript)
pub fn pending_scroll_uses_target_range_without_directional_lead_test() {
  let model = measured_model() |> virtualizer.on_scroll(8.0, 20.0, 108.0)
  model.lead |> should.equal(8.0)
  let layout = virtualizer.prepare_for_model(model, 5, 99.0)
  let pending = virtualizer.request_scroll(model, 2, virtualizer.AlignStart)
  let expected =
    virtualizer.Plan(
      epoch: 0,
      count: 5,
      lanes: 1,
      gap: 2.0,
      total_size: 108.0,
      items: [virtualizer.VirtualItem(2, 2, 0, 44.0, 20.0, 64.0)],
      before_size: 44.0,
      gaps: dict.new(),
      after_size: 44.0,
      first_visible: 2,
      last_visible: 2,
      at_start: False,
      at_end: False,
      target_scroll: Some(44.0),
    )
  virtualizer.plan(pending, 5, 99.0, 0) |> should.equal(expected)
  virtualizer.plan_with_layout(layout, pending, 0) |> should.equal(expected)
  let acknowledged = virtualizer.on_scroll(pending, 44.0, 20.0, 108.0)
  acknowledged.pending_scroll |> should.equal(None)
  virtualizer.plan_with_layout(layout, acknowledged, 0)
  |> should.equal(virtualizer.Plan(..expected, target_scroll: None))
}

// 9. Browser DOM and head lifecycle

@target(javascript)
pub fn nested_roots_dispatch_delegated_clicks_only_to_the_owning_root_test() {
  let outer =
    component.simple(
      name: "OuterRoot",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.stay(count + 1) },
      view: fn(_, count) {
        html.div([
          html.button([html.text(int.to_string(count))])
            |> html.id("outer-button")
            |> html.on_click(Nil),
          html.div([]) |> html.id("inner-root"),
        ])
      },
    )
  let inner =
    component.simple(
      name: "InnerRoot",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.stay(count + 1) },
      view: fn(_, count) {
        html.button([html.text(int.to_string(count))])
        |> html.id("inner-button")
        |> html.on_click(Nil)
      },
    )
  let container = install_document("", "", "", "")
  let outer_root = lui.mount(outer, Nil, container)
  let inner_root = lui.mount(inner, Nil, by_id("inner-root"))
  let _ = click(by_id("inner-button"))
  lui.flush_sync(inner_root)
  lui.flush_sync(outer_root)
  browser_host.text_content(by_id("inner-button")) |> should.equal("1")
  browser_host.text_content(by_id("outer-button")) |> should.equal("0")
  let _ = click(by_id("outer-button"))
  lui.flush_sync(outer_root)
  browser_host.text_content(by_id("outer-button")) |> should.equal("1")
  browser_host.text_content(by_id("inner-button")) |> should.equal("1")
  lui.dispose(inner_root)
  lui.dispose(outer_root)
}

@target(javascript)
pub fn browser_host_event_modes_replace_handlers_and_clear_direct_listeners_test() {
  let container = install_document("", "", "", "")
  let host = browser_host.make_host(container)
  let assert Some(set_record) = host.set_event_record
  let node = host.create_element("button")
  host.append_child(container, node)
  let calls = ffi.vec_new()
  let opts = view.default_event_options()
  let handled = renderer.EventDispatchResult(True, view.NeverPrevent, False)
  let log = fn(label) {
    ffi.vec_push(calls, label)
    handled
  }
  host.set_event(node, "click", opts, fn(_) { log("map click") })
  host.set_event(node, "scroll", opts, fn(_) { log("map scroll") })
  let _ = click(node)
  scroll(node)

  set_record(
    node,
    Some(
      renderer.HostEventRecord(
        event_names: ["click", "scroll"],
        dispatch: fn(name, _) { log("record " <> name) },
        options_for: fn(name) {
          case name {
            "click" | "scroll" -> Some(opts)
            _ -> None
          }
        },
      ),
    ),
    False,
  )
  // Stale map-mode remove_event must not detach a record-owned direct listener.
  host.remove_event(node, "scroll")
  listener_count(node, "scroll") |> should.equal(1)
  let _ = click(node)
  scroll(node)

  set_record(
    node,
    Some(
      renderer.HostEventRecord(
        event_names: ["click"],
        dispatch: fn(_, _) { log("record click only") },
        options_for: fn(name) {
          case name {
            "click" -> Some(opts)
            _ -> None
          }
        },
      ),
    ),
    False,
  )
  listener_count(node, "scroll") |> should.equal(0)
  let _ = click(node)
  scroll(node)

  host.set_event(node, "scroll", opts, fn(_) { log("new map scroll") })
  let _ = click(node)
  scroll(node)
  host.set_event(node, "click", opts, fn(_) { log("new map click") })
  let _ = click(node)
  host.clear_events(node)
  listener_count(node, "scroll") |> should.equal(0)
  let _ = click(node)
  scroll(node)
  ffi.vec_to_list(calls)
  |> should.equal([
    "map click",
    "map scroll",
    "record click",
    "record scroll",
    "record click only",
    "new map scroll",
    "new map click",
  ])
  host.dispose_host()
}

@target(javascript)
pub fn live_click_dispatches_static_then_payload_dependent_handler_test() {
  let app =
    component.simple(
      name: "LiveClick",
      init: fn() { step.stay("ready") },
      update: fn(_, msg) { step.stay(msg) },
      view: fn(_, model) {
        let button = html.button([html.text(model)]) |> html.id("live-click")
        case model {
          "ready" -> html.on_click(button, "static")
          _ ->
            html.on_click_with(button, fn(payload) {
              case payload {
                view.PointerPayload(..) -> Some("dynamic")
                _ -> None
              }
            })
        }
      },
    )
  let container = install_document("", "", "", "")
  let root = lui.mount_with(app, Nil, container, lui.default_mount_options())
  let button = by_id("live-click")
  let _ = click(button)
  lui.flush_sync(root)
  browser_host.text_content(button) |> should.equal("static")
  let _ = click(button)
  lui.flush_sync(root)
  browser_host.text_content(button) |> should.equal("dynamic")
  lui.dispose(root)
}

@target(javascript)
type ScrollMsg {
  Scrolled
  RemoveScroller
}

@target(javascript)
pub fn removing_scroller_detaches_direct_listener_before_root_disposal_test() {
  let calls = ffi.new_ref(0)
  let app =
    component.simple(
      name: "ScrollRoot",
      init: fn() { step.stay(True) },
      update: fn(visible, msg) {
        case msg {
          Scrolled -> {
            ffi.set_ref(calls, ffi.get_ref(calls) + 1)
            step.stay(visible)
          }
          RemoveScroller -> step.stay(False)
        }
      },
      view: fn(_, visible) {
        case visible {
          True ->
            html.div([])
            |> html.id("scroller")
            |> html.on_scroll(fn(_) { Some(Scrolled) })
          False -> html.text("removed")
        }
      },
    )
  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  let removed = by_id("scroller")
  listener_count(removed, "scroll") |> should.equal(1)
  scroll(removed)
  lui.flush_sync(root)
  ffi.get_ref(calls) |> should.equal(1)
  send(root, RemoveScroller)
  browser_host.get_element_by_id("scroller") |> should.be_none
  listener_count(removed, "scroll") |> should.equal(0)
  scroll(removed)
  lui.flush_sync(root)
  ffi.get_ref(calls) |> should.equal(1)
  lui.dispose(root)

  // Call the host's remove operation without the renderer's prior clear_events.
  let host = browser_host.make_host(container)
  let node = host.create_element("div")
  host.append_child(container, node)
  host.set_event(node, "scroll", view.default_event_options(), fn(_) {
    ffi.set_ref(calls, ffi.get_ref(calls) + 1)
    renderer.EventDispatchResult(True, view.NeverPrevent, False)
  })
  scroll(node)
  ffi.get_ref(calls) |> should.equal(2)
  host.remove_node(container, node)
  listener_count(node, "scroll") |> should.equal(0)
  scroll(node)
  ffi.get_ref(calls) |> should.equal(2)
  host.dispose_host()
}

@target(javascript)
pub fn svg_anchor_inherits_svg_but_foreign_object_children_are_html_test() {
  let app =
    static_view("SvgNamespaces", fn(_) {
      html.svg([
        html.a([html.text("SVG")])
          |> html.id("svg-link")
          |> html.attr("1data", "svg"),
        html.foreign_object([
          html.a([html.text("HTML")])
          |> html.id("html-link")
          |> html.attr("1data", "html"),
        ])
          |> html.id("foreign"),
      ])
    })
  // The numeric-leading attribute is accepted in HTML but rejected in SVG.
  let ssr = server.render_to_html(app, Nil)
  ssr.html
  |> should.equal(
    "<svg><a id=\"svg-link\">SVG</a><foreignObject id=\"foreign\"><a id=\"html-link\" 1data=\"html\">HTML</a></foreignObject></svg>",
  )
  let assert_namespaces = fn() {
    namespace_uri(by_id("svg-link"))
    |> should.equal("http://www.w3.org/2000/svg")
    namespace_uri(by_id("foreign"))
    |> should.equal("http://www.w3.org/2000/svg")
    namespace_uri(by_id("html-link"))
    |> should.equal("http://www.w3.org/1999/xhtml")
  }
  let _ = install_document("", "", "", ssr.html)
  assert_namespaces()
  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  assert_namespaces()
  has_attr(by_id("svg-link"), "1data") |> should.be_false
  attr(by_id("html-link"), "1data") |> should.equal("html")
  lui.dispose(root)
}

@target(javascript)
pub fn head_distinguishes_empty_and_absent_title_and_preserves_shell_classes_test() {
  let app =
    component.logic(
      name: "ManagedHead",
      init: fn(_: Nil) {
        step.stay([
          head.Title(""),
          head.HtmlClass("shell-html one"),
          head.BodyClass("shell-body one"),
        ])
      },
      update: fn(_ctx, _, entries) { step.stay(entries) },
    )
    |> component.with_head(fn(entries, _) { entries })
    |> component.with_view(fn(_, _, _) { html.empty() })
  let container =
    install_document(
      "class=\"shell-html\"",
      "class=\"shell-body\"",
      "<title>Shell title</title>",
      "",
    )
  let root = lui.mount(app, Nil, container)
  document_title() |> should.equal("")
  html_attr("class") |> should.equal("shell-html one")
  body_attr("class") |> should.equal("shell-body one")
  send(root, [head.HtmlClass("two"), head.BodyClass("two")])
  document_title() |> should.equal("Shell title")
  html_attr("class") |> should.equal("shell-html two")
  body_attr("class") |> should.equal("shell-body two")
  lui.dispose(root)
  document_title() |> should.equal("Shell title")
  html_attr("class") |> should.equal("shell-html")
  body_attr("class") |> should.equal("shell-body")
}

// 9. Joint-review P1 regression tests (history, select, query, custom elements, foreignObject)

@target(javascript)
pub fn browser_history_foreign_replace_and_push_mint_fresh_lineage_test() {
  let _ = install_document("", "", "", "")
  install_history()
  let r_table = routes()
  let assert Ok(r) = router.browser(r_table, Home)
  let _ = router.push(r, Detail(1))
  let stamped_item = history_state_stamp()
  // Insert an unstamped foreign entry, then push a stamped page after it.
  history_push_foreign("/foreign")
  let assert Ok(router.Navigated) = router.push(r, Detail(2))
  let stamped_after_foreign = history_state_stamp()
  // Pushing from an unstamped foreign entry must start a brand-new lineage at index 0.
  let assert Ok(#(lin1, _)) = string.split_once(stamped_item, on: "|")
  let assert Ok(#(lin2, _)) = string.split_once(stamped_after_foreign, on: "|")
  { lin1 != lin2 } |> should.be_true
  string.ends_with(stamped_after_foreign, "|0") |> should.be_true

  // Navigate back onto the unstamped foreign entry and take ownership via replace:
  // must mint a fresh lineage and key distinct from every prior stamped entry.
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  history_state_stamp() |> should.equal("")
  let assert Ok(router.Navigated) = router.replace(r, Home)
  let replaced_stamp = history_state_stamp()
  { replaced_stamp != "" } |> should.be_true
  { replaced_stamp != stamped_item } |> should.be_true
  { replaced_stamp != stamped_after_foreign } |> should.be_true
  let assert Ok(#(lin3, _)) = string.split_once(replaced_stamp, on: "|")
  { lin3 != lin1 && lin3 != lin2 } |> should.be_true
  router.dispose(r)
}

@target(javascript)
pub fn blocker_immediate_release_and_retry_keeps_browser_and_memory_synced_test() {
  // Browser adapter: immediate release + retry inside on_attempt must accept
  // the already-observed pop without issuing a second back traversal.
  let _ = install_document("", "", "", "")
  install_history()
  let r_table = routes()
  let assert Ok(br) = router.browser(r_table, Home)
  let assert Ok(router.Navigated) = router.push(br, Detail(1))
  let retry_result = ffi.new_ref(None)
  let release_ref = ffi.new_ref(fn() { Nil })
  let release =
    router.block(br, "confirm", fn(attempt) {
      ffi.get_ref(release_ref)()
      ffi.set_ref(retry_result, Some(router.retry(br, attempt)))
    })
  ffi.set_ref(release_ref, release)
  let assert Ok(router.Requested) = router.back(br)
  history_turn() |> should.be_true
  ffi.get_ref(retry_result) |> should.equal(Some(Ok(router.Navigated)))
  router.current(br).route |> should.equal(Home)
  history_current_pathname() |> should.equal("/")
  // No compensating history.go should remain queued.
  history_turn() |> should.be_false
  router.dispose(br)

  // Memory adapter: same immediate release + retry inside on_attempt.
  let mr = router.memory(r_table, "/", Home)
  let assert Ok(router.Navigated) = router.push(mr, Detail(1))
  let mem_retry = ffi.new_ref(None)
  let mem_release_ref = ffi.new_ref(fn() { Nil })
  let mem_release =
    router.block(mr, "confirm", fn(attempt) {
      ffi.get_ref(mem_release_ref)()
      ffi.set_ref(mem_retry, Some(router.retry(mr, attempt)))
    })
  ffi.set_ref(mem_release_ref, mem_release)
  router.back(mr) |> should.equal(Ok(router.Navigated))
  ffi.get_ref(mem_retry) |> should.equal(Some(Ok(router.Navigated)))
  router.current(mr).route |> should.equal(Home)
  router.dispose(mr)
}

@target(javascript)
pub fn hydration_select_untouched_edited_and_multiple_controls_test() {
  let picker =
    component.simple(
      name: "Picker",
      init: fn() { step.stay("two") },
      update: fn(_, next) { step.stay(next) },
      view: fn(_, selected_val) {
        html.select([
          html.option([html.text("One")])
            |> html.id("opt1")
            |> html.attr("value", "one"),
          html.option([html.text("Two")])
            |> html.id("opt2")
            |> html.attr("value", "two"),
          html.option([html.text("Three")])
            |> html.id("opt3")
            |> html.attr("value", "three"),
        ])
        |> html.id("picker")
        |> html.value(selected_val)
      },
    )

  // Case 1: Untouched single-select where browser auto-selects option 1 on parse,
  // while model controls value = "two". Must hydrate to "two", NOT treat option 1 as dirty.
  let ssr = server.render_to_html(picker, Nil)
  let container = install_document("", "", "", ssr.html)
  let sel = by_id("picker")
  input_value(sel) |> should.equal("one")
  option_selected(by_id("opt1")) |> should.be_true
  let root = hydrate.hydrate(picker, Nil, container, ssr.state_json)
  same_node(sel, by_id("picker")) |> should.be_true
  input_value(sel) |> should.equal("two")
  option_selected(by_id("opt2")) |> should.be_true
  lui.dispose(root)

  // Case 2: User-edited single-select before hydration must preserve user's choice
  // across the initial commit, then yield to an explicit model update.
  let container2 = install_document("", "", "", ssr.html)
  let sel2 = by_id("picker")
  set_option_selected(by_id("opt3"), True)
  input_value(sel2) |> should.equal("three")
  let root2 = hydrate.hydrate(picker, Nil, container2, ssr.state_json)
  input_value(sel2) |> should.equal("three")
  send(root2, "one")
  input_value(sel2) |> should.equal("one")
  lui.dispose(root2)

  // Case 3: Multiple-select with pre-hydration user selections preserves both options.
  let multi =
    static_view("MultiPicker", fn(_) {
      html.select([
        html.option([html.text("A")])
          |> html.id("ma")
          |> html.attr("value", "a")
          |> html.selected(False),
        html.option([html.text("B")])
          |> html.id("mb")
          |> html.attr("value", "b")
          |> html.selected(False),
        html.option([html.text("C")])
          |> html.id("mc")
          |> html.attr("value", "c")
          |> html.selected(False),
      ])
      |> html.id("multi")
      |> html.attr("multiple", "")
    })
  let ssr_m = server.render_to_html(multi, Nil)
  let container3 = install_document("", "", "", ssr_m.html)
  set_option_selected(by_id("ma"), True)
  set_option_selected(by_id("mc"), True)
  let root3 = hydrate.hydrate(multi, Nil, container3, ssr_m.state_json)
  option_selected(by_id("ma")) |> should.be_true
  option_selected(by_id("mb")) |> should.be_false
  option_selected(by_id("mc")) |> should.be_true
  lui.dispose(root3)
}

@target(javascript)
pub fn query_redacted_policy_persists_across_hydrate_and_dehydrate_test() {
  let public_def =
    query.define("secret_token", fn(id: String) { id }, fn(_, _) {
      fn() { Nil }
    })
  let redacted_def = public_def |> query.with_redacted(True)

  let server_client = client_with_clock(fn() { 10 })
  query.register_codec(server_client, public_def, codec.string())
  let _ = query.set_data(server_client, public_def, "u1", "top-secret")
  let snapshot = query.dehydrate(server_client)
  string.contains(snapshot, "top-secret") |> should.be_true

  // Pre-registered redacted def: hydrate refuses wire staging and dehydrate stays empty.
  let client1 = client_with_clock(fn() { 20 })
  query.register_codec(client1, redacted_def, codec.string())
  query.hydrate(client1, snapshot) |> should.equal(Ok(Nil))
  query.peek(client1, redacted_def, "u1") |> should.equal(query.Initial)
  query.dehydrate(client1) |> should.equal("{\"v\":2,\"rows\":[]}")

  // Late-registered redacted def: hydrate stages pending wire, then redaction purges it
  // instead of decoding, and dehydrate stays empty.
  let client2 = client_with_clock(fn() { 20 })
  query.hydrate(client2, snapshot) |> should.equal(Ok(Nil))
  query.register_codec(client2, redacted_def, codec.string())
  query.peek(client2, redacted_def, "u1") |> should.equal(query.Initial)
  query.dehydrate(client2) |> should.equal("{\"v\":2,\"rows\":[]}")
}

@target(javascript)
pub fn query_throwing_callbacks_never_strand_waiters_or_abort_clear_test() {
  // 1. Synchronous throw inside def.fetch cancels waiter and resets in-flight state.
  let should_throw = ffi.new_ref(True)
  let throwing_def =
    query.define("flaky", fn(id: String) { id }, fn(_, done) {
      case ffi.get_ref(should_throw) {
        True -> throw_error("transport boom")
        False -> {
          done(Ok("recovered"))
          fn() { Nil }
        }
      }
    })
  let client = client_with_clock(fn() { 1 })
  let outcome = ffi.new_ref(None)
  let cmd =
    query.fallible_fetch_command(client, throwing_def, "k")
    |> command.match(Ok, Error)
  let app =
    component.simple(
      name: "FlakyCmd",
      init: fn() { step.stay(Nil) |> step.run(cmd) },
      update: fn(_, res) {
        ffi.set_ref(outcome, Some(res))
        step.stay(Nil)
      },
      view: fn(_, _) { html.empty() },
    )
  let p = play.mount(app, Nil)
  ffi.get_ref(outcome) |> should.equal(Some(Error(query.FetchCancelled)))
  play.dispose(p)

  // Subsequent fetch recovers cleanly instead of joining a stuck Starting run.
  ffi.set_ref(should_throw, False)
  let recovered = ffi.new_ref(None)
  let _ =
    query.fetch(client, throwing_def, "k", fn(res) {
      ffi.set_ref(recovered, Some(res))
    })
  ffi.get_ref(recovered) |> should.equal(Some(Ok("recovered")))

  // 2. Throwing subscriber + throwing waiter #1 still settles waiter #2.
  let finish = ffi.new_ref(fn(_: Result(String, String)) { Nil })
  let shared_def =
    query.define("shared", fn(id: String) { id }, fn(_, done) {
      ffi.set_ref(finish, done)
      fn() { Nil }
    })
  let _ =
    query.subscribe(client, shared_def, "s1", fn(_) { throw_error("sub boom") })
  let w2 = ffi.new_ref(None)
  let _ =
    query.fetch(client, shared_def, "s1", fn(_) { throw_error("waiter 1 boom") })
  let _ =
    query.fetch(client, shared_def, "s1", fn(res) { ffi.set_ref(w2, Some(res)) })
  ffi.get_ref(finish)(Ok("delivered"))
  ffi.get_ref(w2) |> should.equal(Some(Ok("delivered")))

  // 3. Throwing transport cancel in entry 1 does not skip entry 2 cleanup during clear().
  let client2 = client_with_clock(fn() { 2 })
  let def1 =
    query.define("c1", fn(id: String) { id }, fn(_, _) {
      fn() { throw_error("cancel 1 boom") }
    })
  let cancelled2 = ffi.new_ref(False)
  let def2 =
    query.define("c2", fn(id: String) { id }, fn(_, _) {
      fn() { ffi.set_ref(cancelled2, True) }
    })
  let _ = query.fetch(client2, def1, "a", fn(_) { Nil })
  let _ = query.fetch(client2, def2, "b", fn(_) { Nil })
  query.clear(client2)
  ffi.get_ref(cancelled2) |> should.be_true
}

@target(javascript)
pub fn hydration_custom_element_preserves_prepended_interleaved_light_dom_and_classes_test() {
  let widget =
    static_view("CustomWidgetAround", fn(_) {
      html.custom_element("my-widget", [
        html.span([html.text("first")]) |> html.id("declared-1"),
        html.span([html.text("second")]) |> html.id("declared-2"),
      ])
      |> html.id("widget")
    })
  let ssr = server.render_to_html(widget, Nil)
  let container = install_document("", "", "", ssr.html)
  upgrade_custom_element_around(
    "my-widget",
    "widget-ready",
    "<span class=\"chrome\" id=\"w-before\">before</span>",
    "<div id=\"w-mid\">mid</div>",
    "<div id=\"w-after\">after</div>",
  )
  let host_el = by_id("widget")
  let d1 = by_id("declared-1")
  let d2 = by_id("declared-2")
  let wb = by_id("w-before")
  let wm = by_id("w-mid")
  let wa = by_id("w-after")
  let root = hydrate.hydrate(widget, Nil, container, ssr.state_json)
  same_node(host_el, by_id("widget")) |> should.be_true
  same_node(d1, by_id("declared-1")) |> should.be_true
  same_node(d2, by_id("declared-2")) |> should.be_true
  same_node(wb, by_id("w-before")) |> should.be_true
  same_node(wm, by_id("w-mid")) |> should.be_true
  same_node(wa, by_id("w-after")) |> should.be_true
  attr(host_el, "class") |> should.equal("widget-ready")
  lui.dispose(root)
}

@target(javascript)
pub fn root_mounted_and_hydrated_inside_existing_foreign_object_uses_html_namespace_test() {
  let app =
    static_view("InsideForeignObject", fn(_) {
      html.div([html.span([html.text("html child")]) |> html.id("fo-span")])
      |> html.id("fo-div")
    })

  // CSR mount directly into an existing SVG <foreignObject>.
  let _ =
    install_document(
      "",
      "",
      "",
      "<svg><foreignObject id=\"fo-root\"></foreignObject></svg>",
    )
  let fo_root = by_id("fo-root")
  namespace_uri(fo_root) |> should.equal("http://www.w3.org/2000/svg")
  let root = lui.mount(app, Nil, fo_root)
  namespace_uri(by_id("fo-div")) |> should.equal("http://www.w3.org/1999/xhtml")
  namespace_uri(by_id("fo-span"))
  |> should.equal("http://www.w3.org/1999/xhtml")
  lui.dispose(root)

  // SSR hydration directly inside an existing SVG <foreignObject> adopts HTML nodes in place.
  let ssr = server.render_to_html(app, Nil)
  let _ =
    install_document(
      "",
      "",
      "",
      "<svg><foreignObject id=\"fo-root\">"
        <> ssr.html
        <> "</foreignObject></svg>",
    )
  let fo_hydrate_root = by_id("fo-root")
  let before_div = by_id("fo-div")
  namespace_uri(before_div) |> should.equal("http://www.w3.org/1999/xhtml")
  let hroot = hydrate.hydrate(app, Nil, fo_hydrate_root, ssr.state_json)
  same_node(before_div, by_id("fo-div")) |> should.be_true
  namespace_uri(by_id("fo-div")) |> should.equal("http://www.w3.org/1999/xhtml")
  lui.dispose(hroot)
}

@target(javascript)
pub fn blocked_url_prop_clears_previous_and_data_eui_nonchars_and_throwing_lazy_loader_test() {
  // Blocked URL property update clears previous href destination.
  let link_app =
    component.simple(
      name: "PropUrlLink",
      init: fn() { step.stay("https://safe.example") },
      update: fn(_, next) { step.stay(next) },
      view: fn(_, url) {
        html.a([html.text("go")])
        |> html.id("prop-link")
        |> html.prop("href", view.StringProp(url))
        |> html.attr("data-eui", "spoofed")
      },
    )
  let ssr = server.render_to_html(link_app, Nil)
  string.contains(ssr.html, "data-eui") |> should.be_false

  let container = install_document("", "", "", "")
  let root = lui.mount(link_app, Nil, container)
  let anchor = by_id("prop-link")
  has_attr(anchor, "data-eui") |> should.be_false
  has_attr(anchor, "href") |> should.be_true
  prop_href(anchor) |> should.equal("https://safe.example")
  send(root, "javascript:alert(1)")
  has_attr(anchor, "href") |> should.be_false
  prop_href(anchor) |> should.equal("")
  lui.dispose(root)

  // Supplementary-plane Unicode noncharacter rejected in HTML tag name.
  attribute.valid_tag_name(attribute.Html, "x-\u{1fffe}") |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "DATA-EUI") |> should.be_false

  // Throwing lazy loader transitions to LazyFailed instead of staying LazyLoading.
  let broken_lazy =
    component.lazy_load("ThrowingLazy", fn(_, _) {
      throw_error("loader crashed")
    })
  component.preload(broken_lazy)
  case component.lazy_state(broken_lazy) {
    component.LazyFailed(msg) ->
      string.contains(msg, "loader crashed") |> should.be_true
    component.LazyIdle | component.LazyLoading(_) | component.LazyLoaded(_) ->
      should.fail()
  }
}

// 10. v3 fast-path regressions (validators, hydration adoption, ElementKey, bulk teardown)

@target(javascript)
pub fn v3_validator_ascii_and_non_ascii_edge_cases_test() {
  // Tag names: HTML PCEN Unicode vs SVG ASCII-only + supplementary noncharacters.
  attribute.valid_tag_name(attribute.Html, "div") |> should.be_true
  attribute.valid_tag_name(attribute.Html, "x-café") |> should.be_true
  attribute.valid_tag_name(attribute.Html, "x-a\u{200c}b") |> should.be_true
  attribute.valid_tag_name(attribute.Html, "x-\u{10000}") |> should.be_true
  attribute.valid_tag_name(attribute.Html, "édiv") |> should.be_false
  attribute.valid_tag_name(attribute.Html, "x-\u{fdd0}") |> should.be_false
  attribute.valid_tag_name(attribute.Html, "x-\u{fffe}") |> should.be_false
  attribute.valid_tag_name(attribute.Html, "x-\u{1ffff}") |> should.be_false
  attribute.valid_tag_name(attribute.Svg, "linearGradient") |> should.be_true
  attribute.valid_tag_name(attribute.Svg, "fe-blend") |> should.be_true
  attribute.valid_tag_name(attribute.Svg, "x-café") |> should.be_false

  // Attribute names: HTML multi-colon vs SVG single-colon & segment starts + non-ASCII.
  attribute.valid_attribute_name(attribute.Html, "a:b:c") |> should.be_true
  attribute.valid_attribute_name(attribute.Html, ":a") |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "a:") |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "a::b") |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "data-café") |> should.be_true
  attribute.valid_attribute_name(attribute.Html, "DaTa-EuI") |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "x\u{0085}y")
  |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "x\u{2028}y")
  |> should.be_false
  attribute.valid_attribute_name(attribute.Html, "x\u{2fffe}")
  |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, ":a") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "a:") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "a::b") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "xlink:href") |> should.be_true
  attribute.valid_attribute_name(attribute.Svg, "_a:_b") |> should.be_true
  attribute.valid_attribute_name(attribute.Svg, "aé") |> should.be_true
  attribute.valid_attribute_name(attribute.Svg, "éa") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "a:b:c") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "a:1b") |> should.be_false
  attribute.valid_attribute_name(attribute.Svg, "data-eui") |> should.be_false

  // Data attributes require a literal `data-` prefix and a non-empty suffix.
  attribute.valid_data_attribute("data-x") |> should.be_true
  attribute.valid_data_attribute("DATA-X") |> should.be_true
  attribute.valid_data_attribute("data-é") |> should.be_true
  attribute.valid_data_attribute("data-😀") |> should.be_true
  attribute.valid_data_attribute("data-") |> should.be_false
  attribute.valid_data_attribute("data-\u{0301}") |> should.be_true
  attribute.valid_data_attribute("DATA-EUI") |> should.be_false

  // Custom style names require a literal `--` prefix and a non-empty suffix.
  attribute.valid_style_name("color") |> should.be_true
  attribute.valid_style_name("-webkit-transform") |> should.be_true
  attribute.valid_style_name("-") |> should.be_false
  attribute.valid_style_name("-1a") |> should.be_false
  attribute.valid_style_name("--") |> should.be_false
  attribute.valid_style_name("--\u{0301}") |> should.be_true
  attribute.valid_style_name("--é") |> should.be_true
  attribute.valid_style_name("--bad;x") |> should.be_false
  attribute.valid_style_name("--\u{2028}") |> should.be_false

  // URL attributes: ASCII case folding only (never Unicode Kelvin folding) + SVG-only attrs.
  attribute.url_attribute(attribute.Html, "HREF") |> should.be_true
  attribute.url_attribute(attribute.Html, "FoRmAcTiOn") |> should.be_true
  attribute.url_attribute(attribute.Html, "XLINK:HREF") |> should.be_true
  attribute.url_attribute(attribute.Html, "xlin\u{212a}:href")
  |> should.be_false
  attribute.url_attribute(attribute.Html, "to") |> should.be_false
  attribute.url_attribute(attribute.Html, "from") |> should.be_false
  attribute.url_attribute(attribute.Html, "by") |> should.be_false
  attribute.url_attribute(attribute.Html, "values") |> should.be_false
  attribute.url_attribute(attribute.Svg, "TO") |> should.be_true
  attribute.url_attribute(attribute.Svg, "FrOm") |> should.be_true
  attribute.url_attribute(attribute.Svg, "bY") |> should.be_true
  attribute.url_attribute(attribute.Svg, "VaLuEs") |> should.be_true
}

@target(javascript)
pub fn v3_hydration_fast_and_fallback_attr_style_adoption_test() {
  // 1. Zero-stale-attr fast path preserves node identity & exact attrs/class.
  let clean_app =
    static_view("CleanAdopt", fn(_) {
      html.div([html.text("ok")])
      |> html.id("clean")
      |> html.class("box primary")
      |> html.attr("data-a", "1")
      |> html.attr("data-b", "2")
    })
  let clean_ssr = server.render_to_html(clean_app, Nil)
  let c1 = install_document("", "", "", clean_ssr.html)
  let clean_before = by_id("clean")
  let r1 = hydrate.hydrate(clean_app, Nil, c1, clean_ssr.state_json)
  same_node(clean_before, by_id("clean")) |> should.be_true
  attr(clean_before, "class") |> should.equal("box primary")
  attr(clean_before, "data-a") |> should.equal("1")
  attr(clean_before, "data-b") |> should.equal("2")
  lui.dispose(r1)

  // 2. Extra stale attrs (before/after kept attrs, >8 attrs hitting lazy Set path),
  //    stale class removal, and changed values on the single-pass adoption fast path.
  let many_attrs_app =
    static_view("ManyAttrsAdopt", fn(server_side) {
      let base =
        html.div([html.text("many")])
        |> html.id("many")
        |> html.attr("data-k1", "1")
        |> html.attr("data-k2", "2")
        |> html.attr("data-k3", "3")
        |> html.attr("data-k4", "4")
        |> html.attr("data-k5", "5")
        |> html.attr("data-k6", "6")
        |> html.attr("data-k7", "7")
        |> html.attr("data-k8", case server_side {
          True -> "old"
          False -> "new"
        })
        |> html.attr("data-k9", "9")
      case server_side {
        True ->
          base
          |> html.class("stale-cls")
          |> html.attr("data-stale-first", "drop")
          |> html.attr("data-stale-last", "drop")
        False -> base
      }
    })
  let many_ssr = server.render_to_html(many_attrs_app, True)
  let c2 = install_document("", "", "", many_ssr.html)
  let many_before = by_id("many")
  has_attr(many_before, "data-stale-first") |> should.be_true
  has_attr(many_before, "class") |> should.be_true
  let r2 = hydrate.hydrate(many_attrs_app, False, c2, many_ssr.state_json)
  same_node(many_before, by_id("many")) |> should.be_true
  has_attr(many_before, "data-stale-first") |> should.be_false
  has_attr(many_before, "data-stale-last") |> should.be_false
  has_attr(many_before, "class") |> should.be_false
  attr(many_before, "data-k1") |> should.equal("1")
  attr(many_before, "data-k8") |> should.equal("new")
  attr(many_before, "data-k9") |> should.equal("9")
  lui.dispose(r2)

  // 3. Decline-and-fallback path (Property + RefKey + blocked URL + stale inline style):
  //    leaves SSR DOM intact for canonical reconcile + apply.
  let fallback_app =
    static_view("FallbackAdopt", fn(server_side) {
      let base =
        html.a([html.text("link")])
        |> html.id("fb")
        |> html.ref_("anchor-ref")
        |> html.attr("data-kept", "yes")
      case server_side {
        True ->
          base
          |> html.attr("href", "/safe")
          |> html.attr("data-stale", "gone")
          |> html.style("color", "red")
          |> html.style("margin", "1px 2px")
        False ->
          base
          |> html.attr("href", "javascript:alert(1)")
          |> html.prop("tabIndex", view.IntProp(0))
          |> html.style("color", "blue")
      }
    })
  let fb_ssr = server.render_to_html(fallback_app, True)
  let c3 = install_document("", "", "", fb_ssr.html)
  let fb_before = by_id("fb")
  let r3 = hydrate.hydrate(fallback_app, False, c3, fb_ssr.state_json)
  same_node(fb_before, by_id("fb")) |> should.be_true
  has_attr(fb_before, "data-stale") |> should.be_false
  has_attr(fb_before, "href") |> should.be_false
  attr(fb_before, "data-kept") |> should.equal("yes")
  attr(fb_before, "style") |> should.equal("color:blue")
  lui.dispose(r3)

  // 4. Labelled ElementKey: Keyed("") must never match NoKey in sibling reconciliation
  //    (both 1->1 fast path and multi-child streaming prefix path).
  let key_app =
    component.simple(
      name: "KeyDistinction",
      init: fn() { step.stay(#(False, False)) },
      update: fn(_, state) { step.stay(state) },
      view: fn(_, state) {
        let #(keyed, multi) = state
        let el = html.span([html.text("v")]) |> html.id("kspan")
        let item = case keyed {
          False -> el
          True -> html.key(el, "")
        }
        html.div(case multi {
          False -> [item]
          True -> [item, html.span([html.text("sib")])]
        })
      },
    )
  let c4 = install_document("", "", "", "")
  let r4 = lui.mount(key_app, Nil, c4)
  let unkeyed_dom = by_id("kspan")
  send(r4, #(True, False))
  let empty_key_dom = by_id("kspan")
  same_node(unkeyed_dom, empty_key_dom) |> should.be_false
  send(r4, #(False, False))
  same_node(empty_key_dom, by_id("kspan")) |> should.be_false
  // Multi-child streaming prefix path (`stream_prefix_in_place` -> `element_keys_equal`).
  send(r4, #(False, True))
  let multi_unkeyed = by_id("kspan")
  send(r4, #(True, True))
  let multi_empty_key = by_id("kspan")
  same_node(multi_unkeyed, multi_empty_key) |> should.be_false
  send(r4, #(False, True))
  same_node(multi_empty_key, by_id("kspan")) |> should.be_false
  lui.dispose(r4)
}

@target(javascript)
type BulkMsg {
  BulkClick(String)
  BulkScroll(String)
  UpdateHandlers
  ClearAll
  RestoreAll
}

@target(javascript)
pub fn v3_bulk_teardown_with_nested_components_direct_listeners_and_keep_alive_test() {
  let disposed = ffi.vec_new()
  let events_log = ffi.vec_new()

  let row_child =
    component.logic(
      name: "TearRowChild",
      init: fn(label: String) {
        step.stay(label)
        |> step.run(
          command.task_cancellable("row-task:" <> label, fn(_, _) {
            fn() { ffi.vec_push(disposed, "task:" <> label) }
          }),
        )
      },
      update: fn(_ctx, state, _msg: Nil) { step.stay(state) },
    )
    |> component.with_subscriptions(fn(label, _) {
      subscription.make("row-sub:" <> label, "", fn(_) {
        fn() { ffi.vec_push(disposed, "sub:" <> label) }
      })
    })
    |> component.with_view(fn(_, label, _) { html.span([html.text(label)]) })

  let ka_child =
    component.new(
      name: "TearKeepAliveChild",
      init: fn(_: Nil) {
        step.stay(0)
        |> step.run(
          command.task_cancellable("ka-task", fn(_, _) {
            fn() { ffi.vec_push(disposed, "ka-disposed") }
          }),
        )
      },
      update: fn(count, _msg: Nil, _) { step.stay(count + 1) },
      view: fn(_, count, _) {
        html.button([html.text("ka:" <> int.to_string(count))])
        |> html.id("ka-btn")
        |> html.on_click(Nil)
      },
    )

  let app =
    component.simple(
      name: "BulkTeardownApp",
      init: fn() { step.stay(#(True, "v1")) },
      update: fn(state, msg) {
        let #(shown, tag) = state
        case msg {
          BulkClick(val) -> {
            ffi.vec_push(events_log, "click:" <> val)
            step.stay(state)
          }
          BulkScroll(val) -> {
            ffi.vec_push(events_log, "scroll:" <> val)
            step.stay(state)
          }
          UpdateHandlers -> step.stay(#(shown, "v2"))
          ClearAll -> step.stay(#(False, tag))
          RestoreAll -> step.stay(#(True, tag))
        }
      },
      view: fn(_, state) {
        let #(shown, tag) = state
        html.div(case shown {
          False -> []
          True -> [
            html.div([
              component.child_plain(row_child, "r1", "row-1"),
              html.button([html.text("act")])
                |> html.id("row-btn")
                |> html.on_click(BulkClick(tag))
                |> html.on_scroll(fn(_) { Some(BulkScroll(tag)) }),
            ])
              |> html.key("row-1"),
            html.div([component.child_plain(row_child, "r2", "row-2")])
              |> html.key("row-2"),
            view.keep_alive(
              "ka-slot",
              component.child_plain(ka_child, "ka", Nil),
            ),
          ]
        })
        |> html.id("list-host")
      },
    )

  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  let row_btn = by_id("row-btn")
  let ka_btn = by_id("ka-btn")

  // Live BrowserEvents: click + scroll work, then updating handler closures with
  // identical event names (`names_changed == False`) dispatches the updated message.
  listener_count(row_btn, "scroll") |> should.equal(1)
  let _ = click(row_btn)
  scroll(row_btn)
  lui.flush_sync(root)
  send(root, UpdateHandlers)
  let _ = click(row_btn)
  scroll(row_btn)
  lui.flush_sync(root)
  ffi.vec_to_list(events_log)
  |> should.equal(["click:v1", "scroll:v1", "click:v2", "scroll:v2"])

  // Increment KeepAlive child before bulk clear.
  let _ = click(ka_btn)
  lui.flush_sync(root)
  browser_host.text_content(ka_btn) |> should.equal("ka:1")

  // Bulk clear list -> []: non-keep-alive nested children dispose tasks & subs,
  // direct scroll listener is detached, and KeepAlive child is parked (not disposed).
  send(root, ClearAll)
  browser_host.get_element_by_id("row-btn") |> should.be_none
  listener_count(row_btn, "scroll") |> should.equal(0)
  scroll(row_btn)
  lui.flush_sync(root)
  ffi.vec_to_list(events_log)
  |> should.equal(["click:v1", "scroll:v1", "click:v2", "scroll:v2"])
  ffi.vec_to_list(disposed)
  |> list.sort(by: string.compare)
  |> should.equal(["sub:row-1", "sub:row-2", "task:row-1", "task:row-2"])

  // Restore list: KeepAlive child preserves its DOM node & state (`ka:1`).
  send(root, RestoreAll)
  same_node(ka_btn, by_id("ka-btn")) |> should.be_true
  browser_host.text_content(by_id("ka-btn")) |> should.equal("ka:1")

  // Final root disposal cleans up parked/active KeepAlive child too.
  lui.dispose(root)
  ffi.vec_to_list(disposed)
  |> list.contains("ka-disposed")
  |> should.be_true
}

// 11. Final Astra audit P1 regressions (redaction, reflected URL props, fragment KeepAlive,
//     custom-element root hydration/disposal, blocked native pop + reentrant go, LuiExtra Option(Nil))

@target(javascript)
pub fn astra_p1_query_redaction_monotonic_and_callback_containment_test() {
  let public_def =
    query.define("auth_session", fn(id: String) { id }, fn(_, _) {
      fn() { Nil }
    })
  let redacted_def = public_def |> query.with_redacted(True)

  // Storing with a redacted def then registering a public codec (or reading via public def)
  // must NEVER downgrade confidentiality of cached entries.
  let client = client_with_clock(fn() { 10 })
  let _ = query.set_data(client, redacted_def, "s1", "bearer-secret")
  query.register_codec(client, public_def, codec.string())
  query.peek(client, public_def, "s1")
  |> should.equal(query.Success("bearer-secret", False, 10))
  query.dehydrate(client) |> should.equal("{\"v\":2,\"rows\":[]}")

  // Accessing via public_def subscribe must also keep entry redacted.
  let unsub_pub = query.subscribe(client, public_def, "s1", fn(_) { Nil })
  query.dehydrate(client) |> should.equal("{\"v\":2,\"rows\":[]}")
  unsub_pub()

  // Throwing initial subscriber callback on a fresh hit still returns a working unsubscribe thunk.
  let stale_def = public_def |> query.with_stale_ms(60_000)
  let unsub_throwing =
    query.subscribe(client, stale_def, "s1", fn(_) {
      throw_error("initial subscriber boom")
    })
  unsub_throwing()

  // Synchronous throw inside transport after Loading notifies subscribers back to idle.
  let observed = ffi.vec_new()
  let throwing_def =
    query.define("sync_boom", fn(id: String) { id }, fn(_, _) {
      throw_error("sync transport crash")
    })
  let unsub_boom =
    query.subscribe(client, throwing_def, "k1", fn(state) {
      let label = case state {
        query.Initial -> "initial"
        query.Loading -> "loading"
        query.Success(..) -> "success"
        query.Failure(..) -> "failure"
      }
      ffi.vec_push(observed, label)
    })
  query.peek(client, throwing_def, "k1") |> should.equal(query.Initial)
  ffi.vec_to_list(observed) |> should.equal(["loading", "initial"])
  unsub_boom()
}

@target(javascript)
pub fn astra_p1_blocked_form_action_prop_clears_reflected_content_attr_test() {
  // State: 0 = Property safe, 1 = Property blocked, 2 = Property safe again, 3 = Attribute safe
  let btn_app =
    component.simple(
      name: "FormActionBtn",
      init: fn() { step.stay(0) },
      update: fn(_, next) { step.stay(next) },
      view: fn(_, mode) {
        let base = html.button([html.text("Submit")]) |> html.id("submit-btn")
        case mode {
          0 ->
            base
            |> html.prop(
              "formAction",
              view.StringProp("https://safe.example/submit"),
            )
          1 ->
            base
            |> html.prop("formAction", view.StringProp("javascript:alert(1)"))
          2 ->
            base
            |> html.prop(
              "formAction",
              view.StringProp("https://old.example/submit"),
            )
          _ -> base |> html.attr("formaction", "https://new.example/submit")
        }
      },
    )
  let container = install_document("", "", "", "")
  let root = lui.mount(btn_app, Nil, container)
  let btn = by_id("submit-btn")
  has_attr(btn, "formaction") |> should.be_true
  attr(btn, "formaction") |> should.equal("https://safe.example/submit")

  // Updating Property("formAction") to a blocked URL removes reflected content attr.
  send(root, 1)
  has_attr(btn, "formaction") |> should.be_false
  attr(btn, "formaction") |> should.equal("")

  // Switching Property("formAction") -> Attribute("formaction") must preserve the new attribute!
  send(root, 2)
  attr(btn, "formaction") |> should.equal("https://old.example/submit")
  send(root, 3)
  has_attr(btn, "formaction") |> should.be_true
  attr(btn, "formaction") |> should.equal("https://new.example/submit")
  lui.dispose(root)
}

@target(javascript)
type FragKaMsg {
  FragKaToggle
}

@target(javascript)
type FragKaBtnMsg {
  FragKaClick
}

@target(javascript)
pub fn astra_p1_lazy_fragment_teardown_preserves_parked_keep_alive_events_test() {
  let ka_counter =
    component.simple(
      name: "KeptFragBtn",
      init: fn() { step.stay(0) },
      update: fn(n, msg) {
        case msg {
          FragKaClick -> step.stay(n + 1)
        }
      },
      view: fn(_, n) {
        html.button([html.text("kept:" <> int.to_string(n))])
        |> html.id("kept-frag-btn")
        |> html.on_click(FragKaClick)
      },
    )

  let app =
    component.simple(
      name: "LazyFragKaHost",
      init: fn() { step.stay(True) },
      update: fn(shown, msg) {
        case msg {
          FragKaToggle -> step.stay(!shown)
        }
      },
      view: fn(_, shown) {
        // Keep a permanent sibling so toggling `shown` exercises structural
        // `unmount_and_remove` (NOT bulk `can_full_wipe`) on the lazy fragment.
        let stay = html.p([html.text("stay")]) |> html.id("frag-stay")
        html.div(case shown {
          False -> [stay]
          True -> [
            stay,
            html.lazy("frag-item", shown, fn(_) {
              view.fragment([
                view.keep_alive(
                  "kept-btn",
                  component.child_plain(ka_counter, "kb", Nil),
                ),
                html.span([html.text("sibling")]) |> html.id("frag-sib"),
              ])
            }),
          ]
        })
        |> html.id("frag-root")
      },
    )

  let container = install_document("", "", "", "")
  let root = lui.mount(app, Nil, container)
  let btn = by_id("kept-frag-btn")
  let _ = click(btn)
  lui.flush_sync(root)
  browser_host.text_content(btn) |> should.equal("kept:1")

  // Removing the lazy fragment removes the sibling but parks the KeepAlive button
  // WITHOUT stripping its event binding or detaching it from its parking fragment.
  send(root, FragKaToggle)
  browser_host.get_element_by_id("frag-sib") |> should.be_none
  browser_host.get_element_by_id("kept-frag-btn") |> should.be_none

  // Restoring reuses the exact button DOM node and click events still fire!
  send(root, FragKaToggle)
  same_node(btn, by_id("kept-frag-btn")) |> should.be_true
  browser_host.text_content(by_id("kept-frag-btn")) |> should.equal("kept:1")
  let _ = click(by_id("kept-frag-btn"))
  lui.flush_sync(root)
  browser_host.text_content(by_id("kept-frag-btn")) |> should.equal("kept:2")

  lui.dispose(root)
}

@target(javascript)
pub fn astra_p1_custom_element_root_hydration_and_disposal_preserves_widget_chrome_test() {
  // 1. Non-empty root hydrating into custom-element container with trailing widget chrome.
  let app =
    component.simple(
      name: "CustomRootApp",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { html.span([html.text("app")]) |> html.id("app-node") },
    )
  let ssr = server.render_to_html(app, Nil)
  let _ =
    install_document(
      "",
      "",
      "",
      "<x-shell id=\"shell-root\"><!--widget-anchor-->"
        <> ssr.html
        <> "<i id=\"widget-chrome\">chrome</i></x-shell>",
    )
  let shell = by_id("shell-root")
  let before_app = by_id("app-node")
  let before_chrome = by_id("widget-chrome")
  let root = hydrate.hydrate(app, Nil, shell, ssr.state_json)
  same_node(before_app, by_id("app-node")) |> should.be_true
  same_node(before_chrome, by_id("widget-chrome")) |> should.be_true
  string.contains(inner_html(shell), "<!--widget-anchor-->") |> should.be_true

  // Disposing root removes only framework-owned nodes, preserving widget-owned chrome & comments.
  lui.dispose(root)
  browser_host.get_element_by_id("app-node") |> should.be_none
  same_node(before_chrome, by_id("widget-chrome")) |> should.be_true
  string.contains(inner_html(shell), "<!--widget-anchor-->") |> should.be_true

  // 2. Empty root hydrating into custom-element container preserves all widget chrome.
  let empty_app =
    component.simple(
      name: "EmptyCustomRoot",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { view.empty() },
    )
  let empty_ssr = server.render_to_html(empty_app, Nil)
  let _ =
    install_document(
      "",
      "",
      "",
      "<x-shell id=\"empty-shell\"><i id=\"empty-chrome\">keep</i></x-shell>",
    )
  let empty_shell = by_id("empty-shell")
  let empty_chrome = by_id("empty-chrome")
  let empty_root =
    hydrate.hydrate(empty_app, Nil, empty_shell, empty_ssr.state_json)
  same_node(empty_chrome, by_id("empty-chrome")) |> should.be_true
  lui.dispose(empty_root)
  same_node(empty_chrome, by_id("empty-chrome")) |> should.be_true
}

@target(javascript)
pub fn astra_p1_blocked_native_pop_reentrant_out_of_range_forward_keeps_sync_test() {
  // Case 1: Only [/, /items/1] in history; blocked Back from /items/1 to / whose blocker
  // calls router.forward() (out-of-range) must restore browser to /items/1 so browser & router stay synced.
  let _ = install_document("", "", "", "")
  install_history()
  let assert Ok(r) = router.browser(routes(), Home)
  router.replace(r, Home) |> should.equal(Ok(router.Navigated))
  router.push(r, Detail(1)) |> should.equal(Ok(router.Navigated))
  history_current_pathname() |> should.equal("/items/1")

  let release =
    router.block(r, "guard", fn(_) {
      let _ = router.forward(r)
      Nil
    })

  // Native Back from /items/1 to /
  router.back(r) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  // Compensating turn restores /items/1 (echo) and queues forward(+1) from /items/1
  history_turn() |> should.be_true
  // Out-of-range forward(+1) from /items/1 is silently ignored by browser
  history_turn() |> should.be_false
  history_current_pathname() |> should.equal("/items/1")
  router.current(r).route |> should.equal(Detail(1))
  release()
  router.dispose(r)

  // Case 2: With [/, /items/1, /items/2] at /items/1, blocked Back to / whose blocker releases & calls forward()
  // compensates to /items/1 first, then advances to /items/2 cleanly.
  let _ = install_document("", "", "", "")
  install_history()
  let assert Ok(r2) = router.browser(routes(), Home)
  router.replace(r2, Home) |> should.equal(Ok(router.Navigated))
  router.push(r2, Detail(1)) |> should.equal(Ok(router.Navigated))
  router.push(r2, Detail(2)) |> should.equal(Ok(router.Navigated))
  router.back(r2) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  router.current(r2).route |> should.equal(Detail(1))

  let release_ref = ffi.new_ref(fn() { Nil })
  let rel =
    router.block(r2, "guard2", fn(_) {
      ffi.get_ref(release_ref)()
      let _ = router.forward(r2)
      Nil
    })
  ffi.set_ref(release_ref, rel)

  router.back(r2) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  // Turn 1: compensates back to /items/1 (echo), dispatches queued +1
  history_turn() |> should.be_true
  // Turn 2: moves /items/1 -> /items/2 and updates router
  history_turn() |> should.be_true
  history_current_pathname() |> should.equal("/items/2")
  router.current(r2).route |> should.equal(Detail(2))
  router.dispose(r2)

  // Case 3: Blocker requests reentrant forward() and THEN throws: compensation
  // must still execute so browser and router remain synced on /items/1.
  let _ = install_document("", "", "", "")
  install_history()
  let assert Ok(r3) = router.browser(routes(), Home)
  router.replace(r3, Home) |> should.equal(Ok(router.Navigated))
  router.push(r3, Detail(1)) |> should.equal(Ok(router.Navigated))
  let rel3 =
    router.block(r3, "throwing-guard", fn(_) {
      let _ = router.forward(r3)
      throw_error("blocker boom")
    })
  router.back(r3) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  // Compensating turn restores /items/1 (echo) and queues forward(+1)
  history_turn() |> should.be_true
  // Out-of-range forward(+1) is silently ignored; browser and router stay synced at /items/1
  history_turn() |> should.be_false
  history_current_pathname() |> should.equal("/items/1")
  router.current(r3).route |> should.equal(Detail(1))
  rel3()
  router.dispose(r3)

  // Case 4: Accepted native pop whose router.listen subscriber throws after commit
  // must NOT trigger rejection compensation; both browser and router stay on /.
  let _ = install_document("", "", "", "")
  install_history()
  let assert Ok(r4) = router.browser(routes(), Home)
  router.replace(r4, Home) |> should.equal(Ok(router.Navigated))
  router.push(r4, Detail(1)) |> should.equal(Ok(router.Navigated))
  let second_sub_saw = ffi.new_ref(None)
  let unsub_bad = router.listen(r4, fn(_) { throw_null_proto() })
  let unsub_good =
    router.listen(r4, fn(loc) { ffi.set_ref(second_sub_saw, Some(loc.route)) })

  router.back(r4) |> should.equal(Ok(router.Requested))
  history_turn() |> should.be_true
  // No compensating history.go should be queued!
  history_turn() |> should.be_false
  history_current_pathname() |> should.equal("/")
  router.current(r4).route |> should.equal(Home)
  ffi.get_ref(second_sub_saw) |> should.equal(Some(Home))
  unsub_bad()
  unsub_good()
  router.dispose(r4)
}

@target(javascript)
pub fn astra_p1_inst_extra_opt_exact_option_nil_semantics_test() {
  let container = install_document("", "", "", "")
  let inst =
    instance.new(
      1,
      "OptCheck",
      "k",
      None,
      None,
      0,
      False,
      False,
      False,
      None,
      None,
      ffi.unsafe_coerce(Nil),
      ffi.unsafe_coerce(Nil),
      None,
      [],
      None,
      None,
      None,
      container,
      None,
      None,
      kernel.MountedEmpty,
    )

  // Fresh instance (before extra is allocated)
  instance.has_last_parts(inst) |> should.be_false
  instance.last_parts(inst) |> should.equal(None)
  let fresh_cursor: option.Option(Nil) = instance.mount_cursor(inst)
  fresh_cursor |> should.equal(None)

  // Allocate extra via an unrelated field: unset lastParts & optional slots MUST remain None
  instance.set_lazy_unsub(inst, Some(fn() { Nil }))
  instance.has_last_parts(inst) |> should.be_false
  instance.last_parts(inst) |> should.equal(None)
  let unset_cursor: option.Option(Nil) = instance.mount_cursor(inst)
  unset_cursor |> should.equal(None)
  let unset_backlink: option.Option(Nil) = instance.kept_backlink(inst)
  unset_backlink |> should.equal(None)

  // Explicit Some(Nil) round-trip via LuiExtra optional slot preserves exact Option(Nil)
  instance.set_mount_cursor(inst, Some(Nil))
  let some_nil_cursor: option.Option(Nil) = instance.mount_cursor(inst)
  some_nil_cursor |> should.equal(Some(Nil))
  instance.set_mount_cursor(inst, None)
  let cleared_cursor: option.Option(Nil) = instance.mount_cursor(inst)
  cleared_cursor |> should.equal(None)

  // Dedicated last_parts storing Nil keeps bitflag and Option(Erased) in sync
  instance.set_last_parts(inst, ffi.unsafe_coerce(Nil))
  instance.has_last_parts(inst) |> should.be_true
  option.map(instance.last_parts(inst), ffi.unsafe_coerce)
  |> should.equal(Some(Nil))

  // Clearing resets both slot and bitflag back to None
  instance.clear_last_parts(inst)
  instance.has_last_parts(inst) |> should.be_false
  instance.last_parts(inst) |> should.equal(None)
}

@target(javascript)
pub fn lazy_loading_fallback_sync_dispose_does_not_leak_subscription_test() {
  let resolve_ref = ffi.new_ref(None)
  let root_ref = ffi.new_ref(None)
  let loaded_comp =
    component.simple(
      name: "LateLoaded",
      init: fn() { step.stay(Nil) },
      update: fn(m, _msg: Nil) { step.stay(m) },
      view: fn(_, _) { html.text("loaded") },
    )
  let lazy =
    component.lazy_load("DisposedDuringLoading", fn(ok, _fail) {
      ffi.set_ref(resolve_ref, Some(ok))
    })
  let app =
    component.simple(
      name: "DisposeInFallbackRoot",
      init: fn() { step.stay(False) },
      update: fn(_, show) { step.stay(show) },
      view: fn(_, show) {
        case show {
          False -> html.text("idle")
          True ->
            component.lazy_child_with(
              lazy,
              Nil,
              component.child_options("lazy")
                |> component.with_loading(fn() {
                  case ffi.get_ref(root_ref) {
                    Some(p) -> play.dispose(p)
                    None -> Nil
                  }
                  html.text("loading")
                }),
            )
        }
      },
    )
  let p = play.mount(app, Nil)
  ffi.set_ref(root_ref, Some(p))
  play.text(p) |> should.equal("idle")
  play.send(p, True)
  // Root was synchronously disposed inside `with_loading` — loader must NOT have been subscribed/started!
  ffi.get_ref(resolve_ref) |> should.equal(None)
  case ffi.get_ref(resolve_ref) {
    Some(ok) -> ok(loaded_comp)
    None -> Nil
  }
  play.text(p) |> should.equal("")
}

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "nan_float")
fn nan_float() -> Float

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "neg_zero_float")
fn neg_zero_float() -> Float

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "make_custom_equals_box")
fn make_custom_equals_box(tag: Int, allow_equal: Bool) -> ffi.Erased

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "make_private_field_box")
fn make_private_field_box(secret: Int) -> ffi.Erased

@target(javascript)
type Layer1Inner {
  Layer1Inner(n: Int)
}

@target(javascript)
type Layer1FloatProp {
  Layer1FloatProp(value: Float)
}

@target(javascript)
type Layer1NestedProp {
  Layer1NestedProp(inner: Layer1Inner, flag: Bool)
}

@target(javascript)
type Layer1VariantProp {
  Layer1EmptyVariant
  Layer1VariantA(x: Int)
  Layer1VariantB(x: Int)
}

@target(javascript)
pub fn layer1_shallow_record_equal_option_a_boundaries_test() {
  // NaN in record field must NEVER compare equal (matches Gleam `NaN == NaN` -> False)
  let nan1 = Layer1FloatProp(nan_float())
  let nan2 = Layer1FloatProp(nan_float())
  ffi.shallow_record_equal(nan1, nan2) |> should.be_false
  ffi.fast_equal(nan1, nan2) |> should.be_false

  // -0.0 vs +0.0 in record field must compare equal (matches Gleam `-0.0 == 0.0` -> True)
  let nz = Layer1FloatProp(neg_zero_float())
  let pz = Layer1FloatProp(0.0)
  ffi.shallow_record_equal(nz, pz) |> should.be_true
  ffi.fast_equal(nz, pz) |> should.be_true

  // Nested distinct-ref records: shallow_record_equal returns False, fast_equal falls back to `==`
  let n1 = Layer1NestedProp(Layer1Inner(7), True)
  let n2 = Layer1NestedProp(Layer1Inner(7), True)
  let n3 = Layer1NestedProp(Layer1Inner(8), True)
  ffi.shallow_record_equal(n1, n2) |> should.be_false
  ffi.fast_equal(n1, n2) |> should.be_true
  ffi.fast_equal(n1, n3) |> should.be_false

  // Multi-variant ADTs (different constructor & 0-key nullary)
  ffi.shallow_record_equal(Layer1VariantA(1), Layer1VariantB(1))
  |> should.be_false
  ffi.shallow_record_equal(Layer1VariantA(1), Layer1VariantA(1))
  |> should.be_true
  ffi.shallow_record_equal(Layer1EmptyVariant, Layer1EmptyVariant)
  |> should.be_true

  // BitArray & Dict: shallow_record_equal must bail out (custom `.equals` / HAMT), fast_equal matches `==`
  let b1 = <<1, 2, 3>>
  let b2 = <<1, 2, 3>>
  let b3 = <<1, 2, 4>>
  ffi.shallow_record_equal(b1, b2) |> should.be_false
  ffi.fast_equal(b1, b2) |> should.be_true
  ffi.fast_equal(b1, b3) |> should.be_false

  let d1 = dict.from_list([#("a", 1), #("b", 2)])
  let d2 = dict.from_list([#("b", 2), #("a", 1)])
  let d3 = dict.from_list([#("a", 1), #("b", 3)])
  ffi.fast_equal(d1, d2) |> should.be_true
  ffi.fast_equal(d1, d3) |> should.be_false

  // Custom JS prototype `.equals()` returning false must NOT be bypassed by own-key equality
  let ce1 = make_custom_equals_box(1, False)
  let ce2 = make_custom_equals_box(1, False)
  ffi.shallow_record_equal(ce1, ce2) |> should.be_false
  ffi.fast_equal(ce1, ce2) |> should.be_false

  // 0-enumerable-key JS class with `#private` field must bail out of shallow_record_equal
  let pf1 = make_private_field_box(1)
  let pf2 = make_private_field_box(2)
  ffi.shallow_record_equal(pf1, pf2) |> should.be_false

  // End-to-end component props_equal: NaN prop triggers re-render; -0.0/0.0 skips re-render
  let renders = ffi.new_ref(0)
  let child_comp =
    component.new(
      name: "FloatChild",
      init: fn(_p: Layer1FloatProp) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      view: fn(_ctx, _m, _p) {
        ffi.set_ref(renders, ffi.get_ref(renders) + 1)
        html.span([html.text("ok")])
      },
    )
  let parent_comp =
    component.new(
      name: "FloatParent",
      init: fn(_: Nil) { step.stay(Layer1FloatProp(0.0)) },
      update: fn(_m, next: Layer1FloatProp, _) { step.stay(next) },
      view: fn(_ctx, m, _) { component.child_plain(child_comp, "c", m) },
    )
  let p = play.mount(parent_comp, Nil)
  ffi.get_ref(renders) |> should.equal(1)
  // +0.0 -> -0.0 skips re-render
  play.send(p, Layer1FloatProp(neg_zero_float()))
  ffi.get_ref(renders) |> should.equal(1)
  // -0.0 -> NaN renders (2), then fresh NaN -> NaN MUST also render (3)
  play.send(p, Layer1FloatProp(nan_float()))
  ffi.get_ref(renders) |> should.equal(2)
  play.send(p, Layer1FloatProp(nan_float()))
  ffi.get_ref(renders) |> should.equal(3)
  play.dispose(p)
}

@target(javascript)
pub fn layer1_escaped_path_incremental_parity_test() {
  let recorded = ffi.new_ref([])
  let push = fn(pair) { ffi.set_ref(recorded, [pair, ..ffi.get_ref(recorded)]) }
  let hl =
    component.new_headless(
      name: "Hl[a]/b\\c",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _) { step.stay(m) },
      parts: fn(p, _m, _) {
        let p_path = component.part_path(p)
        push(#(component.part_id(p, "panel"), view.id_of(p_path, "panel", None)))
        push(#(
          component.part_id_keyed(p, "item", "k[0]/🎵"),
          view.id_of(p_path, "item", Some("k[0]/🎵")),
        ))
        Nil
      },
    )
  let child =
    component.new(
      name: "Child",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _) { step.stay(m) },
      view: fn(ctx, _m, _) {
        let c_path = view.path(ctx)
        push(#(view.id(ctx, "btn"), view.id_of(c_path, "btn", None)))
        push(#(
          view.id_keyed(ctx, "row", "r/1"),
          view.id_of(c_path, "row", Some("r/1")),
        ))
        html.div([
          component.headless_child_plain(hl, "k[1]/🎵", Nil, fn(_) {
            html.span([])
          }),
          component.headless_child_plain(hl, "plain0", Nil, fn(_) {
            html.span([])
          }),
        ])
      },
    )
  let root =
    component.new(
      name: "Root",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _) { step.stay(m) },
      view: fn(_ctx, _m, _) {
        html.div([
          component.child_plain(child, "c0", Nil),
          component.child_plain(child, "c[special]/\\🎵", Nil),
        ])
      },
    )
  let p = play.mount(root, Nil)
  let pairs = ffi.get_ref(recorded)
  list.length(pairs) |> should.equal(12)
  list.each(pairs, fn(pair) { pair.0 |> should.equal(pair.1) })
  play.dispose(p)
}

@target(javascript)
pub fn layer1_single_pass_mount_hydrate_and_patch_reuse_test() {
  let app =
    component.new(
      name: "CoalesceApp",
      init: fn(_: Nil) { step.stay(0) },
      update: fn(_m, next: Int, _) { step.stay(next) },
      view: fn(_ctx, stage, _) {
        case stage {
          0 ->
            html.div([
              html.span([html.text("a")])
                |> html.attr("aria-hidden", "true"),
              html.text("x"),
              view.empty(),
              html.text("y"),
              view.fragment([html.text("z"), html.span([html.text("b")])]),
              html.p([html.text("single")]),
              html.input()
                |> html.attr("id", "dirty-in")
                |> html.attr("value", "ssr"),
            ])
            |> html.class("box")
          1 ->
            html.div([
              html.span([html.text("a")])
                |> html.attr("aria-hidden", "true"),
              html.text("x"),
              view.empty(),
              html.text("y"),
              view.fragment([html.text("z"), html.span([html.text("b")])]),
              html.p([html.text("single")]),
              html.input()
                |> html.attr("id", "dirty-in")
                |> html.attr("value", "ssr"),
            ])
            |> html.class("box")
          _ ->
            html.div([
              html.span([html.text("a2")])
                |> html.attr("aria-hidden", "false"),
              html.p([html.text("updated")]),
            ])
            |> html.class("box2")
        }
      },
    )

  // 1. Fresh browser mount (exercises mount_direct_children + patch_mounted_element reuse)
  let container1 = install_document("", "", "", "")
  let root1 = browser_host.mount(app, Nil, container1)
  inner_html(container1)
  |> should.equal(
    "<div class=\"box\"><span aria-hidden=\"true\">a</span>xyz<span>b</span><p>single</p><input id=\"dirty-in\" value=\"ssr\"></div>",
  )
  // Identical re-render (reuses MountedElement)
  send(root1, 1)
  inner_html(container1)
  |> should.equal(
    "<div class=\"box\"><span aria-hidden=\"true\">a</span>xyz<span>b</span><p>single</p><input id=\"dirty-in\" value=\"ssr\"></div>",
  )
  // Mutate single attr + single text child + shrink children
  send(root1, 2)
  inner_html(container1)
  |> should.equal(
    "<div class=\"box2\"><span aria-hidden=\"false\">a2</span><p>updated</p></div>",
  )
  renderer.dispose(root1)

  // 2. Hydration with leading comment, stale attr, mismatched single text, and dirty input value
  let ssr_html =
    "<!--lead--><div class=\"box\" data-stale=\"1\"><span aria-hidden=\"true\">a</span>xyz<span>b</span><p>stale-text</p><input id=\"dirty-in\" value=\"ssr\"></div>"
  let container2 = install_document("", "", "", ssr_html)
  let inp = by_id("dirty-in")
  let _ = input(inp, "user-typed")
  let root2 = hydrate.hydrate(app, Nil, container2, "{}")
  // Stale attr removed, comment stripped, single text reconciled, dirty input preserved!
  has_attr(container2, "data-stale") |> should.be_false
  inner_html(container2)
  |> should.equal(
    "<div class=\"box\"><span aria-hidden=\"true\">a</span>xyz<span>b</span><p>single</p><input id=\"dirty-in\" value=\"ssr\"></div>",
  )
  input_value(by_id("dirty-in")) |> should.equal("user-typed")
  send(root2, 2)
  inner_html(container2)
  |> should.equal(
    "<div class=\"box2\"><span aria-hidden=\"false\">a2</span><p>updated</p></div>",
  )
  renderer.dispose(root2)
}

@target(javascript)
type HashSubMsg {
  AnyLoc(router.Location(Page))
  RouteChanged(Page)
  PopRouteChanged(Page)
  PopUrlChanged(String)
}

@target(javascript)
pub fn router_hash_anchor_click_preserves_stamp_blocker_and_route_subscriptions_test() {
  let container = install_document("", "", "", "")
  install_history()
  let assert Ok(r) = router.browser(routes(), Unroutable)
  document_click_listener_count() |> should.equal(1)

  let assert Ok(router.Navigated) = router.push(r, Detail(1))
  let stamp_before = history_state_stamp()
  let assert Ok(#(lineage_before, _)) = string.split_once(stamp_before, on: "|")
  string.ends_with(stamp_before, "|1") |> should.be_true

  let any_locs = ffi.vec_new()
  let route_changes = ffi.vec_new()
  let pop_routes = ffi.vec_new()
  let pop_urls = ffi.vec_new()

  let app =
    component.logic(
      name: "HashAnchorApp",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, model, msg) {
        case msg {
          AnyLoc(loc) -> {
            ffi.vec_push(any_locs, #(loc.action, loc.url, loc.hash, loc.index))
            step.stay(model)
          }
          RouteChanged(page) -> {
            ffi.vec_push(route_changes, page)
            step.stay(model)
          }
          PopRouteChanged(page) -> {
            ffi.vec_push(pop_routes, page)
            step.stay(model)
          }
          PopUrlChanged(url) -> {
            ffi.vec_push(pop_urls, url)
            step.stay(model)
          }
        }
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.batch([
        router.subscription(r, AnyLoc),
        router.route_subscription(r, RouteChanged),
        router.browser_route_subscription(r, PopRouteChanged),
        router.browser_location_subscription(r, PopUrlChanged),
      ])
    })
    |> component.with_view(fn(_, _, _) {
      html.div([
        html.a([html.span([html.text("Subpaths")]) |> html.id("toc-label")])
          |> html.id("toc-subpaths")
          |> html.href("#subpaths"),
        html.a([html.text("Top")])
          |> html.id("toc-top")
          |> html.href("#"),
        html.a([html.text("Blank")])
          |> html.id("ext-blank")
          |> html.href("#subpaths")
          |> html.attr("target", "_blank"),
        html.a([html.text("Other")])
          |> html.id("cross-page")
          |> html.href("/items/2#subpaths"),
        html.h2([html.text("Subpaths")]) |> html.id("subpaths"),
      ])
    })

  let root = lui.mount(app, Nil, container)
  lui.flush_sync(root)

  // Active unsaved-form blocker must NOT fire on same-page #hash clicks or back to same page,
  // and MUST still block leaving /items/1 for /.
  let attempts = ffi.vec_new()
  let unblock =
    router.block(r, "unsaved", fn(attempt) { ffi.vec_push(attempts, attempt) })

  // 1. Clicking child <span> inside <a href="#subpaths"> intercepts, preserves lineage, scrolls,
  //    skips blocker, and does NOT emit route_subscription / browser_route_subscription.
  click(by_id("toc-label")) |> should.be_true
  let loc1 = router.current(r)
  loc1.route |> should.equal(Detail(1))
  loc1.url |> should.equal("/items/1")
  loc1.hash |> should.equal("#subpaths")
  loc1.action |> should.equal(router.NavPush)
  loc1.index |> should.equal(2)
  let stamp_after_hash = history_state_stamp()
  let assert Ok(#(lineage_after, _)) =
    string.split_once(stamp_after_hash, on: "|")
  lineage_after |> should.equal(lineage_before)
  string.ends_with(stamp_after_hash, "|2") |> should.be_true
  ffi.vec_to_list(attempts) |> should.equal([])
  ffi.vec_to_list(route_changes) |> should.equal([])
  ffi.vec_to_list(pop_routes) |> should.equal([])
  ffi.vec_to_list(pop_urls) |> should.equal([])
  ffi.vec_to_list(any_locs)
  |> should.equal([#(router.NavPush, "/items/1", "#subpaths", 2)])
  scroll_log() |> should.equal("id:subpaths")

  // 2. Clicking the already-active #subpaths anchor again re-scrolls without pushing history or notifying.
  clear_scroll_log()
  click(by_id("toc-subpaths")) |> should.be_true
  router.current(r).seq |> should.equal(loc1.seq)
  router.current(r).index |> should.equal(2)
  scroll_log() |> should.equal("id:subpaths")
  ffi.vec_length(any_locs) |> should.equal(1)

  // 3. Ctrl-click, target="_blank", and cross-page hrefs are not intercepted.
  clear_scroll_log()
  ctrl_click(by_id("toc-subpaths")) |> should.be_false
  click(by_id("ext-blank")) |> should.be_false
  click(by_id("cross-page")) |> should.be_false
  scroll_log() |> should.equal("")

  // 4. Clicking <a href="#"> from #subpaths clears hash, keeps lineage at index 3, and scrolls to top.
  click(by_id("toc-top")) |> should.be_true
  router.current(r).hash |> should.equal("")
  router.current(r).index |> should.equal(3)
  scroll_log() |> should.equal("top:0,0")
  ffi.vec_to_list(route_changes) |> should.equal([])

  // 5. Back from index 3 (/items/1) -> index 2 (/items/1#subpaths) -> index 1 (/items/1):
  //    same page => blocker is NOT triggered, browser_route_subscription / route_subscription stay silent,
  //    while browser_location_subscription observes the popped URLs.
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  router.current(r).index |> should.equal(1)
  router.current(r).hash |> should.equal("")
  ffi.vec_to_list(attempts) |> should.equal([])
  ffi.vec_to_list(route_changes) |> should.equal([])
  ffi.vec_to_list(pop_routes) |> should.equal([])
  ffi.vec_to_list(pop_urls) |> should.equal(["/items/1#subpaths", "/items/1"])

  // 6. Back from /items/1 (index 1) -> / (index 0): crosses route => blocker MUST fire and compensate!
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  ffi.vec_to_list(attempts) |> should.equal([router.AttemptGo(0)])
  router.current(r).route |> should.equal(Detail(1))
  // Compensation pop restores /items/1 silently.
  history_turn() |> should.be_true
  router.current_browser_url() |> should.equal("/items/1")

  // 7. Release blocker and navigate back to /: both route subscriptions now fire Home once.
  unblock()
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  router.current(r).route |> should.equal(Home)
  ffi.vec_to_list(route_changes) |> should.equal([Home])
  ffi.vec_to_list(pop_routes) |> should.equal([Home])

  lui.dispose(root)
  router.dispose(r)
  document_click_listener_count() |> should.equal(0)
}

@target(javascript)
pub fn router_hash_base_does_not_intercept_hash_route_clicks_test() {
  let container = install_document("", "", "", "")
  install_history_at("#/")
  let hash_routes = routes() |> route.set_base("#")
  let assert Ok(r) = router.browser(hash_routes, Unroutable)
  document_click_listener_count() |> should.equal(0)

  let emitted = ffi.vec_new()
  let app =
    component.logic(
      name: "HashBaseApp",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, model, route_val: Page) {
        ffi.vec_push(emitted, route_val)
        step.stay(model)
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.route_subscription(r, fn(p) { p })
    })
    |> component.with_view(fn(_, _, _) {
      html.a([html.text("Item 1")])
      |> html.id("hash-route-link")
      |> html.href("#/items/1")
    })

  let root = lui.mount(app, Nil, container)
  lui.flush_sync(root)

  click(by_id("hash-route-link")) |> should.be_false
  let assert Ok(router.Navigated) = router.push(r, Detail(1))
  router.current(r).url |> should.equal("/#/items/1")
  router.current(r).hash |> should.equal("")
  ffi.vec_to_list(emitted) |> should.equal([Detail(1)])

  lui.dispose(root)
  router.dispose(r)
}

@target(javascript)
pub fn router_stack_follow_preserves_screen_across_hash_clicks_native_pop_and_replace_test() {
  let container = install_document("", "", "", "")
  install_history()
  let r_table = routes()
  let assert Ok(r) = router.browser(r_table, Unroutable)

  let screen =
    component.new(
      name: "HashStackScreen",
      init: fn(_page: Page) { step.stay(0) },
      update: fn(count, _msg: Nil, _) { step.stay(count + 1) },
      view: fn(_, count, page) {
        let label = case page {
          Home -> "home"
          Detail(id) -> int.to_string(id)
          Unroutable -> "unroutable"
        }
        html.div([
          html.button([html.text(label <> ":" <> int.to_string(count))])
            |> html.id("inc-btn")
            |> html.on_click(Nil),
          html.a([html.text("Sec 1")])
            |> html.id("link-sec1")
            |> html.href("#sec-1"),
          html.a([html.text("Sec 2")])
            |> html.id("link-sec2")
            |> html.href("#sec-2"),
          html.div([html.text("Section 1")]) |> html.id("sec-1"),
          html.div([html.text("Section 2")]) |> html.id("sec-2"),
        ])
      },
    )

  let stack_ref = ffi.new_ref(router.stack_init(Home))
  let app =
    component.logic(
      name: "HashStackRoot",
      init: fn(_: Nil) {
        let initial = router.stack_init(router.current(r).route)
        ffi.set_ref(stack_ref, initial)
        step.stay(initial)
      },
      update: fn(_, stack, location) {
        let next = router.stack_follow(r_table, stack, location)
        ffi.set_ref(stack_ref, next)
        step.stay(next)
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.subscription(r, fn(loc) { loc })
    })
    |> component.with_view(fn(_, stack, _) {
      router.render_stack(stack, fn(entry) {
        component.child_plain(screen, int.to_string(entry.id), entry.route)
      })
    })

  let root = lui.mount(app, Nil, container)
  let _ = click(by_id("inc-btn"))
  lui.flush_sync(root)
  browser_host.text_content(by_id("inc-btn")) |> should.equal("home:1")

  // Push Detail(1) and increment its local state.
  let assert Ok(router.Navigated) = router.push(r, Detail(1))
  lui.flush_sync(root)
  let detail1_btn = by_id("inc-btn")
  let _ = click(detail1_btn)
  lui.flush_sync(root)
  browser_host.text_content(by_id("inc-btn")) |> should.equal("1:1")
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(2)

  // Click two #hash links on Detail(1): stack depth stays 2, Detail(1) is NEVER remounted!
  click(by_id("link-sec1")) |> should.be_true
  lui.flush_sync(root)
  click(by_id("link-sec2")) |> should.be_true
  lui.flush_sync(root)
  router.current(r).index |> should.equal(3)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(2)
  same_node(detail1_btn, by_id("inc-btn")) |> should.be_true
  browser_host.text_content(by_id("inc-btn")) |> should.equal("1:1")

  // Push Detail(2) at index 4 -> depth 3, then Back twice -> Detail(2) evicted, Detail(1) intact!
  let assert Ok(router.Navigated) = router.push(r, Detail(2))
  lui.flush_sync(root)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(3)
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  lui.flush_sync(root)
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  lui.flush_sync(root)
  router.current(r).index |> should.equal(2)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(2)
  same_node(detail1_btn, by_id("inc-btn")) |> should.be_true
  browser_host.text_content(by_id("inc-btn")) |> should.equal("1:1")

  // Replace slot 2 (/items/1#sec-1) with Detail(3) while slot 1 is still /items/1:
  // must keep Detail(1) alive underneath so Back restores Detail(1) (1:1).
  let assert Ok(router.Navigated) = router.replace(r, Detail(3))
  lui.flush_sync(root)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(3)
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  lui.flush_sync(root)
  router.current(r).index |> should.equal(1)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(2)
  same_node(detail1_btn, by_id("inc-btn")) |> should.be_true
  browser_host.text_content(by_id("inc-btn")) |> should.equal("1:1")

  // Native unstamped same-page hash pop (e.g. location.hash = "#raw") must NOT reset
  // location.index to 0 or truncate RouteStack, while preserving strict foreign-lineage push safety.
  let stamp_before_native = history_state_stamp()
  let assert Ok(#(lin_before_native, _)) =
    string.split_once(stamp_before_native, on: "|")
  history_push_native_pop("/items/1#raw")
  lui.flush_sync(root)
  router.current(r).hash |> should.equal("#raw")
  router.current(r).index |> should.equal(1)
  router.stack_depth(ffi.get_ref(stack_ref)) |> should.equal(2)
  same_node(detail1_btn, by_id("inc-btn")) |> should.be_true
  browser_host.text_content(by_id("inc-btn")) |> should.equal("1:1")

  // Subsequent push from an unstamped native entry still starts a fresh lineage at index 0.
  let assert Ok(router.Navigated) = router.push(r, Detail(4))
  let stamp_after_native = history_state_stamp()
  let assert Ok(#(lin_after_native, _)) =
    string.split_once(stamp_after_native, on: "|")
  { lin_after_native != lin_before_native } |> should.be_true
  string.ends_with(stamp_after_native, "|0") |> should.be_true

  lui.dispose(root)
  router.dispose(r)
}

@target(javascript)
pub fn router_scroll_on_commit_handles_initial_mount_cross_route_back_and_encoded_hash_test() {
  let container = install_document("", "", "", "")
  install_history_at("/items/1#%E4%B8%AD%E6%96%87")
  let assert Ok(r) = router.browser(routes(), Unroutable)

  let app =
    component.logic(
      name: "ScrollApp",
      init: fn(_: Nil) {
        let initial = router.current(r)
        step.stay(initial) |> step.run(router.scroll_to_location_cmd(initial))
      },
      update: fn(_, _model, loc: router.Location(Page)) {
        step.stay(loc) |> step.run(router.scroll_to_location_cmd(loc))
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.subscription(r, fn(loc) { loc })
    })
    |> component.with_view(fn(_, loc, _) {
      case loc.route {
        Home -> html.div([html.h1([html.text("Home")])])
        Detail(1) ->
          html.div([
            html.h2([html.text("中文标题")]) |> html.id("中文"),
            html.a([html.text("Legacy")]) |> html.attr("name", "legacy-sec"),
          ])
        Detail(n) ->
          html.div([html.h1([html.text("Item " <> int.to_string(n))])])
        Unroutable -> html.div([html.text("404")])
      }
    })

  // 1. Direct load of /items/1#%E4%B8%AD%E6%96%87 scrolls to decoded id="中文" after commit!
  let root = lui.mount(app, Nil, container)
  lui.flush_sync(root)
  scroll_log() |> should.equal("id:中文")

  // 2. Push Detail(2) without hash -> scrolls to top after commit.
  clear_scroll_log()
  let assert Ok(router.Navigated) = router.push(r, Detail(2))
  lui.flush_sync(root)
  scroll_log() |> should.equal("top:0,0")

  // 3. Push Home without hash, then Back to Detail(2) (NavPop without hash):
  //    must NOT force scrollTo(0, 0) so browser Back scroll restoration is preserved!
  clear_scroll_log()
  let assert Ok(router.Navigated) = router.push(r, Home)
  lui.flush_sync(root)
  scroll_log() |> should.equal("top:0,0")
  clear_scroll_log()
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  lui.flush_sync(root)
  scroll_log() |> should.equal("")

  // 4. Back again to /items/1#%E4%B8%AD%E6%96%87 (NavPop WITH hash):
  //    scrolls to #中文 AFTER Detail(1)'s DOM commits!
  clear_scroll_log()
  let assert Ok(router.Requested) = router.back(r)
  history_turn() |> should.be_true
  lui.flush_sync(root)
  scroll_log() |> should.equal("id:中文")

  // 5. Direct scroll_to_hash edge cases: <a name>, "#", "#top", malformed "%ZZ", missing ID.
  clear_scroll_log()
  router.scroll_to_hash("#legacy-sec") |> should.be_true
  router.scroll_to_hash("#") |> should.be_true
  router.scroll_to_hash("#top") |> should.be_true
  router.scroll_to_hash("#bad%ZZ") |> should.be_false
  router.scroll_to_hash("#does-not-exist") |> should.be_false
  router.scroll_to_hash("") |> should.be_false
  scroll_log() |> should.equal("name:legacy-sec|top:0,0|top:0,0")

  lui.dispose(root)
  router.dispose(r)
}

@internal
pub type JsOnlyTarget
