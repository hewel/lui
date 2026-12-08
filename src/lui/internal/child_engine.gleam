@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{type Erased, type MutMap, type Ref}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/view.{
  type ChildSpec, type Node, FeatureChildKind, LazyChildKind, NormalChildKind,
  ProvidedLazyKind, ProvidedSyncKind,
}

@target(javascript)
pub type LazyStatus {
  LazyStatusIdle
  LazyStatusLoading
  LazyStatusLoaded(comp: Erased)
  LazyStatusFailed(error: String)
}

@target(javascript)
/// Zero-class static ops tuple passed alongside `tree` from `runtime`.
pub type ChildOps(
  tree,
  h,
  mnode,
  scope,
  cursor,
  // 0: is_server
  // 1: tree_disposed
  // 2: tree_features
  // 3: scope_declarer
  // 4: scope_path_prefix
  // 5: mount_normal
  // 6: mount_loading_placeholder
  // 7: mount_failed_placeholder
  // 8: wrap_child
  // 9: replace_anchor
  // 10: teardown_replaced
  // 11: comp_def_id
  // 12: props_equal_for_comp
  // 13: sync_inst_ns
  // 14: commit_update
  // 15: fail_instance
  // 16: mark_dirty_and_schedule
  // 17: refresh_all_slot_outlets
) =
  #(
    fn(tree) -> Bool,
    fn(tree) -> Ref(Bool),
    fn(tree) -> MutMap(String, Erased),
    fn(scope) -> Instance(h),
    fn(scope) -> String,
    fn(
      tree,
      scope,
      ChildSpec(Erased),
      Erased,
      Option(String),
      h,
      Option(h),
      Option(cursor),
    ) -> mnode,
    fn(
      tree,
      scope,
      ChildSpec(Erased),
      String,
      fn(ChildSpec(Erased)) -> Node(Erased),
      h,
      Option(h),
      Option(cursor),
    ) -> Instance(h),
    fn(
      tree,
      scope,
      ChildSpec(Erased),
      String,
      String,
      String,
      h,
      Option(h),
      Option(cursor),
    ) -> mnode,
    fn(ChildSpec(Erased), Instance(h)) -> mnode,
    fn(Instance(h), Option(h)) -> Option(h),
    fn(tree, Instance(h), h) -> Nil,
    fn(Erased) -> Int,
    fn(Erased, Erased, Erased) -> Result(Bool, String),
    fn(scope, Instance(h)) -> Bool,
    fn(tree, Instance(h), Erased, Bool, Bool) -> Nil,
    fn(tree, Instance(h), String, String) -> Nil,
    fn(tree, Instance(h)) -> Nil,
    fn(tree, Instance(h)) -> Nil,
  )

@target(javascript)
pub fn register_normal() -> Nil {
  ffi.register_child_normal_engine(
    ffi.unsafe_coerce(mount_child_spec_impl),
    ffi.unsafe_coerce(patch_child_spec_impl),
  )
}

@target(javascript)
pub fn register_feature() -> Nil {
  register_normal()
  ffi.register_child_feature_engine(
    ffi.unsafe_coerce(mount_feature_child_impl),
    ffi.unsafe_coerce(patch_feature_child_impl),
  )
}

@target(javascript)
pub fn register_lazy(
  status_fn: fn(Erased) -> LazyStatus,
  subscribe_fn: fn(Erased, fn() -> Nil) -> fn() -> Nil,
) -> Nil {
  register_normal()
  ffi.register_child_lazy_engine(
    ffi.unsafe_coerce(mount_lazy_child_impl),
    ffi.unsafe_coerce(patch_lazy_child_impl),
    ffi.unsafe_coerce(status_fn),
    ffi.unsafe_coerce(subscribe_fn),
  )
}

@target(javascript)
fn child_path(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  scope: scope,
  spec: ChildSpec(Erased),
) -> String {
  ops.4(scope)
  <> "/"
  <> path_ns.child_segment(view.child_name(spec), view.child_key(spec))
}

