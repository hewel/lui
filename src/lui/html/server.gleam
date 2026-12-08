import gleam/dict.{type Dict}
@target(javascript)
import gleam/float
import gleam/int
@target(javascript)
import gleam/json.{type Json}
@target(erlang)
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
@target(erlang)
import gleam/string_tree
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
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type Ref, type Vec}
@target(erlang)
import lui/internal/ffi.{type Erased}
import lui/internal/path_ns
import lui/internal/policy
import lui/view.{
  type Attr, type Node, Attribute, BoolProp, ChildKindNode, ElementKind,
  EmptyKind, FeatureChildKind, FloatProp, FragmentKind, HeadlessKind, IntProp,
  KeepAliveKind, LazyChildKind, LazyKind, ModalProp, NormalChildKind, Property,
  ProvidedLazyKind, ProvidedSyncKind, RefKey, SlotKind, StringProp, TextKind,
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

@target(javascript)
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

@target(javascript)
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

@target(erlang)
pub fn render_to_html_with(
  comp: Component(props, model, msg, event),
  props: props,
  opts: ServerOptions,
) -> SsrResult {
  let env =
    ErlRenderEnv(
      features: dict.from_list(opts.features),
      on_codec_diagnostic: opts.on_codec_diagnostic,
    )
  let erased_comp: Component(Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(comp)
  let erased_props: Erased = ffi.unsafe_coerce(props)
  let logic = component.logic_data(component.component_logic(erased_comp))
  let root_path = path_ns.child_segment(logic.name, opts.root_key)
  let initial_journal = erl_new_journal()

  let #(final_journal, resolved_head) = case
    erl_eval_component(
      env,
      initial_journal,
      0,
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
    ErlOk(Some(head_tree), journal, _ord) -> {
      let resolved = case
        ffi.try_call(fn() { head.fold_head_tree(head_tree) })
      {
        Ok(r) -> r
        Error(_) -> head.empty_resolved()
      }
      #(journal, resolved)
    }
    ErlOk(None, journal, _ord) -> #(journal, head.empty_resolved())
    ErlErr(_, _ord) -> #(initial_journal, head.empty_resolved())
  }

  SsrResult(
    html: erl_finish_html(final_journal),
    state_json: erl_finish_state(final_journal, opts.root_key, opts.is_static),
    head: resolved_head,
  )
}

@target(javascript)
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

@target(erlang)
pub fn render_head_markup(resolved: ResolvedHead) -> HeadMarkup {
  let head_chunks = []
  let head_chunks = case resolved.title {
    Some(t) -> ["</title>", policy.escape_text(t), "<title>", ..head_chunks]
    None -> head_chunks
  }
  let head_chunks =
    list.fold(resolved.metas, head_chunks, fn(acc, m) {
      let acc = ["<meta", ..acc]
      let acc = case m.name {
        Some(n) -> ["\"", policy.escape_attr(n), " name=\"", ..acc]
        None -> acc
      }
      let acc = case m.property {
        Some(p) -> ["\"", policy.escape_attr(p), " property=\"", ..acc]
        None -> acc
      }
      [
        "\">",
        policy.escape_attr(m.identity),
        "\" data-eui=\"",
        policy.escape_attr(m.content),
        " content=\"",
        ..acc
      ]
    })
  let head_chunks =
    list.fold(resolved.links, head_chunks, fn(acc, l) {
      case policy.blocked_url_attr(Html, "href", l.href) {
        True -> acc
        False -> {
          let acc = [
            "\"",
            policy.escape_attr(l.href),
            "\" href=\"",
            policy.escape_attr(l.rel),
            "<link rel=\"",
            ..acc
          ]
          let acc =
            list.fold(l.attrs, acc, fn(a, pair) {
              let #(k, v) = pair
              case policy.allow_head_link_attr(k, v) {
                False -> a
                True -> ["\"", policy.escape_attr(v), "=\"", k, " ", ..a]
              }
            })
          ["\">", policy.escape_attr(l.identity), " data-eui=\"", ..acc]
        }
      }
    })
  let head_chunks =
    list.fold(resolved.json_lds, head_chunks, fn(acc, j) {
      [
        "</script>",
        policy.escape_script_json(j.json),
        "\">",
        policy.escape_attr(j.identity),
        "<script type=\"application/ld+json\" data-eui=\"",
        ..acc
      ]
    })

  let html_parts = []
  let html_parts = case resolved.lang {
    Some(lang) -> ["lang=\"" <> policy.escape_attr(lang) <> "\"", ..html_parts]
    None -> html_parts
  }
  let html_parts = case resolved.dir {
    Some(Ltr) -> ["dir=\"ltr\"", ..html_parts]
    Some(Rtl) -> ["dir=\"rtl\"", ..html_parts]
    None -> html_parts
  }
  let html_parts = case resolved.html_classes {
    [] -> html_parts
    cls -> [
      "class=\"" <> policy.escape_attr(string.join(cls, " ")) <> "\"",
      ..html_parts
    ]
  }
  let html_parts =
    list.fold(resolved.html_data, html_parts, fn(acc, pair) {
      let #(k, v) = pair
      case policy.allow_head_data_attr(k) {
        True -> [k <> "=\"" <> policy.escape_attr(v) <> "\"", ..acc]
        False -> acc
      }
    })

  let body_parts = []
  let body_parts = case resolved.body_classes {
    [] -> body_parts
    cls -> [
      "class=\"" <> policy.escape_attr(string.join(cls, " ")) <> "\"",
      ..body_parts
    ]
  }
  let body_parts =
    list.fold(resolved.body_data, body_parts, fn(acc, pair) {
      let #(k, v) = pair
      case policy.allow_head_data_attr(k) {
        True -> [k <> "=\"" <> policy.escape_attr(v) <> "\"", ..acc]
        False -> acc
      }
    })

  HeadMarkup(
    head_html: head_chunks
      |> list.reverse
      |> string_tree.from_strings
      |> string_tree.to_string,
    html_attrs: string.join(list.reverse(html_parts), " "),
    body_attrs: string.join(list.reverse(body_parts), " "),
  )
}

// =============================================================================
// Private SubtreeJournal (JS Mutable Fast Path)
// =============================================================================

@target(javascript)
type SubtreeJournal {
  SubtreeJournal(
    buf: Vec(String),
    states: MutMap(String, Json),
    state_log: Vec(#(String, Option(Json))),
    deferred: Vec(String),
    head_stack: Vec(HeadNode),
  )
}

@target(javascript)
type JournalCheckpoint {
  JournalCheckpoint(
    buf_len: Int,
    state_len: Int,
    deferred_len: Int,
    head_len: Int,
  )
}

@target(javascript)
fn new_journal() -> SubtreeJournal {
  SubtreeJournal(
    buf: ffi.vec_new(),
    states: ffi.map_new(),
    state_log: ffi.vec_new(),
    deferred: ffi.vec_new(),
    head_stack: ffi.vec_new(),
  )
}

@target(javascript)
fn checkpoint(j: SubtreeJournal) -> JournalCheckpoint {
  JournalCheckpoint(
    buf_len: ffi.vec_length(j.buf),
    state_len: ffi.vec_length(j.state_log),
    deferred_len: ffi.vec_length(j.deferred),
    head_len: ffi.vec_length(j.head_stack),
  )
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn write_html(j: SubtreeJournal, chunk: String) -> Nil {
  ffi.vec_push(j.buf, chunk)
}

@target(javascript)
fn record_state(j: SubtreeJournal, path: String, value: Json) -> Nil {
  let prev = ffi.map_get(j.states, path)
  ffi.vec_push(j.state_log, #(path, prev))
  ffi.map_set(j.states, path, value)
}

@target(javascript)
fn push_deferred(j: SubtreeJournal, path: String) -> Nil {
  ffi.vec_push(j.deferred, path)
}

@target(javascript)
fn push_head(j: SubtreeJournal, node: HeadNode) -> Nil {
  ffi.vec_push(j.head_stack, node)
}

@target(javascript)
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

@target(javascript)
fn finish_html(j: SubtreeJournal) -> String {
  ffi.vec_join(j.buf, "")
}

@target(javascript)
fn finish_state(
  j: SubtreeJournal,
  root_key: String,
  is_static: Bool,
) -> String {
  ffi_encode_ssr_state(root_key, is_static, j.states, j.deferred)
}

@target(javascript)
fn slice_vec_to_list(vec: Vec(a), start: Int, end: Int) -> List(a) {
  slice_vec_to_list_loop(vec, end - 1, start, [])
}

@target(javascript)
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
// Internal SSR Evaluator & Fast Vec(String) Serializer (JS)
// =============================================================================

type SlotBinding {
  SlotBinding(node: Node(Erased), provider_slots: Dict(String, SlotBinding))
}

@target(javascript)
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

type PreparedEval {
  PreparedEval(
    model: Erased,
    instance_id: Int,
    next_shared: Dict(String, Erased),
    read_shared: fn(String) -> Option(Erased),
    head_entries: List(HeadEntry),
    head_reducer: Option(fn(ResolvedHead) -> ResolvedHead),
  )
}

@target(javascript)
fn prepare_eval(
  st: RenderState,
  logic: component.LogicData(Erased, Erased, Erased, Erased),
  props: Erased,
  path: String,
  shared_env: Dict(String, Erased),
) -> Result(PreparedEval, String) {
  case validate_reads(logic.reads, shared_env) {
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
              // Keep ID allocation ahead of user head code, which can render again.
              let instance_id = ffi.next_uid()
              let entries = case logic.head {
                None -> Ok([])
                Some(h) -> ffi.try_call2(h, model, props)
              }
              case entries {
                Error(err) -> Error(err)
                Ok(head_entries) -> {
                  let head_reducer = case logic.head_reducer {
                    None -> None
                    Some(r) -> Some(fn(resolved) { r(model, props, resolved) })
                  }
                  Ok(PreparedEval(
                    model:,
                    instance_id:,
                    next_shared:,
                    read_shared:,
                    head_entries:,
                    head_reducer:,
                  ))
                }
              }
            }
          }
        }
      }
  }
}

@target(javascript)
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

  let res = case prepare_eval(st, logic, props, path, shared_env) {
    Error(err) -> Error(err)
    Ok(prepared) -> {
      let ctx =
        view.make_context(
          prepared.instance_id,
          fn() { path },
          prepared.read_shared,
          always_false_cmd,
        )
      case
        ffi.try_call3(
          component.component_view_fn(comp),
          ctx,
          prepared.model,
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
              prepared.next_shared,
              incoming_slots,
            )
          {
            Error(err) -> Error(err)
            Ok(_) ->
              Ok(take_heads_since(
                st.journal,
                cp,
                path,
                prepared.head_entries,
                prepared.head_reducer,
              ))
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

@target(javascript)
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

  let res = case prepare_eval(st, logic, props, child_path, shared_env) {
    Error(err) -> Error(err)
    Ok(prepared) -> {
      let part_ctx =
        component.make_part_context(
          prepared.instance_id,
          depth + 1,
          fn() { child_path },
          prepared.read_shared,
          always_false_cmd,
        )
      case
        ffi.try_call3(
          component.headless_parts_fn(hcomp),
          part_ctx,
          prepared.model,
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
                  prepared.next_shared,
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
                      prepared.head_entries,
                      prepared.head_reducer,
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn render_element_node(
  st: RenderState,
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  tag: String,
  _key: view.ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  _events: List(view.EventHandler(Erased)),
  _mounts: List(view.MountHook(Erased)),
  kids: List(Node(Erased)),
) -> Result(Nil, String) {
  let el_ns = path_ns.resolve_element_namespace(ns, tag)
  case attribute.valid_tag_name(el_ns, tag) {
    False -> Error("Invalid tag name: " <> tag)
    True -> {
      write_html(st.journal, "<")
      write_html(st.journal, tag)

      let effective_class = resolve_effective_class(el_ns, class_name, attrs)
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
          case el_ns == Html && tag == "textarea", normalized, textarea_value {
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

@target(javascript)
fn render_child_node(
  st: RenderState,
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  spec: view.ChildSpec(Erased),
) -> Result(Nil, String) {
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
  case view.child_kind(spec) {
    NormalChildKind | ProvidedSyncKind -> {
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

    FeatureChildKind -> {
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

    LazyChildKind | ProvidedLazyKind -> {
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

@target(javascript)
fn render_headless_node(
  st: RenderState,
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
  spec: view.HeadlessSpec(Erased),
) -> Result(Nil, String) {
  eval_headless(st, spec, owner_path, depth, ns, shared_env, slots)
}

@target(javascript)
fn render_node(
  st: RenderState,
  node: Node(Erased),
  owner_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
) -> Result(Nil, String) {
  case view.node_kind(node) {
    ElementKind ->
      view.with_element6(
        node,
        st,
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
        render_element_node,
        render_ok,
      )

    TextKind -> {
      let content = view.text_content(node)
      case content {
        "" -> Nil
        _ -> write_html(st.journal, policy.escape_text(content))
      }
      render_ok
    }

    ChildKindNode ->
      view.with_child_spec6(
        node,
        st,
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
        render_child_node,
        render_ok,
      )

    HeadlessKind ->
      view.with_headless_spec6(
        node,
        st,
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
        render_headless_node,
        render_ok,
      )

    LazyKind ->
      case ffi.try_call(view.lazy_render(node)) {
        Ok(inner) ->
          render_node(st, inner, owner_path, depth, ns, shared_env, slots)
        Error(err) -> Error(err)
      }

    EmptyKind -> render_ok

    FragmentKind ->
      render_children(
        st,
        view.normalize_children(view.fragment_nodes(node)),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    KeepAliveKind ->
      render_node(
        st,
        view.kept_child(node),
        owner_path,
        depth,
        ns,
        shared_env,
        slots,
      )

    SlotKind -> {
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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
                    format_dom_float(f),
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

@target(javascript)
fn render_styles(
  journal: SubtreeJournal,
  styles: List(#(String, String)),
) -> Nil {
  render_styles_loop(journal, styles, False)
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

// =============================================================================
// Native BEAM Immutable SSR Evaluator & Persistent SubtreeJournal
// =============================================================================

@target(erlang)
type ErlRenderEnv {
  ErlRenderEnv(
    features: Dict(String, Erased),
    on_codec_diagnostic: Option(fn(CodecDiagnostic) -> Nil),
  )
}

@target(erlang)
type ErlJournal {
  ErlJournal(
    html: List(String),
    states: Dict(String, Json),
    state_order: List(String),
    deferred: List(String),
    head_children: List(HeadNode),
  )
}

@target(erlang)
type ErlStep(a) {
  ErlOk(value: a, journal: ErlJournal, ordinal: Int)
  ErlErr(error: String, ordinal: Int)
}

@target(erlang)
type ErlNodeFrame {
  ErlNodeFrame(
    owner_path: String,
    depth: Int,
    ns: Namespace,
    shared_env: Dict(String, Erased),
    slots: Dict(String, SlotBinding),
  )
}

@target(erlang)
fn erl_new_journal() -> ErlJournal {
  ErlJournal(
    html: [],
    states: dict.new(),
    state_order: [],
    deferred: [],
    head_children: [],
  )
}

@target(erlang)
fn erl_write_html(journal: ErlJournal, chunk: String) -> ErlJournal {
  ErlJournal(..journal, html: [chunk, ..journal.html])
}

@target(erlang)
fn erl_record_state(
  journal: ErlJournal,
  path: String,
  value: Json,
) -> ErlJournal {
  let next_order = case dict.has_key(journal.states, path) {
    True -> journal.state_order
    False -> [path, ..journal.state_order]
  }
  ErlJournal(
    ..journal,
    states: dict.insert(journal.states, path, value),
    state_order: next_order,
  )
}

@target(erlang)
fn erl_push_deferred(journal: ErlJournal, path: String) -> ErlJournal {
  ErlJournal(..journal, deferred: [path, ..journal.deferred])
}

@target(erlang)
fn erl_push_head(journal: ErlJournal, node: HeadNode) -> ErlJournal {
  ErlJournal(..journal, head_children: [node, ..journal.head_children])
}

@target(erlang)
fn erl_finish_html(journal: ErlJournal) -> String {
  journal.html
  |> list.reverse
  |> string_tree.from_strings
  |> string_tree.to_string
}

@target(erlang)
fn erl_finish_state(
  journal: ErlJournal,
  root_key: String,
  is_static: Bool,
) -> String {
  let state_entries =
    journal.state_order
    |> list.reverse
    |> list.filter_map(fn(path) {
      case dict.get(journal.states, path) {
        Ok(val) -> Ok(#(path, val))
        Error(_) -> Error(Nil)
      }
    })
  json.object([
    #("v", json.int(1)),
    #("rootKey", json.string(root_key)),
    #("static", json.bool(is_static)),
    #("states", json.object(state_entries)),
    #("deferred", json.array(list.reverse(journal.deferred), json.string)),
  ])
  |> json.to_string
  |> policy.escape_script_json
}

@target(erlang)
fn erl_encode_state_if_present(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  path: String,
  restore: Bool,
  codec_opt: Option(Codec(Erased)),
  model: Erased,
) -> #(ErlJournal, Int) {
  case restore, codec_opt {
    True, Some(state_codec) -> {
      let next_ord = ordinal + 1
      case ffi.try_call2(codec.to_json, state_codec, model) {
        Ok(Ok(encoded)) -> #(erl_record_state(journal, path, encoded), next_ord)
        Ok(Error(raw_err)) -> {
          emit_encode_diagnostic(
            env.on_codec_diagnostic,
            ordinal,
            sanitize_encode_message(raw_err),
          )
          #(journal, next_ord)
        }
        Error(_) -> {
          emit_encode_diagnostic(
            env.on_codec_diagnostic,
            ordinal,
            "encoder failed",
          )
          #(journal, next_ord)
        }
      }
    }
    _, _ -> #(journal, ordinal)
  }
}

@target(erlang)
fn erl_prepare_eval(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  logic: component.LogicData(Erased, Erased, Erased, Erased),
  props: Erased,
  path: String,
  shared_env: Dict(String, Erased),
) -> ErlStep(PreparedEval) {
  case validate_reads(logic.reads, shared_env) {
    Error(err) -> ErlErr(err, ordinal)
    Ok(Nil) ->
      case ffi.try_call1(logic.init, props) {
        Error(err) -> ErlErr(err, ordinal)
        Ok(init_step) -> {
          let model = init_step.model
          let #(journal, next_ord) =
            erl_encode_state_if_present(
              env,
              journal,
              ordinal,
              path,
              logic.restore,
              logic.state_codec,
              model,
            )
          case extend_shared(shared_env, logic.shares, model, props) {
            Error(err) -> ErlErr(err, next_ord)
            Ok(next_shared) -> {
              let read_shared = fn(key_id) {
                case dict.get(shared_env, key_id) {
                  Ok(v) -> Some(v)
                  Error(_) -> None
                }
              }
              let instance_id = ffi.next_uid()
              let entries = case logic.head {
                None -> Ok([])
                Some(h) -> ffi.try_call2(h, model, props)
              }
              case entries {
                Error(err) -> ErlErr(err, next_ord)
                Ok(head_entries) -> {
                  let head_reducer = case logic.head_reducer {
                    None -> None
                    Some(r) -> Some(fn(resolved) { r(model, props, resolved) })
                  }
                  ErlOk(
                    PreparedEval(
                      model:,
                      instance_id:,
                      next_shared:,
                      read_shared:,
                      head_entries:,
                      head_reducer:,
                    ),
                    journal,
                    next_ord,
                  )
                }
              }
            }
          }
        }
      }
  }
}

@target(erlang)
fn erl_finish_head_frame(
  outer_heads: List(HeadNode),
  frame_journal: ErlJournal,
  path: String,
  entries: List(HeadEntry),
  reducer: Option(fn(ResolvedHead) -> ResolvedHead),
) -> #(Option(HeadNode), ErlJournal) {
  let children = list.reverse(frame_journal.head_children)
  let restored_journal = ErlJournal(..frame_journal, head_children: outer_heads)
  case entries == [] && option.is_none(reducer) && children == [] {
    True -> #(None, restored_journal)
    False -> #(
      Some(HeadNode(
        path: path,
        entries: entries,
        reducer: reducer,
        children: children,
      )),
      restored_journal,
    )
  }
}

@target(erlang)
fn erl_eval_component(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  comp: Component(Erased, Erased, Erased, Erased),
  props: Erased,
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
) -> ErlStep(Option(HeadNode)) {
  let outer_heads = journal.head_children
  let frame_journal = ErlJournal(..journal, head_children: [])
  let logic = component.component_logic_data(comp)

  let res = case
    erl_prepare_eval(
      env,
      frame_journal,
      ordinal,
      logic,
      props,
      path,
      shared_env,
    )
  {
    ErlErr(err, next_ord) -> ErlErr(err, next_ord)
    ErlOk(prepared, next_journal, next_ord) -> {
      let ctx =
        view.make_context(
          prepared.instance_id,
          fn() { path },
          prepared.read_shared,
          always_false_cmd,
        )
      case
        ffi.try_call3(
          component.component_view_fn(comp),
          ctx,
          prepared.model,
          props,
        )
      {
        Error(err) -> ErlErr(err, next_ord)
        Ok(root_node) -> {
          let node_frame =
            ErlNodeFrame(
              owner_path: path,
              depth: depth,
              ns: ns,
              shared_env: prepared.next_shared,
              slots: incoming_slots,
            )
          case
            erl_render_node(env, node_frame, next_journal, next_ord, root_node)
          {
            ErlErr(err, err_ord) -> ErlErr(err, err_ord)
            ErlOk(_, done_journal, done_ord) -> {
              let #(head_opt, merged_journal) =
                erl_finish_head_frame(
                  outer_heads,
                  done_journal,
                  path,
                  prepared.head_entries,
                  prepared.head_reducer,
                )
              ErlOk(head_opt, merged_journal, done_ord)
            }
          }
        }
      }
    }
  }

  case res {
    ErlOk(head_opt, done_journal, done_ord) ->
      ErlOk(head_opt, done_journal, done_ord)
    ErlErr(err, err_ord) ->
      erl_render_error_fallback(
        env,
        journal,
        err_ord,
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

@target(erlang)
fn erl_eval_headless(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  spec: view.HeadlessSpec(Erased),
  parent_path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
) -> ErlStep(Nil) {
  let child_path =
    parent_path
    <> "/"
    <> path_ns.child_segment(view.headless_name(spec), view.headless_key(spec))
  let outer_heads = journal.head_children
  let frame_journal = ErlJournal(..journal, head_children: [])
  let hcomp: HeadlessComponent(Erased, Erased, Erased, Erased, Erased) =
    ffi.unsafe_coerce(view.headless_component(spec))
  let logic = component.headless_logic_data(hcomp)
  let props = view.headless_props(spec)
  let render_fn = view.headless_render(spec)

  let res = case
    erl_prepare_eval(
      env,
      frame_journal,
      ordinal,
      logic,
      props,
      child_path,
      shared_env,
    )
  {
    ErlErr(err, next_ord) -> ErlErr(err, next_ord)
    ErlOk(prepared, next_journal, next_ord) -> {
      let part_ctx =
        component.make_part_context(
          prepared.instance_id,
          depth + 1,
          fn() { child_path },
          prepared.read_shared,
          always_false_cmd,
        )
      case
        ffi.try_call3(
          component.headless_parts_fn(hcomp),
          part_ctx,
          prepared.model,
          props,
        )
      {
        Error(err) -> ErlErr(err, next_ord)
        Ok(parts) ->
          case ffi.try_call1(render_fn, parts) {
            Error(err) -> ErlErr(err, next_ord)
            Ok(rendered_node) -> {
              let node_frame =
                ErlNodeFrame(
                  owner_path: child_path,
                  depth: depth + 1,
                  ns: ns,
                  shared_env: prepared.next_shared,
                  slots: parent_slots,
                )
              case
                erl_render_node(
                  env,
                  node_frame,
                  next_journal,
                  next_ord,
                  rendered_node,
                )
              {
                ErlErr(err, err_ord) -> ErlErr(err, err_ord)
                ErlOk(_, done_journal, done_ord) -> {
                  let #(head_opt, merged_journal) =
                    erl_finish_head_frame(
                      outer_heads,
                      done_journal,
                      child_path,
                      prepared.head_entries,
                      prepared.head_reducer,
                    )
                  let final_journal = case head_opt {
                    Some(hn) -> erl_push_head(merged_journal, hn)
                    None -> merged_journal
                  }
                  ErlOk(Nil, final_journal, done_ord)
                }
              }
            }
          }
      }
    }
  }

  case res {
    ErlOk(_, done_journal, done_ord) -> ErlOk(Nil, done_journal, done_ord)
    ErlErr(err, err_ord) ->
      case view.headless_fallback(spec) {
        Some(fb) ->
          erl_render_fallback_node_safe(
            env,
            journal,
            err_ord,
            fn() { fb(err) },
            child_path,
            depth,
            ns,
            shared_env,
            parent_slots,
          )
        None -> ErlOk(Nil, journal, err_ord)
      }
  }
}

@target(erlang)
fn erl_render_error_fallback(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  err: String,
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  parent_slots: Dict(String, SlotBinding),
  incoming_slots: Dict(String, SlotBinding),
  parent_fallback: Option(fn(String) -> Node(Erased)),
  comp_on_error: Option(fn(String) -> Node(Erased)),
) -> ErlStep(Option(HeadNode)) {
  let chosen = case parent_fallback {
    Some(fb) -> Some(#(fb, parent_slots))
    None ->
      case comp_on_error {
        Some(fb) -> Some(#(fb, incoming_slots))
        None -> None
      }
  }
  case chosen {
    None -> ErlOk(None, journal, ordinal)
    Some(#(fb, chosen_slots)) -> {
      let outer_heads = journal.head_children
      let frame_journal = ErlJournal(..journal, head_children: [])
      case
        erl_render_fallback_node_safe(
          env,
          frame_journal,
          ordinal,
          fn() { fb(err) },
          path,
          depth,
          ns,
          shared_env,
          chosen_slots,
        )
      {
        ErlOk(_, done_journal, done_ord) -> {
          let #(head_opt, merged_journal) =
            erl_finish_head_frame(outer_heads, done_journal, path, [], None)
          ErlOk(head_opt, merged_journal, done_ord)
        }
        ErlErr(_, err_ord) -> ErlOk(None, journal, err_ord)
      }
    }
  }
}

@target(erlang)
fn erl_render_fallback_node_safe(
  env: ErlRenderEnv,
  journal: ErlJournal,
  ordinal: Int,
  build: fn() -> Node(Erased),
  path: String,
  depth: Int,
  ns: Namespace,
  shared_env: Dict(String, Erased),
  slots: Dict(String, SlotBinding),
) -> ErlStep(Nil) {
  case ffi.try_call(build) {
    Error(_) -> ErlOk(Nil, journal, ordinal)
    Ok(node) -> {
      let frame =
        ErlNodeFrame(
          owner_path: path,
          depth: depth,
          ns: ns,
          shared_env: shared_env,
          slots: slots,
        )
      case erl_render_node(env, frame, journal, ordinal, node) {
        ErlOk(_, next_journal, next_ord) -> ErlOk(Nil, next_journal, next_ord)
        ErlErr(_, err_ord) -> ErlOk(Nil, journal, err_ord)
      }
    }
  }
}

@target(erlang)
fn erl_render_element_node(
  env: ErlRenderEnv,
  frame: ErlNodeFrame,
  journal: ErlJournal,
  ordinal: Int,
  _u1: Nil,
  _u2: Nil,
  tag: String,
  _key: view.ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  _events: List(view.EventHandler(Erased)),
  _mounts: List(view.MountHook(Erased)),
  kids: List(Node(Erased)),
) -> ErlStep(Nil) {
  let el_ns = path_ns.resolve_element_namespace(frame.ns, tag)
  case attribute.valid_tag_name(el_ns, tag) {
    False -> ErlErr("Invalid tag name: " <> tag, ordinal)
    True -> {
      let journal = erl_write_html(journal, "<") |> erl_write_html(tag)
      let effective_class = resolve_effective_class(el_ns, class_name, attrs)
      let journal = case effective_class {
        "" -> journal
        _ ->
          journal
          |> erl_write_html(" class=\"")
          |> erl_write_html(policy.escape_attr(effective_class))
          |> erl_write_html("\"")
      }
      let #(journal, textarea_value) =
        erl_render_attrs(journal, el_ns, tag, attrs)
      let journal = erl_render_styles(journal, styles) |> erl_write_html(">")

      case el_ns == Html && view.is_void_tag(tag) {
        True -> ErlOk(Nil, journal, ordinal)
        False -> {
          let normalized = view.normalize_children(kids)
          case el_ns == Html && tag == "textarea", normalized, textarea_value {
            True, [], Some(val) -> {
              let journal = case val {
                "" -> journal
                _ -> erl_write_html(journal, policy.escape_text(val))
              }
              ErlOk(Nil, erl_write_html(journal, "</textarea>"), ordinal)
            }
            _, _, _ -> {
              let child_ns = path_ns.child_namespace_for(el_ns, tag)
              let child_frame = ErlNodeFrame(..frame, ns: child_ns)
              case
                erl_render_children(
                  env,
                  child_frame,
                  journal,
                  ordinal,
                  normalized,
                )
              {
                ErlErr(err, err_ord) -> ErlErr(err, err_ord)
                ErlOk(_, next_journal, next_ord) ->
                  ErlOk(
                    Nil,
                    next_journal
                      |> erl_write_html("</")
                      |> erl_write_html(tag)
                      |> erl_write_html(">"),
                    next_ord,
                  )
              }
            }
          }
        }
      }
    }
  }
}

@target(erlang)
fn erl_render_child_node(
  env: ErlRenderEnv,
  frame: ErlNodeFrame,
  journal: ErlJournal,
  ordinal: Int,
  _u1: Nil,
  _u2: Nil,
  spec: view.ChildSpec(Erased),
) -> ErlStep(Nil) {
  let child_path =
    frame.owner_path
    <> "/"
    <> path_ns.child_segment(view.child_name(spec), view.child_key(spec))
  let child_slots = case view.child_slots(spec) {
    [] -> dict.new()
    spec_slots ->
      list.fold(spec_slots, dict.new(), fn(acc, pair) {
        dict.insert(
          acc,
          pair.0,
          SlotBinding(node: pair.1, provider_slots: frame.slots),
        )
      })
  }
  let child_props = view.child_props(spec)
  let child_fallback = view.child_fallback(spec)
  let child_loading = view.child_loading_fallback(spec)
  case view.child_kind(spec) {
    NormalChildKind | ProvidedSyncKind -> {
      let child_comp: Component(Erased, Erased, Erased, Erased) =
        ffi.unsafe_coerce(view.child_kind_payload(spec))
      case
        erl_eval_component(
          env,
          journal,
          ordinal,
          child_comp,
          child_props,
          child_path,
          frame.depth + 1,
          frame.ns,
          frame.shared_env,
          frame.slots,
          child_slots,
          child_fallback,
        )
      {
        ErlOk(Some(hn), next_journal, next_ord) ->
          ErlOk(Nil, erl_push_head(next_journal, hn), next_ord)
        ErlOk(None, next_journal, next_ord) ->
          ErlOk(Nil, next_journal, next_ord)
        ErlErr(err, err_ord) -> ErlErr(err, err_ord)
      }
    }

    FeatureChildKind -> {
      let feature_id = view.child_kind_feature_id(spec)
      case dict.get(env.features, feature_id) {
        Ok(raw_comp) -> {
          let feat_comp: Component(Erased, Erased, Erased, Erased) =
            ffi.unsafe_coerce(raw_comp)
          case
            erl_eval_component(
              env,
              journal,
              ordinal,
              feat_comp,
              child_props,
              child_path,
              frame.depth + 1,
              frame.ns,
              frame.shared_env,
              frame.slots,
              child_slots,
              child_fallback,
            )
          {
            ErlOk(Some(hn), next_journal, next_ord) ->
              ErlOk(Nil, erl_push_head(next_journal, hn), next_ord)
            ErlOk(None, next_journal, next_ord) ->
              ErlOk(Nil, next_journal, next_ord)
            ErlErr(err, err_ord) -> ErlErr(err, err_ord)
          }
        }
        Error(_) -> {
          let next_journal = erl_push_deferred(journal, child_path)
          case child_loading {
            Some(loading) ->
              erl_render_fallback_node_safe(
                env,
                next_journal,
                ordinal,
                loading,
                child_path,
                frame.depth + 1,
                frame.ns,
                frame.shared_env,
                child_slots,
              )
            None -> ErlOk(Nil, next_journal, ordinal)
          }
        }
      }
    }

    LazyChildKind | ProvidedLazyKind -> {
      let handle: LazyComponent(Erased, Erased, Erased, Erased) =
        ffi.unsafe_coerce(view.child_kind_payload(spec))
      case component.lazy_state(handle) {
        LazyLoaded(loaded_comp) ->
          case
            erl_eval_component(
              env,
              journal,
              ordinal,
              loaded_comp,
              child_props,
              child_path,
              frame.depth + 1,
              frame.ns,
              frame.shared_env,
              frame.slots,
              child_slots,
              child_fallback,
            )
          {
            ErlOk(Some(hn), next_journal, next_ord) ->
              ErlOk(Nil, erl_push_head(next_journal, hn), next_ord)
            ErlOk(None, next_journal, next_ord) ->
              ErlOk(Nil, next_journal, next_ord)
            ErlErr(err, err_ord) -> ErlErr(err, err_ord)
          }
        LazyFailed(err) ->
          case child_fallback {
            Some(fb) ->
              erl_render_fallback_node_safe(
                env,
                journal,
                ordinal,
                fn() { fb(err) },
                child_path,
                frame.depth,
                frame.ns,
                frame.shared_env,
                frame.slots,
              )
            None -> ErlOk(Nil, journal, ordinal)
          }
        LazyIdle | LazyLoading(_) -> {
          let next_journal = erl_push_deferred(journal, child_path)
          case child_loading {
            Some(loading) ->
              erl_render_fallback_node_safe(
                env,
                next_journal,
                ordinal,
                loading,
                child_path,
                frame.depth + 1,
                frame.ns,
                frame.shared_env,
                child_slots,
              )
            None -> ErlOk(Nil, next_journal, ordinal)
          }
        }
      }
    }
  }
}

@target(erlang)
fn erl_render_headless_node(
  env: ErlRenderEnv,
  frame: ErlNodeFrame,
  journal: ErlJournal,
  ordinal: Int,
  _u1: Nil,
  _u2: Nil,
  spec: view.HeadlessSpec(Erased),
) -> ErlStep(Nil) {
  erl_eval_headless(
    env,
    journal,
    ordinal,
    spec,
    frame.owner_path,
    frame.depth,
    frame.ns,
    frame.shared_env,
    frame.slots,
  )
}

@target(erlang)
fn erl_render_node(
  env: ErlRenderEnv,
  frame: ErlNodeFrame,
  journal: ErlJournal,
  ordinal: Int,
  node: Node(Erased),
) -> ErlStep(Nil) {
  case view.node_kind(node) {
    ElementKind ->
      view.with_element6(
        node,
        env,
        frame,
        journal,
        ordinal,
        Nil,
        Nil,
        erl_render_element_node,
        ErlOk(Nil, journal, ordinal),
      )

    TextKind -> {
      let content = view.text_content(node)
      let next_journal = case content {
        "" -> journal
        _ -> erl_write_html(journal, policy.escape_text(content))
      }
      ErlOk(Nil, next_journal, ordinal)
    }

    ChildKindNode ->
      view.with_child_spec6(
        node,
        env,
        frame,
        journal,
        ordinal,
        Nil,
        Nil,
        erl_render_child_node,
        ErlOk(Nil, journal, ordinal),
      )

    HeadlessKind ->
      view.with_headless_spec6(
        node,
        env,
        frame,
        journal,
        ordinal,
        Nil,
        Nil,
        erl_render_headless_node,
        ErlOk(Nil, journal, ordinal),
      )

    LazyKind ->
      case ffi.try_call(view.lazy_render(node)) {
        Ok(inner) -> erl_render_node(env, frame, journal, ordinal, inner)
        Error(err) -> ErlErr(err, ordinal)
      }

    EmptyKind -> ErlOk(Nil, journal, ordinal)

    FragmentKind ->
      erl_render_children(
        env,
        frame,
        journal,
        ordinal,
        view.normalize_children(view.fragment_nodes(node)),
      )

    KeepAliveKind ->
      erl_render_node(env, frame, journal, ordinal, view.kept_child(node))

    SlotKind -> {
      let name = view.slot_name(node)
      case dict.get(frame.slots, name) {
        Error(_) -> ErlOk(Nil, journal, ordinal)
        Ok(SlotBinding(slot_node, provider_slots)) -> {
          let slot_path = path_ns.slot_path_prefix(frame.owner_path, name)
          let slot_frame =
            ErlNodeFrame(..frame, owner_path: slot_path, slots: provider_slots)
          erl_render_node(env, slot_frame, journal, ordinal, slot_node)
        }
      }
    }
  }
}

@target(erlang)
fn erl_render_children(
  env: ErlRenderEnv,
  frame: ErlNodeFrame,
  journal: ErlJournal,
  ordinal: Int,
  nodes: List(Node(Erased)),
) -> ErlStep(Nil) {
  case nodes {
    [] -> ErlOk(Nil, journal, ordinal)
    [first, ..rest] ->
      case erl_render_node(env, frame, journal, ordinal, first) {
        ErlErr(err, err_ord) -> ErlErr(err, err_ord)
        ErlOk(_, next_journal, next_ord) ->
          erl_render_children(env, frame, next_journal, next_ord, rest)
      }
  }
}

@target(erlang)
fn erl_render_attrs(
  journal: ErlJournal,
  ns: Namespace,
  tag: String,
  attrs: List(Attr),
) -> #(ErlJournal, Option(String)) {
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
  erl_render_attrs_loop(journal, ns, tag, attrs, has_value_attr, None)
}

@target(erlang)
fn erl_render_attrs_loop(
  journal: ErlJournal,
  ns: Namespace,
  tag: String,
  attrs: List(Attr),
  has_value_attr: Bool,
  textarea_value: Option(String),
) -> #(ErlJournal, Option(String)) {
  case attrs {
    [] -> #(journal, textarea_value)
    [first, ..rest] -> {
      let #(next_journal, next_ta) = case first {
        Attribute(name, val) -> {
          let j = case
            is_class_attr(ns, name)
            || !attribute.valid_attribute_name(ns, name)
            || policy.blocked_url_attr(ns, name, val)
          {
            True -> journal
            False ->
              case
                ns == Html && val == "" && policy.is_html_boolean_attr(name)
              {
                True -> journal |> erl_write_html(" ") |> erl_write_html(name)
                False ->
                  journal
                  |> erl_write_html(" ")
                  |> erl_write_html(name)
                  |> erl_write_html("=\"")
                  |> erl_write_html(policy.escape_attr(val))
                  |> erl_write_html("\"")
              }
          }
          #(j, textarea_value)
        }
        Property(name, prop_val) ->
          case ns {
            Svg -> #(journal, textarea_value)
            Html ->
              case name, prop_val {
                "value", StringProp(v) ->
                  erl_emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    v,
                    textarea_value,
                  )
                "value", IntProp(n) ->
                  erl_emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    int.to_string(n),
                    textarea_value,
                  )
                "value", FloatProp(f) ->
                  erl_emit_value_prop(
                    journal,
                    tag,
                    has_value_attr,
                    erl_format_float(f),
                    textarea_value,
                  )
                "checked", BoolProp(True) -> #(
                  erl_write_html(journal, " checked"),
                  textarea_value,
                )
                "selected", BoolProp(True) -> #(
                  erl_write_html(journal, " selected"),
                  textarea_value,
                )
                "open", BoolProp(True) ->
                  case tag == "details" || tag == "dialog" {
                    True -> #(erl_write_html(journal, " open"), textarea_value)
                    False -> #(journal, textarea_value)
                  }
                "open", ModalProp -> #(journal, textarea_value)
                _, _ -> #(journal, textarea_value)
              }
          }
        RefKey(_) -> #(journal, textarea_value)
      }
      erl_render_attrs_loop(
        next_journal,
        ns,
        tag,
        rest,
        has_value_attr,
        next_ta,
      )
    }
  }
}

@target(erlang)
fn erl_emit_value_prop(
  journal: ErlJournal,
  tag: String,
  has_value_attr: Bool,
  v: String,
  textarea_value: Option(String),
) -> #(ErlJournal, Option(String)) {
  case tag == "textarea" {
    True -> #(journal, Some(v))
    False ->
      case has_value_attr || tag == "select" {
        True -> #(journal, textarea_value)
        False -> #(
          journal
            |> erl_write_html(" value=\"")
            |> erl_write_html(policy.escape_attr(v))
            |> erl_write_html("\""),
          textarea_value,
        )
      }
  }
}

@target(javascript)
fn format_dom_float(f: Float) -> String {
  // Align SSR `FloatProp` value formatting with browser `String(nextVal)` controlled writes.
  case ffi.json_stringify(ffi.unsafe_coerce(f)) {
    Ok("null") ->
      case f >. 0.0 {
        True -> "Infinity"
        False ->
          case f <. 0.0 {
            True -> "-Infinity"
            False -> "NaN"
          }
      }
    Ok(s) -> s
    Error(_) -> float.to_string(f)
  }
}

@target(erlang)
fn erl_format_float(f: Float) -> String {
  ffi.format_js_number(f)
}

@target(erlang)
fn erl_render_styles(
  journal: ErlJournal,
  styles: List(#(String, String)),
) -> ErlJournal {
  erl_render_styles_loop(journal, styles, False)
}

@target(erlang)
fn erl_render_styles_loop(
  journal: ErlJournal,
  styles: List(#(String, String)),
  opened: Bool,
) -> ErlJournal {
  case styles {
    [] ->
      case opened {
        True -> erl_write_html(journal, "\"")
        False -> journal
      }
    [#(name, val), ..rest] ->
      case attribute.valid_style_name(name) {
        False -> erl_render_styles_loop(journal, rest, opened)
        True -> {
          let journal = case opened {
            False -> erl_write_html(journal, " style=\"")
            True -> erl_write_html(journal, ";")
          }
          let journal =
            journal
            |> erl_write_html(name)
            |> erl_write_html(":")
            |> erl_write_html(policy.escape_attr(val))
          erl_render_styles_loop(journal, rest, True)
        }
      }
  }
}
