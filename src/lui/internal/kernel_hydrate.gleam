@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/attribute.{type Namespace}
@target(javascript)
import lui/internal/ffi.{type Erased, type Ref, type Vec}
@target(javascript)
import lui/internal/instance
@target(javascript)
import lui/internal/kernel.{
  type AdoptionAdapter, type HydrationCursor, type MountedNode, type RenderScope,
  MountedEmpty, MountedFragment, MountedLazy, MountedText, RenderScope,
}
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/renderer.{type Host, CommentNode, ElementNode, OtherNode, TextNode}
@target(javascript)
import lui/view.{
  type Attr, type EventHandler, type KeepAlivePolicy, type MountHook, type Node,
  type NodeKind, ChildKindNode, ElementKind, EmptyKind, FragmentKind,
  HeadlessKind, KeepAliveKind, LazyKind, SlotKind, TextKind,
}

// --- Hydration-Only Cursor & DOM Helpers ---

@target(javascript)
fn advance_to_non_comment(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
  preserve_foreign: Bool,
) -> host_node {
  advance_comments_loop(
    host,
    adapter,
    parent_dom,
    current,
    ffi.get_ref(current),
    preserve_foreign,
  )
}

@target(javascript)
fn advance_comments_loop(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
  node: host_node,
  preserve_foreign: Bool,
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case host.node_type(node) {
        CommentNode -> {
          let next = adapter.next_or_end(node, parent_dom)
          ffi.set_ref(current, next)
          case preserve_foreign {
            True -> Nil
            False -> host.remove_node(parent_dom, node)
          }
          advance_comments_loop(
            host,
            adapter,
            parent_dom,
            current,
            next,
            preserve_foreign,
          )
        }
        ElementNode | TextNode | OtherNode -> node
      }
  }
}

@target(javascript)
fn drain_dom_children(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
) -> Nil {
  let first = adapter.first_or_end(parent_dom, parent_dom)
  case ffi.identical(first, parent_dom) {
    True -> Nil
    False -> drain_siblings(host, adapter, parent_dom, first)
  }
}

@target(javascript)
fn drain_siblings(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  node: host_node,
) -> Nil {
  case ffi.identical(node, parent_dom) {
    True -> Nil
    False -> {
      let next = adapter.next_or_end(node, parent_dom)
      host.remove_node(parent_dom, node)
      drain_siblings(host, adapter, parent_dom, next)
    }
  }
}

// --- Tree-Shakeable Hydration Adoption Path (referenced ONLY by `lui/html/hydrate`) ---

@target(javascript)
pub fn hydrate_node(
  scope: RenderScope(host_node),
  raw_node: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let kind = view.node_kind(raw_node)
  case kind {
    FragmentKind -> {
      let node = kernel.normalize_single(raw_node)
      hydrate_node_tagged(
        scope,
        node,
        view.node_kind(node),
        parent_dom,
        anchor,
        cursor,
      )
    }
    _ -> hydrate_node_tagged(scope, raw_node, kind, parent_dom, anchor, cursor)
  }
}

@target(javascript)
fn hydrate_child_direct(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  spec: view.ChildSpec(Erased),
) -> MountedNode(host_node) {
  scope.tree.hooks.mount_child(scope, spec, parent_dom, anchor, Some(cursor))
}

@target(javascript)
fn hydrate_headless_direct(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  spec: view.HeadlessSpec(Erased),
) -> MountedNode(host_node) {
  scope.tree.hooks.mount_headless(scope, spec, parent_dom, anchor, Some(cursor))
}

