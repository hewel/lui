import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/option.{None, Some}
@target(javascript)
import lui
import lui/codec
import lui/component
import lui/feature
import lui/head.{
  BodyData, HtmlClass, JsonLd, Lang, Link, Meta, Title, TitleTemplate,
}
import lui/html
@target(javascript)
import lui/html/browser_host.{type DomNode}
@target(javascript)
import lui/html/hydrate
@target(erlang)
import lui/html/server
@target(javascript)
import lui/internal/ffi
import lui/part
import lui/query
@target(javascript)
import lui/renderer.{type MountedRoot}
import lui/route
import lui/router
import lui/step
import lui/view

pub type FixtureRoute {
  Home
  Project(id: Int, tab: String)
  NotFound
}

pub type RootModel {
  RootModel(count: Int, label: String)
}

pub type RootMsg {
  Inc
}

pub type FixtureProps {
  FixtureProps(
    initial_count: Int,
    badge_seed: Int,
    comb_badge_seed: Int,
    router: router.Router(FixtureRoute),
    query_client: query.QueryClient,
    lazy_chart: component.LazyComponent(Nil, Nil, Nil, Nil),
  )
}

fn fixture_routes() -> route.Route(FixtureRoute) {
  let proj =
    route.seq_right(route.lit("projects"), route.int_param("id"))
    |> route.with_query(route.query_string_or("tab", "overview"))
    |> route.map(
      decode: fn(pair) { Project(id: pair.0, tab: pair.1) },
      encode: fn(r) {
        case r {
          Project(id, tab) -> Some(#(id, tab))
          Home | NotFound -> None
        }
      },
    )
  route.one_of([route.map_exact(route.root(), Home), proj])
}

fn root_model_codec() -> codec.Codec(RootModel) {
  codec.json(
    encode: fn(m: RootModel) {
      json.object([
        #("count", json.int(m.count)),
        #("label", json.string(m.label)),
      ])
    },
    decode: {
      use count <- decode.field("count", decode.int)
      use label <- decode.field("label", decode.string)
      decode.success(RootModel(count:, label:))
    },
  )
}

fn user_query_def() -> query.QueryDef(Int, String, String) {
  query.define("user", fn(id: Int) { int.to_string(id) }, fn(_, _) {
    fn() { Nil }
  })
}

fn make_app(
  greet_key: feature.FeatureKey(String, Nil),
  user_q: query.QueryDef(Int, String, String),
) -> component.Component(FixtureProps, RootModel, RootMsg, Nil) {
  let badge =
    component.logic(
      name: "CounterBadge",
      init: fn(seed: Int) { step.stay(seed) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_head(fn(m, _) { [Title("Badge " <> int.to_string(m))] })
    |> component.with_view(fn(_, m, _) {
      html.span([html.text("badge:" <> int.to_string(m))])
      |> view.with_attr("data-role", "badge")
    })

  let comb_badge =
    component.logic(
      name: "CombBadge",
      init: fn(seed: Int) { step.stay(seed) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_view(fn(_, m, _) {
      html.span([html.text("comb:" <> int.to_string(m))])
      |> view.with_attr("data-role", "comb-badge")
    })

  let disclosure =
    component.new_headless(
      name: "Disclosure",
      init: fn(open: Bool) { step.stay(open) },
      update: fn(open, _: Nil, _) { step.stay(!open) },
      parts: fn(ctx, open, _) {
        part.new()
        |> part.class("disc-trigger")
        |> part.aria_expanded(open)
        |> part.attr("data-role", "disclosure-btn")
        |> part.attr("id", component.part_id(ctx, "btn"))
        |> part.on_click(Nil)
        |> part.bind(ctx)
      },
    )

  let greet_impl =
    component.simple(
      name: "GreetImpl",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.span([html.text("greet:beam")])
        |> view.with_attr("data-role", "feature")
      },
    )
  let _ = greet_impl

  let feat_consumer =
    component.logic(
      name: "FeatConsumer",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _, _) {
      feature.render_plain(ctx, greet_key, "g1", "beam", fn() {
        html.span([html.text("missing")])
      })
    })

  let user_bind =
    query.binding_from(fn(_, client) { client }, user_q, fn(_, _) { 1 })

  let user_view =
    component.logic(
      name: "UserView",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> query.with_view(user_bind, fn(_ctx, _m, _client, async_res) {
      let label = case async_res {
        query.Success(name, _, _) -> "User:" <> name
        _ -> "User:loading"
      }
      html.span([html.text(label)]) |> view.with_attr("data-role", "query-user")
    })

  let greet_comp =
    component.logic(
      name: "GreetBadge",
      init: fn(origin: String) { step.stay(origin) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_view(fn(_, m, _) {
      html.span([html.text("greet:" <> m)])
      |> view.with_attr("data-role", "feature")
    })

  let registry = feature.empty() |> feature.provide(greet_key, greet_comp)

  component.logic(
    name: "AppShell",
    init: fn(p: FixtureProps) {
      step.stay(RootModel(count: p.initial_count, label: "beam</script>"))
    },
    update: fn(_, m, msg) {
      case msg {
        Inc -> step.stay(RootModel(..m, count: m.count + 1))
      }
    },
  )
  |> component.with_restore(True)
  |> component.with_state_codec(root_model_codec())
  |> feature.with_features(registry)
  |> component.with_head(fn(m, _p) {
    [
      TitleTemplate("%s | BeamE2E"),
      Meta(name: "app-label", content: m.label),
      Link(
        rel: "stylesheet",
        href: "/beam.css",
        attrs: [#("media", "all")],
        key: Some("css"),
      ),
      JsonLd(
        json: "{\"count\":" <> int.to_string(m.count) <> "}",
        key: Some("ld"),
      ),
      Lang("en"),
      HtmlClass("beam-shell"),
      BodyData("data-origin", "beam"),
    ]
  })
  |> component.with_view(fn(_ctx, m, p) {
    let route_str = case router.current(p.router).route {
      Project(id, tab) -> "project:" <> int.to_string(id) <> ":" <> tab
      Home -> "home"
      NotFound -> "404"
    }
    html.main([
      html.button([html.text(int.to_string(m.count))])
        |> view.with_attr("data-role", "root-inc")
        |> html.on_click(Inc),
      html.span([html.text(m.label)])
        |> view.with_attr("data-role", "root-label")
        |> view.with_attr("data-quote-comb", "q\"\u{0301}end"),
      html.input()
        |> view.with_attr("data-role", "float-input")
        |> view.with_prop("value", view.FloatProp(0.00000125)),
      html.input()
        |> view.with_attr("data-role", "float-input-one")
        |> view.with_prop("value", view.FloatProp(1.0)),
      html.input()
        |> view.with_attr("data-role", "float-input-exp")
        |> view.with_prop("value", view.FloatProp(1.0e21)),
      component.child_plain(badge, "b1", p.badge_seed),
      component.child_plain(comb_badge, "k/\u{0301}comb", p.comb_badge_seed),
      component.headless_child_plain(disclosure, "d1", False, fn(trigger_part) {
        html.button([html.text("Toggle")]) |> html.with_part(trigger_part)
      }),
      component.child_plain(feat_consumer, "fc1", Nil),
      html.span([html.text(route_str)]) |> view.with_attr("data-role", "route"),
      component.child_plain(user_view, "uv1", p.query_client),
      view.element("svg", [
        view.element("path", []) |> view.with_attr("d", "M0 0"),
        view.element("foreignObject", [
          html.span([html.text("fo-ok")])
          |> view.with_attr("data-role", "fo-span"),
        ]),
      ])
        |> view.with_attr("viewBox", "0 0 10 10"),
      component.lazy_child_plain(
        p.lazy_chart,
        "chart1",
        Nil,
        fn() {
          html.span([html.text("loading-chart")])
          |> view.with_attr("data-lazy", "loading")
        },
        fn(err) { html.span([html.text("err:" <> err)]) },
      ),
    ])
  })
}

@target(erlang)
pub fn payload() -> String {
  let greet_key = feature.define("Greet")
  let user_q = user_query_def()
  let routes = fixture_routes()
  let static_router = router.static(routes, "/projects/7?tab=specs", NotFound)
  let base_qc =
    query.new_client() |> query.with_registered_codec(user_q, codec.string())
  let qc = case query.seed(base_qc, user_q, 1, "Ada", 123_456) {
    Ok(seeded) -> seeded
    Error(_) -> base_qc
  }
  let idle_chart = component.lazy_load("DeferredChart", fn(_ok, _err) { Nil })
  let app = make_app(greet_key, user_q)
  let ssr =
    server.render_to_html_with(
      app,
      FixtureProps(
        initial_count: 10,
        badge_seed: 99,
        comb_badge_seed: 777,
        router: static_router,
        query_client: qc,
        lazy_chart: idle_chart,
      ),
      server.default_options() |> server.with_root_key("e2e"),
    )
  let head_markup = server.render_head_markup(ssr.head)
  let query_json = query.dehydrate(qc)
  json.object([
    #("html", json.string(ssr.html)),
    #("stateJson", json.string(ssr.state_json)),
    #("queryJson", json.string(query_json)),
    #("headHtml", json.string(head_markup.head_html)),
    #("htmlAttrs", json.string(head_markup.html_attrs)),
    #("bodyAttrs", json.string(head_markup.body_attrs)),
  ])
  |> json.to_string
}

@target(javascript)
pub fn hydrate_fixture(
  container: DomNode,
  state_json: String,
  query_json: String,
  on_diag: fn(String) -> Nil,
) -> #(MountedRoot(RootMsg), fn() -> Nil) {
  let greet_key = feature.define("Greet")
  let user_q = user_query_def()
  let routes = fixture_routes()
  let static_router = router.static(routes, "/projects/7?tab=specs", NotFound)

  let qc = query.new_client()
  query.register_codec(qc, user_q, codec.string())
  let _ = query.hydrate(qc, query_json)

  let resolve_ref =
    ffi.new_ref(fn(_: component.Component(Nil, Nil, Nil, Nil)) { Nil })
  let lazy_chart =
    component.lazy_load("DeferredChart", fn(resolve, _reject) {
      ffi.set_ref(resolve_ref, resolve)
    })

  let loaded_chart =
    lui.simple(
      name: "DeferredChart",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.span([html.text("chart-ready")])
        |> view.with_attr("data-lazy", "loaded")
      },
    )

  let app = make_app(greet_key, user_q)
  let opts =
    hydrate.default_options()
    |> hydrate.with_root_key("e2e")
    |> hydrate.with_state_json(state_json)
    |> hydrate.with_codec_diagnostic(fn(d) {
      on_diag("codec:" <> d.target <> ":" <> d.message)
    })
    |> hydrate.with_on_error(fn(path, phase, msg) {
      on_diag("error:" <> path <> ":" <> phase <> ":" <> msg)
    })

  // Deliberately pass DIFFERENT client initial_count (0 != 10) and badge_seed (0 != 99)
  // so silent fresh mount CANNOT pass!
  let root =
    hydrate.hydrate_with(
      app,
      FixtureProps(
        initial_count: 0,
        badge_seed: 0,
        comb_badge_seed: 0,
        router: static_router,
        query_client: qc,
        lazy_chart: lazy_chart,
      ),
      container,
      opts,
    )

  let settle_lazy = fn() {
    let resolver = ffi.get_ref(resolve_ref)
    resolver(loaded_chart)
    lui.flush_sync(root)
  }

  #(root, settle_lazy)
}
