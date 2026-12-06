import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/codec.{type Codec, type CodecDiagnostic, CodecDiagnostic, Encode}
import lui/component.{
  type Component, type HeadlessComponent, type LazyComponent, type ReadSpec,
  type ShareSpec, LazyFailed, LazyIdle, LazyLoaded, LazyLoading,
}
import lui/feature.{type FeatureKey}
import lui/head.{
  type HeadEntry, type HeadNode, type ResolvedHead, HeadNode, Ltr, Rtl,
}
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
import lui/internal/path_ns
import lui/internal/policy
import lui/view.{
  type Attr, type Node, Attribute, BoolProp, FloatProp, IntProp, ModalProp,
  Property, RefKey, StringProp, child_feature, child_normal, child_provided_sync,
  node_child, node_element, node_empty, node_fragment, node_headless,
  node_keep_alive, node_lazy, node_text,
}

const render_ok: Result(Nil, String) = Ok(Nil)

/// Opaque configuration options for server-side HTML rendering.
pub opaque type ServerOptions {
  ServerOptions(
    root_key: String,
    features: List(#(String, Erased)),
    is_static: Bool,
    on_codec_diagnostic: Option(fn(CodecDiagnostic) -> Nil),
  )
}

/// Result of `render_to_html`, carrying the clean HTML markup, serialized SSR
/// state JSON for client hydration, and folded document `ResolvedHead`.
pub type SsrResult {
  SsrResult(html: String, state_json: String, head: ResolvedHead)
}

/// Rendered HTML shell fragments for a `ResolvedHead` (`<head>` child tags plus
/// `<html>` and `<body>` attribute strings).
pub type HeadMarkup {
  HeadMarkup(head_html: String, html_attrs: String, body_attrs: String)
}

@external(javascript, "../../lui_ffi.mjs", "encode_ssr_state")
fn ffi_encode_ssr_state(
  root_key: String,
  is_static: Bool,
  states: MutMap(String, Json),
  deferred: Vec(String),
) -> String

/// Default `ServerOptions` for standard SSR rendering.
pub fn default_options() -> ServerOptions {
  ServerOptions(
    root_key: "",
    features: [],
    is_static: False,
    on_codec_diagnostic: None,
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

/// Provide a typed feature component implementation into `ServerOptions`.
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

/// Attach a privacy-safe diagnostic callback invoked if a component's `Codec`
/// fails to encode SSR state (the failing entry is omitted without aborting SSR).
pub fn with_codec_diagnostic(
  opts: ServerOptions,
  on_diagnostic: fn(CodecDiagnostic) -> Nil,
) -> ServerOptions {
  ServerOptions(..opts, on_codec_diagnostic: Some(on_diagnostic))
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
  let journal = new_journal()
  let st =
    RenderState(
      journal: journal,
      features: dict.from_list(opts.features),
      diagnostic_ordinal: ffi.new_ref(0),
      on_codec_diagnostic: opts.on_codec_diagnostic,
    )

  let erased_comp: Component(Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(comp)
  let erased_props: Erased = ffi.unsafe_coerce(props)
  let logic = component.logic_data(component.component_logic(erased_comp))
  let root_path = path_ns.child_segment(logic.name, opts.root_key)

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

  SsrResult(
    html: finish_html(journal),
    state_json: finish_state(journal, opts.root_key, opts.is_static),
    head: resolved_head,
  )
}

/// Serialize a `ResolvedHead` into a `HeadMarkup` record (`head_html`,
/// `html_attrs`, and `body_attrs`) suitable for embedding in an HTML shell.
pub fn render_head_markup(resolved: ResolvedHead) -> HeadMarkup {
  let head_buf = ffi.vec_new()

  case resolved.title {
    Some(t) -> {
      ffi.vec_push(head_buf, "<title>")
      ffi.vec_push(head_buf, policy.escape_text(t))
      ffi.vec_push(head_buf, "</title>")
    }
    None -> Nil
  }

  list.each(resolved.metas, fn(m) {
    ffi.vec_push(head_buf, "<meta")
    case m.name {
      Some(n) -> {
        ffi.vec_push(head_buf, " name=\"")
        ffi.vec_push(head_buf, policy.escape_attr(n))
        ffi.vec_push(head_buf, "\"")
      }
      None -> Nil
    }
    case m.property {
      Some(p) -> {
        ffi.vec_push(head_buf, " property=\"")
        ffi.vec_push(head_buf, policy.escape_attr(p))
        ffi.vec_push(head_buf, "\"")
      }
      None -> Nil
    }
    ffi.vec_push(head_buf, " content=\"")
    ffi.vec_push(head_buf, policy.escape_attr(m.content))
    ffi.vec_push(head_buf, "\" data-eui=\"")
    ffi.vec_push(head_buf, policy.escape_attr(m.identity))
    ffi.vec_push(head_buf, "\">")
  })

  list.each(resolved.links, fn(l) {
    case policy.blocked_url_attr(Html, "href", l.href) {
      True -> Nil
      False -> {
        ffi.vec_push(head_buf, "<link rel=\"")
        ffi.vec_push(head_buf, policy.escape_attr(l.rel))
        ffi.vec_push(head_buf, "\" href=\"")
        ffi.vec_push(head_buf, policy.escape_attr(l.href))
        ffi.vec_push(head_buf, "\"")
        list.each(l.attrs, fn(pair) {
          let #(k, v) = pair
          case policy.allow_head_link_attr(k, v) {
            False -> Nil
            True -> {
              ffi.vec_push(head_buf, " ")
              ffi.vec_push(head_buf, k)
              ffi.vec_push(head_buf, "=\"")
              ffi.vec_push(head_buf, policy.escape_attr(v))
              ffi.vec_push(head_buf, "\"")
            }
          }
        })
        ffi.vec_push(head_buf, " data-eui=\"")
        ffi.vec_push(head_buf, policy.escape_attr(l.identity))
        ffi.vec_push(head_buf, "\">")
      }
    }
  })

  list.each(resolved.json_lds, fn(j) {
    ffi.vec_push(head_buf, "<script type=\"application/ld+json\" data-eui=\"")
    ffi.vec_push(head_buf, policy.escape_attr(j.identity))
    ffi.vec_push(head_buf, "\">")
    ffi.vec_push(head_buf, policy.escape_script_json(j.json))
    ffi.vec_push(head_buf, "</script>")
  })

  let html_parts = ffi.vec_new()
  case resolved.lang {
    Some(lang) ->
      ffi.vec_push(html_parts, "lang=\"" <> policy.escape_attr(lang) <> "\"")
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
        "class=\"" <> policy.escape_attr(string.join(cls, " ")) <> "\"",
      )
  }
  list.each(resolved.html_data, fn(pair) {
    let #(k, v) = pair
    case policy.allow_head_data_attr(k) {
      True ->
        ffi.vec_push(html_parts, k <> "=\"" <> policy.escape_attr(v) <> "\"")
      False -> Nil
    }
  })

  let body_parts = ffi.vec_new()
  case resolved.body_classes {
    [] -> Nil
    cls ->
      ffi.vec_push(
        body_parts,
        "class=\"" <> policy.escape_attr(string.join(cls, " ")) <> "\"",
      )
  }
  list.each(resolved.body_data, fn(pair) {
    let #(k, v) = pair
    case policy.allow_head_data_attr(k) {
      True ->
        ffi.vec_push(body_parts, k <> "=\"" <> policy.escape_attr(v) <> "\"")
      False -> Nil
    }
  })

  HeadMarkup(
    head_html: ffi.vec_join(head_buf, ""),
    html_attrs: ffi.vec_join(html_parts, " "),
    body_attrs: ffi.vec_join(body_parts, " "),
  )
}

// =============================================================================
// Private SubtreeJournal (Candidate #7 — Single Atomic 4-Stream Rollback Owner)
// =============================================================================

type SubtreeJournal {
  SubtreeJournal(
    buf: Vec(String),
    states: MutMap(String, Json),
    state_log: Vec(#(String, Option(Json))),
    deferred: Vec(String),
    head_stack: Vec(HeadNode),
  )
}

type JournalCheckpoint {
  JournalCheckpoint(
    buf_len: Int,
    state_len: Int,
    deferred_len: Int,
    head_len: Int,
  )
}

fn new_journal() -> SubtreeJournal {
  SubtreeJournal(
    buf: ffi.vec_new(),
    states: ffi.map_new(),
    state_log: ffi.vec_new(),
    deferred: ffi.vec_new(),
    head_stack: ffi.vec_new(),
  )
}

fn checkpoint(j: SubtreeJournal) -> JournalCheckpoint {
  JournalCheckpoint(
    buf_len: ffi.vec_length(j.buf),
    state_len: ffi.vec_length(j.state_log),
    deferred_len: ffi.vec_length(j.deferred),
    head_len: ffi.vec_length(j.head_stack),
  )
}

fn rollback(j: SubtreeJournal, cp: JournalCheckpoint) -> Nil {
  ffi.vec_truncate(j.buf, cp.buf_len)
  ffi.vec_truncate(j.deferred, cp.deferred_len)
  ffi.vec_truncate(j.head_stack, cp.head_len)
  let cur_len = ffi.vec_length(j.state_log)
  case cur_len > cp.state_len {
    True -> {
      unwind_state_log(j.states, j.state_log, cur_len - 1, cp.state_len)
      ffi.vec_truncate(j.state_log, cp.state_len)
    }
    False -> Nil
  }
}

fn unwind_state_log(
  states: MutMap(String, Json),
  log: Vec(#(String, Option(Json))),
  idx: Int,
  target_len: Int,
) -> Nil {
  case idx < target_len {
    True -> Nil
    False -> {
      let #(k, prev) = ffi.vec_get(log, idx)
      case prev {
        Some(old_val) -> ffi.map_set(states, k, old_val)
        None -> {
          let _ = ffi.map_delete(states, k)
          Nil
        }
      }
      unwind_state_log(states, log, idx - 1, target_len)
    }
  }
}

fn write_html(j: SubtreeJournal, chunk: String) -> Nil {
  ffi.vec_push(j.buf, chunk)
}

fn record_state(j: SubtreeJournal, path: String, value: Json) -> Nil {
  let prev = ffi.map_get(j.states, path)
  ffi.vec_push(j.state_log, #(path, prev))
  ffi.map_set(j.states, path, value)
}

fn push_deferred(j: SubtreeJournal, path: String) -> Nil {
  ffi.vec_push(j.deferred, path)
}

fn push_head(j: SubtreeJournal, node: HeadNode) -> Nil {
  ffi.vec_push(j.head_stack, node)
}

fn take_heads_since(
  j: SubtreeJournal,
  cp: JournalCheckpoint,
  path: String,
  entries: List(HeadEntry),
  reducer: Option(fn(ResolvedHead) -> ResolvedHead),
) -> Option(HeadNode) {
  let end_len = ffi.vec_length(j.head_stack)
  case entries == [] && option.is_none(reducer) && end_len == cp.head_len {
    True -> None
    False -> {
      let children = slice_vec_to_list(j.head_stack, cp.head_len, end_len)
      ffi.vec_truncate(j.head_stack, cp.head_len)
      Some(HeadNode(
        path: path,
        entries: entries,
        reducer: reducer,
        children: children,
      ))
    }
  }
}

fn finish_html(j: SubtreeJournal) -> String {
  ffi.vec_join(j.buf, "")
}

fn finish_state(
  j: SubtreeJournal,
  root_key: String,
  is_static: Bool,
) -> String {
  ffi_encode_ssr_state(root_key, is_static, j.states, j.deferred)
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

// =============================================================================
// Internal SSR Evaluator & Fast Vec(String) Serializer
// =============================================================================

type SlotBinding {
  SlotBinding(node: Node(Erased), provider_slots: Dict(String, SlotBinding))
}

type RenderState {
  RenderState(
    journal: SubtreeJournal,
    features: Dict(String, Erased),
    diagnostic_ordinal: Ref(Int),
    on_codec_diagnostic: Option(fn(CodecDiagnostic) -> Nil),
  )
}

fn always_false_cmd(_a: a, _b: b) -> Bool {
  False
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
  let cp = checkpoint(st.journal)
  let logic = component.component_logic_data(comp)

  let res = case validate_reads(logic.reads, shared_env) {
    Error(err) -> Error(err)
    Ok(Nil) ->
      case ffi.try_call1(logic.init, props) {
        Error(err) -> Error(err)
        Ok(init_step) -> {
          let model = init_step.model
          encode_state_if_present(
            st,
            path,
            logic.restore,
            logic.state_codec,
            model,
          )

          case extend_shared(shared_env, logic.shares, model, props) {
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
                  always_false_cmd,
                )

              let head_entries_res = case logic.head {
                None -> Ok([])
                Some(h) -> ffi.try_call2(h, model, props)
              }
              case head_entries_res {
                Error(err) -> Error(err)
                Ok(head_entries) -> {
                  let head_reducer = case logic.head_reducer {
                    None -> None
                    Some(r) -> Some(fn(resolved) { r(model, props, resolved) })
                  }

                  case
                    ffi.try_call3(
                      component.component_view_fn(comp),
                      ctx,
                      model,
                      props,
                    )
                  {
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
                          Ok(take_heads_since(
                            st.journal,
                            cp,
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
      rollback(st.journal, cp)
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
        component.component_on_error(comp),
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
    parent_path
    <> "/"
    <> path_ns.child_segment(view.headless_name(spec), view.headless_key(spec))
  let cp = checkpoint(st.journal)
  let hcomp: HeadlessComponent(Erased, Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(view.headless_component(spec))
  let logic = component.headless_logic_data(hcomp)
  let props = view.headless_props(spec)
  let render_fn = view.headless_render(spec)

  let res = case validate_reads(logic.reads, shared_env) {
    Error(err) -> Error(err)
    Ok(Nil) ->
      case ffi.try_call1(logic.init, props) {
        Error(err) -> Error(err)
        Ok(init_step) -> {
          let model = init_step.model
          encode_state_if_present(
            st,
            child_path,
            logic.restore,
            logic.state_codec,
            model,
          )

          case extend_shared(shared_env, logic.shares, model, props) {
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
                  always_false_cmd,
                )

              let head_entries_res = case logic.head {
                None -> Ok([])
                Some(h) -> ffi.try_call2(h, model, props)
              }
              case head_entries_res {
                Error(err) -> Error(err)
                Ok(head_entries) -> {
                  let head_reducer = case logic.head_reducer {
                    None -> None
                    Some(r) -> Some(fn(resolved) { r(model, props, resolved) })
                  }

                  case
                    ffi.try_call3(
                      component.headless_parts_fn(hcomp),
                      part_ctx,
                      model,
                      props,
                    )
                  {
                    Error(err) -> Error(err)
                    Ok(parts) ->
                      case ffi.try_call1(render_fn, parts) {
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
                                take_heads_since(
                                  st.journal,
                                  cp,
                                  child_path,
                                  head_entries,
                                  head_reducer,
                                )
                              {
                                Some(hn) -> push_head(st.journal, hn)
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
      rollback(st.journal, cp)
      case view.headless_fallback(spec) {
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
      let cp = checkpoint(st.journal)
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
      Ok(take_heads_since(st.journal, cp, path, [], None))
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
  let cp = checkpoint(st.journal)
  case ffi.try_call(build) {
    Error(_) -> render_ok
    Ok(node) ->
      case render_node(st, node, path, depth, ns, shared_env, slots) {
        Ok(_) -> render_ok
        Error(_) -> {
          rollback(st.journal, cp)
          render_ok
        }
      }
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
  case view.node_tag(node) {
    t if t == node_element -> {
      let tag = view.element_tag(node)
      let el_ns = path_ns.resolve_element_namespace(ns, tag)
      case attribute.valid_tag_name(el_ns, tag) {
        False -> Error("Invalid tag name: " <> tag)
        True -> {
          let class_name = view.element_class(node)
          let attrs = view.element_attrs(node)
          let styles = view.element_styles(node)
          let kids = view.element_children(node)

          write_html(st.journal, "<")
          write_html(st.journal, tag)

          let effective_class =
            resolve_effective_class(el_ns, class_name, attrs)
          case effective_class {
            "" -> Nil
            _ -> {
              write_html(st.journal, " class=\"")
              write_html(st.journal, policy.escape_attr(effective_class))
              write_html(st.journal, "\"")
            }
          }

          let textarea_value = render_attrs(st.journal, el_ns, tag, attrs)
          render_styles(st.journal, styles)
          write_html(st.journal, ">")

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
                    _ -> write_html(st.journal, policy.escape_text(val))
                  }
                  write_html(st.journal, "</textarea>")
                  render_ok
                }
                _, _, _ -> {
                  let child_ns = path_ns.child_namespace_for(el_ns, tag)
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
                      write_html(st.journal, "</")
                      write_html(st.journal, tag)
                      write_html(st.journal, ">")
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

    t if t == node_text -> {
      let content = view.text_content(node)
      case content {
        "" -> Nil
        _ -> write_html(st.journal, policy.escape_text(content))
      }
      render_ok
    }

    t if t == node_child -> {
      let spec = view.child_spec(node)
      let child_path =
        owner_path
        <> "/"
        <> path_ns.child_segment(view.child_name(spec), view.child_key(spec))
      let child_slots = case view.child_slots(spec) {
        [] -> dict.new()
        spec_slots ->
          list.fold(spec_slots, dict.new(), fn(acc, pair) {
            dict.insert(
              acc,
              pair.0,
              SlotBinding(node: pair.1, provider_slots: slots),
            )
          })
      }
      let child_props = view.child_props(spec)
      let child_fallback = view.child_fallback(spec)
      let child_loading = view.child_loading_fallback(spec)
      case view.child_kind_tag(spec) {
        ck if ck == child_normal || ck == child_provided_sync -> {
          let child_comp: Component(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(view.child_kind_payload(spec))
          case
            eval_component(
              st,
              child_comp,
              child_props,
              child_path,
              depth + 1,
              ns,
              shared_env,
              slots,
              child_slots,
              child_fallback,
            )
          {
            Ok(Some(hn)) -> {
              push_head(st.journal, hn)
              render_ok
            }
            Ok(None) -> render_ok
            Error(err) -> Error(err)
          }
        }

        ck if ck == child_feature -> {
          let feature_id = view.child_kind_feature_id(spec)
          case dict.get(st.features, feature_id) {
            Ok(raw_comp) -> {
              let feat_comp: Component(Erased, Erased, Erased, Erased) =
                ffi.unsafe_coerce(raw_comp)
              case
                eval_component(
                  st,
                  feat_comp,
                  child_props,
                  child_path,
                  depth + 1,
                  ns,
                  shared_env,
                  slots,
                  child_slots,
                  child_fallback,
                )
              {
                Ok(Some(hn)) -> {
                  push_head(st.journal, hn)
                  render_ok
                }
                Ok(None) -> render_ok
                Error(err) -> Error(err)
              }
            }
            Error(_) -> {
              push_deferred(st.journal, child_path)
              case child_loading {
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

        _ -> {
          let handle: LazyComponent(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(view.child_kind_payload(spec))
          case component.lazy_state(handle) {
            LazyLoaded(loaded_comp) ->
              case
                eval_component(
                  st,
                  loaded_comp,
                  child_props,
                  child_path,
                  depth + 1,
                  ns,
                  shared_env,
                  slots,
                  child_slots,
                  child_fallback,
                )
              {
                Ok(Some(hn)) -> {
                  push_head(st.journal, hn)
                  render_ok
                }
                Ok(None) -> render_ok
                Error(err) -> Error(err)
              }
            LazyFailed(err) ->
              case child_fallback {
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
              push_deferred(st.journal, child_path)
              case child_loading {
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
    }

    t if t == node_headless ->
      eval_headless(
        st,
        view.headless_spec(node),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    t if t == node_lazy ->
      case ffi.try_call(view.lazy_render(node)) {
        Ok(inner) ->
          render_node(st, inner, owner_path, depth, ns, shared_env, slots)
        Error(err) -> Error(err)
      }

    t if t == node_empty -> render_ok

    t if t == node_fragment ->
      render_children(
        st,
        view.normalize_children(view.fragment_nodes(node)),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    t if t == node_keep_alive ->
      render_node(
        st,
        view.kept_child(node),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    _ -> {
      let name = view.slot_name(node)
      case dict.get(slots, name) {
        Error(_) -> render_ok
        Ok(SlotBinding(slot_node, provider_slots)) -> {
          let slot_path = path_ns.slot_path_prefix(owner_path, name)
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
    Html -> ffi.ascii_lower(name) == "class"
    Svg -> name == "class"
  }
}

fn render_attrs(
  journal: SubtreeJournal,
  ns: Namespace,
  tag: String,
  attrs: List(Attr),
) -> Option(String) {
  let has_value_attr = case ns {
    Html ->
      list.any(attrs, fn(a) {
        case a {
          Attribute(name, _) -> ffi.ascii_lower(name) == "value"
          Property(_, _) | RefKey(_) -> False
        }
      })
    Svg -> False
  }
  render_attrs_loop(journal, ns, tag, attrs, has_value_attr, None)
}

fn render_attrs_loop(
  journal: SubtreeJournal,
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
            || policy.blocked_url_attr(ns, name, val)
          {
            True -> Nil
            False ->
              case
                ns == Html && val == "" && policy.is_html_boolean_attr(name)
              {
                True -> {
                  write_html(journal, " ")
                  write_html(journal, name)
                }
                False -> {
                  write_html(journal, " ")
                  write_html(journal, name)
                  write_html(journal, "=\"")
                  write_html(journal, policy.escape_attr(val))
                  write_html(journal, "\"")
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
                  emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    v,
                    textarea_value,
                  )
                "value", IntProp(n) ->
                  emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    int.to_string(n),
                    textarea_value,
                  )
                "value", FloatProp(f) ->
                  emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    float.to_string(f),
                    textarea_value,
                  )
                "checked", BoolProp(True) -> {
                  write_html(journal, " checked")
                  textarea_value
                }
                "selected", BoolProp(True) -> {
                  write_html(journal, " selected")
                  textarea_value
                }
                "open", BoolProp(True) -> {
                  case tag == "details" || tag == "dialog" {
                    True -> write_html(journal, " open")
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
      render_attrs_loop(journal, ns, tag, rest, has_value_attr, next_ta)
    }
  }
}

fn render_styles(
  journal: SubtreeJournal,
  styles: List(#(String, String)),
) -> Nil {
  render_styles_loop(journal, styles, False)
}

fn render_styles_loop(
  journal: SubtreeJournal,
  styles: List(#(String, String)),
  opened: Bool,
) -> Nil {
  case styles {
    [] ->
      case opened {
        True -> write_html(journal, "\"")
        False -> Nil
      }
    [#(name, val), ..rest] ->
      case attribute.valid_style_name(name) {
        False -> render_styles_loop(journal, rest, opened)
        True -> {
          case opened {
            False -> write_html(journal, " style=\"")
            True -> write_html(journal, ";")
          }
          write_html(journal, name)
          write_html(journal, ":")
          write_html(journal, policy.escape_attr(val))
          render_styles_loop(journal, rest, True)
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
  journal: SubtreeJournal,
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
          write_html(journal, " value=\"")
          write_html(journal, policy.escape_attr(v))
          write_html(journal, "\"")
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
    [spec, ..rest] -> {
      let key_id = component.read_spec_key_id(spec)
      case
        component.read_spec_optional(spec) || dict.has_key(shared_env, key_id)
      {
        True -> validate_reads(rest, shared_env)
        False ->
          Error("Missing required shared state owner for key: " <> key_id)
      }
    }
  }
}

fn extend_shared(
  shared_env: Dict(String, Erased),
  shares: List(ShareSpec(Erased, Erased, Erased)),
  model: Erased,
  props: Erased,
) -> Result(Dict(String, Erased), String) {
  case shares {
    [] -> Ok(shared_env)
    [spec, ..rest] -> {
      let compute = component.share_spec_compute(spec)
      case ffi.try_call(fn() { compute(model, props) }) {
        Error(err) -> Error(err)
        Ok(val) ->
          extend_shared(
            dict.insert(shared_env, component.share_spec_key_id(spec), val),
            rest,
            model,
            props,
          )
      }
    }
  }
}

fn encode_state_if_present(
  st: RenderState,
  path: String,
  restore: Bool,
  codec_opt: Option(Codec(Erased)),
  model: Erased,
) -> Nil {
  case restore, codec_opt {
    True, Some(state_codec) -> {
      let ord = ffi.get_ref(st.diagnostic_ordinal)
      ffi.set_ref(st.diagnostic_ordinal, ord + 1)
      case ffi.try_call2(codec.to_json, state_codec, model) {
        Ok(Ok(encoded)) -> record_state(st.journal, path, encoded)
        Ok(Error(raw_err)) ->
          emit_encode_diagnostic(
            st.on_codec_diagnostic,
            ord,
            sanitize_encode_message(raw_err),
          )
        Error(_) ->
          emit_encode_diagnostic(st.on_codec_diagnostic, ord, "encoder failed")
      }
    }
    _, _ -> Nil
  }
}

fn sanitize_encode_message(raw: String) -> String {
  case raw {
    "missing codec"
    | "expected safe integer"
    | "expected finite number"
    | "invalid JSON"
    | "wire shape mismatch"
    | "encoder failed" -> raw
    _ -> "encoder failed"
  }
}

fn emit_encode_diagnostic(
  on_diag: Option(fn(CodecDiagnostic) -> Nil),
  ordinal: Int,
  message: String,
) -> Nil {
  case on_diag {
    None -> Nil
    Some(cb) -> {
      let diag =
        CodecDiagnostic(
          target: "state[" <> int.to_string(ordinal) <> "]",
          phase: Encode,
          message: message,
        )
      let _ = ffi.try_call1(cb, diag)
      Nil
    }
  }
}
