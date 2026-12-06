import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/component.{
  type Component, type HeadlessComponent, type LazyComponent, type ReadSpec,
  LazyFailed, LazyIdle, LazyLoaded, LazyLoading,
}
import lui/feature.{type FeatureKey}
import lui/head.{type HeadNode, type ResolvedHead, HeadNode, Ltr, Rtl}
import lui/internal/ffi.{type Erased, type MutMap, type Vec}
import lui/internal/kernel
import lui/renderer
import lui/view.{
  type Attr, type Node, Attribute, BoolProp, Child, Element, Empty, FeatureChild,
  FloatProp, Fragment, Headless, IntProp, KeepAlive, Lazy, LazyChild, ModalProp,
  NormalChild, Property, RefKey, SlotOutlet, StringProp, Text,
}

/// Configuration options for server-side HTML rendering.
pub type ServerOptions {
  ServerOptions(
    root_key: String,
    features: List(#(String, Erased)),
    include_props: Bool,
    is_static: Bool,
  )
}

/// Result of `render_to_html`, carrying the clean HTML markup, serialized SSR
/// state JSON for client hydration, and folded document `ResolvedHead`.
pub type SsrResult {
  SsrResult(html: String, state_json: String, head: ResolvedHead)
}

@external(javascript, "../../lui_dom_ffi.mjs", "escape_html_text")
fn ffi_escape_html_text(s: String) -> String

@external(javascript, "../../lui_dom_ffi.mjs", "escape_html_attr")
fn ffi_escape_html_attr(s: String) -> String

@external(javascript, "../../lui_dom_ffi.mjs", "encode_ssr_state")
fn ffi_encode_ssr_state(
  root_key: String,
  is_static: Bool,
  states: MutMap(String, Erased),
  deferred: Vec(String),
) -> String

/// Default `ServerOptions` for standard SSR rendering.
pub fn default_options() -> ServerOptions {
  ServerOptions(
    root_key: "",
    features: [],
    include_props: False,
    is_static: False,
  )
}

/// Set an explicit `root_key` on `ServerOptions`.
pub fn with_root_key(opts: ServerOptions, root_key: String) -> ServerOptions {
  ServerOptions(..opts, root_key: root_key)
}

/// Mark the rendered payload as static SSR on `ServerOptions`.
pub fn with_static(opts: ServerOptions, is_static: Bool) -> ServerOptions {
  ServerOptions(..opts, is_static: is_static)
}

/// Provide a typed feature component implementation into `ServerOptions.features`.
pub fn with_feature(
  opts: ServerOptions,
  key: FeatureKey(props, event),
  comp: Component(props, model, msg, event),
) -> ServerOptions {
  let feat_id = feature.id(key)
  let next =
    list.filter(opts.features, fn(pair) { pair.0 != feat_id })
    |> list.append([#(feat_id, ffi.unsafe_coerce(comp))])
  ServerOptions(..opts, features: next)
}

/// Render a `Component` tree to clean HTML, serialized hydration state JSON,
/// and folded `ResolvedHead`.
pub fn render_to_html(
  comp: Component(props, model, msg, event),
  props: props,
) -> SsrResult {
  render_to_html_with(comp, props, default_options())
}

/// Render a `Component` tree with explicit `ServerOptions`.
pub fn render_to_html_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ServerOptions,
) -> SsrResult {
  let buf = ffi.vec_new()
  let states = ffi.map_new()
  let state_keys = ffi.vec_new()
  let deferred = ffi.vec_new()
  let feature_map = dict.from_list(opts.features)
  let st =
    RenderState(
      buf: buf,
      states: states,
      state_keys: state_keys,
      deferred: deferred,
      features: feature_map,
    )

  let erased_comp: Component(Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(comp)
  let erased_props: Erased = ffi.unsafe_coerce(props)
  let root_path = kernel.child_segment(erased_comp.name, opts.root_key)

  let resolved_head = case
    eval_component(
      st,
      erased_comp,
      erased_props,
      root_path,
      0,
      dict.new(),
      dict.new(),
      dict.new(),
      None,
    )
  {
    Ok(head_tree) ->
      case ffi.try_call(fn() { head.fold_head_tree(head_tree) }) {
        Ok(resolved) -> resolved
        Error(_) -> head.empty_resolved()
      }
    Error(_) -> head.empty_resolved()
  }

  let html = ffi.vec_join(st.buf, "")
  let state_json =
    ffi_encode_ssr_state(opts.root_key, opts.is_static, st.states, st.deferred)
  SsrResult(html: html, state_json: state_json, head: resolved_head)
}

/// Serialize a `ResolvedHead` into `#(head_html, html_attrs, body_attrs)` strings
/// suitable for embedding in an HTML document shell.
pub fn render_head_tags(resolved: ResolvedHead) -> #(String, String, String) {
  let head_buf = ffi.vec_new()

  case resolved.title {
    Some(t) -> {
      ffi.vec_push(head_buf, "<title>")
      ffi.vec_push(head_buf, ffi_escape_html_text(t))
      ffi.vec_push(head_buf, "</title>")
    }
    None -> Nil
  }

  list.each(resolved.metas, fn(m) {
    ffi.vec_push(head_buf, "<meta")
    case m.name {
      Some(n) -> {
        ffi.vec_push(head_buf, " name=\"")
        ffi.vec_push(head_buf, ffi_escape_html_attr(n))
        ffi.vec_push(head_buf, "\"")
      }
      None -> Nil
    }
    case m.property {
      Some(p) -> {
        ffi.vec_push(head_buf, " property=\"")
        ffi.vec_push(head_buf, ffi_escape_html_attr(p))
        ffi.vec_push(head_buf, "\"")
      }
      None -> Nil
    }
    ffi.vec_push(head_buf, " content=\"")
    ffi.vec_push(head_buf, ffi_escape_html_attr(m.content))
    ffi.vec_push(head_buf, "\" data-eui=\"")
    ffi.vec_push(head_buf, ffi_escape_html_attr(m.identity))
    ffi.vec_push(head_buf, "\">")
  })

  list.each(resolved.links, fn(l) {
    case ffi.is_blocked_url(l.href) {
      True -> Nil
      False -> {
        ffi.vec_push(head_buf, "<link rel=\"")
        ffi.vec_push(head_buf, ffi_escape_html_attr(l.rel))
        ffi.vec_push(head_buf, "\" href=\"")
        ffi.vec_push(head_buf, ffi_escape_html_attr(l.href))
        ffi.vec_push(head_buf, "\"")
        list.each(l.attrs, fn(pair) {
          let #(k, v) = pair
          case
            k == "data-eui"
            || { renderer.is_blocked_url_attr(k) && ffi.is_blocked_url(v) }
          {
            True -> Nil
            False -> {
              ffi.vec_push(head_buf, " ")
              ffi.vec_push(head_buf, k)
              ffi.vec_push(head_buf, "=\"")
              ffi.vec_push(head_buf, ffi_escape_html_attr(v))
              ffi.vec_push(head_buf, "\"")
            }
          }
        })
        ffi.vec_push(head_buf, " data-eui=\"")
        ffi.vec_push(head_buf, ffi_escape_html_attr(l.identity))
        ffi.vec_push(head_buf, "\">")
      }
    }
  })

  list.each(resolved.json_lds, fn(j) {
    ffi.vec_push(head_buf, "<script type=\"application/ld+json\" data-eui=\"")
    ffi.vec_push(head_buf, ffi_escape_html_attr(j.identity))
    ffi.vec_push(head_buf, "\">")
    ffi.vec_push(head_buf, ffi.escape_json_for_script(j.json))
    ffi.vec_push(head_buf, "</script>")
  })

  let html_parts = ffi.vec_new()
  case resolved.lang {
    Some(lang) ->
      ffi.vec_push(html_parts, "lang=\"" <> ffi_escape_html_attr(lang) <> "\"")
    None -> Nil
  }
  case resolved.dir {
    Some(Ltr) -> ffi.vec_push(html_parts, "dir=\"ltr\"")
    Some(Rtl) -> ffi.vec_push(html_parts, "dir=\"rtl\"")
    None -> Nil
  }
  case resolved.html_classes {
    [] -> Nil
    cls ->
      ffi.vec_push(
        html_parts,
        "class=\"" <> ffi_escape_html_attr(string.join(cls, " ")) <> "\"",
      )
  }
  list.each(resolved.html_data, fn(pair) {
    let #(k, v) = pair
    case k != "data-eui" && string.starts_with(k, "data-") {
      True ->
        ffi.vec_push(html_parts, k <> "=\"" <> ffi_escape_html_attr(v) <> "\"")
      False -> Nil
    }
  })

  let body_parts = ffi.vec_new()
  case resolved.body_classes {
    [] -> Nil
    cls ->
      ffi.vec_push(
        body_parts,
        "class=\"" <> ffi_escape_html_attr(string.join(cls, " ")) <> "\"",
      )
  }
  list.each(resolved.body_data, fn(pair) {
    let #(k, v) = pair
    case k != "data-eui" && string.starts_with(k, "data-") {
      True ->
        ffi.vec_push(body_parts, k <> "=\"" <> ffi_escape_html_attr(v) <> "\"")
      False -> Nil
    }
  })

  #(
    ffi.vec_join(head_buf, ""),
    ffi.vec_join(html_parts, " "),
    ffi.vec_join(body_parts, " "),
  )
}

// =============================================================================
// Internal SSR Evaluator & Fast Vec(String) Serializer
// =============================================================================

type SlotBinding {
  SlotBinding(node: Node(Erased), provider_slots: Dict(String, SlotBinding))
}

type RenderState {
  RenderState(
    buf: Vec(String),
    states: MutMap(String, Erased),
    state_keys: Vec(String),
    deferred: Vec(String),
    features: Dict(String, Erased),
  )
}

fn eval_component(
  st: RenderState,
  comp: Component(Erased, Erased, Erased, Erased),
  props: Erased,
  path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
) -> Result(HeadNode, String) {
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_keys)
  let start_deferred_len = ffi.vec_length(st.deferred)

  let res = case validate_reads(comp.reads, shared_env) {
    Error(err) -> Error(err)
    Ok(Nil) ->
      case ffi.try_call(fn() { comp.init(props) }) {
        Error(err) -> Error(err)
        Ok(init_step) -> {
          let model = init_step.model
          encode_state_if_present(
            st,
            path,
            comp.restore,
            comp.state_codec,
            model,
          )

          case extend_shared(shared_env, comp.shares, model, props) {
            Error(err) -> Error(err)
            Ok(next_shared) -> {
              let read_shared = fn(key_id) {
                case dict.get(shared_env, key_id) {
                  Ok(v) -> Some(v)
                  Error(_) -> None
                }
              }
              let ctx =
                view.make_context(
                  ffi.next_uid(),
                  fn() { path },
                  read_shared,
                  fn(_, _) { False },
                )

              let head_entries_res = case comp.head {
                None -> Ok([])
                Some(h) -> ffi.try_call(fn() { h(model, props) })
              }
              case head_entries_res {
                Error(err) -> Error(err)
                Ok(head_entries) -> {
                  let head_reducer = case comp.head_reducer {
                    None -> None
                    Some(r) -> Some(fn(resolved) { r(model, props, resolved) })
                  }

                  case ffi.try_call(fn() { comp.view(ctx, model, props) }) {
                    Error(err) -> Error(err)
                    Ok(root_node) -> {
                      let child_heads = ffi.vec_new()
                      case
                        render_node(
                          st,
                          root_node,
                          path,
                          depth,
                          next_shared,
                          incoming_slots,
                          child_heads,
                        )
                      {
                        Error(err) -> Error(err)
                        Ok(_) ->
                          Ok(HeadNode(
                            path: path,
                            entries: head_entries,
                            reducer: head_reducer,
                            children: ffi.vec_to_list(child_heads),
                          ))
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
  }

  case res {
    Ok(head_node) -> Ok(head_node)
    Error(err) -> {
      rollback_state(st, start_len, start_state_len, start_deferred_len)
      render_error_fallback(
        st,
        err,
        path,
        depth,
        shared_env,
        parent_slots,
        incoming_slots,
        parent_fallback,
        comp.on_error,
      )
    }
  }
}

fn eval_headless(
  st: RenderState,
  spec: view.HeadlessSpec(Erased),
  parent_path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  child_heads: Vec(HeadNode),
) -> Result(Nil, String) {
  let child_path =
    parent_path <> "/" <> kernel.child_segment(spec.component_name, spec.key)
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_keys)
  let start_deferred_len = ffi.vec_length(st.deferred)
  let hcomp: HeadlessComponent(Erased, Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(spec.component)

  let res = case validate_reads(hcomp.reads, shared_env) {
    Error(err) -> Error(err)
    Ok(Nil) ->
      case ffi.try_call(fn() { hcomp.init(spec.props) }) {
        Error(err) -> Error(err)
        Ok(init_step) -> {
          let model = init_step.model
          encode_state_if_present(
            st,
            child_path,
            hcomp.restore,
            hcomp.state_codec,
            model,
          )

          case extend_shared(shared_env, hcomp.shares, model, spec.props) {
            Error(err) -> Error(err)
            Ok(next_shared) -> {
              let read_shared = fn(key_id) {
                case dict.get(shared_env, key_id) {
                  Ok(v) -> Some(v)
                  Error(_) -> None
                }
              }
              let part_ctx =
                component.make_part_context(
                  ffi.next_uid(),
                  depth + 1,
                  fn() { child_path },
                  read_shared,
                  fn(_, _) { False },
                )

              let head_entries_res = case hcomp.head {
                None -> Ok([])
                Some(h) -> ffi.try_call(fn() { h(model, spec.props) })
              }
              case head_entries_res {
                Error(err) -> Error(err)
                Ok(head_entries) -> {
                  let head_reducer = case hcomp.head_reducer {
                    None -> None
                    Some(r) ->
                      Some(fn(resolved) { r(model, spec.props, resolved) })
                  }

                  case
                    ffi.try_call(fn() {
                      hcomp.parts(part_ctx, model, spec.props)
                    })
                  {
                    Error(err) -> Error(err)
                    Ok(parts) ->
                      case ffi.try_call(fn() { spec.render(parts) }) {
                        Error(err) -> Error(err)
                        Ok(rendered_node) -> {
                          let nested_heads = ffi.vec_new()
                          case
                            render_node(
                              st,
                              rendered_node,
                              child_path,
                              depth + 1,
                              next_shared,
                              parent_slots,
                              nested_heads,
                            )
                          {
                            Error(err) -> Error(err)
                            Ok(_) -> {
                              ffi.vec_push(
                                child_heads,
                                HeadNode(
                                  path: child_path,
                                  entries: head_entries,
                                  reducer: head_reducer,
                                  children: ffi.vec_to_list(nested_heads),
                                ),
                              )
                              Ok(Nil)
                            }
                          }
                        }
                      }
                  }
                }
              }
            }
          }
        }
      }
  }

  case res {
    Ok(_) -> Ok(Nil)
    Error(err) -> {
      rollback_state(st, start_len, start_state_len, start_deferred_len)
      case spec.fallback {
        Some(fb) ->
          render_fallback_node_safe(
            st,
            fn() { fb(err) },
            child_path,
            depth,
            shared_env,
            parent_slots,
            child_heads,
          )
        None -> Ok(Nil)
      }
    }
  }
}

fn render_error_fallback(
  st: RenderState,
  err: String,
  path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
  comp_on_error: Option(fn(String) -> Node(Erased)),
) -> Result(HeadNode, String) {
  let chosen = case parent_fallback {
    Some(fb) -> Some(#(fb, parent_slots))
    None ->
      case comp_on_error {
        Some(fb) -> Some(#(fb, incoming_slots))
        None -> None
      }
  }
  case chosen {
    None -> Ok(HeadNode(path: path, entries: [], reducer: None, children: []))
    Some(#(fb, chosen_slots)) -> {
      let fb_heads = ffi.vec_new()
      let _ =
        render_fallback_node_safe(
          st,
          fn() { fb(err) },
          path,
          depth,
          shared_env,
          chosen_slots,
          fb_heads,
        )
      Ok(HeadNode(
        path: path,
        entries: [],
        reducer: None,
        children: ffi.vec_to_list(fb_heads),
      ))
    }
  }
}

fn render_fallback_node_safe(
  st: RenderState,
  build: fn() -> Node(Erased),
  path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  child_heads: Vec(HeadNode),
) -> Result(Nil, String) {
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_keys)
  let start_deferred_len = ffi.vec_length(st.deferred)
  let start_heads_len = ffi.vec_length(child_heads)
  case ffi.try_call(build) {
    Error(_) -> Ok(Nil)
    Ok(node) ->
      case render_node(st, node, path, depth, shared_env, slots, child_heads) {
        Ok(_) -> Ok(Nil)
        Error(_) -> {
          rollback_state(st, start_len, start_state_len, start_deferred_len)
          rollback_buf(child_heads, start_heads_len)
          Ok(Nil)
        }
      }
  }
}

fn render_node(
  st: RenderState,
  node: Node(Erased),
  owner_path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  child_heads: Vec(HeadNode),
) -> Result(Nil, String) {
  case node {
    Empty -> Ok(Nil)

    Text(content) -> {
      case content {
        "" -> Nil
        _ -> ffi.vec_push(st.buf, ffi_escape_html_text(content))
      }
      Ok(Nil)
    }

    Fragment(kids) ->
      render_children(
        st,
        view.normalize_children(kids),
        owner_path,
        depth,
        shared_env,
        slots,
        child_heads,
      )

    Lazy(_key, _a1, _a2, _a3, _arity, render_fn) ->
      case ffi.try_call(render_fn) {
        Ok(inner) ->
          render_node(
            st,
            inner,
            owner_path,
            depth,
            shared_env,
            slots,
            child_heads,
          )
        Error(err) -> Error(err)
      }

    KeepAlive(_key, _policy, child) ->
      render_node(st, child, owner_path, depth, shared_env, slots, child_heads)

    SlotOutlet(name) ->
      case dict.get(slots, name) {
        Error(_) -> Ok(Nil)
        Ok(SlotBinding(slot_node, provider_slots)) -> {
          let slot_path = kernel.slot_path_prefix(owner_path, name)
          render_node(
            st,
            slot_node,
            slot_path,
            depth,
            shared_env,
            provider_slots,
            child_heads,
          )
        }
      }

    Child(spec) -> {
      let child_path =
        owner_path <> "/" <> kernel.child_segment(spec.component_name, spec.key)
      let child_slots =
        list.fold(spec.slots, dict.new(), fn(acc, pair) {
          dict.insert(
            acc,
            pair.0,
            SlotBinding(node: pair.1, provider_slots: slots),
          )
        })
      case spec.kind {
        NormalChild(raw_comp) -> {
          let child_comp: Component(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(raw_comp)
          case
            eval_component(
              st,
              child_comp,
              spec.props,
              child_path,
              depth + 1,
              shared_env,
              slots,
              child_slots,
              spec.fallback,
            )
          {
            Ok(hn) -> {
              ffi.vec_push(child_heads, hn)
              Ok(Nil)
            }
            Error(err) -> Error(err)
          }
        }

        LazyChild(raw_handle) -> {
          let handle: LazyComponent(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(raw_handle)
          case component.lazy_state(handle) {
            LazyLoaded(loaded_comp) ->
              case
                eval_component(
                  st,
                  loaded_comp,
                  spec.props,
                  child_path,
                  depth + 1,
                  shared_env,
                  slots,
                  child_slots,
                  spec.fallback,
                )
              {
                Ok(hn) -> {
                  ffi.vec_push(child_heads, hn)
                  Ok(Nil)
                }
                Error(err) -> Error(err)
              }
            LazyFailed(err) ->
              case spec.fallback {
                Some(fb) ->
                  render_fallback_node_safe(
                    st,
                    fn() { fb(err) },
                    child_path,
                    depth,
                    shared_env,
                    slots,
                    child_heads,
                  )
                None -> Ok(Nil)
              }
            LazyIdle | LazyLoading(_) -> {
              ffi.vec_push(st.deferred, child_path)
              case spec.loading_fallback {
                Some(loading) ->
                  render_fallback_node_safe(
                    st,
                    loading,
                    child_path,
                    depth + 1,
                    shared_env,
                    child_slots,
                    child_heads,
                  )
                None -> Ok(Nil)
              }
            }
          }
        }

        FeatureChild(feature_id) ->
          case dict.get(st.features, feature_id) {
            Ok(raw_comp) -> {
              let feat_comp: Component(Erased, Erased, Erased, Erased) =
                ffi.unsafe_coerce(raw_comp)
              case
                eval_component(
                  st,
                  feat_comp,
                  spec.props,
                  child_path,
                  depth + 1,
                  shared_env,
                  slots,
                  child_slots,
                  spec.fallback,
                )
              {
                Ok(hn) -> {
                  ffi.vec_push(child_heads, hn)
                  Ok(Nil)
                }
                Error(err) -> Error(err)
              }
            }
            Error(_) -> {
              ffi.vec_push(st.deferred, child_path)
              case spec.loading_fallback {
                Some(loading) ->
                  render_fallback_node_safe(
                    st,
                    loading,
                    child_path,
                    depth + 1,
                    shared_env,
                    child_slots,
                    child_heads,
                  )
                None -> Ok(Nil)
              }
            }
          }
      }
    }

    Headless(spec) ->
      eval_headless(st, spec, owner_path, depth, shared_env, slots, child_heads)

    Element(tag, _key, class_name, attrs, styles, _events, _mounts, kids) -> {
      ffi.vec_push(st.buf, "<")
      ffi.vec_push(st.buf, tag)

      let effective_class = resolve_effective_class(class_name, attrs)
      case effective_class {
        "" -> Nil
        _ -> {
          ffi.vec_push(st.buf, " class=\"")
          ffi.vec_push(st.buf, ffi_escape_html_attr(effective_class))
          ffi.vec_push(st.buf, "\"")
        }
      }

      let textarea_value = render_attrs(st.buf, tag, attrs)
      render_styles(st.buf, styles)
      ffi.vec_push(st.buf, ">")

      case view.is_void_tag(tag) {
        True -> Ok(Nil)
        False -> {
          let normalized = view.normalize_children(kids)
          case tag == "textarea", normalized, textarea_value {
            True, [], Some(val) -> {
              case val {
                "" -> Nil
                _ -> ffi.vec_push(st.buf, ffi_escape_html_text(val))
              }
              ffi.vec_push(st.buf, "</textarea>")
              Ok(Nil)
            }
            _, _, _ ->
              case
                render_children(
                  st,
                  normalized,
                  owner_path,
                  depth,
                  shared_env,
                  slots,
                  child_heads,
                )
              {
                Error(err) -> Error(err)
                Ok(_) -> {
                  ffi.vec_push(st.buf, "</")
                  ffi.vec_push(st.buf, tag)
                  ffi.vec_push(st.buf, ">")
                  Ok(Nil)
                }
              }
          }
        }
      }
    }
  }
}

fn render_children(
  st: RenderState,
  nodes: List(Node(Erased)),
  owner_path: String,
  depth: Int,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  child_heads: Vec(HeadNode),
) -> Result(Nil, String) {
  case nodes {
    [] -> Ok(Nil)
    [first, ..rest] ->
      case
        render_node(
          st,
          first,
          owner_path,
          depth,
          shared_env,
          slots,
          child_heads,
        )
      {
        Error(err) -> Error(err)
        Ok(_) ->
          render_children(
            st,
            rest,
            owner_path,
            depth,
            shared_env,
            slots,
            child_heads,
          )
      }
  }
}

fn render_attrs(
  buf: Vec(String),
  tag: String,
  attrs: List(Attr),
) -> Option(String) {
  let has_value_attr =
    list.any(attrs, fn(a) {
      case a {
        Attribute("value", _) -> True
        _ -> False
      }
    })
  render_attrs_loop(buf, tag, attrs, has_value_attr, None)
}

fn render_attrs_loop(
  buf: Vec(String),
  tag: String,
  attrs: List(Attr),
  has_value_attr: Bool,
  textarea_value: Option(String),
) -> Option(String) {
  case attrs {
    [] -> textarea_value
    [first, ..rest] -> {
      let next_ta = case first {
        Attribute("class", _) -> textarea_value
        Attribute(name, val) -> {
          case renderer.is_blocked_url_attr(name) && ffi.is_blocked_url(val) {
            True -> Nil
            False ->
              case val == "" && is_boolean_html_attr(name) {
                True -> {
                  ffi.vec_push(buf, " ")
                  ffi.vec_push(buf, name)
                }
                False -> {
                  ffi.vec_push(buf, " ")
                  ffi.vec_push(buf, name)
                  ffi.vec_push(buf, "=\"")
                  ffi.vec_push(buf, ffi_escape_html_attr(val))
                  ffi.vec_push(buf, "\"")
                }
              }
          }
          textarea_value
        }
        Property(name, prop_val) ->
          case name, prop_val {
            "value", StringProp(v) ->
              emit_value_prop(buf, tag, has_value_attr, v, textarea_value)
            "value", IntProp(n) ->
              emit_value_prop(
                buf,
                tag,
                has_value_attr,
                int.to_string(n),
                textarea_value,
              )
            "value", FloatProp(f) ->
              emit_value_prop(
                buf,
                tag,
                has_value_attr,
                float.to_string(f),
                textarea_value,
              )
            "checked", BoolProp(True) -> {
              ffi.vec_push(buf, " checked")
              textarea_value
            }
            "selected", BoolProp(True) -> {
              ffi.vec_push(buf, " selected")
              textarea_value
            }
            "open", BoolProp(True) -> {
              case tag == "details" || tag == "dialog" {
                True -> ffi.vec_push(buf, " open")
                False -> Nil
              }
              textarea_value
            }
            "open", ModalProp -> textarea_value
            _, _ -> textarea_value
          }
        RefKey(_) -> textarea_value
      }
      render_attrs_loop(buf, tag, rest, has_value_attr, next_ta)
    }
  }
}

fn render_styles(buf: Vec(String), styles: List(#(String, String))) -> Nil {
  case styles {
    [] -> Nil
    _ -> {
      ffi.vec_push(buf, " style=\"")
      render_styles_loop(buf, styles, True)
      ffi.vec_push(buf, "\"")
    }
  }
}

fn render_styles_loop(
  buf: Vec(String),
  styles: List(#(String, String)),
  first: Bool,
) -> Nil {
  case styles {
    [] -> Nil
    [#(name, val), ..rest] -> {
      case first {
        True -> Nil
        False -> ffi.vec_push(buf, ";")
      }
      ffi.vec_push(buf, name)
      ffi.vec_push(buf, ":")
      ffi.vec_push(buf, ffi_escape_html_attr(val))
      render_styles_loop(buf, rest, False)
    }
  }
}

fn resolve_effective_class(class_name: String, attrs: List(Attr)) -> String {
  list.fold(attrs, class_name, fn(acc, attr) {
    case attr {
      Attribute("class", v) -> v
      _ -> acc
    }
  })
}

fn emit_value_prop(
  buf: Vec(String),
  tag: String,
  has_value_attr: Bool,
  v: String,
  textarea_value: Option(String),
) -> Option(String) {
  case tag == "textarea" {
    True -> Some(v)
    False -> {
      case has_value_attr || tag == "select" {
        True -> Nil
        False -> {
          ffi.vec_push(buf, " value=\"")
          ffi.vec_push(buf, ffi_escape_html_attr(v))
          ffi.vec_push(buf, "\"")
        }
      }
      textarea_value
    }
  }
}

fn validate_reads(
  reads: List(ReadSpec(Erased)),
  shared_env: Dict(String, Erased),
) -> Result(Nil, String) {
  case reads {
    [] -> Ok(Nil)
    [spec, ..rest] ->
      case spec.optional || dict.has_key(shared_env, spec.key_id) {
        True -> validate_reads(rest, shared_env)
        False ->
          Error("Missing required shared state owner for key: " <> spec.key_id)
      }
  }
}

fn extend_shared(
  shared_env: Dict(String, Erased),
  shares: List(component.ShareSpec(Erased, Erased, Erased)),
  model: Erased,
  props: Erased,
) -> Result(Dict(String, Erased), String) {
  case shares {
    [] -> Ok(shared_env)
    [spec, ..rest] ->
      case ffi.try_call(fn() { spec.compute(model, props) }) {
        Error(err) -> Error(err)
        Ok(val) ->
          extend_shared(
            dict.insert(shared_env, spec.key_id, val),
            rest,
            model,
            props,
          )
      }
  }
}

fn encode_state_if_present(
  st: RenderState,
  path: String,
  restore: Bool,
  codec_opt: Option(component.StateCodec(Erased)),
  model: Erased,
) -> Nil {
  case restore, codec_opt {
    True, Some(codec) ->
      case ffi.try_call(fn() { codec.encode(model) }) {
        Ok(Ok(encoded)) -> {
          ffi.map_set(st.states, path, encoded)
          ffi.vec_push(st.state_keys, path)
        }
        _ -> Nil
      }
    _, _ -> Nil
  }
}

fn rollback_state(
  st: RenderState,
  target_buf_len: Int,
  target_state_len: Int,
  target_deferred_len: Int,
) -> Nil {
  rollback_buf(st.buf, target_buf_len)
  rollback_buf(st.deferred, target_deferred_len)
  rollback_state_keys(st.states, st.state_keys, target_state_len)
}

fn rollback_state_keys(
  states: MutMap(String, Erased),
  keys: Vec(String),
  target_len: Int,
) -> Nil {
  case ffi.vec_length(keys) > target_len {
    True -> {
      case ffi.vec_pop(keys) {
        Some(k) -> {
          let _ = ffi.map_delete(states, k)
          Nil
        }
        None -> Nil
      }
      rollback_state_keys(states, keys, target_len)
    }
    False -> Nil
  }
}

fn rollback_buf(buf: Vec(a), target_len: Int) -> Nil {
  case ffi.vec_length(buf) > target_len {
    True -> {
      let _ = ffi.vec_pop(buf)
      rollback_buf(buf, target_len)
    }
    False -> Nil
  }
}

fn is_boolean_html_attr(name: String) -> Bool {
  case name {
    "disabled"
    | "hidden"
    | "checked"
    | "selected"
    | "readonly"
    | "required"
    | "multiple"
    | "autofocus"
    | "open"
    | "novalidate"
    | "controls"
    | "autoplay"
    | "loop"
    | "muted"
    | "playsinline"
    | "defer"
    | "async"
    | "ismap"
    | "reversed"
    | "inert"
    | "allowfullscreen"
    | "nomodule"
    | "default" -> True
    _ -> False
  }
}
