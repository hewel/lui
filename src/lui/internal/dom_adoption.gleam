//// Single deep owner of DOM adoption & preservation rules beside `renderer.Host`
//// (Architecture Candidate #3).
////
//// Kept strictly separate from `lui/html/browser_host` so `browser_host.mount_with`
//// bundles exclude all hydration/adoption code and browser adoption FFI.

@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/html/browser_host.{type DomNode, type HostState}
@target(javascript)
import lui/internal/attribute.{type Namespace, Html, Svg}
@target(javascript)
import lui/internal/ffi.{type Ref}
@target(javascript)
import lui/internal/kernel.{type AdoptionAdapter, AdoptionAdapter}
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/renderer.{
  type Host, type HydrationHost, CommentNode, ElementNode, OtherNode, TextNode,
}
@target(javascript)
import lui/view.{type Attr}

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "set_host_hydrating")
fn ffi_set_host_hydrating(state: HostState) -> Nil

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_try_apply_adopted")
fn ffi_try_apply_adopted(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Bool

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_reconcile_adopted_attrs")
fn ffi_reconcile_adopted_attrs(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_capture_dirty_control")
fn ffi_capture_dirty_control(
  state: HostState,
  node: DomNode,
  tag: String,
) -> Nil

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "first_child_or_end")
fn ffi_first_child_or_end(node: DomNode, end: DomNode) -> DomNode

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "next_sibling_or_end")
fn ffi_next_sibling_or_end(node: DomNode, end: DomNode) -> DomNode

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_is_svg_element")
fn ffi_is_svg_element(node: DomNode) -> Bool

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_adopt_next_element")
fn ffi_adopt_next_element(
  state: HostState,
  cursor_ref: Ref(DomNode),
  cursor_parent: DomNode,
  el_ns: Namespace,
  tag: String,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> DomNode

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_adopt_single_text")
fn ffi_adopt_single_text(parent: DomNode, content: String) -> DomNode

@target(javascript)
@external(javascript, "../../lui_hydrate_ffi.mjs", "host_matches_element")
fn ffi_matches_element(
  existing: DomNode,
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> Bool

@target(javascript)
/// Build a browser DOM adoption adapter sharing a single hydrating `HostState`,
/// unboxed sibling stepping, write-free fast-path decline, and dirty-control capture.
pub fn browser(container: DomNode) -> AdoptionAdapter(DomNode) {
  let state = browser_host.create_host_state(container)
  ffi_set_host_hydrating(state)
  let host = browser_host.build_live_host(state)
  let live_ops = browser_host.build_browser_ops(state)
  AdoptionAdapter(
    host: host,
    live_ops: Some(live_ops),
    is_svg_element: ffi_is_svg_element,
    matches_element: ffi_matches_element,
    capture_dirty_control: fn(node, tag) {
      ffi_capture_dirty_control(state, node, tag)
    },
    reconcile_adopted_attrs: ffi_reconcile_adopted_attrs,
    try_apply: ffi_try_apply_adopted,
    adopt_next_element: Some(
      fn(cursor_ref, cursor_parent, el_ns, tag, class_name, attrs, styles) {
        ffi_adopt_next_element(
          state,
          cursor_ref,
          cursor_parent,
          el_ns,
          tag,
          class_name,
          attrs,
          styles,
        )
      },
    ),
    adopt_single_text: Some(ffi_adopt_single_text),
    first_or_end: ffi_first_child_or_end,
    next_or_end: ffi_next_sibling_or_end,
  )
}

@target(javascript)
/// Build a generic host-parameterized adoption adapter from a `renderer.HydrationHost(h)`
/// (used by `hydrate.hydrate_on_host` and `lui/testing/play.hydrate`).
pub fn on_host(h: HydrationHost(h)) -> AdoptionAdapter(h) {
  let host = h.host
  AdoptionAdapter(
    host: host,
    live_ops: None,
    is_svg_element: h.is_svg_element,
    matches_element: fn(existing, el_ns, tag, expected_id) {
      element_matches(
        host,
        h.is_svg_element,
        h.get_attr,
        existing,
        el_ns,
        tag,
        expected_id,
      )
    },
    capture_dirty_control: h.capture_dirty_control,
    reconcile_adopted_attrs: fn(node, _ns, class_name, attrs, styles) {
      h.reconcile_adopted_attrs(node, class_name, attrs, styles)
    },
    try_apply: fn(_, _, _, _, _) { False },
    adopt_next_element: None,
    adopt_single_text: None,
    first_or_end: fn(parent, end) {
      option.unwrap(host.first_child(parent), end)
    },
    next_or_end: fn(node, end) { option.unwrap(host.next_sibling(node), end) },
  )
}

@target(javascript)
fn element_matches(
  host: Host(h),
  is_svg_element: fn(h) -> Bool,
  get_attr: fn(h, String) -> Option(String),
  existing: h,
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> Bool {
  case host.node_type(existing) {
    TextNode | CommentNode | OtherNode -> False
    ElementNode -> {
      let existing_ns = case is_svg_element(existing) {
        True -> Svg
        False -> Html
      }
      case path_ns.same_namespace(existing_ns, el_ns) {
        False -> False
        True -> {
          let dom_tag = host.tag_name(existing)
          let tag_matches = case el_ns {
            Svg -> dom_tag == tag
            Html ->
              dom_tag == tag || ffi.ascii_lower(dom_tag) == ffi.ascii_lower(tag)
          }
          case tag_matches, expected_id {
            False, _ -> False
            True, None -> True
            True, Some(want_id) ->
              case get_attr(existing, "id") {
                Some(actual_id) -> actual_id == want_id
                None -> False
              }
          }
        }
      }
    }
  }
}

@internal
pub type JsOnlyTarget
