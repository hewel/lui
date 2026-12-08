@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/internal/ffi.{type Erased}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/view.{type HeadlessSpec, type Node}

@target(javascript)
/// Zero-class static ops tuple passed alongside `tree` from `runtime`.
pub type HeadlessOps(
  tree,
  h,
  mnode,
  scope,
  cursor,
  // 0: mount_headless
  // 1: replace_anchor
  // 2: teardown_replaced
  // 3: sync_inst_ns
  // 4: props_equal_for_comp
  // 5: commit_update
  // 6: fail_instance
  // 7: eval_observers_for_inst
  // 8: queue_pending_observers
  // 9: patch_headless_vnode
  // 10: finish_draw
) =
  #(
    fn(
      tree,
      scope,
      HeadlessSpec(Erased),
      h,
      Option(h),
      Option(cursor),
      fn(Instance(h), Erased, Erased) -> Result(Node(Erased), #(String, String)),
    ) -> mnode,
    fn(Instance(h), Option(h)) -> Option(h),
    fn(tree, Instance(h), h) -> Nil,
    fn(scope, Instance(h)) -> Bool,
    fn(Erased, Erased, Erased) -> Result(Bool, String),
    fn(tree, Instance(h), Erased, Bool, Bool) -> Nil,
    fn(tree, Instance(h), String, String) -> Nil,
    fn(tree, Instance(h), Erased, Erased) -> Result(List(Erased), String),
    fn(tree, Instance(h), List(Erased)) -> Nil,
    fn(tree, Instance(h), Node(Erased)) -> Bool,
    fn(tree, Instance(h)) -> Nil,
  )

@target(javascript)
pub fn register(
  logic_data_fn: Erased,
  def_id_fn: Erased,
  parts_fn: Erased,
  make_part_ctx_fn: Erased,
) -> Nil {
  ffi.register_headless_engine(
    ffi.unsafe_coerce(mount_headless_spec_impl),
    ffi.unsafe_coerce(patch_headless_spec_impl),
    ffi.unsafe_coerce(rerender_headless_impl),
    logic_data_fn,
    def_id_fn,
    parts_fn,
    make_part_ctx_fn,
  )
}

@target(javascript)
fn render_headless_initial_vnode(
  inst: Instance(h),
  initial_model: Erased,
  props: Erased,
) -> Result(Node(Erased), #(String, String)) {
  let pctx = ffi.call_headless_make_part_ctx(ffi.instance_context(inst))
  let parts_fn = ffi.call_headless_parts_fn(instance.comp_def(inst))
  case ffi.try_call3_phase(parts_fn, pctx, initial_model, props, "parts") {
    Error(e) -> Error(e)
    Ok(parts) -> {
      instance.set_last_parts(inst, parts)
      case instance.headless_render(inst) {
        Some(render) -> ffi.try_call1_phase(render, parts, "headless_render")
        None -> Ok(view.empty())
      }
    }
  }
}

@target(javascript)
fn mount_headless_spec_impl(
  ops: HeadlessOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  spec: HeadlessSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
  cursor: Option(cursor),
) -> mnode {
  ops.0(
    tree,
    scope,
    spec,
    parent_dom,
    anchor,
    cursor,
    render_headless_initial_vnode,
  )
}