@target(javascript)
fn mount_child_spec_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode {
  case view.child_kind(spec) {
    NormalChildKind ->
      ops.5(
        tree,
        scope,
        spec,
        view.child_kind_payload(spec),
        None,
        parent_dom,
        anchor,
        cursor,
      )
    ProvidedSyncKind ->
      ops.5(
        tree,
        scope,
        spec,
        view.child_kind_payload(spec),
        Some(child_path(ops, scope, spec)),
        parent_dom,
        anchor,
        cursor,
      )
    FeatureChildKind ->
      ffi.call_child_feature_mount(
        ops,
        tree,
        scope,
        spec,
        parent_dom,
        anchor,
        cursor,
      )
    LazyChildKind | ProvidedLazyKind ->
      ffi.call_child_lazy_mount(
        ops,
        tree,
        scope,
        spec,
        parent_dom,
        anchor,
        cursor,
      )
  }
}

@target(javascript)
fn eval_loading_fallback(spec: ChildSpec(Erased)) -> Node(Erased) {
  case view.child_loading_fallback(spec) {
    Some(f) ->
      case ffi.try_call(f) {
        Ok(node) -> node
        Error(_) -> view.empty()
      }
    None -> view.empty()
  }
}

@target(javascript)
fn mount_feature_child_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode {
  let feature_id = view.child_kind_feature_id(spec)
  let path = child_path(ops, scope, spec)
  case ffi.map_get(ops.2(tree), feature_id) {
    Some(comp) ->
      ops.5(tree, scope, spec, comp, Some(path), parent_dom, anchor, cursor)
    None ->
      case ops.0(tree) {
        True -> {
          let placeholder =
            ops.6(
              tree,
              scope,
              spec,
              path,
              eval_loading_fallback,
              parent_dom,
              anchor,
              cursor,
            )
          ops.8(spec, placeholder)
        }
        False ->
          ops.7(
            tree,
            scope,
            spec,
            path,
            "feature",
            "Missing feature: " <> feature_id,
            parent_dom,
            anchor,
            cursor,
          )
      }
  }
}

@target(javascript)
fn mount_lazy_child_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode {
  let path = child_path(ops, scope, spec)
  let lazy_comp = view.child_kind_payload(spec)
  case ffi.call_lazy_status(lazy_comp) {
    LazyStatusLoaded(comp) ->
      ops.5(tree, scope, spec, comp, Some(path), parent_dom, anchor, cursor)
    LazyStatusFailed(err) ->
      ops.7(tree, scope, spec, path, "lazy", err, parent_dom, anchor, cursor)
    LazyStatusIdle | LazyStatusLoading ->
      mount_pending_lazy_placeholder(
        ops,
        tree,
        scope,
        spec,
        path,
        lazy_comp,
        parent_dom,
        anchor,
        cursor,
      )
  }
}

@target(javascript)
fn mount_pending_lazy_placeholder(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  spec: ChildSpec(Erased),
  path: String,
  lazy_comp: Erased,
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode {
  let placeholder =
    ops.6(
      tree,
      scope,
      spec,
      path,
      eval_loading_fallback,
      parent_dom,
      anchor,
      cursor,
    )
  case
    ops.0(tree) || instance.is_disposed(placeholder) || ffi.get_ref(ops.1(tree))
  {
    True -> Nil
    False -> {
      let declarer = ops.3(scope)
      instance.set_lazy_subscribed(placeholder, True)
      let unsub =
        ffi.call_lazy_subscribe(lazy_comp, fn() {
          case
            instance.is_disposed(placeholder)
            || instance.is_disposed(declarer)
            || ffi.get_ref(ops.1(tree))
          {
            True -> Nil
            False -> ops.16(tree, declarer)
          }
        })
      instance.set_lazy_unsub(placeholder, Some(unsub))
    }
  }
  ops.8(spec, placeholder)
}

@target(javascript)
fn patch_child_spec_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: Instance(h),
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  let deferred = instance.is_deferred(inst)
  case
    !deferred && { instance.is_failed(inst) || instance.is_placeholder(inst) }
  {
    True -> old_mounted
    False ->
      case view.child_kind(spec) {
        NormalChildKind | ProvidedSyncKind ->
          case deferred {
            True ->
              replace_deferred_child(
                ops,
                tree,
                scope,
                inst,
                spec,
                parent_dom,
                anchor,
              )
            False ->
              patch_resolved_child(
                ops,
                tree,
                scope,
                old_mounted,
                inst,
                view.child_kind_payload(spec),
                spec,
                parent_dom,
                anchor,
              )
          }
        FeatureChildKind ->
          ffi.call_child_feature_patch(
            ops,
            tree,
            scope,
            old_mounted,
            inst,
            spec,
            parent_dom,
            anchor,
          )
        LazyChildKind | ProvidedLazyKind ->
          ffi.call_child_lazy_patch(
            ops,
            tree,
            scope,
            old_mounted,
            inst,
            spec,
            parent_dom,
            anchor,
          )
      }
  }
}

