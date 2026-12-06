import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/component.{
  type Component, type HeadlessComponent, type LazyComponent, type StateCodec,
}
import lui/head.{type ResolvedHead}
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/ffi.{
  type Erased, type Int32Vec, type MutMap, type MutSet, type Ref, type Vec,
}
import lui/internal/keep_alive_engine.{
  type KaEnv, type KaNodeKind, KaElement, KaEnv, KaFragment, KaInner, KaInst,
  KaLeaf, KaOutlet,
}
import lui/internal/mount_engine.{type MountEnv, MountEnv}
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type LogEntry,
  type LogKind, type MountOptions, type SnapshotNode, CommentNode, ElementNode,
  EventDispatchResult, HostEventRecord, LogKept, OtherNode, SnapElement,
  SnapEmpty, SnapFragment, SnapInstance, SnapText, TextNode,
}
import lui/view.{
  type Attr, type ChildSpec, type EventHandler, type EventOptions,
  type EventPayload, type HeadlessSpec, type KeepAlivePolicy, type MountHook,
  type Node, type PropValue, Attribute, BoundEvent, BoundMount, Child, Element,
  Empty, EventHandler, EventOptions, FeatureChild, Fragment, Headless, KeepAlive,
  Lazy, LazyChild, NeverPrevent, NormalChild, OwnMount, PreventAlways,
  PreventOnHandled, Property, ProvidedLazyFeature, ProvidedSyncFeature, RefKey,
  SlotOutlet, StaticHandler, StringProp, Text,
}

// --- Type Aliases for Erased Component Definitions ---

pub type ErasedComponent =
  Component(Erased, Erased, Erased, Erased)

pub type ErasedHeadless =
  HeadlessComponent(Erased, Erased, Erased, Erased, Erased)

pub type ErasedLazy =
  LazyComponent(Erased, Erased, Erased, Erased)

// --- Runtime Hook Callbacks (breaks kernel <-> runtime dependency cleanly) ---

pub type RuntimeHooks(host_node) {
  RuntimeHooks(
    mount_child: fn(
      RenderScope(host_node),
      ChildSpec(Erased),
      host_node,
      Option(host_node),
      Option(HydrationCursor(host_node)),
    ) -> MountedNode(host_node),
    patch_child: fn(
      RenderScope(host_node),
      MountedNode(host_node),
      Instance(host_node),
      ChildSpec(Erased),
      host_node,
      Option(host_node),
    ) -> MountedNode(host_node),
    mount_headless: fn(
      RenderScope(host_node),
      HeadlessSpec(Erased),
      host_node,
      Option(host_node),
      Option(HydrationCursor(host_node)),
    ) -> MountedNode(host_node),
    patch_headless: fn(
      RenderScope(host_node),
      MountedNode(host_node),
      Instance(host_node),
      HeadlessSpec(Erased),
      host_node,
      Option(host_node),
    ) -> MountedNode(host_node),
    dispose_instance: fn(Tree(host_node), Instance(host_node)) -> Nil,
    dispatch_to_instance: fn(Tree(host_node), Instance(host_node), Erased) ->
      Nil,
    dispatch_to_instance_id: fn(Tree(host_node), Int, Erased) -> Nil,
    fail_instance: fn(Tree(host_node), Instance(host_node), String, String) ->
      Nil,
    log_event: fn(Tree(host_node), String, LogKind, String) -> Nil,
    enter: fn(Tree(host_node)) -> Nil,
    leave: fn(Tree(host_node)) -> Nil,
  )
}

