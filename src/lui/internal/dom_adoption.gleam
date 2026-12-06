//// Single deep owner of DOM adoption & preservation rules beside `renderer.Host`
//// (Architecture Candidate #3).
////
//// Kept strictly separate from `lui/html/browser_host` so `browser_host.mount_with`
//// bundles exclude all hydration/adoption code and browser adoption FFI.

import gleam/option.{type Option, None, Some}
import lui/html/browser_host.{type DomNode, type HostState}
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/ffi
import lui/internal/kernel.{type AdoptionAdapter, AdoptionAdapter}
import lui/internal/path_ns
import lui/renderer.{
  type Host, type HydrationHost, CommentNode, ElementNode, OtherNode, TextNode,
}
import lui/view.{type Attr}

@external(javascript, "../../lui_dom_ffi.mjs", "set_host_hydrating")
fn ffi_set_host_hydrating(state: HostState) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_try_apply_adopted")
fn ffi_try_apply_adopted(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Bool

@external(javascript, "../../lui_dom_ffi.mjs", "host_reconcile_adopted_attrs")
fn ffi_reconcile_adopted_attrs(
  node: DomNode,
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "host_capture_dirty_control")
fn ffi_capture_dirty_control(
  state: HostState,
  node: DomNode,
  tag: String,
) -> Nil

@external(javascript, "../../lui_dom_ffi.mjs", "first_child_or_end")
fn ffi_first_child_or_end(node: DomNode, end: DomNode) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "next_sibling_or_end")
fn ffi_next_sibling_or_end(node: DomNode, end: DomNode) -> DomNode

@external(javascript, "../../lui_dom_ffi.mjs", "get_attr")
fn ffi_get_attr(node: DomNode, name: String) -> Option(String)

/// Build a browser DOM adoption adapter sharing a single hydrating `HostState`,
/// unboxed sibling stepping, write-free fast-path decline, and dirty-control capture.
pub fn browser(container: DomNode) -> AdoptionAdapter(DomNode) {
  let state = browser_host.create_host_state(container)
  ffi_set_host_hydrating(state)
  let host = browser_host.build_host(state, None)
  let live_ops = browser_host.build_browser_ops(state)
  let is_svg = fn(node: DomNode) -> Bool {
    path_ns.same_namespace(browser_host.node_namespace(node), Svg)
  }
  AdoptionAdapter(
    host: host,
    live_ops: Some(live_ops),
    is_svg_element: is_svg,
    matches_element: fn(existing, el_ns, tag, expected_id) {
      element_matches(
        host,
        is_svg,
        ffi_get_attr,
        existing,
        el_ns,
        tag,
        expected_id,
      )
    },
    capture_dirty_control: fn(node, tag) {
      ffi_capture_dirty_control(state, node, tag)
    },
    reconcile_adopted_attrs: ffi_reconcile_adopted_attrs,
    try_apply: ffi_try_apply_adopted,
    first_or_end: ffi_first_child_or_end,
    next_or_end: ffi_next_sibling_or_end,
  )
}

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
    first_or_end: fn(parent, end) {
      option.unwrap(host.first_child(parent), end)
    },
    next_or_end: fn(node, end) { option.unwrap(host.next_sibling(node), end) },
  )
}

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
