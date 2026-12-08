@target(javascript)
import gleam/int
@target(javascript)
import gleam/json.{type Json}
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import lui/codec.{type Codec}
@target(javascript)
import lui/component.{type Component}
@target(javascript)
import lui/head.{type ResolvedHead}
@target(javascript)
import lui/internal/attribute.{type Namespace, Html, Svg}
@target(javascript)
import lui/internal/ffi.{
  type Erased, type Int32Vec, type MutMap, type MutSet, type Ref, type Vec,
}
@target(javascript)
import lui/internal/instance.{type Instance}
@target(javascript)
import lui/internal/keep_alive_engine.{
  type KaEnv, type KaNodeKind, KaElement, KaEnv, KaFragment, KaInner, KaInst,
  KaLeaf, KaOutlet,
}
@target(javascript)
import lui/internal/mount_engine.{type MountEnv, MountEnv}
@target(javascript)
import lui/internal/path_ns
@target(javascript)
import lui/internal/policy
@target(javascript)
import lui/internal/slot_engine.{type SlotOps}
@target(javascript)
import lui/renderer.{
  type EventDispatchResult, type Host, type HostEventRecord, type LogEntry,
  type LogKind, type MountOptions, type SnapshotNode, EventDispatchResult,
  HostEventRecord, LogKept, SnapElement, SnapEmpty, SnapFragment, SnapInstance,
  SnapText,
}
@target(javascript)
import lui/view.{
  type Attr, type ChildSpec, type ElementKey, type EventHandler,
  type EventOptions, type EventPayload, type HeadlessSpec, type KeepAlivePolicy,
  type MountHook, type Node, type NodeKind, type PropValue, Attribute,
  BoundEventKind, ChildKindNode, DynamicEventKind, ElementKind, EmptyKind,
  EventOptions, FragmentKind, HeadlessKind, KeepAliveKind, Keyed, LazyKind,
  NeverPrevent, NoKey, PreventAlways, PreventOnHandled, Property, RefKey,
  SlotKind, StaticEventKind, StringProp, TextKind,
}

// --- Type Aliases for Erased Component Definitions ---

@target(javascript)
pub type ErasedComponent =
  Component(Erased, Erased, Erased, Erased)

// --- Runtime Hook Callbacks (breaks kernel <-> runtime dependency cleanly) ---

@target(javascript)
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
    on_unpark_instance: fn(Tree(host_node), Instance(host_node)) -> Nil,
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

