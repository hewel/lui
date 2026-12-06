import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import lui/component.{type Component, type Part}
import lui/mount.{type Mount}
import lui/view.{
  type EventOptions, type EventPayload, type Node, type PropValue, BoolProp,
  CheckedPayload, EventHandler, EventOptions, InputPayload, ModalProp,
  PreventOnHandled, SlotOutlet, StaticHandler, StringProp, TogglePayload,
  ValuePayload,
}

// =============================================================================
// Core Text / Structural / Memoization / Slot / KeepAlive Helpers
// =============================================================================

/// Create a text node.
pub fn text(content: String) -> Node(msg) {
  view.text(content)
}

/// Create an empty node (renders nothing).
pub fn empty() -> Node(msg) {
  view.empty()
}

/// Create a fragment grouping multiple sibling nodes without a wrapper element.
pub fn fragment(kids: List(Node(msg))) -> Node(msg) {
  view.fragment(kids)
}

/// Conditionally render a node when `cond` is `True`, otherwise `Empty`.
pub fn when(cond: Bool, render: fn() -> Node(msg)) -> Node(msg) {
  view.when(cond, render)
}

/// Memoize a subtree by 1 argument using fast identity + structural comparison (`identical` fast path with Gleam `==`).
pub fn lazy(key: String, arg: a, render: fn(a) -> Node(msg)) -> Node(msg) {
  view.lazy(key, arg, render)
}

/// Memoize a subtree by 2 arguments using fast identity + structural comparison (`identical` fast path with Gleam `==`).
pub fn lazy2(
  key: String,
  a: a,
  b: b,
  render: fn(a, b) -> Node(msg),
) -> Node(msg) {
  view.lazy2(key, a, b, render)
}

/// Memoize a subtree by 3 arguments using fast identity + structural comparison (`identical` fast path with Gleam `==`).
pub fn lazy3(
  key: String,
  a: a,
  b: b,
  c: c,
  render: fn(a, b, c) -> Node(msg),
) -> Node(msg) {
  view.lazy3(key, a, b, c, render)
}

/// Park a child component's DOM and live state off-screen whenever unrendered.
pub fn keep_alive(key: String, child: Node(msg)) -> Node(msg) {
  view.keep_alive(key, child)
}

/// Alias for `keep_alive` explicitly indicating unconditional parking (`KeepAlways`).
pub fn keep_alive_forever(key: String, child: Node(msg)) -> Node(msg) {
  view.keep_alive(key, child)
}

/// Park a child component conditionally while `predicate(key, model, props)` returns `True`.
pub fn keep_alive_when(
  key: String,
  comp: Component(props, model, msg, event),
  predicate: fn(String, model, props) -> Bool,
  child: Node(parent_msg),
) -> Node(parent_msg) {
  component.keep_alive_when(key, comp, predicate, child)
}

/// Render a named slot insertion point (`SlotOutlet`).
pub fn slot(name: String) -> Node(msg) {
  SlotOutlet(name: name)
}

/// Create an element with an arbitrary HTML, SVG, or custom-element tag name.
pub fn el(tag: String, kids: List(Node(msg))) -> Node(msg) {
  view.element(tag, kids)
}

/// Create a custom element (Web Component) with `tag` and `children`.
pub fn custom_element(tag: String, kids: List(Node(msg))) -> Node(msg) {
  view.element(tag, kids)
}

// =============================================================================
// HTML Container Element Builders
// =============================================================================

pub fn div(kids: List(Node(msg))) -> Node(msg) {
  view.element("div", kids)
}

pub fn span(kids: List(Node(msg))) -> Node(msg) {
  view.element("span", kids)
}

pub fn p(kids: List(Node(msg))) -> Node(msg) {
  view.element("p", kids)
}

pub fn a(kids: List(Node(msg))) -> Node(msg) {
  view.element("a", kids)
}

pub fn button(kids: List(Node(msg))) -> Node(msg) {
  view.element("button", kids)
}

pub fn h1(kids: List(Node(msg))) -> Node(msg) {
  view.element("h1", kids)
}

pub fn h2(kids: List(Node(msg))) -> Node(msg) {
  view.element("h2", kids)
}

pub fn h3(kids: List(Node(msg))) -> Node(msg) {
  view.element("h3", kids)
}

pub fn h4(kids: List(Node(msg))) -> Node(msg) {
  view.element("h4", kids)
}

