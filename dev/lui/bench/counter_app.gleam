@target(javascript)
import gleam/int
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host
@target(javascript)
import lui/step

@target(javascript)
pub type Message {
  Increment
  Decrement
}

@target(javascript)
pub fn counter() -> Component(Nil, Int, Message, Nil) {
  component.simple(
    name: "Counter",
    init: fn() { step.stay(0) },
    update: fn(model, message) {
      case message {
        Increment -> step.stay(model + 1)
        Decrement -> step.stay(model - 1)
      }
    },
    view: fn(_ctx, model) {
      html.div([
        html.button([html.text("-")]) |> html.on_click(Decrement),
        html.span([html.text(int.to_string(model))]),
        html.button([html.text("+")]) |> html.on_click(Increment),
      ])
    },
  )
}

@target(javascript)
pub fn main() -> Nil {
  case browser_host.mount_by_id(counter(), Nil, "app") {
    Ok(_mounted) -> Nil
    Error(reason) -> panic as reason
  }
}

@internal
pub type JsOnlyTarget