@target(javascript)
fn hydrate_node_tagged(
  scope: RenderScope(host_node),
  node: Node(Erased),
  kind: NodeKind,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let host = tree.host
  case kind {
    ElementKind ->
      view.with_element4(
        node,
        scope,
        parent_dom,
        anchor,
        cursor,
        hydrate_element,
        MountedEmpty,
      )

    TextKind -> {
      let content = view.text_content(node)
      case content == "" {
        True -> MountedEmpty
        False -> {
          let cursor_parent = cursor.parent_dom
          let current = cursor.current
          let preserve_foreign = cursor.preserve_foreign
          let adapter = cursor.adapter
          let cur =
            advance_to_non_comment(
              host,
              adapter,
              cursor_parent,
              current,
              preserve_foreign,
            )
          case preserve_foreign {
            True -> {
              let matched =
                find_matching_text_sibling(host, adapter, cursor_parent, cur)
              case ffi.identical(matched, cursor_parent) {
                False -> {
                  ffi.set_ref(
                    current,
                    adapter.next_or_end(matched, cursor_parent),
                  )
                  host.set_text(matched, content)
                  MountedText(dom: matched, content: content)
                }
                True -> {
                  let dom = host.create_text(content)
                  let ref_node = case ffi.identical(cur, cursor_parent) {
                    True -> anchor
                    False -> Some(cur)
                  }
                  kernel.insert_dom(host, parent_dom, dom, ref_node)
                  MountedText(dom: dom, content: content)
                }
              }
            }
            False ->
              case ffi.identical(cur, cursor_parent) {
                True -> {
                  let dom = host.create_text(content)
                  kernel.insert_dom(host, parent_dom, dom, anchor)
                  MountedText(dom: dom, content: content)
                }
                False ->
                  case host.node_type(cur) {
                    TextNode -> {
                      ffi.set_ref(
                        current,
                        adapter.next_or_end(cur, cursor_parent),
                      )
                      host.set_text(cur, content)
                      MountedText(dom: cur, content: content)
                    }
                    ElementNode | CommentNode | OtherNode -> {
                      let dom = host.create_text(content)
                      kernel.insert_dom(host, parent_dom, dom, Some(cur))
                      MountedText(dom: dom, content: content)
                    }
                  }
              }
          }
        }
      }
    }

    ChildKindNode ->
      view.with_child_spec4(
        node,
        scope,
        parent_dom,
        anchor,
        cursor,
        hydrate_child_direct,
        MountedEmpty,
      )

    HeadlessKind ->
      view.with_headless_spec4(
        node,
        scope,
        parent_dom,
        anchor,
        cursor,
        hydrate_headless_direct,
        MountedEmpty,
      )

    LazyKind ->
      case ffi.try_call(view.lazy_render(node)) {
        Ok(inner_vnode) -> {
          let inner =
            hydrate_node(scope, inner_vnode, parent_dom, anchor, cursor)
          MountedLazy(
            key: view.lazy_key(node),
            arg1: view.lazy_arg1(node),
            arg2: view.lazy_arg2(node),
            arg3: view.lazy_arg3(node),
            arity: view.lazy_arity(node),
            inner: inner,
            live: kernel.mounted_live(inner),
          )
        }
        Error(err) -> {
          tree.hooks.fail_instance(tree, scope.dispatch_scope, "lazy", err)
          MountedEmpty
        }
      }

    EmptyKind -> MountedEmpty

    FragmentKind -> {
      let normalized = view.normalize_children(view.fragment_nodes(node))
      let out = ffi.vec_new()
      let live_sum =
        hydrate_children_list(
          scope,
          normalized,
          parent_dom,
          anchor,
          cursor,
          out,
          0,
        )
      MountedFragment(children: out, live: live_sum)
    }

    KeepAliveKind ->
      hydrate_keep_alive(
        scope,
        view.keep_alive_key(node),
        view.keep_alive_policy(node),
        view.kept_child(node),
        parent_dom,
        anchor,
        cursor,
      )

    SlotKind ->
      hydrate_slot_outlet(
        scope,
        view.slot_name(node),
        parent_dom,
        anchor,
        cursor,
      )
  }
}