pub fn h5(kids: List(Node(msg))) -> Node(msg) {
  view.element("h5", kids)
}

pub fn h6(kids: List(Node(msg))) -> Node(msg) {
  view.element("h6", kids)
}

pub fn header(kids: List(Node(msg))) -> Node(msg) {
  view.element("header", kids)
}

pub fn footer(kids: List(Node(msg))) -> Node(msg) {
  view.element("footer", kids)
}

pub fn main_el(kids: List(Node(msg))) -> Node(msg) {
  view.element("main", kids)
}

pub fn main(kids: List(Node(msg))) -> Node(msg) {
  view.element("main", kids)
}

pub fn nav(kids: List(Node(msg))) -> Node(msg) {
  view.element("nav", kids)
}

pub fn section(kids: List(Node(msg))) -> Node(msg) {
  view.element("section", kids)
}

pub fn article(kids: List(Node(msg))) -> Node(msg) {
  view.element("article", kids)
}

pub fn aside(kids: List(Node(msg))) -> Node(msg) {
  view.element("aside", kids)
}

pub fn hgroup(kids: List(Node(msg))) -> Node(msg) {
  view.element("hgroup", kids)
}

pub fn search(kids: List(Node(msg))) -> Node(msg) {
  view.element("search", kids)
}

pub fn address(kids: List(Node(msg))) -> Node(msg) {
  view.element("address", kids)
}

pub fn table(kids: List(Node(msg))) -> Node(msg) {
  view.element("table", kids)
}

pub fn caption(kids: List(Node(msg))) -> Node(msg) {
  view.element("caption", kids)
}

pub fn colgroup(kids: List(Node(msg))) -> Node(msg) {
  view.element("colgroup", kids)
}

pub fn thead(kids: List(Node(msg))) -> Node(msg) {
  view.element("thead", kids)
}

pub fn tbody(kids: List(Node(msg))) -> Node(msg) {
  view.element("tbody", kids)
}

pub fn tfoot(kids: List(Node(msg))) -> Node(msg) {
  view.element("tfoot", kids)
}

pub fn tr(kids: List(Node(msg))) -> Node(msg) {
  view.element("tr", kids)
}

pub fn th(kids: List(Node(msg))) -> Node(msg) {
  view.element("th", kids)
}

pub fn td(kids: List(Node(msg))) -> Node(msg) {
  view.element("td", kids)
}

pub fn ul(kids: List(Node(msg))) -> Node(msg) {
  view.element("ul", kids)
}

pub fn ol(kids: List(Node(msg))) -> Node(msg) {
  view.element("ol", kids)
}

pub fn li(kids: List(Node(msg))) -> Node(msg) {
  view.element("li", kids)
}

pub fn dl(kids: List(Node(msg))) -> Node(msg) {
  view.element("dl", kids)
}

pub fn dt(kids: List(Node(msg))) -> Node(msg) {
  view.element("dt", kids)
}

pub fn dd(kids: List(Node(msg))) -> Node(msg) {
  view.element("dd", kids)
}

pub fn menu(kids: List(Node(msg))) -> Node(msg) {
  view.element("menu", kids)
}

pub fn form(kids: List(Node(msg))) -> Node(msg) {
  view.element("form", kids)
}

pub fn label(kids: List(Node(msg))) -> Node(msg) {
  view.element("label", kids)
}

pub fn select(kids: List(Node(msg))) -> Node(msg) {
  view.element("select", kids)
}

pub fn option(kids: List(Node(msg))) -> Node(msg) {
  view.element("option", kids)
}

pub fn optgroup(kids: List(Node(msg))) -> Node(msg) {
  view.element("optgroup", kids)
}

pub fn datalist(kids: List(Node(msg))) -> Node(msg) {
  view.element("datalist", kids)
}

pub fn fieldset(kids: List(Node(msg))) -> Node(msg) {
  view.element("fieldset", kids)
}

pub fn legend(kids: List(Node(msg))) -> Node(msg) {
  view.element("legend", kids)
}

pub fn output(kids: List(Node(msg))) -> Node(msg) {
  view.element("output", kids)
}

pub fn progress(kids: List(Node(msg))) -> Node(msg) {
  view.element("progress", kids)
}

pub fn meter(kids: List(Node(msg))) -> Node(msg) {
  view.element("meter", kids)
}

pub fn canvas(kids: List(Node(msg))) -> Node(msg) {
  view.element("canvas", kids)
}