/// Browser-only DOM adoption hooks threaded internally through `Tree` without altering `renderer.Host` arity.
pub type HydrationDomHooks(host_node) {
  HydrationDomHooks(
    element_namespace: fn(host_node) -> Namespace,
    get_attr: fn(host_node, String) -> Option(String),
    reconcile_adopted_attrs: fn(
      host_node,
      Namespace,
      String,
      List(Attr),
      List(#(String, String)),
    ) -> Nil,
    capture_dirty_control: fn(host_node, String) -> Nil,
  )
}

/// Checked browser element creation outcome returned by `BrowserOps.create_checked`.
pub type ElementCreation(h) {
  Created(element: h)
  InvalidTag
}

/// Immutable per-element event binding stored on `MountedElement.events`.
pub opaque type ElementEvents(h) {
  NoEvents
  BrowserEvents(
    tree: Tree(h),
    owner: Instance(h),
    handlers: List(EventHandler(Erased)),
  )
  RecordEvents(handlers: List(EventHandler(Erased)), state: EventRecordState(h))
  IndividualEvents(handlers: List(EventHandler(Erased)))
}

/// Per-root browser fast-path ops record (single checked writer + zero-closure live events).
pub type BrowserOps(h) {
  BrowserOps(
    create_checked: fn(Namespace, String) -> ElementCreation(h),
    write_attr: fn(h, String, String, Bool) -> Nil,
    bind_events: fn(h, ElementEvents(h), Bool) -> Nil,
  )
}

/// Per-root browser hydration adoption ops record (single-pass apply + unboxed cursor stepping).
pub type AdoptionOps(h) {
  AdoptionOps(
    try_apply: fn(h, Namespace, String, List(Attr), List(#(String, String))) ->
      Bool,
    first_or_end: fn(h, h) -> h,
    next_or_end: fn(h, h) -> h,
  )
}

// --- Core Runtime & Kernel State Types ---

pub type Tree(host_node) {
  Tree(
    host: Host(host_node),
    container: host_node,
    root_namespace: Namespace,
    opts: MountOptions,
    hooks: RuntimeHooks(host_node),
    hydration_hooks: Option(HydrationDomHooks(host_node)),
    browser_ops: Option(BrowserOps(host_node)),
    adoption_ops: Option(AdoptionOps(host_node)),
    hydrate_node_fn: Option(
      fn(
        RenderScope(host_node),
        Node(Erased),
        host_node,
        Option(host_node),
        HydrationCursor(host_node),
      ) -> MountedNode(host_node),
    ),
    root: Ref(Option(Instance(host_node))),
    instances_by_id: MutMap(Int, Instance(host_node)),
    cmd_instances: MutSet(Instance(host_node)),
    dirty: MutSet(Instance(host_node)),
    subs_dirty: MutSet(Instance(host_node)),
    parked_dirty: MutSet(Instance(host_node)),
    pending_on_change: Vec(PendingOnChange(host_node)),
    scheduled: Ref(Bool),
    flushing: Ref(Bool),
    entered: Ref(Int),
    starts: Vec(fn() -> Nil),
    work: Vec(fn() -> Nil),
    committed: Vec(fn() -> Nil),
    before_commit_mounts: Vec(fn() -> Nil),
    after_commit_mounts: Vec(fn() -> Nil),
    has_head_count: Ref(Int),
    head_dirty: Ref(Bool),
    last_head: Ref(ResolvedHead),
    last_head_sig: Ref(String),
    adopted: Ref(Bool),
    adopted_waiters: Vec(fn() -> Nil),
    deferred_paths: MutSet(String),
    hydrated_state: Option(MutMap(String, Erased)),
    features: MutMap(String, Erased),
    emitted_root: Vec(Erased),
    log_enabled: Bool,
    log: Vec(LogEntry),
    log_seq: Ref(Int),
    shared_rounds: Ref(Int),
    disposed: Ref(Bool),
  )
}

/// Lean mutable JS-backed component instance (single heap object, lazy collections).
pub type Instance(host_node) =
  ffi.Instance(host_node)

/// Bitflag masks on `LuiInstance.flags` (must match `src/lui_ffi.mjs`).
pub const f_is_headless = 1

pub const f_has_head = 2

pub const f_restore = 4

pub const f_dirty = 8

pub const f_rendering = 16

pub const f_disposed = 32

pub const f_parked = 64

pub const f_deferred = 128

pub const f_lazy_subscribed = 256

pub const f_in_id_map = 512

pub const f_parked_self = 1024

pub const f_placeholder = 2048

pub const f_ns_svg = 4096

pub const f_failed = 8192

pub const f_has_last_parts = 16_384

@external(javascript, "../../lui_ffi.mjs", "inst_new")
pub fn inst_new(
  id: Int,
  name: String,
  key: String,
  explicit_path: Option(String),
  path_prefix: Option(String),
  depth: Int,
  is_headless: Bool,
  has_head: Bool,
  restore: Bool,
  parent: Option(Instance(host_node)),
  declarer: Option(Instance(host_node)),
  comp_def: Erased,
  props: Erased,
  on_emit: Option(fn(Erased) -> Option(Erased)),
  slots: List(#(String, Node(Erased))),
  fallback: Option(fn(String) -> Node(Erased)),
  on_failure: Option(fn(String) -> Option(Erased)),
  headless_render: Option(fn(Erased) -> Node(Erased)),
  parent_dom: host_node,
  initial_anchor: Option(host_node),
  state_codec: Option(StateCodec(Erased)),
  mounted_empty: MountedNode(host_node),
) -> Instance(host_node)

@external(javascript, "../../lui_ffi.mjs", "inst_id")
pub fn inst_id(inst: Instance(host_node)) -> Int

@external(javascript, "../../lui_ffi.mjs", "inst_name")
pub fn inst_name(inst: Instance(host_node)) -> String

@external(javascript, "../../lui_ffi.mjs", "inst_depth")
pub fn inst_depth(inst: Instance(host_node)) -> Int

@external(javascript, "../../lui_ffi.mjs", "inst_parent")
pub fn inst_parent(inst: Instance(host_node)) -> Option(Instance(host_node))

@external(javascript, "../../lui_ffi.mjs", "inst_declarer")
pub fn inst_declarer(inst: Instance(host_node)) -> Option(Instance(host_node))

@external(javascript, "../../lui_ffi.mjs", "inst_path")
pub fn inst_path(inst: Instance(host_node)) -> String

@external(javascript, "../../lui_ffi.mjs", "inst_flag")
pub fn inst_flag(inst: Instance(host_node), mask: Int) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_flag")
pub fn inst_set_flag(inst: Instance(host_node), mask: Int, v: Bool) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_is_svg")
pub fn inst_is_svg(inst: Instance(host_node)) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_svg")
pub fn inst_set_svg(inst: Instance(host_node), is_svg: Bool) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_is_failed")
pub fn inst_is_failed(inst: Instance(host_node)) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_failed")
pub fn inst_set_failed(inst: Instance(host_node), reason: String) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_headless_render")
pub fn inst_headless_render(
  inst: Instance(host_node),
) -> Option(fn(Erased) -> Node(Erased))

@external(javascript, "../../lui_ffi.mjs", "inst_update_headless_render")
pub fn inst_update_headless_render(
  inst: Instance(host_node),
  render_fn: fn(Erased) -> Node(Erased),
) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_has_last_parts")
pub fn inst_has_last_parts(inst: Instance(host_node)) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_last_parts_unchecked")
pub fn inst_last_parts_unchecked(inst: Instance(host_node)) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_set_last_parts")
pub fn inst_set_last_parts(inst: Instance(host_node), parts: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_head_subtree_count")
pub fn inst_head_subtree_count(inst: Instance(host_node)) -> Int

@external(javascript, "../../lui_ffi.mjs", "inst_adjust_head_subtree")
pub fn inst_adjust_head_subtree(inst: Instance(host_node), delta: Int) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_comp_def")
pub fn inst_comp_def(inst: Instance(host_node)) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_set_comp_def")
pub fn inst_set_comp_def(inst: Instance(host_node), v: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_props")
pub fn inst_props(inst: Instance(host_node)) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_set_props")
pub fn inst_set_props(inst: Instance(host_node), v: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_model")
pub fn inst_model(inst: Instance(host_node)) -> Erased

@external(javascript, "../../lui_ffi.mjs", "inst_set_model")
pub fn inst_set_model(inst: Instance(host_node), v: Erased) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_on_emit")
pub fn inst_on_emit(
  inst: Instance(host_node),
) -> Option(fn(Erased) -> Option(Erased))

@external(javascript, "../../lui_ffi.mjs", "inst_mounted")
pub fn inst_mounted(inst: Instance(host_node)) -> MountedNode(host_node)

@external(javascript, "../../lui_ffi.mjs", "inst_set_mounted")
pub fn inst_set_mounted(
  inst: Instance(host_node),
  v: MountedNode(host_node),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_parent_dom")
pub fn inst_parent_dom(inst: Instance(host_node)) -> host_node

@external(javascript, "../../lui_ffi.mjs", "inst_set_parent_dom")
pub fn inst_set_parent_dom(inst: Instance(host_node), v: host_node) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_parent_children")
pub fn inst_parent_children(
  inst: Instance(host_node),
) -> Option(Vec(MountedNode(host_node)))

@external(javascript, "../../lui_ffi.mjs", "inst_set_parent_vec")
pub fn inst_set_parent_vec(
  inst: Instance(host_node),
  vec: Vec(MountedNode(host_node)),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_bind_vec")
pub fn inst_bind_vec(
  inst: Instance(host_node),
  vec_opt: Option(Vec(MountedNode(host_node))),
  up_opt: Option(fn() -> Option(host_node)),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_update_callbacks")
pub fn inst_update_callbacks(
  inst: Instance(host_node),
  on_emit: Option(fn(Erased) -> Option(Erased)),
  fallback: Option(fn(String) -> Node(Erased)),
  on_failure: Option(fn(String) -> Option(Erased)),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_extra_opt")
pub fn inst_extra_opt(inst: Instance(host_node), field: String) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_extra_has")
pub fn inst_extra_has(inst: Instance(host_node), field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_set_extra_opt")
pub fn inst_set_extra_opt(
  inst: Instance(host_node),
  field: String,
  v: Option(a),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_has_coll")
pub fn inst_has_coll(inst: Instance(host_node), field: String) -> Bool

@external(javascript, "../../lui_ffi.mjs", "inst_map_or_new")
pub fn inst_map_or_new(
  inst: Instance(host_node),
  field: String,
) -> MutMap(String, a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_get")
pub fn inst_map_get(
  inst: Instance(host_node),
  field: String,
  key: String,
) -> Option(a)

@external(javascript, "../../lui_ffi.mjs", "inst_map_delete")
pub fn inst_map_delete(
  inst: Instance(host_node),
  field: String,
  key: String,
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_set_or_new")
pub fn inst_set_or_new(inst: Instance(host_node), field: String) -> MutSet(a)

@external(javascript, "../../lui_ffi.mjs", "inst_set_delete")
pub fn inst_set_delete(inst: Instance(host_node), field: String, val: a) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_vec_or_new")
pub fn inst_vec_or_new(inst: Instance(host_node), field: String) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "inst_coll_values_vec")
pub fn inst_coll_values_vec(inst: Instance(host_node), field: String) -> Vec(a)

@external(javascript, "../../lui_ffi.mjs", "inst_clear_coll")
pub fn inst_clear_coll(inst: Instance(host_node), field: String) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_set_slots_list")
pub fn inst_set_slots_list(
  inst: Instance(host_node),
  slots: List(#(String, Node(Erased))),
) -> Nil

@external(javascript, "../../lui_ffi.mjs", "inst_get_slot")
pub fn inst_get_slot(
  inst: Instance(host_node),
  name: String,
  empty_node: Node(Erased),
) -> Node(Erased)

pub type PendingOnChange(host_node) {
  PendingOnChange(
    reader: Instance(host_node),
    on_change: fn(Erased) -> Option(Erased),
    value: Erased,
  )
}

pub type ActiveMount(host_node) =
  mount_engine.ActiveMount(host_node)

pub type SlotOutletState(host_node) {
  SlotOutletState(
    id: Int,
    name: String,
    owner: Instance(host_node),
    tree_parent: Instance(host_node),
    path_prefix: String,
    namespace: Namespace,
    inner: Ref(MountedNode(host_node)),
    last_vnode: Ref(Node(Erased)),
    parent_dom: Ref(host_node),
    parent_children: Ref(Option(Vec(MountedNode(host_node)))),
    parent_anchor_up: Ref(Option(fn() -> Option(host_node))),
    disposed: Ref(Bool),
  )
}

pub type KeptEntry(host_node) =
  keep_alive_engine.KeptEntry(
    Instance(host_node),
    host_node,
    MountedNode(host_node),
  )

pub type HydrationCursor(host_node) {
  HydrationCursor(
    parent_dom: host_node,
    current: Ref(Option(host_node)),
    preserve_foreign: Bool,
  )
  BrowserHydrationCursor(
    parent_dom: host_node,
    current: Ref(host_node),
    preserve_foreign: Bool,
    adoption: AdoptionOps(host_node),
  )
}

pub fn make_hydration_cursor(
  host: Host(host_node),
  adoption_ops: Option(AdoptionOps(host_node)),
  parent_dom: host_node,
  preserve_foreign: Bool,
) -> HydrationCursor(host_node) {
  case adoption_ops {
    Some(adoption) ->
      BrowserHydrationCursor(
        parent_dom: parent_dom,
        current: ffi.new_ref(adoption.first_or_end(parent_dom, parent_dom)),
        preserve_foreign: preserve_foreign,
        adoption: adoption,
      )
    None ->
      HydrationCursor(
        parent_dom: parent_dom,
        current: ffi.new_ref(host.first_child(parent_dom)),
        preserve_foreign: preserve_foreign,
      )
  }
}

pub fn cursor_current_opt(
  cursor: HydrationCursor(host_node),
) -> Option(host_node) {
  case cursor {
    HydrationCursor(current: current, ..) -> ffi.get_ref(current)
    BrowserHydrationCursor(parent_dom: parent_dom, current: current, ..) -> {
      let cur = ffi.get_ref(current)
      case ffi.identical(cur, parent_dom) {
        True -> None
        False -> Some(cur)
      }
    }
  }
}

/// Render context threading through VDOM mounting/patching.
/// Separates `dispatch_scope` (the component whose `view` created the VNodes)
/// from `tree_parent` (the structural component ancestor in the mounted tree,
/// which differs inside a `SlotOutlet`).
pub type RenderScope(host_node) {
  RenderScope(
    tree: Tree(host_node),
    dispatch_scope: Instance(host_node),
    tree_parent: Instance(host_node),
    path_prefix: Option(String),
    namespace: Namespace,
  )
}

pub fn scope_path_prefix(scope: RenderScope(host_node)) -> String {
  case scope.path_prefix {
    Some(p) -> p
    None -> inst_path(scope.tree_parent)
  }
}

pub fn ensure_in_id_map(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case inst_flag(inst, f_in_id_map) {
    True -> Nil
    False -> {
      inst_set_flag(inst, f_in_id_map, True)
      ffi.map_set(tree.instances_by_id, inst_id(inst), inst)
    }
  }
}

/// Labelled element key avoiding V8's 76B `Some[0]` elements backing array while
/// preserving `Keyed("") != NoKey`.
pub opaque type ElementKey {
  NoKey
  Keyed(value: String)
}

fn option_to_element_key(key: Option(String)) -> ElementKey {
  case key {
    None -> NoKey
    Some(value) -> Keyed(value: value)
  }
}

fn element_keys_equal(
  mounted_key: ElementKey,
  vnode_key: Option(String),
) -> Bool {
  case mounted_key, vnode_key {
    NoKey, None -> True
    Keyed(ok), Some(nk) -> ok == nk
    NoKey, Some(_) -> False
    Keyed(_), None -> False
  }
}

pub type EventRecordState(host_node) =
  Ref(#(Instance(host_node), List(EventHandler(Erased))))

pub type MountedNode(host_node) {
  MountedEmpty
  MountedText(dom: host_node, content: String)
  MountedElement(
    dom: host_node,
    tag: String,
    namespace: Namespace,
    key: ElementKey,
    class_name: String,
    attrs: List(Attr),
    styles: List(#(String, String)),
    events: ElementEvents(host_node),
    active_mounts: Option(Vec(ActiveMount(host_node))),
    refs: List(String),
    ref_owner: Instance(host_node),
    children: Vec(MountedNode(host_node)),
    live: Int,
  )
  MountedFragment(children: Vec(MountedNode(host_node)), live: Int)
  MountedLazy(
    key: String,
    arg1: Erased,
    arg2: Erased,
    arg3: Erased,
    arity: Int,
    inner: MountedNode(host_node),
    live: Int,
  )
  MountedChild(
    key: String,
    comp_name: String,
    impl_token: Int,
    instance: Instance(host_node),
  )
  MountedHeadless(key: String, comp_name: String, instance: Instance(host_node))
  MountedSlotOutlet(outlet: SlotOutletState(host_node))
  MountedKeepAlive(
    key: String,
    policy: KeepAlivePolicy,
    owner: Instance(host_node),
    inner: Ref(MountedNode(host_node)),
  )
}

// --- Path, Namespace & Key Helpers ---

pub fn child_spec_token(spec: ChildSpec(Erased)) -> Int {
  case spec.kind {
    NormalChild(_) | LazyChild(_) | FeatureChild(_) -> 0
    ProvidedSyncFeature(token, _) -> token
    ProvidedLazyFeature(token, _) -> token
  }
}

pub fn same_namespace(a: Namespace, b: Namespace) -> Bool {
  case a, b {
    Html, Html -> True
    Svg, Svg -> True
    Html, Svg -> False
    Svg, Html -> False
  }
}

fn string_list_contains(items: List(String), target: String) -> Bool {
  case items {
    [] -> False
    [first, ..rest] ->
      case first == target {
        True -> True
        False -> string_list_contains(rest, target)
      }
  }
}

pub fn resolve_element_namespace(
  parent_ns: Namespace,
  tag: String,
) -> Namespace {
  case parent_ns {
    Svg -> Svg
    Html ->
      case tag == "svg" || view.is_svg_tag(tag) {
        True -> Svg
        False -> Html
      }
  }
}

pub fn child_namespace_for(el_ns: Namespace, tag: String) -> Namespace {
  case el_ns {
    Svg ->
      case tag == "foreignObject" {
        True -> Html
        False -> Svg
      }
    Html -> Html
  }
}

pub fn is_html_custom_element(ns: Namespace, tag: String) -> Bool {
  case ns {
    Html -> string.contains(tag, "-")
    Svg -> False
  }
}

pub fn escape_segment(segment: String) -> String {
  ffi.escape_path_segment(segment)
}

pub fn child_segment(name: String, key: String) -> String {
  ffi.escape_path_segment(name) <> "[" <> ffi.escape_path_segment(key) <> "]"
}

pub fn slot_path_prefix(receiver_path: String, slot_name: String) -> String {
  receiver_path <> "/[" <> ffi.escape_path_segment(slot_name) <> "]"
}

fn is_unkeyed_mounted(node: MountedNode(host_node)) -> Bool {
  case node {
    MountedElement(key: NoKey, ..)
    | MountedText(_, _)
    | MountedEmpty
    | MountedFragment(_, _)
    | MountedLazy("", _, _, _, _, _, _) -> True
    MountedElement(key: Keyed(_), ..)
    | MountedLazy(_, _, _, _, _, _, _)
    | MountedChild(_, _, _, _)
    | MountedHeadless(_, _, _)
    | MountedSlotOutlet(_)
    | MountedKeepAlive(_, _, _, _) -> False
  }
}

fn is_unkeyed_vnode(node: Node(Erased)) -> Bool {
  case node {
    Element(key: None, ..)
    | Text(_)
    | Empty
    | Fragment(_)
    | Lazy("", _, _, _, _, _) -> True
    Element(key: Some(_), ..)
    | Lazy(_, _, _, _, _, _)
    | Child(_)
    | Headless(_)
    | SlotOutlet(_)
    | KeepAlive(_, _, _) -> False
  }
}

/// Zero-allocation structural key equivalence between a mounted node and a VNode.
/// Returns `True` when both are unkeyed OR both have identical key kind, key string,
/// and (for provided features) local implementation token.
fn same_key_kind(old: MountedNode(host_node), new: Node(Erased)) -> Bool {
  case old, new {
    MountedChild(ok, on, ot, _), Child(spec) ->
      ok == spec.key
      && on == spec.component_name
      && ot == child_spec_token(spec)
    MountedHeadless(ok, on, _), Headless(spec) ->
      ok == spec.key && on == spec.component_name
    MountedElement(key: Keyed(ok), ..), Element(key: Some(nk), ..) -> ok == nk
    MountedElement(key: NoKey, ..), Element(key: None, ..) -> True
    MountedLazy(ok, _, _, _, _, _, _), Lazy(nk, _, _, _, _, _) -> ok == nk
    MountedKeepAlive(ok, _, _, _), KeepAlive(nk, _, _) -> ok == nk
    MountedSlotOutlet(outlet), SlotOutlet(name) -> outlet.name == name
    _, _ -> is_unkeyed_mounted(old) && is_unkeyed_vnode(new)
  }
}

/// Zero-allocation keyed-only match for cross-end 4-pointer swaps/reversals.
fn same_keyed_match(old: MountedNode(host_node), new: Node(Erased)) -> Bool {
  case old, new {
    MountedChild(ok, on, ot, _), Child(spec) ->
      ok == spec.key
      && on == spec.component_name
      && ot == child_spec_token(spec)
    MountedHeadless(ok, on, _), Headless(spec) ->
      ok == spec.key && on == spec.component_name
    MountedElement(key: Keyed(ok), ..), Element(key: Some(nk), ..) -> ok == nk
    MountedLazy(ok, _, _, _, _, _, _), Lazy(nk, _, _, _, _, _) ->
      ok != "" && ok == nk
    MountedKeepAlive(ok, _, _, _), KeepAlive(nk, _, _) -> ok == nk
    MountedSlotOutlet(outlet), SlotOutlet(name) -> outlet.name == name
    _, _ -> False
  }
}

pub fn vnode_key(node: Node(Erased)) -> Option(String) {
  case node {
    Element(key: Some(k), ..) -> Some("e:" <> k)
    Element(key: None, ..) | Text(_) | Fragment(_) | Empty -> None
    Child(spec) ->
      case child_spec_token(spec) {
        0 -> Some("c:" <> spec.component_name <> "\u{0000}" <> spec.key)
        tok ->
          Some(
            "c:"
            <> spec.component_name
            <> "\u{0000}"
            <> spec.key
            <> "\u{0000}"
            <> int.to_string(tok),
          )
      }
    Headless(spec) ->
      Some("h:" <> spec.component_name <> "\u{0000}" <> spec.key)
    Lazy(key, _, _, _, _, _) ->
      case key {
        "" -> None
        k -> Some("l:" <> k)
      }
    KeepAlive(key, _, _) -> Some("k:" <> key)
    SlotOutlet(name) -> Some("s:" <> name)
  }
}

pub fn mounted_key(node: MountedNode(host_node)) -> Option(String) {
  case node {
    MountedElement(key: Keyed(k), ..) -> Some("e:" <> k)
    MountedElement(key: NoKey, ..)
    | MountedText(_, _)
    | MountedFragment(_, _)
    | MountedEmpty -> None
    MountedChild(key, comp_name, impl_token, _) ->
      case impl_token {
        0 -> Some("c:" <> comp_name <> "\u{0000}" <> key)
        tok ->
          Some(
            "c:"
            <> comp_name
            <> "\u{0000}"
            <> key
            <> "\u{0000}"
            <> int.to_string(tok),
          )
      }
    MountedHeadless(key, comp_name, _) ->
      Some("h:" <> comp_name <> "\u{0000}" <> key)
    MountedLazy(key, _, _, _, _, _, _) ->
      case key {
        "" -> None
        k -> Some("l:" <> k)
      }
    MountedKeepAlive(key, _, _, _) -> Some("k:" <> key)
    MountedSlotOutlet(outlet) -> Some("s:" <> outlet.name)
  }
}

pub fn mounted_live(node: MountedNode(host_node)) -> Int {
  case node {
    MountedEmpty -> 0
    MountedText(_, _) -> 0
    MountedElement(live: live, ..) -> live
    MountedFragment(_, live) -> live
    MountedLazy(_, _, _, _, _, _, live) -> live
    MountedChild(_, _, _, _) -> 1
    MountedHeadless(_, _, _) -> 1
    MountedSlotOutlet(_) -> 1
    MountedKeepAlive(_, _, _, _) -> 1
  }
}

pub fn normalize_single(node: Node(Erased)) -> Node(Erased) {
  case node {
    Fragment(children) ->
      case view.normalize_children(children) {
        [] -> Empty
        [single] -> single
        many -> Fragment(many)
      }
    Text("") -> Empty
    other -> other
  }
}

// --- DOM Geometry, Anchor Resolution & Movement ---

pub fn first_dom(node: MountedNode(host_node)) -> Option(host_node) {
  case node {
    MountedEmpty -> None
    MountedText(dom, _) -> Some(dom)
    MountedElement(dom: dom, ..) -> Some(dom)
    MountedFragment(children, _) ->
      first_dom_in_vec(children, 0, ffi.vec_length(children))
    MountedLazy(_, _, _, _, _, inner, _) -> first_dom(inner)
    MountedChild(_, _, _, inst) -> first_dom(inst_mounted(inst))
    MountedHeadless(_, _, inst) -> first_dom(inst_mounted(inst))
    MountedSlotOutlet(outlet) -> first_dom(ffi.get_ref(outlet.inner))
    MountedKeepAlive(_, _, _, inner) -> first_dom(ffi.get_ref(inner))
  }
}

fn first_dom_in_vec(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
) -> Option(host_node) {
  case idx >= len {
    True -> None
    False ->
      case first_dom(ffi.vec_get(vec, idx)) {
        Some(d) -> Some(d)
        None -> first_dom_in_vec(vec, idx + 1, len)
      }
  }
}

pub fn last_dom(node: MountedNode(host_node)) -> Option(host_node) {
  case node {
    MountedEmpty -> None
    MountedText(dom, _) -> Some(dom)
    MountedElement(dom: dom, ..) -> Some(dom)
    MountedFragment(children, _) ->
      last_dom_in_vec(children, ffi.vec_length(children) - 1)
    MountedLazy(_, _, _, _, _, inner, _) -> last_dom(inner)
    MountedChild(_, _, _, inst) -> last_dom(inst_mounted(inst))
    MountedHeadless(_, _, inst) -> last_dom(inst_mounted(inst))
    MountedSlotOutlet(outlet) -> last_dom(ffi.get_ref(outlet.inner))
    MountedKeepAlive(_, _, _, inner) -> last_dom(ffi.get_ref(inner))
  }
}

fn last_dom_in_vec(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
) -> Option(host_node) {
  case idx < 0 {
    True -> None
    False ->
      case last_dom(ffi.vec_get(vec, idx)) {
        Some(d) -> Some(d)
        None -> last_dom_in_vec(vec, idx - 1)
      }
  }
}

fn insert_dom(
  host: Host(host_node),
  parent_dom: host_node,
  dom: host_node,
  anchor: Option(host_node),
) -> Nil {
  case anchor {
    None -> host.append_child(parent_dom, dom)
    Some(_) -> host.insert_before(parent_dom, dom, anchor)
  }
}

pub fn move_mounted(
  host: Host(host_node),
  node: MountedNode(host_node),
  target_dom: host_node,
  anchor: Option(host_node),
) -> Nil {
  case node {
    MountedEmpty -> Nil
    MountedText(dom, _) -> insert_dom(host, target_dom, dom, anchor)
    MountedElement(dom: dom, ..) -> insert_dom(host, target_dom, dom, anchor)
    MountedFragment(children, _) ->
      move_vec(host, children, 0, ffi.vec_length(children), target_dom, anchor)
    MountedLazy(_, _, _, _, _, inner, _) ->
      move_mounted(host, inner, target_dom, anchor)
    MountedChild(_, _, _, inst) ->
      move_mounted(host, inst_mounted(inst), target_dom, anchor)
    MountedHeadless(_, _, inst) ->
      move_mounted(host, inst_mounted(inst), target_dom, anchor)
    MountedSlotOutlet(outlet) ->
      move_mounted(host, ffi.get_ref(outlet.inner), target_dom, anchor)
    MountedKeepAlive(_, _, _, inner) ->
      move_mounted(host, ffi.get_ref(inner), target_dom, anchor)
  }
}

fn move_vec(
  host: Host(host_node),
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target_dom: host_node,
  anchor: Option(host_node),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      move_mounted(host, ffi.vec_get(vec, idx), target_dom, anchor)
      move_vec(host, vec, idx + 1, len, target_dom, anchor)
    }
  }
}

pub fn remove_mounted_dom(
  host: Host(host_node),
  node: MountedNode(host_node),
  parent_dom: host_node,
) -> Nil {
  case node {
    MountedEmpty -> Nil
    MountedText(dom, _) -> host.remove_node(parent_dom, dom)
    MountedElement(dom: dom, ..) -> host.remove_node(parent_dom, dom)
    MountedFragment(children, _) ->
      remove_vec_dom(host, children, 0, ffi.vec_length(children), parent_dom)
    MountedLazy(_, _, _, _, _, inner, _) ->
      remove_mounted_dom(host, inner, parent_dom)
    MountedChild(_, _, _, inst) ->
      remove_mounted_dom(host, inst_mounted(inst), parent_dom)
    MountedHeadless(_, _, inst) ->
      remove_mounted_dom(host, inst_mounted(inst), parent_dom)
    MountedSlotOutlet(outlet) ->
      remove_mounted_dom(host, ffi.get_ref(outlet.inner), parent_dom)
    MountedKeepAlive(_, _, _, inner) ->
      remove_mounted_dom(host, ffi.get_ref(inner), parent_dom)
  }
}

fn remove_vec_dom(
  host: Host(host_node),
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  parent_dom: host_node,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      remove_mounted_dom(host, ffi.vec_get(vec, idx), parent_dom)
      remove_vec_dom(host, vec, idx + 1, len, parent_dom)
    }
  }
}

fn call_up_opt(up: Option(fn() -> Option(host_node))) -> Option(host_node) {
  case up {
    Some(f) -> f()
    None -> None
  }
}

/// Resolve the DOM anchor immediately following `inst` when `inst` re-renders itself.
/// O(1) fast path via `next_sibling(last_dom)` when non-empty; walks parent child vec
/// only when `inst` currently renders 0 DOM nodes (`Empty` -> non-`Empty`).
pub fn resolve_anchor_after_instance(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Option(host_node) {
  case last_dom(inst_mounted(inst)) {
    Some(d) -> tree.host.next_sibling(d)
    None ->
      case inst_parent_children(inst) {
        Some(vec) ->
          anchor_after_instance_in_vec(
            vec,
            inst_id(inst),
            inst_extra_opt(inst, "parentAnchorUp"),
          )
        None ->
          case inst_extra_opt(inst, "parentAnchorUp") {
            Some(up) -> up()
            None -> inst_extra_opt(inst, "parentAnchor")
          }
      }
  }
}

pub fn resolve_anchor_after_outlet(
  tree: Tree(host_node),
  outlet: SlotOutletState(host_node),
) -> Option(host_node) {
  case last_dom(ffi.get_ref(outlet.inner)) {
    Some(d) -> tree.host.next_sibling(d)
    None ->
      case ffi.get_ref(outlet.parent_children) {
        Some(vec) ->
          anchor_after_outlet_in_vec(
            vec,
            outlet.id,
            ffi.get_ref(outlet.parent_anchor_up),
          )
        None -> call_up_opt(ffi.get_ref(outlet.parent_anchor_up))
      }
  }
}

fn anchor_after_instance_in_vec(
  vec: Vec(MountedNode(host_node)),
  inst_id_val: Int,
  up: Option(fn() -> Option(host_node)),
) -> Option(host_node) {
  let len = ffi.vec_length(vec)
  case find_instance_index(vec, 0, len, inst_id_val) {
    -1 -> call_up_opt(up)
    idx ->
      case first_dom_in_vec(vec, idx + 1, len) {
        Some(d) -> Some(d)
        None -> call_up_opt(up)
      }
  }
}

fn find_instance_index(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target_id: Int,
) -> Int {
  case idx >= len {
    True -> -1
    False ->
      case contains_instance(ffi.vec_get(vec, idx), target_id) {
        True -> idx
        False -> find_instance_index(vec, idx + 1, len, target_id)
      }
  }
}

fn contains_instance(node: MountedNode(host_node), target_id: Int) -> Bool {
  case node {
    MountedChild(_, _, _, inst) -> inst_id(inst) == target_id
    MountedHeadless(_, _, inst) -> inst_id(inst) == target_id
    MountedLazy(_, _, _, _, _, inner, _) -> contains_instance(inner, target_id)
    MountedKeepAlive(_, _, _, inner) ->
      contains_instance(ffi.get_ref(inner), target_id)
    MountedFragment(children, _) ->
      find_instance_index(children, 0, ffi.vec_length(children), target_id)
      != -1
    MountedEmpty
    | MountedText(_, _)
    | MountedElement(..)
    | MountedSlotOutlet(_) -> False
  }
}

fn anchor_after_outlet_in_vec(
  vec: Vec(MountedNode(host_node)),
  outlet_id: Int,
  up: Option(fn() -> Option(host_node)),
) -> Option(host_node) {
  let len = ffi.vec_length(vec)
  case find_outlet_index(vec, 0, len, outlet_id) {
    -1 -> call_up_opt(up)
    idx ->
      case first_dom_in_vec(vec, idx + 1, len) {
        Some(d) -> Some(d)
        None -> call_up_opt(up)
      }
  }
}

fn find_outlet_index(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target_id: Int,
) -> Int {
  case idx >= len {
    True -> -1
    False ->
      case contains_outlet(ffi.vec_get(vec, idx), target_id) {
        True -> idx
        False -> find_outlet_index(vec, idx + 1, len, target_id)
      }
  }
}

fn contains_outlet(node: MountedNode(host_node), target_id: Int) -> Bool {
  case node {
    MountedSlotOutlet(outlet) -> outlet.id == target_id
    MountedLazy(_, _, _, _, _, inner, _) -> contains_outlet(inner, target_id)
    MountedKeepAlive(_, _, _, inner) ->
      contains_outlet(ffi.get_ref(inner), target_id)
    MountedFragment(children, _) ->
      find_outlet_index(children, 0, ffi.vec_length(children), target_id) != -1
    _ -> False
  }
}

/// Rebind `parent_children` and `parent_anchor_up` on live top-level boundary nodes
/// (Child, Headless, SlotOutlet) inside a container `Vec`. Skips in O(1) when `live == 0`.
pub fn rebind_parent_vec(
  node: MountedNode(host_node),
  vec: Vec(MountedNode(host_node)),
  up: Option(fn() -> Option(host_node)),
) -> Nil {
  case node {
    MountedChild(_, _, _, inst) ->
      case up {
        None -> inst_set_parent_vec(inst, vec)
        Some(_) -> inst_bind_vec(inst, Some(vec), up)
      }
    MountedHeadless(_, _, inst) ->
      case up {
        None -> inst_set_parent_vec(inst, vec)
        Some(_) -> inst_bind_vec(inst, Some(vec), up)
      }
    MountedSlotOutlet(outlet) -> {
      ffi.set_ref(outlet.parent_children, Some(vec))
      ffi.set_ref(outlet.parent_anchor_up, up)
    }
    MountedLazy(_, _, _, _, _, inner, live) ->
      case live > 0 {
        True -> rebind_parent_vec(inner, vec, up)
        False -> Nil
      }
    MountedKeepAlive(_, _, _, inner) ->
      rebind_parent_vec(ffi.get_ref(inner), vec, up)
    MountedFragment(children, live) ->
      case live > 0 {
        True -> {
          let frag_up =
            Some(fn() {
              let len = ffi.vec_length(vec)
              case find_same_node_index(vec, 0, len, node) {
                -1 -> call_up_opt(up)
                idx ->
                  case first_dom_in_vec(vec, idx + 1, len) {
                    Some(d) -> Some(d)
                    None -> call_up_opt(up)
                  }
              }
            })
          rebind_vec_children(children, 0, ffi.vec_length(children), frag_up)
        }
        False -> Nil
      }
    MountedEmpty | MountedText(_, _) | MountedElement(..) -> Nil
  }
}

fn find_same_node_index(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target: MountedNode(host_node),
) -> Int {
  case idx >= len {
    True -> -1
    False ->
      case ffi.identical(ffi.vec_get(vec, idx), target) {
        True -> idx
        False -> find_same_node_index(vec, idx + 1, len, target)
      }
  }
}

fn rebind_vec_children(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  up: Option(fn() -> Option(host_node)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      rebind_parent_vec(ffi.vec_get(vec, idx), vec, up)
      rebind_vec_children(vec, idx + 1, len, up)
    }
  }
}

// --- Attributes, Properties, Styles & Refs ---

fn apply_initial_attrs(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  attrs: List(Attr),
  ref_owner: Instance(host_node),
) -> #(List(String), Bool) {
  case tree.browser_ops {
    Some(ops) ->
      apply_initial_attrs_browser(ops, dom, attrs, ref_owner, [], False)
    None ->
      apply_initial_attrs_generic(
        tree.host,
        dom,
        el_ns,
        attrs,
        ref_owner,
        [],
        False,
      )
  }
}

fn apply_initial_attrs_browser(
  ops: BrowserOps(host_node),
  dom: host_node,
  attrs: List(Attr),
  ref_owner: Instance(host_node),
  refs_rev: List(String),
  has_prop: Bool,
) -> #(List(String), Bool) {
  case attrs {
    [] ->
      case refs_rev {
        [] -> #([], has_prop)
        _ -> #(list.reverse(refs_rev), has_prop)
      }
    [Attribute(name, value), ..rest] -> {
      ops.write_attr(dom, name, value, False)
      apply_initial_attrs_browser(ops, dom, rest, ref_owner, refs_rev, has_prop)
    }
    [Property(_, _), ..rest] ->
      // Properties are applied after children mount (critical for <select> / controlled controls).
      apply_initial_attrs_browser(ops, dom, rest, ref_owner, refs_rev, True)
    [RefKey(name), ..rest] -> {
      ffi.map_set(inst_map_or_new(ref_owner, "refs"), name, dom)
      apply_initial_attrs_browser(
        ops,
        dom,
        rest,
        ref_owner,
        [name, ..refs_rev],
        has_prop,
      )
    }
  }
}

fn apply_initial_attrs_generic(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  attrs: List(Attr),
  ref_owner: Instance(host_node),
  refs_rev: List(String),
  has_prop: Bool,
) -> #(List(String), Bool) {
  case attrs {
    [] ->
      case refs_rev {
        [] -> #([], has_prop)
        _ -> #(list.reverse(refs_rev), has_prop)
      }
    [Attribute(name, value), ..rest] -> {
      case
        !attribute.valid_attribute_name(el_ns, name)
        || { attribute.url_attribute(el_ns, name) && ffi.is_blocked_url(value) }
      {
        True -> Nil
        False -> host.set_attr(dom, name, value)
      }
      apply_initial_attrs_generic(
        host,
        dom,
        el_ns,
        rest,
        ref_owner,
        refs_rev,
        has_prop,
      )
    }
    [Property(_, _), ..rest] ->
      // Properties are applied after children mount (critical for <select> / controlled controls).
      apply_initial_attrs_generic(
        host,
        dom,
        el_ns,
        rest,
        ref_owner,
        refs_rev,
        True,
      )
    [RefKey(name), ..rest] -> {
      ffi.map_set(inst_map_or_new(ref_owner, "refs"), name, dom)
      apply_initial_attrs_generic(
        host,
        dom,
        el_ns,
        rest,
        ref_owner,
        [name, ..refs_rev],
        has_prop,
      )
    }
  }
}

fn apply_initial_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  attrs: List(Attr),
) -> Nil {
  case attrs {
    [] -> Nil
    [Property(name, value), ..rest] -> {
      set_safe_prop(host, dom, el_ns, name, value, False)
      apply_initial_props(host, dom, el_ns, rest)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      apply_initial_props(host, dom, el_ns, rest)
  }
}

fn set_safe_prop(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  name: String,
  value: PropValue,
  had_old: Bool,
) -> Nil {
  case value {
    StringProp(s) ->
      case attribute.url_attribute(el_ns, name) && ffi.is_blocked_url(s) {
        True ->
          case had_old {
            True -> host.remove_prop(dom, name)
            False -> Nil
          }
        False -> host.set_prop(dom, name, value)
      }
    _ -> host.set_prop(dom, name, value)
  }
}

fn set_safe_attr(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  name: String,
  value: String,
  had_old: Bool,
) -> Nil {
  case attribute.valid_attribute_name(el_ns, name) {
    False -> Nil
    True ->
      case attribute.url_attribute(el_ns, name) && ffi.is_blocked_url(value) {
        True ->
          case had_old {
            True -> host.remove_attr(dom, name)
            False -> Nil
          }
        False -> host.set_attr(dom, name, value)
      }
  }
}

fn write_runtime_attr(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  name: String,
  value: String,
  had_old: Bool,
) -> Nil {
  case tree.browser_ops {
    Some(ops) -> ops.write_attr(dom, name, value, had_old)
    None -> set_safe_attr(tree.host, dom, el_ns, name, value, had_old)
  }
}

fn remove_runtime_attr(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  name: String,
) -> Nil {
  case tree.browser_ops {
    Some(_) -> tree.host.remove_attr(dom, name)
    None ->
      case attribute.valid_attribute_name(el_ns, name) {
        True -> tree.host.remove_attr(dom, name)
        False -> Nil
      }
  }
}

fn same_attr_names_only(old_attrs: List(Attr), new_attrs: List(Attr)) -> Bool {
  case old_attrs, new_attrs {
    [], [] -> True
    [Attribute(on, _), ..or], [Attribute(nn, _), ..nr] if on == nn ->
      same_attr_names_only(or, nr)
    _, _ -> False
  }
}

fn patch_attrs_in_order(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case old_attrs, new_attrs {
    [Attribute(_, ov), ..or], [Attribute(nn, nv), ..nr] -> {
      case ov == nv {
        True -> Nil
        False -> write_runtime_attr(tree, dom, el_ns, nn, nv, True)
      }
      patch_attrs_in_order(tree, dom, el_ns, or, nr)
    }
    _, _ -> Nil
  }
}

fn has_any_prop(attrs: List(Attr)) -> Bool {
  case attrs {
    [] -> False
    [Property(_, _), ..] -> True
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] -> has_any_prop(rest)
  }
}

fn has_open_prop(attrs: List(Attr)) -> Bool {
  case attrs {
    [] -> False
    [Property("open", _), ..] -> True
    [Property(_, _), ..rest]
    | [Attribute(_, _), ..rest]
    | [RefKey(_), ..rest] -> has_open_prop(rest)
  }
}

fn patch_attrs_and_refs(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  old_refs: List(String),
  ref_owner: Instance(host_node),
) -> #(List(String), Bool) {
  case old_attrs, new_attrs {
    [], [] -> #([], False)
    [Attribute(on, ov)], [Attribute(nn, nv)] -> {
      case on == nn {
        True ->
          case ov == nv {
            True -> Nil
            False -> write_runtime_attr(tree, dom, el_ns, nn, nv, True)
          }
        False -> {
          remove_runtime_attr(tree, dom, el_ns, on)
          write_runtime_attr(tree, dom, el_ns, nn, nv, False)
        }
      }
      #([], False)
    }
    _, _ ->
      patch_attrs_general(
        tree,
        dom,
        el_ns,
        old_attrs,
        new_attrs,
        old_refs,
        ref_owner,
      )
  }
}

fn patch_attrs_general(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  old_refs: List(String),
  ref_owner: Instance(host_node),
) -> #(List(String), Bool) {
  case ffi.identical(old_attrs, new_attrs) {
    True -> #(old_refs, has_any_prop(old_attrs))
    False ->
      case old_refs {
        [] ->
          case same_attr_names_only(old_attrs, new_attrs) {
            True -> {
              patch_attrs_in_order(tree, dom, el_ns, old_attrs, new_attrs)
              #([], False)
            }
            False ->
              patch_attrs_diff(
                tree,
                dom,
                el_ns,
                old_attrs,
                new_attrs,
                old_refs,
                ref_owner,
              )
          }
        _ ->
          patch_attrs_diff(
            tree,
            dom,
            el_ns,
            old_attrs,
            new_attrs,
            old_refs,
            ref_owner,
          )
      }
  }
}

fn patch_attrs_diff(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  old_refs: List(String),
  ref_owner: Instance(host_node),
) -> #(List(String), Bool) {
  let old_has_prop =
    remove_missing_attrs(tree, dom, el_ns, old_attrs, new_attrs, False)
  let #(new_refs, new_has_prop) =
    set_changed_attrs(tree, dom, el_ns, old_attrs, new_attrs, [], False)
  let final_refs = case old_refs, new_refs {
    [], [] -> []
    _, _ -> {
      patch_refs(dom, old_refs, new_refs, ref_owner)
      new_refs
    }
  }
  #(final_refs, old_has_prop || new_has_prop)
}

fn remove_missing_attrs(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  has_prop: Bool,
) -> Bool {
  case old_attrs {
    [] -> has_prop
    [Attribute(name, _), ..rest] -> {
      case find_attr_value(new_attrs, name) {
        None -> remove_runtime_attr(tree, dom, el_ns, name)
        Some(_) -> Nil
      }
      remove_missing_attrs(tree, dom, el_ns, rest, new_attrs, has_prop)
    }
    [Property(_, _), ..rest] ->
      remove_missing_attrs(tree, dom, el_ns, rest, new_attrs, True)
    [RefKey(_), ..rest] ->
      remove_missing_attrs(tree, dom, el_ns, rest, new_attrs, has_prop)
  }
}

fn set_changed_attrs(
  tree: Tree(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  refs_rev: List(String),
  has_prop: Bool,
) -> #(List(String), Bool) {
  case new_attrs {
    [] ->
      case refs_rev {
        [] -> #([], has_prop)
        _ -> #(list.reverse(refs_rev), has_prop)
      }
    [Attribute(name, value), ..rest] -> {
      case find_attr_value(old_attrs, name) {
        Some(old_val) if old_val == value -> Nil
        Some(_) -> write_runtime_attr(tree, dom, el_ns, name, value, True)
        None -> write_runtime_attr(tree, dom, el_ns, name, value, False)
      }
      set_changed_attrs(tree, dom, el_ns, old_attrs, rest, refs_rev, has_prop)
    }
    [Property(_, _), ..rest] ->
      set_changed_attrs(tree, dom, el_ns, old_attrs, rest, refs_rev, True)
    [RefKey(name), ..rest] ->
      set_changed_attrs(
        tree,
        dom,
        el_ns,
        old_attrs,
        rest,
        [name, ..refs_rev],
        has_prop,
      )
  }
}

fn find_attr_value(attrs: List(Attr), name: String) -> Option(String) {
  case attrs {
    [] -> None
    [Attribute(n, v), ..] if n == name -> Some(v)
    [_, ..rest] -> find_attr_value(rest, name)
  }
}

fn patch_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case old_attrs, new_attrs {
    [], [] -> Nil
    _, _ ->
      case ffi.identical(old_attrs, new_attrs) && !host.tracks_controlled {
        True -> Nil
        False -> {
          remove_missing_props(host, dom, old_attrs, new_attrs)
          set_changed_props(host, dom, el_ns, old_attrs, new_attrs)
        }
      }
  }
}

fn remove_missing_props(
  host: Host(host_node),
  dom: host_node,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case old_attrs {
    [] -> Nil
    [Property(name, _), ..rest] -> {
      case find_prop_value(new_attrs, name) {
        None -> host.remove_prop(dom, name)
        Some(_) -> Nil
      }
      remove_missing_props(host, dom, rest, new_attrs)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      remove_missing_props(host, dom, rest, new_attrs)
  }
}

fn set_changed_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case new_attrs {
    [] -> Nil
    [Property(name, value), ..rest] -> {
      let force_controlled =
        host.tracks_controlled && renderer.is_controlled_prop(name)
      let old_opt = find_prop_value(old_attrs, name)
      let should_set = case force_controlled {
        True -> True
        False ->
          case old_opt {
            Some(old_val) -> !prop_equal(old_val, value)
            None -> True
          }
      }
      case should_set {
        True ->
          set_safe_prop(host, dom, el_ns, name, value, option.is_some(old_opt))
        False -> Nil
      }
      set_changed_props(host, dom, el_ns, old_attrs, rest)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      set_changed_props(host, dom, el_ns, old_attrs, rest)
  }
}

fn find_prop_value(attrs: List(Attr), name: String) -> Option(PropValue) {
  case attrs {
    [] -> None
    [Property(n, v), ..] if n == name -> Some(v)
    [_, ..rest] -> find_prop_value(rest, name)
  }
}

fn prop_equal(a: PropValue, b: PropValue) -> Bool {
  ffi.fast_equal(a, b)
}

fn patch_refs(
  dom: host_node,
  old_refs: List(String),
  new_refs: List(String),
  ref_owner: Instance(host_node),
) -> Nil {
  list.each(old_refs, fn(name) {
    case string_list_contains(new_refs, name) {
      True -> Nil
      False ->
        case inst_map_get(ref_owner, "refs", name) {
          Some(existing) ->
            case ffi.identical(existing, dom) {
              True -> inst_map_delete(ref_owner, "refs", name)
              False -> Nil
            }
          None -> Nil
        }
    }
  })
  list.each(new_refs, fn(name) {
    ffi.map_set(inst_map_or_new(ref_owner, "refs"), name, dom)
  })
}

fn remove_all_refs(
  dom: host_node,
  refs: List(String),
  ref_owner: Instance(host_node),
) -> Nil {
  list.each(refs, fn(name) {
    case inst_map_get(ref_owner, "refs", name) {
      Some(existing) ->
        case ffi.identical(existing, dom) {
          True -> inst_map_delete(ref_owner, "refs", name)
          False -> Nil
        }
      None -> Nil
    }
  })
}

fn apply_initial_styles(
  tree: Tree(host_node),
  dom: host_node,
  styles: List(#(String, String)),
) -> Nil {
  case tree.browser_ops {
    Some(_) -> apply_initial_styles_browser(tree.host, dom, styles)
    None -> apply_initial_styles_generic(tree.host, dom, styles)
  }
}

fn apply_initial_styles_browser(
  host: Host(host_node),
  dom: host_node,
  styles: List(#(String, String)),
) -> Nil {
  case styles {
    [] -> Nil
    [#(name, value), ..rest] -> {
      host.set_style(dom, name, value)
      apply_initial_styles_browser(host, dom, rest)
    }
  }
}

fn apply_initial_styles_generic(
  host: Host(host_node),
  dom: host_node,
  styles: List(#(String, String)),
) -> Nil {
  case styles {
    [] -> Nil
    [#(name, value), ..rest] -> {
      case attribute.valid_style_name(name) {
        True -> host.set_style(dom, name, value)
        False -> Nil
      }
      apply_initial_styles_generic(host, dom, rest)
    }
  }
}

fn set_runtime_style(
  tree: Tree(host_node),
  dom: host_node,
  name: String,
  value: String,
) -> Nil {
  case tree.browser_ops {
    Some(_) -> tree.host.set_style(dom, name, value)
    None ->
      case attribute.valid_style_name(name) {
        True -> tree.host.set_style(dom, name, value)
        False -> Nil
      }
  }
}

fn remove_runtime_style(
  tree: Tree(host_node),
  dom: host_node,
  name: String,
) -> Nil {
  case tree.browser_ops {
    Some(_) -> tree.host.remove_style(dom, name)
    None ->
      case attribute.valid_style_name(name) {
        True -> tree.host.remove_style(dom, name)
        False -> Nil
      }
  }
}

fn patch_styles(
  tree: Tree(host_node),
  dom: host_node,
  old_styles: List(#(String, String)),
  new_styles: List(#(String, String)),
) -> Nil {
  case old_styles, new_styles {
    [], [] -> Nil
    [#(on, ov)], [#(nn, nv)] ->
      case on == nn {
        True ->
          case ov == nv {
            True -> Nil
            False -> set_runtime_style(tree, dom, nn, nv)
          }
        False -> {
          remove_runtime_style(tree, dom, on)
          set_runtime_style(tree, dom, nn, nv)
        }
      }
    _, _ ->
      case ffi.identical(old_styles, new_styles) {
        True -> Nil
        False -> {
          remove_missing_styles(tree, dom, old_styles, new_styles)
          set_changed_styles(tree, dom, old_styles, new_styles)
        }
      }
  }
}

fn remove_missing_styles(
  tree: Tree(host_node),
  dom: host_node,
  old_styles: List(#(String, String)),
  new_styles: List(#(String, String)),
) -> Nil {
  case old_styles {
    [] -> Nil
    [#(name, _), ..rest] -> {
      case find_style_value(new_styles, name) {
        None -> remove_runtime_style(tree, dom, name)
        Some(_) -> Nil
      }
      remove_missing_styles(tree, dom, rest, new_styles)
    }
  }
}

fn set_changed_styles(
  tree: Tree(host_node),
  dom: host_node,
  old_styles: List(#(String, String)),
  new_styles: List(#(String, String)),
) -> Nil {
  case new_styles {
    [] -> Nil
    [#(name, value), ..rest] -> {
      case find_style_value(old_styles, name) {
        Some(old_val) if old_val == value -> Nil
        _ -> set_runtime_style(tree, dom, name, value)
      }
      set_changed_styles(tree, dom, old_styles, rest)
    }
  }
}

fn find_style_value(
  styles: List(#(String, String)),
  name: String,
) -> Option(String) {
  case styles {
    [] -> None
    [#(n, v), ..] if n == name -> Some(v)
    [_, ..rest] -> find_style_value(rest, name)
  }
}

// --- Events & Headless Part Layering ---

fn event_handler_name(h: EventHandler(Erased)) -> String {
  case h {
    EventHandler(ev, _, _) -> ev
    StaticHandler(ev, _, _) -> ev
    BoundEvent(ev, _, _, _, _) -> ev
  }
}

fn event_handler_options(h: EventHandler(Erased)) -> EventOptions {
  case h {
    EventHandler(_, opts, _) -> opts
    StaticHandler(_, opts, _) -> opts
    BoundEvent(_, opts, _, _, _) -> opts
  }
}

fn merge_event_options(a: EventOptions, b: EventOptions) -> EventOptions {
  EventOptions(
    prevent_default: view.prevent_default_merge(
      a.prevent_default,
      b.prevent_default,
    ),
    capture_pointer: a.capture_pointer || b.capture_pointer,
    drag_data: case a.drag_data {
      [] -> b.drag_data
      _ -> list.append(a.drag_data, b.drag_data)
    },
    effect_allowed: case a.effect_allowed {
      "" -> b.effect_allowed
      _ -> a.effect_allowed
    },
    drop_accepts: case a.drop_accepts {
      [] -> b.drop_accepts
      _ -> list.append(a.drop_accepts, b.drop_accepts)
    },
    drop_effect: case a.drop_effect {
      "" -> b.drop_effect
      _ -> a.drop_effect
    },
  )
}

type RankedHandler {
  RankedHandler(
    is_consumer: Int,
    neg_depth: Int,
    order: Int,
    handler: EventHandler(Erased),
  )
}

/// Sort handlers so BoundEvents fire deepest `owner_depth` first, consumer handlers last.
fn sort_handlers_by_layer(
  handlers: List(EventHandler(Erased)),
) -> List(EventHandler(Erased)) {
  case handlers {
    [] -> []
    [_] -> handlers
    _ -> {
      let vec = ffi.vec_new()
      push_ranked_handlers(handlers, 0, vec)
      ffi.vec_sort_by(vec, fn(a, b) {
        case a.is_consumer != b.is_consumer {
          True -> a.is_consumer - b.is_consumer
          False ->
            case a.neg_depth != b.neg_depth {
              True -> a.neg_depth - b.neg_depth
              False -> a.order - b.order
            }
        }
      })
      extract_ranked_handlers(vec, ffi.vec_length(vec) - 1, [])
    }
  }
}

fn push_ranked_handlers(
  handlers: List(EventHandler(Erased)),
  idx: Int,
  vec: Vec(RankedHandler),
) -> Nil {
  case handlers {
    [] -> Nil
    [h, ..rest] -> {
      let ranked = case h {
        BoundEvent(_, _, _, depth, _) ->
          RankedHandler(
            is_consumer: 0,
            neg_depth: 0 - depth,
            order: idx,
            handler: h,
          )
        _ -> RankedHandler(is_consumer: 1, neg_depth: 0, order: idx, handler: h)
      }
      ffi.vec_push(vec, ranked)
      push_ranked_handlers(rest, idx + 1, vec)
    }
  }
}

fn extract_ranked_handlers(
  vec: Vec(RankedHandler),
  idx: Int,
  acc: List(EventHandler(Erased)),
) -> List(EventHandler(Erased)) {
  case idx < 0 {
    True -> acc
    False ->
      extract_ranked_handlers(vec, idx - 1, [
        ffi.vec_get(vec, idx).handler,
        ..acc
      ])
  }
}

fn is_direct_event_name(name: String) -> Bool {
  case name {
    "focus"
    | "blur"
    | "scroll"
    | "load"
    | "error"
    | "mouseenter"
    | "mouseleave"
    | "pointerenter"
    | "pointerleave"
    | "toggle"
    | "close"
    | "cancel" -> True
    _ -> False
  }
}

fn has_direct_event(events: List(EventHandler(Erased))) -> Bool {
  case events {
    [] -> False
    [h, ..rest] ->
      case is_direct_event_name(event_handler_name(h)) {
        True -> True
        False -> has_direct_event(rest)
      }
  }
}

fn dispatch_handlers(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  handlers: List(EventHandler(Erased)),
  payload: EventPayload,
) -> EventDispatchResult {
  tree.hooks.enter(tree)
  ffi.try_finally(
    fn() {
      dispatch_handlers_loop(
        tree,
        dispatch_scope,
        handlers,
        payload,
        False,
        NeverPrevent,
        False,
      )
    },
    fn() { tree.hooks.leave(tree) },
  )
}

fn invoke_event_handler(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  h: EventHandler(Erased),
  payload: EventPayload,
) -> Bool {
  case h {
    StaticHandler(_, _, msg) -> {
      tree.hooks.dispatch_to_instance(tree, dispatch_scope, msg)
      True
    }
    EventHandler(_, _, f) ->
      case ffi.try_call1(f, payload) {
        Ok(Some(msg)) -> {
          tree.hooks.dispatch_to_instance(tree, dispatch_scope, msg)
          True
        }
        Ok(None) -> False
        Error(err) -> {
          tree.hooks.fail_instance(tree, dispatch_scope, "event", err)
          False
        }
      }
    BoundEvent(_, _, owner_id, _, dispatch_erased) ->
      case ffi.is_static_bound_dispatch(dispatch_erased) {
        True -> {
          tree.hooks.dispatch_to_instance_id(
            tree,
            owner_id,
            ffi.get_static_bound_msg(dispatch_erased),
          )
          True
        }
        False ->
          case ffi.try_call1(dispatch_erased, payload) {
            Ok(Some(msg)) -> {
              tree.hooks.dispatch_to_instance_id(tree, owner_id, msg)
              True
            }
            Ok(None) -> False
            Error(err) -> {
              case ffi.map_get(tree.instances_by_id, owner_id) {
                Some(owner_inst) ->
                  tree.hooks.fail_instance(tree, owner_inst, "event", err)
                None -> Nil
              }
              False
            }
          }
      }
  }
}

fn dispatch_handlers_loop(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  handlers: List(EventHandler(Erased)),
  payload: EventPayload,
  handled: Bool,
  prevent: view.PreventDefault,
  capture_ptr: Bool,
) -> EventDispatchResult {
  case handlers {
    [] ->
      EventDispatchResult(
        handled: handled,
        prevent_default: prevent,
        capture_pointer: capture_ptr,
      )
    [h, ..rest] -> {
      let opts = event_handler_options(h)
      let next_capture = capture_ptr || opts.capture_pointer
      let did_handle = invoke_event_handler(tree, dispatch_scope, h, payload)
      let next_prevent = case opts.prevent_default, did_handle {
        PreventAlways, _ -> view.prevent_default_merge(prevent, PreventAlways)
        PreventOnHandled, True ->
          view.prevent_default_merge(prevent, PreventOnHandled)
        _, _ -> prevent
      }
      dispatch_handlers_loop(
        tree,
        dispatch_scope,
        rest,
        payload,
        handled || did_handle,
        next_prevent,
        next_capture,
      )
    }
  }
}

fn collect_event_names(
  events: List(EventHandler(Erased)),
  acc_rev: List(String),
) -> List(String) {
  case events {
    [] -> list.reverse(acc_rev)
    [h, ..rest] -> {
      let name = event_handler_name(h)
      case string_list_contains(acc_rev, name) {
        True -> collect_event_names(rest, acc_rev)
        False -> collect_event_names(rest, [name, ..acc_rev])
      }
    }
  }
}

fn filter_handlers_for_event(
  events: List(EventHandler(Erased)),
  name: String,
) -> List(EventHandler(Erased)) {
  list.filter(events, fn(h) { event_handler_name(h) == name })
  |> sort_handlers_by_layer
}

fn merged_options_for_event(
  events: List(EventHandler(Erased)),
  name: String,
) -> Option(EventOptions) {
  merged_options_loop(events, name, None)
}

fn merged_options_loop(
  events: List(EventHandler(Erased)),
  name: String,
  acc: Option(EventOptions),
) -> Option(EventOptions) {
  case events {
    [] -> acc
    [h, ..rest] ->
      case event_handler_name(h) == name {
        False -> merged_options_loop(rest, name, acc)
        True -> {
          let opts = event_handler_options(h)
          let next = case acc {
            None -> Some(opts)
            Some(prev) -> Some(merge_event_options(prev, opts))
          }
          merged_options_loop(rest, name, next)
        }
      }
  }
}

const unhandled_event_result =
  EventDispatchResult(
    handled: False,
    prevent_default: NeverPrevent,
    capture_pointer: False,
  )

fn same_event_names(
  old_events: List(EventHandler(Erased)),
  new_events: List(EventHandler(Erased)),
) -> Bool {
  case old_events, new_events {
    [], [] -> True
    [h1], [h2] -> event_handler_name(h1) == event_handler_name(h2)
    [h1, ..r1], [h2, ..r2] ->
      event_handler_name(h1) == event_handler_name(h2)
      && same_event_names(r1, r2)
    _, _ -> False
  }
}

fn dispatch_events_live(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  events: List(EventHandler(Erased)),
  name: String,
  payload: EventPayload,
) -> EventDispatchResult {
  case events {
    [h] ->
      case event_handler_name(h) == name {
        True -> {
          let opts = event_handler_options(h)
          tree.hooks.enter(tree)
          let did =
            ffi.try_finally(
              fn() { invoke_event_handler(tree, dispatch_scope, h, payload) },
              fn() { tree.hooks.leave(tree) },
            )
          let prevent = case opts.prevent_default, did {
            PreventAlways, _ -> PreventAlways
            PreventOnHandled, True -> PreventOnHandled
            _, _ -> NeverPrevent
          }
          EventDispatchResult(
            handled: did,
            prevent_default: prevent,
            capture_pointer: opts.capture_pointer,
          )
        }
        False -> unhandled_event_result
      }
    _ ->
      case filter_handlers_for_event(events, name) {
        [] -> unhandled_event_result
        hs -> dispatch_handlers(tree, dispatch_scope, hs, payload)
      }
  }
}

fn options_for_events_live(
  events: List(EventHandler(Erased)),
  name: String,
) -> Option(EventOptions) {
  case events {
    [StaticHandler(ev_name, opts, _)] ->
      case name == ev_name {
        True -> Some(opts)
        False -> None
      }
    [BoundEvent(ev_name, opts, _, _, _)] ->
      case name == ev_name {
        True -> Some(opts)
        False -> None
      }
    [EventHandler(ev_name, opts, _)] ->
      case name == ev_name {
        True -> Some(opts)
        False -> None
      }
    _ -> merged_options_for_event(events, name)
  }
}

pub fn live_event_names(binding: ElementEvents(h)) -> List(String) {
  case binding {
    BrowserEvents(handlers: handlers, ..) ->
      case handlers {
        [] -> []
        [h] -> ffi.single_event_names(event_handler_name(h))
        _ -> collect_event_names(handlers, [])
      }
    NoEvents | RecordEvents(_, _) | IndividualEvents(_) -> []
  }
}

pub fn live_event_options(
  binding: ElementEvents(h),
  name: String,
) -> Option(EventOptions) {
  case binding {
    BrowserEvents(handlers: handlers, ..) ->
      options_for_events_live(handlers, name)
    NoEvents | RecordEvents(_, _) | IndividualEvents(_) -> None
  }
}

pub fn dispatch_live_event(
  binding: ElementEvents(h),
  name: String,
  payload: EventPayload,
) -> EventDispatchResult {
  case binding {
    BrowserEvents(tree: tree, owner: owner, handlers: handlers) ->
      dispatch_events_live(tree, owner, handlers, name, payload)
    NoEvents | RecordEvents(_, _) | IndividualEvents(_) ->
      unhandled_event_result
  }
}

fn build_host_event_record(
  tree: Tree(host_node),
  ev_ref: EventRecordState(host_node),
  events: List(EventHandler(Erased)),
) -> HostEventRecord {
  let names = case events {
    [h] -> ffi.single_event_names(event_handler_name(h))
    _ -> collect_event_names(events, [])
  }
  HostEventRecord(
    event_names: names,
    dispatch: fn(name, payload) {
      let #(owner, evs) = ffi.get_ref(ev_ref)
      dispatch_events_live(tree, owner, evs, name, payload)
    },
    options_for: fn(name) {
      let #(_, evs) = ffi.get_ref(ev_ref)
      options_for_events_live(evs, name)
    },
  )
}

fn attach_events_to_mounted(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  case events {
    [] -> NoEvents
    _ ->
      case tree.browser_ops {
        Some(ops) -> {
          let binding =
            BrowserEvents(tree: tree, owner: dispatch_scope, handlers: events)
          ops.bind_events(dom, binding, True)
          binding
        }
        None ->
          case tree.host.set_event_record {
            Some(set_rec) -> {
              let ev_ref = ffi.new_ref(#(dispatch_scope, events))
              let rec = build_host_event_record(tree, ev_ref, events)
              set_rec(dom, Some(rec), True)
              RecordEvents(handlers: events, state: ev_ref)
            }
            None -> {
              let names = collect_event_names(events, [])
              list.each(names, fn(name) {
                let hs = filter_handlers_for_event(events, name)
                let opts =
                  option.unwrap(
                    merged_options_for_event(events, name),
                    view.default_event_options(),
                  )
                tree.host.set_event(dom, name, opts, fn(payload) {
                  dispatch_handlers(tree, dispatch_scope, hs, payload)
                })
              })
              IndividualEvents(handlers: events)
            }
          }
      }
  }
}

fn patch_events_on_mounted(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  old_binding: ElementEvents(host_node),
  new_events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  case old_binding, new_events {
    NoEvents, [] -> NoEvents
    _, _ ->
      case tree.browser_ops {
        Some(ops) ->
          case new_events {
            [] -> {
              tree.host.clear_events(dom)
              NoEvents
            }
            _ ->
              case old_binding {
                BrowserEvents(owner: old_owner, handlers: old_handlers, ..) ->
                  case
                    ffi.identical(old_owner, dispatch_scope)
                    && ffi.identical(old_handlers, new_events)
                  {
                    True -> old_binding
                    False -> {
                      let binding =
                        BrowserEvents(
                          tree: tree,
                          owner: dispatch_scope,
                          handlers: new_events,
                        )
                      let names_changed =
                        !same_event_names(old_handlers, new_events)
                      ops.bind_events(dom, binding, names_changed)
                      binding
                    }
                  }
                NoEvents | RecordEvents(_, _) | IndividualEvents(_) -> {
                  let binding =
                    BrowserEvents(
                      tree: tree,
                      owner: dispatch_scope,
                      handlers: new_events,
                    )
                  ops.bind_events(dom, binding, True)
                  binding
                }
              }
          }
        None ->
          case tree.host.set_event_record {
            Some(set_rec) ->
              case new_events {
                [] -> {
                  set_rec(dom, None, False)
                  NoEvents
                }
                _ ->
                  case old_binding {
                    RecordEvents(handlers: old_handlers, state: ev_ref) -> {
                      ffi.set_ref(ev_ref, #(dispatch_scope, new_events))
                      case same_event_names(old_handlers, new_events) {
                        True ->
                          RecordEvents(handlers: new_events, state: ev_ref)
                        False -> {
                          let rec =
                            build_host_event_record(tree, ev_ref, new_events)
                          set_rec(dom, Some(rec), False)
                          RecordEvents(handlers: new_events, state: ev_ref)
                        }
                      }
                    }
                    NoEvents | BrowserEvents(..) | IndividualEvents(_) -> {
                      let ev_ref = ffi.new_ref(#(dispatch_scope, new_events))
                      let rec =
                        build_host_event_record(tree, ev_ref, new_events)
                      set_rec(dom, Some(rec), True)
                      RecordEvents(handlers: new_events, state: ev_ref)
                    }
                  }
              }
            None -> {
              let old_events = case old_binding {
                IndividualEvents(handlers) -> handlers
                RecordEvents(handlers, _) -> handlers
                BrowserEvents(handlers: handlers, ..) -> handlers
                NoEvents -> []
              }
              case ffi.identical(old_events, new_events) {
                True -> old_binding
                False -> {
                  let old_names = collect_event_names(old_events, [])
                  let new_names = collect_event_names(new_events, [])
                  list.each(old_names, fn(name) {
                    case string_list_contains(new_names, name) {
                      True -> Nil
                      False -> tree.host.remove_event(dom, name)
                    }
                  })
                  list.each(new_names, fn(name) {
                    let hs = filter_handlers_for_event(new_events, name)
                    let opts =
                      option.unwrap(
                        merged_options_for_event(new_events, name),
                        view.default_event_options(),
                      )
                    tree.host.set_event(dom, name, opts, fn(payload) {
                      dispatch_handlers(tree, dispatch_scope, hs, payload)
                    })
                  })
                  case new_events {
                    [] -> NoEvents
                    _ -> IndividualEvents(handlers: new_events)
                  }
                }
              }
            }
          }
      }
  }
}

// --- Element Mount Hooks (delegated to tree-shakeable `mount_engine`) ---

fn make_mount_env(
  tree: Tree(host_node),
  dispatch_scope: Option(Instance(host_node)),
) -> MountEnv(host_node) {
  MountEnv(
    runs_mounts: tree.host.runs_mounts,
    disposed: tree.disposed,
    before_commit: tree.before_commit_mounts,
    after_commit: tree.after_commit_mounts,
    is_owner_alive: fn(owner_id) {
      case ffi.map_get(tree.instances_by_id, owner_id) {
        Some(owner_inst) -> !inst_flag(owner_inst, f_disposed + f_parked)
        None -> False
      }
    },
    dispatch_to_id: fn(owner_id, msg) {
      tree.hooks.dispatch_to_instance_id(tree, owner_id, msg)
    },
    fail_owner: fn(owner_id, phase, err) {
      case ffi.map_get(tree.instances_by_id, owner_id) {
        Some(owner_inst) ->
          tree.hooks.fail_instance(tree, owner_inst, phase, err)
        None -> Nil
      }
    },
    unpack_hook: fn(raw_hook) {
      let hook: MountHook(Erased) = ffi.unsafe_coerce(raw_hook)
      case hook {
        OwnMount(m) ->
          case dispatch_scope {
            Some(ds) -> {
              ensure_in_id_map(tree, ds)
              #(True, inst_id(ds), inst_depth(ds), m)
            }
            None -> #(True, 0, 0, m)
          }
        BoundMount(owner_id, owner_depth, m) -> #(
          False,
          owner_id,
          owner_depth,
          m,
        )
      }
    },
  )
}

fn attach_mounts(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  mounts: List(MountHook(Erased)),
) -> Option(Vec(ActiveMount(host_node))) {
  case mounts {
    [] -> None
    _ ->
      ffi.call_mount_attach(
        make_mount_env(tree, Some(dispatch_scope)),
        dom,
        ffi.unsafe_coerce(mounts),
      )
  }
}

fn patch_mounts(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  old_mounts: Option(Vec(ActiveMount(host_node))),
  new_mounts: List(MountHook(Erased)),
) -> Option(Vec(ActiveMount(host_node))) {
  case old_mounts, new_mounts {
    None, [] -> None
    _, _ ->
      ffi.call_mount_patch(
        make_mount_env(tree, Some(dispatch_scope)),
        dom,
        old_mounts,
        ffi.unsafe_coerce(new_mounts),
      )
  }
}

fn stop_all_active_mounts(
  vec: Vec(ActiveMount(host_node)),
  _idx: Int,
  _len: Int,
) -> Nil {
  ffi.call_mount_stop_all(vec)
}

fn classify_for_ka(
  node: MountedNode(host_node),
) -> KaNodeKind(Instance(host_node), host_node, MountedNode(host_node)) {
  case node {
    MountedEmpty | MountedText(_, _) -> KaLeaf
    MountedElement(
      active_mounts: active_mounts,
      children: children,
      live: live,
      ..,
    ) -> KaElement(active_mounts: active_mounts, children: children, live: live)
    MountedFragment(children, _) -> KaFragment(children: children)
    MountedChild(_, _, _, inst) | MountedHeadless(_, _, inst) ->
      KaInst(inst: inst, mounted: inst_mounted(inst))
    MountedLazy(_, _, _, _, _, inner, _) -> KaInner(inner: inner)
    MountedKeepAlive(_, _, _, inner) -> KaInner(inner: ffi.get_ref(inner))
    MountedSlotOutlet(outlet) ->
      KaOutlet(
        inner: ffi.get_ref(outlet.inner),
        set_parent_dom: fn(d) { ffi.set_ref(outlet.parent_dom, d) },
        clear_parent_vec: fn() {
          ffi.set_ref(outlet.parent_children, None)
          ffi.set_ref(outlet.parent_anchor_up, None)
        },
      )
  }
}

pub fn make_ka_env(
  tree: Tree(host_node),
) -> KaEnv(Instance(host_node), host_node, MountedNode(host_node)) {
  KaEnv(
    runs_mounts: tree.host.runs_mounts,
    log_enabled: tree.log_enabled,
    has_head_count: tree.has_head_count,
    head_dirty: tree.head_dirty,
    classify: classify_for_ka,
    create_container: tree.host.create_container,
    move_mounted: fn(n, p, a) { move_mounted(tree.host, n, p, a) },
    release_node: fn(n, disp) { release_node(tree, n, disp) },
    restart_mounts: fn(vec) {
      ffi.call_mount_restart_all(make_mount_env(tree, None), vec)
    },
    log_kept: fn(path, key) { tree.hooks.log_event(tree, path, LogKept, key) },
  )
}

// --- Hydration Cursor Helpers ---

pub fn advance_past_comments(
  host: Host(host_node),
  cursor: HydrationCursor(host_node),
) -> Nil {
  case cursor {
    BrowserHydrationCursor(
      parent_dom: parent_dom,
      current: current,
      adoption: adoption,
      ..,
    ) -> {
      let _ =
        advance_browser_to_non_comment(host, adoption, parent_dom, current)
      Nil
    }
    HydrationCursor(parent_dom: parent_dom, current: current, ..) ->
      advance_past_comments_generic(host, parent_dom, current)
  }
}

fn advance_past_comments_generic(
  host: Host(host_node),
  parent_dom: host_node,
  current: Ref(Option(host_node)),
) -> Nil {
  case ffi.get_ref(current) {
    None -> Nil
    Some(node) ->
      case host.node_type(node) {
        CommentNode -> {
          let next = host.next_sibling(node)
          ffi.set_ref(current, next)
          host.remove_node(parent_dom, node)
          advance_past_comments_generic(host, parent_dom, current)
        }
        ElementNode | TextNode | OtherNode -> Nil
      }
  }
}

fn advance_browser_to_non_comment(
  host: Host(host_node),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
) -> host_node {
  advance_browser_comments_loop(
    host,
    adoption,
    parent_dom,
    current,
    ffi.get_ref(current),
  )
}

fn advance_browser_comments_loop(
  host: Host(host_node),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
  node: host_node,
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case host.node_type(node) {
        CommentNode -> {
          let next = adoption.next_or_end(node, parent_dom)
          ffi.set_ref(current, next)
          host.remove_node(parent_dom, node)
          advance_browser_comments_loop(
            host,
            adoption,
            parent_dom,
            current,
            next,
          )
        }
        ElementNode | TextNode | OtherNode -> node
      }
  }
}

pub fn drain_remaining_cursor(
  host: Host(host_node),
  cursor: HydrationCursor(host_node),
) -> Nil {
  case cursor {
    BrowserHydrationCursor(
      parent_dom: parent_dom,
      current: current,
      adoption: adoption,
      ..,
    ) -> {
      let node = ffi.get_ref(current)
      case ffi.identical(node, parent_dom) {
        True -> Nil
        False ->
          drain_browser_siblings_ref(host, adoption, parent_dom, current, node)
      }
    }
    HydrationCursor(parent_dom: parent_dom, current: current, ..) ->
      drain_generic_cursor(host, parent_dom, current)
  }
}

fn drain_generic_cursor(
  host: Host(host_node),
  parent_dom: host_node,
  current: Ref(Option(host_node)),
) -> Nil {
  case ffi.get_ref(current) {
    None -> Nil
    Some(node) -> {
      let next = host.next_sibling(node)
      ffi.set_ref(current, next)
      host.remove_node(parent_dom, node)
      drain_generic_cursor(host, parent_dom, current)
    }
  }
}

fn drain_browser_siblings_ref(
  host: Host(host_node),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
  node: host_node,
) -> Nil {
  case ffi.identical(node, parent_dom) {
    True -> Nil
    False -> {
      let next = adoption.next_or_end(node, parent_dom)
      ffi.set_ref(current, next)
      host.remove_node(parent_dom, node)
      drain_browser_siblings_ref(host, adoption, parent_dom, current, next)
    }
  }
}

fn drain_dom_children(
  host: Host(host_node),
  adoption_ops: Option(AdoptionOps(host_node)),
  parent_dom: host_node,
) -> Nil {
  case adoption_ops {
    Some(adoption) -> {
      let first = adoption.first_or_end(parent_dom, parent_dom)
      case ffi.identical(first, parent_dom) {
        True -> Nil
        False -> drain_browser_siblings(host, adoption, parent_dom, first)
      }
    }
    None ->
      drain_generic_siblings(host, parent_dom, host.first_child(parent_dom))
  }
}

fn drain_browser_siblings(
  host: Host(host_node),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  node: host_node,
) -> Nil {
  case ffi.identical(node, parent_dom) {
    True -> Nil
    False -> {
      let next = adoption.next_or_end(node, parent_dom)
      host.remove_node(parent_dom, node)
      drain_browser_siblings(host, adoption, parent_dom, next)
    }
  }
}

fn drain_generic_siblings(
  host: Host(host_node),
  parent_dom: host_node,
  cur: Option(host_node),
) -> Nil {
  case cur {
    None -> Nil
    Some(node) -> {
      let next = host.next_sibling(node)
      host.remove_node(parent_dom, node)
      drain_generic_siblings(host, parent_dom, next)
    }
  }
}

// --- Core VDOM Mounting (Pure Client Fast Path — Zero Hydration Overhead) ---

pub fn mount_node(
  scope: RenderScope(host_node),
  raw_node: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let node = normalize_single(raw_node)
  let tree = scope.tree
  let host = tree.host
  case node {
    Empty -> MountedEmpty

    Text(content) -> {
      let dom = host.create_text(content)
      insert_dom(host, parent_dom, dom, anchor)
      MountedText(dom: dom, content: content)
    }

    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      mount_element(
        scope,
        tag,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
        parent_dom,
        anchor,
      )

    Fragment(children) -> {
      let normalized = view.normalize_children(children)
      let out = ffi.vec_new()
      let live_sum =
        mount_children_list(scope, normalized, parent_dom, anchor, out, 0)
      MountedFragment(children: out, live: live_sum)
    }

    Lazy(key, arg1, arg2, arg3, arity, render) ->
      case ffi.try_call(render) {
        Ok(inner_vnode) -> {
          let inner = mount_node(scope, inner_vnode, parent_dom, anchor)
          MountedLazy(
            key: key,
            arg1: arg1,
            arg2: arg2,
            arg3: arg3,
            arity: arity,
            inner: inner,
            live: mounted_live(inner),
          )
        }
        Error(err) -> {
          tree.hooks.fail_instance(tree, scope.dispatch_scope, "lazy", err)
          MountedEmpty
        }
      }

    Child(spec) -> tree.hooks.mount_child(scope, spec, parent_dom, anchor, None)

    Headless(spec) ->
      tree.hooks.mount_headless(scope, spec, parent_dom, anchor, None)

    SlotOutlet(name) -> mount_slot_outlet(scope, name, parent_dom, anchor)

    KeepAlive(key, policy, inner_vnode) ->
      mount_keep_alive(scope, key, policy, inner_vnode, parent_dom, anchor)
  }
}

fn finish_mount_element(
  scope: RenderScope(host_node),
  dom: host_node,
  tag: String,
  el_ns: Namespace,
  key: Option(String),
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  refs: List(String),
  has_prop: Bool,
  children_vec: Vec(MountedNode(host_node)),
  child_live: Int,
  should_insert: Bool,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let host = tree.host

  case has_prop {
    True -> apply_initial_props(host, dom, el_ns, attrs)
    False -> Nil
  }

  case child_live > 0 {
    True ->
      rebind_vec_children(children_vec, 0, ffi.vec_length(children_vec), None)
    False -> Nil
  }

  case host.made {
    Some(made_fn) -> made_fn(dom)
    None -> Nil
  }

  case should_insert {
    True -> insert_dom(host, parent_dom, dom, anchor)
    False -> Nil
  }

  let active_mounts = attach_mounts(tree, scope.dispatch_scope, dom, mounts)
  let bound_events = case events {
    [] -> NoEvents
    _ -> attach_events_to_mounted(tree, scope.dispatch_scope, dom, events)
  }
  let own_live =
    element_own_live(tag, attrs, bound_events, active_mounts, refs) + child_live

  MountedElement(
    dom: dom,
    tag: tag,
    namespace: el_ns,
    key: option_to_element_key(key),
    class_name: class_name,
    attrs: attrs,
    styles: styles,
    events: bound_events,
    active_mounts: active_mounts,
    refs: refs,
    ref_owner: scope.dispatch_scope,
    children: children_vec,
    live: own_live,
  )
}

fn mount_element(
  scope: RenderScope(host_node),
  tag: String,
  key: Option(String),
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  children: List(Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let el_ns = resolve_element_namespace(scope.namespace, tag)
  case create_element_checked(tree, el_ns, tag) {
    InvalidTag -> {
      tree.hooks.fail_instance(
        tree,
        scope.dispatch_scope,
        "view",
        "Invalid tag name: " <> tag,
      )
      MountedEmpty
    }
    Created(dom) -> {
      let host = tree.host

      case class_name {
        "" -> Nil
        _ -> host.set_class(dom, class_name)
      }
      let #(refs, has_prop) = case attrs {
        [] -> #([], False)
        _ -> apply_initial_attrs(tree, dom, el_ns, attrs, scope.dispatch_scope)
      }
      case styles {
        [] -> Nil
        _ -> apply_initial_styles(tree, dom, styles)
      }

      let child_ns = child_namespace_for(el_ns, tag)
      let child_scope = case same_namespace(child_ns, scope.namespace) {
        True -> scope
        False -> RenderScope(..scope, namespace: child_ns)
      }

      let #(children_vec, child_live) = case children {
        [] -> #(ffi.empty_vec(), 0)
        [single] ->
          case is_fast_single_child(single) {
            True -> {
              let m = mount_node(child_scope, single, dom, None)
              #(ffi.vec_of1(m), mounted_live(m))
            }
            False -> mount_normalized_children(child_scope, dom, children)
          }
        _ -> mount_normalized_children(child_scope, dom, children)
      }

      finish_mount_element(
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
        True,
        parent_dom,
        anchor,
      )
    }
  }
}

fn mount_normalized_children(
  scope: RenderScope(host_node),
  dom: host_node,
  children: List(Node(Erased)),
) -> #(Vec(MountedNode(host_node)), Int) {
  let normalized = view.normalize_children(children)
  case normalized {
    [] -> #(ffi.empty_vec(), 0)
    _ -> {
      let out = ffi.vec_new()
      let live = mount_children_list(scope, normalized, dom, None, out, 0)
      #(out, live)
    }
  }
}

fn is_fast_single_child(node: Node(Erased)) -> Bool {
  case node {
    Empty | Fragment(_) | Text("") -> False
    _ -> True
  }
}

// --- Tree-Shakeable Hydration Adoption Path (referenced ONLY by `runtime.hydrate_root`) ---

pub fn hydrate_node(
  scope: RenderScope(host_node),
  raw_node: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let node = normalize_single(raw_node)
  let tree = scope.tree
  let host = tree.host
  case node {
    Empty -> MountedEmpty

    Text(content) ->
      case cursor {
        BrowserHydrationCursor(
          parent_dom: cursor_parent,
          current: current,
          preserve_foreign: preserve_foreign,
          adoption: adoption,
        ) -> {
          let cur =
            advance_browser_to_non_comment(
              host,
              adoption,
              cursor_parent,
              current,
            )
          case preserve_foreign {
            True -> {
              let matched =
                find_matching_text_sibling_browser(
                  host,
                  adoption,
                  cursor_parent,
                  cur,
                )
              case ffi.identical(matched, cursor_parent) {
                False -> {
                  ffi.set_ref(
                    current,
                    adoption.next_or_end(matched, cursor_parent),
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
                  insert_dom(host, parent_dom, dom, ref_node)
                  MountedText(dom: dom, content: content)
                }
              }
            }
            False ->
              case ffi.identical(cur, cursor_parent) {
                True -> {
                  let dom = host.create_text(content)
                  insert_dom(host, parent_dom, dom, anchor)
                  MountedText(dom: dom, content: content)
                }
                False ->
                  case host.node_type(cur) {
                    TextNode -> {
                      ffi.set_ref(
                        current,
                        adoption.next_or_end(cur, cursor_parent),
                      )
                      host.set_text(cur, content)
                      MountedText(dom: cur, content: content)
                    }
                    ElementNode | CommentNode | OtherNode -> {
                      let dom = host.create_text(content)
                      insert_dom(host, parent_dom, dom, Some(cur))
                      MountedText(dom: dom, content: content)
                    }
                  }
              }
          }
        }
        HydrationCursor(
          parent_dom: cursor_parent,
          current: current,
          preserve_foreign: preserve_foreign,
        ) -> {
          advance_past_comments_generic(host, cursor_parent, current)
          case preserve_foreign {
            True ->
              case find_matching_text_sibling(host, ffi.get_ref(current)) {
                Some(existing) -> {
                  ffi.set_ref(current, host.next_sibling(existing))
                  host.set_text(existing, content)
                  MountedText(dom: existing, content: content)
                }
                None -> {
                  let dom = host.create_text(content)
                  let ref_node = case ffi.get_ref(current) {
                    Some(cur) -> Some(cur)
                    None -> anchor
                  }
                  insert_dom(host, parent_dom, dom, ref_node)
                  MountedText(dom: dom, content: content)
                }
              }
            False ->
              case ffi.get_ref(current) {
                Some(existing) ->
                  case host.node_type(existing) {
                    TextNode -> {
                      ffi.set_ref(current, host.next_sibling(existing))
                      host.set_text(existing, content)
                      MountedText(dom: existing, content: content)
                    }
                    ElementNode | CommentNode | OtherNode -> {
                      let dom = host.create_text(content)
                      insert_dom(host, parent_dom, dom, Some(existing))
                      MountedText(dom: dom, content: content)
                    }
                  }
                None -> {
                  let dom = host.create_text(content)
                  insert_dom(host, parent_dom, dom, anchor)
                  MountedText(dom: dom, content: content)
                }
              }
          }
        }
      }

    Element(tag, key, class_name, attrs, styles, events, mounts, children) ->
      hydrate_element(
        scope,
        tag,
        key,
        class_name,
        attrs,
        styles,
        events,
        mounts,
        children,
        parent_dom,
        anchor,
        cursor,
      )

    Fragment(children) -> {
      let normalized = view.normalize_children(children)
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

    Lazy(key, arg1, arg2, arg3, arity, render) ->
      case ffi.try_call(render) {
        Ok(inner_vnode) -> {
          let inner =
            hydrate_node(scope, inner_vnode, parent_dom, anchor, cursor)
          MountedLazy(
            key: key,
            arg1: arg1,
            arg2: arg2,
            arg3: arg3,
            arity: arity,
            inner: inner,
            live: mounted_live(inner),
          )
        }
        Error(err) -> {
          tree.hooks.fail_instance(tree, scope.dispatch_scope, "lazy", err)
          MountedEmpty
        }
      }

    Child(spec) ->
      tree.hooks.mount_child(scope, spec, parent_dom, anchor, Some(cursor))

    Headless(spec) ->
      tree.hooks.mount_headless(scope, spec, parent_dom, anchor, Some(cursor))

    SlotOutlet(name) ->
      hydrate_slot_outlet(scope, name, parent_dom, anchor, cursor)

    KeepAlive(key, policy, inner_vnode) ->
      hydrate_keep_alive(
        scope,
        key,
        policy,
        inner_vnode,
        parent_dom,
        anchor,
        cursor,
      )
  }
}

fn hydrate_element(
  scope: RenderScope(host_node),
  tag: String,
  key: Option(String),
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  children: List(Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let el_ns = resolve_element_namespace(scope.namespace, tag)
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
      let is_custom_el = is_html_custom_element(el_ns, tag)

      let #(dom, adopted) = case cursor {
        BrowserHydrationCursor(
          parent_dom: cursor_parent,
          current: current,
          preserve_foreign: preserve_foreign,
          adoption: adoption,
        ) -> {
          let cur =
            advance_browser_to_non_comment(
              host,
              adoption,
              cursor_parent,
              current,
            )
          case preserve_foreign {
            True -> {
              let expected_id = find_attr_value(attrs, "id")
              let matched =
                find_matching_element_sibling_browser(
                  host,
                  tree.hydration_hooks,
                  adoption,
                  cursor_parent,
                  cur,
                  el_ns,
                  tag,
                  expected_id,
                )
              case ffi.identical(matched, cursor_parent) {
                False -> {
                  ffi.set_ref(
                    current,
                    adoption.next_or_end(matched, cursor_parent),
                  )
                  #(matched, True)
                }
                True -> {
                  let created = create_host_element(host, el_ns, tag)
                  let ref_node = case ffi.identical(cur, cursor_parent) {
                    True -> anchor
                    False -> Some(cur)
                  }
                  insert_dom(host, parent_dom, created, ref_node)
                  #(created, False)
                }
              }
            }
            False ->
              case ffi.identical(cur, cursor_parent) {
                True -> {
                  let created = create_host_element(host, el_ns, tag)
                  insert_dom(host, parent_dom, created, anchor)
                  #(created, False)
                }
                False ->
                  case
                    element_matches_for_hydration(
                      host,
                      tree.hydration_hooks,
                      cur,
                      el_ns,
                      tag,
                      None,
                    )
                  {
                    True -> {
                      ffi.set_ref(
                        current,
                        adoption.next_or_end(cur, cursor_parent),
                      )
                      #(cur, True)
                    }
                    False -> {
                      let next = adoption.next_or_end(cur, cursor_parent)
                      ffi.set_ref(current, next)
                      host.remove_node(cursor_parent, cur)
                      let created = create_host_element(host, el_ns, tag)
                      let insert_anchor = case
                        ffi.identical(next, cursor_parent)
                      {
                        True -> None
                        False -> Some(next)
                      }
                      insert_dom(host, parent_dom, created, insert_anchor)
                      #(created, False)
                    }
                  }
              }
          }
        }
        HydrationCursor(
          parent_dom: cursor_parent,
          current: current,
          preserve_foreign: preserve_foreign,
        ) -> {
          advance_past_comments_generic(host, cursor_parent, current)
          case preserve_foreign {
            True -> {
              let expected_id = find_attr_value(attrs, "id")
              case
                find_matching_element_sibling(
                  host,
                  tree.hydration_hooks,
                  ffi.get_ref(current),
                  el_ns,
                  tag,
                  expected_id,
                )
              {
                Some(matched) -> {
                  ffi.set_ref(current, host.next_sibling(matched))
                  #(matched, True)
                }
                None -> {
                  let created = create_host_element(host, el_ns, tag)
                  let ref_node = case ffi.get_ref(current) {
                    Some(cur) -> Some(cur)
                    None -> anchor
                  }
                  insert_dom(host, parent_dom, created, ref_node)
                  #(created, False)
                }
              }
            }
            False ->
              case ffi.get_ref(current) {
                Some(existing) ->
                  case
                    element_matches_for_hydration(
                      host,
                      tree.hydration_hooks,
                      existing,
                      el_ns,
                      tag,
                      None,
                    )
                  {
                    True -> {
                      ffi.set_ref(current, host.next_sibling(existing))
                      #(existing, True)
                    }
                    False -> {
                      let next = host.next_sibling(existing)
                      ffi.set_ref(current, next)
                      host.remove_node(cursor_parent, existing)
                      let created = create_host_element(host, el_ns, tag)
                      insert_dom(host, parent_dom, created, next)
                      #(created, False)
                    }
                  }
                None -> {
                  let created = create_host_element(host, el_ns, tag)
                  insert_dom(host, parent_dom, created, anchor)
                  #(created, False)
                }
              }
          }
        }
      }

      // Capture pre-hydration dirty form edits FIRST, then attempt single-pass
      // all-or-decline browser adoption before falling back to canonical reconcile + apply.
      let #(refs, has_prop) = case adopted {
        True -> {
          case tree.hydration_hooks {
            Some(hooks) -> hooks.capture_dirty_control(dom, tag)
            None -> Nil
          }
          let applied_fast = case tree.adoption_ops {
            Some(adoption) ->
              adoption.try_apply(dom, el_ns, class_name, attrs, styles)
            None -> False
          }
          case applied_fast {
            True -> #([], False)
            False -> {
              case tree.hydration_hooks {
                Some(hooks) ->
                  hooks.reconcile_adopted_attrs(
                    dom,
                    el_ns,
                    class_name,
                    attrs,
                    styles,
                  )
                None -> Nil
              }
              case class_name, is_custom_el {
                "", True -> Nil
                _, _ -> host.set_class(dom, class_name)
              }
              let res = case attrs {
                [] -> #([], False)
                _ ->
                  apply_initial_attrs(
                    tree,
                    dom,
                    el_ns,
                    attrs,
                    scope.dispatch_scope,
                  )
              }
              case styles {
                [] -> Nil
                _ -> apply_initial_styles(tree, dom, styles)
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
              apply_initial_attrs(tree, dom, el_ns, attrs, scope.dispatch_scope)
          }
          case styles {
            [] -> Nil
            _ -> apply_initial_styles(tree, dom, styles)
          }
          res
        }
      }

      let child_ns = child_namespace_for(el_ns, tag)
      let child_scope = case same_namespace(child_ns, scope.namespace) {
        True -> scope
        False -> RenderScope(..scope, namespace: child_ns)
      }

      let #(children_vec, child_live) = case children {
        [] -> {
          // Preserve extra widget-owned light-DOM children on HTML custom elements.
          case adopted && !is_custom_el {
            True -> drain_dom_children(host, tree.adoption_ops, dom)
            False -> Nil
          }
          #(ffi.empty_vec(), 0)
        }
        [single] ->
          case is_fast_single_child(single) {
            True ->
              case adopted {
                True -> {
                  let cc =
                    make_hydration_cursor(
                      host,
                      tree.adoption_ops,
                      dom,
                      is_custom_el,
                    )
                  let m = hydrate_node(child_scope, single, dom, None, cc)
                  case is_custom_el {
                    False -> drain_remaining_cursor(host, cc)
                    True -> Nil
                  }
                  #(ffi.vec_of1(m), mounted_live(m))
                }
                False -> {
                  let m = mount_node(child_scope, single, dom, None)
                  #(ffi.vec_of1(m), mounted_live(m))
                }
              }
            False ->
              hydrate_normalized_children(
                child_scope,
                dom,
                children,
                adopted,
                is_custom_el,
              )
          }
        _ ->
          hydrate_normalized_children(
            child_scope,
            dom,
            children,
            adopted,
            is_custom_el,
          )
      }

      finish_mount_element(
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
  }
}

fn hydrate_normalized_children(
  scope: RenderScope(host_node),
  dom: host_node,
  children: List(Node(Erased)),
  adopted: Bool,
  is_custom_el: Bool,
) -> #(Vec(MountedNode(host_node)), Int) {
  let tree = scope.tree
  let host = tree.host
  let normalized = view.normalize_children(children)
  case normalized {
    [] -> {
      case adopted && !is_custom_el {
        True -> drain_dom_children(host, tree.adoption_ops, dom)
        False -> Nil
      }
      #(ffi.empty_vec(), 0)
    }
    _ -> {
      let out = ffi.vec_new()
      let live = case adopted {
        True -> {
          let cc =
            make_hydration_cursor(host, tree.adoption_ops, dom, is_custom_el)
          let l =
            hydrate_children_list(scope, normalized, dom, None, cc, out, 0)
          case is_custom_el {
            False -> drain_remaining_cursor(host, cc)
            True -> Nil
          }
          l
        }
        False -> mount_children_list(scope, normalized, dom, None, out, 0)
      }
      #(out, live)
    }
  }
}

fn element_matches_for_hydration(
  host: Host(host_node),
  hydration_hooks: Option(HydrationDomHooks(host_node)),
  existing: host_node,
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> Bool {
  case host.node_type(existing) {
    TextNode | CommentNode | OtherNode -> False
    ElementNode -> {
      let ns_matches = case hydration_hooks {
        Some(hooks) -> same_namespace(hooks.element_namespace(existing), el_ns)
        None -> True
      }
      case ns_matches {
        False -> False
        True -> {
          let dom_tag = host.tag_name(existing)
          let tag_matches = case el_ns {
            Svg -> dom_tag == tag
            Html ->
              dom_tag == tag
              || string.lowercase(dom_tag) == string.lowercase(tag)
          }
          case tag_matches, expected_id, hydration_hooks {
            False, _, _ -> False
            True, None, _ -> True
            True, Some(_), None -> True
            True, Some(want_id), Some(hooks) ->
              case hooks.get_attr(existing, "id") {
                Some(actual_id) -> actual_id == want_id
                None -> False
              }
          }
        }
      }
    }
  }
}

fn find_matching_element_sibling(
  host: Host(host_node),
  hydration_hooks: Option(HydrationDomHooks(host_node)),
  cursor: Option(host_node),
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> Option(host_node) {
  case cursor {
    None -> None
    Some(existing) ->
      case
        element_matches_for_hydration(
          host,
          hydration_hooks,
          existing,
          el_ns,
          tag,
          expected_id,
        )
      {
        True -> Some(existing)
        False ->
          find_matching_element_sibling(
            host,
            hydration_hooks,
            host.next_sibling(existing),
            el_ns,
            tag,
            expected_id,
          )
      }
  }
}

fn find_matching_element_sibling_browser(
  host: Host(host_node),
  hydration_hooks: Option(HydrationDomHooks(host_node)),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  node: host_node,
  el_ns: Namespace,
  tag: String,
  expected_id: Option(String),
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case
        element_matches_for_hydration(
          host,
          hydration_hooks,
          node,
          el_ns,
          tag,
          expected_id,
        )
      {
        True -> node
        False ->
          find_matching_element_sibling_browser(
            host,
            hydration_hooks,
            adoption,
            parent_dom,
            adoption.next_or_end(node, parent_dom),
            el_ns,
            tag,
            expected_id,
          )
      }
  }
}

fn find_matching_text_sibling(
  host: Host(host_node),
  cursor: Option(host_node),
) -> Option(host_node) {
  case cursor {
    None -> None
    Some(existing) ->
      case host.node_type(existing) {
        TextNode -> Some(existing)
        ElementNode | CommentNode | OtherNode ->
          find_matching_text_sibling(host, host.next_sibling(existing))
      }
  }
}

fn find_matching_text_sibling_browser(
  host: Host(host_node),
  adoption: AdoptionOps(host_node),
  parent_dom: host_node,
  node: host_node,
) -> host_node {
  case ffi.identical(node, parent_dom) {
    True -> node
    False ->
      case host.node_type(node) {
        TextNode -> node
        ElementNode | CommentNode | OtherNode ->
          find_matching_text_sibling_browser(
            host,
            adoption,
            parent_dom,
            adoption.next_or_end(node, parent_dom),
          )
      }
  }
}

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
        live_acc + mounted_live(m),
      )
    }
  }
}

fn create_host_element(
  host: Host(host_node),
  el_ns: Namespace,
  tag: String,
) -> host_node {
  case el_ns {
    Svg -> host.create_svg_element(tag)
    Html -> host.create_element(tag)
  }
}

fn create_element_checked(
  tree: Tree(host_node),
  el_ns: Namespace,
  tag: String,
) -> ElementCreation(host_node) {
  case tree.browser_ops {
    Some(ops) -> ops.create_checked(el_ns, tag)
    None ->
      case attribute.valid_tag_name(el_ns, tag) {
        False -> InvalidTag
        True -> Created(create_host_element(tree.host, el_ns, tag))
      }
  }
}

fn element_own_live(
  tag: String,
  attrs: List(Attr),
  events: ElementEvents(host_node),
  active_mounts: Option(Vec(ActiveMount(host_node))),
  refs: List(String),
) -> Int {
  let e_live = case events {
    NoEvents -> 0
    BrowserEvents(handlers: handlers, ..) ->
      case has_direct_event(handlers) {
        True -> 1
        False -> 0
      }
    RecordEvents(handlers: handlers, ..) ->
      case has_direct_event(handlers) {
        True -> 1
        False -> 0
      }
    IndividualEvents(_) -> 1
  }
  let is_open_dialog = case attrs {
    [] -> False
    _ ->
      has_open_prop(attrs)
      && { tag == "dialog" || string.lowercase(tag) == "dialog" }
  }
  case active_mounts, refs, e_live, is_open_dialog {
    None, [], 0, False -> 0
    _, _, _, _ -> {
      let m_live = case active_mounts {
        Some(_) -> 1
        None -> 0
      }
      let r_live = case refs {
        [] -> 0
        _ -> 1
      }
      let d_live = case is_open_dialog {
        True -> 1
        False -> 0
      }
      m_live + r_live + e_live + d_live
    }
  }
}

fn mount_children_list(
  scope: RenderScope(host_node),
  nodes: List(Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  out: Vec(MountedNode(host_node)),
  live_acc: Int,
) -> Int {
  case nodes {
    [] -> live_acc
    [n, ..rest] -> {
      let m = mount_node(scope, n, parent_dom, anchor)
      ffi.vec_push(out, m)
      mount_children_list(
        scope,
        rest,
        parent_dom,
        anchor,
        out,
        live_acc + mounted_live(m),
      )
    }
  }
}

fn finish_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  owner: Instance(host_node),
  slot_tree_parent: Instance(host_node),
  slot_prefix: String,
  slot_vnode: Node(Erased),
  inner: MountedNode(host_node),
  parent_dom: host_node,
) -> MountedNode(host_node) {
  let outlet =
    SlotOutletState(
      id: ffi.next_uid(),
      name: name,
      owner: owner,
      tree_parent: slot_tree_parent,
      path_prefix: slot_prefix,
      namespace: scope.namespace,
      inner: ffi.new_ref(inner),
      last_vnode: ffi.new_ref(slot_vnode),
      parent_dom: ffi.new_ref(parent_dom),
      parent_children: ffi.new_ref(None),
      parent_anchor_up: ffi.new_ref(None),
      disposed: ffi.new_ref(False),
    )
  bind_outlet_wrapper_anchor(scope.tree, outlet, inner)
  ffi.set_add(inst_set_or_new(owner, "slotOutlets"), outlet)
  MountedSlotOutlet(outlet: outlet)
}

fn mount_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let owner = scope.dispatch_scope
  let slot_vnode = inst_get_slot(owner, name, Empty)
  let slot_dispatch = option.unwrap(inst_declarer(owner), owner)
  let slot_tree_parent = scope.tree_parent
  let slot_prefix = slot_path_prefix(scope_path_prefix(scope), name)
  let slot_scope =
    RenderScope(
      tree: scope.tree,
      dispatch_scope: slot_dispatch,
      tree_parent: slot_tree_parent,
      path_prefix: Some(slot_prefix),
      namespace: scope.namespace,
    )
  let inner = mount_node(slot_scope, slot_vnode, parent_dom, anchor)
  finish_slot_outlet(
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

fn hydrate_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  let owner = scope.dispatch_scope
  let slot_vnode = inst_get_slot(owner, name, Empty)
  let slot_dispatch = option.unwrap(inst_declarer(owner), owner)
  let slot_tree_parent = scope.tree_parent
  let slot_prefix = slot_path_prefix(scope_path_prefix(scope), name)
  let slot_scope =
    RenderScope(
      tree: scope.tree,
      dispatch_scope: slot_dispatch,
      tree_parent: slot_tree_parent,
      path_prefix: Some(slot_prefix),
      namespace: scope.namespace,
    )
  let inner = hydrate_node(slot_scope, slot_vnode, parent_dom, anchor, cursor)
  finish_slot_outlet(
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

fn needs_wrapper_anchor(node: MountedNode(host_node)) -> Bool {
  case node {
    MountedEmpty | MountedText(_, _) | MountedElement(..) -> False
    MountedFragment(_, live) -> live > 0
    MountedLazy(_, _, _, _, _, _, live) -> live > 0
    MountedChild(_, _, _, _)
    | MountedHeadless(_, _, _)
    | MountedSlotOutlet(_)
    | MountedKeepAlive(_, _, _, _) -> True
  }
}

/// Zero-closure fast wrapper anchor binding for component instances (skips closure on MountedElement!).
pub fn bind_instance_wrapper_anchor(
  tree: Tree(host_node),
  inst: Instance(host_node),
  node: MountedNode(host_node),
) -> Nil {
  case needs_wrapper_anchor(node) {
    False -> Nil
    True ->
      bind_direct_wrapper_anchor(node, fn() {
        resolve_anchor_after_instance(tree, inst)
      })
  }
}

fn bind_outlet_wrapper_anchor(
  tree: Tree(host_node),
  outlet: SlotOutletState(host_node),
  node: MountedNode(host_node),
) -> Nil {
  case needs_wrapper_anchor(node) {
    False -> Nil
    True ->
      bind_direct_wrapper_anchor(node, fn() {
        resolve_anchor_after_outlet(tree, outlet)
      })
  }
}

pub fn bind_direct_wrapper_anchor(
  node: MountedNode(host_node),
  up: fn() -> Option(host_node),
) -> Nil {
  case node {
    MountedChild(_, _, _, inst) -> inst_bind_vec(inst, None, Some(up))
    MountedHeadless(_, _, inst) -> inst_bind_vec(inst, None, Some(up))
    MountedSlotOutlet(outlet) -> {
      ffi.set_ref(outlet.parent_children, None)
      ffi.set_ref(outlet.parent_anchor_up, Some(up))
    }
    MountedLazy(_, _, _, _, _, inner, _) ->
      bind_direct_wrapper_anchor(inner, up)
    MountedKeepAlive(_, _, _, inner) ->
      bind_direct_wrapper_anchor(ffi.get_ref(inner), up)
    MountedFragment(children, live) ->
      case live > 0 {
        True ->
          rebind_vec_children(children, 0, ffi.vec_length(children), Some(up))
        False -> Nil
      }
    MountedEmpty | MountedText(_, _) | MountedElement(..) -> Nil
  }
}

pub fn refresh_slot_outlet(
  tree: Tree(host_node),
  owner: Instance(host_node),
  outlet: SlotOutletState(host_node),
  new_vnode: Node(Erased),
) -> Nil {
  case ffi.get_ref(outlet.disposed) {
    True -> Nil
    False -> {
      let old_vnode = ffi.get_ref(outlet.last_vnode)
      case ffi.identical(old_vnode, new_vnode) {
        True -> Nil
        False -> {
          ffi.set_ref(outlet.last_vnode, new_vnode)
          let slot_dispatch = option.unwrap(inst_declarer(owner), owner)
          let slot_scope =
            RenderScope(
              tree: tree,
              dispatch_scope: slot_dispatch,
              tree_parent: outlet.tree_parent,
              path_prefix: Some(outlet.path_prefix),
              namespace: outlet.namespace,
            )
          let parent_dom = ffi.get_ref(outlet.parent_dom)
          let anchor = resolve_anchor_after_outlet(tree, outlet)
          let old_inner = ffi.get_ref(outlet.inner)
          let next_inner =
            patch_node(slot_scope, old_inner, new_vnode, parent_dom, anchor)
          ffi.set_ref(outlet.inner, next_inner)
          bind_outlet_wrapper_anchor(tree, outlet, next_inner)
        }
      }
    }
  }
}

fn restore_or_mount_keep_alive(
  scope: RenderScope(host_node),
  key: String,
  policy: KeepAlivePolicy,
  inner_vnode: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  mount_fresh: fn() -> MountedNode(host_node),
) -> MountedNode(host_node) {
  let owner = scope.tree_parent
  let inner =
    ffi.call_ka_restore(
      make_ka_env(scope.tree),
      owner,
      key,
      parent_dom,
      anchor,
      fn(kept) { patch_node(scope, kept, inner_vnode, parent_dom, anchor) },
      mount_fresh,
    )
  MountedKeepAlive(
    key: key,
    policy: policy,
    owner: owner,
    inner: ffi.new_ref(inner),
  )
}

fn mount_keep_alive(
  scope: RenderScope(host_node),
  key: String,
  policy: KeepAlivePolicy,
  inner_vnode: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  restore_or_mount_keep_alive(
    scope,
    key,
    policy,
    inner_vnode,
    parent_dom,
    anchor,
    fn() { mount_node(scope, inner_vnode, parent_dom, anchor) },
  )
}

fn hydrate_keep_alive(
  scope: RenderScope(host_node),
  key: String,
  policy: KeepAlivePolicy,
  inner_vnode: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: HydrationCursor(host_node),
) -> MountedNode(host_node) {
  restore_or_mount_keep_alive(
    scope,
    key,
    policy,
    inner_vnode,
    parent_dom,
    anchor,
    fn() { hydrate_node(scope, inner_vnode, parent_dom, anchor, cursor) },
  )
}

// --- Core VDOM Patching ---

fn replace_mounted_node(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  new: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let insert_anchor = case first_dom(old) {
    Some(d) -> Some(d)
    None -> anchor
  }
  let next = mount_node(scope, new, parent_dom, insert_anchor)
  unmount_and_remove(scope.tree, old, parent_dom, False)
  next
}

fn patch_element_children_fast(
  scope: RenderScope(host_node),
  dom: host_node,
  old_children: Vec(MountedNode(host_node)),
  new_children: List(Node(Erased)),
  whole: Bool,
) -> #(Vec(MountedNode(host_node)), Int) {
  let old_len = ffi.vec_length(old_children)
  case new_children {
    [] if old_len == 0 -> #(old_children, 0)
    [Text(new_text)] if old_len == 1 && new_text != "" ->
      case ffi.vec_get(old_children, 0) {
        MountedText(tdom, old_text) -> {
          case old_text == new_text {
            True -> Nil
            False -> {
              scope.tree.host.set_text(tdom, new_text)
              ffi.vec_set(
                old_children,
                0,
                MountedText(dom: tdom, content: new_text),
              )
            }
          }
          #(old_children, 0)
        }
        _ ->
          patch_list(scope, dom, old_children, new_children, whole, None, None)
      }
    _ -> patch_list(scope, dom, old_children, new_children, whole, None, None)
  }
}

fn patch_matched_element(
  scope: RenderScope(host_node),
  dom: host_node,
  old_tag: String,
  el_ns: Namespace,
  old_key: ElementKey,
  new_key: Option(String),
  old_class: String,
  new_class: String,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
  old_styles: List(#(String, String)),
  new_styles: List(#(String, String)),
  old_events: ElementEvents(host_node),
  new_events: List(EventHandler(Erased)),
  old_mounts: Option(Vec(ActiveMount(host_node))),
  new_mounts: List(MountHook(Erased)),
  old_refs: List(String),
  ref_owner: Instance(host_node),
  old_children: Vec(MountedNode(host_node)),
  new_children: List(Node(Erased)),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let host = tree.host
  case old_class == new_class {
    True -> Nil
    False -> host.set_class(dom, new_class)
  }
  let #(next_refs, has_prop) =
    patch_attrs_and_refs(
      tree,
      dom,
      el_ns,
      old_attrs,
      new_attrs,
      old_refs,
      ref_owner,
    )
  patch_styles(tree, dom, old_styles, new_styles)

  let child_ns = child_namespace_for(el_ns, old_tag)
  let child_scope = case same_namespace(child_ns, scope.namespace) {
    True -> scope
    False -> RenderScope(..scope, namespace: child_ns)
  }
  let whole = !is_html_custom_element(el_ns, old_tag)
  let #(next_children, child_live) =
    patch_element_children_fast(
      child_scope,
      dom,
      old_children,
      new_children,
      whole,
    )

  case has_prop {
    True -> patch_props(host, dom, el_ns, old_attrs, new_attrs)
    False -> Nil
  }

  let next_mounts =
    patch_mounts(tree, scope.dispatch_scope, dom, old_mounts, new_mounts)

  let next_events =
    patch_events_on_mounted(
      tree,
      scope.dispatch_scope,
      dom,
      old_events,
      new_events,
    )

  let next_live =
    element_own_live(old_tag, new_attrs, next_events, next_mounts, next_refs)
    + child_live

  let next_key = case old_key, new_key {
    NoKey, None -> NoKey
    Keyed(ok), Some(nk) if ok == nk -> old_key
    _, Some(nk) -> Keyed(value: nk)
    _, None -> NoKey
  }

  MountedElement(
    dom: dom,
    tag: old_tag,
    namespace: el_ns,
    key: next_key,
    class_name: new_class,
    attrs: new_attrs,
    styles: new_styles,
    events: next_events,
    active_mounts: next_mounts,
    refs: next_refs,
    ref_owner: scope.dispatch_scope,
    children: next_children,
    live: next_live,
  )
}

pub fn patch_node(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  raw_new: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let new = normalize_single(raw_new)
  let tree = scope.tree
  let host = tree.host
  case old, new {
    MountedEmpty, Empty -> MountedEmpty

    MountedText(dom, old_text), Text(new_text) ->
      case old_text == new_text {
        True -> old
        False -> {
          host.set_text(dom, new_text)
          MountedText(dom: dom, content: new_text)
        }
      }

    MountedElement(
      dom,
      old_tag,
      old_ns,
      old_key,
      old_class,
      old_attrs,
      old_styles,
      old_events,
      old_mounts,
      old_refs,
      ref_owner,
      old_children,
      _,
    ),
      Element(
        new_tag,
        new_key,
        new_class,
        new_attrs,
        new_styles,
        new_events,
        new_mounts,
        new_children,
      )
      if old_tag == new_tag
    -> {
      let el_ns = resolve_element_namespace(scope.namespace, new_tag)
      case same_namespace(old_ns, el_ns) {
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
        True ->
          patch_matched_element(
            scope,
            dom,
            old_tag,
            el_ns,
            old_key,
            new_key,
            old_class,
            new_class,
            old_attrs,
            new_attrs,
            old_styles,
            new_styles,
            old_events,
            new_events,
            old_mounts,
            new_mounts,
            old_refs,
            ref_owner,
            old_children,
            new_children,
          )
      }
    }

    MountedFragment(old_children, _), Fragment(new_children) -> {
      let #(next_children, child_live) =
        patch_list(
          scope,
          parent_dom,
          old_children,
          new_children,
          False,
          anchor,
          Some(fn() { anchor }),
        )
      MountedFragment(children: next_children, live: child_live)
    }

    MountedLazy(ok, oa1, oa2, oa3, oarity, old_inner, _),
      Lazy(nk, na1, na2, na3, narity, render)
      if ok == nk && oarity == narity
    ->
      case lazy_deps_equal(oarity, oa1, oa2, oa3, na1, na2, na3) {
        True -> old
        False -> {
          let next_vnode = case ffi.try_call(render) {
            Ok(n) -> n
            Error(err) -> {
              tree.hooks.fail_instance(tree, scope.dispatch_scope, "lazy", err)
              Empty
            }
          }
          let next_inner =
            patch_node(scope, old_inner, next_vnode, parent_dom, anchor)
          MountedLazy(
            key: ok,
            arg1: na1,
            arg2: na2,
            arg3: na3,
            arity: oarity,
            inner: next_inner,
            live: mounted_live(next_inner),
          )
        }
      }

    MountedChild(old_key, old_name, old_tok, inst), Child(spec)
      if old_key == spec.key && old_name == spec.component_name
    ->
      case old_tok == child_spec_token(spec) {
        True ->
          tree.hooks.patch_child(scope, old, inst, spec, parent_dom, anchor)
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
      }

    MountedHeadless(old_key, old_name, inst), Headless(spec)
      if old_key == spec.key && old_name == spec.component_name
    -> tree.hooks.patch_headless(scope, old, inst, spec, parent_dom, anchor)

    MountedSlotOutlet(outlet), SlotOutlet(name) if outlet.name == name -> {
      let slot_vnode = inst_get_slot(outlet.owner, name, Empty)
      refresh_slot_outlet(tree, outlet.owner, outlet, slot_vnode)
      old
    }

    MountedKeepAlive(old_key, _, owner, inner_ref),
      KeepAlive(new_key, new_policy, new_inner)
      if old_key == new_key
    -> {
      let next_inner =
        patch_node(scope, ffi.get_ref(inner_ref), new_inner, parent_dom, anchor)
      ffi.set_ref(inner_ref, next_inner)
      MountedKeepAlive(
        key: new_key,
        policy: new_policy,
        owner: owner,
        inner: inner_ref,
      )
    }

    _, _ -> replace_mounted_node(scope, old, new, parent_dom, anchor)
  }
}

fn lazy_deps_equal(
  arity: Int,
  oa1: Erased,
  oa2: Erased,
  oa3: Erased,
  na1: Erased,
  na2: Erased,
  na3: Erased,
) -> Bool {
  case arity {
    1 -> dep_eq(oa1, na1)
    2 -> dep_eq(oa1, na1) && dep_eq(oa2, na2)
    3 -> dep_eq(oa1, na1) && dep_eq(oa2, na2) && dep_eq(oa3, na3)
    _ -> False
  }
}

fn dep_eq(a: Erased, b: Erased) -> Bool {
  ffi.fast_equal_erased(a, b)
}

// --- Release & Unmount (O(1) Skip When live == 0) ---

/// Release component instances, mounts, refs, slots, and park KeepAlive subtrees.
/// When `disposing == True` (ancestor unmounting), KeepAlives are disposed instead of parked.
/// Returns `True` if this node was parked (DOM already moved out of `parent_dom`).
pub fn release_node(
  tree: Tree(host_node),
  node: MountedNode(host_node),
  disposing: Bool,
) -> Bool {
  case mounted_live(node) == 0 {
    True -> False
    False ->
      case node {
        MountedEmpty | MountedText(_, _) -> False

        MountedElement(
          dom: dom,
          tag: tag,
          attrs: attrs,
          events: events,
          active_mounts: active_mounts,
          refs: refs,
          ref_owner: ref_owner,
          children: children,
          ..,
        ) -> {
          case active_mounts {
            Some(vec) -> stop_all_active_mounts(vec, 0, ffi.vec_length(vec))
            None -> Nil
          }
          case refs {
            [] -> Nil
            _ -> remove_all_refs(dom, refs, ref_owner)
          }
          case events {
            NoEvents -> Nil
            BrowserEvents(handlers: handlers, ..) ->
              case has_direct_event(handlers) {
                True -> tree.host.clear_events(dom)
                False -> Nil
              }
            RecordEvents(handlers: handlers, ..) ->
              case has_direct_event(handlers) {
                True -> tree.host.clear_events(dom)
                False -> Nil
              }
            IndividualEvents(_) -> tree.host.clear_events(dom)
          }
          case attrs {
            [] -> Nil
            _ ->
              case
                has_open_prop(attrs)
                && { tag == "dialog" || string.lowercase(tag) == "dialog" }
              {
                True -> tree.host.remove_prop(dom, "open")
                False -> Nil
              }
          }
          release_vec(tree, children, 0, ffi.vec_length(children), disposing)
          False
        }

        MountedFragment(children, _) -> {
          release_vec(tree, children, 0, ffi.vec_length(children), disposing)
          False
        }

        MountedLazy(_, _, _, _, _, inner, _) ->
          release_node(tree, inner, disposing)

        MountedChild(_, _, _, inst) -> {
          tree.hooks.dispose_instance(tree, inst)
          False
        }

        MountedHeadless(_, _, inst) -> {
          tree.hooks.dispose_instance(tree, inst)
          False
        }

        MountedSlotOutlet(outlet) -> {
          ffi.set_ref(outlet.disposed, True)
          inst_set_delete(outlet.owner, "slotOutlets", outlet)
          release_node(tree, ffi.get_ref(outlet.inner), disposing)
        }

        MountedKeepAlive(key, policy, owner, inner_ref) ->
          ffi.call_ka_park(
            make_ka_env(tree),
            owner,
            key,
            ffi.unsafe_coerce(policy),
            ffi.get_ref(inner_ref),
            disposing,
          )
      }
  }
}

fn release_vec(
  tree: Tree(host_node),
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  disposing: Bool,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let _ = release_node(tree, ffi.vec_get(vec, idx), disposing)
      release_vec(tree, vec, idx + 1, len, disposing)
    }
  }
}

pub fn unmount_and_remove(
  tree: Tree(host_node),
  node: MountedNode(host_node),
  parent_dom: host_node,
  disposing: Bool,
) -> Nil {
  let parked = release_node(tree, node, disposing)
  case parked {
    True -> Nil
    False -> remove_mounted_dom(tree.host, node, parent_dom)
  }
}

// --- O(n) / O(M log M) Streaming + 4-Pointer + Keyed LIS List Reconciliation (`patch_list`) ---

fn needs_rebind_after_patch(
  old_item: MountedNode(host_node),
  patched: MountedNode(host_node),
) -> Bool {
  case patched {
    MountedElement(..) | MountedText(_, _) | MountedEmpty -> False
    MountedChild(_, _, _, _)
    | MountedHeadless(_, _, _)
    | MountedSlotOutlet(_) -> !ffi.identical(old_item, patched)
    MountedFragment(_, _)
    | MountedLazy(_, _, _, _, _, _, _)
    | MountedKeepAlive(_, _, _, _) -> True
  }
}

/// Returns `True` when `patch_node(old_item, new_item)` never uses its `anchor` argument.
fn patch_ignores_anchor(
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
) -> Bool {
  case old_item {
    MountedElement(..) | MountedText(_, _) -> True
    MountedChild(ok, on, ot, inst) ->
      case new_item {
        Child(spec) ->
          ok == spec.key
          && on == spec.component_name
          && ot == child_spec_token(spec)
          && !inst_flag(inst, f_deferred)
        _ -> False
      }
    MountedHeadless(ok, on, _) ->
      case new_item {
        Headless(spec) -> ok == spec.key && on == spec.component_name
        _ -> False
      }
    MountedSlotOutlet(outlet) ->
      case new_item {
        SlotOutlet(name) -> outlet.name == name
        _ -> False
      }
    MountedLazy(_, _, _, _, _, inner, _) ->
      case inner {
        MountedElement(..) | MountedText(_, _) -> True
        _ -> False
      }
    MountedEmpty | MountedFragment(_, _) | MountedKeepAlive(_, _, _, _) -> False
  }
}

/// Zero-closure list-item patch: skips computing `anchor` whenever `patch_node` won't use it.
fn patch_node_in_vec(
  scope: RenderScope(host_node),
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_next: Int,
  old_limit: Int,
  fallback_anchor: Option(host_node),
) -> MountedNode(host_node) {
  let anchor = case patch_ignores_anchor(old_item, new_item) {
    True -> None
    False ->
      case old_next < old_limit {
        True ->
          case first_dom_in_vec(olds, old_next, old_limit) {
            Some(d) -> Some(d)
            None -> fallback_anchor
          }
        False -> fallback_anchor
      }
  }
  patch_node(scope, old_item, new_item, parent_dom, anchor)
}

fn push_normalized_to_vec(
  nodes: List(Node(Erased)),
  out: Vec(Node(Erased)),
) -> Nil {
  case nodes {
    [] -> Nil
    [Empty, ..rest] -> push_normalized_to_vec(rest, out)
    [Text(""), ..rest] -> push_normalized_to_vec(rest, out)
    [Fragment(inner), ..rest] -> {
      let _ = push_normalized_to_vec(inner, out)
      push_normalized_to_vec(rest, out)
    }
    [Text(t) as node, ..rest] -> {
      let n = ffi.vec_length(out)
      case n > 0 {
        True ->
          case ffi.vec_get(out, n - 1) {
            Text(prev) -> ffi.vec_set(out, n - 1, Text(prev <> t))
            _ -> ffi.vec_push(out, node)
          }
        False -> ffi.vec_push(out, node)
      }
      push_normalized_to_vec(rest, out)
    }
    [node, ..rest] -> {
      ffi.vec_push(out, node)
      push_normalized_to_vec(rest, out)
    }
  }
}

pub fn patch_list(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  raw_news: List(Node(Erased)),
  whole: Bool,
  end_anchor: Option(host_node),
  up_anchor: Option(fn() -> Option(host_node)),
) -> #(Vec(MountedNode(host_node)), Int) {
  let tree = scope.tree
  let host = tree.host
  let old_len = ffi.vec_length(olds)

  case raw_news {
    // Fast Path 1: N -> 0 (Clear!)
    [] ->
      case old_len == 0 {
        True -> #(olds, 0)
        False -> {
          case whole {
            True -> {
              release_vec(tree, olds, 0, old_len, False)
              host.clear_children(parent_dom)
            }
            False -> remove_old_range(tree, olds, 0, old_len - 1, parent_dom)
          }
          #(ffi.empty_vec(), 0)
        }
      }

    // Fast Path 2: 0 -> N (Initial Mount)
    _ if old_len == 0 -> {
      let norm_news = view.normalize_children(raw_news)
      case norm_news {
        [] -> #(olds, 0)
        _ -> {
          let out = ffi.vec_new()
          let live_sum =
            mount_children_list(
              scope,
              norm_news,
              parent_dom,
              end_anchor,
              out,
              0,
            )
          case live_sum > 0 {
            True -> rebind_vec_children(out, 0, ffi.vec_length(out), up_anchor)
            False -> Nil
          }
          #(out, live_sum)
        }
      }
    }

    // Fast Path 3: 1 -> 1 normalized single child (skip normalize_children, zero Vec allocs!)
    [new0] if old_len == 1 ->
      case is_fast_single_child(new0) {
        True -> {
          let old0 = ffi.vec_get(olds, 0)
          let patched = case same_key_kind(old0, new0) {
            True -> patch_node(scope, old0, new0, parent_dom, end_anchor)
            False -> {
              let ins_anchor = case first_dom(old0) {
                Some(d) -> Some(d)
                None -> end_anchor
              }
              let m = mount_node(scope, new0, parent_dom, ins_anchor)
              unmount_and_remove(tree, old0, parent_dom, False)
              m
            }
          }
          case ffi.identical(patched, old0) {
            True -> Nil
            False -> ffi.vec_set(olds, 0, patched)
          }
          let live_sum = mounted_live(patched)
          case live_sum > 0 {
            True ->
              case !whole || needs_rebind_after_patch(old0, patched) {
                True -> rebind_parent_vec(patched, olds, up_anchor)
                False -> Nil
              }
            False -> Nil
          }
          #(olds, live_sum)
        }
        False ->
          patch_list_after_prefix(
            scope,
            parent_dom,
            olds,
            old_len,
            raw_news,
            0,
            0,
            whole,
            end_anchor,
            up_anchor,
          )
      }

    // Fast Path 4: Streaming in-place prefix scan directly over `raw_news`
    _ ->
      stream_prefix_in_place(
        scope,
        parent_dom,
        olds,
        old_len,
        raw_news,
        0,
        0,
        whole,
        end_anchor,
        up_anchor,
      )
  }
}

fn stream_prefix_in_place(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  cur_list: List(Node(Erased)),
  i: Int,
  live_acc: Int,
  whole: Bool,
  end_anchor: Option(host_node),
  up_anchor: Option(fn() -> Option(host_node)),
) -> #(Vec(MountedNode(host_node)), Int) {
  case cur_list {
    [] ->
      case i == old_len {
        // Complete in-place match: ZERO Vec alloc, ZERO rebind when whole == True!
        True -> {
          case !whole && live_acc > 0 {
            True -> rebind_vec_children(olds, 0, old_len, up_anchor)
            False -> Nil
          }
          #(olds, live_acc)
        }
        // Pure tail removal: truncate `olds` in place!
        False -> {
          remove_old_range(scope.tree, olds, i, old_len - 1, parent_dom)
          ffi.vec_truncate(olds, i)
          case !whole && live_acc > 0 {
            True -> rebind_vec_children(olds, 0, i, up_anchor)
            False -> Nil
          }
          #(olds, live_acc)
        }
      }

    // Pure tail append (`append1k`!): push directly onto `olds`!
    _ if i == old_len -> {
      let norm_tail = view.normalize_children(cur_list)
      let tail_live =
        mount_children_list(scope, norm_tail, parent_dom, end_anchor, olds, 0)
      let new_len = ffi.vec_length(olds)
      let total_live = live_acc + tail_live
      case total_live > 0 {
        True ->
          case whole {
            True ->
              case tail_live > 0 {
                True -> rebind_vec_children(olds, old_len, new_len, None)
                False -> Nil
              }
            False -> rebind_vec_children(olds, 0, new_len, up_anchor)
          }
        False -> Nil
      }
      #(olds, total_live)
    }

    [new_item, ..rest] ->
      case new_item {
        Element(
          new_tag,
          new_key,
          new_class,
          new_attrs,
          new_styles,
          new_events,
          new_mounts,
          new_children,
        ) -> {
          let old_item = ffi.vec_get(olds, i)
          case old_item {
            MountedElement(
              dom,
              old_tag,
              old_ns,
              old_key,
              old_class,
              old_attrs,
              old_styles,
              old_events,
              old_mounts,
              old_refs,
              ref_owner,
              old_children,
              _,
            ) ->
              case element_keys_equal(old_key, new_key) {
                False ->
                  patch_list_after_prefix(
                    scope,
                    parent_dom,
                    olds,
                    old_len,
                    cur_list,
                    i,
                    live_acc,
                    whole,
                    end_anchor,
                    up_anchor,
                  )
                True -> {
                  let el_ns =
                    resolve_element_namespace(scope.namespace, new_tag)
                  let patched = case
                    old_tag == new_tag && same_namespace(old_ns, el_ns)
                  {
                    True ->
                      patch_matched_element(
                        scope,
                        dom,
                        old_tag,
                        el_ns,
                        old_key,
                        new_key,
                        old_class,
                        new_class,
                        old_attrs,
                        new_attrs,
                        old_styles,
                        new_styles,
                        old_events,
                        new_events,
                        old_mounts,
                        new_mounts,
                        old_refs,
                        ref_owner,
                        old_children,
                        new_children,
                      )
                    False ->
                      replace_mounted_node(
                        scope,
                        old_item,
                        new_item,
                        parent_dom,
                        None,
                      )
                  }
                  ffi.vec_set(olds, i, patched)
                  let item_live = mounted_live(patched)
                  stream_prefix_in_place(
                    scope,
                    parent_dom,
                    olds,
                    old_len,
                    rest,
                    i + 1,
                    live_acc + item_live,
                    whole,
                    end_anchor,
                    up_anchor,
                  )
                }
              }
            _ ->
              case
                patch_prefix_slow_item(
                  scope,
                  parent_dom,
                  olds,
                  old_len,
                  old_item,
                  new_item,
                  i,
                  whole,
                  end_anchor,
                )
              {
                -1 ->
                  patch_list_after_prefix(
                    scope,
                    parent_dom,
                    olds,
                    old_len,
                    cur_list,
                    i,
                    live_acc,
                    whole,
                    end_anchor,
                    up_anchor,
                  )
                item_live ->
                  stream_prefix_in_place(
                    scope,
                    parent_dom,
                    olds,
                    old_len,
                    rest,
                    i + 1,
                    live_acc + item_live,
                    whole,
                    end_anchor,
                    up_anchor,
                  )
              }
          }
        }

        Child(spec) -> {
          let old_item = ffi.vec_get(olds, i)
          case old_item {
            MountedChild(ok, on, ot, inst)
              if ok == spec.key && on == spec.component_name
            ->
              case ot == child_spec_token(spec) {
                False ->
                  patch_list_after_prefix(
                    scope,
                    parent_dom,
                    olds,
                    old_len,
                    cur_list,
                    i,
                    live_acc,
                    whole,
                    end_anchor,
                    up_anchor,
                  )
                True ->
                  case inst_flag(inst, f_deferred) {
                    False -> {
                      let patched =
                        scope.tree.hooks.patch_child(
                          scope,
                          old_item,
                          inst,
                          spec,
                          parent_dom,
                          None,
                        )
                      case ffi.identical(patched, old_item) {
                        True -> Nil
                        False -> {
                          ffi.vec_set(olds, i, patched)
                          case whole {
                            True -> rebind_parent_vec(patched, olds, None)
                            False -> Nil
                          }
                        }
                      }
                      stream_prefix_in_place(
                        scope,
                        parent_dom,
                        olds,
                        old_len,
                        rest,
                        i + 1,
                        live_acc + 1,
                        whole,
                        end_anchor,
                        up_anchor,
                      )
                    }
                    True -> {
                      let item_live =
                        patch_prefix_matched_slow_item(
                          scope,
                          parent_dom,
                          olds,
                          old_len,
                          old_item,
                          new_item,
                          i,
                          whole,
                          end_anchor,
                        )
                      stream_prefix_in_place(
                        scope,
                        parent_dom,
                        olds,
                        old_len,
                        rest,
                        i + 1,
                        live_acc + item_live,
                        whole,
                        end_anchor,
                        up_anchor,
                      )
                    }
                  }
              }
            _ ->
              patch_list_after_prefix(
                scope,
                parent_dom,
                olds,
                old_len,
                cur_list,
                i,
                live_acc,
                whole,
                end_anchor,
                up_anchor,
              )
          }
        }

        Headless(spec) -> {
          let old_item = ffi.vec_get(olds, i)
          case old_item {
            MountedHeadless(ok, on, inst)
              if ok == spec.key && on == spec.component_name
            -> {
              let patched =
                scope.tree.hooks.patch_headless(
                  scope,
                  old_item,
                  inst,
                  spec,
                  parent_dom,
                  None,
                )
              case ffi.identical(patched, old_item) {
                True -> Nil
                False -> {
                  ffi.vec_set(olds, i, patched)
                  case whole {
                    True -> rebind_parent_vec(patched, olds, None)
                    False -> Nil
                  }
                }
              }
              stream_prefix_in_place(
                scope,
                parent_dom,
                olds,
                old_len,
                rest,
                i + 1,
                live_acc + 1,
                whole,
                end_anchor,
                up_anchor,
              )
            }
            _ ->
              patch_list_after_prefix(
                scope,
                parent_dom,
                olds,
                old_len,
                cur_list,
                i,
                live_acc,
                whole,
                end_anchor,
                up_anchor,
              )
          }
        }

        Lazy(_, _, _, _, _, _) | KeepAlive(_, _, _) | SlotOutlet(_) -> {
          let old_item = ffi.vec_get(olds, i)
          case
            patch_prefix_slow_item(
              scope,
              parent_dom,
              olds,
              old_len,
              old_item,
              new_item,
              i,
              whole,
              end_anchor,
            )
          {
            -1 ->
              patch_list_after_prefix(
                scope,
                parent_dom,
                olds,
                old_len,
                cur_list,
                i,
                live_acc,
                whole,
                end_anchor,
                up_anchor,
              )
            item_live ->
              stream_prefix_in_place(
                scope,
                parent_dom,
                olds,
                old_len,
                rest,
                i + 1,
                live_acc + item_live,
                whole,
                end_anchor,
                up_anchor,
              )
          }
        }

        Text(_) | Empty | Fragment(_) ->
          patch_list_after_prefix(
            scope,
            parent_dom,
            olds,
            old_len,
            cur_list,
            i,
            live_acc,
            whole,
            end_anchor,
            up_anchor,
          )
      }
  }
}

fn patch_prefix_slow_item(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
  i: Int,
  whole: Bool,
  end_anchor: Option(host_node),
) -> Int {
  case same_key_kind(old_item, new_item) {
    False -> -1
    True ->
      patch_prefix_matched_slow_item(
        scope,
        parent_dom,
        olds,
        old_len,
        old_item,
        new_item,
        i,
        whole,
        end_anchor,
      )
  }
}

fn patch_prefix_matched_slow_item(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
  i: Int,
  whole: Bool,
  end_anchor: Option(host_node),
) -> Int {
  let patched =
    patch_node_in_vec(
      scope,
      old_item,
      new_item,
      parent_dom,
      olds,
      i + 1,
      old_len,
      end_anchor,
    )
  case ffi.identical(patched, old_item) {
    True -> Nil
    False -> ffi.vec_set(olds, i, patched)
  }
  let item_live = mounted_live(patched)
  case whole && item_live > 0 {
    True ->
      case needs_rebind_after_patch(old_item, patched) {
        True -> rebind_parent_vec(patched, olds, None)
        False -> Nil
      }
    False -> Nil
  }
  item_live
}

fn patch_list_after_prefix(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  rest_list: List(Node(Erased)),
  prefix_i: Int,
  live_acc: Int,
  whole: Bool,
  end_anchor: Option(host_node),
  up_anchor: Option(fn() -> Option(host_node)),
) -> #(Vec(MountedNode(host_node)), Int) {
  let tree = scope.tree
  let host = tree.host
  let rest_news = ffi.vec_new()
  push_normalized_to_vec(rest_list, rest_news)
  let rest_len = ffi.vec_length(rest_news)
  case rest_len == 0 {
    True ->
      case prefix_i == 0 {
        True -> {
          case whole {
            True -> {
              release_vec(tree, olds, 0, old_len, False)
              host.clear_children(parent_dom)
            }
            False -> remove_old_range(tree, olds, 0, old_len - 1, parent_dom)
          }
          #(ffi.empty_vec(), 0)
        }
        False -> {
          remove_old_range(tree, olds, prefix_i, old_len - 1, parent_dom)
          ffi.vec_truncate(olds, prefix_i)
          case !whole && live_acc > 0 {
            True -> rebind_vec_children(olds, 0, prefix_i, up_anchor)
            False -> Nil
          }
          #(olds, live_acc)
        }
      }

    False -> {
      let new_len = prefix_i + rest_len
      let out = ffi.vec_copy_prefix(olds, prefix_i, new_len, MountedEmpty)

      // Fast common-suffix pass (zero `old_s`/`new_s` checks, zero `first_dom` allocs on remove!)
      let #(oe1, ne1) =
        scan_suffix_fast(
          scope,
          parent_dom,
          olds,
          rest_news,
          out,
          prefix_i,
          new_len,
          old_len - 1,
          rest_len - 1,
          end_anchor,
        )

      case ne1 < 0 {
        // Pure removal (e.g. single-row delete): skip 4-pointer scan & anchor computation!
        True ->
          case prefix_i <= oe1 {
            True -> remove_old_range(tree, olds, prefix_i, oe1, parent_dom)
            False -> Nil
          }
        False -> {
          let tail_after_suffix = case
            first_dom_in_vec(out, prefix_i + ne1 + 1, new_len)
          {
            Some(d) -> Some(d)
            None -> end_anchor
          }
          case oe1 < prefix_i {
            // Pure middle insertion
            True ->
              mount_range_offset(
                scope,
                rest_news,
                out,
                prefix_i,
                0,
                ne1,
                parent_dom,
                tail_after_suffix,
              )
            False -> {
              // 4-pointer scan (Head-Head, Tail-Tail, Keyed Head-Tail, Keyed Tail-Head):
              // handles 2-row swap & full reverse with ZERO Maps/LIS!
              let #(os, oe, ns, ne, tail_anchor) =
                scan_four_ends(
                  scope,
                  parent_dom,
                  olds,
                  rest_news,
                  out,
                  prefix_i,
                  prefix_i,
                  oe1,
                  0,
                  ne1,
                  tail_after_suffix,
                )

              // Remaining middle after 4-pointer convergence
              case os > oe && ns <= ne {
                True ->
                  mount_range_offset(
                    scope,
                    rest_news,
                    out,
                    prefix_i,
                    ns,
                    ne,
                    parent_dom,
                    tail_anchor,
                  )
                False ->
                  case ns > ne && os <= oe {
                    True -> remove_old_range(tree, olds, os, oe, parent_dom)
                    False ->
                      case os <= oe && ns <= ne {
                        True ->
                          reconcile_middle(
                            scope,
                            parent_dom,
                            olds,
                            rest_news,
                            out,
                            old_len,
                            new_len,
                            prefix_i,
                            os,
                            oe,
                            ns,
                            ne,
                            whole
                              && prefix_i == 0
                              && os == 0
                              && oe == old_len - 1
                              && ns == 0
                              && ne == rest_len - 1,
                            tail_anchor,
                          )
                        False -> Nil
                      }
                  }
              }
            }
          }
        }
      }

      let live_sum = sum_live_and_rebind(out, 0, new_len, up_anchor, 0)
      #(out, live_sum)
    }
  }
}

fn scan_suffix_fast(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  prefix_i: Int,
  new_len: Int,
  oe: Int,
  ne: Int,
  end_anchor: Option(host_node),
) -> #(Int, Int) {
  case oe < prefix_i || ne < 0 {
    True -> #(oe, ne)
    False -> {
      let old_e = ffi.vec_get(olds, oe)
      let new_e = ffi.vec_get(rest_news, ne)
      case same_key_kind(old_e, new_e) {
        False -> #(oe, ne)
        True -> {
          let anchor = case patch_ignores_anchor(old_e, new_e) {
            True -> None
            False ->
              case first_dom_in_vec(out, prefix_i + ne + 1, new_len) {
                Some(d) -> Some(d)
                None -> end_anchor
              }
          }
          let patched = patch_node(scope, old_e, new_e, parent_dom, anchor)
          ffi.vec_set(out, prefix_i + ne, patched)
          scan_suffix_fast(
            scope,
            parent_dom,
            olds,
            rest_news,
            out,
            prefix_i,
            new_len,
            oe - 1,
            ne - 1,
            end_anchor,
          )
        }
      }
    }
  }
}

fn scan_four_ends(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  prefix_i: Int,
  os: Int,
  oe: Int,
  ns: Int,
  ne: Int,
  tail_anchor: Option(host_node),
) -> #(Int, Int, Int, Int, Option(host_node)) {
  case os > oe || ns > ne {
    True -> #(os, oe, ns, ne, tail_anchor)
    False -> {
      let old_s = ffi.vec_get(olds, os)
      let new_s = ffi.vec_get(rest_news, ns)
      case same_key_kind(old_s, new_s) {
        // Branch 1: Head-Head (0 DOM moves)
        True -> {
          let patched =
            patch_node_in_vec(
              scope,
              old_s,
              new_s,
              parent_dom,
              olds,
              os + 1,
              oe + 1,
              tail_anchor,
            )
          ffi.vec_set(out, prefix_i + ns, patched)
          scan_four_ends(
            scope,
            parent_dom,
            olds,
            rest_news,
            out,
            prefix_i,
            os + 1,
            oe,
            ns + 1,
            ne,
            tail_anchor,
          )
        }
        False -> {
          let old_e = ffi.vec_get(olds, oe)
          let new_e = ffi.vec_get(rest_news, ne)
          case same_key_kind(old_e, new_e) {
            // Branch 2: Tail-Tail (0 DOM moves)
            True -> {
              let patched =
                patch_node_in_vec(
                  scope,
                  old_e,
                  new_e,
                  parent_dom,
                  olds,
                  0,
                  0,
                  tail_anchor,
                )
              ffi.vec_set(out, prefix_i + ne, patched)
              let next_tail = case first_dom(patched) {
                Some(d) -> Some(d)
                None -> tail_anchor
              }
              scan_four_ends(
                scope,
                parent_dom,
                olds,
                rest_news,
                out,
                prefix_i,
                os,
                oe - 1,
                ns,
                ne - 1,
                next_tail,
              )
            }
            False ->
              case same_keyed_match(old_s, new_e) {
                // Branch 3: Keyed Head-Tail (1 DOM move to end of middle)
                True -> {
                  let patched =
                    patch_node_in_vec(
                      scope,
                      old_s,
                      new_e,
                      parent_dom,
                      olds,
                      os + 1,
                      oe + 1,
                      tail_anchor,
                    )
                  move_mounted(
                    scope.tree.host,
                    patched,
                    parent_dom,
                    tail_anchor,
                  )
                  ffi.vec_set(out, prefix_i + ne, patched)
                  let next_tail = case first_dom(patched) {
                    Some(d) -> Some(d)
                    None -> tail_anchor
                  }
                  scan_four_ends(
                    scope,
                    parent_dom,
                    olds,
                    rest_news,
                    out,
                    prefix_i,
                    os + 1,
                    oe,
                    ns,
                    ne - 1,
                    next_tail,
                  )
                }
                False ->
                  case same_keyed_match(old_e, new_s) {
                    // Branch 4: Keyed Tail-Head (1 DOM move to start of middle)
                    True -> {
                      let head_anchor = case first_dom_in_vec(olds, os, oe) {
                        Some(d) -> Some(d)
                        None -> tail_anchor
                      }
                      let patched =
                        patch_node_in_vec(
                          scope,
                          old_e,
                          new_s,
                          parent_dom,
                          olds,
                          0,
                          0,
                          tail_anchor,
                        )
                      move_mounted(
                        scope.tree.host,
                        patched,
                        parent_dom,
                        head_anchor,
                      )
                      ffi.vec_set(out, prefix_i + ns, patched)
                      scan_four_ends(
                        scope,
                        parent_dom,
                        olds,
                        rest_news,
                        out,
                        prefix_i,
                        os,
                        oe - 1,
                        ns + 1,
                        ne,
                        tail_anchor,
                      )
                    }
                    False -> #(os, oe, ns, ne, tail_anchor)
                  }
              }
          }
        }
      }
    }
  }
}

fn mount_range_offset(
  scope: RenderScope(host_node),
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  prefix_i: Int,
  idx: Int,
  end_idx: Int,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> Nil {
  case idx > end_idx {
    True -> Nil
    False -> {
      let m = mount_node(scope, ffi.vec_get(rest_news, idx), parent_dom, anchor)
      ffi.vec_set(out, prefix_i + idx, m)
      mount_range_offset(
        scope,
        rest_news,
        out,
        prefix_i,
        idx + 1,
        end_idx,
        parent_dom,
        anchor,
      )
    }
  }
}

fn remove_old_range(
  tree: Tree(host_node),
  olds: Vec(MountedNode(host_node)),
  idx: Int,
  end_idx: Int,
  parent_dom: host_node,
) -> Nil {
  case idx > end_idx {
    True -> Nil
    False -> {
      unmount_and_remove(tree, ffi.vec_get(olds, idx), parent_dom, False)
      remove_old_range(tree, olds, idx + 1, end_idx, parent_dom)
    }
  }
}

fn reconcile_middle(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  old_len: Int,
  new_len: Int,
  prefix_i: Int,
  old_start: Int,
  old_end: Int,
  new_start: Int,
  new_end: Int,
  can_full_wipe: Bool,
  end_anchor: Option(host_node),
) -> Nil {
  let tree = scope.tree
  let host = tree.host
  let to_match = new_end - new_start + 1
  let out_start = prefix_i + new_start

  // Build keyed index map with FIFO duplicate-key chains in Int32Vec
  let key_head: MutMap(String, Int) = ffi.map_new()
  let key_tail: MutMap(String, Int) = ffi.map_new()
  let next_dup = ffi.int32_new(to_match)
  let unkeyed_news: Vec(Int) = ffi.vec_new()
  build_new_key_index(
    rest_news,
    new_start,
    0,
    to_match,
    key_head,
    key_tail,
    next_dup,
    unkeyed_news,
  )

  // Match old items against new items
  let sources = ffi.int32_new(to_match)
  let removed_olds: Vec(Int) = ffi.vec_new()
  let unkeyed_cursor = ffi.new_ref(0)
  let unkeyed_len = ffi.vec_length(unkeyed_news)

  let #(moved, gone) =
    match_olds_loop(
      scope,
      parent_dom,
      olds,
      rest_news,
      out,
      new_start,
      out_start,
      old_end,
      end_anchor,
      key_head,
      next_dup,
      unkeyed_news,
      unkeyed_cursor,
      unkeyed_len,
      sources,
      removed_olds,
      old_start,
      False,
      -1,
      0,
    )

  // O(1) Full Replacement Wipe fast path (e.g. `replace1k`!)
  case can_full_wipe && gone == old_len {
    True -> {
      release_vec(tree, olds, 0, old_len, False)
      host.clear_children(parent_dom)
      mount_range_offset(
        scope,
        rest_news,
        out,
        0,
        0,
        new_len - 1,
        parent_dom,
        None,
      )
    }
    False -> {
      // Remove unmatched old items
      remove_old_indices(
        tree,
        olds,
        removed_olds,
        0,
        ffi.vec_length(removed_olds),
        parent_dom,
      )

      case moved {
        // No matched items reordered: simply mount new items backward
        False ->
          place_unmoved_backward(
            scope,
            parent_dom,
            rest_news,
            out,
            sources,
            new_start,
            out_start,
            to_match - 1,
            end_anchor,
          )
        // Reordered: compute O(M log M) LIS and perform strictly minimal DOM moves!
        True -> {
          let #(lis_pos, lis_len) = compute_lis(sources, to_match)
          place_moved_backward(
            scope,
            parent_dom,
            rest_news,
            out,
            sources,
            lis_pos,
            lis_len - 1,
            new_start,
            out_start,
            to_match - 1,
            end_anchor,
          )
        }
      }
    }
  }
}

fn build_new_key_index(
  news: Vec(Node(Erased)),
  new_start: Int,
  rel: Int,
  to_match: Int,
  key_head: MutMap(String, Int),
  key_tail: MutMap(String, Int),
  next_dup: Int32Vec,
  unkeyed_news: Vec(Int),
) -> Nil {
  case rel >= to_match {
    True -> Nil
    False -> {
      ffi.int32_set(next_dup, rel, -1)
      case vnode_key(ffi.vec_get(news, new_start + rel)) {
        None -> ffi.vec_push(unkeyed_news, rel)
        Some(k) ->
          case ffi.map_get(key_tail, k) {
            None -> {
              ffi.map_set(key_head, k, rel)
              ffi.map_set(key_tail, k, rel)
            }
            Some(prev) -> {
              ffi.int32_set(next_dup, prev, rel)
              ffi.map_set(key_tail, k, rel)
            }
          }
      }
      build_new_key_index(
        news,
        new_start,
        rel + 1,
        to_match,
        key_head,
        key_tail,
        next_dup,
        unkeyed_news,
      )
    }
  }
}

fn pop_keyed_match(
  key_head: MutMap(String, Int),
  next_dup: Int32Vec,
  k: String,
) -> Option(Int) {
  case ffi.map_get(key_head, k) {
    None -> None
    Some(rel) -> {
      let next_rel = ffi.int32_get(next_dup, rel)
      case next_rel == -1 {
        True -> {
          let _ = ffi.map_delete(key_head, k)
          Nil
        }
        False -> ffi.map_set(key_head, k, next_rel)
      }
      Some(rel)
    }
  }
}

fn match_olds_loop(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  new_start: Int,
  out_start: Int,
  old_end: Int,
  after_anchor: Option(host_node),
  key_head: MutMap(String, Int),
  next_dup: Int32Vec,
  unkeyed_news: Vec(Int),
  unkeyed_cursor: Ref(Int),
  unkeyed_len: Int,
  sources: Int32Vec,
  removed_olds: Vec(Int),
  old_idx: Int,
  moved: Bool,
  max_new_pos: Int,
  gone: Int,
) -> #(Bool, Int) {
  case old_idx > old_end {
    True -> #(moved, gone)
    False -> {
      let old_item = ffi.vec_get(olds, old_idx)
      let match_opt = case mounted_key(old_item) {
        Some(k) -> pop_keyed_match(key_head, next_dup, k)
        None -> {
          let uc = ffi.get_ref(unkeyed_cursor)
          case uc < unkeyed_len {
            True -> {
              ffi.set_ref(unkeyed_cursor, uc + 1)
              Some(ffi.vec_get(unkeyed_news, uc))
            }
            False -> None
          }
        }
      }
      case match_opt {
        None -> {
          ffi.vec_push(removed_olds, old_idx)
          match_olds_loop(
            scope,
            parent_dom,
            olds,
            rest_news,
            out,
            new_start,
            out_start,
            old_end,
            after_anchor,
            key_head,
            next_dup,
            unkeyed_news,
            unkeyed_cursor,
            unkeyed_len,
            sources,
            removed_olds,
            old_idx + 1,
            moved,
            max_new_pos,
            gone + 1,
          )
        }
        Some(rel_new) -> {
          ffi.int32_set(sources, rel_new, old_idx + 1)
          let #(next_moved, next_max) = case rel_new < max_new_pos {
            True -> #(True, max_new_pos)
            False -> #(moved, rel_new)
          }
          let patched =
            patch_node_in_vec(
              scope,
              old_item,
              ffi.vec_get(rest_news, new_start + rel_new),
              parent_dom,
              olds,
              old_idx + 1,
              old_end + 1,
              after_anchor,
            )
          ffi.vec_set(out, out_start + rel_new, patched)
          match_olds_loop(
            scope,
            parent_dom,
            olds,
            rest_news,
            out,
            new_start,
            out_start,
            old_end,
            after_anchor,
            key_head,
            next_dup,
            unkeyed_news,
            unkeyed_cursor,
            unkeyed_len,
            sources,
            removed_olds,
            old_idx + 1,
            next_moved,
            next_max,
            gone,
          )
        }
      }
    }
  }
}

fn remove_old_indices(
  tree: Tree(host_node),
  olds: Vec(MountedNode(host_node)),
  removed: Vec(Int),
  idx: Int,
  len: Int,
  parent_dom: host_node,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let old_idx = ffi.vec_get(removed, idx)
      unmount_and_remove(tree, ffi.vec_get(olds, old_idx), parent_dom, False)
      remove_old_indices(tree, olds, removed, idx + 1, len, parent_dom)
    }
  }
}

fn place_unmoved_backward(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  sources: Int32Vec,
  new_start: Int,
  out_start: Int,
  rel: Int,
  running_anchor: Option(host_node),
) -> Nil {
  case rel < 0 {
    True -> Nil
    False -> {
      let out_idx = out_start + rel
      let item = case ffi.int32_get(sources, rel) == 0 {
        True -> {
          let m =
            mount_node(
              scope,
              ffi.vec_get(rest_news, new_start + rel),
              parent_dom,
              running_anchor,
            )
          ffi.vec_set(out, out_idx, m)
          m
        }
        False -> ffi.vec_get(out, out_idx)
      }
      let next_anchor = case first_dom(item) {
        Some(d) -> Some(d)
        None -> running_anchor
      }
      place_unmoved_backward(
        scope,
        parent_dom,
        rest_news,
        out,
        sources,
        new_start,
        out_start,
        rel - 1,
        next_anchor,
      )
    }
  }
}

/// O(M log M) Longest Increasing Subsequence over nonzero entries of `sources`.
fn compute_lis(sources: Int32Vec, len: Int) -> #(Int32Vec, Int) {
  let tails = ffi.int32_new(len)
  let tail_idx = ffi.int32_new(len)
  let prev = ffi.int32_new(len)
  let lis_len = lis_scan(sources, 0, len, tails, tail_idx, prev, 0)
  let lis_pos = ffi.int32_new(lis_len)
  case lis_len > 0 {
    True -> {
      let last_k = ffi.int32_get(tail_idx, lis_len - 1)
      lis_reconstruct(prev, lis_pos, lis_len - 1, last_k)
    }
    False -> Nil
  }
  #(lis_pos, lis_len)
}

fn lis_scan(
  sources: Int32Vec,
  r: Int,
  len: Int,
  tails: Int32Vec,
  tail_idx: Int32Vec,
  prev: Int32Vec,
  lis_len: Int,
) -> Int {
  case r >= len {
    True -> lis_len
    False -> {
      let v = ffi.int32_get(sources, r)
      case v == 0 {
        True -> lis_scan(sources, r + 1, len, tails, tail_idx, prev, lis_len)
        False ->
          case lis_len == 0 || v > ffi.int32_get(tails, lis_len - 1) {
            True -> {
              let p = case lis_len == 0 {
                True -> -1
                False -> ffi.int32_get(tail_idx, lis_len - 1)
              }
              ffi.int32_set(prev, r, p)
              ffi.int32_set(tails, lis_len, v)
              ffi.int32_set(tail_idx, lis_len, r)
              lis_scan(sources, r + 1, len, tails, tail_idx, prev, lis_len + 1)
            }
            False -> {
              let pos = lis_bsearch(tails, 0, lis_len - 1, v)
              let p = case pos == 0 {
                True -> -1
                False -> ffi.int32_get(tail_idx, pos - 1)
              }
              ffi.int32_set(prev, r, p)
              ffi.int32_set(tails, pos, v)
              ffi.int32_set(tail_idx, pos, r)
              lis_scan(sources, r + 1, len, tails, tail_idx, prev, lis_len)
            }
          }
      }
    }
  }
}

fn lis_bsearch(tails: Int32Vec, lo: Int, hi: Int, target: Int) -> Int {
  case lo >= hi {
    True -> lo
    False -> {
      let mid = lo + { hi - lo } / 2
      case ffi.int32_get(tails, mid) < target {
        True -> lis_bsearch(tails, mid + 1, hi, target)
        False -> lis_bsearch(tails, lo, mid, target)
      }
    }
  }
}

fn lis_reconstruct(prev: Int32Vec, lis_pos: Int32Vec, j: Int, k: Int) -> Nil {
  case j < 0 {
    True -> Nil
    False -> {
      ffi.int32_set(lis_pos, j, k)
      lis_reconstruct(prev, lis_pos, j - 1, ffi.int32_get(prev, k))
    }
  }
}

fn place_moved_backward(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  rest_news: Vec(Node(Erased)),
  out: Vec(MountedNode(host_node)),
  sources: Int32Vec,
  lis_pos: Int32Vec,
  lis_ptr: Int,
  new_start: Int,
  out_start: Int,
  rel: Int,
  running_anchor: Option(host_node),
) -> Nil {
  case rel < 0 {
    True -> Nil
    False -> {
      let out_idx = out_start + rel
      let #(item, next_lis_ptr) = case ffi.int32_get(sources, rel) == 0 {
        True -> {
          let m =
            mount_node(
              scope,
              ffi.vec_get(rest_news, new_start + rel),
              parent_dom,
              running_anchor,
            )
          ffi.vec_set(out, out_idx, m)
          #(m, lis_ptr)
        }
        False -> {
          let m = ffi.vec_get(out, out_idx)
          case lis_ptr >= 0 && ffi.int32_get(lis_pos, lis_ptr) == rel {
            // Stationary LIS node: ZERO DOM move!
            True -> #(m, lis_ptr - 1)
            False -> {
              move_mounted(scope.tree.host, m, parent_dom, running_anchor)
              #(m, lis_ptr)
            }
          }
        }
      }
      let next_anchor = case first_dom(item) {
        Some(d) -> Some(d)
        None -> running_anchor
      }
      place_moved_backward(
        scope,
        parent_dom,
        rest_news,
        out,
        sources,
        lis_pos,
        next_lis_ptr,
        new_start,
        out_start,
        rel - 1,
        next_anchor,
      )
    }
  }
}

fn sum_live_and_rebind(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  up: Option(fn() -> Option(host_node)),
  acc: Int,
) -> Int {
  case idx >= len {
    True -> acc
    False -> {
      let node = ffi.vec_get(vec, idx)
      let l = mounted_live(node)
      case l > 0 {
        True -> rebind_parent_vec(node, vec, up)
        False -> Nil
      }
      sum_live_and_rebind(vec, idx + 1, len, up, acc + l)
    }
  }
}

// --- Tree Snapshot Builder (consumed by `runtime.snapshot_tree` & `lui/server`) ---

pub fn snapshot_instance(
  inst: Instance(host_node),
  states_out: Vec(#(String, Erased)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Erased)))),
) -> SnapshotNode {
  let path = inst_path(inst)
  let is_failed = inst_is_failed(inst)
  let is_deferred = inst_flag(inst, f_deferred)
  case is_deferred {
    True -> ffi.vec_push(deferred_out, path)
    False -> Nil
  }

  let codec_opt: Option(StateCodec(Erased)) = inst_extra_opt(inst, "stateCodec")
  let encoded_state = case
    inst_flag(inst, f_restore) && !is_failed && !is_deferred,
    codec_opt
  {
    True, Some(codec) ->
      case ffi.try_call1(codec.encode, inst_model(inst)) {
        Ok(Ok(encoded)) -> {
          ffi.vec_push(states_out, #(path, encoded))
          Some(encoded)
        }
        _ -> None
      }
    _, _ -> None
  }

  // Snapshot any KeepAlive parked states owned by this instance
  case inst_has_coll(inst, "keptChildren") {
    True -> {
      let kept_states = ffi.vec_new()
      let kept_vec = inst_coll_values_vec(inst, "keptChildren")
      snapshot_kept_vec(kept_vec, 0, ffi.vec_length(kept_vec), kept_states)
      case ffi.vec_length(kept_states) > 0 {
        True -> ffi.vec_push(kept_out, #(path, ffi.vec_to_list(kept_states)))
        False -> Nil
      }
    }
    False -> Nil
  }

  let inner_snap =
    snapshot_mounted(inst_mounted(inst), states_out, deferred_out, kept_out)
  let children = case inner_snap {
    SnapEmpty -> []
    SnapFragment(cs) -> cs
    other -> [other]
  }
  SnapInstance(
    path: path,
    bare: False,
    failed: is_failed,
    deferred: is_deferred,
    encoded_state: encoded_state,
    children: children,
  )
}

fn snapshot_kept_vec(
  vec: Vec(KeptEntry(host_node)),
  idx: Int,
  len: Int,
  kept_states: Vec(#(String, Erased)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(vec, idx)
      let dummy_def = ffi.vec_new()
      let dummy_kept = ffi.vec_new()
      let _ =
        snapshot_mounted(entry.mounted, kept_states, dummy_def, dummy_kept)
      snapshot_kept_vec(vec, idx + 1, len, kept_states)
    }
  }
}

pub fn snapshot_mounted(
  node: MountedNode(host_node),
  states_out: Vec(#(String, Erased)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Erased)))),
) -> SnapshotNode {
  case node {
    MountedEmpty -> SnapEmpty
    MountedText(_, content) -> SnapText(content: content)
    MountedElement(
      tag: tag,
      namespace: ns,
      class_name: class_name,
      attrs: attrs,
      styles: styles,
      children: children,
      ..,
    ) ->
      SnapElement(
        tag: tag,
        is_svg: same_namespace(ns, Svg),
        class_name: class_name,
        attrs: attrs,
        styles: styles,
        children: snapshot_vec(
          children,
          0,
          ffi.vec_length(children),
          states_out,
          deferred_out,
          kept_out,
          [],
        ),
      )
    MountedFragment(children, _) ->
      SnapFragment(
        children: snapshot_vec(
          children,
          0,
          ffi.vec_length(children),
          states_out,
          deferred_out,
          kept_out,
          [],
        ),
      )
    MountedLazy(_, _, _, _, _, inner, _) ->
      snapshot_mounted(inner, states_out, deferred_out, kept_out)
    MountedChild(_, _, _, inst) ->
      snapshot_instance(inst, states_out, deferred_out, kept_out)
    MountedHeadless(_, _, inst) ->
      snapshot_instance(inst, states_out, deferred_out, kept_out)
    MountedSlotOutlet(outlet) ->
      snapshot_mounted(
        ffi.get_ref(outlet.inner),
        states_out,
        deferred_out,
        kept_out,
      )
    MountedKeepAlive(_, _, _, inner) ->
      snapshot_mounted(ffi.get_ref(inner), states_out, deferred_out, kept_out)
  }
}

fn snapshot_vec(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  states_out: Vec(#(String, Erased)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Erased)))),
  acc_rev: List(SnapshotNode),
) -> List(SnapshotNode) {
  case idx >= len {
    True -> list.reverse(acc_rev)
    False -> {
      let s =
        snapshot_mounted(
          ffi.vec_get(vec, idx),
          states_out,
          deferred_out,
          kept_out,
        )
      snapshot_vec(vec, idx + 1, len, states_out, deferred_out, kept_out, [
        s,
        ..acc_rev
      ])
    }
  }
}