@target(javascript)
fn hydrate_element(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  tag: String,
  key: view.ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  children: List(Node(Erased)),
) -> MountedNode(host_node) {
  let el_ns = path_ns.resolve_element_namespace(scope.namespace, tag)
  let adapter = cursor.adapter
  let cursor_parent = cursor.parent_dom
  let preserve_foreign = cursor.preserve_foreign
  case preserve_foreign, adapter.adopt_next_element {
    False, Some(adopt_next) -> {
      let adopted_dom =
        adopt_next(
          cursor.current,
          cursor_parent,
          el_ns,
          tag,
          class_name,
          attrs,
          styles,
        )
      case ffi.identical(adopted_dom, cursor_parent) {
        False ->
          hydrate_element_children_and_finish(
            scope,
            adapter,
            parent_dom,
            anchor,
            adopted_dom,
            True,
            False,
            tag,
            el_ns,
            key,
            class_name,
            attrs,
            styles,
            events,
            mounts,
            [],
            False,
            children,
          )
        True ->
          hydrate_element_canonical(
            scope,
            parent_dom,
            anchor,
            cursor,
            tag,
            el_ns,
            key,
            class_name,
            attrs,
            styles,
            events,
            mounts,
            children,
          )
      }
    }
    _, _ ->
      hydrate_element_canonical(
        scope,
        parent_dom,
        anchor,
        cursor,
        tag,
        el_ns,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
      )
  }
}

@target(javascript)
fn hydrate_element_canonical(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  tag: String,
  el_ns: Namespace,
  key: view.ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  children: List(Node(Erased)),
) -> MountedNode(host_node) {
  case attribute.valid_tag_name(el_ns, tag) {
    False -> {
      scope.tree.hooks.fail_instance(
        scope.tree,
        scope.dispatch_scope,
        "view",
        "Invalid tag name: " <> tag,
      )
      MountedEmpty
    }
    True -> {
      let tree = scope.tree
      let host = tree.host
      let adapter = cursor.adapter
      let is_custom_el = path_ns.is_html_custom_element(el_ns, tag)
      let cursor_parent = cursor.parent_dom
      let current = cursor.current
      let preserve_foreign = cursor.preserve_foreign

      let cur =
        advance_to_non_comment(
          host,
          adapter,
          cursor_parent,
          current,
          preserve_foreign,
        )
      let #(dom, adopted) = case preserve_foreign {
        True -> {
          let expected_id = kernel.find_attr_value(attrs, "id")
          let matched =
            find_matching_element_sibling(
              adapter,
              cursor_parent,
              cur,
              el_ns,
              tag,
              expected_id,
            )
          case ffi.identical(matched, cursor_parent) {
            False -> {
              ffi.set_ref(current, adapter.next_or_end(matched, cursor_parent))
              #(matched, True)
            }
            True -> {
              let created = kernel.create_host_element(host, el_ns, tag)
              let ref_node = case ffi.identical(cur, cursor_parent) {
                True -> anchor
                False -> Some(cur)
              }
              kernel.insert_dom(host, parent_dom, created, ref_node)
              #(created, False)
            }
          }
        }
        False ->
          case ffi.identical(cur, cursor_parent) {
            True -> {
              let created = kernel.create_host_element(host, el_ns, tag)
              kernel.insert_dom(host, parent_dom, created, anchor)
              #(created, False)
            }
            False ->
              case adapter.matches_element(cur, el_ns, tag, None) {
                True -> {
                  ffi.set_ref(current, adapter.next_or_end(cur, cursor_parent))
                  #(cur, True)
                }
                False -> {
                  let next = adapter.next_or_end(cur, cursor_parent)
                  ffi.set_ref(current, next)
                  host.remove_node(cursor_parent, cur)
                  let created = kernel.create_host_element(host, el_ns, tag)
                  let insert_anchor = case ffi.identical(next, cursor_parent) {
                    True -> None
                    False -> Some(next)
                  }
                  kernel.insert_dom(host, parent_dom, created, insert_anchor)
                  #(created, False)
                }
              }
          }
      }

      // Capture pre-hydration dirty form edits FIRST, then attempt single-pass
      // all-or-decline adoption before falling back to canonical reconcile + apply.
      let #(refs, has_prop) = case adopted {
        True -> {
          adapter.capture_dirty_control(dom, tag)
          case adapter.try_apply(dom, el_ns, class_name, attrs, styles) {
            True -> #([], False)
            False -> {
              adapter.reconcile_adopted_attrs(
                dom,
                el_ns,
                class_name,
                attrs,
                styles,
              )
              case class_name, is_custom_el {
                "", True -> Nil
                _, _ -> host.set_class(dom, class_name)
              }
              let res = case attrs {
                [] -> #([], False)
                _ ->
                  kernel.apply_initial_attrs(
                    tree,
                    dom,
                    el_ns,
                    attrs,
                    scope.dispatch_scope,
                    [],
                    False,
                  )
              }
              case styles {
                [] -> Nil
                _ -> kernel.apply_initial_styles(tree, dom, styles)
              }
              res
            }
          }
        }
        False -> {
          case class_name {
            "" -> Nil
            _ -> host.set_class(dom, class_name)
          }
          let res = case attrs {
            [] -> #([], False)
            _ ->
              kernel.apply_initial_attrs(
                tree,
                dom,
                el_ns,
                attrs,
                scope.dispatch_scope,
                [],
                False,
              )
          }
          case styles {
            [] -> Nil
            _ -> kernel.apply_initial_styles(tree, dom, styles)
          }
          res
        }
      }

      hydrate_element_children_and_finish(
        scope,
        adapter,
        parent_dom,
        anchor,
        dom,
        adopted,
        is_custom_el,
        tag,
        el_ns,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        refs,
        has_prop,
        children,
      )
    }
  }
}