pub fn pre(kids: List(Node(msg))) -> Node(msg) {
  view.element("pre", kids)
}

pub fn code(kids: List(Node(msg))) -> Node(msg) {
  view.element("code", kids)
}

pub fn strong(kids: List(Node(msg))) -> Node(msg) {
  view.element("strong", kids)
}

pub fn em(kids: List(Node(msg))) -> Node(msg) {
  view.element("em", kids)
}

pub fn b(kids: List(Node(msg))) -> Node(msg) {
  view.element("b", kids)
}

pub fn i(kids: List(Node(msg))) -> Node(msg) {
  view.element("i", kids)
}

pub fn u(kids: List(Node(msg))) -> Node(msg) {
  view.element("u", kids)
}

pub fn s(kids: List(Node(msg))) -> Node(msg) {
  view.element("s", kids)
}

pub fn small(kids: List(Node(msg))) -> Node(msg) {
  view.element("small", kids)
}

pub fn mark(kids: List(Node(msg))) -> Node(msg) {
  view.element("mark", kids)
}

pub fn sub(kids: List(Node(msg))) -> Node(msg) {
  view.element("sub", kids)
}

pub fn sup(kids: List(Node(msg))) -> Node(msg) {
  view.element("sup", kids)
}

pub fn abbr(kids: List(Node(msg))) -> Node(msg) {
  view.element("abbr", kids)
}

pub fn cite(kids: List(Node(msg))) -> Node(msg) {
  view.element("cite", kids)
}

pub fn q(kids: List(Node(msg))) -> Node(msg) {
  view.element("q", kids)
}

pub fn blockquote(kids: List(Node(msg))) -> Node(msg) {
  view.element("blockquote", kids)
}

pub fn dfn(kids: List(Node(msg))) -> Node(msg) {
  view.element("dfn", kids)
}

pub fn kbd(kids: List(Node(msg))) -> Node(msg) {
  view.element("kbd", kids)
}

pub fn samp(kids: List(Node(msg))) -> Node(msg) {
  view.element("samp", kids)
}

pub fn var(kids: List(Node(msg))) -> Node(msg) {
  view.element("var", kids)
}

pub fn time(kids: List(Node(msg))) -> Node(msg) {
  view.element("time", kids)
}

pub fn data_el(kids: List(Node(msg))) -> Node(msg) {
  view.element("data", kids)
}

pub fn bdi(kids: List(Node(msg))) -> Node(msg) {
  view.element("bdi", kids)
}

pub fn bdo(kids: List(Node(msg))) -> Node(msg) {
  view.element("bdo", kids)
}

pub fn ruby(kids: List(Node(msg))) -> Node(msg) {
  view.element("ruby", kids)
}

pub fn rt(kids: List(Node(msg))) -> Node(msg) {
  view.element("rt", kids)
}

pub fn rp(kids: List(Node(msg))) -> Node(msg) {
  view.element("rp", kids)
}

pub fn ins(kids: List(Node(msg))) -> Node(msg) {
  view.element("ins", kids)
}

pub fn del(kids: List(Node(msg))) -> Node(msg) {
  view.element("del", kids)
}

pub fn figure(kids: List(Node(msg))) -> Node(msg) {
  view.element("figure", kids)
}

pub fn figcaption(kids: List(Node(msg))) -> Node(msg) {
  view.element("figcaption", kids)
}

pub fn picture(kids: List(Node(msg))) -> Node(msg) {
  view.element("picture", kids)
}

pub fn video(kids: List(Node(msg))) -> Node(msg) {
  view.element("video", kids)
}

pub fn audio(kids: List(Node(msg))) -> Node(msg) {
  view.element("audio", kids)
}

pub fn iframe(kids: List(Node(msg))) -> Node(msg) {
  view.element("iframe", kids)
}

pub fn object(kids: List(Node(msg))) -> Node(msg) {
  view.element("object", kids)
}

pub fn map_el(kids: List(Node(msg))) -> Node(msg) {
  view.element("map", kids)
}

pub fn dialog(kids: List(Node(msg))) -> Node(msg) {
  view.element("dialog", kids)
}

pub fn details(kids: List(Node(msg))) -> Node(msg) {
  view.element("details", kids)
}

pub fn summary(kids: List(Node(msg))) -> Node(msg) {
  view.element("summary", kids)
}

pub fn template(kids: List(Node(msg))) -> Node(msg) {
  view.element("template", kids)
}