@target(javascript)
/// Opaque per-element event binding stored on `MountedElement.events`.
/// Backed by a monomorphic 3-field JS binding in `src/lui_ffi.mjs` so live
/// browser updates mutate `owner` and `handlers` in place with zero allocations
/// and zero DOM wrapper touches when event names are unchanged.
pub type ElementEvents(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_none")
fn ev_none() -> ElementEvents(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_is_none")
fn ev_is_none(ev: ElementEvents(host_node)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_new_browser")
fn ev_new_browser(
  tree: Tree(host_node),
  owner: Instance(host_node),
  handlers: List(EventHandler(Erased)),
) -> ElementEvents(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_is_browser")
fn ev_is_browser(ev: ElementEvents(host_node)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_update_browser")
fn ev_update_browser(
  ev: ElementEvents(host_node),
  owner: Instance(host_node),
  handlers: List(EventHandler(Erased)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_browser_tree")
fn ev_browser_tree(ev: ElementEvents(host_node)) -> Tree(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_browser_owner")
fn ev_browser_owner(ev: ElementEvents(host_node)) -> Instance(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_handlers")
fn ev_handlers(ev: ElementEvents(host_node)) -> List(EventHandler(Erased))

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_new_record")
fn ev_new_record(
  handlers: List(EventHandler(Erased)),
  state: EventRecordState(host_node),
) -> ElementEvents(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_is_record")
fn ev_is_record(ev: ElementEvents(host_node)) -> Bool

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_record_state")
fn ev_record_state(ev: ElementEvents(host_node)) -> EventRecordState(host_node)

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_set_handlers")
fn ev_set_handlers(
  ev: ElementEvents(host_node),
  handlers: List(EventHandler(Erased)),
) -> Nil

@target(javascript)
@external(javascript, "../../lui_ffi.mjs", "ev_new_individual")
fn ev_new_individual(
  handlers: List(EventHandler(Erased)),
) -> ElementEvents(host_node)

@target(javascript)
/// Per-root event-binding strategy selected once at mount/hydrate time so browser
/// roots never reference generic record-host or individual-handler implementations.
pub type EventOps(host_node) {
  EventOps(
    attach: fn(
      Tree(host_node),
      Instance(host_node),
      host_node,
      List(EventHandler(Erased)),
    ) -> ElementEvents(host_node),
    patch: fn(
      Tree(host_node),
      Instance(host_node),
      host_node,
      ElementEvents(host_node),
      List(EventHandler(Erased)),
    ) -> ElementEvents(host_node),
    always_live: Bool,
  )
}

@target(javascript)
/// Optional runtime event log & root-emit buffer (allocated only for logged roots such as `play`).
pub type LogBuffer {
  LogBuffer(entries: Vec(LogEntry), seq: Ref(Int), emitted_root: Vec(Erased))
}

@target(javascript)
/// Per-root browser fast-path ops record (single checked writer + unboxed moves + zero-closure live events).
pub type BrowserOps(h) {
  BrowserOps(
    create_checked_or: fn(Namespace, String, h) -> h,
    insert_before_raw: fn(h, h, h, h) -> Nil,
    write_attr: fn(h, String, String, Bool) -> Nil,
    bind_events: fn(h, ElementEvents(h), Bool) -> Nil,
  )
}

@target(javascript)
/// Unified host-parameterized DOM adoption adapter (Candidate #3).
/// Constructed exclusively by `lui/internal/dom_adoption` (`browser` or `on_host`)
/// so `browser_host.mount_with` bundles stay 100% free of adoption code and FFI.
pub type AdoptionAdapter(h) {
  AdoptionAdapter(
    host: Host(h),
    live_ops: Option(BrowserOps(h)),
    is_svg_element: fn(h) -> Bool,
    matches_element: fn(h, Namespace, String, Option(String)) -> Bool,
    capture_dirty_control: fn(h, String) -> Nil,
    reconcile_adopted_attrs: fn(
      h,
      Namespace,
      String,
      List(Attr),
      List(#(String, String)),
    ) -> Nil,
    try_apply: fn(h, Namespace, String, List(Attr), List(#(String, String))) ->
      Bool,
    adopt_next_element: Option(
      fn(
        Ref(h),
        h,
        Namespace,
        String,
        String,
        List(Attr),
        List(#(String, String)),
      ) -> h,
    ),
    adopt_single_text: Option(fn(h, String) -> h),
    first_or_end: fn(h, h) -> h,
    next_or_end: fn(h, h) -> h,
  )
}

@target(javascript)
/// Hydration state decoder callback injected from `lui/html/hydrate` so core
/// mount-only modules (`kernel`, `runtime`, `browser_host`) never import `lui/codec` values.
pub type RestoreSaved =
  fn(String, Option(Codec(Erased))) -> Result(Option(Erased), String)

// --- Core Runtime & Kernel State Types ---

@target(javascript)
pub type Tree(host_node) {
  Tree(
    host: Host(host_node),
    container: host_node,
    root_namespace: Namespace,
    opts: MountOptions,
    hooks: RuntimeHooks(host_node),
    event_ops: EventOps(host_node),
    browser_ops: Option(BrowserOps(host_node)),
    adoption: Option(AdoptionAdapter(host_node)),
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
    observers_dirty: MutSet(Instance(host_node)),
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
    restore_saved: Option(RestoreSaved),
    features: MutMap(String, Erased),
    log_buffer: Option(LogBuffer),
    shared_rounds: Ref(Int),
    disposed: Ref(Bool),
  )
}

@target(javascript)
pub type PendingOnChange(host_node) {
  PendingOnChange(
    reader: Instance(host_node),
    on_change: fn(Erased) -> Option(Erased),
    value: Erased,
  )
}

@target(javascript)
pub type ActiveMount(host_node) =
  mount_engine.ActiveMount(host_node)

@target(javascript)
pub type SlotOutletState(host_node) =
  slot_engine.SlotOutletState(host_node, MountedNode(host_node), Node(Erased))

@target(javascript)
pub type KeptEntry(host_node) =
  keep_alive_engine.KeptEntry(host_node, MountedNode(host_node))

@target(javascript)
/// Unboxed hydration cursor using `parent_dom` itself as the end-of-siblings sentinel.
pub type HydrationCursor(host_node) {
  HydrationCursor(
    parent_dom: host_node,
    current: Ref(host_node),
    preserve_foreign: Bool,
    adapter: AdoptionAdapter(host_node),
  )
}

@target(javascript)
pub fn make_hydration_cursor(
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  preserve_foreign: Bool,
) -> HydrationCursor(host_node) {
  HydrationCursor(
    parent_dom: parent_dom,
    current: ffi.new_ref(adapter.first_or_end(parent_dom, parent_dom)),
    preserve_foreign: preserve_foreign,
    adapter: adapter,
  )
}

@target(javascript)
pub fn cursor_current_opt(
  cursor: HydrationCursor(host_node),
) -> Option(host_node) {
  let cur = ffi.get_ref(cursor.current)
  case ffi.identical(cur, cursor.parent_dom) {
    True -> None
    False -> Some(cur)
  }
}

@target(javascript)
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

@target(javascript)
pub fn scope_path_prefix(scope: RenderScope(host_node)) -> String {
  case scope.path_prefix {
    Some(p) -> p
    None -> instance.path(scope.tree_parent)
  }
}

@target(javascript)
pub fn ensure_in_id_map(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case instance.is_in_id_map(inst) {
    True -> Nil
    False -> {
      instance.set_in_id_map(inst, True)
      ffi.map_set(tree.instances_by_id, instance.id(inst), inst)
    }
  }
}

@target(javascript)
pub type EventRecordState(host_node) =
  Ref(#(Instance(host_node), List(EventHandler(Erased))))

@target(javascript)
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
  MountedHeadless(
    key: String,
    comp_name: String,
    def_id: Int,
    instance: Instance(host_node),
  )
  MountedSlotOutlet(outlet: SlotOutletState(host_node))
  MountedKeepAlive(
    key: String,
    policy: KeepAlivePolicy,
    owner: Instance(host_node),
    inner: Ref(MountedNode(host_node)),
  )
}

// --- Key & Normalization Helpers ---

@target(javascript)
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

@target(javascript)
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
    | MountedHeadless(_, _, _, _)
    | MountedSlotOutlet(_)
    | MountedKeepAlive(_, _, _, _) -> False
  }
}

@target(javascript)
fn is_unkeyed_vnode_kind(node: Node(Erased), kind: NodeKind) -> Bool {
  case kind {
    ElementKind ->
      case view.element_key(node) {
        NoKey -> True
        Keyed(_) -> False
      }
    TextKind | EmptyKind | FragmentKind -> True
    LazyKind -> view.lazy_key(node) == ""
    ChildKindNode | HeadlessKind | KeepAliveKind | SlotKind -> False
  }
}

@target(javascript)
/// Zero-allocation structural key equivalence between a mounted node and a VNode.
/// Returns `True` when both are unkeyed OR both have identical key kind, key string,
/// and component definition / local implementation token.
fn same_key_kind(old: MountedNode(host_node), new: Node(Erased)) -> Bool {
  same_key_kind_tagged(old, new, view.node_kind(new))
}

@target(javascript)
fn same_key_kind_tagged(
  old: MountedNode(host_node),
  new: Node(Erased),
  kind: NodeKind,
) -> Bool {
  case old, kind {
    MountedChild(ok, on, ot, _), ChildKindNode ->
      view.child_identity_matches(new, ok, on, ot)
    MountedHeadless(ok, on, od, _), HeadlessKind ->
      view.headless_identity_matches(new, ok, on, od)
    MountedElement(key: Keyed(ok), ..), ElementKind ->
      case view.element_key(new) {
        Keyed(nk) -> ok == nk
        NoKey -> False
      }
    MountedElement(key: NoKey, ..), ElementKind ->
      case view.element_key(new) {
        NoKey -> True
        Keyed(_) -> False
      }
    MountedLazy(ok, _, _, _, _, _, _), LazyKind -> ok == view.lazy_key(new)
    MountedKeepAlive(ok, _, _, _), KeepAliveKind ->
      ok == view.keep_alive_key(new)
    MountedSlotOutlet(outlet), SlotKind -> outlet.name == view.slot_name(new)
    _, _ -> is_unkeyed_mounted(old) && is_unkeyed_vnode_kind(new, kind)
  }
}

@target(javascript)
/// Zero-allocation keyed-only match for cross-end 4-pointer swaps/reversals.
fn same_keyed_match_tagged(
  old: MountedNode(host_node),
  new: Node(Erased),
  kind: NodeKind,
) -> Bool {
  case old, kind {
    MountedChild(ok, on, ot, _), ChildKindNode ->
      view.child_identity_matches(new, ok, on, ot)
    MountedHeadless(ok, on, od, _), HeadlessKind ->
      view.headless_identity_matches(new, ok, on, od)
    MountedElement(key: Keyed(ok), ..), ElementKind ->
      case view.element_key(new) {
        Keyed(nk) -> ok == nk
        NoKey -> False
      }
    MountedLazy(ok, _, _, _, _, _, _), LazyKind ->
      ok != "" && ok == view.lazy_key(new)
    MountedKeepAlive(ok, _, _, _), KeepAliveKind ->
      ok == view.keep_alive_key(new)
    MountedSlotOutlet(outlet), SlotKind -> outlet.name == view.slot_name(new)
    _, _ -> False
  }
}

@target(javascript)
fn format_child_vnode_key(spec: ChildSpec(Erased)) -> Option(String) {
  let name = view.child_name(spec)
  let key = view.child_key(spec)
  case view.child_kind_token(spec) {
    0 -> Some("c:" <> name <> "\u{0000}" <> key)
    tok ->
      Some(
        "c:" <> name <> "\u{0000}" <> key <> "\u{0000}" <> int.to_string(tok),
      )
  }
}

@target(javascript)
fn format_headless_vnode_key(spec: HeadlessSpec(Erased)) -> Option(String) {
  Some(
    "h:"
    <> view.headless_name(spec)
    <> "\u{0000}"
    <> view.headless_key(spec)
    <> "\u{0000}"
    <> int.to_string(view.headless_def_id(spec)),
  )
}

@target(javascript)
pub fn vnode_key(node: Node(Erased)) -> Option(String) {
  case view.node_kind(node) {
    ElementKind ->
      case view.element_key(node) {
        Keyed(k) -> Some("e:" <> k)
        NoKey -> None
      }
    TextKind | EmptyKind | FragmentKind -> None
    ChildKindNode -> view.with_child_spec0(node, format_child_vnode_key, None)
    HeadlessKind ->
      view.with_headless_spec0(node, format_headless_vnode_key, None)
    LazyKind ->
      case view.lazy_key(node) {
        "" -> None
        k -> Some("l:" <> k)
      }
    KeepAliveKind -> Some("k:" <> view.keep_alive_key(node))
    SlotKind -> Some("s:" <> view.slot_name(node))
  }
}

@target(javascript)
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
    MountedHeadless(key, comp_name, def_id, _) ->
      Some(
        "h:"
        <> comp_name
        <> "\u{0000}"
        <> key
        <> "\u{0000}"
        <> int.to_string(def_id),
      )
    MountedLazy(key, _, _, _, _, _, _) ->
      case key {
        "" -> None
        k -> Some("l:" <> k)
      }
    MountedKeepAlive(key, _, _, _) -> Some("k:" <> key)
    MountedSlotOutlet(outlet) -> Some("s:" <> outlet.name)
  }
}

@target(javascript)
pub fn mounted_live(node: MountedNode(host_node)) -> Int {
  case node {
    MountedEmpty -> 0
    MountedText(_, _) -> 0
    MountedElement(live: live, ..) -> live
    MountedFragment(_, live) -> live
    MountedLazy(_, _, _, _, _, _, live) -> live
    MountedChild(_, _, _, _) -> 1
    MountedHeadless(_, _, _, _) -> 1
    MountedSlotOutlet(_) -> 1
    MountedKeepAlive(_, _, _, _) -> 1
  }
}

@target(javascript)
pub fn normalize_single(node: Node(Erased)) -> Node(Erased) {
  case view.node_kind(node) {
    FragmentKind ->
      case view.normalize_children(view.fragment_nodes(node)) {
        [] -> view.empty()
        [single] -> single
        many -> view.fragment(many)
      }
    TextKind ->
      case view.text_content(node) {
        "" -> view.empty()
        _ -> node
      }
    ElementKind
    | LazyKind
    | ChildKindNode
    | HeadlessKind
    | SlotKind
    | KeepAliveKind
    | EmptyKind -> node
  }
}

// --- DOM Geometry, Anchor Resolution & Movement ---

@target(javascript)
pub fn first_dom(node: MountedNode(host_node)) -> Option(host_node) {
  case node {
    MountedEmpty -> None
    MountedText(dom, _) -> Some(dom)
    MountedElement(dom: dom, ..) -> Some(dom)
    MountedFragment(children, _) ->
      first_dom_in_vec(children, 0, ffi.vec_length(children))
    MountedLazy(_, _, _, _, _, inner, _) -> first_dom(inner)
    MountedChild(_, _, _, inst) -> first_dom(instance.mounted(inst))
    MountedHeadless(_, _, _, inst) -> first_dom(instance.mounted(inst))
    MountedSlotOutlet(outlet) -> first_dom(ffi.get_ref(outlet.inner))
    MountedKeepAlive(_, _, _, inner) -> first_dom(ffi.get_ref(inner))
  }
}

@target(javascript)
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

@target(javascript)
pub fn last_dom(node: MountedNode(host_node)) -> Option(host_node) {
  case node {
    MountedEmpty -> None
    MountedText(dom, _) -> Some(dom)
    MountedElement(dom: dom, ..) -> Some(dom)
    MountedFragment(children, _) ->
      last_dom_in_vec(children, ffi.vec_length(children) - 1)
    MountedLazy(_, _, _, _, _, inner, _) -> last_dom(inner)
    MountedChild(_, _, _, inst) -> last_dom(instance.mounted(inst))
    MountedHeadless(_, _, _, inst) -> last_dom(instance.mounted(inst))
    MountedSlotOutlet(outlet) -> last_dom(ffi.get_ref(outlet.inner))
    MountedKeepAlive(_, _, _, inner) -> last_dom(ffi.get_ref(inner))
  }
}

@target(javascript)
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

@target(javascript)
fn first_dom_or_end(node: MountedNode(host_node), end: host_node) -> host_node {
  case node {
    MountedEmpty -> end
    MountedText(dom, _) -> dom
    MountedElement(dom: dom, ..) -> dom
    MountedFragment(children, _) ->
      first_dom_in_vec_or_end(children, 0, ffi.vec_length(children), end)
    MountedLazy(_, _, _, _, _, inner, _) -> first_dom_or_end(inner, end)
    MountedChild(_, _, _, inst) -> first_dom_or_end(instance.mounted(inst), end)
    MountedHeadless(_, _, _, inst) ->
      first_dom_or_end(instance.mounted(inst), end)
    MountedSlotOutlet(outlet) ->
      first_dom_or_end(ffi.get_ref(outlet.inner), end)
    MountedKeepAlive(_, _, _, inner) ->
      first_dom_or_end(ffi.get_ref(inner), end)
  }
}

@target(javascript)
fn first_dom_in_vec_or_end(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  end: host_node,
) -> host_node {
  case idx >= len {
    True -> end
    False -> {
      let d = first_dom_or_end(ffi.vec_get(vec, idx), end)
      case ffi.identical(d, end) {
        False -> d
        True -> first_dom_in_vec_or_end(vec, idx + 1, len, end)
      }
    }
  }
}

@target(javascript)
fn insert_dom_raw(
  tree: Tree(host_node),
  parent_dom: host_node,
  dom: host_node,
  raw_anchor: host_node,
  end_sentinel: host_node,
) -> Nil {
  case tree.browser_ops {
    Some(ops) ->
      ops.insert_before_raw(parent_dom, dom, raw_anchor, end_sentinel)
    None ->
      case ffi.identical(raw_anchor, end_sentinel) {
        True -> tree.host.append_child(parent_dom, dom)
        False -> tree.host.insert_before(parent_dom, dom, Some(raw_anchor))
      }
  }
}

@target(javascript)
/// Move `node` before `raw_anchor` AND return its first DOM node (or `raw_anchor` if empty)
/// in a single unboxed traversal (eliminating `first_dom` + `Some` boxing in 4-pointer scans).
fn move_mounted_and_first(
  tree: Tree(host_node),
  node: MountedNode(host_node),
  target_dom: host_node,
  raw_anchor: host_node,
  end_sentinel: host_node,
) -> host_node {
  case node {
    MountedEmpty -> raw_anchor
    MountedText(dom, _) -> {
      insert_dom_raw(tree, target_dom, dom, raw_anchor, end_sentinel)
      dom
    }
    MountedElement(dom: dom, ..) -> {
      insert_dom_raw(tree, target_dom, dom, raw_anchor, end_sentinel)
      dom
    }
    MountedFragment(children, _) ->
      move_vec_and_first(
        tree,
        children,
        0,
        ffi.vec_length(children),
        target_dom,
        raw_anchor,
        end_sentinel,
        raw_anchor,
      )
    MountedLazy(_, _, _, _, _, inner, _) ->
      move_mounted_and_first(tree, inner, target_dom, raw_anchor, end_sentinel)
    MountedChild(_, _, _, inst) ->
      move_mounted_and_first(
        tree,
        instance.mounted(inst),
        target_dom,
        raw_anchor,
        end_sentinel,
      )
    MountedHeadless(_, _, _, inst) ->
      move_mounted_and_first(
        tree,
        instance.mounted(inst),
        target_dom,
        raw_anchor,
        end_sentinel,
      )
    MountedSlotOutlet(outlet) ->
      move_mounted_and_first(
        tree,
        ffi.get_ref(outlet.inner),
        target_dom,
        raw_anchor,
        end_sentinel,
      )
    MountedKeepAlive(_, _, _, inner) ->
      move_mounted_and_first(
        tree,
        ffi.get_ref(inner),
        target_dom,
        raw_anchor,
        end_sentinel,
      )
  }
}

@target(javascript)
fn move_vec_and_first(
  tree: Tree(host_node),
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target_dom: host_node,
  raw_anchor: host_node,
  end_sentinel: host_node,
  first_found: host_node,
) -> host_node {
  case idx >= len {
    True -> first_found
    False -> {
      let child_first =
        move_mounted_and_first(
          tree,
          ffi.vec_get(vec, idx),
          target_dom,
          raw_anchor,
          end_sentinel,
        )
      let next_first = case ffi.identical(first_found, raw_anchor) {
        True -> child_first
        False -> first_found
      }
      move_vec_and_first(
        tree,
        vec,
        idx + 1,
        len,
        target_dom,
        raw_anchor,
        end_sentinel,
        next_first,
      )
    }
  }
}

@target(javascript)
pub fn insert_dom(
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

@target(javascript)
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
      move_mounted(host, instance.mounted(inst), target_dom, anchor)
    MountedHeadless(_, _, _, inst) ->
      move_mounted(host, instance.mounted(inst), target_dom, anchor)
    MountedSlotOutlet(outlet) ->
      move_mounted(host, ffi.get_ref(outlet.inner), target_dom, anchor)
    MountedKeepAlive(_, _, _, inner) ->
      move_mounted(host, ffi.get_ref(inner), target_dom, anchor)
  }
}

@target(javascript)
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

@target(javascript)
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
      remove_mounted_dom(host, instance.mounted(inst), parent_dom)
    MountedHeadless(_, _, _, inst) ->
      remove_mounted_dom(host, instance.mounted(inst), parent_dom)
    MountedSlotOutlet(outlet) ->
      remove_mounted_dom(host, ffi.get_ref(outlet.inner), parent_dom)
    MountedKeepAlive(_, _, _, inner) ->
      remove_mounted_dom(host, ffi.get_ref(inner), parent_dom)
  }
}

@target(javascript)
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

@target(javascript)
fn call_up_opt(up: Option(fn() -> Option(host_node))) -> Option(host_node) {
  case up {
    Some(f) -> f()
    None -> None
  }
}

@target(javascript)
/// Resolve the DOM anchor immediately following `inst` when `inst` re-renders itself.
/// O(1) fast path via `next_sibling(last_dom)` when non-empty; walks parent child vec
/// only when `inst` currently renders 0 DOM nodes (`Empty` -> non-`Empty`).
pub fn resolve_anchor_after_instance(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Option(host_node) {
  case last_dom(instance.mounted(inst)) {
    Some(d) -> tree.host.next_sibling(d)
    None ->
      case instance.parent_children(inst) {
        Some(vec) ->
          anchor_after_matching_in_vec(
            vec,
            instance.id(inst),
            is_target_instance,
            instance.parent_anchor_up(inst),
          )
        None ->
          case instance.parent_anchor_up(inst) {
            Some(up) -> up()
            None -> instance.parent_anchor(inst)
          }
      }
  }
}

@target(javascript)
pub fn resolve_anchor_after_outlet(
  tree: Tree(host_node),
  outlet: SlotOutletState(host_node),
) -> Option(host_node) {
  case last_dom(ffi.get_ref(outlet.inner)) {
    Some(d) -> tree.host.next_sibling(d)
    None ->
      case ffi.get_ref(outlet.parent_children) {
        Some(vec) ->
          anchor_after_matching_in_vec(
            vec,
            outlet.id,
            is_target_outlet,
            ffi.get_ref(outlet.parent_anchor_up),
          )
        None -> call_up_opt(ffi.get_ref(outlet.parent_anchor_up))
      }
  }
}

@target(javascript)
fn anchor_after_matching_in_vec(
  vec: Vec(MountedNode(host_node)),
  target_id: Int,
  match_leaf: fn(MountedNode(host_node), Int) -> Bool,
  up: Option(fn() -> Option(host_node)),
) -> Option(host_node) {
  let len = ffi.vec_length(vec)
  case find_matching_index(vec, 0, len, target_id, match_leaf) {
    -1 -> call_up_opt(up)
    idx ->
      case first_dom_in_vec(vec, idx + 1, len) {
        Some(d) -> Some(d)
        None -> call_up_opt(up)
      }
  }
}

@target(javascript)
fn find_matching_index(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  target_id: Int,
  match_leaf: fn(MountedNode(host_node), Int) -> Bool,
) -> Int {
  case idx >= len {
    True -> -1
    False ->
      case contains_matching(ffi.vec_get(vec, idx), target_id, match_leaf) {
        True -> idx
        False -> find_matching_index(vec, idx + 1, len, target_id, match_leaf)
      }
  }
}

@target(javascript)
fn contains_matching(
  node: MountedNode(host_node),
  target_id: Int,
  match_leaf: fn(MountedNode(host_node), Int) -> Bool,
) -> Bool {
  case node {
    MountedLazy(_, _, _, _, _, inner, _) ->
      contains_matching(inner, target_id, match_leaf)
    MountedKeepAlive(_, _, _, inner) ->
      contains_matching(ffi.get_ref(inner), target_id, match_leaf)
    MountedFragment(children, _) ->
      find_matching_index(
        children,
        0,
        ffi.vec_length(children),
        target_id,
        match_leaf,
      )
      != -1
    _ -> match_leaf(node, target_id)
  }
}

@target(javascript)
fn is_target_instance(node: MountedNode(host_node), target_id: Int) -> Bool {
  case node {
    MountedChild(_, _, _, inst) | MountedHeadless(_, _, _, inst) ->
      instance.id(inst) == target_id
    _ -> False
  }
}

@target(javascript)
fn is_target_outlet(node: MountedNode(host_node), target_id: Int) -> Bool {
  case node {
    MountedSlotOutlet(outlet) -> outlet.id == target_id
    _ -> False
  }
}

@target(javascript)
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
        None -> instance.set_parent_vec(inst, vec)
        Some(_) -> instance.bind_vec(inst, Some(vec), up)
      }
    MountedHeadless(_, _, _, inst) ->
      case up {
        None -> instance.set_parent_vec(inst, vec)
        Some(_) -> instance.bind_vec(inst, Some(vec), up)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
pub fn apply_initial_attrs(
  tree: Tree(host_node),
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
      write_runtime_attr(tree, dom, el_ns, name, value, False)
      apply_initial_attrs(tree, dom, el_ns, rest, ref_owner, refs_rev, has_prop)
    }
    [Property(_, _), ..rest] ->
      // Properties are applied after children mount (critical for <select> / controlled controls).
      apply_initial_attrs(tree, dom, el_ns, rest, ref_owner, refs_rev, True)
    [RefKey(name), ..rest] -> {
      ffi.map_set(instance.refs_map(ref_owner), name, dom)
      apply_initial_attrs(
        tree,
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

@target(javascript)
fn apply_initial_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  attrs: List(Attr),
) -> Nil {
  case attrs {
    [] -> Nil
    [Property(name, value), ..rest] -> {
      set_safe_prop(host, dom, el_ns, name, value, False, attrs)
      apply_initial_props(host, dom, el_ns, rest)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      apply_initial_props(host, dom, el_ns, rest)
  }
}

@target(javascript)
fn set_safe_prop(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  name: String,
  value: PropValue,
  had_old: Bool,
  new_attrs: List(Attr),
) -> Nil {
  case value {
    StringProp(s) ->
      case policy.blocked_url_attr(el_ns, name, s) {
        True ->
          case had_old {
            True -> {
              host.remove_prop(dom, name)
              restore_reflected_url_attrs(host, dom, el_ns, name, new_attrs)
            }
            False -> Nil
          }
        False -> host.set_prop(dom, name, value)
      }
    _ -> host.set_prop(dom, name, value)
  }
}

@target(javascript)
fn reflected_url_attr_matches(
  el_ns: Namespace,
  prop_name: String,
  attr_name: String,
) -> Bool {
  let lower = ffi.ascii_lower(prop_name)
  case el_ns {
    Svg -> attr_name == prop_name || attr_name == lower
    Html -> ffi.ascii_lower(attr_name) == lower
  }
}

@target(javascript)
fn restore_reflected_url_attrs(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  prop_name: String,
  attrs: List(Attr),
) -> Nil {
  case attribute.url_attribute(el_ns, prop_name) {
    False -> Nil
    True -> restore_reflected_url_attrs_loop(host, dom, el_ns, prop_name, attrs)
  }
}

@target(javascript)
fn restore_reflected_url_attrs_loop(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  prop_name: String,
  attrs: List(Attr),
) -> Nil {
  case attrs {
    [] -> Nil
    [Attribute(attr_name, val), ..rest] -> {
      case reflected_url_attr_matches(el_ns, prop_name, attr_name) {
        True -> set_safe_attr(host, dom, el_ns, attr_name, val, False)
        False -> Nil
      }
      restore_reflected_url_attrs_loop(host, dom, el_ns, prop_name, rest)
    }
    [Property(_, _), ..rest] | [RefKey(_), ..rest] ->
      restore_reflected_url_attrs_loop(host, dom, el_ns, prop_name, rest)
  }
}

@target(javascript)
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
      case policy.blocked_url_attr(el_ns, name, value) {
        True ->
          case had_old {
            True -> host.remove_attr(dom, name)
            False -> Nil
          }
        False -> host.set_attr(dom, name, value)
      }
  }
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn same_attr_names_only(old_attrs: List(Attr), new_attrs: List(Attr)) -> Bool {
  case old_attrs, new_attrs {
    [], [] -> True
    [Attribute(on, _), ..or], [Attribute(nn, _), ..nr] if on == nn ->
      same_attr_names_only(or, nr)
    _, _ -> False
  }
}

@target(javascript)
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

@target(javascript)
fn has_any_prop(attrs: List(Attr)) -> Bool {
  case attrs {
    [] -> False
    [Property(_, _), ..] -> True
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] -> has_any_prop(rest)
  }
}

@target(javascript)
fn has_open_prop(attrs: List(Attr)) -> Bool {
  case attrs {
    [] -> False
    [Property("open", _), ..] -> True
    [Property(_, _), ..rest]
    | [Attribute(_, _), ..rest]
    | [RefKey(_), ..rest] -> has_open_prop(rest)
  }
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
pub fn find_attr_value(attrs: List(Attr), name: String) -> Option(String) {
  case attrs {
    [] -> None
    [Attribute(n, v), ..] if n == name -> Some(v)
    [_, ..rest] -> find_attr_value(rest, name)
  }
}

@target(javascript)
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
          remove_missing_props(host, dom, el_ns, old_attrs, new_attrs)
          set_changed_props(host, dom, el_ns, old_attrs, new_attrs)
        }
      }
  }
}

@target(javascript)
fn remove_missing_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case old_attrs {
    [] -> Nil
    [Property(name, _), ..rest] -> {
      case find_prop_value(new_attrs, name) {
        None -> {
          host.remove_prop(dom, name)
          restore_reflected_url_attrs(host, dom, el_ns, name, new_attrs)
        }
        Some(_) -> Nil
      }
      remove_missing_props(host, dom, el_ns, rest, new_attrs)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      remove_missing_props(host, dom, el_ns, rest, new_attrs)
  }
}

@target(javascript)
fn set_changed_props(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  set_changed_props_loop(host, dom, el_ns, old_attrs, new_attrs, new_attrs)
}

@target(javascript)
fn set_changed_props_loop(
  host: Host(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_attrs: List(Attr),
  all_new_attrs: List(Attr),
  new_attrs: List(Attr),
) -> Nil {
  case new_attrs {
    [] -> Nil
    [Property(name, value), ..rest] -> {
      let force_controlled =
        host.tracks_controlled && policy.is_controlled_prop(name)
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
          set_safe_prop(
            host,
            dom,
            el_ns,
            name,
            value,
            option.is_some(old_opt),
            all_new_attrs,
          )
        False -> Nil
      }
      set_changed_props_loop(host, dom, el_ns, old_attrs, all_new_attrs, rest)
    }
    [Attribute(_, _), ..rest] | [RefKey(_), ..rest] ->
      set_changed_props_loop(host, dom, el_ns, old_attrs, all_new_attrs, rest)
  }
}

@target(javascript)
fn find_prop_value(attrs: List(Attr), name: String) -> Option(PropValue) {
  case attrs {
    [] -> None
    [Property(n, v), ..] if n == name -> Some(v)
    [_, ..rest] -> find_prop_value(rest, name)
  }
}

@target(javascript)
fn prop_equal(a: PropValue, b: PropValue) -> Bool {
  ffi.fast_equal(a, b)
}

@target(javascript)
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
        case instance.get_ref_dom(ref_owner, name) {
          Some(existing) ->
            case ffi.identical(existing, dom) {
              True -> instance.delete_ref_dom(ref_owner, name)
              False -> Nil
            }
          None -> Nil
        }
    }
  })
  list.each(new_refs, fn(name) {
    ffi.map_set(instance.refs_map(ref_owner), name, dom)
  })
}

@target(javascript)
fn remove_all_refs(
  dom: host_node,
  refs: List(String),
  ref_owner: Instance(host_node),
) -> Nil {
  list.each(refs, fn(name) {
    case instance.get_ref_dom(ref_owner, name) {
      Some(existing) ->
        case ffi.identical(existing, dom) {
          True -> instance.delete_ref_dom(ref_owner, name)
          False -> Nil
        }
      None -> Nil
    }
  })
}

@target(javascript)
pub fn apply_initial_styles(
  tree: Tree(host_node),
  dom: host_node,
  styles: List(#(String, String)),
) -> Nil {
  case styles {
    [] -> Nil
    [#(name, value), ..rest] -> {
      set_runtime_style(tree, dom, name, value)
      apply_initial_styles(tree, dom, rest)
    }
  }
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn event_handler_name(h: EventHandler(Erased)) -> String {
  view.event_name(h)
}

@target(javascript)
fn event_handler_options(h: EventHandler(Erased)) -> EventOptions {
  view.event_options(h)
}

@target(javascript)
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

@target(javascript)
type RankedHandler {
  RankedHandler(
    is_consumer: Int,
    neg_depth: Int,
    order: Int,
    handler: EventHandler(Erased),
  )
}

@target(javascript)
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

@target(javascript)
fn push_ranked_handlers(
  handlers: List(EventHandler(Erased)),
  idx: Int,
  vec: Vec(RankedHandler),
) -> Nil {
  case handlers {
    [] -> Nil
    [h, ..rest] -> {
      let ranked = case view.event_handler_kind(h) {
        BoundEventKind ->
          RankedHandler(
            is_consumer: 0,
            neg_depth: 0 - view.event_bound_depth(h),
            order: idx,
            handler: h,
          )
        StaticEventKind | DynamicEventKind ->
          RankedHandler(is_consumer: 1, neg_depth: 0, order: idx, handler: h)
      }
      ffi.vec_push(vec, ranked)
      push_ranked_handlers(rest, idx + 1, vec)
    }
  }
}

@target(javascript)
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

@target(javascript)
fn has_direct_event(events: List(EventHandler(Erased))) -> Bool {
  case events {
    [] -> False
    [h, ..rest] ->
      case policy.is_direct_event(event_handler_name(h)) {
        True -> True
        False -> has_direct_event(rest)
      }
  }
}

@target(javascript)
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

@target(javascript)
fn invoke_event_handler(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  h: EventHandler(Erased),
  payload: EventPayload,
) -> Bool {
  case view.event_handler_kind(h) {
    StaticEventKind -> {
      tree.hooks.dispatch_to_instance(
        tree,
        dispatch_scope,
        view.event_static_erased(h),
      )
      True
    }
    DynamicEventKind ->
      case ffi.try_call1(view.event_dynamic_erased(h), payload) {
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
    BoundEventKind -> {
      let owner_id = view.event_bound_owner_id(h)
      let dispatch_erased = view.event_bound_dispatch(h)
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
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn filter_handlers_for_event(
  events: List(EventHandler(Erased)),
  name: String,
) -> List(EventHandler(Erased)) {
  list.filter(events, fn(h) { event_handler_name(h) == name })
  |> sort_handlers_by_layer
}

@target(javascript)
fn merged_options_for_event(
  events: List(EventHandler(Erased)),
  name: String,
) -> Option(EventOptions) {
  merged_options_loop(events, name, None)
}

@target(javascript)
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

@target(javascript)
const unhandled_event_result =
  EventDispatchResult(
    handled: False,
    prevent_default: NeverPrevent,
    capture_pointer: False,
  )

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn options_for_events_live(
  events: List(EventHandler(Erased)),
  name: String,
) -> Option(EventOptions) {
  case events {
    [h] ->
      case name == view.event_name(h) {
        True -> Some(view.event_options(h))
        False -> None
      }
    _ -> merged_options_for_event(events, name)
  }
}

@target(javascript)
pub fn live_event_names(binding: ElementEvents(h)) -> List(String) {
  case ev_is_browser(binding) {
    False -> []
    True ->
      case ev_handlers(binding) {
        [] -> []
        [h] -> ffi.single_event_names(event_handler_name(h))
        handlers -> collect_event_names(handlers, [])
      }
  }
}

@target(javascript)
pub fn live_event_options(
  binding: ElementEvents(h),
  name: String,
) -> Option(EventOptions) {
  case ev_is_browser(binding) {
    False -> None
    True -> options_for_events_live(ev_handlers(binding), name)
  }
}

@target(javascript)
fn handler_needs_payload(h: EventHandler(Erased)) -> Bool {
  case view.event_handler_kind(h) {
    StaticEventKind -> False
    DynamicEventKind -> True
    BoundEventKind ->
      !ffi.is_static_bound_dispatch(view.event_bound_dispatch(h))
  }
}

@target(javascript)
fn events_need_payload_loop(
  events: List(EventHandler(Erased)),
  name: String,
) -> Bool {
  case events {
    [] -> False
    [h, ..rest] ->
      case event_handler_name(h) == name && handler_needs_payload(h) {
        True -> True
        False -> events_need_payload_loop(rest, name)
      }
  }
}

@target(javascript)
pub fn live_event_needs_payload(
  binding: ElementEvents(h),
  name: String,
) -> Bool {
  case ev_is_browser(binding) {
    False -> True
    True ->
      case ev_handlers(binding) {
        [] -> False
        [h] -> event_handler_name(h) == name && handler_needs_payload(h)
        handlers -> events_need_payload_loop(handlers, name)
      }
  }
}

@target(javascript)
pub fn dispatch_live_event(
  binding: ElementEvents(h),
  name: String,
  payload: EventPayload,
) -> EventDispatchResult {
  case ev_is_browser(binding) {
    False -> unhandled_event_result
    True ->
      dispatch_events_live(
        ev_browser_tree(binding),
        ev_browser_owner(binding),
        ev_handlers(binding),
        name,
        payload,
      )
  }
}

@target(javascript)
pub fn browser_event_ops(
  bind_events: fn(host_node, ElementEvents(host_node), Bool) -> Nil,
) -> EventOps(host_node) {
  EventOps(
    attach: fn(tree, dispatch_scope, dom, events) {
      let binding = ev_new_browser(tree, dispatch_scope, events)
      bind_events(dom, binding, True)
      binding
    },
    patch: fn(tree, dispatch_scope, dom, old_binding, new_events) {
      case new_events {
        [] ->
          case ev_is_none(old_binding) {
            True -> old_binding
            False -> {
              tree.host.clear_events(dom)
              ev_none()
            }
          }
        _ ->
          case ev_is_browser(old_binding) {
            True -> {
              let old_handlers = ev_handlers(old_binding)
              case
                ffi.identical(ev_browser_owner(old_binding), dispatch_scope)
                && ffi.identical(old_handlers, new_events)
              {
                True -> old_binding
                False -> {
                  ev_update_browser(old_binding, dispatch_scope, new_events)
                  case same_event_names(old_handlers, new_events) {
                    True -> old_binding
                    False -> {
                      bind_events(dom, old_binding, True)
                      old_binding
                    }
                  }
                }
              }
            }
            False -> {
              let binding = ev_new_browser(tree, dispatch_scope, new_events)
              bind_events(dom, binding, True)
              binding
            }
          }
      }
    },
    always_live: False,
  )
}

@target(javascript)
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

@target(javascript)
fn attach_record_events(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  set_rec: fn(host_node, Option(HostEventRecord), Bool) -> Nil,
  events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  let ev_ref = ffi.new_ref(#(dispatch_scope, events))
  let rec = build_host_event_record(tree, ev_ref, events)
  set_rec(dom, Some(rec), True)
  ev_new_record(events, ev_ref)
}

@target(javascript)
fn record_event_ops(
  set_rec: fn(host_node, Option(HostEventRecord), Bool) -> Nil,
) -> EventOps(host_node) {
  EventOps(
    attach: fn(tree, dispatch_scope, dom, events) {
      attach_record_events(tree, dispatch_scope, dom, set_rec, events)
    },
    patch: fn(tree, dispatch_scope, dom, old_binding, new_events) {
      case new_events {
        [] ->
          case ev_is_none(old_binding) {
            True -> old_binding
            False -> {
              set_rec(dom, None, False)
              ev_none()
            }
          }
        _ ->
          case ev_is_record(old_binding) {
            True -> {
              let old_handlers = ev_handlers(old_binding)
              let ev_ref = ev_record_state(old_binding)
              ffi.set_ref(ev_ref, #(dispatch_scope, new_events))
              ev_set_handlers(old_binding, new_events)
              case same_event_names(old_handlers, new_events) {
                True -> old_binding
                False -> {
                  let rec = build_host_event_record(tree, ev_ref, new_events)
                  set_rec(dom, Some(rec), False)
                  old_binding
                }
              }
            }
            False ->
              attach_record_events(
                tree,
                dispatch_scope,
                dom,
                set_rec,
                new_events,
              )
          }
      }
    },
    always_live: False,
  )
}

@target(javascript)
fn attach_individual_events(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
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
  ev_new_individual(events)
}

@target(javascript)
fn patch_individual_events(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  old_binding: ElementEvents(host_node),
  new_events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  case new_events {
    [] ->
      case ev_is_none(old_binding) {
        True -> old_binding
        False -> {
          list.each(collect_event_names(ev_handlers(old_binding), []), fn(name) {
            tree.host.remove_event(dom, name)
          })
          ev_none()
        }
      }
    _ -> {
      let old_events = ev_handlers(old_binding)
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
          ev_new_individual(new_events)
        }
      }
    }
  }
}

@target(javascript)
pub fn generic_event_ops(host: Host(host_node)) -> EventOps(host_node) {
  case host.set_event_record {
    Some(set_rec) -> record_event_ops(set_rec)
    None ->
      EventOps(
        attach: attach_individual_events,
        patch: patch_individual_events,
        always_live: True,
      )
  }
}

@target(javascript)
fn attach_events_to_mounted(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  case events {
    [] -> ev_none()
    _ -> tree.event_ops.attach(tree, dispatch_scope, dom, events)
  }
}

@target(javascript)
fn patch_events_on_mounted(
  tree: Tree(host_node),
  dispatch_scope: Instance(host_node),
  dom: host_node,
  old_binding: ElementEvents(host_node),
  new_events: List(EventHandler(Erased)),
) -> ElementEvents(host_node) {
  tree.event_ops.patch(tree, dispatch_scope, dom, old_binding, new_events)
}

// --- Element Mount Hooks (delegated to tree-shakeable `mount_engine`) ---

@target(javascript)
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
        Some(owner_inst) -> !instance.is_disposed_or_parked(owner_inst)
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
    to_host_node: case ffi.is_browser_host(tree.host) {
      True -> ffi.register_browser_node
      False -> ffi.unsafe_coerce
    },
    unpack_hook: fn(raw_hook) {
      let hook: MountHook(Erased) = ffi.unsafe_coerce(raw_hook)
      let m = view.mount_hook_mount(hook)
      case view.mount_hook_is_own(hook) {
        True ->
          case dispatch_scope {
            Some(ds) -> {
              ensure_in_id_map(tree, ds)
              #(True, instance.id(ds), instance.depth(ds), m)
            }
            None -> #(True, 0, 0, m)
          }
        False -> #(
          False,
          view.mount_hook_owner_id(hook),
          view.mount_hook_owner_depth(hook),
          m,
        )
      }
    },
  )
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn classify_for_ka(
  node: MountedNode(host_node),
) -> KaNodeKind(host_node, MountedNode(host_node)) {
  case node {
    MountedEmpty | MountedText(_, _) -> KaLeaf
    MountedElement(
      active_mounts: active_mounts,
      children: children,
      live: live,
      ..,
    ) -> KaElement(active_mounts: active_mounts, children: children, live: live)
    MountedFragment(children, _) -> KaFragment(children: children)
    MountedChild(_, _, _, inst) | MountedHeadless(_, _, _, inst) ->
      KaInst(inst: inst, mounted: instance.mounted(inst))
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

@target(javascript)
pub fn make_ka_env(
  tree: Tree(host_node),
) -> KaEnv(host_node, MountedNode(host_node)) {
  KaEnv(
    runs_mounts: tree.host.runs_mounts,
    log_enabled: option.is_some(tree.log_buffer),
    has_head_count: tree.has_head_count,
    head_dirty: tree.head_dirty,
    classify: classify_for_ka,
    create_container: tree.host.create_container,
    move_mounted: fn(n, p, a) { move_mounted(tree.host, n, p, a) },
    release_node: fn(n, disp) { release_node(tree, n, disp) },
    restart_mounts: fn(vec) {
      ffi.call_mount_restart_all(make_mount_env(tree, None), vec)
    },
    on_unpark_instance: fn(inst) { tree.hooks.on_unpark_instance(tree, inst) },
    log_kept: fn(path, key) { tree.hooks.log_event(tree, path, LogKept, key) },
  )
}

// --- Unified Unboxed Hydration Cursor Helpers ---

@target(javascript)
pub fn drain_remaining_cursor(
  host: Host(host_node),
  cursor: HydrationCursor(host_node),
) -> Nil {
  case cursor.preserve_foreign {
    True -> Nil
    False -> {
      let node = ffi.get_ref(cursor.current)
      case ffi.identical(node, cursor.parent_dom) {
        True -> Nil
        False ->
          drain_siblings_ref(
            host,
            cursor.adapter,
            cursor.parent_dom,
            cursor.current,
            node,
          )
      }
    }
  }
}

@target(javascript)
fn drain_siblings_ref(
  host: Host(host_node),
  adapter: AdoptionAdapter(host_node),
  parent_dom: host_node,
  current: Ref(host_node),
  node: host_node,
) -> Nil {
  case ffi.identical(node, parent_dom) {
    True -> Nil
    False -> {
      let next = adapter.next_or_end(node, parent_dom)
      ffi.set_ref(current, next)
      host.remove_node(parent_dom, node)
      drain_siblings_ref(host, adapter, parent_dom, current, next)
    }
  }
}

// --- Core VDOM Mounting (Pure Client Fast Path — Zero Hydration Overhead) ---

@target(javascript)
pub fn mount_node(
  scope: RenderScope(host_node),
  raw_node: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let kind = view.node_kind(raw_node)
  case kind {
    FragmentKind -> {
      let node = normalize_single(raw_node)
      mount_node_tagged(scope, node, view.node_kind(node), parent_dom, anchor)
    }
    _ -> mount_node_tagged(scope, raw_node, kind, parent_dom, anchor)
  }
}

@target(javascript)
fn mount_child_direct(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  spec: ChildSpec(Erased),
) -> MountedNode(host_node) {
  scope.tree.hooks.mount_child(scope, spec, parent_dom, anchor, None)
}

@target(javascript)
fn mount_headless_direct(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  spec: HeadlessSpec(Erased),
) -> MountedNode(host_node) {
  scope.tree.hooks.mount_headless(scope, spec, parent_dom, anchor, None)
}

@target(javascript)
fn mount_node_tagged(
  scope: RenderScope(host_node),
  node: Node(Erased),
  kind: NodeKind,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let host = tree.host
  case kind {
    ElementKind ->
      view.with_element3(
        node,
        scope,
        parent_dom,
        anchor,
        mount_element,
        MountedEmpty,
      )

    TextKind -> {
      let content = view.text_content(node)
      case content == "" {
        True -> MountedEmpty
        False -> {
          let dom = host.create_text(content)
          insert_dom(host, parent_dom, dom, anchor)
          MountedText(dom: dom, content: content)
        }
      }
    }

    ChildKindNode ->
      view.with_child_spec3(
        node,
        scope,
        parent_dom,
        anchor,
        mount_child_direct,
        MountedEmpty,
      )

    HeadlessKind ->
      view.with_headless_spec3(
        node,
        scope,
        parent_dom,
        anchor,
        mount_headless_direct,
        MountedEmpty,
      )

    LazyKind ->
      case ffi.try_call(view.lazy_render(node)) {
        Ok(inner_vnode) -> {
          let inner = mount_node(scope, inner_vnode, parent_dom, anchor)
          MountedLazy(
            key: view.lazy_key(node),
            arg1: view.lazy_arg1(node),
            arg2: view.lazy_arg2(node),
            arg3: view.lazy_arg3(node),
            arity: view.lazy_arity(node),
            inner: inner,
            live: mounted_live(inner),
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
        mount_children_list(scope, normalized, parent_dom, anchor, out, 0)
      MountedFragment(children: out, live: live_sum)
    }

    KeepAliveKind ->
      mount_keep_alive(
        scope,
        view.keep_alive_key(node),
        view.keep_alive_policy(node),
        view.kept_child(node),
        parent_dom,
        anchor,
      )

    SlotKind ->
      mount_slot_outlet(scope, view.slot_name(node), parent_dom, anchor)
  }
}

@target(javascript)
pub fn finish_mount_element(
  scope: RenderScope(host_node),
  dom: host_node,
  tag: String,
  el_ns: Namespace,
  key: ElementKey,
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
    [] -> ev_none()
    _ -> attach_events_to_mounted(tree, scope.dispatch_scope, dom, events)
  }
  let own_live = case ev_is_none(bound_events), active_mounts, refs, attrs {
    True, None, [], [] -> child_live
    _, _, _, _ ->
      element_own_live(tree, tag, attrs, bound_events, active_mounts, refs)
      + child_live
  }

  MountedElement(
    dom: dom,
    tag: tag,
    namespace: el_ns,
    key: key,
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

@target(javascript)
fn mount_element(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  tag: String,
  key: ElementKey,
  class_name: String,
  attrs: List(Attr),
  styles: List(#(String, String)),
  events: List(EventHandler(Erased)),
  mounts: List(MountHook(Erased)),
  children: List(Node(Erased)),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let el_ns = path_ns.resolve_element_namespace(scope.namespace, tag)
  let dom = create_element_checked_or(tree, el_ns, tag, parent_dom)
  case ffi.identical(dom, parent_dom) {
    True -> {
      tree.hooks.fail_instance(
        tree,
        scope.dispatch_scope,
        "view",
        "Invalid tag name: " <> tag,
      )
      MountedEmpty
    }
    False -> {
      let host = tree.host

      case class_name {
        "" -> Nil
        _ -> host.set_class(dom, class_name)
      }
      let #(refs, has_prop) = case attrs {
        [] -> #([], False)
        _ ->
          apply_initial_attrs(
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
        _ -> apply_initial_styles(tree, dom, styles)
      }

      let child_ns = path_ns.child_namespace_for(el_ns, tag)
      let child_scope = case path_ns.same_namespace(child_ns, scope.namespace) {
        True -> scope
        False -> RenderScope(..scope, namespace: child_ns)
      }

      let #(children_vec, child_live) = case children {
        [] -> #(ffi.empty_vec(), 0)
        [single] -> {
          let ckind = view.node_kind(single)
          case ckind {
            TextKind -> {
              let content = view.text_content(single)
              case content == "" {
                True -> #(ffi.empty_vec(), 0)
                False -> {
                  let tdom = host.create_text(content)
                  host.append_child(dom, tdom)
                  #(ffi.vec_of1(MountedText(dom: tdom, content: content)), 0)
                }
              }
            }
            EmptyKind -> #(ffi.empty_vec(), 0)
            FragmentKind -> mount_direct_children(child_scope, dom, children)
            ElementKind
            | ChildKindNode
            | HeadlessKind
            | LazyKind
            | KeepAliveKind
            | SlotKind -> {
              let m = mount_node_tagged(child_scope, single, ckind, dom, None)
              #(ffi.vec_of1(m), mounted_live(m))
            }
          }
        }
        _ -> mount_direct_children(child_scope, dom, children)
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
/// Single-pass child mount avoiding `view.normalize_children` / `is_already_normalized`
/// double traversal for ordinary lists, falling back seamlessly for `Fragment` or adjacent `Text`.
fn mount_direct_children(
  scope: RenderScope(host_node),
  dom: host_node,
  children: List(Node(Erased)),
) -> #(Vec(MountedNode(host_node)), Int) {
  let out = ffi.vec_new()
  let live = mount_children_direct_loop(scope, children, dom, out, 0)
  case ffi.vec_length(out) == 0 {
    True -> #(ffi.empty_vec(), 0)
    False -> #(out, live)
  }
}

@target(javascript)
fn mount_children_direct_loop(
  scope: RenderScope(host_node),
  nodes: List(Node(Erased)),
  parent_dom: host_node,
  out: Vec(MountedNode(host_node)),
  live_acc: Int,
) -> Int {
  case nodes {
    [] -> live_acc
    [n, ..rest] -> {
      let kind = view.node_kind(n)
      case kind {
        EmptyKind ->
          mount_children_direct_loop(scope, rest, parent_dom, out, live_acc)
        FragmentKind ->
          mount_children_list(
            scope,
            view.normalize_children(nodes),
            parent_dom,
            None,
            out,
            live_acc,
          )
        TextKind -> {
          let content = view.text_content(n)
          case content == "" {
            True ->
              mount_children_direct_loop(scope, rest, parent_dom, out, live_acc)
            False ->
              case next_could_coalesce_text(rest) {
                True ->
                  mount_children_list(
                    scope,
                    view.normalize_children(nodes),
                    parent_dom,
                    None,
                    out,
                    live_acc,
                  )
                False -> {
                  let tdom = scope.tree.host.create_text(content)
                  scope.tree.host.append_child(parent_dom, tdom)
                  ffi.vec_push(out, MountedText(dom: tdom, content: content))
                  mount_children_direct_loop(
                    scope,
                    rest,
                    parent_dom,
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
          let m = mount_node_tagged(scope, n, kind, parent_dom, None)
          ffi.vec_push(out, m)
          mount_children_direct_loop(
            scope,
            rest,
            parent_dom,
            out,
            live_acc + mounted_live(m),
          )
        }
      }
    }
  }
}

@target(javascript)
pub fn is_fast_single_child(node: Node(Erased)) -> Bool {
  case view.node_kind(node) {
    ElementKind
    | ChildKindNode
    | HeadlessKind
    | LazyKind
    | KeepAliveKind
    | SlotKind -> True
    TextKind -> view.text_content(node) != ""
    EmptyKind | FragmentKind -> False
  }
}

@target(javascript)
pub fn create_host_element(
  host: Host(host_node),
  el_ns: Namespace,
  tag: String,
) -> host_node {
  case el_ns {
    Svg -> host.create_svg_element(tag)
    Html -> host.create_element(tag)
  }
}

@target(javascript)
fn create_element_checked_or(
  tree: Tree(host_node),
  el_ns: Namespace,
  tag: String,
  invalid_sentinel: host_node,
) -> host_node {
  case tree.browser_ops {
    Some(ops) -> ops.create_checked_or(el_ns, tag, invalid_sentinel)
    None ->
      case attribute.valid_tag_name(el_ns, tag) {
        False -> invalid_sentinel
        True -> create_host_element(tree.host, el_ns, tag)
      }
  }
}

@target(javascript)
fn element_own_live(
  tree: Tree(host_node),
  tag: String,
  attrs: List(Attr),
  events: ElementEvents(host_node),
  active_mounts: Option(Vec(ActiveMount(host_node))),
  refs: List(String),
) -> Int {
  let e_live = case ev_is_none(events) {
    True -> 0
    False ->
      case tree.event_ops.always_live || has_direct_event(ev_handlers(events)) {
        True -> 1
        False -> 0
      }
  }
  let is_open_dialog = case attrs {
    [] -> False
    _ ->
      has_open_prop(attrs)
      && { tag == "dialog" || ffi.ascii_lower(tag) == "dialog" }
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

@target(javascript)
pub fn mount_children_list(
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

@target(javascript)
fn scope_dispatch(s: RenderScope(host_node)) -> Instance(host_node) {
  s.dispatch_scope
}

@target(javascript)
fn scope_tree_parent(s: RenderScope(host_node)) -> Instance(host_node) {
  s.tree_parent
}

@target(javascript)
fn scope_namespace(s: RenderScope(host_node)) -> Namespace {
  s.namespace
}

@target(javascript)
fn make_slot_scope(
  tree: Tree(host_node),
  dispatch: Instance(host_node),
  parent: Instance(host_node),
  prefix: String,
  ns: Namespace,
) -> RenderScope(host_node) {
  RenderScope(
    tree: tree,
    dispatch_scope: dispatch,
    tree_parent: parent,
    path_prefix: Some(prefix),
    namespace: ns,
  )
}

@target(javascript)
fn wrap_slot_outlet(
  outlet: SlotOutletState(host_node),
) -> MountedNode(host_node) {
  MountedSlotOutlet(outlet: outlet)
}

@target(javascript)
fn init_kernel_slot_ops() -> SlotOps(
  Tree(host_node),
  host_node,
  MountedNode(host_node),
  Node(Erased),
  RenderScope(host_node),
) {
  #(
    view.empty,
    scope_dispatch,
    scope_tree_parent,
    scope_namespace,
    scope_path_prefix,
    make_slot_scope,
    wrap_slot_outlet,
    mount_node,
    patch_node,
    resolve_anchor_after_outlet,
    bind_outlet_wrapper_anchor,
  )
}

@target(javascript)
fn kernel_slot_ops() -> SlotOps(
  Tree(host_node),
  host_node,
  MountedNode(host_node),
  Node(Erased),
  RenderScope(host_node),
) {
  ffi.cached_ops(0, init_kernel_slot_ops)
}

@target(javascript)
pub fn finish_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  owner: Instance(host_node),
  slot_tree_parent: Instance(host_node),
  slot_prefix: String,
  slot_vnode: Node(Erased),
  inner: MountedNode(host_node),
  parent_dom: host_node,
) -> MountedNode(host_node) {
  ffi.call_slot_finish(
    kernel_slot_ops(),
    scope.tree,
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
fn mount_slot_outlet(
  scope: RenderScope(host_node),
  name: String,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  ffi.call_slot_mount(
    kernel_slot_ops(),
    scope.tree,
    scope,
    name,
    parent_dom,
    anchor,
  )
}

@target(javascript)
fn needs_wrapper_anchor(node: MountedNode(host_node)) -> Bool {
  case node {
    MountedEmpty | MountedText(_, _) | MountedElement(..) -> False
    MountedFragment(_, live) -> live > 0
    MountedLazy(_, _, _, _, _, _, live) -> live > 0
    MountedChild(_, _, _, _)
    | MountedHeadless(_, _, _, _)
    | MountedSlotOutlet(_)
    | MountedKeepAlive(_, _, _, _) -> True
  }
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
pub fn bind_direct_wrapper_anchor(
  node: MountedNode(host_node),
  up: fn() -> Option(host_node),
) -> Nil {
  case node {
    MountedChild(_, _, _, inst) -> instance.bind_vec(inst, None, Some(up))
    MountedHeadless(_, _, _, inst) -> instance.bind_vec(inst, None, Some(up))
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

@target(javascript)
pub fn refresh_slot_outlet(
  tree: Tree(host_node),
  owner: Instance(host_node),
  outlet: SlotOutletState(host_node),
  new_vnode: Node(Erased),
) -> Nil {
  ffi.call_slot_refresh(kernel_slot_ops(), tree, owner, outlet, new_vnode)
}

@target(javascript)
pub fn refresh_all_slot_outlets(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  ffi.call_slot_refresh_all(kernel_slot_ops(), tree, inst)
}

@target(javascript)
pub fn restore_or_mount_keep_alive(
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

@target(javascript)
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

// --- Core VDOM Patching ---

@target(javascript)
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

@target(javascript)
pub fn patch_node(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  raw_new: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let kind = view.node_kind(raw_new)
  case kind {
    FragmentKind -> {
      let new = normalize_single(raw_new)
      patch_node_tagged(
        scope,
        old,
        new,
        view.node_kind(new),
        parent_dom,
        anchor,
      )
    }
    TextKind ->
      case view.text_content(raw_new) == "" {
        True ->
          patch_node_tagged(
            scope,
            old,
            view.empty(),
            EmptyKind,
            parent_dom,
            anchor,
          )
        False ->
          patch_node_tagged(scope, old, raw_new, kind, parent_dom, anchor)
      }
    _ -> patch_node_tagged(scope, old, raw_new, kind, parent_dom, anchor)
  }
}

@target(javascript)
fn patch_mounted_element(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  parent_dom: host_node,
  _anchor: Option(host_node),
  new_tag: String,
  new_key: ElementKey,
  new_class: String,
  new_attrs: List(Attr),
  new_styles: List(#(String, String)),
  new_events: List(EventHandler(Erased)),
  new_mounts: List(MountHook(Erased)),
  new_children: List(Node(Erased)),
) -> MountedNode(host_node) {
  case old {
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
      old_live,
    ) -> {
      let tree = scope.tree
      let same_tag_ns = case old_tag == new_tag {
        False -> False
        True ->
          case path_ns.same_namespace(old_ns, scope.namespace) {
            True -> True
            False ->
              path_ns.same_namespace(
                old_ns,
                path_ns.resolve_element_namespace(scope.namespace, new_tag),
              )
          }
      }
      case same_tag_ns {
        False -> {
          let next =
            mount_element(
              scope,
              parent_dom,
              Some(dom),
              new_tag,
              new_key,
              new_class,
              new_attrs,
              new_styles,
              new_events,
              new_mounts,
              new_children,
            )
          unmount_and_remove(tree, old, parent_dom, False)
          next
        }
        True -> {
          let host = tree.host
          let class_same = old_class == new_class
          case class_same {
            True -> Nil
            False -> host.set_class(dom, new_class)
          }

          let attrs_unchanged = case old_attrs, new_attrs {
            [], [] -> True
            [Attribute(on, ov)], [Attribute(nn, nv)] -> on == nn && ov == nv
            _, _ -> ffi.identical(old_attrs, new_attrs)
          }
          let #(next_refs, has_prop, kept_attrs) = case attrs_unchanged {
            True -> #(old_refs, False, old_attrs)
            False -> {
              let #(nr, hp) =
                patch_attrs_and_refs(
                  tree,
                  dom,
                  old_ns,
                  old_attrs,
                  new_attrs,
                  old_refs,
                  ref_owner,
                )
              #(nr, hp, new_attrs)
            }
          }

          let styles_unchanged = case old_styles, new_styles {
            [], [] -> True
            _, _ -> ffi.identical(old_styles, new_styles)
          }
          let kept_styles = case styles_unchanged {
            True -> old_styles
            False -> {
              patch_styles(tree, dom, old_styles, new_styles)
              new_styles
            }
          }

          let old_child_len = ffi.vec_length(old_children)
          let #(next_children, child_live) = case old_child_len, new_children {
            0, [] -> #(old_children, 0)
            1, [single] ->
              case view.node_kind(single) {
                TextKind -> {
                  let content = view.text_content(single)
                  case content != "", ffi.vec_get(old_children, 0) {
                    True, MountedText(tdom, old_s) -> {
                      case old_s == content {
                        True -> Nil
                        False -> {
                          host.set_text(tdom, content)
                          ffi.vec_set(
                            old_children,
                            0,
                            MountedText(dom: tdom, content: content),
                          )
                        }
                      }
                      #(old_children, 0)
                    }
                    _, _ ->
                      patch_element_children(
                        scope,
                        dom,
                        old_ns,
                        old_tag,
                        old_children,
                        new_children,
                      )
                  }
                }
                _ ->
                  patch_element_children(
                    scope,
                    dom,
                    old_ns,
                    old_tag,
                    old_children,
                    new_children,
                  )
              }
            _, _ ->
              patch_element_children(
                scope,
                dom,
                old_ns,
                old_tag,
                old_children,
                new_children,
              )
          }

          case has_prop {
            True -> patch_props(host, dom, old_ns, old_attrs, new_attrs)
            False -> Nil
          }

          let next_mounts = case old_mounts, new_mounts {
            None, [] -> None
            _, _ ->
              patch_mounts(
                tree,
                scope.dispatch_scope,
                dom,
                old_mounts,
                new_mounts,
              )
          }

          let next_events = case ev_is_none(old_events), new_events {
            True, [] -> old_events
            _, _ ->
              patch_events_on_mounted(
                tree,
                scope.dispatch_scope,
                dom,
                old_events,
                new_events,
              )
          }

          let next_live = case
            ev_is_none(next_events),
            next_mounts,
            next_refs,
            kept_attrs
          {
            True, None, [], [] -> child_live
            _, _, _, _ ->
              element_own_live(
                tree,
                old_tag,
                kept_attrs,
                next_events,
                next_mounts,
                next_refs,
              )
              + child_live
          }

          let key_same = case old_key, new_key {
            NoKey, NoKey -> True
            Keyed(ok), Keyed(nk) -> ok == nk
            _, _ -> False
          }

          case
            class_same
            && attrs_unchanged
            && styles_unchanged
            && key_same
            && old_live == next_live
            && ffi.identical(old_events, next_events)
            && ffi.identical(old_mounts, next_mounts)
            && ffi.identical(old_refs, next_refs)
            && ffi.identical(ref_owner, scope.dispatch_scope)
            && ffi.identical(old_children, next_children)
          {
            True -> old
            False -> {
              let next_key = case key_same {
                True -> old_key
                False -> new_key
              }
              MountedElement(
                dom: dom,
                tag: old_tag,
                namespace: old_ns,
                key: next_key,
                class_name: new_class,
                attrs: kept_attrs,
                styles: kept_styles,
                events: next_events,
                active_mounts: next_mounts,
                refs: next_refs,
                ref_owner: scope.dispatch_scope,
                children: next_children,
                live: next_live,
              )
            }
          }
        }
      }
    }
    _ -> old
  }
}

@target(javascript)
fn patch_element_children(
  scope: RenderScope(host_node),
  dom: host_node,
  el_ns: Namespace,
  old_tag: String,
  old_children: Vec(MountedNode(host_node)),
  new_children: List(Node(Erased)),
) -> #(Vec(MountedNode(host_node)), Int) {
  let child_ns = path_ns.child_namespace_for(el_ns, old_tag)
  let child_scope = case path_ns.same_namespace(child_ns, scope.namespace) {
    True -> scope
    False -> RenderScope(..scope, namespace: child_ns)
  }
  let whole = !path_ns.is_html_custom_element(el_ns, old_tag)
  patch_list(child_scope, dom, old_children, new_children, whole, None, None)
}

@target(javascript)
fn patch_mounted_child_matched(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  spec: ChildSpec(Erased),
) -> MountedNode(host_node) {
  case old {
    MountedChild(_, _, _, inst) ->
      scope.tree.hooks.patch_child(scope, old, inst, spec, parent_dom, anchor)
    _ -> old
  }
}

@target(javascript)
fn patch_mounted_headless_matched(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  parent_dom: host_node,
  anchor: Option(host_node),
  spec: HeadlessSpec(Erased),
) -> MountedNode(host_node) {
  case old {
    MountedHeadless(_, _, _, inst) ->
      scope.tree.hooks.patch_headless(
        scope,
        old,
        inst,
        spec,
        parent_dom,
        anchor,
      )
    _ -> old
  }
}

@target(javascript)
fn patch_node_tagged(
  scope: RenderScope(host_node),
  old: MountedNode(host_node),
  new: Node(Erased),
  kind: NodeKind,
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let host = tree.host
  case old, kind {
    MountedElement(..), ElementKind ->
      view.with_element4(
        new,
        scope,
        old,
        parent_dom,
        anchor,
        patch_mounted_element,
        old,
      )

    MountedText(dom, old_text), TextKind -> {
      let new_text = view.text_content(new)
      case old_text == new_text {
        True -> old
        False -> {
          host.set_text(dom, new_text)
          MountedText(dom: dom, content: new_text)
        }
      }
    }

    MountedChild(old_key, old_name, old_tok, _), ChildKindNode ->
      case view.child_identity_matches(new, old_key, old_name, old_tok) {
        True ->
          view.with_child_spec4(
            new,
            scope,
            old,
            parent_dom,
            anchor,
            patch_mounted_child_matched,
            old,
          )
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
      }

    MountedHeadless(old_key, old_name, old_def_id, _), HeadlessKind ->
      case view.headless_identity_matches(new, old_key, old_name, old_def_id) {
        True ->
          view.with_headless_spec4(
            new,
            scope,
            old,
            parent_dom,
            anchor,
            patch_mounted_headless_matched,
            old,
          )
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
      }

    MountedLazy(ok, oa1, oa2, oa3, oarity, old_inner, _), LazyKind -> {
      let nk = view.lazy_key(new)
      let narity = view.lazy_arity(new)
      case ok == nk && oarity == narity {
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
        True -> {
          let na1 = view.lazy_arg1(new)
          let na2 = view.lazy_arg2(new)
          let na3 = view.lazy_arg3(new)
          case lazy_deps_equal(oarity, oa1, oa2, oa3, na1, na2, na3) {
            True -> old
            False -> {
              let next_vnode = case ffi.try_call(view.lazy_render(new)) {
                Ok(n) -> n
                Error(err) -> {
                  tree.hooks.fail_instance(
                    tree,
                    scope.dispatch_scope,
                    "lazy",
                    err,
                  )
                  view.empty()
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
        }
      }
    }

    MountedEmpty, EmptyKind -> MountedEmpty

    MountedFragment(old_children, _), FragmentKind -> {
      let #(next_children, child_live) =
        patch_list(
          scope,
          parent_dom,
          old_children,
          view.fragment_nodes(new),
          False,
          anchor,
          Some(fn() { anchor }),
        )
      MountedFragment(children: next_children, live: child_live)
    }

    MountedSlotOutlet(outlet), SlotKind -> {
      let name = view.slot_name(new)
      case outlet.name == name {
        True -> {
          let slot_vnode = instance.get_slot(outlet.owner, name, view.empty())
          refresh_slot_outlet(tree, outlet.owner, outlet, slot_vnode)
          old
        }
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
      }
    }

    MountedKeepAlive(old_key, _, owner, inner_ref), KeepAliveKind -> {
      let new_key = view.keep_alive_key(new)
      case old_key == new_key {
        True -> {
          let next_inner =
            patch_node(
              scope,
              ffi.get_ref(inner_ref),
              view.kept_child(new),
              parent_dom,
              anchor,
            )
          ffi.set_ref(inner_ref, next_inner)
          MountedKeepAlive(
            key: new_key,
            policy: view.keep_alive_policy(new),
            owner: owner,
            inner: inner_ref,
          )
        }
        False -> replace_mounted_node(scope, old, new, parent_dom, anchor)
      }
    }

    _, _ -> replace_mounted_node(scope, old, new, parent_dom, anchor)
  }
}

@target(javascript)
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

@target(javascript)
fn dep_eq(a: Erased, b: Erased) -> Bool {
  ffi.fast_equal(a, b)
}

// --- Release & Unmount (O(1) Skip When live == 0) ---

@target(javascript)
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
            Some(vec) -> ffi.call_mount_stop_all(vec)
            None -> Nil
          }
          case refs {
            [] -> Nil
            _ -> remove_all_refs(dom, refs, ref_owner)
          }
          case ev_is_none(events) {
            True -> Nil
            False ->
              case
                tree.event_ops.always_live
                || has_direct_event(ev_handlers(events))
              {
                True -> tree.host.clear_events(dom)
                False -> Nil
              }
          }
          case attrs {
            [] -> Nil
            _ ->
              case
                has_open_prop(attrs)
                && { tag == "dialog" || ffi.ascii_lower(tag) == "dialog" }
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

        MountedHeadless(_, _, _, inst) -> {
          tree.hooks.dispose_instance(tree, inst)
          False
        }

        MountedSlotOutlet(outlet) -> {
          ffi.set_ref(outlet.disposed, True)
          instance.delete_slot_outlet(outlet.owner, outlet)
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

@target(javascript)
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

@target(javascript)
pub fn unmount_and_remove(
  tree: Tree(host_node),
  node: MountedNode(host_node),
  parent_dom: host_node,
  disposing: Bool,
) -> Nil {
  case node {
    MountedEmpty -> Nil
    MountedText(dom, _) -> tree.host.remove_node(parent_dom, dom)
    MountedElement(dom: dom, ..) -> {
      let _ = release_node(tree, node, disposing)
      tree.host.remove_node(parent_dom, dom)
    }
    MountedFragment(children, _) ->
      unmount_and_remove_vec(
        tree,
        children,
        0,
        ffi.vec_length(children),
        parent_dom,
        disposing,
      )
    MountedLazy(_, _, _, _, _, inner, _) ->
      unmount_and_remove(tree, inner, parent_dom, disposing)
    MountedSlotOutlet(outlet) -> {
      ffi.set_ref(outlet.disposed, True)
      instance.delete_slot_outlet(outlet.owner, outlet)
      unmount_and_remove(tree, ffi.get_ref(outlet.inner), parent_dom, disposing)
    }
    MountedKeepAlive(..) -> {
      let parked = release_node(tree, node, disposing)
      case parked {
        True -> Nil
        False -> remove_mounted_dom(tree.host, node, parent_dom)
      }
    }
    MountedChild(..) | MountedHeadless(..) -> {
      let _ = release_node(tree, node, disposing)
      remove_mounted_dom(tree.host, node, parent_dom)
    }
  }
}

@target(javascript)
fn unmount_and_remove_vec(
  tree: Tree(host_node),
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  parent_dom: host_node,
  disposing: Bool,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      unmount_and_remove(tree, ffi.vec_get(vec, idx), parent_dom, disposing)
      unmount_and_remove_vec(tree, vec, idx + 1, len, parent_dom, disposing)
    }
  }
}

// --- O(n) / O(M log M) Streaming + 4-Pointer + Keyed LIS List Reconciliation (`patch_list`) ---

@target(javascript)
fn needs_rebind_after_patch(
  old_item: MountedNode(host_node),
  patched: MountedNode(host_node),
) -> Bool {
  case patched {
    MountedElement(..) | MountedText(_, _) | MountedEmpty -> False
    MountedChild(_, _, _, _)
    | MountedHeadless(_, _, _, _)
    | MountedSlotOutlet(_) -> !ffi.identical(old_item, patched)
    MountedFragment(_, _)
    | MountedLazy(_, _, _, _, _, _, _)
    | MountedKeepAlive(_, _, _, _) -> True
  }
}

@target(javascript)
/// Returns `True` when `patch_node(old_item, new_item)` never uses its `anchor` argument.
fn patch_ignores_anchor(
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
) -> Bool {
  case old_item {
    MountedElement(..) | MountedText(_, _) -> True
    MountedChild(ok, on, ot, inst) ->
      ot != 0
      && !instance.is_deferred(inst)
      && view.child_identity_matches(new_item, ok, on, ot)
    MountedHeadless(ok, on, od, _) ->
      view.headless_identity_matches(new_item, ok, on, od)
    MountedSlotOutlet(outlet) ->
      case view.node_kind(new_item) {
        SlotKind -> outlet.name == view.slot_name(new_item)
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

@target(javascript)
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

@target(javascript)
/// Patch an already key/kind-matched list item using an unboxed `raw_fallback_anchor`
/// (with `parent_dom` as end-sentinel), skipping redundant `node_kind` and identity checks.
fn patch_matched_in_vec_raw(
  scope: RenderScope(host_node),
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
  kind: NodeKind,
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_next: Int,
  old_limit: Int,
  raw_fallback_anchor: host_node,
) -> MountedNode(host_node) {
  let ignores = case old_item {
    MountedElement(..)
    | MountedText(_, _)
    | MountedHeadless(_, _, _, _)
    | MountedSlotOutlet(_) -> True
    MountedChild(_, _, ot, inst) -> ot != 0 && !instance.is_deferred(inst)
    MountedLazy(_, _, _, _, _, inner, _) ->
      case inner {
        MountedElement(..) | MountedText(_, _) -> True
        _ -> False
      }
    MountedEmpty | MountedFragment(_, _) | MountedKeepAlive(_, _, _, _) -> False
  }
  let anchor = case ignores {
    True -> None
    False -> {
      let raw = case old_next < old_limit {
        True ->
          first_dom_in_vec_or_end(
            olds,
            old_next,
            old_limit,
            raw_fallback_anchor,
          )
        False -> raw_fallback_anchor
      }
      case ffi.identical(raw, parent_dom) {
        True -> None
        False -> Some(raw)
      }
    }
  }
  patch_node_tagged(scope, old_item, new_item, kind, parent_dom, anchor)
}

@target(javascript)
fn push_normalized_to_vec(
  nodes: List(Node(Erased)),
  out: Vec(Node(Erased)),
) -> Nil {
  case nodes {
    [] -> Nil
    [node, ..rest] -> {
      case view.node_kind(node) {
        EmptyKind -> Nil
        FragmentKind -> push_normalized_to_vec(view.fragment_nodes(node), out)
        TextKind -> {
          let t = view.text_content(node)
          case t == "" {
            True -> Nil
            False -> {
              let n = ffi.vec_length(out)
              case n > 0 {
                True -> {
                  let prev_node = ffi.vec_get(out, n - 1)
                  case view.node_kind(prev_node) {
                    TextKind ->
                      ffi.vec_set(
                        out,
                        n - 1,
                        view.text(view.text_content(prev_node) <> t),
                      )
                    _ -> ffi.vec_push(out, node)
                  }
                }
                False -> ffi.vec_push(out, node)
              }
            }
          }
        }
        ElementKind
        | LazyKind
        | ChildKindNode
        | HeadlessKind
        | SlotKind
        | KeepAliveKind -> ffi.vec_push(out, node)
      }
      push_normalized_to_vec(rest, out)
    }
  }
}

@target(javascript)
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
    [new0] if old_len == 1 -> {
      let old0 = ffi.vec_get(olds, 0)
      case old0, view.node_kind(new0) {
        MountedText(tdom, old_text), TextKind -> {
          let new_text = view.text_content(new0)
          case new_text == "" {
            True ->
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
            False -> {
              case old_text == new_text {
                True -> Nil
                False -> {
                  host.set_text(tdom, new_text)
                  ffi.vec_set(
                    olds,
                    0,
                    MountedText(dom: tdom, content: new_text),
                  )
                }
              }
              #(olds, 0)
            }
          }
        }
        _, _ ->
          patch_single_child(
            scope,
            parent_dom,
            olds,
            old_len,
            old0,
            new0,
            raw_news,
            whole,
            end_anchor,
            up_anchor,
          )
      }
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

@target(javascript)
fn patch_single_child(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  old0: MountedNode(host_node),
  new0: Node(Erased),
  raw_news: List(Node(Erased)),
  whole: Bool,
  end_anchor: Option(host_node),
  up_anchor: Option(fn() -> Option(host_node)),
) -> #(Vec(MountedNode(host_node)), Int) {
  case is_fast_single_child(new0) {
    True -> {
      let patched = case same_key_kind(old0, new0) {
        True -> patch_node(scope, old0, new0, parent_dom, end_anchor)
        False -> {
          let ins_anchor = case first_dom(old0) {
            Some(d) -> Some(d)
            None -> end_anchor
          }
          let m = mount_node(scope, new0, parent_dom, ins_anchor)
          unmount_and_remove(scope.tree, old0, parent_dom, False)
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
}

@target(javascript)
fn finish_prefix_item(
  olds: Vec(MountedNode(host_node)),
  i: Int,
  whole: Bool,
  old_item: MountedNode(host_node),
  patched: MountedNode(host_node),
) -> Int {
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

@target(javascript)
fn try_patch_prefix_fallback(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  i: Int,
  whole: Bool,
  end_anchor: Option(host_node),
  old_item: MountedNode(host_node),
  new_item: Node(Erased),
  kind: NodeKind,
) -> Int {
  case same_key_kind_tagged(old_item, new_item, kind) {
    False -> -1
    True -> {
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
      finish_prefix_item(olds, i, whole, old_item, patched)
    }
  }
}

@target(javascript)
/// Non-recursive single-item prefix patcher factored out of `stream_prefix_in_place`
/// so Gleam's decision-tree compiler emits one flat dispatch instead of duplicating
/// `patch_list_after_prefix` across every `(old_item, kind)` arm.
/// Returns `>= 0` (the item's live count) on match, or `-1` on miss (zero allocation).
fn try_patch_prefix_item(
  scope: RenderScope(host_node),
  parent_dom: host_node,
  olds: Vec(MountedNode(host_node)),
  old_len: Int,
  i: Int,
  whole: Bool,
  end_anchor: Option(host_node),
  new_item: Node(Erased),
  kind: NodeKind,
) -> Int {
  case kind {
    TextKind | EmptyKind | FragmentKind -> -1

    ElementKind -> {
      let old_item = ffi.vec_get(olds, i)
      case old_item {
        MountedElement(key: Keyed(ok), live: old_live, ..) ->
          case view.element_key(new_item) {
            Keyed(nk) if ok == nk -> {
              let patched =
                patch_node_tagged(
                  scope,
                  old_item,
                  new_item,
                  ElementKind,
                  parent_dom,
                  None,
                )
              case ffi.identical(patched, old_item) {
                True -> old_live
                False -> {
                  ffi.vec_set(olds, i, patched)
                  mounted_live(patched)
                }
              }
            }
            _ -> -1
          }
        MountedElement(key: NoKey, live: old_live, ..) ->
          case view.element_key(new_item) {
            NoKey -> {
              let patched =
                patch_node_tagged(
                  scope,
                  old_item,
                  new_item,
                  ElementKind,
                  parent_dom,
                  None,
                )
              case ffi.identical(patched, old_item) {
                True -> old_live
                False -> {
                  ffi.vec_set(olds, i, patched)
                  mounted_live(patched)
                }
              }
            }
            Keyed(_) -> -1
          }
        _ ->
          try_patch_prefix_fallback(
            scope,
            parent_dom,
            olds,
            old_len,
            i,
            whole,
            end_anchor,
            old_item,
            new_item,
            ElementKind,
          )
      }
    }

    ChildKindNode -> {
      let old_item = ffi.vec_get(olds, i)
      case old_item {
        MountedChild(ok, on, ot, inst) ->
          case view.child_identity_matches(new_item, ok, on, ot) {
            False -> -1
            True -> {
              let anchor = case ot == 0 || instance.is_deferred(inst) {
                False -> None
                True ->
                  case i + 1 < old_len {
                    True ->
                      case first_dom_in_vec(olds, i + 1, old_len) {
                        Some(d) -> Some(d)
                        None -> end_anchor
                      }
                    False -> end_anchor
                  }
              }
              let patched =
                view.with_child_spec4(
                  new_item,
                  scope,
                  old_item,
                  parent_dom,
                  anchor,
                  patch_mounted_child_matched,
                  old_item,
                )
              case ffi.identical(patched, old_item) {
                True -> 1
                False -> finish_prefix_item(olds, i, whole, old_item, patched)
              }
            }
          }
        _ -> -1
      }
    }

    HeadlessKind -> {
      let old_item = ffi.vec_get(olds, i)
      case old_item {
        MountedHeadless(ok, on, od, _) ->
          case view.headless_identity_matches(new_item, ok, on, od) {
            False -> -1
            True -> {
              let patched =
                view.with_headless_spec4(
                  new_item,
                  scope,
                  old_item,
                  parent_dom,
                  None,
                  patch_mounted_headless_matched,
                  old_item,
                )
              case ffi.identical(patched, old_item) {
                True -> 1
                False -> finish_prefix_item(olds, i, whole, old_item, patched)
              }
            }
          }
        _ -> -1
      }
    }

    LazyKind -> {
      let old_item = ffi.vec_get(olds, i)
      case old_item {
        MountedLazy(ok, _, _, _, _, _, old_live) ->
          case ok == view.lazy_key(new_item) {
            False -> -1
            True -> {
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
              case ffi.identical(patched, old_item) && old_live == 0 {
                True -> 0
                False -> finish_prefix_item(olds, i, whole, old_item, patched)
              }
            }
          }
        _ ->
          try_patch_prefix_fallback(
            scope,
            parent_dom,
            olds,
            old_len,
            i,
            whole,
            end_anchor,
            old_item,
            new_item,
            LazyKind,
          )
      }
    }

    KeepAliveKind | SlotKind ->
      try_patch_prefix_fallback(
        scope,
        parent_dom,
        olds,
        old_len,
        i,
        whole,
        end_anchor,
        ffi.vec_get(olds, i),
        new_item,
        kind,
      )
  }
}

@target(javascript)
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

    [new_item, ..rest] -> {
      let item_live =
        try_patch_prefix_item(
          scope,
          parent_dom,
          olds,
          old_len,
          i,
          whole,
          end_anchor,
          new_item,
          view.node_kind(new_item),
        )
      case item_live < 0 {
        True ->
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
        False ->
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
}

@target(javascript)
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
              // handles 2-row swap & full reverse with ZERO Maps/LIS and unboxed anchors!
              let #(os, oe, ns, ne, tail_anchor_raw) =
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
                  option.unwrap(tail_after_suffix, parent_dom),
                )
              let tail_anchor = case
                ffi.identical(tail_anchor_raw, parent_dom)
              {
                True -> None
                False -> Some(tail_anchor_raw)
              }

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

@target(javascript)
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

@target(javascript)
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
  tail_anchor: host_node,
) -> #(Int, Int, Int, Int, host_node) {
  case os > oe || ns > ne {
    True -> #(os, oe, ns, ne, tail_anchor)
    False -> {
      let old_s = ffi.vec_get(olds, os)
      let new_s = ffi.vec_get(rest_news, ns)
      let ns_kind = view.node_kind(new_s)
      case same_key_kind_tagged(old_s, new_s, ns_kind) {
        // Branch 1: Head-Head (0 DOM moves)
        True -> {
          let patched =
            patch_matched_in_vec_raw(
              scope,
              old_s,
              new_s,
              ns_kind,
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
          let ne_kind = view.node_kind(new_e)
          case same_key_kind_tagged(old_e, new_e, ne_kind) {
            // Branch 2: Tail-Tail (0 DOM moves)
            True -> {
              let patched =
                patch_matched_in_vec_raw(
                  scope,
                  old_e,
                  new_e,
                  ne_kind,
                  parent_dom,
                  olds,
                  0,
                  0,
                  tail_anchor,
                )
              ffi.vec_set(out, prefix_i + ne, patched)
              let next_tail = first_dom_or_end(patched, tail_anchor)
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
              case same_keyed_match_tagged(old_s, new_e, ne_kind) {
                // Branch 3: Keyed Head-Tail (1 DOM move to end of middle)
                True -> {
                  let patched =
                    patch_matched_in_vec_raw(
                      scope,
                      old_s,
                      new_e,
                      ne_kind,
                      parent_dom,
                      olds,
                      os + 1,
                      oe + 1,
                      tail_anchor,
                    )
                  let next_tail =
                    move_mounted_and_first(
                      scope.tree,
                      patched,
                      parent_dom,
                      tail_anchor,
                      parent_dom,
                    )
                  ffi.vec_set(out, prefix_i + ne, patched)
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
                  case same_keyed_match_tagged(old_e, new_s, ns_kind) {
                    // Branch 4: Keyed Tail-Head (1 DOM move to start of middle)
                    True -> {
                      let head_anchor =
                        first_dom_in_vec_or_end(olds, os, oe, tail_anchor)
                      let patched =
                        patch_matched_in_vec_raw(
                          scope,
                          old_e,
                          new_s,
                          ns_kind,
                          parent_dom,
                          olds,
                          0,
                          0,
                          tail_anchor,
                        )
                      let _ =
                        move_mounted_and_first(
                          scope.tree,
                          patched,
                          parent_dom,
                          head_anchor,
                          parent_dom,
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
fn lis_reconstruct(prev: Int32Vec, lis_pos: Int32Vec, j: Int, k: Int) -> Nil {
  case j < 0 {
    True -> Nil
    False -> {
      ffi.int32_set(lis_pos, j, k)
      lis_reconstruct(prev, lis_pos, j - 1, ffi.int32_get(prev, k))
    }
  }
}

@target(javascript)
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

@target(javascript)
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

// --- Tree Snapshot Builder (consumed by `runtime.snapshot_tree` & `lui/testing/play`) ---

@target(javascript)
pub fn snapshot_instance(
  inst: Instance(host_node),
  encode: fn(Codec(Erased), Erased) -> Result(Json, String),
  states_out: Vec(#(String, Json)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Json)))),
) -> SnapshotNode {
  let path = instance.path(inst)
  let is_failed = instance.is_failed(inst)
  let is_deferred = instance.is_deferred(inst)
  case is_deferred {
    True -> ffi.vec_push(deferred_out, path)
    False -> Nil
  }

  let codec_opt: Option(Codec(Erased)) = instance.state_codec(inst)
  let encoded_state = case
    instance.restores_state(inst) && !is_failed && !is_deferred,
    codec_opt
  {
    True, Some(c) ->
      case ffi.try_call2(encode, c, instance.model(inst)) {
        Ok(Ok(encoded)) -> {
          ffi.vec_push(states_out, #(path, encoded))
          Some(encoded)
        }
        _ -> None
      }
    _, _ -> None
  }

  // Snapshot any KeepAlive parked states owned by this instance
  case instance.has_kept_children(inst) {
    True -> {
      let kept_states = ffi.vec_new()
      let kept_vec = instance.kept_children_vec(inst)
      snapshot_kept_vec(
        kept_vec,
        0,
        ffi.vec_length(kept_vec),
        encode,
        kept_states,
      )
      case ffi.vec_length(kept_states) > 0 {
        True -> ffi.vec_push(kept_out, #(path, ffi.vec_to_list(kept_states)))
        False -> Nil
      }
    }
    False -> Nil
  }

  let inner_snap =
    snapshot_mounted(
      instance.mounted(inst),
      encode,
      states_out,
      deferred_out,
      kept_out,
    )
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

@target(javascript)
fn snapshot_kept_vec(
  vec: Vec(KeptEntry(host_node)),
  idx: Int,
  len: Int,
  encode: fn(Codec(Erased), Erased) -> Result(Json, String),
  kept_states: Vec(#(String, Json)),
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let entry = ffi.vec_get(vec, idx)
      let dummy_def = ffi.vec_new()
      let dummy_kept = ffi.vec_new()
      let _ =
        snapshot_mounted(
          entry.mounted,
          encode,
          kept_states,
          dummy_def,
          dummy_kept,
        )
      snapshot_kept_vec(vec, idx + 1, len, encode, kept_states)
    }
  }
}

@target(javascript)
pub fn snapshot_mounted(
  node: MountedNode(host_node),
  encode: fn(Codec(Erased), Erased) -> Result(Json, String),
  states_out: Vec(#(String, Json)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Json)))),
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
        is_svg: path_ns.same_namespace(ns, Svg),
        class_name: class_name,
        attrs: attrs,
        styles: styles,
        children: snapshot_vec(
          children,
          0,
          ffi.vec_length(children),
          encode,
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
          encode,
          states_out,
          deferred_out,
          kept_out,
          [],
        ),
      )
    MountedLazy(_, _, _, _, _, inner, _) ->
      snapshot_mounted(inner, encode, states_out, deferred_out, kept_out)
    MountedChild(_, _, _, inst) ->
      snapshot_instance(inst, encode, states_out, deferred_out, kept_out)
    MountedHeadless(_, _, _, inst) ->
      snapshot_instance(inst, encode, states_out, deferred_out, kept_out)
    MountedSlotOutlet(outlet) ->
      snapshot_mounted(
        ffi.get_ref(outlet.inner),
        encode,
        states_out,
        deferred_out,
        kept_out,
      )
    MountedKeepAlive(_, _, _, inner) ->
      snapshot_mounted(
        ffi.get_ref(inner),
        encode,
        states_out,
        deferred_out,
        kept_out,
      )
  }
}

@target(javascript)
fn snapshot_vec(
  vec: Vec(MountedNode(host_node)),
  idx: Int,
  len: Int,
  encode: fn(Codec(Erased), Erased) -> Result(Json, String),
  states_out: Vec(#(String, Json)),
  deferred_out: Vec(String),
  kept_out: Vec(#(String, List(#(String, Json)))),
  acc_rev: List(SnapshotNode),
) -> List(SnapshotNode) {
  case idx >= len {
    True -> list.reverse(acc_rev)
    False -> {
      let s =
        snapshot_mounted(
          ffi.vec_get(vec, idx),
          encode,
          states_out,
          deferred_out,
          kept_out,
        )
      snapshot_vec(
        vec,
        idx + 1,
        len,
        encode,
        states_out,
        deferred_out,
        kept_out,
        [s, ..acc_rev],
      )
    }
  }
}

@internal
pub type JsOnlyTarget
