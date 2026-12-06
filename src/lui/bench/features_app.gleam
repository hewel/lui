import gleam/int
import gleam/option.{Some}
import lui/component.{type Component, ChildOptions}
import lui/feature.{type FeatureKey}
import lui/html
import lui/html/browser_host
import lui/internal/ffi
import lui/step

pub type BreakerMessage {
  Break
}

pub type AppMessage {
  Failed
}

pub fn badge_feature() -> FeatureKey(Nil, Nil) {
  feature.define("Badge")
}

fn badge_view() -> Component(Nil, Nil, Nil, Nil) {
  component.simple(
    name: "BadgeView",
    init: fn() { step.stay(Nil) },
    update: fn(model, _msg) { step.stay(model) },
    view: fn(_ctx, _model) { html.b([html.text("badge")]) },
  )
}

fn frame() -> Component(Nil, Nil, Nil, Nil) {
  component.simple(
    name: "Frame",
    init: fn() { step.stay(Nil) },
    update: fn(model, _msg) { step.stay(model) },
    view: fn(_ctx, _model) { html.section([html.slot("body")]) },
  )
}

fn breaker() -> Component(Nil, Nil, BreakerMessage, Nil) {
  component.simple(
    name: "Breaker",
    init: fn() { step.stay(Nil) },
    update: fn(_model, _msg) { ffi.throw_error("broke") },
    view: fn(_ctx, _model) {
      html.button([html.text("break")]) |> html.on_click(Break)
    },
  )
}

pub fn app() -> Component(Nil, Int, AppMessage, Nil) {
  let badge_key = badge_feature()
  let frame_comp = frame()
  let breaker_comp = breaker()
  component.simple(
    name: "App",
    init: fn() { step.stay(0) },
    update: fn(failures, _msg) { step.stay(failures + 1) },
    view: fn(ctx, failures) {
      component.child_with(
        frame_comp,
        Nil,
        ChildOptions(..component.default_child_options(), key: "frame", slots: [
          #(
            "body",
            html.fragment([
              feature.render_plain(ctx, badge_key, "badge", Nil, fn() {
                html.i([html.text("loading")])
              }),
              component.child_with(
                breaker_comp,
                Nil,
                ChildOptions(
                  ..component.default_child_options(),
                  key: "breaker",
                  on_failure: Some(fn(_) { Some(Failed) }),
                  fallback: Some(fn(_) { html.i([html.text("down")]) }),
                ),
              ),
              html.output([html.text(int.to_string(failures))]),
            ]),
          ),
        ]),
      )
    },
  )
  |> feature.reads_features
}

pub fn provided() -> Component(Nil, Nil, Nil, Nil) {
  let badge_key = badge_feature()
  let view_comp = badge_view()
  let registry =
    feature.empty()
    |> feature.provide_async(badge_key, fn(resolve, _reject) {
      ffi.schedule_microtask(fn() { resolve(view_comp) })
    })
  let app_comp = app()
  component.simple(
    name: "Provided",
    init: fn() { step.stay(Nil) },
    update: fn(model, _msg) { step.stay(model) },
    view: fn(_ctx, _model) { component.child_plain(app_comp, "app", Nil) },
  )
  |> feature.with_features(registry)
}

pub fn main() -> Nil {
  let _ = browser_host.mount_by_id(provided(), Nil, "app")
  Nil
}