pub fn slot_el(kids: List(Node(msg))) -> Node(msg) {
  view.element("slot", kids)
}

pub fn noscript(kids: List(Node(msg))) -> Node(msg) {
  view.element("noscript", kids)
}

// =============================================================================
// HTML Void / Zero-Arg Leaf Element Builders
// =============================================================================

pub fn input() -> Node(msg) {
  view.element("input", [])
}

pub fn textarea() -> Node(msg) {
  view.element("textarea", [])
}

pub fn img() -> Node(msg) {
  view.element("img", [])
}

pub fn br() -> Node(msg) {
  view.element("br", [])
}

pub fn hr() -> Node(msg) {
  view.element("hr", [])
}

pub fn col() -> Node(msg) {
  view.element("col", [])
}

pub fn source() -> Node(msg) {
  view.element("source", [])
}

pub fn track() -> Node(msg) {
  view.element("track", [])
}

pub fn wbr() -> Node(msg) {
  view.element("wbr", [])
}

pub fn area() -> Node(msg) {
  view.element("area", [])
}

pub fn base() -> Node(msg) {
  view.element("base", [])
}

pub fn embed() -> Node(msg) {
  view.element("embed", [])
}

pub fn link() -> Node(msg) {
  view.element("link", [])
}

pub fn meta() -> Node(msg) {
  view.element("meta", [])
}

// =============================================================================
// SVG Element Builders (both prefixed `svg_*` and standard short aliases)
// =============================================================================

pub fn svg(kids: List(Node(msg))) -> Node(msg) {
  view.element("svg", kids)
}

pub fn svg_g(kids: List(Node(msg))) -> Node(msg) {
  view.element("g", kids)
}

pub fn g(kids: List(Node(msg))) -> Node(msg) {
  view.element("g", kids)
}

pub fn svg_path(kids: List(Node(msg))) -> Node(msg) {
  view.element("path", kids)
}

pub fn path(kids: List(Node(msg))) -> Node(msg) {
  view.element("path", kids)
}

pub fn svg_circle(kids: List(Node(msg))) -> Node(msg) {
  view.element("circle", kids)
}

pub fn circle(kids: List(Node(msg))) -> Node(msg) {
  view.element("circle", kids)
}

pub fn svg_ellipse(kids: List(Node(msg))) -> Node(msg) {
  view.element("ellipse", kids)
}

pub fn ellipse(kids: List(Node(msg))) -> Node(msg) {
  view.element("ellipse", kids)
}

pub fn svg_rect(kids: List(Node(msg))) -> Node(msg) {
  view.element("rect", kids)
}

pub fn rect(kids: List(Node(msg))) -> Node(msg) {
  view.element("rect", kids)
}

pub fn svg_line(kids: List(Node(msg))) -> Node(msg) {
  view.element("line", kids)
}

pub fn line(kids: List(Node(msg))) -> Node(msg) {
  view.element("line", kids)
}

pub fn svg_polyline(kids: List(Node(msg))) -> Node(msg) {
  view.element("polyline", kids)
}

pub fn polyline(kids: List(Node(msg))) -> Node(msg) {
  view.element("polyline", kids)
}

pub fn svg_polygon(kids: List(Node(msg))) -> Node(msg) {
  view.element("polygon", kids)
}

pub fn polygon(kids: List(Node(msg))) -> Node(msg) {
  view.element("polygon", kids)
}

pub fn svg_text(kids: List(Node(msg))) -> Node(msg) {
  view.element("text", kids)
}

pub fn svg_tspan(kids: List(Node(msg))) -> Node(msg) {
  view.element("tspan", kids)
}

pub fn tspan(kids: List(Node(msg))) -> Node(msg) {
  view.element("tspan", kids)
}

pub fn svg_defs(kids: List(Node(msg))) -> Node(msg) {
  view.element("defs", kids)
}

pub fn defs(kids: List(Node(msg))) -> Node(msg) {
  view.element("defs", kids)
}

pub fn svg_use(kids: List(Node(msg))) -> Node(msg) {
  view.element("use", kids)
}

pub fn use_(kids: List(Node(msg))) -> Node(msg) {
  view.element("use", kids)
}

pub fn svg_symbol(kids: List(Node(msg))) -> Node(msg) {
  view.element("symbol", kids)
}

pub fn symbol(kids: List(Node(msg))) -> Node(msg) {
  view.element("symbol", kids)
}

