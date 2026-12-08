import gleam/dict
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import lui
import lui/codec
import lui/component
import lui/feature
import lui/head.{
  BodyClass, BodyData, Dir, HtmlClass, HtmlData, JsonLd, Lang, Link, Meta, Rtl,
  Title, TitleTemplate,
}
import lui/html
import lui/html/server
import lui/html/subscription as html_sub
import lui/internal/attribute.{Html, Svg}
import lui/internal/ffi
import lui/internal/policy
import lui/part
import lui/query
import lui/route
import lui/router
import lui/step
import lui/subscription
import lui/testing/story
import lui/validation
import lui/view.{BoolProp, FloatProp, IntProp, StringProp}

// =============================================================================
// 1. Codec & Wire Parity Tests (Dual Target: BEAM + JS)
// =============================================================================

pub fn portable_codec_primitives_and_safe_int_bounds_test() {
  let int_c = codec.int()
  codec.to_json_string(int_c, 0) |> should.equal(Ok("0"))
  codec.to_json_string(int_c, 9_007_199_254_740_991)
  |> should.equal(Ok("9007199254740991"))
  codec.to_json_string(int_c, -9_007_199_254_740_991)
  |> should.equal(Ok("-9007199254740991"))
  codec.from_json_string(int_c, "9007199254740991")
  |> should.equal(Ok(9_007_199_254_740_991))
  codec.from_json_string(int_c, "-9007199254740991")
  |> should.equal(Ok(-9_007_199_254_740_991))
  codec.from_json_string(int_c, "9007199254740992")
  |> should.equal(Error("expected safe integer"))
  codec.from_json_string(int_c, "-9007199254740992")
  |> should.equal(Error("expected safe integer"))
  // Integral float forms accepted by JSON/JS int codec
  codec.from_json_string(int_c, "1.0") |> should.equal(Ok(1))
  codec.from_json_string(int_c, "1e0") |> should.equal(Ok(1))
  codec.from_json_string(int_c, "-0") |> should.equal(Ok(0))
  codec.from_json_string(int_c, "-0.0") |> should.equal(Ok(0))
  codec.from_json_string(int_c, "1.5")
  |> should.equal(Error("expected safe integer"))
  codec.from_json_string(int_c, "\"1\"")
  |> should.equal(Error("expected safe integer"))
  // Trailing tokens rejected
  codec.from_json_string(int_c, "1 2")
  |> should.equal(Error("invalid JSON"))
  codec.from_json_string(int_c, "")
  |> should.equal(Error("invalid JSON"))
}

pub fn portable_codec_float_and_signed_zero_test() {
  let flt_c = codec.float()
  codec.to_json_string(flt_c, 0.0) |> should.equal(Ok("0"))
  codec.to_json_string(flt_c, -0.0) |> should.equal(Ok("0"))
  codec.from_json_string(flt_c, "42") |> should.equal(Ok(42.0))
  codec.from_json_string(flt_c, "3.25") |> should.equal(Ok(3.25))
  let assert Ok(neg_zero) = codec.from_json_string(flt_c, "-0.0")
  ffi.is_negative_zero(neg_zero) |> should.be_true
  // Non-finite exponent overflow rejected
  case codec.from_json_string(flt_c, "1e9999") {
    Error(_) -> Nil
    Ok(_) -> should.fail()
  }
}