@target(javascript)
fn hydrate_element_children_and_finish(
  scope: RenderScope(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  dom: host_node,
  adopted: Bool,
  is_custom_el: Bool,
  tag: String,
  el_ns: Namespace,
  key: view.ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  refs: List(String),
  has_prop: Bool,
  children: List(Node(Erased)),
) -> MountedNode(host_node) {
  let host = scope.tree.host
  let child_ns = path_ns.child_namespace_for(el_ns, tag)
  let child_scope = case path_ns.same_namespace(child_ns, scope.namespace) {
    True -> scope
    False -> RenderScope(..scope, namespace: child_ns)
  }

  let #(children_vec, child_live) = case children {
    [] -> {
      // Preserve extra widget-owned light-DOM children on HTML custom elements.
      case adopted && !is_custom_el {
        True -> drain_dom_children(host, adapter, dom)
        False -> Nil
      }
      #(ffi.empty_vec(), 0)
    }
    [single] -> {
      let ckind = view.node_kind(single)
      case ckind {
        TextKind -> {
          let content = view.text_content(single)
          case content == "" {
            True -> {
              case adopted && !is_custom_el {
                True -> drain_dom_children(host, adapter, dom)
                False -> Nil
              }
              #(ffi.empty_vec(), 0)
            }
            False ->
              case adopted {
                False -> {
                  let tdom = host.create_text(content)
                  host.append_child(dom, tdom)
                  #(ffi.vec_of1(MountedText(dom: tdom, content: content)), 0)
                }
                True ->
                  case !is_custom_el, adapter.adopt_single_text {
                    True, Some(adopt_text) -> {
                      let tdom = adopt_text(dom, content)
                      case ffi.identical(tdom, dom) {
                        False -> #(
                          ffi.vec_of1(MountedText(dom: tdom, content: content)),
                          0,
                        )
                        True -> {
                          let cc =
                            kernel.make_hydration_cursor(adapter, dom, False)
                          let m =
                            hydrate_node_tagged(
                              child_scope,
                              single,
                              TextKind,
                              dom,
                              None,
                              cc,
                            )
                          kernel.drain_remaining_cursor(host, cc)
                          #(ffi.vec_of1(m), 0)
                        }
                      }
                    }
                    _, _ -> {
                      let cc =
                        kernel.make_hydration_cursor(adapter, dom, is_custom_el)
                      let m =
                        hydrate_node_tagged(
                          child_scope,
                          single,
                          TextKind,
                          dom,
                          None,
                          cc,
                        )
                      case is_custom_el {
                        False -> kernel.drain_remaining_cursor(host, cc)
                        True -> Nil
                      }
                      #(ffi.vec_of1(m), 0)
                    }
                  }
              }
          }
        }
        EmptyKind -> {
          case adopted && !is_custom_el {
            True -> drain_dom_children(host, adapter, dom)
            False -> Nil
          }
          #(ffi.empty_vec(), 0)
        }
        FragmentKind ->
          hydrate_normalized_children(
            child_scope,
            adapter,
            dom,
            children,
            adopted,
            is_custom_el,
          )
        ElementKind
        | ChildKindNode
        | HeadlessKind
        | LazyKind
        | KeepAliveKind
        | SlotKind ->
          case adopted {
            True -> {
              let cc = kernel.make_hydration_cursor(adapter, dom, is_custom_el)
              let m =
                hydrate_node_tagged(child_scope, single, ckind, dom, None, cc)
              case is_custom_el {
                False -> kernel.drain_remaining_cursor(host, cc)
                True -> Nil
              }
              #(ffi.vec_of1(m), kernel.mounted_live(m))
            }
            False -> {
              let m = kernel.mount_node(child_scope, single, dom, None)
              #(ffi.vec_of1(m), kernel.mounted_live(m))
            }
          }
      }
    }
    _ ->
      hydrate_direct_children(
        child_scope,
        adapter,
        dom,
        children,
        adopted,
        is_custom_el,
      )
  }

  kernel.finish_mount_element(
    scope,
    dom,
    tag,
    el_ns,
    key,
    class_name,
    attrs,
    styles,
    events,
    mounts,
    refs,
    has_prop,
    children_vec,
    child_live,
    False,
    parent_dom,
    anchor,
  )
}