pub fn svg_clip_path(kids: List(Node(msg))) -> Node(msg) {
  view.element("clipPath", kids)
}

pub fn clip_path(kids: List(Node(msg))) -> Node(msg) {
  view.element("clipPath", kids)
}

pub fn svg_mask(kids: List(Node(msg))) -> Node(msg) {
  view.element("mask", kids)
}

pub fn mask(kids: List(Node(msg))) -> Node(msg) {
  view.element("mask", kids)
}

pub fn svg_pattern(kids: List(Node(msg))) -> Node(msg) {
  view.element("pattern", kids)
}

pub fn pattern(kids: List(Node(msg))) -> Node(msg) {
  view.element("pattern", kids)
}

pub fn svg_linear_gradient(kids: List(Node(msg))) -> Node(msg) {
  view.element("linearGradient", kids)
}

pub fn linear_gradient(kids: List(Node(msg))) -> Node(msg) {
  view.element("linearGradient", kids)
}

pub fn svg_radial_gradient(kids: List(Node(msg))) -> Node(msg) {
  view.element("radialGradient", kids)
}

pub fn radial_gradient(kids: List(Node(msg))) -> Node(msg) {
  view.element("radialGradient", kids)
}

pub fn svg_stop(kids: List(Node(msg))) -> Node(msg) {
  view.element("stop", kids)
}

pub fn stop(kids: List(Node(msg))) -> Node(msg) {
  view.element("stop", kids)
}

pub fn svg_filter(kids: List(Node(msg))) -> Node(msg) {
  view.element("filter", kids)
}

pub fn filter(kids: List(Node(msg))) -> Node(msg) {
  view.element("filter", kids)
}

pub fn svg_marker(kids: List(Node(msg))) -> Node(msg) {
  view.element("marker", kids)
}

pub fn marker(kids: List(Node(msg))) -> Node(msg) {
  view.element("marker", kids)
}

pub fn svg_image(kids: List(Node(msg))) -> Node(msg) {
  view.element("image", kids)
}

pub fn svg_foreign_object(kids: List(Node(msg))) -> Node(msg) {
  view.element("foreignObject", kids)
}

pub fn foreign_object(kids: List(Node(msg))) -> Node(msg) {
  view.element("foreignObject", kids)
}

pub fn svg_desc(kids: List(Node(msg))) -> Node(msg) {
  view.element("desc", kids)
}

pub fn desc(kids: List(Node(msg))) -> Node(msg) {
  view.element("desc", kids)
}

pub fn svg_metadata(kids: List(Node(msg))) -> Node(msg) {
  view.element("metadata", kids)
}

pub fn metadata(kids: List(Node(msg))) -> Node(msg) {
  view.element("metadata", kids)
}

// =============================================================================
// Pipeable Element Modifiers (Keys, Classes, Attributes, Styles, Children)
// =============================================================================

/// Set a reconciliation key on an element.
pub fn key(node: Node(msg), k: String) -> Node(msg) {
  view.with_key(node, k)
}

/// Set the `id` attribute.
pub fn id(node: Node(msg), id_val: String) -> Node(msg) {
  view.with_attr(node, "id", id_val)
}

/// Append one or more space-separated CSS classes.
pub fn class(node: Node(msg), name: String) -> Node(msg) {
  view.with_class(node, name)
}

/// Conditionally append CSS class(es) when `enabled` is `True`.
pub fn class_if(node: Node(msg), name: String, enabled: Bool) -> Node(msg) {
  case enabled {
    True -> view.with_class(node, name)
    False -> node
  }
}

