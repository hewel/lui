import gleam/int
import lui/component.{type Component}
import lui/html
import lui/html/browser_host
import lui/step

pub type Message {
  Increment
  Decrement
}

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

pub fn main() -> Nil {
  case browser_host.mount_by_id(counter(), Nil, "app") {
    Ok(_mounted) -> Nil
    Error(reason) -> panic as reason
  }
}