@target(javascript)
fn patch_headless_spec_impl(
  ops: HeadlessOps(tree, h, mnode, scope, cursor),
  tree: tree,
  scope: scope,
  old_mounted: mnode,
  inst: Instance(h),
  spec: HeadlessSpec(Erased),
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  let comp = view.headless_component(spec)
  case instance.def_id(inst) == ffi.call_headless_def_id(comp) {
    False -> {
      let insert_anchor = ops.1(inst, anchor)
      let next_mounted =
        mount_headless_spec_impl(
          ops,
          tree,
          scope,
          spec,
          parent_dom,
          insert_anchor,
          None,
        )
      ops.2(tree, inst, parent_dom)
      next_mounted
    }
    True -> {
      instance.set_comp_def(inst, comp)
      case view.headless_on_emit(spec) {
        view.NoCallback ->
          instance.update_callbacks_no_emit(
            inst,
            view.headless_fallback(spec),
            view.headless_on_failure(spec),
          )
        view.WithCallback(on_emit) ->
          instance.update_callbacks_with_emit(
            inst,
            on_emit,
            view.headless_fallback(spec),
            view.headless_on_failure(spec),
          )
      }
      case instance.is_failed(inst) {
        True -> old_mounted
        False -> {
          let ns_changed = ops.3(scope, inst)
          let old_props = instance.props(inst)
          let next_props = view.headless_props(spec)
          case ops.4(comp, old_props, next_props) {
            Error(err) -> {
              ops.6(tree, inst, "props_equal", err)
              old_mounted
            }
            Ok(same_props) -> {
              let is_dirty = instance.is_dirty(inst)
              let render_fn = view.headless_render(spec)
              let same_render = instance.update_headless_render(inst, render_fn)
              case same_props && !is_dirty && !ns_changed {
                True ->
                  case same_render {
                    True -> Nil
                    False ->
                      case instance.has_last_parts(inst) {
                        True ->
                          render_headless_with_parts(
                            ops,
                            tree,
                            inst,
                            instance.last_parts_unchecked(inst),
                            render_fn,
                          )
                        False -> ops.5(tree, inst, next_props, False, True)
                      }
                  }
                False -> ops.5(tree, inst, next_props, is_dirty, same_props)
              }
              old_mounted
            }
          }
        }
      }
    }
  }
}

@target(javascript)
fn rerender_headless_impl(
  ops: HeadlessOps(tree, h, mnode, scope, cursor),
  tree: tree,
  inst: Instance(h),
) -> Nil {
  instance.set_rendering(inst, True)
  let model = instance.model(inst)
  let props = instance.props(inst)
  let parts_res =
    ffi.try_finally(
      fn() {
        let comp = instance.comp_def(inst)
        case ops.7(tree, inst, model, props) {
          Error(err) -> Error(#("observer", err))
          Ok(captured_obs) -> {
            let pctx =
              ffi.call_headless_make_part_ctx(ffi.instance_context(inst))
            case
              ffi.try_call3(
                ffi.call_headless_parts_fn(comp),
                pctx,
                model,
                props,
              )
            {
              Error(err) -> Error(#("parts", err))
              Ok(parts) -> Ok(#(captured_obs, parts))
            }
          }
        }
      },
      fn() { instance.set_rendering(inst, False) },
    )
  case parts_res {
    Error(#(phase, err)) -> ops.6(tree, inst, phase, err)
    Ok(#(captured_obs, parts)) -> {
      instance.set_last_parts(inst, parts)
      case instance.headless_render(inst) {
        None -> Nil
        Some(render_fn) ->
          render_headless_with_parts(ops, tree, inst, parts, render_fn)
      }
      case instance.is_disposed_or_failed(inst) {
        True -> Nil
        False ->
          case captured_obs {
            [] -> Nil
            _ -> ops.8(tree, inst, captured_obs)
          }
      }
    }
  }
}

@target(javascript)
fn render_headless_with_parts(
  ops: HeadlessOps(tree, h, mnode, scope, cursor),
  tree: tree,
  inst: Instance(h),
  parts: Erased,
  render_fn: fn(Erased) -> Node(Erased),
) -> Nil {
  instance.set_rendering(inst, True)
  let outcome =
    ffi.try_finally(
      fn() {
        case ffi.try_call1(render_fn, parts) {
          Error(err) -> Error(err)
          Ok(vnode) -> Ok(ops.9(tree, inst, vnode))
        }
      },
      fn() { instance.set_rendering(inst, False) },
    )
  case outcome {
    Error(err) -> ops.6(tree, inst, "headless_render", err)
    Ok(False) -> Nil
    Ok(True) -> ops.10(tree, inst)
  }
}

@internal
pub type JsOnlyTarget