/// Append conditional CSS classes from a `#(class_name, enabled)` list.
pub fn class_list(node: Node(msg), pairs: List(#(String, Bool))) -> Node(msg) {
  view.with_classes(node, pairs)
}

/// Append conditional CSS classes from a `#(class_name, enabled)` list.
pub fn classes(node: Node(msg), pairs: List(#(String, Bool))) -> Node(msg) {
  view.with_classes(node, pairs)
}

/// Set an HTML/SVG attribute.
pub fn attr(node: Node(msg), name: String, value: String) -> Node(msg) {
  view.with_attr(node, name, value)
}

/// Set an HTML/SVG attribute only when `value` is `Some(v)`.
pub fn attr_opt(
  node: Node(msg),
  name: String,
  value: Option(String),
) -> Node(msg) {
  case value {
    Some(v) -> view.with_attr(node, name, v)
    None -> node
  }
}

/// Set a boolean presence attribute (`""` when `True`, omitted when `False`).
pub fn bool_attr(node: Node(msg), name: String, enabled: Bool) -> Node(msg) {
  view.with_bool_attr(node, name, enabled)
}

/// Set a direct DOM/host property.
pub fn prop(node: Node(msg), name: String, val: PropValue) -> Node(msg) {
  view.with_prop(node, name, val)
}

/// Set an inline CSS style property.
pub fn style(node: Node(msg), name: String, value: String) -> Node(msg) {
  view.with_style(node, name, value)
}

/// Set multiple inline CSS style properties.
pub fn styles(node: Node(msg), pairs: List(#(String, String))) -> Node(msg) {
  list.fold(pairs, node, fn(acc, pair) { view.with_style(acc, pair.0, pair.1) })
}

/// Set a `data-<name>` attribute.
pub fn data(node: Node(msg), name: String, value: String) -> Node(msg) {
  view.with_attr(node, "data-" <> name, value)
}

/// Set the ARIA `role` attribute.
pub fn role(node: Node(msg), r: String) -> Node(msg) {
  view.with_attr(node, "role", r)
}

/// Set an `aria-<name>` attribute.
pub fn aria(node: Node(msg), name: String, value: String) -> Node(msg) {
  view.with_attr(node, "aria-" <> name, value)
}

pub fn disabled(node: Node(msg), is_disabled: Bool) -> Node(msg) {
  view.with_bool_attr(node, "disabled", is_disabled)
}

pub fn hidden(node: Node(msg), is_hidden: Bool) -> Node(msg) {
  view.with_bool_attr(node, "hidden", is_hidden)
}

pub fn href(node: Node(msg), url: String) -> Node(msg) {
  view.with_attr(node, "href", url)
}

pub fn src(node: Node(msg), url: String) -> Node(msg) {
  view.with_attr(node, "src", url)
}

pub fn type_(node: Node(msg), t: String) -> Node(msg) {
  view.with_attr(node, "type", t)
}

pub fn placeholder(node: Node(msg), txt: String) -> Node(msg) {
  view.with_attr(node, "placeholder", txt)
}

pub fn name(node: Node(msg), n: String) -> Node(msg) {
  view.with_attr(node, "name", n)
}

pub fn for_(node: Node(msg), id_val: String) -> Node(msg) {
  view.with_attr(node, "for", id_val)
}

pub fn tabindex(node: Node(msg), idx: Int) -> Node(msg) {
  view.with_attr(node, "tabindex", int.to_string(idx))
}

pub fn ref_(node: Node(msg), ref_name: String) -> Node(msg) {
  view.with_ref(node, ref_name)
}

pub fn title(node: Node(msg), t: String) -> Node(msg) {
  view.with_attr(node, "title", t)
}

pub fn alt(node: Node(msg), a: String) -> Node(msg) {
  view.with_attr(node, "alt", a)
}

pub fn target(node: Node(msg), t: String) -> Node(msg) {
  view.with_attr(node, "target", t)
}

pub fn rel(node: Node(msg), r: String) -> Node(msg) {
  view.with_attr(node, "rel", r)
}

pub fn colspan(node: Node(msg), n: Int) -> Node(msg) {
  view.with_attr(node, "colspan", int.to_string(n))
}

pub fn rowspan(node: Node(msg), n: Int) -> Node(msg) {
  view.with_attr(node, "rowspan", int.to_string(n))
}

pub fn rows(node: Node(msg), n: Int) -> Node(msg) {
  view.with_attr(node, "rows", int.to_string(n))
}

pub fn cols(node: Node(msg), n: Int) -> Node(msg) {
  view.with_attr(node, "cols", int.to_string(n))
}

pub fn width(node: Node(msg), w: String) -> Node(msg) {
  view.with_attr(node, "width", w)
}

pub fn height(node: Node(msg), h: String) -> Node(msg) {
  view.with_attr(node, "height", h)
}

pub fn view_box(node: Node(msg), vb: String) -> Node(msg) {
  view.with_attr(node, "viewBox", vb)
}

pub fn d(node: Node(msg), path_data: String) -> Node(msg) {
  view.with_attr(node, "d", path_data)
}

pub fn fill(node: Node(msg), f: String) -> Node(msg) {
  view.with_attr(node, "fill", f)
}

pub fn stroke(node: Node(msg), s: String) -> Node(msg) {
  view.with_attr(node, "stroke", s)
}

pub fn stroke_width(node: Node(msg), sw: String) -> Node(msg) {
  view.with_attr(node, "stroke-width", sw)
}

/// Append children to an element.
pub fn children(node: Node(msg), kids: List(Node(msg))) -> Node(msg) {
  view.with_children(node, kids)
}

/// Append a single text child to an element.
pub fn text_child(node: Node(msg), s: String) -> Node(msg) {
  view.with_text(node, s)
}

/// Apply an opaque headless `Part` to an element.
pub fn with_part(node: Node(msg), part: Part) -> Node(msg) {
  view.apply_part(node, part)
}

// =============================================================================
// Controlled Properties
// =============================================================================

/// Controlled `value` property for `<input>`, `<textarea>`, `<select>`, and `<option>`.
pub fn value(node: Node(msg), val: String) -> Node(msg) {
  view.with_prop(node, "value", StringProp(val))
}

/// Controlled `checked` property for checkbox and radio `<input>` elements.
pub fn checked(node: Node(msg), is_checked: Bool) -> Node(msg) {
  view.with_prop(node, "checked", BoolProp(is_checked))
}

/// Controlled `selected` property for `<option>` elements.
pub fn selected(node: Node(msg), is_selected: Bool) -> Node(msg) {
  view.with_prop(node, "selected", BoolProp(is_selected))
}

/// Controlled `open` property for `<dialog>` and `<details>` elements.
pub fn open(node: Node(msg), is_open: Bool) -> Node(msg) {
  view.with_prop(node, "open", BoolProp(is_open))
}

/// Controlled modal state for `<dialog>` (`showModal()` when `True`, closed when `False`).
pub fn modal(node: Node(msg), is_modal: Bool) -> Node(msg) {
  case is_modal {
    True -> view.with_prop(node, "open", ModalProp)
    False -> view.with_prop(node, "open", BoolProp(False))
  }
}

/// Controlled Popover API attribute (`popover="<mode>"`) and `popoverOpen` property.
pub fn popover(node: Node(msg), mode: String, is_open: Bool) -> Node(msg) {
  node
  |> view.with_attr("popover", mode)
  |> view.with_prop("popoverOpen", BoolProp(is_open))
}

// =============================================================================
// Event Handlers & Mount Lifecycle
// =============================================================================

/// Fast-path static `click` handler (avoids allocating a closure on hot rows).
pub fn on_click(node: Node(msg), msg: msg) -> Node(msg) {
  view.with_event(
    node,
    StaticHandler(
      event: "click",
      options: view.default_event_options(),
      message: msg,
    ),
  )
}

/// `click` handler receiving the plain-data `EventPayload` (`PointerPayload`).
pub fn on_click_with(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "click",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// Fast-path static `dblclick` handler.
pub fn on_dblclick(node: Node(msg), msg: msg) -> Node(msg) {
  view.with_event(
    node,
    StaticHandler(
      event: "dblclick",
      options: view.default_event_options(),
      message: msg,
    ),
  )
}

/// `input` handler delivering the element's current string `value`.
pub fn on_input(node: Node(msg), handler: fn(String) -> msg) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "input",
      options: view.default_event_options(),
      handler: fn(payload) {
        case payload {
          InputPayload(val, ..) -> Some(handler(val))
          ValuePayload(val) -> Some(handler(val))
          CheckedPayload(_, val) -> Some(handler(val))
          _ -> None
        }
      },
    ),
  )
}

/// `input` handler receiving the full `EventPayload` (`InputPayload`) and optionally returning a message.
pub fn on_input_opt(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "input",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `change` handler delivering the element's string `value`.
pub fn on_change(node: Node(msg), handler: fn(String) -> msg) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "change",
      options: view.default_event_options(),
      handler: fn(payload) {
        case payload {
          ValuePayload(val) -> Some(handler(val))
          CheckedPayload(_, val) -> Some(handler(val))
          InputPayload(val, ..) -> Some(handler(val))
          _ -> None
        }
      },
    ),
  )
}

