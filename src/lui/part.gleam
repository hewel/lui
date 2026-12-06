import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/set.{type Set}
import gleam/string
import lui/component
import lui/mount
import lui/view

pub opaque type PartBuilder(msg) {
  PartBuilder(
    classes: List(String),
    attributes: List(view.Attr),
    removals: List(AttributeRemoval),
    styles: List(#(String, String)),
    events: List(view.EventHandler(msg)),
    mounts: List(mount.Mount(msg)),
  )
}

// Each removal separates newer attributes from earlier ones. Keeping the earlier
// segment intact makes repeated removals constant-time while building the part.
type AttributeRemoval {
  AttributeRemoval(name: String, earlier: List(view.Attr))
}

pub fn new() -> PartBuilder(msg) {
  PartBuilder([], [], [], [], [], [])
}

pub fn id(builder: PartBuilder(msg), value: String) -> PartBuilder(msg) {
  attr(builder, "id", value)
}

pub fn class(builder: PartBuilder(msg), name: String) -> PartBuilder(msg) {
  case name {
    "" -> builder
    _ -> PartBuilder(..builder, classes: [name, ..builder.classes])
  }
}

pub fn class_if(
  builder: PartBuilder(msg),
  name: String,
  enabled: Bool,
) -> PartBuilder(msg) {
  case enabled {
    True -> class(builder, name)
    False -> builder
  }
}

pub fn classes(
  builder: PartBuilder(msg),
  items: List(#(String, Bool)),
) -> PartBuilder(msg) {
  list.fold(items, builder, fn(builder, item) {
    class_if(builder, item.0, item.1)
  })
}

pub fn attr(
  builder: PartBuilder(msg),
  name: String,
  value: String,
) -> PartBuilder(msg) {
  add_attribute(builder, view.Attribute(name, value))
}

pub fn attr_opt(
  builder: PartBuilder(msg),
  name: String,
  value: Option(String),
) -> PartBuilder(msg) {
  case value {
    Some(value) -> attr(builder, name, value)
    None -> builder
  }
}

pub fn attr_if(
  builder: PartBuilder(msg),
  name: String,
  value: String,
  enabled: Bool,
) -> PartBuilder(msg) {
  case enabled {
    True -> attr(builder, name, value)
    False -> builder
  }
}

pub fn bool_attr(
  builder: PartBuilder(msg),
  name: String,
  enabled: Bool,
) -> PartBuilder(msg) {
  case enabled {
    True -> attr(builder, name, "")
    False ->
      case builder.removals {
        [] ->
          case has_attr_bounded(builder.attributes, name, 8) {
            False -> builder
            True ->
              PartBuilder(..builder, attributes: [], removals: [
                AttributeRemoval(name, builder.attributes),
              ])
          }
        [_, ..] ->
          PartBuilder(..builder, attributes: [], removals: [
            AttributeRemoval(name, builder.attributes),
            ..builder.removals
          ])
      }
  }
}

fn has_attr_bounded(attrs: List(view.Attr), name: String, limit: Int) -> Bool {
  case attrs {
    [] -> False
    [first, ..rest] ->
      case limit <= 0 {
        True -> True
        False ->
          case first {
            view.Attribute(n, _) if n == name -> True
            _ -> has_attr_bounded(rest, name, limit - 1)
          }
      }
  }
}

pub fn hidden(builder: PartBuilder(msg), is_hidden: Bool) -> PartBuilder(msg) {
  bool_attr(builder, "hidden", is_hidden)
}

pub fn disabled(
  builder: PartBuilder(msg),
  is_disabled: Bool,
) -> PartBuilder(msg) {
  bool_attr(builder, "disabled", is_disabled)
}

pub fn tabindex(builder: PartBuilder(msg), index: Int) -> PartBuilder(msg) {
  attr(builder, "tabindex", int.to_string(index))
}

pub fn role(builder: PartBuilder(msg), value: String) -> PartBuilder(msg) {
  attr(builder, "role", value)
}

pub fn aria(
  builder: PartBuilder(msg),
  suffix: String,
  value: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-" <> suffix, value)
}

pub fn aria_bool(
  builder: PartBuilder(msg),
  suffix: String,
  value: Bool,
) -> PartBuilder(msg) {
  aria(builder, suffix, case value {
    True -> "true"
    False -> "false"
  })
}

pub fn aria_expanded(
  builder: PartBuilder(msg),
  expanded: Bool,
) -> PartBuilder(msg) {
  attr(builder, "aria-expanded", case expanded {
    True -> "true"
    False -> "false"
  })
}

pub fn aria_selected(
  builder: PartBuilder(msg),
  selected: Bool,
) -> PartBuilder(msg) {
  attr(builder, "aria-selected", case selected {
    True -> "true"
    False -> "false"
  })
}

pub fn aria_checked(
  builder: PartBuilder(msg),
  checked: Bool,
) -> PartBuilder(msg) {
  attr(builder, "aria-checked", case checked {
    True -> "true"
    False -> "false"
  })
}

pub fn aria_pressed(
  builder: PartBuilder(msg),
  pressed: Bool,
) -> PartBuilder(msg) {
  attr(builder, "aria-pressed", case pressed {
    True -> "true"
    False -> "false"
  })
}

pub fn aria_controls(
  builder: PartBuilder(msg),
  id: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-controls", id)
}

pub fn aria_haspopup(
  builder: PartBuilder(msg),
  value: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-haspopup", value)
}

pub fn aria_current(
  builder: PartBuilder(msg),
  value: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-current", value)
}

pub fn aria_label(
  builder: PartBuilder(msg),
  label: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-label", label)
}

pub fn aria_labelledby(
  builder: PartBuilder(msg),
  id: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-labelledby", id)
}

pub fn aria_describedby(
  builder: PartBuilder(msg),
  id: String,
) -> PartBuilder(msg) {
  attr(builder, "aria-describedby", id)
}

pub fn data(
  builder: PartBuilder(msg),
  suffix: String,
  value: String,
) -> PartBuilder(msg) {
  attr(builder, "data-" <> suffix, value)
}

pub fn style(
  builder: PartBuilder(msg),
  name: String,
  value: String,
) -> PartBuilder(msg) {
  PartBuilder(..builder, styles: [#(name, value), ..builder.styles])
}

pub fn styles(
  builder: PartBuilder(msg),
  items: List(#(String, String)),
) -> PartBuilder(msg) {
  let styles =
    list.fold(items, builder.styles, fn(styles, item) { [item, ..styles] })
  PartBuilder(..builder, styles: styles)
}

pub fn prop(
  builder: PartBuilder(msg),
  name: String,
  value: view.PropValue,
) -> PartBuilder(msg) {
  add_attribute(builder, view.Property(name, value))
}

pub fn handler(
  builder: PartBuilder(msg),
  event_handler: view.EventHandler(msg),
) -> PartBuilder(msg) {
  PartBuilder(..builder, events: [event_handler, ..builder.events])
}

pub fn on(
  builder: PartBuilder(msg),
  event: String,
  options: view.EventOptions,
  callback: fn(view.EventPayload) -> Option(msg),
) -> PartBuilder(msg) {
  handler(builder, view.on(event, options, callback))
}

pub fn on_click(builder: PartBuilder(msg), message: msg) -> PartBuilder(msg) {
  handler(
    builder,
    view.static_handler("click", view.default_event_options(), message),
  )
}

pub fn on_focus(builder: PartBuilder(msg), message: msg) -> PartBuilder(msg) {
  handler(
    builder,
    view.static_handler("focus", view.default_event_options(), message),
  )
}

pub fn on_blur(builder: PartBuilder(msg), message: msg) -> PartBuilder(msg) {
  handler(
    builder,
    view.static_handler("blur", view.default_event_options(), message),
  )
}

pub fn on_input(
  builder: PartBuilder(msg),
  to_msg: fn(String) -> msg,
) -> PartBuilder(msg) {
  on(builder, "input", view.default_event_options(), fn(payload) {
    case payload {
      view.InputPayload(value, ..)
      | view.ValuePayload(value)
      | view.CheckedPayload(_, value) -> Some(to_msg(value))
      view.EmptyPayload
      | view.PointerPayload(..)
      | view.KeyPayload(..)
      | view.FocusPayload(..)
      | view.ScrollPayload(..)
      | view.SubmitPayload(..)
      | view.TogglePayload(..)
      | view.DragPayload(..)
      | view.PastePayload(..)
      | view.CustomPayload(..) -> None
    }
  })
}

pub fn on_keydown(
  builder: PartBuilder(msg),
  to_msg: fn(view.EventPayload) -> Option(msg),
) -> PartBuilder(msg) {
  on(builder, "keydown", view.default_event_options(), to_msg)
}

pub fn on_mount(
  builder: PartBuilder(msg),
  hook: mount.Mount(msg),
) -> PartBuilder(msg) {
  PartBuilder(..builder, mounts: [hook, ..builder.mounts])
}

fn rev_if_needed(items: List(a)) -> List(a) {
  case items {
    [] | [_] -> items
    _ -> list.reverse(items)
  }
}

pub fn bind(
  builder: PartBuilder(msg),
  context: component.PartContext(msg),
) -> view.Part {
  let attributes = rev_if_needed(builder.attributes)
  let attributes = case builder.removals {
    [] -> attributes
    [_, ..] -> restore_attributes(builder.removals, set.new(), attributes)
  }
  let class_name = case builder.classes {
    [] -> ""
    [single] -> single
    _ -> builder.classes |> list.reverse |> string.join(with: " ")
  }
  component.enhance_full(
    context,
    class_name,
    attributes,
    rev_if_needed(builder.styles),
    rev_if_needed(builder.events),
    rev_if_needed(builder.mounts),
  )
}

fn add_attribute(
  builder: PartBuilder(msg),
  attribute: view.Attr,
) -> PartBuilder(msg) {
  PartBuilder(..builder, attributes: [attribute, ..builder.attributes])
}

fn restore_attributes(
  removals: List(AttributeRemoval),
  removed_names: Set(String),
  attributes: List(view.Attr),
) -> List(view.Attr) {
  case removals {
    [] -> attributes
    [AttributeRemoval(name, earlier), ..rest] -> {
      let removed_names = set.insert(removed_names, name)
      let attributes =
        list.fold(earlier, attributes, fn(attributes, attribute) {
          case attribute {
            view.Attribute(name, _) ->
              case set.contains(removed_names, name) {
                True -> attributes
                False -> [attribute, ..attributes]
              }
            view.Property(..) | view.RefKey(..) -> [attribute, ..attributes]
          }
        })
      restore_attributes(rest, removed_names, attributes)
    }
  }
}
