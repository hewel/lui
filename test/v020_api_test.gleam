@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/json
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/result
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
import lui/internal/ffi
@target(javascript)
import lui/internal/history_traversal as traversal
@target(javascript)
import lui/internal/query_settlement as settlement
@target(javascript)
import lui/mount
@target(javascript)
import lui/part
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
import lui/testing/scene
@target(javascript)
import lui/testing/story
@target(javascript)
import lui/testing/test_host
@target(javascript)
import lui/validation
@target(javascript)
import lui/view

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_fresh_document")
fn install_document(
  html: String,
  body: String,
  head: String,
  content: String,
) -> DomNode

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_attr")
fn dom_attr(node: DomNode, name: String) -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "has_attr")
fn dom_has_attr(node: DomNode, name: String) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "get_prop_checked")
fn dom_checked(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "same_dom_node")
fn same_node(first: DomNode, second: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "listener_count")
fn listener_count(node: DomNode, event: String) -> Int

// The shim exports only a scroll dispatcher for non-bubbling events. Reuse
// its event and change just its type before it reaches the target.
@target(javascript)
@external(javascript, "node:vm", "runInThisContext")
fn compile_direct_dispatch(
  source: String,
) -> fn(DomNode, String, fn(DomNode) -> Nil) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_click")
fn click(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_input")
fn input(node: DomNode, value: String) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_scroll")
fn scroll(node: DomNode) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_error")
fn throw_error(message: String) -> a

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_null_proto")
fn throw_null_proto() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "dispatch_nonfinite_pointer")
fn dispatch_nonfinite_pointer(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "install_history")
fn install_history() -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "history_replace_max_safe_stamp")
fn history_replace_max_safe_stamp(url: String) -> Nil

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "unpaired_surrogate")
fn unpaired_surrogate() -> String

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "query_in")
fn query_in(node: DomNode, selector: String) -> DomNode

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "fake_dom_shaped_host_node")
fn fake_dom_shaped_host_node() -> ffi.HostNode

@target(javascript)
fn by_id(id: String) -> DomNode {
  browser_host.get_element_by_id(id) |> should.be_some
}

@target(javascript)
fn static_view(name: String, render: fn(props) -> view.Node(Nil)) {
  component.new(
    name: name,
    init: fn(_) { step.stay(Nil) },
    update: fn(_, _, _) { step.stay(Nil) },
    view: fn(_, _, props) { render(props) },
  )
}

@target(javascript)
fn client_options() -> query.ClientOptions {
  query.default_client_options() |> query.with_clock(fn() { 100 })
}

@target(javascript)
fn increment(counter: ffi.Ref(Int)) -> Nil {
  ffi.set_ref(counter, ffi.get_ref(counter) + 1)
}

// 1. Codecs and private wire diagnostics

@target(javascript)
fn assert_wire(codec: codec.Codec(a), value: a, wire: String) -> Nil {
  codec.to_json_string(codec, value) |> should.equal(Ok(wire))
  codec.from_json_string(codec, wire) |> should.equal(Ok(value))
}

@target(javascript)
pub fn scalar_and_list_codecs_preserve_typed_json_values_test() {
  assert_wire(codec.int(), -42, "-42")
  assert_wire(codec.int(), 9_007_199_254_740_991, "9007199254740991")
  assert_wire(codec.string(), "line\n\"雪\"", "\"line\\n\\\"雪\\\"\"")
  assert_wire(codec.float(), -1.25, "-1.25")
  assert_wire(codec.bool(), True, "true")
  assert_wire(codec.bool(), False, "false")
  assert_wire(codec.list(codec.int()), [3, -1, 3], "[3,-1,3]")
  assert_wire(codec.list(codec.int()), [], "[]")

  codec.from_json_string(codec.int(), "1.5") |> should.be_error
  codec.from_json_string(codec.int(), "9007199254740992") |> should.be_error
  codec.from_json_string(codec.float(), "1e999") |> should.be_error
  // JSON.parse can produce Infinity from valid JSON numeric syntax on JS.
  let infinity: Float =
    ffi.json_parse("1e999") |> should.be_ok |> ffi.unsafe_coerce
  codec.to_json_string(codec.float(), infinity)
  |> should.equal(Error("expected finite number"))
  codec.from_json_string(codec.string(), "null") |> should.be_error
  codec.from_json_string(codec.bool(), "\"false\"") |> should.be_error
  codec.from_json_string(codec.list(codec.int()), "[3,\"-1\"]")
  |> should.be_error
  Nil
}

@target(javascript)
pub fn nested_option_codec_distinguishes_absent_from_present_absent_test() {
  let maybe = codec.option(codec.string())
  assert_wire(maybe, None, "[]")
  assert_wire(maybe, Some(""), "[\"\"]")
  let nested = codec.option(maybe)
  assert_wire(nested, None, "[]")
  assert_wire(nested, Some(None), "[[]]")
  assert_wire(nested, Some(Some("ready")), "[[\"ready\"]]")
  list.each(["null", "[null]", "[[],[]]"], fn(wire) {
    codec.from_json_string(nested, wire)
    |> should.equal(Error("wire shape mismatch"))
  })
}

@target(javascript)
type Profile {
  Profile(id: Int, label: String)
}

@target(javascript)
const codec_canary = "PRIVATE_020_CANARY_49D7"

@target(javascript)
fn profile_decoder() -> decode.Decoder(Profile) {
  use id <- decode.field("id", decode.int)
  use label <- decode.field("label", decode.string)
  case id > 0 {
    True -> decode.success(Profile(id, label))
    False -> decode.failure(Profile(id, label), "positive id for " <> label)
  }
}

@target(javascript)
fn profile_codec() -> codec.Codec(Profile) {
  codec.json(
    encode: fn(profile: Profile) {
      json.object([
        #("id", json.int(profile.id)),
        #("label", json.string(profile.label)),
      ])
    },
    decode: profile_decoder(),
  )
}

@target(javascript)
fn profile_app(state_codec: codec.Codec(Profile)) {
  component.logic(
    name: "Profile",
    init: step.stay,
    update: fn(_, profile, n: Int) {
      step.stay(Profile(..profile, id: profile.id + n))
    },
  )
  |> component.with_state_codec(state_codec)
  |> component.with_view(fn(_, profile, _) {
    html.span([html.text(int.to_string(profile.id) <> ":" <> profile.label)])
    |> html.id("profile")
  })
}

@target(javascript)
fn manual_query(name: String) -> query.QueryDef(String, a, String) {
  query.define(name: name, key_fn: fn(key) { key }, fetch: fn(_, _) {
    fn() { Nil }
  })
}

@target(javascript)
pub fn one_validated_json_codec_restores_component_and_query_state_test() {
  let wire_codec = profile_codec()
  let saved = Profile(41, "Mara")
  let initial = Profile(7, "client")
  assert_wire(wire_codec, saved, "{\"id\":41,\"label\":\"Mara\"}")
  let app = profile_app(wire_codec)
  let ssr = server.render_to_html(app, saved)
  let container = install_document("", "", "", ssr.html)
  let original = by_id("profile")
  let root = hydrate.hydrate(app, initial, container, ssr.state_json)
  same_node(by_id("profile"), original) |> should.be_true
  browser_host.text_content(container) |> should.equal("41:Mara")
  renderer.send(root, 1)
  renderer.flush_sync(root)
  browser_host.text_content(container) |> should.equal("42:Mara")
  lui.dispose(root)

  let def = manual_query("profile")
  let source = query.new_client_with_options(client_options())
  let destination = query.new_client_with_options(client_options())
  query.register_codec(source, def, wire_codec)
  query.register_codec(destination, def, wire_codec)
  let _ = query.set_data(source, def, "person", saved)
  query.hydrate(destination, query.dehydrate(source)) |> should.equal(Ok(Nil))
  query.peek(destination, def, "person")
  |> should.equal(query.Success(saved, False, 100))
}

@target(javascript)
fn assert_diagnostic(
  diag: codec.CodecDiagnostic,
  target: String,
  phase: codec.CodecPhase,
  message: String,
) -> Nil {
  diag.target |> should.equal(target)
  diag.phase |> should.equal(phase)
  diag.message |> should.equal(message)
  string.contains(diag.target, codec_canary) |> should.be_false
  string.contains(diag.message, codec_canary) |> should.be_false
}

@target(javascript)
fn invalid_profile_wires() -> List(String) {
  [
    "[\"" <> codec_canary <> "\"]",
    "{\"id\":0,\"label\":\"" <> codec_canary <> "\"}",
  ]
}

@target(javascript)
pub fn invalid_component_wire_falls_back_to_a_live_initial_model_test() {
  let wire_codec = profile_codec()
  let app = profile_app(wire_codec)
  let malformed = "{\"private\":\"" <> codec_canary <> "\","
  codec.from_json_string(wire_codec, malformed)
  |> should.equal(Error("invalid JSON"))
  let rows =
    list.map(invalid_profile_wires(), fn(wire) {
      codec.from_json_string(wire_codec, wire)
      |> should.equal(Error("decoder failed"))
      #("{\"v\":1,\"states\":{\"Profile[]\":" <> wire <> "}}", "decoder failed")
    })
  list.each([#(malformed, "invalid JSON"), ..rows], fn(row) {
    let #(snapshot, reason) = row
    let diagnostics = ffi.vec_new()
    let container =
      install_document("", "", "", "<span id=\"profile\">server</span>")
    let root =
      hydrate.hydrate_with(
        app,
        Profile(7, "initial"),
        container,
        hydrate.default_options()
          |> hydrate.with_state_json(snapshot)
          |> hydrate.with_codec_diagnostic(fn(diag) {
            ffi.vec_push(diagnostics, diag)
          }),
      )
    browser_host.text_content(container) |> should.equal("7:initial")
    renderer.send(root, 2)
    renderer.flush_sync(root)
    browser_host.text_content(container) |> should.equal("9:initial")
    let assert [diag] = ffi.vec_to_list(diagnostics)
    assert_diagnostic(diag, "state[0]", codec.Decode, reason)
    lui.dispose(root)
  })
}

@target(javascript)
pub fn invalid_query_rows_do_not_replace_usable_cache_data_test() {
  let diagnostics = ffi.vec_new()
  let client =
    query.new_client_with_options(
      client_options()
      |> query.with_codec_diagnostic(fn(diag) {
        ffi.vec_push(diagnostics, diag)
      }),
    )
  let def = manual_query("profiles")
  query.register_codec(client, def, profile_codec())
  let existing = Profile(8, "keep")
  let _ = query.set_data(client, def, codec_canary, existing)
  query.hydrate(client, "{\"private\":\"" <> codec_canary <> "\",")
  |> should.equal(Error("invalid JSON"))
  query.hydrate(client, "{\"v\":2,\"rows\":[[\"profiles\",42]]}")
  |> should.equal(Error("invalid JSON"))
  let assert [bad_shape, bad_domain] = invalid_profile_wires()
  query.hydrate(
    client,
    "{\"v\":2,\"rows\":[[\"profiles\",\""
      <> codec_canary
      <> "\","
      <> bad_domain
      <> ",90],"
      <> "[\"profiles\",\"new\","
      <> bad_shape
      <> ",90],"
      <> "[\"profiles\",\"good\",{\"id\":5,\"label\":\"fine\"},90]]}",
  )
  |> should.equal(Ok(Nil))
  query.peek(client, def, codec_canary)
  |> should.equal(query.Success(existing, False, 100))
  query.peek(client, def, "new") |> should.equal(query.Initial)
  query.peek(client, def, "good")
  |> should.equal(query.Success(Profile(5, "fine"), False, 90))
  let assert [domain, shape] = ffi.vec_to_list(diagnostics)
  assert_diagnostic(domain, "query[0]", codec.Decode, "decoder failed")
  assert_diagnostic(shape, "query[1]", codec.Decode, "decoder failed")
}