/// `change` handler for checkboxes and radio inputs delivering the boolean `checked` state.
pub fn on_checked(node: Node(msg), handler: fn(Bool) -> msg) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "change",
      options: view.default_event_options(),
      handler: fn(payload) {
        case payload {
          CheckedPayload(is_checked, _) -> Some(handler(is_checked))
          _ -> None
        }
      },
    ),
  )
}

/// Form `submit` handler (automatically prevents default browser navigation when handled).
pub fn on_submit(node: Node(msg), msg: msg) -> Node(msg) {
  let opts =
    EventOptions(
      ..view.default_event_options(),
      prevent_default: PreventOnHandled,
    )
  view.with_event(
    node,
    StaticHandler(event: "submit", options: opts, message: msg),
  )
}

/// Form `submit` handler receiving `SubmitPayload` (automatically prevents default when handled).
pub fn on_submit_with(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  let opts =
    EventOptions(
      ..view.default_event_options(),
      prevent_default: PreventOnHandled,
    )
  view.with_event(
    node,
    EventHandler(event: "submit", options: opts, handler: handler),
  )
}

/// `keydown` handler receiving `KeyPayload`. Return `None` to ignore unhandled keys.
pub fn on_keydown(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "keydown",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `keyup` handler receiving `KeyPayload`.
pub fn on_keyup(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "keyup",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// Non-bubbling `focus` handler dispatching a static message.
pub fn on_focus(node: Node(msg), msg: msg) -> Node(msg) {
  view.with_event(
    node,
    StaticHandler(
      event: "focus",
      options: view.default_event_options(),
      message: msg,
    ),
  )
}

/// Non-bubbling `focus` handler receiving `FocusPayload`.
pub fn on_focus_with(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "focus",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// Non-bubbling `blur` handler dispatching a static message.
pub fn on_blur(node: Node(msg), msg: msg) -> Node(msg) {
  view.with_event(
    node,
    StaticHandler(
      event: "blur",
      options: view.default_event_options(),
      message: msg,
    ),
  )
}

/// Non-bubbling `blur` handler receiving `FocusPayload`.
pub fn on_blur_with(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "blur",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `pointerdown` handler receiving `PointerPayload`.
pub fn on_pointerdown(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "pointerdown",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `pointermove` handler receiving `PointerPayload` (rAF-coalesced by `BrowserHost`).
pub fn on_pointermove(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "pointermove",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `pointerup` handler receiving `PointerPayload`.
pub fn on_pointerup(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "pointerup",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// Non-bubbling `scroll` handler receiving `ScrollPayload`.
pub fn on_scroll(
  node: Node(msg),
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "scroll",
      options: view.default_event_options(),
      handler: handler,
    ),
  )
}

/// `toggle` handler for `<details>` and `[popover]` elements delivering the open boolean.
pub fn on_toggle(node: Node(msg), handler: fn(Bool) -> msg) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(
      event: "toggle",
      options: view.default_event_options(),
      handler: fn(payload) {
        case payload {
          TogglePayload(is_open, ..) -> Some(handler(is_open))
          _ -> None
        }
      },
    ),
  )
}

/// Attach a general DOM event handler with explicit `EventOptions`.
pub fn on(
  node: Node(msg),
  event: String,
  opts: EventOptions,
  handler: fn(EventPayload) -> Option(msg),
) -> Node(msg) {
  view.with_event(
    node,
    EventHandler(event: event, options: opts, handler: handler),
  )
}

/// Mark an element draggable with declarative `dataTransfer` payload and `effectAllowed`.
pub fn draggable(
  node: Node(msg),
  drag_data: List(#(String, String)),
  effect_allowed: String,
) -> Node(msg) {
  let opts =
    EventOptions(
      ..view.default_event_options(),
      drag_data: drag_data,
      effect_allowed: effect_allowed,
    )
  node
  |> view.with_attr("draggable", "true")
  |> view.with_event(
    EventHandler(event: "dragstart", options: opts, handler: fn(_) { None }),
  )
}

/// Mark an element as a drop target accepting matching MIME types with `dropEffect`.
pub fn drop_target(
  node: Node(msg),
  accepts: List(String),
  drop_effect: String,
) -> Node(msg) {
  let opts =
    EventOptions(
      ..view.default_event_options(),
      drop_accepts: accepts,
      drop_effect: drop_effect,
    )
  node
  |> view.with_event(
    EventHandler(event: "dragover", options: opts, handler: fn(_) { None }),
  )
  |> view.with_event(
    EventHandler(event: "dragenter", options: opts, handler: fn(_) { None }),
  )
}

/// Attach a keyed host-node `Mount` lifecycle hook to an element.
pub fn on_mount(node: Node(msg), m: Mount(msg)) -> Node(msg) {
  view.with_mount(node, m)
}