@target(javascript)
fn next_could_coalesce_text(rest: List(Node(Erased))) -> Bool {
  case rest {
    [] -> False
    [next, ..] ->
      case view.node_kind(next) {
        TextKind | EmptyKind | FragmentKind -> True
        _ -> False
      }
  }
}

@target(javascript)
/// Single-pass child hydration avoiding `view.normalize_children` / `is_already_normalized`
/// double traversal for ordinary lists, falling back seamlessly for `Fragment` or adjacent `Text`.
fn hydrate_direct_children(
  scope: RenderScope(host_node),
  adapter: AdoptionAdapter(host_node),
  dom: host_node,
  children: List(Node(Erased)),
  adopted: Bool,
  is_custom_el: Bool,
) -> #(Vec(MountedNode(host_node)), Int) {
  case adopted {
    False ->
      hydrate_normalized_children(
        scope,
        adapter,
        dom,
        children,
        False,
        is_custom_el,
      )
    True -> {
      let host = scope.tree.host
      let out = ffi.vec_new()
      let cc = kernel.make_hydration_cursor(adapter, dom, is_custom_el)
      let live =
        hydrate_children_direct_loop(scope, children, dom, None, cc, out, 0)
      case is_custom_el {
        False -> kernel.drain_remaining_cursor(host, cc)
        True -> Nil
      }
      case ffi.vec_length(out) == 0 {
        True -> #(ffi.empty_vec(), 0)
        False -> #(out, live)
      }
    }
  }
}

@target(javascript)
fn hydrate_children_direct_loop(
  scope: RenderScope(host_node),
  nodes: List(Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  out: Vec(MountedNode(host_node)),
  live_acc: Int,
) -> Int {
  case nodes {
    [] -> live_acc
    [n, ..rest] -> {
      let kind = view.node_kind(n)
      case kind {
        EmptyKind ->
          hydrate_children_direct_loop(
            scope,
            rest,
            parent_dom,
            anchor,
            cursor,
            out,
            live_acc,
          )
        FragmentKind ->
          hydrate_children_list(
            scope,
            view.normalize_children(nodes),
            parent_dom,
            anchor,
            cursor,
            out,
            live_acc,
          )
        TextKind -> {
          let content = view.text_content(n)
          case content == "" {
            True ->
              hydrate_children_direct_loop(
                scope,
                rest,
                parent_dom,
                anchor,
                cursor,
                out,
                live_acc,
              )
            False ->
              case next_could_coalesce_text(rest) {
                True ->
                  hydrate_children_list(
                    scope,
                    view.normalize_children(nodes),
                    parent_dom,
                    anchor,
                    cursor,
                    out,
                    live_acc,
                  )
                False -> {
                  let m =
                    hydrate_node_tagged(
                      scope,
                      n,
                      TextKind,
                      parent_dom,
                      anchor,
                      cursor,
                    )
                  ffi.vec_push(out, m)
                  hydrate_children_direct_loop(
                    scope,
                    rest,
                    parent_dom,
                    anchor,
                    cursor,
                    out,
                    live_acc,
                  )
                }
              }
          }
        }
        ElementKind
        | ChildKindNode
        | HeadlessKind
        | LazyKind
        | KeepAliveKind
        | SlotKind -> {
          let m =
            hydrate_node_tagged(scope, n, kind, parent_dom, anchor, cursor)
          ffi.vec_push(out, m)
          hydrate_children_direct_loop(
            scope,
            rest,
            parent_dom,
            anchor,
            cursor,
            out,
            live_acc + kernel.mounted_live(m),
          )
        }
      }
    }
  }
}

@target(javascript)
fn hydrate_normalized_children(
  scope: RenderScope(host_node),
  adapter: AdoptionAdapter(host_node),
  dom: host_node,
  children: List(Node(Erased)),
  adopted: Bool,
  is_custom_el: Bool,
) -> #(Vec(MountedNode(host_node)), Int) {
  let host = scope.tree.host
  let normalized = view.normalize_children(children)
  case normalized {
    [] -> {
      case adopted && !is_custom_el {
        True -> drain_dom_children(host, adapter, dom)
        False -> Nil
      }
      #(ffi.empty_vec(), 0)
    }
    _ -> {
      let out = ffi.vec_new()
      let live = case adopted {
        True -> {
          let cc = kernel.make_hydration_cursor(adapter, dom, is_custom_el)
          let l =
            hydrate_children_list(scope, normalized, dom, None, cc, out, 0)
          case is_custom_el {
            False -> kernel.drain_remaining_cursor(host, cc)
            True -> Nil
          }
          l
        }
        False ->
          kernel.mount_children_list(scope, normalized, dom, None, out, 0)
      }
      #(out, live)
    }
  }
}

