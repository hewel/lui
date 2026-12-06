import gleam/dict
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import lui
import lui/command
import lui/component
import lui/feature
import lui/head
import lui/html
import lui/html/browser_host.{type DomNode}
import lui/html/hydrate
import lui/html/server
import lui/internal/ffi
import lui/query
import lui/renderer
import lui/route
import lui/router
import lui/step
import lui/subscription
import lui/testing/play
import lui/view
import lui/virtualizer

@external(javascript, "./dom_shim_ffi.mjs", "install_fresh_document")
fn install_document(
  html: String,
  body: String,
  head: String,
  content: String,
) -> DomNode

@external(javascript, "./dom_shim_ffi.mjs", "get_inner_html")
fn inner_html(node: DomNode) -> String

@external(javascript, "./dom_shim_ffi.mjs", "get_attr")
fn attr(node: DomNode, name: String) -> String

@external(javascript, "./dom_shim_ffi.mjs", "has_attr")
fn has_attr(node: DomNode, name: String) -> Bool

@external(javascript, "./dom_shim_ffi.mjs", "same_dom_node")
fn same_node(a: DomNode, b: DomNode) -> Bool

@external(javascript, "./dom_shim_ffi.mjs", "dispatch_click")
fn click(node: DomNode) -> Bool

@external(javascript, "./dom_shim_ffi.mjs", "dispatch_input")
fn input(node: DomNode, value: String) -> Bool

@external(javascript, "./dom_shim_ffi.mjs", "get_prop_value")
fn input_value(node: DomNode) -> String

@external(javascript, "./dom_shim_ffi.mjs", "define_custom_element")
fn define_custom_element(tag: String, light_dom: String) -> Nil

@external(javascript, "./dom_shim_ffi.mjs", "get_head_html")
fn head_html() -> String

@external(javascript, "./dom_shim_ffi.mjs", "get_document_title")
fn document_title() -> String

@external(javascript, "./dom_shim_ffi.mjs", "get_html_attr")
fn html_attr(name: String) -> String

@external(javascript, "./dom_shim_ffi.mjs", "get_body_attr")
fn body_attr(name: String) -> String

@external(javascript, "./dom_shim_ffi.mjs", "dispatch_scroll")
fn scroll(node: DomNode) -> Nil

@external(javascript, "./dom_shim_ffi.mjs", "listener_count")
fn listener_count(node: DomNode, event: String) -> Int

@external(javascript, "./dom_shim_ffi.mjs", "namespace_uri")
fn namespace_uri(node: DomNode) -> String

@external(javascript, "./dom_shim_ffi.mjs", "install_history")
fn install_history() -> Nil

@external(javascript, "./dom_shim_ffi.mjs", "history_turn")
fn history_turn() -> Bool

@external(javascript, "./dom_shim_ffi.mjs", "fail_next_history_go")
fn fail_next_history_go() -> Nil

fn by_id(id: String) -> DomNode {
  browser_host.get_element_by_id(id) |> should.be_some
}

fn send(root: renderer.MountedRoot(msg), msg: msg) -> Nil {
  renderer.send(root, msg)
  renderer.flush_sync(root)
}

fn static_view(name: String, render: fn(props) -> view.Node(Nil)) {
  component.new(
    name: name,
    init: fn(_: props) { step.stay(Nil) },
    update: fn(_, _, _) { step.stay(Nil) },
    view: fn(_, _, props) { render(props) },
  )
}

// 1. Attribute, URL, and head-link validation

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

fn view_error_html(tag: String) -> String {
  // The SSR error reaches the public boundary and is escaped as fallback text.
  "Invalid tag name: "
  <> case tag {
    "div>" -> "div&gt;"
    _ -> tag
  }
}