pub fn portable_codec_nested_list_option_and_custom_json_test() {
  let opt_opt_int = codec.option(codec.option(codec.int()))
  codec.to_json_string(opt_opt_int, None) |> should.equal(Ok("[]"))
  codec.to_json_string(opt_opt_int, Some(None)) |> should.equal(Ok("[[]]"))
  codec.to_json_string(opt_opt_int, Some(Some(7))) |> should.equal(Ok("[[7]]"))
  codec.from_json_string(opt_opt_int, "[]") |> should.equal(Ok(None))
  codec.from_json_string(opt_opt_int, "[[]]") |> should.equal(Ok(Some(None)))
  codec.from_json_string(opt_opt_int, "[[7]]")
  |> should.equal(Ok(Some(Some(7))))
  codec.from_json_string(opt_opt_int, "null")
  |> should.equal(Error("wire shape mismatch"))
  codec.from_json_string(opt_opt_int, "[1,2]")
  |> should.equal(Error("wire shape mismatch"))

  let list_str = codec.list(codec.string())
  codec.to_json_string(list_str, ["a", "b"])
  |> should.equal(Ok("[\"a\",\"b\"]"))
  codec.from_json_string(list_str, "[\"a\",\"b\"]")
  |> should.equal(Ok(["a", "b"]))
  codec.from_json_string(list_str, "[\"a\",1]")
  |> should.equal(Error("wire shape mismatch"))

  // Custom JSON object codec + duplicate key last-member-wins parity
  let obj_codec =
    codec.json(
      encode: fn(pair: #(String, Int)) {
        json.object([
          #("label", json.string(pair.0)),
          #("count", json.int(pair.1)),
        ])
      },
      decode: {
        use label <- decode.field("label", decode.string)
        use count <- decode.field("count", decode.int)
        decode.success(#(label, count))
      },
    )
  codec.from_json_string(
    obj_codec,
    "{\"label\":\"first\",\"label\":\"second\",\"count\":1,\"count\":9}",
  )
  |> should.equal(Ok(#("second", 9)))

  let assert Ok(wire_str) = codec.to_json_string(obj_codec, #("ok", 5))
  codec.from_json_string(obj_codec, wire_str)
  |> should.equal(Ok(#("ok", 5)))

  // Custom codec returning null
  let null_codec =
    codec.json(encode: fn(_) { json.null() }, decode: decode.success(Nil))
  codec.to_json_string(null_codec, Nil) |> should.equal(Ok("null"))
  codec.from_json_string(null_codec, "null") |> should.equal(Ok(Nil))

  // Throwing encoder -> sanitized "encoder failed"
  let throwing_codec =
    codec.json(
      encode: fn(_: Int) { panic as "secret-db-token" },
      decode: decode.int,
    )
  codec.to_json_string(throwing_codec, 1)
  |> should.equal(Error("encoder failed"))
}

// =============================================================================
// 2. Policy, Attribute, Escaping & Subscription Keying Parity Tests
// =============================================================================

pub fn portable_attribute_and_policy_parity_test() {
  attribute.valid_tag_name(Html, "div") |> should.be_true
  attribute.valid_tag_name(Html, "my-widget") |> should.be_true
  attribute.valid_tag_name(Html, "1div") |> should.be_false
  attribute.valid_tag_name(Html, "bad:tag") |> should.be_false
  attribute.valid_tag_name(Svg, "linearGradient") |> should.be_true
  attribute.valid_tag_name(Svg, "bad_svg") |> should.be_false

  attribute.valid_attribute_name(Html, "data-ok") |> should.be_true
  attribute.valid_attribute_name(Html, "data-eui") |> should.be_false
  attribute.valid_attribute_name(Html, "DATA-EUI") |> should.be_false
  attribute.valid_attribute_name(Html, "bad=attr") |> should.be_false
  attribute.valid_attribute_name(Svg, "xlink:href") |> should.be_true
  attribute.valid_attribute_name(Svg, "a:b:c") |> should.be_false

  attribute.valid_style_name("background-color") |> should.be_true
  attribute.valid_style_name("--brand-color") |> should.be_true
  attribute.valid_style_name("--") |> should.be_false
  attribute.valid_style_name("color;evil") |> should.be_false

  attribute.valid_data_attribute("data-theme") |> should.be_true
  attribute.valid_data_attribute("data-") |> should.be_false
  attribute.valid_data_attribute("data-eui") |> should.be_false

  policy.blocked_url_attr(Html, "href", "  \t\nJaVaScRiPt:alert(1)")
  |> should.be_true
  policy.blocked_url_attr(Html, "href", "vbscript:msgbox(1)")
  |> should.be_true
  policy.blocked_url_attr(Html, "href", "https://example.com")
  |> should.be_false
  policy.blocked_url_attr(Svg, "from", "javascript:evil()")
  |> should.be_true
  policy.blocked_url_attr(Html, "from", "javascript:evil()")
  |> should.be_false

  policy.allow_head_link_attr("media", "screen") |> should.be_true
  policy.allow_head_link_attr("onclick", "evil()") |> should.be_false
  policy.allow_head_link_attr("ONLOAD", "evil()") |> should.be_false
  policy.allow_head_link_attr("rel", "stylesheet") |> should.be_false
  policy.allow_head_link_attr("data-eui", "x") |> should.be_false

  policy.escape_text("<a> & \"b\"") |> should.equal("&lt;a&gt; &amp; \"b\"")
  policy.escape_attr("<a> & \"b\"")
  |> should.equal("&lt;a&gt; &amp; &quot;b&quot;")
  policy.escape_script_json("{\"a\":\"</script>\u{2028}\u{2029}\"}")
  |> should.equal("{\"a\":\"\\u003c/script>\\u2028\\u2029\"}")

  // Scoped ID escaping with ASCII & astral Unicode scalar (0x1F600 == 128512 == "2r5s" base-36)
  view.id_of("Root[k]/Child[1]", "btn", Some("a/b-\u{1F600}"))
  |> should.equal("Root_2j_k_2l__1b_Child_2j_1_2l_-btn-a_1b_b_19__2r5s_")

  // Subscription key_of parity including StrDep quoting and -0.0
  subscription.key_of("poll:feed", [
    subscription.StrDep("1"),
    subscription.IntDep(1),
    subscription.FloatDep(-0.0),
    subscription.BoolDep(True),
    subscription.NullDep,
  ])
  |> should.equal("poll::feed:\"1\",1,-0,true,null")
}

// =============================================================================
// 3. SSR Rendering, Overwrite Rollback, Diagnostics, Head, Slots, Headless, Features
// =============================================================================

pub fn portable_ssr_full_render_and_script_escaping_test() {
  let theme_key = step.read_key("theme")

  let leaf =
    component.logic(
      name: "Leaf",
      init: fn(seed: Int) { step.stay(seed) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_read(theme_key)
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_head(fn(m, _) {
      [
        Title("Item " <> int.to_string(m)),
        Meta(name: "description", content: "desc <tag>"),
        JsonLd(json: "{\"x\":\"</script>\u{2028}\"}", key: Some("ld")),
        HtmlClass("theme-active"),
        BodyData("data-ready", "yes"),
      ]
    })
    |> component.with_view(fn(ctx, m, _) {
      let theme = view.read_or(ctx, theme_key, "none")
      html.div([
        html.textarea() |> view.with_prop("value", StringProp("hello <ta>")),
        html.input()
          |> view.with_prop("value", IntProp(m))
          |> view.with_prop("checked", BoolProp(True)),
        html.span([html.text(theme <> ":" <> int.to_string(m))]),
        view.element("svg", [
          view.element("path", []) |> view.with_attr("d", "M0 0"),
          view.element("foreignObject", [html.span([html.text("fo")])]),
        ])
          |> view.with_attr("viewBox", "0 0 10 10"),
      ])
      |> html.id(view.id(ctx, "card"))
      |> html.class("card")
      |> view.with_attr("disabled", "")
      |> view.with_attr("href", "javascript:evil()")
      |> view.with_attr("data-eui", "forbidden")
      |> view.with_prop("value", FloatProp(1.0))
    })

  let root =
    component.logic(
      name: "Root",
      init: fn(v: String) { step.stay(v) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_shares_readonly(theme_key, fn(m, _) { m })
    |> component.with_restore(True)
    |> component.with_state_codec(codec.string())
    |> component.with_head(fn(_, _) {
      [
        TitleTemplate("%s | App"),
        Lang("en"),
        Dir(Rtl),
        HtmlData("data-env", "ssr"),
        BodyClass("app-body"),
        Link(
          rel: "stylesheet",
          href: "/app.css",
          attrs: [#("media", "screen"), #("onclick", "bad()")],
          key: Some("css"),
        ),
      ]
    })
    |> component.with_view(fn(_ctx, _m, _p) {
      component.child_plain(leaf, "k1", 42)
    })

  let res =
    server.render_to_html_with(
      root,
      "dark</script>",
      server.default_options()
        |> server.with_root_key("main")
        |> server.with_static(True),
    )

  string.contains(res.html, "disabled") |> should.be_true
  string.contains(res.html, "javascript:") |> should.be_false
  string.contains(res.html, "data-eui") |> should.be_false
  string.contains(res.html, "value=\"1\"") |> should.be_true
  string.contains(res.html, "<textarea>hello &lt;ta&gt;</textarea>")
  |> should.be_true
  string.contains(res.html, "<input value=\"42\" checked>") |> should.be_true
  string.contains(res.html, "dark&lt;/script&gt;:42") |> should.be_true
  string.contains(
    res.html,
    "<svg viewBox=\"0 0 10 10\"><path d=\"M0 0\"></path><foreignObject><span>fo</span></foreignObject></svg>",
  )
  |> should.be_true

  // Script-escaped state JSON contains both root and child states, static=true
  string.contains(res.state_json, "\\u003c/script>") |> should.be_true
  string.contains(res.state_json, "\"static\":true") |> should.be_true
  string.contains(res.state_json, "\"Root[main]/Leaf[k1]\":42")
  |> should.be_true

  // Head folding & HeadMarkup
  let markup = server.render_head_markup(res.head)
  string.contains(markup.head_html, "<title>Item 42 | App</title>")
  |> should.be_true
  string.contains(markup.head_html, "content=\"desc &lt;tag&gt;\"")
  |> should.be_true
  string.contains(markup.head_html, "\\u003c/script>\\u2028")
  |> should.be_true
  string.contains(markup.head_html, "media=\"screen\"") |> should.be_true
  string.contains(markup.head_html, "onclick") |> should.be_false
  string.contains(markup.html_attrs, "lang=\"en\"") |> should.be_true
  string.contains(markup.html_attrs, "dir=\"rtl\"") |> should.be_true
  string.contains(markup.html_attrs, "class=\"theme-active\"") |> should.be_true
  string.contains(markup.html_attrs, "data-env=\"ssr\"") |> should.be_true
  string.contains(markup.body_attrs, "class=\"app-body\"") |> should.be_true
  string.contains(markup.body_attrs, "data-ready=\"yes\"") |> should.be_true
}

pub fn portable_ssr_overwrite_rollback_all_four_streams_test() {
  let ok_row =
    component.logic(
      name: "Row",
      init: fn(v: Int) { step.stay(v) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_head(fn(_, _) { [Title("Good Row")] })
    |> component.with_view(fn(_, m, _) {
      html.span([html.text("ok:" <> int.to_string(m))])
    })

  let missing_feat = feature.define("MissingFeat")

  // Overwrites Row[same], pushes a deferred path, pushes a head, emits partial HTML, then fails!
  let failing_row =
    component.logic(
      name: "Row",
      init: fn(v: Int) { step.stay(v) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_head(fn(_, _) { [Title("Bad Row")] })
    |> component.with_view(fn(_, _m, _) {
      html.div([
        html.span([html.text("partial-leak")]),
        feature.render_mounted_feature(
          missing_feat,
          "d1",
          Nil,
          fn(_) { None },
          fn() { html.text("loading") },
          fn(_) { html.text("err") },
        ),
        // Invalid tag triggers mid-subtree render error after partial HTML & deferred write
        view.element("1bad-tag", []),
      ])
    })

  let root =
    component.simple(
      name: "Root",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([
          component.child_plain(ok_row, "same", 10),
          component.child_with(
            failing_row,
            999,
            component.child_options("same")
              |> component.with_fallback(fn(_) {
                html.span([html.text("recovered")])
              }),
          ),
        ])
      },
    )

  let res = server.render_to_html(root, Nil)
  res.html
  |> should.equal("<div><span>ok:10</span><span>recovered</span></div>")
  // Prior Row[same] state (10) MUST be restored (not deleted and not 999)
  string.contains(res.state_json, "\"Root[]/Row[same]\":10") |> should.be_true
  string.contains(res.state_json, "999") |> should.be_false
  // Deferred path from rolled-back subtree MUST be reverted
  string.contains(res.state_json, "\"deferred\":[]") |> should.be_true
  // Head from rolled-back subtree MUST be reverted
  res.head.title |> should.equal(Some("Good Row"))
}

pub fn portable_ssr_fallback_that_fails_and_head_reducer_throw_test() {
  let bad_child =
    component.simple(
      name: "Bad",
      init: fn() { panic as "boom" },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { html.text("never") },
    )

  let root =
    component.logic(
      name: "Root",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_head(fn(_, _) { [Title("WillFailReduce")] })
    |> component.with_head_reducer(fn(_, _, _) { panic as "reducer boom" })
    |> component.with_view(fn(_, _, _) {
      html.div([
        html.text("before"),
        component.child_with(
          bad_child,
          Nil,
          component.child_options("c1")
            |> component.with_fallback(fn(_) {
              html.div([
                html.text("partial-fb"),
                view.element("1invalid", []),
              ])
            }),
        ),
        html.text("after"),
      ])
    })

  let res = server.render_to_html(root, Nil)
  // Failing fallback rolls back its partial HTML; valid root HTML survives throwing head reducer!
  res.html |> should.equal("<div>beforeafter</div>")
  res.head |> should.equal(head.empty_resolved())
}

pub fn portable_ssr_slots_headless_features_and_lazy_test() {
  // Slot forwarding with receiver-relative slot paths & headless PartBuilder
  let panel =
    component.simple(
      name: "Panel",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { html.section([view.slot("body")]) },
    )

  let disclosure =
    component.new_headless(
      name: "Disclosure",
      init: fn(open: Bool) { step.stay(open) },
      update: fn(m, msg: Bool, _) { step.stay(msg || m) },
      parts: fn(ctx, open, _) {
        part.new()
        |> part.class("disc-btn")
        |> part.aria_expanded(open)
        |> part.attr("id", component.part_id(ctx, "trigger"))
        |> part.on_click(True)
        |> part.bind(ctx)
      },
    )

  let feat_key = feature.define("Banner")
  let banner_impl =
    component.simple(
      name: "BannerImpl",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { html.span([html.text("banner-ok")]) },
    )
  let registry = feature.empty() |> feature.provide(feat_key, banner_impl)
  let idle_lazy = component.lazy_load("Heavy", fn(_ok, _err) { Nil })

  let feat_consumer =
    component.logic(
      name: "FeatConsumer",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _, _) {
      feature.render_plain(ctx, feat_key, "f1", Nil, fn() {
        html.text("missing")
      })
    })

  let root =
    component.logic(
      name: "App",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> feature.with_features(registry)
    |> component.with_subscriptions(fn(_, _) {
      subscription.batch([
        html_sub.on_document("keydown", fn(_) { None }),
        html_sub.on_window("resize", fn(_) { None }),
        html_sub.every(1000, fn(_) { Nil }),
        html_sub.on_popstate(fn(_) { Nil }),
      ])
    })
    |> component.with_view(fn(_ctx, _, _) {
      html.div([
        component.child_with(
          panel,
          Nil,
          component.child_options("p1")
            |> component.with_slots([#("body", html.p([html.text("slotted")]))]),
        ),
        component.headless_child_plain(disclosure, "d1", True, fn(trigger_part) {
          html.button([html.text("Toggle")]) |> html.with_part(trigger_part)
        }),
        component.child_plain(feat_consumer, "fc1", Nil),
        component.lazy_child_plain(
          idle_lazy,
          "l1",
          Nil,
          fn() { html.span([html.text("loading-heavy")]) },
          fn(err) { html.text("err:" <> err) },
        ),
      ])
    })

  let res = server.render_to_html(root, Nil)
  string.contains(res.html, "<section><p>slotted</p></section>")
  |> should.be_true
  string.contains(res.html, "class=\"disc-btn\"") |> should.be_true
  string.contains(res.html, "aria-expanded=\"true\"") |> should.be_true
  string.contains(res.html, "<span>banner-ok</span>") |> should.be_true
  string.contains(res.html, "<span>loading-heavy</span>") |> should.be_true
  string.contains(res.state_json, "\"App[]/Heavy[l1]\"") |> should.be_true

  // Story test on dual target also preserves html/subscription metadata!
  let s = story.start(root, Nil)
  story.subscriptions(s)
  |> subscription.flatten
  |> list.length
  |> should.equal(4)
}

pub fn portable_head_utf16_sibling_order_parity_test() {
  // U+1F600 (UTF-16 0xD83D 0xDE00) < U+E000 (UTF-16 0xE000) in UTF-16 order,
  // whereas UTF-8 byte order puts U+E000 (0xEE) before U+1F600 (0xF0).
  let astral_child =
    head.HeadNode(
      path: "Root[]/C[\u{1F600}]",
      entries: [HtmlClass("astral-first")],
      reducer: None,
      children: [],
    )
  let pua_child =
    head.HeadNode(
      path: "Root[]/C[\u{E000}]",
      entries: [HtmlClass("pua-second")],
      reducer: None,
      children: [],
    )
  let tree =
    head.HeadNode(path: "Root[]", entries: [], reducer: None, children: [
      pua_child,
      astral_child,
    ])
  let resolved = head.fold_head_tree(tree)
  // Sibling order follows UTF-16 code unit order identically on BEAM and JS!
  resolved.html_classes |> should.equal(["astral-first", "pua-second"])
  // Signature length prefix uses UTF-16 code units (2 for U+1F600, not 4 UTF-8 bytes)
  let sig =
    head.resolved_signature(
      head.fold_head_tree(
        head.HeadNode(
          path: "R",
          entries: [Title("\u{1F600}")],
          reducer: None,
          children: [],
        ),
      ),
    )
  string.contains(sig, "2:\u{1F600}") |> should.be_true
}

// =============================================================================
// 4. Route, Static Router, RouteStack & Validation Dual-Target Tests
// =============================================================================

type AppRoute {
  Home
  User(id: Int, tab: String)
  NotFound
}

fn app_routes() -> route.Route(AppRoute) {
  let user_route =
    route.seq_right(route.lit("users"), route.int_param("id"))
    |> route.with_query(route.query_string_or("tab", "overview"))
    |> route.map(
      decode: fn(pair) { User(id: pair.0, tab: pair.1) },
      encode: fn(r) {
        case r {
          User(id, tab) -> Some(#(id, tab))
          Home | NotFound -> None
        }
      },
    )
  route.one_of([route.map_exact(route.root(), Home), user_route])
}

pub fn portable_route_router_static_and_stack_test() {
  let routes = app_routes()
  let r = router.static(routes, "/users/42?tab=hello+world#bio", NotFound)

  let loc = router.current(r)
  loc.route |> should.equal(User(id: 42, tab: "hello world"))
  loc.hash |> should.equal("#bio")
  loc.action |> should.equal(router.NavInitial)
  loc.seq |> should.equal(0)
  loc.index |> should.equal(0)

  // Static router blocks navigation cleanly
  router.push(r, Home) |> should.equal(Ok(router.Blocked))
  router.replace(r, Home) |> should.equal(Ok(router.Blocked))
  router.back(r) |> should.equal(Ok(router.Blocked))
  router.patch_search(r, Home, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchBlocked))

  // RouteStack pure operations & SSR rendering
  let stack =
    router.stack_init(Home)
    |> router.stack_push(User(id: 7, tab: "posts"))
  router.stack_depth(stack) |> should.equal(2)
  let assert Some(top) = router.stack_top(stack)
  top.route |> should.equal(User(id: 7, tab: "posts"))
  let popped = router.stack_pop(stack)
  router.stack_depth(popped) |> should.equal(1)

  // stack_follow on BEAM keeps the active screen alive across same-path #hash indices
  let followed_hash =
    router.stack_follow(
      routes,
      stack,
      router.Location(
        route: User(id: 7, tab: "posts"),
        url: "/users/7?tab=posts",
        hash: "#section-2",
        action: router.NavPush,
        seq: 2,
        index: 2,
      ),
    )
  router.stack_depth(followed_hash) |> should.equal(2)
  router.stack_top(followed_hash)
  |> should.equal(
    Some(router.StackEntry(id: 1, route: User(id: 7, tab: "posts"))),
  )

  // Scroll helpers compile & stay no-op on BEAM SSR
  router.scroll_to_hash("#bio") |> should.be_false

  // Shared component referencing router.subscription, route_subscription, scroll commands & push_noop compiles & renders on both targets
  let page =
    component.logic(
      name: "RoutedPage",
      init: fn(rt: router.Router(AppRoute)) {
        let initial = router.current(rt)
        step.stay(initial)
        |> step.run(router.scroll_to_hash_cmd(initial.hash))
        |> step.run(router.scroll_to_location_cmd(initial))
      },
      update: fn(_ctx, loc_state, msg: AppRoute) {
        case msg {
          Home ->
            step.stay(loc_state)
            |> step.run(router.push_noop(r, Home))
          _ -> step.stay(loc_state)
        }
      },
    )
    |> component.with_subscriptions(fn(_, rt) {
      subscription.batch([
        router.subscription(rt, fn(l) { l.route }),
        router.route_subscription(rt, fn(rt_val) { rt_val }),
      ])
    })
    |> component.with_view(fn(_, loc_state, _) {
      case loc_state.route {
        User(id, tab) -> html.div([html.text(int.to_string(id) <> ":" <> tab)])
        Home -> html.div([html.text("home")])
        NotFound -> html.div([html.text("404")])
      }
    })

  let ssr = server.render_to_html(page, r)
  ssr.html |> should.equal("<div>42:hello world</div>")

  // Validation parse_float handles normal floats, ints, and huge overflow ints safely
  validation.validate_field("3.5", validation.parse_float("bad"))
  |> should.equal(validation.Valid(3.5))
  validation.validate_field("10", validation.parse_float("bad"))
  |> should.equal(validation.Valid(10.0))
  let huge = "1" <> string.repeat("0", 400)
  validation.validate_field(huge, validation.parse_float("bad"))
  |> should.equal(validation.Invalid(["bad"]))

  // Also check top-level `lui` facade authoring builders work on both targets
  let simple_comp =
    lui.simple(
      name: "FacadeComp",
      init: fn() { lui.stay("ok") },
      update: fn(m, _: Nil) { lui.stay(m) },
      view: fn(_, m) { html.span([html.text(m)]) },
    )
  server.render_to_html(simple_comp, Nil).html
  |> should.equal("<span>ok</span>")
}

// =============================================================================
// 5. Astra Review Regressions: Combining-Mark Escaping, Codec Canonicalization & Float Parity
// =============================================================================

pub fn portable_combining_mark_escaping_and_delimiters_test() {
  // P0: combining marks after ASCII delimiters MUST NOT bypass HTML/attr/script escaping on BEAM
  policy.escape_attr("a\"\u{0301}b&\u{0301}<\u{0301}>\u{0301}")
  |> should.equal("a&quot;\u{0301}b&amp;\u{0301}&lt;\u{0301}&gt;\u{0301}")
  policy.escape_text("<\u{0301}&\u{0301}>\u{0301}")
  |> should.equal("&lt;\u{0301}&amp;\u{0301}&gt;\u{0301}")
  policy.escape_script_json(
    "{\"x\":\"<\u{0301}/script>\u{2028}\u{0301}\u{2029}\u{0301}\"}",
  )
  |> should.equal(
    "{\"x\":\"\\u003c\u{0301}/script>\\u2028\u{0301}\\u2029\u{0301}\"}",
  )

  // Attribute injection prevention in full SSR output
  let quote_comp =
    component.simple(
      name: "QuoteAttr",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([]) |> view.with_attr("title", "q\"\u{0301} onclick=evil()")
      },
    )
  server.render_to_html(quote_comp, Nil).html
  |> should.equal("<div title=\"q&quot;\u{0301} onclick=evil()\"></div>")

  // P1: path segment, query cache_key, subscription key_of, route query '+', head template '%s', class merge
  ffi.escape_path_segment("a/\u{0301}b\\\u{0301}[\u{0301}]\u{0301}")
  |> should.equal("a\\/\u{0301}b\\\\\u{0301}\\[\u{0301}\\]\u{0301}")

  let comb_q =
    query.define("ns%\u{0301}:\u{0301}*\u{0301}", fn(k: String) { k }, fn(_, _) {
      fn() { Nil }
    })
  query.cache_key(comb_q, "k%\u{0301}:\u{0301}*\u{0301}")
  |> should.equal(
    "q:ns%25\u{0301}%3A\u{0301}%2A\u{0301}:k%25\u{0301}%3A\u{0301}%2A\u{0301}",
  )

  subscription.key_of("poll:\u{0301}feed", [
    subscription.FloatDep(0.00000125),
    subscription.FloatDep(1.0e21),
    subscription.FloatDep(1.0e-7),
    subscription.FloatDep(-0.0),
  ])
  |> should.equal("poll::\u{0301}feed:0.00000125,1.0e21,1.0e-7,-0")

  let routes = app_routes()
  let r = router.static(routes, "/users/7?tab=a+\u{0301}b", NotFound)
  router.current(r).route |> should.equal(User(id: 7, tab: "a \u{0301}b"))

  // Route delimiters (#, ?, /, &, =) followed by combining marks MUST split identically on BEAM & JS
  let r_delim =
    router.static(
      routes,
      "/users/7?tab=\u{0301}x&\u{0301}k=1#\u{0301}bio",
      NotFound,
    )
  router.current(r_delim).route |> should.equal(User(id: 7, tab: "\u{0301}x"))
  router.current(r_delim).hash |> should.equal("#\u{0301}bio")

  let url_parts =
    route.split_url(
      "https://example.com/\u{0301}a/b?\u{0301}k=\u{0301}v#\u{0301}h",
    )
  url_parts.segments |> should.equal(["\u{0301}a", "b"])
  url_parts.hash |> should.equal("#\u{0301}h")
  dict.get(url_parts.query, "\u{0301}k") |> should.equal(Ok(["\u{0301}v"]))

  let q_dict =
    route.parse_query_string("?\u{0301}a=\u{0301}1&\u{0301}b=\u{0301}2")
  dict.get(q_dict, "\u{0301}a") |> should.equal(Ok(["\u{0301}1"]))
  dict.get(q_dict, "\u{0301}b") |> should.equal(Ok(["\u{0301}2"]))

  // U+0D4E (Prepend) forms a grapheme cluster with following `/`; both JS & BEAM stay code-unit/byte exact
  route.normalize_base("/a\u{0D4E}/") |> should.equal("/a\u{0D4E}")
  route.normalize_base(" \u{0301}/a/") |> should.equal("/\u{0301}/a")
  route.split_url("https://a\u{0D4E}/\u{0301}b").pathname
  |> should.equal("/\u{0301}b")

  // Head template substitution: combining mark after `%s` AND literal `$&` / `$$` titles
  let templated =
    head.fold_head_tree(
      head.HeadNode(
        path: "R",
        entries: [TitleTemplate("%s\u{0301} | App")],
        reducer: None,
        children: [
          head.HeadNode(
            path: "R/C",
            entries: [Title("Page")],
            reducer: None,
            children: [],
          ),
        ],
      ),
    )
  templated.title |> should.equal(Some("Page\u{0301} | App"))
  head.apply_template("%s | App", "$& $$") |> should.equal("$& $$ | App")

  // Head class-token splitting & Pattern_White_Space trimming parity (NBSP preserved, U+200E trimmed)
  head.fold_head([
    HtmlClass("a \u{0301}b"),
    HtmlClass("\u{0301}b"),
    HtmlClass("\r\u{0301}b"),
    HtmlClass("\u{00A0}x"),
    HtmlClass("\u{200E}y"),
    HtmlClass("\u{200E}\u{0301}z"),
  ]).html_classes
  |> should.equal(["a", "\u{0301}b", "\u{00A0}x", "y", "\u{0301}z"])

  // merge_token_lists_fast parity including combining marks and CR-only fast path
  ffi.merge_token_lists_fast("a \u{0301}b", "\u{0301}b c")
  |> should.equal("a \u{0301}b c")
  ffi.merge_token_lists_fast("a\rb", "b")
  |> should.equal("a\rb b")
  ffi.merge_token_lists_fast("a\rb c", "b")
  |> should.equal("a b c")
}

pub fn portable_codec_json_canonical_serialized_bytes_test() {
  // Duplicate keys MUST emit only the validated last-member-wins representation
  // so overwritten secrets or unsafe integers NEVER leak into serialized bytes.
  let secret_overwrite_codec =
    codec.json(
      encode: fn(_: Nil) {
        json.object([
          #("secret", json.string("leaked-token")),
          #("secret", json.string("public")),
        ])
      },
      decode: decode.success(Nil),
    )
  let assert Ok(public_bytes) =
    codec.to_json_string(secret_overwrite_codec, Nil)
  public_bytes |> should.equal("{\"secret\":\"public\"}")
  string.contains(public_bytes, "leaked-token") |> should.be_false

  // Negative zero inside custom JSON canonicalizes to "0" identically to JS JSON.stringify
  let neg_zero_codec =
    codec.json(
      encode: fn(_: Nil) { json.object([#("z", json.float(-0.0))]) },
      decode: decode.success(Nil),
    )
  codec.to_json_string(neg_zero_codec, Nil)
  |> should.equal(Ok("{\"z\":0}"))
}

pub fn portable_ssr_float_prop_ecma262_formatting_parity_test() {
  let float_inputs =
    component.simple(
      name: "FloatInputs",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([
          html.input() |> view.with_prop("value", FloatProp(0.00000125)),
          html.input() |> view.with_prop("value", FloatProp(0.000001)),
          html.input() |> view.with_prop("value", FloatProp(1.0e-7)),
          html.input() |> view.with_prop("value", FloatProp(1.25e-7)),
          html.input() |> view.with_prop("value", FloatProp(1.0e20)),
          html.input() |> view.with_prop("value", FloatProp(1.0e21)),
          html.input() |> view.with_prop("value", FloatProp(-1.25e21)),
          html.input() |> view.with_prop("value", FloatProp(-0.0)),
          html.input() |> view.with_prop("value", FloatProp(1.0)),
          html.input() |> view.with_prop("value", FloatProp(5.0e-324)),
        ])
      },
    )

  server.render_to_html(float_inputs, Nil).html
  |> should.equal(
    "<div>"
    <> "<input value=\"0.00000125\">"
    <> "<input value=\"0.000001\">"
    <> "<input value=\"1e-7\">"
    <> "<input value=\"1.25e-7\">"
    <> "<input value=\"100000000000000000000\">"
    <> "<input value=\"1e+21\">"
    <> "<input value=\"-1.25e+21\">"
    <> "<input value=\"0\">"
    <> "<input value=\"1\">"
    <> "<input value=\"5e-324\">"
    <> "</div>",
  )
}
