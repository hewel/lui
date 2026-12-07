@target(javascript)
import gleam/int
@target(javascript)
import gleam/option.{Some}
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/feature.{type FeatureKey}
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host
@target(javascript)
import lui/step

@target(javascript)
@external(javascript, "./bench_ffi.mjs", "schedule_microtask")
fn schedule_microtask(task: fn() -> Nil) -> Nil

@target(javascript)
pub type BreakerMessage {
  Break
}

@target(javascript)
pub type AppMessage {
  Failed
}

@target(javascript)
fn badge_view() -> Component(Nil, Nil, Nil, Nil) {
  component.simple(
    name: "BadgeView",
    init: fn() { step.stay(Nil) },
    update: fn(model, _message) { step.stay(model) },
    view: fn(_ctx, _model) { html.b([html.text("badge")]) },
  )
}

@target(javascript)
fn frame() -> Component(Nil, Nil, Nil, Nil) {
  component.simple(
    name: "Frame",
    init: fn() { step.stay(Nil) },
    update: fn(model, _message) { step.stay(model) },
    view: fn(_ctx, _model) { html.section([html.slot("body")]) },
  )
}

@target(javascript)
fn breaker() -> Component(Nil, Nil, BreakerMessage, Nil) {
  component.simple(
    name: "Breaker",
    init: fn() { step.stay(Nil) },
    update: fn(_model, message) {
      case message {
        Break -> panic as "broke"
      }
    },
    view: fn(_ctx, _model) {
      html.button([html.text("break")]) |> html.on_click(Break)
    },
  )
}

@target(javascript)
pub fn app(
  badge_key: FeatureKey(Nil, Nil),
) -> Component(Nil, Int, AppMessage, Nil) {
  let frame_comp = frame()
  let breaker_comp = breaker()
  component.logic(
    name: "App",
    init: fn(_props) { step.stay(0) },
    update: fn(_ctx, failures, message) {
      case message {
        Failed -> step.stay(failures + 1)
      }
    },
  )
  |> feature.reads_features
  |> component.with_view(fn(ctx, failures, _props) {
    component.child_with(
      frame_comp,
      Nil,
      component.child_options("frame")
        |> component.with_slots([
          #(
            "body",
            html.fragment([
              feature.render_with(
                ctx,
                badge_key,
                Nil,
                component.child_options("badge")
                  |> component.with_loading(fn() {
                    html.i([html.text("loading")])
                  }),
              ),
              component.child_with(
                breaker_comp,
                Nil,
                component.child_options("breaker")
                  |> component.with_on_failure(fn(_reason) { Some(Failed) })
                  |> component.with_fallback(fn(_reason) {
                    html.i([html.text("down")])
                  }),
              ),
              html.output([html.text(int.to_string(failures))]),
            ]),
          ),
        ]),
    )
  })
}

@target(javascript)
pub fn provided() -> Component(Nil, Nil, Nil, Nil) {
  // Allocate the feature token once at the composition root and share it with
  // both the provider registry and consumer subtree.
  let badge_key = feature.define("Badge")
  let view_comp = badge_view()
  let registry =
    feature.empty()
    |> feature.provide_async(badge_key, fn(resolve, _reject) {
      schedule_microtask(fn() { resolve(view_comp) })
    })
  let app_comp = app(badge_key)
  component.logic(
    name: "Provided",
    init: fn(_props) { step.stay(Nil) },
    update: fn(_ctx, model, _message) { step.stay(model) },
  )
  |> feature.with_features(registry)
  |> component.with_view(fn(_ctx, _model, _props) {
    component.child_plain(app_comp, "app", Nil)
  })
}

@target(javascript)
pub fn main() -> Nil {
  case browser_host.mount_by_id(provided(), Nil, "app") {
    Ok(_mounted) -> Nil
    Error(reason) -> panic as reason
  }
}

@internal
pub type JsOnlyTarget