pub fn blocked_href_is_absent_on_ssr_mount_and_update_test() {
  let link =
    component.new(
      name: "UrlAttribute",
      init: step.stay,
      update: fn(_, url, _) { step.set(url) },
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
    static_view("LinkHead", fn(_) { html.empty() })
    |> component.with_head(fn(_, _) { entries })
  let #(serialized, _, _) =
    server.render_head_tags(server.render_to_html(app, Nil).head)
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
  let #(serialized, _, _) = server.render_head_tags(raw)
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

type ModelA {
  ModelA(count: Int)
}

type ModelB {
  ModelB(label: String, count: Int)
}

pub fn feature_swap_replaces_incompatible_model_and_disposes_previous_impl_test() {
  let key = feature.define("counter")
  let cleaned = ffi.vec_new()
  let impl_a =
    component.new(
      name: "ImplA",
      init: fn(_) { step.stay(ModelA(1)) },
      update: fn(model, _msg: Nil, _) { step.set(ModelA(model.count + 1)) },
      view: fn(_, model, label) {
        html.button([
          html.text("A:" <> label <> ":" <> int.to_string(model.count)),
        ])
        |> html.id("counter")
        |> html.on_click(Nil)
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("implementation-a", "", fn(_) {
        fn() { ffi.vec_push(cleaned, "A") }
      })
    })
  let impl_b =
    component.new(
      name: "ImplB",
      init: fn(label) { step.stay(ModelB(label, 40)) },
      update: fn(model, _msg: Nil, _) {
        step.set(ModelB(..model, count: model.count + 2))
      },
      view: fn(_, model, _) {
        html.button([
          html.text("B:" <> model.label <> ":" <> int.to_string(model.count)),
        ])
        |> html.id("counter")
        |> html.on_click(Nil)
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("implementation-b", "", fn(_) {
        fn() { ffi.vec_push(cleaned, "B") }
      })
    })
  let registry_a = feature.provide(feature.empty(), key, impl_a)
  let registry_b = feature.provide(registry_a, key, impl_b)
  let reader =
    component.simple(
      name: "FeatureReader",
      init: fn() { step.stay(Nil) },
      update: fn(_, _msg: Nil) { step.stay(Nil) },
      view: fn(ctx, _) {
        feature.render_plain(ctx, key, "same-child-key", "fixed", fn() {
          html.text("missing")
        })
      },
    )
    |> feature.reads_features
  let app =
    component.new(
      name: "FeatureScope",
      init: step.stay,
      update: fn(_, registry, _) { step.set(registry) },
      view: fn(_, _, _) { component.child_plain(reader, "reader", Nil) },
    )
    |> feature.with_dynamic_features(fn(registry, _) { registry })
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

type Page {
  Home
  Detail(Int)
  Unroutable
}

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
      update: fn(count, _msg: Nil, _) { step.set(count + 1) },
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
    component.simple(
      name: "StackRoot",
      init: fn() { step.stay(router.stack_init(Home)) },
      update: fn(stack, location) {
        step.set(router.stack_follow(routes, stack, location))
      },
      view: fn(_, stack) {
        router.render_stack(stack, fn(entry) {
          component.child_plain(screen, int.to_string(entry.id), entry.route)
        })
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      router.subscription(nav, fn(loc) { loc })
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

pub fn hydration_preserves_dirty_input_until_model_writes_a_new_value_test() {
  let field =
    component.simple(
      name: "ControlledField",
      init: fn() { step.stay("baseline") },
      update: fn(_, next) { step.set(next) },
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

pub fn hydration_without_a_codec_reports_saved_state_and_uses_init_props_test() {
  let app =
    component.new(
      name: "SavedCounter",
      init: step.stay,
      update: fn(count, _msg: Nil, _) { step.set(count + 1) },
      view: fn(_, count, _) {
        html.span([html.text(int.to_string(count))]) |> html.id("saved")
      },
    )
  let server_app =
    app
    |> component.with_state_codec(
      fn(count) { Ok(ffi.unsafe_coerce(#(count, "wire format"))) },
      fn(_) { Error("the client has no decoder") },
    )
  let ssr = server.render_to_html(server_app, 99)
  let container = install_document("", "", "", ssr.html)
  let before = by_id("saved")
  let errors = ffi.vec_new()
  let opts =
    hydrate.default_options()
    |> hydrate.with_state_json(ssr.state_json)
    |> hydrate.with_on_error(fn(path, phase, error) {
      ffi.vec_push(errors, #(path, phase, error))
    })
  let root = hydrate.hydrate_with(app, 7, container, opts)
  let assert [#(path, "hydrate_decode", error)] = ffi.vec_to_list(errors)
  path |> should.equal("SavedCounter[]")
  error
  |> should.equal("Saved SSR state present for component without state_codec")
  same_node(before, by_id("saved")) |> should.be_true
  browser_host.text_content(container) |> should.equal("7")
  send(root, Nil)
  browser_host.text_content(container) |> should.equal("8")
  lui.dispose(root)
}

// 5. Error boundaries and scheduler containment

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
      update: fn(count, _msg: Nil) { step.set(count + 1) },
      view: fn(_, count) {
        html.div([
          component.lazy_child_with(
            lazy,
            Nil,
            component.default_child_options(),
            fn() { html.text("loading") },
          ),
          html.span([html.text(int.to_string(count))]),
        ])
      },
    )
  let p =
    play.mount_with(
      app,
      Nil,
      renderer.MountOptions(
        ..renderer.default_mount_options(),
        on_error: Some(fn(_, phase, error) {
          ffi.vec_push(errors, #(phase, error))
        }),
      ),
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

pub fn throwing_props_comparator_is_contained_and_later_dispatches_flush_test() {
  let errors = ffi.vec_new()
  let child =
    static_view("ComparatorChild", fn(label) { html.text(label) })
    |> component.with_props_equal(fn(_, _) {
      ffi.throw_error("comparison failed")
    })
    |> component.with_on_error(fn(error) { html.text("caught: " <> error) })
  let app =
    component.simple(
      name: "ComparatorRoot",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.set(count + 1) },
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
      renderer.MountOptions(
        ..renderer.default_mount_options(),
        on_error: Some(fn(_, phase, error) {
          ffi.vec_push(errors, #(phase, error))
        }),
      ),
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

pub fn superseded_query_fetch_settles_both_command_waiters_test() {
  let client = query.new_client_with_clock(fn() { 10 })
  let #(def, started, cancelled) = held_query()
  let plain = ffi.vec_new()
  let typed = ffi.vec_new()
  let fail = fn(error) { ffi.throw_error(error) }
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

pub fn subscriber_removing_query_during_notification_prevents_stale_fetch_test() {
  let client = query.new_client_with_clock(fn() { 10 })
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

pub fn stale_optimistic_rollback_preserves_newer_writes_and_fetch_results_test() {
  let client = query.new_client_with_clock(fn() { 10 })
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

pub fn overlapping_invalidation_keys_cancel_and_refetch_each_match_once_test() {
  let client = query.new_client_with_clock(fn() { 10 })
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

pub fn unprintable_routes_never_navigate_to_the_base_url_test() {
  let routes = route.set_base(routes(), "/app")
  route.try_print_url(routes, Unroutable)
  |> should.equal(Error(route.NoMatchingEncoder))
  route.try_print_path(routes, Unroutable)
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

fn measured_model() -> virtualizer.Model {
  virtualizer.init(1, 2.0, False)
  |> virtualizer.on_measured(0, [#(0, 10.0), #(1, 30.0)])
}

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

pub fn nested_roots_dispatch_delegated_clicks_only_to_the_owning_root_test() {
  let outer =
    component.simple(
      name: "OuterRoot",
      init: fn() { step.stay(0) },
      update: fn(count, _msg: Nil) { step.set(count + 1) },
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
      update: fn(count, _msg: Nil) { step.set(count + 1) },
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

type ScrollMsg {
  Scrolled
  RemoveScroller
}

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
          RemoveScroller -> step.set(False)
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

pub fn head_distinguishes_empty_and_absent_title_and_preserves_shell_classes_test() {
  let app =
    component.simple(
      name: "ManagedHead",
      init: fn() {
        step.stay([
          head.Title(""),
          head.HtmlClass("shell-html one"),
          head.BodyClass("shell-body one"),
        ])
      },
      update: fn(_, entries) { step.set(entries) },
      view: fn(_, _) { html.empty() },
    )
    |> component.with_head(fn(entries, _) { entries })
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
