@target(javascript)
import gleam/option.{type Option, None}
@target(javascript)
import lui/internal/attribute.{type Namespace}
@target(javascript)
import lui/internal/ffi.{type Ref, type Vec}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/internal/path_ns

@target(javascript)
pub type SlotOutletState(host_node, mnode, vnode) {
  SlotOutletState(
    id: Int,
    name: String,
    owner: Instance(host_node),
    tree_parent: Instance(host_node),
    path_prefix: String,
    namespace: Namespace,
    inner: Ref(mnode),
    last_vnode: Ref(vnode),
    parent_dom: Ref(host_node),
    parent_children: Ref(Option(Vec(mnode))),
    parent_anchor_up: Ref(Option(fn() -> Option(host_node))),
    disposed: Ref(Bool),
  )
}

@target(javascript)
/// Zero-class static ops tuple passed alongside `tree` from `kernel`.
pub type SlotOps(
  tree,
  h,
  mnode,
  vnode,
  scope,
  // 0: empty_vnode
  // 1: scope_dispatch
  // 2: scope_tree_parent
  // 3: scope_namespace
  // 4: scope_path_prefix
  // 5: make_slot_scope
  // 6: make_mounted_outlet
  // 7: mount_node
  // 8: patch_node
  // 9: resolve_anchor_after_outlet
  // 10: bind_outlet_wrapper_anchor
) =
  #(
    fn() -> vnode,
    fn(scope) -> Instance(h),
    fn(scope) -> Instance(h),
    fn(scope) -> Namespace,
    fn(scope) -> String,
    fn(tree, Instance(h), Instance(h), String, Namespace) -> scope,
    fn(SlotOutletState(h, mnode, vnode)) -> mnode,
    fn(scope, vnode, h, Option(h)) -> mnode,
    fn(scope, mnode, vnode, h, Option(h)) -> mnode,
    fn(tree, SlotOutletState(h, mnode, vnode)) -> Option(h),
    fn(tree, SlotOutletState(h, mnode, vnode), mnode) -> Nil,
  )

@target(javascript)
pub fn register() -> Nil {
  ffi.register_slot_engine(
    ffi.unsafe_coerce(mount_slot_outlet_impl),
    ffi.unsafe_coerce(finish_slot_outlet_impl),
    ffi.unsafe_coerce(refresh_slot_outlet_impl),
    ffi.unsafe_coerce(refresh_all_slot_outlets_impl),
  )
}

@target(javascript)
fn mount_slot_outlet_impl(
  ops: SlotOps(tree, h, mnode, vnode, scope),
  tree: tree,
  scope: scope,
  name: String,
  parent_dom: h,
  anchor: Option(h),
) -> mnode {
  let owner = ops.1(scope)
  let slot_vnode = instance.get_slot(owner, name, ops.0())
  let slot_dispatch = option.unwrap(instance.declarer(owner), owner)
  let slot_tree_parent = ops.2(scope)
  let slot_prefix = path_ns.slot_path_prefix(ops.4(scope), name)
  let slot_scope =
    ops.5(tree, slot_dispatch, slot_tree_parent, slot_prefix, ops.3(scope))
  let inner = ops.7(slot_scope, slot_vnode, parent_dom, anchor)
  finish_slot_outlet_impl(
    ops,
    tree,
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
fn finish_slot_outlet_impl(
  ops: SlotOps(tree, h, mnode, vnode, scope),
  tree: tree,
  scope: scope,
  name: String,
  owner: Instance(h),
  slot_tree_parent: Instance(h),
  slot_prefix: String,
  slot_vnode: vnode,
  inner: mnode,
  parent_dom: h,
) -> mnode {
  let outlet =
    SlotOutletState(
      id: ffi.next_uid(),
      name: name,
      owner: owner,
      tree_parent: slot_tree_parent,
      path_prefix: slot_prefix,
      namespace: ops.3(scope),
      inner: ffi.new_ref(inner),
      last_vnode: ffi.new_ref(slot_vnode),
      parent_dom: ffi.new_ref(parent_dom),
      parent_children: ffi.new_ref(None),
      parent_anchor_up: ffi.new_ref(None),
      disposed: ffi.new_ref(False),
    )
  ops.10(tree, outlet, inner)
  ffi.set_add(instance.slot_outlets_set(owner), outlet)
  ops.6(outlet)
}

@target(javascript)
fn refresh_slot_outlet_impl(
  ops: SlotOps(tree, h, mnode, vnode, scope),
  tree: tree,
  owner: Instance(h),
  outlet: SlotOutletState(h, mnode, vnode),
  new_vnode: vnode,
) -> Nil {
  case ffi.get_ref(outlet.disposed) {
    True -> Nil
    False -> {
      let old_vnode = ffi.get_ref(outlet.last_vnode)
      case ffi.identical(old_vnode, new_vnode) {
        True -> Nil
        False -> {
          ffi.set_ref(outlet.last_vnode, new_vnode)
          let slot_dispatch = option.unwrap(instance.declarer(owner), owner)
          let slot_scope =
            ops.5(
              tree,
              slot_dispatch,
              outlet.tree_parent,
              outlet.path_prefix,
              outlet.namespace,
            )
          let parent_dom = ffi.get_ref(outlet.parent_dom)
          let anchor = ops.9(tree, outlet)
          let old_inner = ffi.get_ref(outlet.inner)
          let next_inner =
            ops.8(slot_scope, old_inner, new_vnode, parent_dom, anchor)
          ffi.set_ref(outlet.inner, next_inner)
          ops.10(tree, outlet, next_inner)
        }
      }
    }
  }
}

@target(javascript)
fn refresh_all_slot_outlets_impl(
  ops: SlotOps(tree, h, mnode, vnode, scope),
  tree: tree,
  inst: Instance(h),
) -> Nil {
  let outlets = instance.slot_outlets_vec(inst)
  refresh_outlets_loop(ops, tree, inst, outlets, 0, ffi.vec_length(outlets))
}

@target(javascript)
fn refresh_outlets_loop(
  ops: SlotOps(tree, h, mnode, vnode, scope),
  tree: tree,
  inst: Instance(h),
  outlets: Vec(SlotOutletState(h, mnode, vnode)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let outlet = ffi.vec_get(outlets, idx)
      let vnode = instance.get_slot(inst, outlet.name, ops.0())
      refresh_slot_outlet_impl(ops, tree, inst, outlet, vnode)
      refresh_outlets_loop(ops, tree, inst, outlets, idx + 1, len)
    }
  }
}

@internal
pub type JsOnlyTarget
