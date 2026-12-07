@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/head.{type HeadEntry, type HeadNode, type ResolvedHead, HeadNode}
@target(javascript)
import lui/internal/ffi.{type Erased, type Ref, type Vec}
@target(javascript)
import lui/internal/instance.{type Instance}

@target(javascript)
/// Zero-class tuple alias so `head_engine.mjs` contributes 0 bytes when unused.
pub type HeadTreeEnv(
  h,
  // 0: root
  // 1: has_head_count
  // 2: last_head
  // 3: last_head_sig
  // 4: apply_head
  // 5: on_head_change
  // 6: get_head_fn
  // 7: get_head_reducer
) =
  #(
    Ref(Option(Instance(h))),
    Ref(Int),
    Ref(ResolvedHead),
    Ref(String),
    fn(ResolvedHead) -> Nil,
    Option(fn(ResolvedHead) -> Nil),
    fn(Instance(h)) -> Option(fn(Erased, Erased) -> List(HeadEntry)),
    fn(Instance(h)) -> Option(fn(Erased, Erased, ResolvedHead) -> ResolvedHead),
  )

@target(javascript)
pub fn register() -> Nil {
  ffi.register_head_tree_engine(
    ffi.unsafe_coerce(sync_head_impl),
    ffi.unsafe_coerce(compute_current_head_impl),
  )
}

@target(javascript)
fn sync_head_impl(env: HeadTreeEnv(h)) -> Nil {
  case ffi.get_ref(env.1) <= 0 {
    True ->
      case ffi.get_ref(env.3) {
        "" -> Nil
        _ -> apply_head(env, head.empty_resolved(), "")
      }
    False -> {
      let resolved = compute_current_head_impl(env, head.empty_resolved())
      let sig = ffi.call_head_sig(resolved)
      case sig == ffi.get_ref(env.3) {
        True -> Nil
        False -> apply_head(env, resolved, sig)
      }
    }
  }
}

@target(javascript)
fn apply_head(env: HeadTreeEnv(h), resolved: ResolvedHead, sig: String) -> Nil {
  ffi.set_ref(env.2, resolved)
  ffi.set_ref(env.3, sig)
  env.4(resolved)
  case env.5 {
    Some(cb) -> cb(resolved)
    None -> Nil
  }
}

@target(javascript)
fn compute_current_head_impl(
  env: HeadTreeEnv(h),
  fallback: ResolvedHead,
) -> ResolvedHead {
  case ffi.get_ref(env.1) <= 0, ffi.get_ref(env.0) {
    True, _ | _, None -> fallback
    False, Some(root_inst) ->
      case build_head_node(env, root_inst) {
        None -> fallback
        Some(root_node) ->
          case ffi.try_call2(ffi.call_head_fold, root_node, fallback) {
            Ok(resolved) -> resolved
            Error(_) -> fallback
          }
      }
  }
}

@target(javascript)
fn build_head_node(env: HeadTreeEnv(h), inst: Instance(h)) -> Option(HeadNode) {
  let subtree_count = instance.head_subtree_count(inst)
  case
    subtree_count <= 0
    || instance.is_disposed_or_parked(inst)
    || instance.is_deferred(inst)
    || instance.is_placeholder(inst)
  {
    True -> None
    False -> {
      let own_active = case instance.has_head(inst) {
        True -> 1
        False -> 0
      }
      // Skip all children when no descendant contributes to head.
      let children = case
        subtree_count > own_active && instance.has_children(inst)
      {
        False -> []
        True -> {
          let vec = instance.children_vec(inst)
          collect_head_children(env, vec, 0, ffi.vec_length(vec), [])
        }
      }
      let path = instance.path(inst)
      case instance.is_failed(inst) || own_active == 0 {
        True ->
          Some(HeadNode(
            path: path,
            entries: [],
            reducer: None,
            children: children,
          ))
        False -> {
          let model = instance.model(inst)
          let props = instance.props(inst)
          let entries = case env.6(inst) {
            None -> []
            Some(head_fn) ->
              case ffi.try_call2(head_fn, model, props) {
                Ok(entries) -> entries
                Error(_) -> []
              }
          }
          let reducer = case env.7(inst) {
            None -> None
            Some(reduce) ->
              Some(fn(resolved) { reduce(model, props, resolved) })
          }
          Some(HeadNode(
            path: path,
            entries: entries,
            reducer: reducer,
            children: children,
          ))
        }
      }
    }
  }
}

@target(javascript)
fn collect_head_children(
  env: HeadTreeEnv(h),
  vec: Vec(Instance(h)),
  idx: Int,
  len: Int,
  acc: List(HeadNode),
) -> List(HeadNode) {
  case idx >= len {
    True -> acc
    False -> {
      let child = ffi.vec_get(vec, idx)
      let next_acc = case instance.head_subtree_count(child) > 0 {
        False -> acc
        True ->
          case build_head_node(env, child) {
            Some(node) -> [node, ..acc]
            None -> acc
          }
      }
      collect_head_children(env, vec, idx + 1, len, next_acc)
    }
  }
}

@internal
pub type JsOnlyTarget