@target(javascript)
fn find_matching_element_sibling(
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  node: host_node,
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case adapter.matches_element(node, el_ns, tag, expected_id) {
        True -> node
        False ->
          find_matching_element_sibling(
            adapter,
            parent_dom,
            adapter.next_or_end(node, parent_dom),
            el_ns,
            tag,
            expected_id,
          )
      }
  }
}

@target(javascript)
fn find_matching_text_sibling(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  node: host_node,
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case host.node_type(node) {
        TextNode -> node
        ElementNode | CommentNode | OtherNode ->
          find_matching_text_sibling(
            host,
            adapter,
            parent_dom,
            adapter.next_or_end(node, parent_dom),
          )
      }
  }
}

@target(javascript)
fn hydrate_children_list(
  scope: RenderScope(host_node),
  nodes: List(Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
  out: Vec(MountedNode(host_node)),
  live_acc: Int,
) -> Int {
  case nodes {
    [] -> live_acc
    [n, ..rest] -> {
      let m = hydrate_node(scope, n, parent_dom, anchor, cursor)
      ffi.vec_push(out, m)
      hydrate_children_list(
        scope,
        rest,
        parent_dom,
        anchor,
        cursor,
        out,
        live_acc + kernel.mounted_live(m),
      )
    }
  }
}

@target(javascript)
fn hydrate_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let owner = scope.dispatch_scope
  let slot_vnode = instance.get_slot(owner, name, view.empty())
  let slot_dispatch = option.unwrap(instance.declarer(owner), owner)
  let slot_tree_parent = scope.tree_parent
  let slot_prefix =
    path_ns.slot_path_prefix(kernel.scope_path_prefix(scope), name)
  let slot_scope =
    RenderScope(
      tree: scope.tree,
      dispatch_scope: slot_dispatch,
      tree_parent: slot_tree_parent,
      path_prefix: Some(slot_prefix),
      namespace: scope.namespace,
    )
  let inner = hydrate_node(slot_scope, slot_vnode, parent_dom, anchor, cursor)
  kernel.finish_slot_outlet(
    scope,
    name,
    owner,
    slot_tree_parent,
    slot_prefix,
    slot_vnode,
    inner,
    parent_dom,
  )
}

@target(javascript)
fn hydrate_keep_alive(
  scope: RenderScope(host_node),
  key: String,
  policy: KeepAlivePolicy,
  inner_vnode: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  kernel.restore_or_mount_keep_alive(
    scope,
    key,
    policy,
    inner_vnode,
    parent_dom,
    anchor,
    fn() { hydrate_node(scope, inner_vnode, parent_dom, anchor, cursor) },
  )
}

@internal
pub type JsOnlyTarget