@target(javascript)
pub fn failed_encoders_diagnose_without_exposing_paths_keys_or_values_test() {
  let diagnostics = ffi.vec_new()
  let broken =
    codec.json(
      encode: fn(profile: Profile) { throw_error(profile.label) },
      decode: profile_decoder(),
    )
  let ssr =
    server.render_to_html_with(
      profile_app(broken),
      Profile(9, codec_canary),
      server.default_options()
        |> server.with_root_key(codec_canary)
        |> server.with_codec_diagnostic(fn(diag) {
          ffi.vec_push(diagnostics, diag)
        }),
    )
  string.contains(ssr.html, "id=\"profile\"") |> should.be_true
  ssr.state_json
  |> hydrate.parse_state
  |> should.be_ok
  |> hydrate.state_count
  |> should.equal(0)

  let client =
    query.new_client_with_options(
      client_options()
      |> query.with_codec_diagnostic(fn(diag) {
        ffi.vec_push(diagnostics, diag)
      }),
    )
  let public = manual_query("broken-" <> codec_canary)
  let redacted =
    manual_query("redacted-" <> codec_canary) |> query.with_redacted(True)
  let secret = Profile(9, codec_canary)
  query.register_codec(client, public, broken)
  query.register_codec(client, redacted, broken)
  let _ = query.set_data(client, public, codec_canary, secret)
  let _ = query.set_data(client, redacted, codec_canary, secret)
  query.dehydrate(client) |> should.equal("{\"v\":2,\"rows\":[]}")
  query.hydrate(
    client,
    "{\"v\":2,\"rows\":[[\"redacted-"
      <> codec_canary
      <> "\",\"other-"
      <> codec_canary
      <> "\",{\"id\":9,\"label\":\""
      <> codec_canary
      <> "\"},100]]}",
  )
  |> should.equal(Ok(Nil))
  query.has_key(client, query.cache_key(redacted, "other-" <> codec_canary))
  |> should.be_false
  let assert [state, cache] = ffi.vec_to_list(diagnostics)
  assert_diagnostic(state, "state[0]", codec.Encode, "encoder failed")
  assert_diagnostic(cache, "query[0]", codec.Encode, "encoder failed")
}

// 2. Bound parts

@target(javascript)
type PartUpdate {
  FirstClick
  SecondClick
  Typed(String)
}

@target(javascript)
pub fn composed_parts_keep_markup_and_dispatch_to_the_headless_owner_test() {
  let controls =
    component.logic(
      name: "Controls",
      init: fn(_: Nil) { step.stay("idle") },
      update: fn(_, model, msg) {
        let next = case msg {
          FirstClick -> model <> ":first"
          SecondClick -> model <> ":second"
          Typed(value) -> value
        }
        step.stay(next) |> step.emit(next)
      },
    )
    |> component.with_parts(fn(ctx, model, _) {
      let base =
        part.new()
        |> part.id("part-control")
        |> part.class_if("active", True)
        |> part.class_if("inactive", False)
        |> part.hidden(True)
        |> part.hidden(False)
        |> part.aria_expanded(False)
        |> part.aria_controls("panel")
        |> part.role("combobox")
        |> part.tabindex(-1)
        |> part.attr_opt("title", Some("Search"))
        |> part.attr_opt("data-no-option", None)
        |> part.style("color", "red")
        |> part.on_click(FirstClick)
        |> part.bind(ctx)
      let overlay =
        part.new()
        |> part.class("active enhanced")
        |> part.disabled(False)
        |> part.aria_controls("panel help")
        |> part.aria_selected(True)
        |> part.data("owner-state", model)
        |> part.attr_if("data-if", "yes", True)
        |> part.attr_if("data-no-if", "no", False)
        |> part.style("color", "blue")
        |> part.style("margin", "0")
        |> part.on_click(SecondClick)
        |> part.on_input(Typed)
        |> part.bind(ctx)
      let panel =
        part.new()
        |> part.id("panel")
        |> part.hidden(True)
        |> part.disabled(True)
        |> part.bind(ctx)
      #(component.compose_parts(base, overlay), panel)
    })
  let parent =
    component.simple(
      name: "PartsParent",
      init: fn() { step.stay("no events") },
      update: fn(_, event) { step.stay(event) },
      view: fn(_, output) {
        html.div([
          html.span([html.text(output)]) |> html.id("part-output"),
          component.headless_child(controls, "controls", Nil, Some, fn(parts) {
            html.fragment([
              html.input() |> html.class("consumer") |> html.with_part(parts.0),
              html.button([]) |> html.with_part(parts.1),
            ])
          }),
        ])
      },
    )
  let ssr = server.render_to_html(parent, Nil)
  let ssr_dom = install_document("", "", "", ssr.html)
  let ssr_control = by_id("part-control")
  dom_attr(ssr_control, "aria-expanded") |> should.equal("false")
  dom_has_attr(ssr_control, "hidden") |> should.be_false
  dom_has_attr(by_id("panel"), "hidden") |> should.be_true
  browser_host.text_content(ssr_dom) |> should.equal("no events")

  let container = install_document("", "", "", "")
  let root = lui.mount(parent, Nil, container)
  let control = by_id("part-control")
  list.each(
    [
      #("class", "consumer active enhanced"),
      #("aria-expanded", "false"),
      #("aria-controls", "panel help"),
      #("aria-selected", "true"),
      #("role", "combobox"),
      #("tabindex", "-1"),
      #("title", "Search"),
      #("data-if", "yes"),
      #("data-owner-state", "idle"),
    ],
    fn(pair) { dom_attr(control, pair.0) |> should.equal(pair.1) },
  )
  list.each(["disabled", "hidden", "data-no-option", "data-no-if"], fn(name) {
    dom_has_attr(control, name) |> should.be_false
  })
  dom_has_attr(by_id("panel"), "disabled") |> should.be_true
  let style = dom_attr(control, "style")
  string.contains(style, "color:blue") |> should.be_true
  string.contains(style, "margin:0") |> should.be_true
  let _ = click(control)
  renderer.flush_sync(root)
  dom_attr(control, "data-owner-state") |> should.equal("idle:first:second")
  browser_host.text_content(by_id("part-output"))
  |> should.equal("idle:first:second")
  let _ = input(control, "new search")
  renderer.flush_sync(root)
  dom_attr(control, "data-owner-state") |> should.equal("new search")
  browser_host.text_content(by_id("part-output")) |> should.equal("new search")
  lui.dispose(root)
}

// 3. Query observers, subscriptions, and settlement