@target(javascript)
fn patch_feature_child_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: Instance(h),
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  case instance.is_deferred(inst) {
    True ->
      replace_deferred_child(ops, tree, scope, inst, spec, parent_dom, anchor)
    False ->
      case ffi.map_get(ops.2(tree), view.child_kind_feature_id(spec)) {
        Some(comp) ->
          patch_resolved_child(
            ops,
            tree,
            scope,
            old_mounted,
            inst,
            comp,
            spec,
            parent_dom,
            anchor,
          )
        None ->
          replace_deferred_child(
            ops,
            tree,
            scope,
            inst,
            spec,
            parent_dom,
            anchor,
          )
      }
  }
}

@target(javascript)
fn patch_lazy_child_impl(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: Instance(h),
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  case
    instance.is_deferred(inst),
    ffi.call_lazy_status(view.child_kind_payload(spec))
  {
    True, LazyStatusIdle | True, LazyStatusLoading -> {
      refresh_callbacks(inst, spec)
      old_mounted
    }
    False, LazyStatusLoaded(comp) ->
      patch_resolved_child(
        ops,
        tree,
        scope,
        old_mounted,
        inst,
        comp,
        spec,
        parent_dom,
        anchor,
      )
    _, _ ->
      replace_deferred_child(ops, tree, scope, inst, spec, parent_dom, anchor)
  }
}

@target(javascript)
fn refresh_callbacks(inst: Instance(h), spec: ChildSpec(Erased)) -> Nil {
  case view.child_on_emit(spec) {
    view.NoCallback ->
      instance.update_callbacks_no_emit(
        inst,
        view.child_fallback(spec),
        view.child_on_failure(spec),
      )
    view.WithCallback(on_emit) ->
      instance.update_callbacks_with_emit(
        inst,
        on_emit,
        view.child_fallback(spec),
        view.child_on_failure(spec),
      )
  }
}

@target(javascript)
fn replace_deferred_child(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  inst: Instance(h),
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  let insert_anchor = ops.9(inst, anchor)
  let next_mounted =
    mount_child_spec_impl(
      ops,
      tree,
      scope,
      spec,
      parent_dom,
      insert_anchor,
      None,
    )
  ops.10(tree, inst, parent_dom)
  next_mounted
}

@target(javascript)
fn patch_resolved_child(
  ops: ChildOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: Instance(h),
  comp: Erased,
  spec: ChildSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  case instance.def_id(inst) == ops.11(comp) {
    False ->
      replace_deferred_child(ops, tree, scope, inst, spec, parent_dom, anchor)
    True -> {
      refresh_callbacks(inst, spec)
      instance.set_comp_def(inst, comp)
      let ns_changed = ops.13(scope, inst)
      let old_props = instance.props(inst)
      let next_props = view.child_props(spec)
      case ops.12(comp, old_props, next_props) {
        Error(err) -> {
          ops.15(tree, inst, "props_equal", err)
          old_mounted
        }
        Ok(same_props) -> {
          let is_dirty = instance.is_dirty(inst)
          instance.set_slots_list(inst, view.child_slots(spec))
          case same_props && !is_dirty && !ns_changed {
            True ->
              case instance.has_slot_outlets(inst) {
                True -> ops.17(tree, inst)
                False -> Nil
              }
            False -> ops.14(tree, inst, next_props, is_dirty, same_props)
          }
          old_mounted
        }
      }
    }
  }
}

@internal
pub type JsOnlyTarget
