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
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/ffi.{type Erased, type MutMap, type Vec}
import lui/internal/kernel
import lui/view.{
  type Attr, type Node, Attribute, BoolProp, Child, Element, Empty, FeatureChild,
  FloatProp, Fragment, Headless, IntProp, KeepAlive, Lazy, LazyChild, ModalProp,
  NormalChild, Property, ProvidedLazyFeature, ProvidedSyncFeature, RefKey,
  SlotOutlet, StringProp, Text,
}

const render_ok: Result(Nil, String) = Ok(Nil)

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

@external(javascript, "../../lui_ffi.mjs", "escape_html_text")
fn ffi_escape_html_text(s: String) -> String

@external(javascript, "../../lui_ffi.mjs", "escape_html_attr")
fn ffi_escape_html_attr(s: String) -> String

@external(javascript, "../../lui_ffi.mjs", "encode_ssr_state")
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
  let state_journal = ffi.vec_new()
  let deferred = ffi.vec_new()
  let head_stack = ffi.vec_new()
  let feature_map = dict.from_list(opts.features)
  let st =
    RenderState(
      buf: buf,
      states: states,
      state_journal: state_journal,
      deferred: deferred,
      head_stack: head_stack,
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
      Html,
      dict.new(),
      dict.new(),
      dict.new(),
      None,
    )
  {
    Ok(Some(head_tree)) ->
      case ffi.try_call(fn() { head.fold_head_tree(head_tree) }) {
        Ok(resolved) -> resolved
        Error(_) -> head.empty_resolved()
      }
    Ok(None) | Error(_) -> head.empty_resolved()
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
          let kl = string.lowercase(k)
          case
            !attribute.valid_attribute_name(Html, k)
            || kl == "rel"
            || kl == "href"
            || kl == "data-eui"
            || { attribute.url_attribute(Html, k) && ffi.is_blocked_url(v) }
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
    case attribute.valid_data_attribute(k) {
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
    case attribute.valid_data_attribute(k) {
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
    state_journal: Vec(#(String, Option(Erased))),
    deferred: Vec(String),
    head_stack: Vec(HeadNode),
    features: Dict(String, Erased),
  )
}

fn eval_component(
  st: RenderState,
  comp: Component(Erased, Erased, Erased, Erased),
  props: Erased,
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
) -> Result(Option(HeadNode), String) {
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_journal)
  let start_deferred_len = ffi.vec_length(st.deferred)
  let start_heads_len = ffi.vec_length(st.head_stack)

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
                    Ok(root_node) ->
                      case
                        render_node(
                          st,
                          root_node,
                          path,
                          depth,
                          ns,
                          next_shared,
                          incoming_slots,
                        )
                      {
                        Error(err) -> Error(err)
                        Ok(_) ->
                          Ok(build_pruned_head(
                            st.head_stack,
                            start_heads_len,
                            path,
                            head_entries,
                            head_reducer,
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

  case res {
    Ok(head_opt) -> Ok(head_opt)
    Error(err) -> {
      rollback_state(
        st,
        start_len,
        start_state_len,
        start_deferred_len,
        start_heads_len,
      )
      render_error_fallback(
        st,
        err,
        path,
        depth,
        ns,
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
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
) -> Result(Nil, String) {
  let child_path =
    parent_path <> "/" <> kernel.child_segment(spec.component_name, spec.key)
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_journal)
  let start_deferred_len = ffi.vec_length(st.deferred)
  let start_heads_len = ffi.vec_length(st.head_stack)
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
                        Ok(rendered_node) ->
                          case
                            render_node(
                              st,
                              rendered_node,
                              child_path,
                              depth + 1,
                              ns,
                              next_shared,
                              parent_slots,
                            )
                          {
                            Error(err) -> Error(err)
                            Ok(_) -> {
                              case
                                build_pruned_head(
                                  st.head_stack,
                                  start_heads_len,
                                  child_path,
                                  head_entries,
                                  head_reducer,
                                )
                              {
                                Some(hn) -> ffi.vec_push(st.head_stack, hn)
                                None -> Nil
                              }
                              render_ok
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
    Ok(_) -> render_ok
    Error(err) -> {
      rollback_state(
        st,
        start_len,
        start_state_len,
        start_deferred_len,
        start_heads_len,
      )
      case spec.fallback {
        Some(fb) ->
          render_fallback_node_safe(
            st,
            fn() { fb(err) },
            child_path,
            depth,
            ns,
            shared_env,
            parent_slots,
          )
        None -> render_ok
      }
    }
  }
}

fn render_error_fallback(
  st: RenderState,
  err: String,
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
  comp_on_error: Option(fn(String) -> Node(Erased)),
) -> Result(Option(HeadNode), String) {
  let chosen = case parent_fallback {
    Some(fb) -> Some(#(fb, parent_slots))
    None ->
      case comp_on_error {
        Some(fb) -> Some(#(fb, incoming_slots))
        None -> None
      }
  }
  case chosen {
    None -> Ok(None)
    Some(#(fb, chosen_slots)) -> {
      let start_heads_len = ffi.vec_length(st.head_stack)
      let _ =
        render_fallback_node_safe(
          st,
          fn() { fb(err) },
          path,
          depth,
          ns,
          shared_env,
          chosen_slots,
        )
      Ok(build_pruned_head(st.head_stack, start_heads_len, path, [], None))
    }
  }
}

fn render_fallback_node_safe(
  st: RenderState,
  build: fn() -> Node(Erased),
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
) -> Result(Nil, String) {
  let start_len = ffi.vec_length(st.buf)
  let start_state_len = ffi.vec_length(st.state_journal)
  let start_deferred_len = ffi.vec_length(st.deferred)
  let start_heads_len = ffi.vec_length(st.head_stack)
  case ffi.try_call(build) {
    Error(_) -> render_ok
    Ok(node) ->
      case render_node(st, node, path, depth, ns, shared_env, slots) {
        Ok(_) -> render_ok
        Error(_) -> {
          rollback_state(
            st,
            start_len,
            start_state_len,
            start_deferred_len,
            start_heads_len,
          )
          render_ok
        }
      }
  }
}

fn build_pruned_head(
  head_stack: Vec(HeadNode),
  start_heads_len: Int,
  path: String,
  entries: List(head.HeadEntry),
  reducer: Option(fn(ResolvedHead) -> ResolvedHead),
) -> Option(HeadNode) {
  let end_heads_len = ffi.vec_length(head_stack)
  case
    entries == [] && option.is_none(reducer) && end_heads_len == start_heads_len
  {
    True -> None
    False -> {
      let children =
        slice_vec_to_list(head_stack, start_heads_len, end_heads_len)
      ffi.vec_truncate(head_stack, start_heads_len)
      Some(HeadNode(
        path: path,
        entries: entries,
        reducer: reducer,
        children: children,
      ))
    }
  }
}

fn slice_vec_to_list(vec: Vec(a), start: Int, end: Int) -> List(a) {
  slice_vec_to_list_loop(vec, end - 1, start, [])
}

fn slice_vec_to_list_loop(
  vec: Vec(a),
  idx: Int,
  start: Int,
  acc: List(a),
) -> List(a) {
  case idx < start {
    True -> acc
    False ->
      slice_vec_to_list_loop(vec, idx - 1, start, [ffi.vec_get(vec, idx), ..acc])
  }
}

fn render_node(
  st: RenderState,
  node: Node(Erased),
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
) -> Result(Nil, String) {
  case node {
    Empty -> render_ok

    Text(content) -> {
      case content {
        "" -> Nil
        _ -> ffi.vec_push(st.buf, ffi_escape_html_text(content))
      }
      render_ok
    }

    Fragment(kids) ->
      render_children(
        st,
        view.normalize_children(kids),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    Lazy(_key, _a1, _a2, _a3, _arity, render_fn) ->
      case ffi.try_call(render_fn) {
        Ok(inner) ->
          render_node(st, inner, owner_path, depth, ns, shared_env, slots)
        Error(err) -> Error(err)
      }

    KeepAlive(_key, _policy, child) ->
      render_node(st, child, owner_path, depth, ns, shared_env, slots)

    SlotOutlet(name) ->
      case dict.get(slots, name) {
        Error(_) -> render_ok
        Ok(SlotBinding(slot_node, provider_slots)) -> {
          let slot_path = kernel.slot_path_prefix(owner_path, name)
          render_node(
            st,
            slot_node,
            slot_path,
            depth,
            ns,
            shared_env,
            provider_slots,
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
        NormalChild(raw_comp) | ProvidedSyncFeature(_, raw_comp) -> {
          let child_comp: Component(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(raw_comp)
          case
            eval_component(
              st,
              child_comp,
              spec.props,
              child_path,
              depth + 1,
              ns,
              shared_env,
              slots,
              child_slots,
              spec.fallback,
            )
          {
            Ok(Some(hn)) -> {
              ffi.vec_push(st.head_stack, hn)
              render_ok
            }
            Ok(None) -> render_ok
            Error(err) -> Error(err)
          }
        }

        LazyChild(raw_handle) | ProvidedLazyFeature(_, raw_handle) -> {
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
                  ns,
                  shared_env,
                  slots,
                  child_slots,
                  spec.fallback,
                )
              {
                Ok(Some(hn)) -> {
                  ffi.vec_push(st.head_stack, hn)
                  render_ok
                }
                Ok(None) -> render_ok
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
                    ns,
                    shared_env,
                    slots,
                  )
                None -> render_ok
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
                    ns,
                    shared_env,
                    child_slots,
                  )
                None -> render_ok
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
                  ns,
                  shared_env,
                  slots,
                  child_slots,
                  spec.fallback,
                )
              {
                Ok(Some(hn)) -> {
                  ffi.vec_push(st.head_stack, hn)
                  render_ok
                }
                Ok(None) -> render_ok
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
                    ns,
                    shared_env,
                    child_slots,
                  )
                None -> render_ok
              }
            }
          }
      }
    }

    Headless(spec) ->
      eval_headless(st, spec, owner_path, depth, ns, shared_env, slots)

    Element(tag, _key, class_name, attrs, styles, _events, _mounts, kids) -> {
      let el_ns = kernel.resolve_element_namespace(ns, tag)
      case attribute.valid_tag_name(el_ns, tag) {
        False -> Error("Invalid tag name: " <> tag)
        True -> {
          ffi.vec_push(st.buf, "<")
          ffi.vec_push(st.buf, tag)

          let effective_class =
            resolve_effective_class(el_ns, class_name, attrs)
          case effective_class {
            "" -> Nil
            _ -> {
              ffi.vec_push(st.buf, " class=\"")
              ffi.vec_push(st.buf, ffi_escape_html_attr(effective_class))
              ffi.vec_push(st.buf, "\"")
            }
          }

          let textarea_value = render_attrs(st.buf, el_ns, tag, attrs)
          render_styles(st.buf, styles)
          ffi.vec_push(st.buf, ">")

          case el_ns == Html && view.is_void_tag(tag) {
            True -> render_ok
            False -> {
              let normalized = view.normalize_children(kids)
              case
                el_ns == Html && tag == "textarea",
                normalized,
                textarea_value
              {
                True, [], Some(val) -> {
                  case val {
                    "" -> Nil
                    _ -> ffi.vec_push(st.buf, ffi_escape_html_text(val))
                  }
                  ffi.vec_push(st.buf, "</textarea>")
                  render_ok
                }
                _, _, _ -> {
                  let child_ns = kernel.child_namespace_for(el_ns, tag)
                  case
                    render_children(
                      st,
                      normalized,
                      owner_path,
                      depth,
                      child_ns,
                      shared_env,
                      slots,
                    )
                  {
                    Error(err) -> Error(err)
                    Ok(_) -> {
                      ffi.vec_push(st.buf, "</")
                      ffi.vec_push(st.buf, tag)
                      ffi.vec_push(st.buf, ">")
                      render_ok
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

fn render_children(
  st: RenderState,
  nodes: List(Node(Erased)),
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
) -> Result(Nil, String) {
  case nodes {
    [] -> render_ok
    [first, ..rest] ->
      case render_node(st, first, owner_path, depth, ns, shared_env, slots) {
        Error(err) -> Error(err)
        Ok(_) ->
          render_children(st, rest, owner_path, depth, ns, shared_env, slots)
      }
  }
}

fn is_class_attr(ns: Namespace, name: String) -> Bool {
  case ns {
    Html -> string.lowercase(name) == "class"
    Svg -> name == "class"
  }
}

fn render_attrs(
  buf: Vec(String),
  ns: Namespace,
  tag: String,
  attrs: List(Attr),
) -> Option(String) {
  let has_value_attr = case ns {
    Html ->
      list.any(attrs, fn(a) {
        case a {
          Attribute(name, _) -> string.lowercase(name) == "value"
          Property(_, _) | RefKey(_) -> False
        }
      })
    Svg -> False
  }
  render_attrs_loop(buf, ns, tag, attrs, has_value_attr, None)
}

fn render_attrs_loop(
  buf: Vec(String),
  ns: Namespace,
  tag: String,
  attrs: List(Attr),
  has_value_attr: Bool,
  textarea_value: Option(String),
) -> Option(String) {
  case attrs {
    [] -> textarea_value
    [first, ..rest] -> {
      let next_ta = case first {
        Attribute(name, val) -> {
          case
            is_class_attr(ns, name)
            || !attribute.valid_attribute_name(ns, name)
            || { attribute.url_attribute(ns, name) && ffi.is_blocked_url(val) }
          {
            True -> Nil
            False ->
              case
                ns == Html
                && val == ""
                && is_boolean_html_attr(string.lowercase(name))
              {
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
          case ns {
            Svg -> textarea_value
            Html ->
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
          }
        RefKey(_) -> textarea_value
      }
      render_attrs_loop(buf, ns, tag, rest, has_value_attr, next_ta)
    }
  }
}

fn render_styles(buf: Vec(String), styles: List(#(String, String))) -> Nil {
  render_styles_loop(buf, styles, False)
}

fn render_styles_loop(
  buf: Vec(String),
  styles: List(#(String, String)),
  opened: Bool,
) -> Nil {
  case styles {
    [] ->
      case opened {
        True -> ffi.vec_push(buf, "\"")
        False -> Nil
      }
    [#(name, val), ..rest] ->
      case attribute.valid_style_name(name) {
        False -> render_styles_loop(buf, rest, opened)
        True -> {
          case opened {
            False -> ffi.vec_push(buf, " style=\"")
            True -> ffi.vec_push(buf, ";")
          }
          ffi.vec_push(buf, name)
          ffi.vec_push(buf, ":")
          ffi.vec_push(buf, ffi_escape_html_attr(val))
          render_styles_loop(buf, rest, True)
        }
      }
  }
}

fn resolve_effective_class(
  ns: Namespace,
  class_name: String,
  attrs: List(Attr),
) -> String {
  list.fold(attrs, class_name, fn(acc, attr) {
    case attr {
      Attribute(name, v) ->
        case is_class_attr(ns, name) {
          True -> v
          False -> acc
        }
      Property(_, _) | RefKey(_) -> acc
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
    [] -> render_ok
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
          let prev = ffi.map_get(st.states, path)
          ffi.vec_push(st.state_journal, #(path, prev))
          ffi.map_set(st.states, path, encoded)
        }
        Ok(Error(_)) | Error(_) -> Nil
      }
    _, _ -> Nil
  }
}

fn rollback_state(
  st: RenderState,
  target_buf_len: Int,
  target_state_len: Int,
  target_deferred_len: Int,
  target_heads_len: Int,
) -> Nil {
  ffi.vec_truncate(st.buf, target_buf_len)
  ffi.vec_truncate(st.deferred, target_deferred_len)
  ffi.vec_truncate(st.head_stack, target_heads_len)
  rollback_state_journal(st.states, st.state_journal, target_state_len)
}

fn rollback_state_journal(
  states: MutMap(String, Erased),
  journal: Vec(#(String, Option(Erased))),
  target_len: Int,
) -> Nil {
  let cur_len = ffi.vec_length(journal)
  case cur_len > target_len {
    True -> {
      unwind_state_journal(states, journal, cur_len - 1, target_len)
      ffi.vec_truncate(journal, target_len)
    }
    False -> Nil
  }
}

fn unwind_state_journal(
  states: MutMap(String, Erased),
  journal: Vec(#(String, Option(Erased))),
  idx: Int,
  target_len: Int,
) -> Nil {
  case idx < target_len {
    True -> Nil
    False -> {
      let #(k, prev) = ffi.vec_get(journal, idx)
      case prev {
        Some(old_val) -> ffi.map_set(states, k, old_val)
        None -> {
          let _ = ffi.map_delete(states, k)
          Nil
        }
      }
      unwind_state_journal(states, journal, idx - 1, target_len)
    }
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