@target(javascript)
fn controlled_query(name: String) {
  let starts = ffi.vec_new()
  let cancellations = ffi.vec_new()
  let def =
    query.define(
      name: name,
      key_fn: fn(key: String) { key },
      fetch: fn(key, resolve) {
        ffi.vec_push(starts, #(key, resolve))
        fn() { ffi.vec_push(cancellations, key) }
      },
    )
    |> query.with_stale_ms(1000)
  #(def, starts, cancellations)
}

@target(javascript)
pub fn watch_subscription_moves_between_clients_for_the_same_definition_and_args_test() {
  let #(def, starts, _) = controlled_query("watch")
  let old = query.new_client_with_options(client_options())
  let new = query.new_client_with_options(client_options())
  let _ = query.set_data(old, def, "same", "old")
  let _ = query.set_data(new, def, "same", "new")
  let seen = ffi.vec_new()
  let app =
    component.logic(
      name: "Watch",
      init: fn(_) { step.stay("") },
      update: fn(_, _, state) {
        let value = query.get_or_else(state, "waiting")
        ffi.vec_push(seen, value)
        step.stay(value)
      },
    )
    |> component.with_subscriptions(fn(_, client) {
      query.watch_subscription(client, def, "same", fn(state) { state })
    })
    |> component.with_view(fn(_, value, _) { html.text(value) })
  let p = play.mount(app, old)
  play.text(p) |> should.equal("old")
  play.set_props(p, new)
  play.text(p) |> should.equal("new")
  let _ = query.set_data(old, def, "same", "ghost")
  query.invalidate_entry(old, def, "same")
  play.flush(p)
  ffi.vec_to_list(starts) |> should.equal([])
  ffi.vec_to_list(seen) |> should.equal(["old", "new"])
  let _ = query.set_data(new, def, "same", "live")
  play.flush(p)
  play.text(p) |> should.equal("live")
  play.dispose(p)
  query.invalidate_entry(new, def, "same")
  ffi.vec_to_list(starts) |> should.equal([])
  ffi.vec_to_list(seen) |> should.equal(["old", "new", "live"])
}

@target(javascript)
pub fn query_view_reads_ssr_and_mount_then_repaints_without_query_messages_test() {
  let #(def, starts, cancelled) = controlled_query("view")
  // An ordinary watch would fetch immediately even with a seeded row.
  let def = query.with_stale_ms(def, 0)
  let client = query.new_client_with_options(client_options())
  let _ = query.set_data(client, def, "a", "seed")
  let _ = query.set_data(client, def, "b", "other")
  let dispatch = ffi.new_ref(None)
  let cleanups = ffi.new_ref(0)
  let renders = ffi.new_ref(0)
  let app =
    component.logic(
      name: "Observed",
      init: fn(_) { step.stay(0) },
      update: fn(_, clicks, n: Int) { step.stay(clicks + n) },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("counter-source", "", fn(emit) {
        ffi.set_ref(dispatch, Some(emit))
        fn() {
          ffi.set_ref(dispatch, None)
          increment(cleanups)
        }
      })
    })
    |> query.with_view(
      query.binding(client, def, fn(_, key) { key }),
      fn(_, clicks, _, cache) {
        increment(renders)
        let value = query.get_or_else(cache, "empty")
        let status = case query.is_waiting(cache) {
          True -> "refreshing"
          False -> "idle"
        }
        html.text(int.to_string(clicks) <> ":" <> value <> ":" <> status)
      },
    )
  server.render_to_html(app, "a").html |> should.equal("0:seed:idle")
  ffi.get_ref(dispatch) |> should.be_none
  query.invalidate_entry(client, def, "a")
  ffi.vec_to_list(starts) |> should.equal([])

  let p = play.mount(app, "a")
  play.text(p) |> should.equal("0:seed:idle")
  ffi.vec_to_list(starts) |> should.equal([])
  let _ = query.set_data(client, def, "a", "write")
  play.flush(p)
  play.text(p) |> should.equal("0:write:idle")
  let _ =
    query.update_data(client, def, "a", fn(value) {
      should.be_some(value) <> "!"
    })
  play.flush(p)
  play.text(p) |> should.equal("0:write!:idle")
  let emit = ffi.get_ref(dispatch) |> should.be_some
  emit(3)
  play.flush(p)
  play.text(p) |> should.equal("3:write!:idle")

  query.prefetch(client, def, "a")
  play.flush(p)
  play.text(p) |> should.equal("3:write!:refreshing")
  let assert [#("a", stale)] = ffi.vec_to_list(starts)
  query.invalidate_entry(client, def, "a")
  stale(Ok("discard"))
  play.flush(p)
  play.text(p) |> should.equal("3:write!:idle")
  ffi.vec_to_list(cancelled) |> should.equal(["a"])
  query.prefetch(client, def, "a")
  let assert [_, #("a", resolve)] = ffi.vec_to_list(starts)
  resolve(Ok("settled"))
  play.flush(p)
  play.text(p) |> should.equal("3:settled:idle")

  play.set_props(p, "b")
  play.text(p) |> should.equal("3:other:idle")
  let before = ffi.get_ref(renders)
  let _ = query.set_data(client, def, "a", "obsolete")
  play.flush(p)
  ffi.get_ref(renders) |> should.equal(before)
  let _ = query.set_data(client, def, "b", "current")
  play.flush(p)
  play.text(p) |> should.equal("3:current:idle")
  play.model(p) |> should.equal(Ok(3))
  ffi.get_ref(cleanups) |> should.equal(0)
  play.dispose(p)
  let before = ffi.get_ref(renders)
  let _ = query.set_data(client, def, "b", "unmounted")
  play.flush(p)
  ffi.get_ref(renders) |> should.equal(before)
  ffi.get_ref(dispatch) |> should.be_none
  ffi.get_ref(cleanups) |> should.equal(1)
}

@target(javascript)
pub fn throwing_warm_callback_is_contained_like_a_live_waiter_test() {
  let direct = ffi.vec_new()
  let done =
    settlement.warm(17, fn(value) {
      ffi.vec_push(direct, value)
      throw_null_proto()
    })
  done()
  ffi.vec_to_list(direct) |> should.equal([17])

  let #(def, starts, cancellations) = controlled_query("callback")
  let client = query.new_client_with_options(client_options())
  let events = ffi.vec_new()
  let _ =
    query.fetch(client, def, "item", fn(outcome) {
      ffi.vec_push(events, #("throw-live", outcome))
      throw_error("live callback")
    })
  let _ =
    query.fetch(client, def, "item", fn(outcome) {
      ffi.vec_push(events, #("next-live", outcome))
    })
  let assert [#("item", resolve)] = ffi.vec_to_list(starts)
  resolve(Ok("stored"))
  let cancel_warm =
    query.fetch(client, def, "item", fn(outcome) {
      ffi.vec_push(events, #("throw-warm", outcome))
      throw_error("warm callback")
    })
  cancel_warm()
  let _ =
    query.fetch(client, def, "item", fn(outcome) {
      ffi.vec_push(events, #("next-warm", outcome))
    })
  ffi.vec_to_list(events)
  |> should.equal([
    #("throw-live", Ok("stored")),
    #("next-live", Ok("stored")),
    #("throw-warm", Ok("stored")),
    #("next-warm", Ok("stored")),
  ])
  ffi.vec_length(starts) |> should.equal(1)
  ffi.vec_to_list(cancellations) |> should.equal([])
  query.peek(client, def, "item")
  |> should.equal(query.Success("stored", False, 100))
}

@target(javascript)
fn start_task(
  task: command.Command(msg),
  receive: fn(Option(msg)) -> Nil,
) -> fn() -> Nil {
  let assert command.Task(run: run, ..) = task
  run(receive, fn(error) { panic as error })
}

@target(javascript)
type QueryCancellation {
  InvalidateQuery
  RemoveQuery
  ClearQueries
  DetachWaiters
}

@target(javascript)
pub fn query_commands_distinguish_cancellation_from_failure_and_ignore_stale_runs_test() {
  list.each(
    [InvalidateQuery, RemoveQuery, ClearQueries, DetachWaiters],
    fn(cancel) {
      let #(def, starts, cancellations) = controlled_query("command")
      let client = query.new_client_with_options(client_options())
      let plain = ffi.vec_new()
      let fallible = ffi.vec_new()
      let plain_command =
        query.fetch_command(client, def, "job", fn(result) { result })
      let typed_command =
        query.fallible_fetch_command(client, def, "job")
        |> command.match(Ok, Error)
      let detach_plain =
        start_task(plain_command, fn(message) { ffi.vec_push(plain, message) })
      let detach_typed =
        start_task(typed_command, fn(message) {
          ffi.vec_push(fallible, message)
        })
      let assert [#("job", stale)] = ffi.vec_to_list(starts)
      case cancel {
        InvalidateQuery -> query.invalidate_entry(client, def, "job")
        RemoveQuery -> query.remove_data(client, def, "job")
        ClearQueries -> query.clear(client)
        DetachWaiters -> {
          detach_plain()
          ffi.vec_to_list(cancellations) |> should.equal([])
          query.peek(client, def, "job") |> should.equal(query.Loading)
          detach_typed()
        }
      }
      ffi.vec_to_list(plain) |> should.equal([None])
      ffi.vec_to_list(fallible)
      |> should.equal([Some(Error(query.FetchCancelled))])
      ffi.vec_to_list(cancellations) |> should.equal(["job"])
      query.peek(client, def, "job") |> should.equal(query.Initial)

      let _ =
        start_task(plain_command, fn(message) { ffi.vec_push(plain, message) })
      let _ =
        start_task(typed_command, fn(message) {
          ffi.vec_push(fallible, message)
        })
      let assert [_, #("job", current)] = ffi.vec_to_list(starts)
      stale(Ok("ghost"))
      query.peek(client, def, "job") |> should.equal(query.Loading)
      current(Error("offline"))
      ffi.vec_to_list(plain) |> should.equal([None, Some(Error("offline"))])
      ffi.vec_to_list(fallible)
      |> should.equal([
        Some(Error(query.FetchCancelled)),
        Some(Error(query.FetchFailed("offline"))),
      ])
      query.peek(client, def, "job")
      |> should.equal(query.Failure("offline", False, None))
    },
  )
}

// 4. Native history traversal without browser globals

@target(javascript)
type FakeHistory {
  FakeHistory(
    driver: traversal.Driver,
    port: router.HistoryPort,
    turn: fn() -> Bool,
    go_calls: ffi.Vec(Int),
  )
}

@target(javascript)
fn as_history_entry(entry: traversal.ObservedEntry) -> router.HistoryEntry {
  router.HistoryEntry(entry.0, option_map_stamp(entry.1))
}

@target(javascript)
fn option_map_stamp(stamp: Option(traversal.Stamp)) -> Option(router.EntryId) {
  case stamp {
    Some(#(lineage, key, index)) -> Some(router.EntryId(lineage, key, index))
    None -> None
  }
}

@target(javascript)
fn observe_entry(entry: traversal.ManagedEntry) -> traversal.ObservedEntry {
  #(entry.0, Some(entry.1))
}

@target(javascript)
fn fake_history(initial_url: String) -> FakeHistory {
  let entries = ffi.new_ref([#(initial_url, #("test-lineage", "entry-0", 0))])
  let index = ffi.new_ref(0)
  let next_key = ffi.new_ref(0)
  let listener = ffi.new_ref(None)
  let pending = ffi.new_ref([])
  let go_calls = ffi.vec_new()
  let current = fn() {
    ffi.get_ref(entries) |> list.drop(ffi.get_ref(index)) |> list.first
  }
  let write = fn(url, at, replacing) {
    increment(next_key)
    let entry = #(
      url,
      #("test-lineage", "entry-" <> int.to_string(ffi.get_ref(next_key)), at),
    )
    let pages = ffi.get_ref(entries)
    let tail = case replacing {
      True -> list.drop(pages, at + 1)
      False -> []
    }
    ffi.set_ref(entries, list.append(list.take(pages, at), [entry, ..tail]))
    ffi.set_ref(index, at)
    Ok(entry)
  }
  let driver =
    traversal.new(
      traversal.NativeHistoryOps(
        open: fn() { current() |> result.replace_error("empty history") },
        current: fn() {
          current()
          |> result.map(observe_entry)
          |> result.replace_error("empty history")
        },
        push: fn(url) { write(url, ffi.get_ref(index) + 1, False) },
        replace: fn(url) { write(url, ffi.get_ref(index), True) },
        go: fn(delta) {
          ffi.vec_push(go_calls, delta)
          ffi.set_ref(pending, list.append(ffi.get_ref(pending), [delta]))
          Ok(Nil)
        },
        listen: fn(on_pop) {
          ffi.set_ref(listener, Some(on_pop))
          Ok(fn() { ffi.set_ref(listener, None) })
        },
      ),
    )
  let port =
    router.HistoryPort(
      open: fn() {
        driver.open()
        |> result.map(fn(entry) { entry |> observe_entry |> as_history_entry })
      },
      current: fn() { driver.current() |> result.map(as_history_entry) },
      push: fn(url) {
        driver.push(url)
        |> result.map(fn(entry) { entry |> observe_entry |> as_history_entry })
      },
      replace: fn(url) {
        driver.replace(url)
        |> result.map(fn(entry) { entry |> observe_entry |> as_history_entry })
      },
      go: fn(delta) {
        driver.request_go(delta)
        |> result.map(fn(_) { router.RequestedTraversal })
      },
      listen: fn(on_pop) {
        driver.listen(fn(entry) { on_pop(as_history_entry(entry)) })
      },
    )
  let turn = fn() {
    case ffi.get_ref(pending) {
      [] -> False
      [delta, ..rest] -> {
        ffi.set_ref(pending, rest)
        let target = ffi.get_ref(index) + delta
        case target >= 0 && target < list.length(ffi.get_ref(entries)) {
          False -> Nil
          True -> {
            ffi.set_ref(index, target)
            let assert Ok(entry) = current()
            case ffi.get_ref(listener) {
              Some(notify) -> notify(observe_entry(entry))
              None -> Nil
            }
          }
        }
        True
      }
    }
  }
  FakeHistory(driver, port, turn, go_calls)
}

@target(javascript)
pub fn accepted_pop_becomes_compensation_target_and_its_echo_is_silent_test() {
  let fake = fake_history("/zero")
  let driver = fake.driver
  let initial = driver.open() |> should.be_ok
  let middle = driver.push("/middle") |> should.be_ok
  let end = driver.push("/end") |> should.be_ok
  let pops = ffi.vec_new()
  let unlisten =
    driver.listen(fn(entry) {
      ffi.vec_push(pops, entry)
      entry != observe_entry(initial)
    })
    |> should.be_ok
  driver.request_go(-1) |> should.equal(Ok(Nil))
  driver.current() |> should.equal(Ok(observe_entry(end)))
  fake.turn() |> should.be_true
  driver.current() |> should.equal(Ok(observe_entry(middle)))
  driver.request_go(-1) |> should.equal(Ok(Nil))
  fake.turn() |> should.be_true
  ffi.vec_to_list(fake.go_calls) |> should.equal([-1, -1, 1])
  ffi.vec_to_list(pops)
  |> should.equal([observe_entry(middle), observe_entry(initial)])
  fake.turn() |> should.be_true
  driver.current() |> should.equal(Ok(observe_entry(middle)))
  ffi.vec_to_list(pops)
  |> should.equal([observe_entry(middle), observe_entry(initial)])
  fake.turn() |> should.be_false
  unlisten()
}

@target(javascript)
pub fn reentrant_go_during_handling_runs_after_commit_test() {
  let fake = fake_history("/zero")
  let driver = fake.driver
  let _ = driver.open() |> should.be_ok
  let _ = driver.push("/one") |> should.be_ok
  let _ = driver.push("/two") |> should.be_ok
  let calls_inside = ffi.vec_new()
  let pops = ffi.vec_new()
  let unlisten =
    driver.listen(fn(entry) {
      ffi.vec_push(pops, entry.0)
      case entry.0 {
        "/one" -> {
          let queued = driver.request_go(-1)
          ffi.vec_push(calls_inside, #(queued, ffi.vec_to_list(fake.go_calls)))
        }
        _ -> Nil
      }
      True
    })
    |> should.be_ok
  driver.request_go(-1) |> should.equal(Ok(Nil))
  fake.turn() |> should.be_true
  ffi.vec_to_list(calls_inside) |> should.equal([#(Ok(Nil), [-1])])
  ffi.vec_to_list(fake.go_calls) |> should.equal([-1, -1])
  ffi.vec_to_list(pops) |> should.equal(["/one"])
  fake.turn() |> should.be_true
  ffi.vec_to_list(pops) |> should.equal(["/one", "/zero"])
  unlisten()
}

@target(javascript)
pub fn go_queued_during_compensation_waits_for_the_restored_stamp_test() {
  list.each([True, False], fn(request_during_pop) {
    let fake = fake_history("/zero")
    let driver = fake.driver
    let _ = driver.open() |> should.be_ok
    let _ = driver.push("/blocked") |> should.be_ok
    let _ = driver.push("/committed") |> should.be_ok
    let pops = ffi.vec_new()
    let queued = ffi.vec_new()
    let unlisten =
      driver.listen(fn(entry) {
        ffi.vec_push(pops, entry.0)
        case entry.0 == "/blocked", request_during_pop {
          True, True -> {
            let request = driver.request_go(-1)
            ffi.vec_push(queued, #(request, ffi.vec_to_list(fake.go_calls)))
          }
          _, _ -> Nil
        }
        entry.0 != "/blocked"
      })
      |> should.be_ok
    driver.request_go(-1) |> should.equal(Ok(Nil))
    fake.turn() |> should.be_true
    case request_during_pop {
      True -> ffi.vec_to_list(queued) |> should.equal([#(Ok(Nil), [-1])])
      False -> driver.request_go(-2) |> should.equal(Ok(Nil))
    }
    ffi.vec_to_list(fake.go_calls) |> should.equal([-1, 1])
    fake.turn() |> should.be_true
    ffi.vec_to_list(pops) |> should.equal(["/blocked"])
    // A request relative to the rejected entry is rebased after the echo.
    ffi.vec_to_list(fake.go_calls) |> should.equal([-1, 1, -2])
    fake.turn() |> should.be_true
    ffi.vec_to_list(pops) |> should.equal(["/blocked", "/zero"])
    router.current_url(fake.port) |> should.equal(Ok("/zero"))
    unlisten()
  })
}

@target(javascript)
type BrowserMessage {
  PushHref(String)
  ReplaceHref(String)
  PopUrl(String)
  PopRoute(String)
}

@target(javascript)
pub fn browser_router_helpers_use_the_provided_history_port_test() {
  let fake = fake_history("/start#first")
  let r = router.make(route.param("page"), fake.port, "missing") |> should.be_ok
  let app =
    component.logic(
      name: "Location",
      init: fn(_: Nil) { step.stay([]) },
      update: fn(_, events, msg) {
        case msg {
          PushHref(href) ->
            step.stay(events) |> step.run(router.browser_push_cmd(r, href))
          ReplaceHref(href) ->
            step.stay(events) |> step.run(router.browser_replace_cmd(r, href))
          PopUrl(_) | PopRoute(_) -> step.stay([msg, ..events])
        }
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.batch([
        router.browser_location_subscription(r, PopUrl),
        router.browser_route_subscription(r, PopRoute),
      ])
    })
    |> component.with_view(fn(_, _, _) { html.empty() })
  let p = play.mount(app, Nil)
  router.current_url(fake.port) |> should.equal(Ok("/start#first"))
  play.send(p, PushHref("/pushed?x=1#push"))
  router.current_url(fake.port) |> should.equal(Ok("/pushed?x=1#push"))
  router.current(r).action |> should.equal(router.NavPush)
  play.send(p, ReplaceHref("/changed?x=2#last"))
  router.current_url(fake.port) |> should.equal(Ok("/changed?x=2#last"))
  router.current(r).action |> should.equal(router.NavReplace)
  router.current(r).index |> should.equal(1)
  play.model(p) |> should.equal(Ok([]))

  let attempts = ffi.vec_new()
  let unblock =
    router.block(r, "unsaved", fn(attempt) { ffi.vec_push(attempts, attempt) })
  router.back(r) |> should.equal(Ok(router.Requested))
  fake.turn() |> should.be_true
  ffi.vec_to_list(attempts) |> should.equal([router.AttemptGo(0)])
  router.current(r).route |> should.equal("changed")
  fake.turn() |> should.be_true
  play.flush(p)
  router.current_url(fake.port) |> should.equal(Ok("/changed?x=2#last"))
  play.model(p) |> should.equal(Ok([]))
  unblock()

  router.back(r) |> should.equal(Ok(router.Requested))
  fake.turn() |> should.be_true
  play.flush(p)
  router.current(r).action |> should.equal(router.NavPop)
  router.current(r).route |> should.equal("start")
  let assert Ok(events) = play.model(p)
  list.length(events) |> should.equal(2)
  list.contains(events, PopUrl("/start#first")) |> should.be_true
  list.contains(events, PopRoute("start")) |> should.be_true
  play.dispose(p)
  router.dispose(r)
}

// 5. Shared host policy

@target(javascript)
const blocked_url = "javascript:blocked()"

@target(javascript)
pub fn animation_url_attributes_are_filtered_only_in_the_svg_namespace_test() {
  let names = ["to", "from", "by", "values"]
  let app =
    static_view("NamespacePolicy", fn(value) {
      let attrs = fn(node) {
        list.fold(names, node, fn(node, name) { html.attr(node, name, value) })
      }
      html.div([
        html.div([]) |> html.id("html-policy") |> attrs,
        html.svg([html.el("animate", []) |> html.id("svg-policy") |> attrs]),
      ])
    })
  let check_dom = fn(value, expected_svg) {
    list.each(names, fn(name) {
      dom_attr(by_id("html-policy"), name) |> should.equal(value)
      case expected_svg {
        Some(safe) -> dom_attr(by_id("svg-policy"), name) |> should.equal(safe)
        None -> dom_has_attr(by_id("svg-policy"), name) |> should.be_false
      }
    })
  }
  let check_test_host = fn(p, value, expected_svg) {
    let html_node = play.query_by_id(p, "html-policy") |> should.be_some
    let svg_node = play.query_by_id(p, "svg-policy") |> should.be_some
    list.each(names, fn(name) {
      test_host.get_attr(html_node, name) |> should.equal(Some(value))
      test_host.get_attr(svg_node, name) |> should.equal(expected_svg)
    })
  }
  let ssr = server.render_to_html(app, blocked_url)
  let _ = install_document("", "", "", ssr.html)
  check_dom(blocked_url, None)
  let p = play.mount(app, "/safe")
  check_test_host(p, "/safe", Some("/safe"))
  play.set_props(p, blocked_url)
  check_test_host(p, blocked_url, None)
  play.dispose(p)
  let container = install_document("", "", "", "")
  let root = browser_host.mount(app, blocked_url, container)
  check_dom(blocked_url, None)
  lui.dispose(root)
  let projected = scene.render(app, blocked_url)
  let html_node = scene.query_by_id(projected, "html-policy") |> should.be_some
  let svg_node = scene.query_by_id(projected, "svg-policy") |> should.be_some
  list.each(names, fn(name) {
    scene.get_attr(html_node, name) |> should.equal(Some(blocked_url))
    scene.get_attr(svg_node, name) |> should.be_none
  })
}

@target(javascript)
pub fn boolean_presence_and_checked_property_agree_across_hosts_test() {
  let app =
    static_view("BooleanPolicy", fn(enabled) {
      html.input()
      |> html.id("boolean-policy")
      |> html.attr("type", "checkbox")
      |> html.disabled(enabled)
      |> html.hidden(enabled)
      |> html.bool_attr("required", enabled)
      |> html.bool_attr("checked", enabled)
    })
  let names = ["disabled", "hidden", "required", "checked"]
  let check_dom = fn(enabled) {
    let control = by_id("boolean-policy")
    list.each(names, fn(name) {
      dom_has_attr(control, name) |> should.equal(enabled)
    })
    dom_checked(control) |> should.equal(enabled)
  }
  list.each([True, False], fn(enabled) {
    let ssr = server.render_to_html(app, enabled)
    let _ = install_document("", "", "", ssr.html)
    check_dom(enabled)
    let container = install_document("", "", "", "")
    let root = browser_host.mount(app, enabled, container)
    check_dom(enabled)
    lui.dispose(root)
    use p <- play.with_mounted(app, enabled)
    let test_node = play.query_by_id(p, "boolean-policy") |> should.be_some
    let scene_node =
      scene.render(app, enabled)
      |> scene.query_by_id("boolean-policy")
      |> should.be_some
    let expected = case enabled {
      True -> Some("")
      False -> None
    }
    list.each(names, fn(name) {
      test_host.get_attr(test_node, name) |> should.equal(expected)
      scene.get_attr(scene_node, name) |> should.equal(expected)
    })
    test_host.get_checked(test_node) |> should.equal(enabled)
    scene.get_checked(scene_node) |> should.equal(enabled)
  })
}

@target(javascript)
pub fn direct_events_stay_on_target_while_unhandled_clicks_bubble_test() {
  let direct = ["focus", "blur", "scroll", "mouseenter", "mouseleave"]
  let app =
    component.simple(
      name: "EventPolicy",
      init: fn() { step.stay("idle") },
      update: fn(_, event) { step.stay(event) },
      view: fn(_, event) {
        let target =
          list.fold(
            direct,
            html.span([html.text(event)]) |> html.id("event-target"),
            fn(node, name) {
              html.on(node, name, view.default_event_options(), fn(_) {
                Some("target:" <> name)
              })
            },
          )
        let parent =
          html.div([target, html.span([]) |> html.id("event-bare")])
          |> html.on_click("parent:click")
        list.fold(direct, parent, fn(node, name) {
          html.on(node, name, view.default_event_options(), fn(_) {
            Some("parent:" <> name)
          })
        })
      },
    )
  let ssr = server.render_to_html(app, Nil)
  ssr.html
  |> should.equal(
    "<div><span id=\"event-target\">idle</span><span id=\"event-bare\"></span></div>",
  )
  let p = play.mount(app, Nil)
  let projected = scene.render(app, Nil)
  list.each(direct, fn(event) {
    play.fire_by_id(p, "event-target", event, view.EmptyPayload)
    |> should.equal(Ok(True))
    play.fire_by_id(p, "event-bare", event, view.EmptyPayload)
    |> should.equal(Ok(False))
    play.text(p) |> should.equal("target:" <> event)
    let after =
      scene.fire_by_id(projected, "event-target", event, view.EmptyPayload)
      |> should.be_ok
    scene.last_handled(after) |> should.be_true
    let after =
      scene.fire_by_id(after, "event-bare", event, view.EmptyPayload)
      |> should.be_ok
    scene.last_handled(after) |> should.be_false
    scene.model(after) |> should.equal("target:" <> event)
  })
  play.click_by_id(p, "event-target") |> should.equal(Ok(True))
  play.text(p) |> should.equal("parent:click")
  scene.click_by_id(projected, "event-target")
  |> should.be_ok
  |> scene.model
  |> should.equal("parent:click")
  play.dispose(p)

  let container = install_document("", "", "", "")
  let root = browser_host.mount(app, Nil, container)
  let target = by_id("event-target")
  let bare = by_id("event-bare")
  let dispatch_direct =
    compile_direct_dispatch(
      "(node, type, scroll) => scroll({ dispatchEvent(event) { event.type = type; node.dispatchEvent(event); } })",
    )
  list.each(direct, fn(event) {
    listener_count(container, event) |> should.equal(0)
    listener_count(target, event) |> should.equal(1)
    listener_count(bare, event) |> should.equal(0)
    dispatch_direct(target, event, scroll)
    renderer.flush_sync(root)
    browser_host.text_content(container) |> should.equal("target:" <> event)
    dispatch_direct(bare, event, scroll)
    renderer.flush_sync(root)
    browser_host.text_content(container) |> should.equal("target:" <> event)
  })
  let _ = click(target)
  renderer.flush_sync(root)
  browser_host.text_content(container) |> should.equal("parent:click")
  lui.dispose(root)
}

// 6. Atomic SSR subtree rollback, including a previous value at the same path

@target(javascript)
pub fn ssr_rollback_restores_overwritten_state_and_all_four_journal_streams_test() {
  let marker =
    component.logic(
      name: "Marker",
      init: step.stay,
      update: fn(_, label, _: Nil) { step.stay(label) },
    )
    |> component.with_state_codec(codec.string())
    |> component.with_head(fn(label, _) { [head.Meta(label, label)] })
    |> component.with_view(fn(_, label, _) { html.span([html.text(label)]) })
  let deferred =
    component.lazy_load("Deferred", fn(_, _) {
      panic as "SSR must not start the loader"
    })
  let placeholder = fn(key, label) {
    component.lazy_child_plain(
      deferred,
      key,
      Nil,
      fn() { html.text(label) },
      html.text,
    )
  }
  let row =
    component.logic(
      name: "Row",
      init: fn(props: #(String, Bool)) { step.stay(props.0) },
      update: fn(_, label, _: Nil) { step.stay(label) },
    )
    |> component.with_state_codec(codec.string())
    |> component.with_view(fn(_, label, props: #(String, Bool)) {
      case props.1 {
        False -> html.p([html.text(label)])
        True ->
          html.section([
            html.text(label),
            component.child_plain(marker, "inside", "discard-meta"),
            placeholder("inside", "discard-deferred"),
            html.lazy("throw", Nil, fn(_) { throw_error("subtree failed") }),
          ])
      }
    })
  let app =
    static_view("Journal", fn(fail) {
      html.div([
        component.child_plain(marker, "before", "keep-meta"),
        placeholder("before", "keep-deferred"),
        // Element wrappers do not contribute to SSR owner paths. Both rows
        // intentionally address Row[same], but the first is already committed.
        html.div([component.child_plain(row, "same", #("original", False))]),
        component.child_with(
          row,
          #("overwrite", fail),
          component.child_options("same")
            |> component.with_fallback(fn(error) {
              html.strong([html.text(error)])
            }),
        ),
        html.text("after"),
      ])
    })
  let row_path = "Journal[]/Row[same]"
  let read_state = fn(parsed, path) {
    hydrate.state_at(parsed, path)
    |> should.be_some
    |> codec.from_dynamic(codec.string(), _)
    |> should.be_ok
  }
  let control =
    server.render_to_html(app, False).state_json
    |> hydrate.parse_state
    |> should.be_ok
  read_state(control, row_path) |> should.equal("overwrite")

  let ssr = server.render_to_html(app, True)
  ssr.html
  |> should.equal(
    "<div><span>keep-meta</span>keep-deferred<div><p>original</p></div><strong>subtree failed</strong>after</div>",
  )
  let parsed = hydrate.parse_state(ssr.state_json) |> should.be_ok
  hydrate.state_count(parsed) |> should.equal(2)
  read_state(parsed, row_path) |> should.equal("original")
  read_state(parsed, "Journal[]/Marker[before]") |> should.equal("keep-meta")
  hydrate.state_at(parsed, row_path <> "/Marker[inside]") |> should.be_none
  hydrate.deferred_count(parsed) |> should.equal(1)
  hydrate.is_deferred(parsed, "Journal[]/Deferred[before]") |> should.be_true
  hydrate.is_deferred(parsed, row_path <> "/Deferred[inside]")
  |> should.be_false
  list.map(ssr.head.metas, fn(meta) { #(meta.name, meta.content) })
  |> should.equal([#(Some("keep-meta"), "keep-meta")])
}

// 7. Runtime identity and the read capability

@target(javascript)
type ThemeMessage {
  SetLight(String)
  SetDark(String)
}

@target(javascript)
pub fn shared_keys_with_the_same_name_route_reads_and_sends_by_identity_test() {
  let light = step.shared_key("theme")
  let dark = step.shared_key("theme")
  let unrelated: step.SharedKey(String, String) = step.shared_key("theme")
  let read_light = step.to_read_key(light)
  let read_dark = step.to_read_key(dark)
  let child =
    component.logic(
      name: "ThemeButtons",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, msg) {
        case msg {
          SetLight(value) -> step.stay(Nil) |> step.send(light, value)
          SetDark(value) -> step.stay(Nil) |> step.send(dark, value)
        }
      },
    )
    |> component.with_read(read_light)
    |> component.with_read(read_dark)
    |> component.with_view(fn(ctx, _, _) {
      let left = view.read(ctx, read_light) |> should.be_some
      let right = view.read(ctx, read_dark) |> should.be_some
      view.read(ctx, step.to_read_key(unrelated)) |> should.be_none
      html.div([
        html.button([html.text(left)])
          |> html.id("light")
          |> html.on_click(SetLight("ivory")),
        html.button([html.text(right)])
          |> html.id("dark")
          |> html.on_click(SetDark("navy")),
      ])
    })
  let app =
    component.logic(
      name: "ThemeOwner",
      init: fn(_: Nil) { step.stay(#("white", "black")) },
      update: fn(_, model, msg) {
        case msg {
          SetLight(value) -> step.stay(#(value, model.1))
          SetDark(value) -> step.stay(#(model.0, value))
        }
      },
    )
    |> component.with_shares(light, fn(model, _) { model.0 }, SetLight)
    |> component.with_shares(dark, fn(model, _) { model.1 }, SetDark)
    |> component.with_view(fn(_, _, _) {
      component.child_plain(child, "buttons", Nil)
    })
  use p <- play.with_mounted(app, Nil)
  play.text(p) |> should.equal("whiteblack")
  play.click_by_id(p, "dark") |> should.equal(Ok(True))
  play.model(p) |> should.equal(Ok(#("white", "navy")))
  play.text(p) |> should.equal("whitenavy")
  play.click_by_id(p, "light") |> should.equal(Ok(True))
  play.model(p) |> should.equal(Ok(#("ivory", "navy")))
  play.text(p) |> should.equal("ivorynavy")
}

@target(javascript)
pub fn independently_defined_badges_do_not_overwrite_each_other_in_one_registry_test() {
  let first = feature.define("Badge")
  let second = feature.define("Badge")
  let registry =
    feature.new()
    |> feature.provide(
      first,
      static_view("Gold", fn(label) { html.text("gold:" <> label) }),
    )
    |> feature.provide(
      second,
      static_view("Silver", fn(label) { html.text("silver:" <> label) }),
    )
  let app =
    static_view("Badges", fn(_: Nil) {
      html.div([
        feature.render_from_registry(
          registry,
          first,
          "first",
          "one",
          None,
          fn() { html.text("missing first") },
        ),
        feature.render_from_registry(
          registry,
          second,
          "second",
          "two",
          None,
          fn() { html.text("missing second") },
        ),
      ])
    })
  server.render_to_html(app, Nil).html
  |> should.equal("<div>gold:onesilver:two</div>")
  use p <- play.with_mounted(app, Nil)
  play.text(p) |> should.equal("gold:onesilver:two")
}

@target(javascript)
pub fn read_only_shares_refresh_views_parts_and_context_aware_updates_test() {
  let raw: step.ReadKey(Int) = step.read_key("temperature")
  let formatted: step.ReadKey(String) = step.read_key("temperature")
  let read_part =
    component.logic(
      name: "TemperaturePart",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, _: Nil) { step.stay(Nil) },
    )
    |> component.with_read(formatted)
    |> component.with_parts(fn(ctx, _, _) {
      let label = component.part_read(ctx, formatted) |> should.be_some
      part.new()
      |> part.id("thermometer")
      |> part.data("temperature", label)
      |> part.bind(ctx)
    })
  let reader =
    component.logic(
      name: "TemperatureReader",
      init: fn(_: Nil) { step.stay("no change") },
      update: fn(ctx, _, changed: Int) {
        let current = component.update_read(ctx, formatted) |> should.be_some
        step.stay(int.to_string(changed) <> ":" <> current)
      },
    )
    |> component.with_read(formatted)
    |> component.with_read_on_change(raw, Some)
    |> component.with_view(fn(ctx, notification, _) {
      let label = view.read(ctx, formatted) |> should.be_some
      html.text(label <> "/" <> notification)
    })
  let app =
    component.logic(
      name: "Thermostat",
      init: fn(_: Nil) { step.stay(18) },
      update: fn(_, _, next) { step.stay(next) },
    )
    |> component.with_shares_self_readonly(raw)
    |> component.with_shares_readonly(formatted, fn(model, _) {
      int.to_string(model) <> "C"
    })
    |> component.with_view(fn(_, _, _) {
      html.div([
        component.child_plain(reader, "reader", Nil),
        component.headless_child_plain(read_part, "part", Nil, fn(p) {
          html.span([]) |> html.with_part(p)
        }),
      ])
    })
  use p <- play.with_mounted(app, Nil)
  play.text(p) |> should.equal("18C/no change")
  let temperature = fn() {
    play.query_by_id(p, "thermometer")
    |> should.be_some
    |> test_host.get_attr("data-temperature")
  }
  temperature() |> should.equal(Some("18C"))
  play.send(p, 23)
  play.text(p) |> should.equal("23C/23:23C")
  temperature() |> should.equal(Some("23C"))
}

// 8. Typed keep-alive, Logic reuse, child options, routing, and scoped play

@target(javascript)
type CounterProps {
  CounterProps(id: String, keep: Bool)
}

@target(javascript)
pub fn typed_keep_alive_children_preserve_live_state_only_when_their_predicate_accepts_test() {
  let disposed = ffi.vec_new()
  let counter =
    component.logic(
      name: "KeepCounter",
      init: fn(_) { step.stay(0) },
      update: fn(_, count, delta: Int) { step.stay(count + delta) },
    )
    |> component.with_subscriptions(fn(_, props: CounterProps) {
      subscription.make("resource", "", fn(_) {
        fn() { ffi.vec_push(disposed, props.id) }
      })
    })
    |> component.with_view(fn(_, count, props) {
      html.button([html.text(int.to_string(count))])
      |> html.id(props.id)
      |> html.on_click(1)
    })
  let predicate = fn(count: Int, props: CounterProps) {
    count == 1 && props.keep
  }
  let app =
    static_view("KeepParent", fn(props) {
      let #(visible, eligible) = props
      html.when(visible, fn() {
        html.div([
          component.keep_alive_child(
            counter,
            "direct",
            CounterProps("ka-direct", eligible),
            Some,
            predicate,
          ),
          component.keep_alive_child_plain(
            counter,
            "plain",
            CounterProps("ka-plain", eligible),
            predicate,
          ),
          component.keep_alive_child_with(
            counter,
            CounterProps("ka-options", eligible),
            component.child_options("options"),
            predicate,
          ),
        ])
      })
    })
  use p <- play.with_mounted(app, #(True, True))
  let ids = ["ka-direct", "ka-plain", "ka-options"]
  let node_ids = fn() {
    list.map(ids, fn(id) {
      play.query_by_id(p, id) |> should.be_some |> test_host.node_id
    })
  }
  let click_all = fn() {
    list.each(ids, fn(id) { play.click_by_id(p, id) |> should.equal(Ok(True)) })
  }
  let initial_nodes = node_ids()
  click_all()
  play.text(p) |> should.equal("111")
  play.set_props(p, #(False, True))
  play.text(p) |> should.equal("")
  ffi.vec_to_list(disposed) |> should.equal([])
  play.set_props(p, #(True, True))
  node_ids() |> should.equal(initial_nodes)
  play.text(p) |> should.equal("111")

  // Same live models, but the latest props reject parking.
  play.set_props(p, #(True, False))
  play.set_props(p, #(False, False))
  list.sort(ffi.vec_to_list(disposed), string.compare)
  |> should.equal(list.sort(ids, string.compare))
  play.set_props(p, #(True, True))
  play.text(p) |> should.equal("000")
  list.zip(initial_nodes, node_ids())
  |> list.each(fn(pair) { should.not_equal(pair.0, pair.1) })

  // Props allow parking, but the predicate also sees the current model.
  click_all()
  click_all()
  play.text(p) |> should.equal("222")
  play.set_props(p, #(False, True))
  play.set_props(p, #(True, True))
  play.text(p) |> should.equal("000")
}

@target(javascript)
pub fn one_logic_definition_runs_in_view_parts_query_view_and_story_test() {
  let logic =
    component.logic(
      name: "Reuse",
      init: step.stay,
      update: fn(ctx, count, delta) {
        let next = count + component.update_props(ctx) * delta
        step.stay(next) |> step.emit(next)
      },
    )
  let pure = story.start_logic(logic, 3) |> story.send(2)
  story.model(pure) |> should.equal(9)
  story.emitted(pure) |> should.equal([9])
  let render_count = fn(count) {
    html.button([html.text(int.to_string(count))]) |> html.id("logic-count")
  }
  let normal =
    component.with_view(logic, fn(_, count, _) {
      render_count(count) |> html.on_click(2)
    })
  play.with_mounted(normal, 3, fn(p) {
    play.click_by_id(p, "logic-count") |> should.equal(Ok(True))
    play.text(p) |> should.equal("9")
    play.emitted(p) |> should.equal([9])
  })
  let parts =
    component.with_parts(logic, fn(ctx, count, _) {
      #(count, part.new() |> part.on_click(2) |> part.bind(ctx))
    })
  let parent =
    component.simple(
      name: "LogicPartHost",
      init: fn() { step.stay(0) },
      update: fn(_, count) { step.stay(count) },
      view: fn(_, count) {
        html.div([
          html.text(int.to_string(count) <> ":"),
          component.headless_child(parts, "counter", 3, Some, fn(parts) {
            render_count(parts.0) |> html.with_part(parts.1)
          }),
        ])
      },
    )
  play.with_mounted(parent, Nil, fn(p) {
    play.click_by_id(p, "logic-count") |> should.equal(Ok(True))
    play.text(p) |> should.equal("9:9")
  })
  let client = query.new_client_with_options(client_options())
  let def = manual_query("logic-label")
  let _ = query.set_data(client, def, "label", "cached")
  let observed =
    logic
    |> query.with_view(
      query.binding(client, def, fn(_, _) { "label" }),
      fn(_, count, _, selected) {
        html.div([
          render_count(count) |> html.on_click(2),
          html.text(query.get_or_else(selected, "missing")),
        ])
      },
    )
  use p <- play.with_mounted(observed, 3)
  play.click_by_id(p, "logic-count") |> should.equal(Ok(True))
  play.text(p) |> should.equal("9cached")
  play.emitted(p) |> should.equal([9])
}

@target(javascript)
type ChildEvent {
  Accepted(String)
  Ignored
}

@target(javascript)
pub fn child_options_scope_slots_and_choose_which_child_events_reach_the_parent_test() {
  let child =
    component.new(
      name: "Slotted",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, event, _) { step.stay(Nil) |> step.emit(event) },
      view: fn(_, _, _) {
        html.div([
          html.button([html.text("apply")])
            |> html.on_click(Accepted("applied")),
          html.button([html.text("skip")]) |> html.on_click(Ignored),
          html.slot("actions"),
        ])
      },
    )
  let app =
    component.simple(
      name: "SlotOptions",
      init: fn() { step.stay([]) },
      update: fn(events, event) { step.stay([event, ..events]) },
      view: fn(_, _) {
        html.div([
          component.child_with(
            child,
            Nil,
            component.child_options("total")
              |> component.on_child_event(fn(_) { "total" })
              |> component.with_slots([
                #(
                  "actions",
                  html.button([html.text("slot")])
                    |> html.on_click("parent slot"),
                ),
              ]),
          ),
          component.child_with(
            child,
            Nil,
            component.child_options("filtered")
              |> component.on_child_event_maybe(fn(event) {
                case event {
                  Accepted(value) -> Some(value)
                  Ignored -> None
                }
              }),
          ),
        ])
      },
    )
  use p <- play.with_mounted(app, Nil)
  let assert [apply_total, skip_total, slot, apply_filtered, skip_filtered] =
    play.query_tag(p, "button")
  play.click_node(p, skip_filtered) |> should.be_true
  play.model(p) |> should.equal(Ok([]))
  list.each([apply_total, skip_total, slot, apply_filtered], fn(node) {
    play.click_node(p, node) |> should.be_true
  })
  play.model(p)
  |> should.equal(Ok(["applied", "parent slot", "total", "total"]))
}

@target(javascript)
pub fn lazy_child_options_replace_loading_with_fallback_and_notify_once_test() {
  let reject = ffi.new_ref(None)
  let lazy: component.LazyComponent(Nil, Nil, Nil, Nil) =
    component.lazy_load("LazyOptions", fn(_, fail) {
      ffi.set_ref(reject, Some(fail))
    })
  let app =
    component.simple(
      name: "LazyHost",
      init: fn() { step.stay([]) },
      update: fn(errors, error) { step.stay([error, ..errors]) },
      view: fn(_, _) {
        html.div([
          component.lazy_child_with(
            lazy,
            Nil,
            component.child_options("widget")
              |> component.with_loading(fn() { html.text("loading widget") })
              |> component.with_fallback(fn(error) {
                html.text("fallback: " <> error)
              })
              |> component.with_on_failure(Some),
          ),
          html.text(" | sibling"),
        ])
      },
    )
  use p <- play.with_mounted(app, Nil)
  play.text(p) |> should.equal("loading widget | sibling")
  play.model(p) |> should.equal(Ok([]))
  let fail = ffi.get_ref(reject) |> should.be_some
  fail("unavailable")
  play.flush(p)
  play.text(p) |> should.equal("fallback: unavailable | sibling")
  play.model(p) |> should.equal(Ok(["unavailable"]))
  fail("late failure")
  play.flush(p)
  play.model(p) |> should.equal(Ok(["unavailable"]))
}

@target(javascript)
pub fn head_markup_separates_escaped_head_html_and_shell_attributes_test() {
  let app =
    component.logic(
      name: "Shell",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, _: Nil) { step.stay(Nil) },
    )
    |> component.with_head(fn(_, _) {
      [
        head.Title("A < B & C"),
        head.Lang("ar"),
        head.Dir(head.Rtl),
        head.HtmlClass("shell"),
        head.HtmlData("data-mode", "a\"b"),
        head.BodyClass("article"),
        head.BodyData("data-page", "<start>"),
      ]
    })
    |> component.with_view(fn(_, _, _) { html.empty() })
  let rendered = server.render_to_html(app, Nil)
  server.render_head_markup(rendered.head)
  |> should.equal(server.HeadMarkup(
    head_html: "<title>A &lt; B &amp; C</title>",
    html_attrs: "lang=\"ar\" dir=\"rtl\" class=\"shell\" data-mode=\"a&quot;b\"",
    body_attrs: "class=\"article\" data-page=\"&lt;start&gt;\"",
  ))
}

@target(javascript)
fn search_routes() -> route.Route(#(String, String)) {
  route.lit("items")
  |> route.slash_param("id")
  |> route.with_query(route.query_string_or("q", ""))
}

@target(javascript)
pub fn route_printing_returns_errors_for_unencodable_values_test() {
  let routes = search_routes() |> route.set_base("/app")
  let value = #("a/b", "x+y")
  route.print_url(routes, value) |> should.equal(Ok("/app/items/a%2Fb?q=x%2By"))
  route.print_path(routes, value) |> should.equal(Ok("/items/a%2Fb"))
  route.parse_url(routes, "/app/items/a%2Fb?q=x%2By")
  |> should.equal(Some(value))
  route.print_url(routes, #("", "ignored"))
  |> should.equal(Error(route.NoMatchingEncoder))
  route.print_path(routes, #("", "ignored"))
  |> should.equal(Error(route.NoMatchingEncoder))
}

@target(javascript)
type PatchMessage {
  PatchTo(#(String, String))
  PatchResult(Result(router.PatchOutcome, router.NavigationError))
}

@target(javascript)
pub fn patch_search_command_reports_navigated_stale_and_blocked_test() {
  let history = router.memory_history("/items/one?q=before#details")
  let r =
    router.make(search_routes(), history, #("missing", "")) |> should.be_ok
  let app =
    component.simple(
      name: "Patches",
      init: fn() { step.stay([]) },
      update: fn(outcomes, msg) {
        case msg {
          PatchTo(target) ->
            step.stay(outcomes)
            |> step.run(router.patch_search_command(
              r,
              target,
              router.ReplaceEntry,
              PatchResult,
            ))
          PatchResult(outcome) -> step.stay([outcome, ..outcomes])
        }
      },
      view: fn(_, _) { html.empty() },
    )
  use p <- play.with_mounted(app, Nil)
  let attempts = ffi.vec_new()
  let unblock =
    router.block(r, "normal navigation only", fn(attempt) {
      ffi.vec_push(attempts, attempt)
    })
  play.send(p, PatchTo(#("one", "after")))
  play.model(p) |> should.equal(Ok([Ok(router.PatchNavigated)]))
  router.current_url(history) |> should.equal(Ok("/items/one?q=after#details"))
  let location = router.current(r)
  play.send(p, PatchTo(#("two", "not here")))
  play.model(p)
  |> should.equal(Ok([Ok(router.PatchStale), Ok(router.PatchNavigated)]))
  router.current(r) |> should.equal(location)
  router.current_url(history) |> should.equal(Ok("/items/one?q=after#details"))
  ffi.vec_to_list(attempts) |> should.equal([])
  unblock()
  router.dispose(r)
  play.send(p, PatchTo(#("one", "disposed")))
  play.model(p)
  |> should.equal(
    Ok([
      Ok(router.PatchBlocked),
      Ok(router.PatchStale),
      Ok(router.PatchNavigated),
    ]),
  )
  router.current_url(history) |> should.equal(Ok("/items/one?q=after#details"))
}

@target(javascript)
fn scoped_lifecycle(log: ffi.Vec(String)) {
  component.logic(
    name: "ScopedPlay",
    init: fn(_: Nil) { step.stay(Nil) },
    update: fn(_, _, _: Nil) { step.stay(Nil) },
  )
  |> component.with_subscriptions(fn(_, _) {
    subscription.make("scoped", "", fn(_) {
      ffi.vec_push(log, "subscribe")
      fn() { ffi.vec_push(log, "unsubscribe") }
    })
  })
  |> component.with_view(fn(ctx, _, _) {
    html.span([html.text(view.path(ctx))])
    |> html.on_mount(
      mount.make("node", "", fn(_, _) {
        ffi.vec_push(log, "mount")
        fn() { ffi.vec_push(log, "unmount") }
      }),
    )
  })
}

@target(javascript)
pub fn with_mounted_returns_the_callback_value_and_cleans_up_before_return_test() {
  let log = ffi.vec_new()
  let #(value, tree) =
    play.with_mounted(scoped_lifecycle(log), Nil, fn(p) {
      list.sort(ffi.vec_to_list(log), string.compare)
      |> should.equal(["mount", "subscribe"])
      #(play.text(p), play.tree(p))
    })
  value |> should.equal("ScopedPlay[]")
  test_host.is_disposed(tree) |> should.be_true
  list.sort(ffi.vec_to_list(log), string.compare)
  |> should.equal(["mount", "subscribe", "unmount", "unsubscribe"])
}

@target(javascript)
pub fn with_mounted_options_keeps_options_and_cleans_up_when_callback_throws_test() {
  let log = ffi.vec_new()
  let captured = ffi.new_ref(None)
  let options =
    renderer.default_mount_options() |> renderer.with_root_key("custom")
  let outcome: Result(Nil, String) =
    ffi.try_call(fn() {
      use p <- play.with_mounted_options(scoped_lifecycle(log), Nil, options)
      ffi.set_ref(captured, Some(#(play.tree(p), play.text(p))))
      throw_error("callback failed")
    })
  outcome |> should.equal(Error("callback failed"))
  let #(tree, rendered) = ffi.get_ref(captured) |> should.be_some
  rendered |> should.equal("ScopedPlay[custom]")
  test_host.is_disposed(tree) |> should.be_true
  list.sort(ffi.vec_to_list(log), string.compare)
  |> should.equal(["mount", "subscribe", "unmount", "unsubscribe"])
}

// =============================================================================
// 9. Sign-Off P1 Soundness & Isolation Regressions
// =============================================================================

@target(javascript)
pub fn query_definitions_with_same_name_do_not_alias_live_values_or_codecs_test() {
  let client = query.new_client_with_options(client_options())
  let int_fetches = ffi.new_ref(0)
  let str_fetches = ffi.new_ref(0)
  let int_def: query.QueryDef(String, Int, String) =
    query.define(name: "shared", key_fn: fn(id) { id }, fetch: fn(_, resolve) {
      increment(int_fetches)
      resolve(Ok(99))
      fn() { Nil }
    })
  let str_def: query.QueryDef(String, String, String) =
    query.define(name: "shared", key_fn: fn(id) { id }, fetch: fn(_, resolve) {
      increment(str_fetches)
      resolve(Ok("fresh"))
      fn() { Nil }
    })
  let _ = query.set_data(client, int_def, "k", 42)
  query.peek(client, int_def, "k")
  |> should.equal(query.Success(42, False, 100))
  query.peek(client, str_def, "k") |> should.equal(query.Initial)

  let _ = query.set_data(client, str_def, "k", "hello")
  query.peek(client, int_def, "k")
  |> should.equal(query.Success(42, False, 100))
  query.peek(client, str_def, "k")
  |> should.equal(query.Success("hello", False, 100))

  // Textual wire-key invalidation still invalidates both live entries.
  query.invalidate_key(client, query.cache_key(int_def, "k"))
  let _ = query.fetch(client, int_def, "k", fn(_) { Nil })
  let _ = query.fetch(client, str_def, "k", fn(_) { Nil })
  ffi.get_ref(int_fetches) |> should.equal(1)
  ffi.get_ref(str_fetches) |> should.equal(1)
  query.peek(client, int_def, "k")
  |> should.equal(query.Success(99, False, 100))
  query.peek(client, str_def, "k")
  |> should.equal(query.Success("fresh", False, 100))

  // Registering codecs on both definitions sharing a name marks the name ambiguous
  // and refuses to serialize/cast through the wrong codec.
  query.register_codec(client, int_def, codec.int())
  query.register_codec(client, str_def, codec.string())
  let snap = query.dehydrate(client)
  string.contains(snap, "shared") |> should.be_false
}

@target(javascript)
pub fn query_dehydrate_excludes_row_redacted_by_later_callback_test() {
  let client = query.new_client_with_options(client_options())
  let alpha_def = manual_query("alpha")
  let beta_def = manual_query("beta")
  let _ = query.set_data(client, alpha_def, "1", "secret-alpha")
  let _ = query.set_data(client, beta_def, "1", "public-beta")

  let alpha_encodes = ffi.new_ref(0)
  query.register_codec(
    client,
    alpha_def,
    codec.json(
      encode: fn(v) {
        increment(alpha_encodes)
        json.string(v)
      },
      decode: decode.string,
    ),
  )
  query.register_codec(
    client,
    beta_def,
    codec.json(
      encode: fn(v) {
        // Later row marks the earlier, already-staged row redacted!
        query.register_codec(
          client,
          alpha_def |> query.with_redacted(True),
          codec.string(),
        )
        json.string(v)
      },
      decode: decode.string,
    ),
  )

  let snap = query.dehydrate(client)
  string.contains(snap, "secret-alpha") |> should.be_false
  string.contains(snap, "alpha:1") |> should.be_false
  string.contains(snap, "public-beta") |> should.be_true
  ffi.get_ref(alpha_encodes) |> should.equal(1)

  let script_snap = query.dehydrate_for_script(client)
  string.contains(script_snap, "secret-alpha") |> should.be_false
  string.contains(script_snap, "public-beta") |> should.be_true
}

@target(javascript)
pub fn child_and_keep_alive_reconciliation_remounts_different_definitions_with_same_name_and_key_test() {
  let int_row =
    component.logic(
      name: "Row",
      init: fn(_: Nil) { step.stay(0) },
      update: fn(_, n, delta: Int) { step.stay(n + delta) },
    )
    |> component.with_view(fn(_, n, _) {
      html.button([html.text("int:" <> int.to_string(n))])
      |> html.id("row-int")
      |> html.on_click(1)
    })

  let str_row =
    component.logic(
      name: "Row",
      init: fn(_: Nil) { step.stay("ok") },
      update: fn(_, s, suffix: String) { step.stay(s <> suffix) },
    )
    |> component.with_view(fn(_, s, _) {
      html.button([html.text("str:" <> s)])
      |> html.id("row-str")
      |> html.on_click("!")
    })

  let hl_int =
    component.logic(
      name: "HL",
      init: fn(_: Nil) { step.stay(10) },
      update: fn(_, n, _: Nil) { step.stay(n + 1) },
    )
    |> component.with_parts(fn(ctx, n, _) {
      #(n, part.new() |> part.id("hl-int") |> part.bind(ctx))
    })

  let hl_str =
    component.logic(
      name: "HL",
      init: fn(_: Nil) { step.stay("abc") },
      update: fn(_, s, _: Nil) { step.stay(s) },
    )
    |> component.with_parts(fn(ctx, s, _) {
      #(s, part.new() |> part.id("hl-str") |> part.bind(ctx))
    })

  let str_pred_seen = ffi.vec_new()
  // mode: 0 = int_row + hl_int, 1 = str_row + hl_str, 2 = hidden
  let app =
    static_view("SameNameParent", fn(mode: Int) {
      case mode {
        0 ->
          html.div([
            component.keep_alive_child_plain(int_row, "same-key", Nil, fn(n, _) {
              n >= 0
            }),
            component.headless_child_plain(hl_int, "hl-key", Nil, fn(p) {
              html.span([html.text(int.to_string(p.0))]) |> html.with_part(p.1)
            }),
          ])
        1 ->
          html.div([
            component.keep_alive_child_plain(str_row, "same-key", Nil, fn(s, _) {
              ffi.vec_push(str_pred_seen, string.length(s))
              string.length(s) > 0
            }),
            component.headless_child_plain(hl_str, "hl-key", Nil, fn(p) {
              html.span([html.text(p.0)]) |> html.with_part(p.1)
            }),
          ])
        _ -> html.div([])
      }
    })

  use p <- play.with_mounted(app, 0)
  play.click_by_id(p, "row-int") |> should.equal(Ok(True))
  play.text(p) |> should.equal("int:110")

  // Switch to different Component & HeadlessComponent sharing the same name/key/props!
  play.set_props(p, 1)
  play.text(p) |> should.equal("str:okabc")
  play.click_by_id(p, "row-str") |> should.equal(Ok(True))
  play.text(p) |> should.equal("str:ok!abc")

  // Hide to invoke the String keep-alive predicate: must see "ok!" (len 3), never Int!
  play.set_props(p, 2)
  let seen_lengths = ffi.vec_to_list(str_pred_seen)
  { seen_lengths != [] } |> should.be_true
  list.all(seen_lengths, fn(n) { n == 3 }) |> should.be_true

  // Restore parked String row -> preserved!
  play.set_props(p, 1)
  play.text(p) |> should.equal("str:ok!abc")
}

@target(javascript)
pub fn subscriptions_and_mounts_restart_on_incompatible_resource_families_test() {
  let sub_log = ffi.vec_new()
  let trigger_int = ffi.new_ref(fn() { Nil })
  let trigger_str = ffi.new_ref(fn() { Nil })
  let int_key: subscription.DirectKey(Int, String) =
    subscription.direct_key("direct")
  let str_key: subscription.DirectKey(String, String) =
    subscription.direct_key("direct")

  let sub_app =
    component.logic(
      name: "SubFamilyApp",
      init: fn(_: Bool) { step.stay([]) },
      update: fn(_, acc, msg: String) { step.stay([msg, ..acc]) },
    )
    |> component.with_subscriptions(fn(_, use_str: Bool) {
      case use_str {
        False ->
          subscription.direct(int_key, "k", 7, fn(get_int, emit) {
            ffi.vec_push(sub_log, "start:int")
            ffi.set_ref(trigger_int, fn() {
              emit("i:" <> int.to_string(get_int() + 1))
            })
            fn() { ffi.vec_push(sub_log, "stop:int") }
          })
        True ->
          subscription.direct(str_key, "k", "hi", fn(get_str, emit) {
            ffi.vec_push(sub_log, "start:str")
            ffi.set_ref(trigger_str, fn() {
              emit("s:" <> string.uppercase(get_str()))
            })
            fn() { ffi.vec_push(sub_log, "stop:str") }
          })
      }
    })
    |> component.with_view(fn(_, _, _) { html.empty() })

  play.with_mounted(sub_app, False, fn(p) {
    ffi.get_ref(trigger_int)()
    play.flush(p)
    play.model(p) |> should.equal(Ok(["i:8"]))
    play.set_props(p, True)
    ffi.vec_to_list(sub_log)
    |> should.equal(["start:int", "stop:int", "start:str"])
    ffi.get_ref(trigger_str)()
    play.flush(p)
    play.model(p) |> should.equal(Ok(["s:HI", "i:8"]))
  })

  // Mount: incompatible mapped sources with same name & args must restart cleanly.
  let mount_log = ffi.vec_new()
  let emit_int = ffi.new_ref(fn(_: Int) { Nil })
  let emit_str = ffi.new_ref(fn(_: String) { Nil })
  let int_mk: mount.MountKey(Int) = mount.mount_key("hook")
  let str_mk: mount.MountKey(String) = mount.mount_key("hook")

  let mount_app =
    component.logic(
      name: "MountFamilyApp",
      init: fn(_: Bool) { step.stay([]) },
      update: fn(_, acc, msg: String) { step.stay([msg, ..acc]) },
    )
    |> component.with_view(fn(_, _, use_str: Bool) {
      let hook = case use_str {
        False ->
          mount.make_keyed(int_mk, "same", fn(_, dispatch) {
            ffi.vec_push(mount_log, "start:int")
            ffi.set_ref(emit_int, dispatch)
            fn() { ffi.vec_push(mount_log, "stop:int") }
          })
          |> mount.map(fn(n) { "int:" <> int.to_string(n + 1) })
        True ->
          mount.make_keyed(str_mk, "same", fn(_, dispatch) {
            ffi.vec_push(mount_log, "start:str")
            ffi.set_ref(emit_str, dispatch)
            fn() { ffi.vec_push(mount_log, "stop:str") }
          })
          |> mount.map(fn(s) { "str:" <> string.uppercase(s) })
      }
      html.div([]) |> html.on_mount(hook)
    })

  use p <- play.with_mounted(mount_app, False)
  ffi.get_ref(emit_int)(5)
  play.flush(p)
  play.model(p) |> should.equal(Ok(["int:6"]))
  play.set_props(p, True)
  ffi.vec_to_list(mount_log)
  |> should.equal(["start:int", "stop:int", "start:str"])
  ffi.get_ref(emit_str)("ok")
  play.flush(p)
  play.model(p) |> should.equal(Ok(["str:OK", "int:6"]))
}

@target(javascript)
pub fn host_downcasts_and_uninitialized_play_model_return_errors_safely_test() {
  let dom_root = install_document("", "", "", "<div id=\"probe\"></div>")
  let #(_host, tree) = test_host.make_test_host()

  // Cross-host downcasts fail cleanly instead of casting through Erased.
  browser_host.to_dom_node(test_host.to_host_node(tree.root)) |> should.be_error
  browser_host.to_dom_node(fake_dom_shaped_host_node()) |> should.be_error
  test_host.to_test_node(browser_host.to_host_node(dom_root)) |> should.be_error

  // Same-host downcasts succeed.
  test_host.to_test_node(test_host.to_host_node(tree.root)) |> should.be_ok
  browser_host.to_dom_node(browser_host.to_host_node(dom_root)) |> should.be_ok

  // Live BrowserHost mount & hydrate callbacks deliver provenanced browser HostNodes.
  let seen_mounted = ffi.new_ref(False)
  let mounted_dom_app =
    static_view("BrowserMountProbe", fn(_: Nil) {
      html.div([])
      |> html.id("probe-el")
      |> html.on_mount(
        mount.make("probe", "1", fn(node, _dispatch) {
          let is_ok = result.is_ok(browser_host.to_dom_node(node))
          ffi.set_ref(seen_mounted, is_ok)
          fn() { Nil }
        }),
      )
    })
  let m_root = browser_host.mount(mounted_dom_app, Nil, dom_root)
  ffi.get_ref(seen_mounted) |> should.be_true
  renderer.dispose(m_root)

  let seen_hydrated = ffi.new_ref(False)
  let hyd_container =
    install_document("", "", "", "<div id=\"hyd-probe\"></div>")
  let hydrated_dom_app =
    static_view("BrowserHydrateProbe", fn(_: Nil) {
      html.div([])
      |> html.id("hyd-probe")
      |> html.on_mount(
        mount.make("probe", "2", fn(node, _dispatch) {
          let is_ok = result.is_ok(browser_host.to_dom_node(node))
          ffi.set_ref(seen_hydrated, is_ok)
          fn() { Nil }
        }),
      )
    })
  let h_root =
    hydrate.hydrate_with(
      hydrated_dom_app,
      Nil,
      hyd_container,
      hydrate.default_options(),
    )
  ffi.get_ref(seen_hydrated) |> should.be_true
  renderer.dispose(h_root)

  // Unsatisfied required ReadKey fails before init: play.model MUST return Error!
  let missing_key: step.ReadKey(String) = step.read_key("never-provided")
  let failing_root =
    component.logic(
      name: "MissingReadRoot",
      init: fn(_: Nil) { step.stay("never-set") },
      update: fn(_, m, _: Nil) { step.stay(m) },
    )
    |> component.with_read(missing_key)
    |> component.with_view(fn(_, m, _) { html.text(m) })

  play.with_mounted(failing_root, Nil, fn(p) {
    play.model(p) |> should.be_error
  })

  // Successfully initialized Nil model still returns Ok(Nil).
  let nil_root =
    component.logic(
      name: "NilModelRoot",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, m, _: Nil) { step.stay(m) },
    )
    |> component.with_view(fn(_, _, _) { html.text("ok") })

  use p <- play.with_mounted(nil_root, Nil)
  play.model(p) |> should.equal(Ok(Nil))
}

@target(javascript)
pub fn numeric_ingress_validates_safe_ints_finite_floats_dom_payloads_and_history_overflow_test() {
  // validation.parse_int & parse_float reject unsafe integers and non-finite floats.
  let parse_i = validation.parse_int("invalid int")
  let parse_f = validation.parse_float("invalid float")
  parse_i("9007199254740993") |> should.be_error
  parse_i("9007199254740991")
  |> should.equal(Ok(9_007_199_254_740_991))
  parse_f("1.0e999") |> should.be_error
  parse_f("3.5") |> should.equal(Ok(3.5))

  // route.int_param and route.query_int reject unsafe integers.
  let int_route = route.lit("n") |> route.slash_int("id")
  route.parse_url(int_route, "/n/9007199254740993") |> should.equal(None)
  route.parse_url(int_route, "/n/42") |> should.equal(Some(42))

  let q_route = route.lit("q") |> route.with_query(route.query_int("n"))
  route.parse_url(q_route, "/q?n=9007199254740993")
  |> should.equal(Some(#(Nil, None)))
  route.parse_url(q_route, "/q?n=7") |> should.equal(Some(#(Nil, Some(7))))

  // DOM event payload numbers are sanitized to finite floats and 32-bit ints.
  let container = install_document("", "", "", "")
  let seen = ffi.vec_new()
  let pointer_app =
    component.simple(
      name: "PointerSanitize",
      init: fn() { step.stay(Nil) },
      update: fn(_, payload: view.EventPayload) {
        ffi.vec_push(seen, payload)
        step.stay(Nil)
      },
      view: fn(_, _) {
        html.button([html.text("press")])
        |> html.id("ptr-btn")
        |> html.on_pointerdown(Some)
      },
    )
  let mounted = browser_host.mount(pointer_app, Nil, container)
  let btn = query_in(container, "#ptr-btn")
  let _ = dispatch_nonfinite_pointer(btn)
  renderer.flush_sync(mounted)
  let assert [
    view.PointerPayload(
      client_x:,
      client_y:,
      page_x:,
      page_y:,
      button:,
      buttons:,
      pointer_id:,
      ..,
    ),
  ] = ffi.vec_to_list(seen)
  client_x |> should.equal(0.0)
  client_y |> should.equal(0.0)
  page_x |> should.equal(0.0)
  page_y |> should.equal(0.0)
  button |> should.equal(0)
  buttons |> should.equal(0)
  pointer_id |> should.equal(0)
  renderer.dispose(mounted)

  // Browser history push from MAX_SAFE_INTEGER starts a fresh lineage at index 0.
  install_history()
  history_replace_max_safe_stamp("/start")
  let port = router.browser_history()
  let before = port.current() |> should.be_ok
  let before_id = before.id |> should.be_some
  before_id.lineage |> should.equal("old-lineage")
  before_id.index |> should.equal(9_007_199_254_740_991)
  let pushed = port.push("/next") |> should.be_ok
  let entry_id = pushed.id |> should.be_some
  entry_id.index |> should.equal(0)
  should.not_equal(entry_id.lineage, "old-lineage")
}

@target(javascript)
pub fn public_result_apis_return_error_instead_of_throwing_on_bad_input_test() {
  let _ = install_document("", "", "", "<div id=\"ok\"></div>")
  let app = static_view("SafeMount", fn(_: Nil) { html.text("hi") })
  browser_host.mount_selector(app, Nil, "[") |> should.be_error
  hydrate.hydrate_selector(app, Nil, "[", "{}") |> should.be_error

  // Route printers return Error(InvalidUriEncoding) on unpaired UTF-16 surrogates.
  let bad = unpaired_surrogate()
  let routes = search_routes()
  route.print_url(routes, #(bad, "ok"))
  |> should.equal(Error(route.InvalidUriEncoding))
  route.print_path(routes, #(bad, "ok"))
  |> should.equal(Error(route.InvalidUriEncoding))
  route.print_url(routes, #("ok", bad))
  |> should.equal(Error(route.InvalidUriEncoding))
  // Lossy query convenience API still escapes structural delimiters (&, =, #).
  let lossy = route.print_query_string([#("k", bad <> "&x=1#frag")])
  string.contains(lossy, "%26x%3D1%23frag") |> should.be_true
  string.contains(lossy, "&") |> should.be_false
  string.contains(lossy, "#") |> should.be_false
}

@target(javascript)
pub fn play_hydrate_records_emitted_events_and_lifecycle_log_test() {
  let app =
    component.logic(
      name: "HydratedEmitter",
      init: fn(_: Nil) { step.stay(0) },
      update: fn(_, count, _: Nil) {
        let next = count + 1
        step.stay(next) |> step.emit("emitted:" <> int.to_string(next))
      },
    )
    |> component.with_view(fn(_, count, _) {
      html.button([html.text(int.to_string(count))])
      |> html.id("hyd-btn")
      |> html.on_click(Nil)
    })

  let #(hyd_host, tree) = test_host.make_hydration_host()
  let h = hyd_host.host
  let btn = h.create_element("button")
  h.set_attr(btn, "id", "hyd-btn")
  h.append_child(btn, h.create_text("0"))
  h.append_child(tree.root, btn)

  let p = play.hydrate(hyd_host, tree, app, Nil, hydrate.default_options())
  play.click_by_id(p, "hyd-btn") |> should.equal(Ok(True))
  play.emitted(p) |> should.equal(["emitted:1"])
  { play.log(p) != [] } |> should.be_true
  play.dispose(p)
}

@target(javascript)
pub fn query_reclaims_inactive_revision_tombstones_while_preserving_declarative_resubscribe_test() {
  let client = query.new_client_with_options(client_options())
  let def = manual_query("ephemeral")
  // Create and remove many keys, then ensure declarative observer still tracks remove + recreate.
  list.each(["k1", "k2", "k3", "k4", "k5"], fn(k) {
    let _ = query.set_data(client, def, k, "v")
    query.remove_data(client, def, k)
  })
  query.size(client) |> should.equal(0)

  let comp =
    component.logic(
      name: "EphemeralView",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, m, _: Nil) { step.stay(m) },
    )
    |> query.with_view(
      query.binding(client, def, fn(_, _) { "k1" }),
      fn(_, _, _, res) { html.text(query.get_or_else(res, "missing")) },
    )

  use p <- play.with_mounted(comp, Nil)
  play.text(p) |> should.equal("missing")
  let _ = query.set_data(client, def, "k1", "born")
  play.flush(p)
  play.text(p) |> should.equal("born")
  query.remove_data(client, def, "k1")
  play.flush(p)
  play.text(p) |> should.equal("missing")
  let _ = query.set_data(client, def, "k1", "reborn")
  play.flush(p)
  play.text(p) |> should.equal("reborn")
}

@target(javascript)
pub fn switching_to_unregistered_mounted_feature_unmounts_old_feature_without_rewiring_callbacks_test() {
  let feat_a: feature.FeatureKey(Nil, Int) = feature.define("Panel")
  let feat_b: feature.FeatureKey(Nil, String) = feature.define("Panel")
  let unmounted = ffi.new_ref(False)
  let emit_from_a = ffi.new_ref(fn(_: Int) { Nil })

  let comp_a =
    component.logic(
      name: "PanelA",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_, _, n: Int) { step.stay(Nil) |> step.emit(n) },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("panel-a", "k", fn(emit) {
        ffi.set_ref(emit_from_a, emit)
        fn() { ffi.set_ref(unmounted, True) }
      })
    })
    |> component.with_view(fn(_, _, _) { html.span([html.text("panel-a")]) })

  let parent =
    component.logic(
      name: "FeatureSwitchParent",
      init: fn(_: Bool) { step.stay([]) },
      update: fn(_, log, msg: String) { step.stay([msg, ..log]) },
    )
    |> component.with_view(fn(_, _, use_b: Bool) {
      case use_b {
        False ->
          feature.render_mounted_feature(
            feat_a,
            "slot",
            Nil,
            fn(n) { Some("int:" <> int.to_string(n + 1)) },
            fn() { html.text("loading-a") },
            fn(err) { html.text("err-a:" <> err) },
          )
        True ->
          feature.render_mounted_feature(
            feat_b,
            "slot",
            Nil,
            fn(s) { Some("str:" <> string.uppercase(s)) },
            fn() { html.text("missing-b") },
            fn(err) { html.text("err-b:" <> err) },
          )
      }
    })

  let opts =
    renderer.default_mount_options()
    |> feature.provide_in_mount_options(feat_a, comp_a)

  use p <- play.with_mounted_options(parent, False, opts)
  play.text(p) |> should.equal("panel-a")
  ffi.get_ref(emit_from_a)(41)
  play.flush(p)
  play.model(p) |> should.equal(Ok(["int:42"]))

  // Switch to unregistered feat_b sharing display name & child key: must unmount A cleanly!
  play.set_props(p, True)
  ffi.get_ref(unmounted) |> should.be_true
  string.starts_with(play.text(p), "err-b:Missing feature:") |> should.be_true

  // Stale emission from A must never reach B's String callback!
  ffi.get_ref(emit_from_a)(99)
  play.flush(p)
  play.model(p) |> should.equal(Ok(["int:42"]))
}

@target(javascript)
pub fn removing_one_of_two_same_name_mounts_stops_removed_mount_and_blocks_stale_dispatch_test() {
  let log = ffi.vec_new()
  let emit_a = ffi.new_ref(fn(_: Int) { Nil })
  let emit_b = ffi.new_ref(fn(_: String) { Nil })
  let mk_a: mount.MountKey(Int) = mount.mount_key("hook")
  let mk_b: mount.MountKey(String) = mount.mount_key("hook")

  let app =
    component.logic(
      name: "DualMountApp",
      init: fn(_: Bool) { step.stay([]) },
      update: fn(_, acc, msg: String) { step.stay([msg, ..acc]) },
    )
    |> component.with_view(fn(_, _, keep_both: Bool) {
      let hook_a =
        mount.make_keyed(mk_a, "v1", fn(_, dispatch) {
          ffi.vec_push(log, "start:a")
          ffi.set_ref(emit_a, dispatch)
          fn() { ffi.vec_push(log, "stop:a") }
        })
        |> mount.map(fn(n) { "a:" <> int.to_string(n) })
      let hook_b =
        mount.make_keyed(mk_b, "v1", fn(_, dispatch) {
          ffi.vec_push(log, "start:b")
          ffi.set_ref(emit_b, dispatch)
          fn() { ffi.vec_push(log, "stop:b") }
        })
        |> mount.map(fn(s) { "b:" <> s })
      case keep_both {
        True -> html.div([]) |> html.on_mount(hook_a) |> html.on_mount(hook_b)
        False -> html.div([]) |> html.on_mount(hook_b)
      }
    })

  use p <- play.with_mounted(app, True)
  ffi.vec_to_list(log) |> should.equal(["start:a", "start:b"])
  ffi.get_ref(emit_a)(1)
  ffi.get_ref(emit_b)("ok")
  play.flush(p)
  play.model(p) |> should.equal(Ok(["b:ok", "a:1"]))

  // Drop hook_a while keeping same-name hook_b: hook_a MUST stop and hook_b MUST stay alive!
  play.set_props(p, False)
  ffi.vec_to_list(log) |> should.equal(["start:a", "start:b", "stop:a"])

  // Retained dispatcher from stopped hook_a must be ignored; hook_b continues delivering!
  ffi.get_ref(emit_a)(99)
  ffi.get_ref(emit_b)("still-live")
  play.flush(p)
  play.model(p) |> should.equal(Ok(["b:still-live", "b:ok", "a:1"]))
}

@internal
pub type JsOnlyTarget
