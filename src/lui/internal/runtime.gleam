import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import lui/codec.{type Codec}
import lui/command.{type Command}
import lui/component.{
  type Component, type LogicData, type Observer, type ReadSpec, type ShareSpec,
  LazyFailed, LazyIdle, LazyLoaded, LazyLoading,
}
import lui/head.{type HeadNode, type ResolvedHead, HeadNode}
import lui/internal/attribute.{type Namespace, Html, Svg}
import lui/internal/cmd_engine.{type CmdEnv, CmdEnv}
import lui/internal/ffi.{type Erased, type Vec}
import lui/internal/instance.{type Instance}
import lui/internal/kernel.{
  type AdoptionAdapter, type ErasedComponent, type ErasedHeadless,
  type ErasedLazy, type HydrationCursor, type KeptEntry, type MountedNode,
  type PendingOnChange, type RenderScope, type RestoreSaved, type Tree,
  MountedChild, MountedElement, MountedEmpty, MountedHeadless, PendingOnChange,
  RenderScope, RuntimeHooks, Tree,
}
import lui/internal/path_ns
import lui/internal/share_engine.{
  type ReadSpecData, type ShareEnv, type ShareSpecData, ReadSpecData, ShareEnv,
  ShareSpecData,
}
import lui/internal/sub_engine.{
  type ObserverData, type ObserverEnv, type SubEnv, ObserverData, ObserverEnv,
  SubEnv,
}
import lui/renderer.{
  type Host, type LogEntry, type LogKind, type MountOptions, type MountedRoot,
  type PendingCommandInfo, type TreeSnapshot, LogCommandCompleted,
  LogCommandInterrupted, LogCommandStarted, LogDrawn, LogEmitted, LogEntry,
  LogFailed, LogMessage, LogMounted, LogSharedUpdated, LogSubscriptionStarted,
  LogSubscriptionStopped, LogUnmounted, PendingCommandInfo, TreeSnapshot,
}
import lui/step.{type OwnerSend, type Step}
import lui/view.{
  type ChildSpec, type HeadlessSpec, type Node, ElementKind, FeatureChildKind,
  LazyChildKind, NormalChildKind, ProvidedLazyKind, ProvidedSyncKind,
}

const max_start_rounds = 100

const max_flush_loops = 100

const max_shared_rounds = 100

const eq_true = Ok(True)

const eq_false = Ok(False)

// --- Public Runtime Entrypoints (matching DESIGN.md §4.1) ---

pub fn mount_root(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> MountedRoot(msg) {
  mount_root_internal(host, container, comp, props, opts, False, Html, None)
}

/// Mount root with an explicit container namespace (e.g. mounting directly into an SVG element).
pub fn mount_root_with_namespace(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  root_namespace: Namespace,
) -> MountedRoot(msg) {
  mount_root_internal(
    host,
    container,
    comp,
    props,
    opts,
    False,
    root_namespace,
    None,
  )
}

/// Mount root with per-root browser fast-path ops (single checked writer + live event bindings).
pub fn mount_root_with_browser_ops(
  host: Host(h),
  container: h,
  comp: Component(p, m, msg, e),
  props: p,
  opts: MountOptions,
  root_namespace: Namespace,
  ops: kernel.BrowserOps(h),
) -> MountedRoot(msg) {
  mount_root_internal(
    host,
    container,
    comp,
    props,
    opts,
    False,
    root_namespace,
    Some(ops),
  )
}

/// Mount root with runtime event logging enabled (used by `lui/testing/play`).
pub fn mount_root_logged(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
) -> MountedRoot(msg) {
  mount_root_internal(host, container, comp, props, opts, True, Html, None)
}

fn mount_root_internal(
  host: Host(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  log_enabled: Bool,
  root_namespace: Namespace,
  browser_ops: Option(kernel.BrowserOps(host_node)),
) -> MountedRoot(msg) {
  let tree =
    create_tree(
      host,
      container,
      root_namespace,
      opts,
      log_enabled,
      browser_ops,
      None,
      None,
      None,
    )
  let comp_erased: ErasedComponent = ffi.unsafe_coerce(comp)
  let comp_ld = comp_logic_data(comp_erased)
  let props_erased: Erased = ffi.unsafe_coerce(props)
  let root_key = renderer.mount_root_key(opts)
  let root_path = path_ns.child_segment(comp_ld.name, root_key)

  enter(tree)
  let root_inst =
    ffi.try_finally(
      fn() {
        let inst =
          ffi.try_finally(
            fn() {
              ffi.set_ref(tree.flushing, True)
              let r =
                mount_normal_instance(
                  tree,
                  None,
                  None,
                  Some(root_path),
                  None,
                  0,
                  root_namespace,
                  comp_erased,
                  root_key,
                  props_erased,
                  None,
                  [],
                  None,
                  None,
                  container,
                  None,
                  None,
                )
              ffi.set_ref(tree.root, Some(r))
              ffi.set_ref(tree.shared_rounds, 0)
              flush_convergence_loop(tree, 0)
              sync_head(tree)
              tree.host.commit()
              r
            },
            fn() { ffi.set_ref(tree.flushing, False) },
          )
        drain_post_commit(tree)
        inst
      },
      fn() { leave(tree) },
    )

  case ffi.set_size(tree.deferred_paths) == 0 {
    True -> mark_adopted_tree(tree)
    False -> Nil
  }

  build_mounted_root(tree, root_inst)
}

/// Hydrate a root component into pre-existing DOM using a unified `AdoptionAdapter(h)`
/// (built by `lui/internal/dom_adoption`) and optional `RestoreSaved` decoder closure.
pub fn hydrate_root(
  adapter: AdoptionAdapter(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  restore_saved: Option(RestoreSaved),
  hydrate_node_fn: fn(
    RenderScope(host_node),
    Node(Erased),
    host_node,
    Option(host_node),
    HydrationCursor(host_node),
  ) -> MountedNode(host_node),
) -> MountedRoot(msg) {
  hydrate_root_internal(
    adapter,
    container,
    comp,
    props,
    opts,
    restore_saved,
    False,
    hydrate_node_fn,
  )
}

/// Logged variant of `hydrate_root` used exclusively by `lui/testing/play.hydrate`
/// so hydrated test roots record `play.emitted` and `play.log` without affecting production builds.
pub fn hydrate_root_logged(
  adapter: AdoptionAdapter(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  restore_saved: Option(RestoreSaved),
  hydrate_node_fn: fn(
    RenderScope(host_node),
    Node(Erased),
    host_node,
    Option(host_node),
    HydrationCursor(host_node),
  ) -> MountedNode(host_node),
) -> MountedRoot(msg) {
  hydrate_root_internal(
    adapter,
    container,
    comp,
    props,
    opts,
    restore_saved,
    True,
    hydrate_node_fn,
  )
}

fn hydrate_root_internal(
  adapter: AdoptionAdapter(host_node),
  container: host_node,
  comp: Component(props, model, msg, event),
  props: props,
  opts: MountOptions,
  restore_saved: Option(RestoreSaved),
  log_enabled: Bool,
  hydrate_node_fn: fn(
    RenderScope(host_node),
    Node(Erased),
    host_node,
    Option(host_node),
    HydrationCursor(host_node),
  ) -> MountedNode(host_node),
) -> MountedRoot(msg) {
  let host = adapter.host
  let container_ns = case adapter.is_svg_element(container) {
    True -> Svg
    False -> Html
  }
  let root_namespace =
    path_ns.child_namespace_for(container_ns, host.tag_name(container))
  let tree =
    create_tree(
      host,
      container,
      root_namespace,
      opts,
      log_enabled,
      adapter.live_ops,
      Some(adapter),
      Some(hydrate_node_fn),
      restore_saved,
    )
  let comp_erased: ErasedComponent = ffi.unsafe_coerce(comp)
  let comp_ld = comp_logic_data(comp_erased)
  let props_erased: Erased = ffi.unsafe_coerce(props)
  let root_key = renderer.mount_root_key(opts)
  let root_path = path_ns.child_segment(comp_ld.name, root_key)

  // If caller passed a standard Host (host.made == None), drive built-in cursor adoption
  // over existing SSR DOM nodes via `adapter`.
  // If caller passed a custom Host with `host.made == Some(_)`, the host itself drives adoption.
  let root_cursor = case host.made {
    Some(_) -> None
    None ->
      Some(kernel.make_hydration_cursor(
        adapter,
        container,
        path_ns.is_html_custom_element(root_namespace, host.tag_name(container)),
      ))
  }

  enter(tree)
  let root_inst =
    ffi.try_finally(
      fn() {
        let inst =
          ffi.try_finally(
            fn() {
              ffi.set_ref(tree.flushing, True)
              let r =
                mount_normal_instance(
                  tree,
                  None,
                  None,
                  Some(root_path),
                  None,
                  0,
                  root_namespace,
                  comp_erased,
                  root_key,
                  props_erased,
                  None,
                  [],
                  None,
                  None,
                  container,
                  None,
                  root_cursor,
                )
              case root_cursor {
                Some(c) -> kernel.drain_remaining_cursor(host, c)
                None -> Nil
              }
              ffi.set_ref(tree.root, Some(r))
              ffi.set_ref(tree.shared_rounds, 0)
              flush_convergence_loop(tree, 0)
              sync_head(tree)
              tree.host.commit()
              r
            },
            fn() { ffi.set_ref(tree.flushing, False) },
          )
        drain_post_commit(tree)
        inst
      },
      fn() { leave(tree) },
    )

  case ffi.set_size(tree.deferred_paths) == 0 {
    True -> mark_adopted_tree(tree)
    False -> Nil
  }

  build_mounted_root(tree, root_inst)
}

fn mount_or_hydrate(
  tree: Tree(host_node),
  scope: RenderScope(host_node),
  vnode: Node(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> MountedNode(host_node) {
  case cursor, tree.hydrate_node_fn {
    Some(c), Some(hfn) -> hfn(scope, vnode, parent_dom, anchor, c)
    _, _ -> kernel.mount_node(scope, vnode, parent_dom, anchor)
  }
}

pub fn flush_sync(root: MountedRoot(msg)) -> Nil {
  renderer.flush_sync(root)
}

pub fn snapshot_tree(
  root: MountedRoot(msg),
  encode: fn(Codec(Erased), Erased) -> Result(Json, String),
) -> TreeSnapshot {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  let states_out = ffi.vec_new()
  let deferred_out = ffi.vec_new()
  let kept_out = ffi.vec_new()
  let #(root_path, root_node) = case ffi.get_ref(tree.root) {
    None -> #("", renderer.SnapEmpty)
    Some(root_inst) -> #(
      instance.path(root_inst),
      kernel.snapshot_instance(
        root_inst,
        encode,
        states_out,
        deferred_out,
        kept_out,
      ),
    )
  }
  let resolved_head = compute_current_head(tree)
  TreeSnapshot(
    root_path: root_path,
    root_key: renderer.mount_root_key(tree.opts),
    root_node: root_node,
    head: resolved_head,
    states: ffi.vec_to_list(states_out),
    deferred: ffi.vec_to_list(deferred_out),
    kept: ffi.vec_to_list(kept_out),
  )
}

pub fn mark_adopted(root: MountedRoot(msg)) -> Nil {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  mark_adopted_tree(tree)
}

pub fn get_root_model(root: MountedRoot(msg)) -> Result(Erased, String) {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  case ffi.get_ref(tree.root) {
    None -> Error("Root component is not mounted")
    Some(root_inst) ->
      case instance.model_opt(root_inst) {
        Some(m) -> Ok(m)
        None -> Error("Root component model was not initialized")
      }
  }
}

pub fn set_root_props(root: MountedRoot(msg), props: props) -> Nil {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  case ffi.get_ref(tree.disposed), ffi.get_ref(tree.root) {
    True, _ | _, None -> Nil
    False, Some(root_inst) ->
      case instance.is_disposed_or_failed(root_inst) {
        True -> Nil
        False -> {
          let next_props: Erased = ffi.unsafe_coerce(props)
          let old_props = instance.props(root_inst)
          let comp: ErasedComponent =
            ffi.unsafe_coerce(instance.comp_def(root_inst))
          let ld = comp_logic_data(comp)
          case props_equal(ld.props_equal, old_props, next_props) {
            Ok(True) -> Nil
            Error(err) -> {
              enter(tree)
              ffi.try_finally(
                fn() {
                  fail_instance(tree, root_inst, "props_equal", err)
                  schedule_flush(tree)
                },
                fn() { leave(tree) },
              )
            }
            Ok(False) -> {
              enter(tree)
              ffi.try_finally(
                fn() {
                  instance.set_props(root_inst, next_props)
                  mark_dirty(tree, root_inst)
                  sync_shares(tree, root_inst)
                  mark_subs_dirty(tree, root_inst)
                  mark_head_dirty_if_needed(tree, root_inst)
                  schedule_flush(tree)
                },
                fn() { leave(tree) },
              )
            }
          }
        }
      }
  }
}

pub fn get_emitted(root: MountedRoot(msg)) -> List(Erased) {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  ffi.vec_to_list(tree.emitted_root)
}

pub fn get_log(root: MountedRoot(msg)) -> List(LogEntry) {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  ffi.vec_to_list(tree.log)
}

pub fn get_pending_commands(
  root: MountedRoot(msg),
) -> List(PendingCommandInfo) {
  let tree: Tree(Erased) = ffi.unsafe_coerce(renderer.mounted_root_tree(root))
  case ffi.set_size(tree.cmd_instances) == 0 {
    True -> []
    False -> {
      let out = ffi.vec_new()
      let insts = ffi.set_to_vec(tree.cmd_instances)
      ffi.call_cmd_collect_pending(insts, out, PendingCommandInfo)
      ffi.vec_to_list(out)
    }
  }
}

// --- Tree Construction & Wiring ---

fn comp_logic_data(
  comp: ErasedComponent,
) -> LogicData(Erased, Erased, Erased, Erased) {
  component.component_logic_data(comp)
}

fn headless_logic_data(
  comp: ErasedHeadless,
) -> LogicData(Erased, Erased, Erased, Erased) {
  component.headless_logic_data(comp)
}

fn inst_logic_data(
  inst: Instance(host_node),
) -> LogicData(Erased, Erased, Erased, Erased) {
  case instance.is_headless(inst) {
    False -> comp_logic_data(ffi.unsafe_coerce(instance.comp_def(inst)))
    True -> headless_logic_data(ffi.unsafe_coerce(instance.comp_def(inst)))
  }
}

fn create_tree(
  host: Host(host_node),
  container: host_node,
  root_namespace: Namespace,
  opts: MountOptions,
  log_enabled: Bool,
  browser_ops: Option(kernel.BrowserOps(host_node)),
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
  restore_saved: Option(RestoreSaved),
) -> Tree(host_node) {
  let features = ffi.map_new()
  list.each(renderer.mount_features(opts), fn(pair) {
    ffi.map_set(features, pair.0, pair.1)
  })

  let deferred_paths = ffi.set_new()
  case renderer.mount_deferred_paths(opts) {
    None -> Nil
    Some(src) ->
      list.each(ffi.set_to_list(src), fn(p) { ffi.set_add(deferred_paths, p) })
  }

  let hooks =
    RuntimeHooks(
      mount_child: mount_child_spec,
      patch_child: patch_child_spec,
      mount_headless: mount_headless_spec,
      patch_headless: patch_headless_spec,
      dispose_instance: dispose_instance,
      on_unpark_instance: on_unpark_instance,
      dispatch_to_instance: send_erased,
      dispatch_to_instance_id: dispatch_by_id,
      fail_instance: fail_instance,
      log_event: log_event,
      enter: enter,
      leave: leave,
    )

  Tree(
    host: host,
    container: container,
    root_namespace: root_namespace,
    opts: opts,
    hooks: hooks,
    browser_ops: browser_ops,
    adoption: adoption,
    hydrate_node_fn: hydrate_node_fn,
    root: ffi.new_ref(None),
    instances_by_id: ffi.map_new(),
    cmd_instances: ffi.set_new(),
    dirty: ffi.set_new(),
    subs_dirty: ffi.set_new(),
    observers_dirty: ffi.set_new(),
    parked_dirty: ffi.set_new(),
    pending_on_change: ffi.vec_new(),
    scheduled: ffi.new_ref(False),
    flushing: ffi.new_ref(False),
    entered: ffi.new_ref(0),
    starts: ffi.vec_new(),
    work: ffi.vec_new(),
    committed: ffi.vec_new(),
    before_commit_mounts: ffi.vec_new(),
    after_commit_mounts: ffi.vec_new(),
    has_head_count: ffi.new_ref(0),
    head_dirty: ffi.new_ref(False),
    last_head: ffi.new_ref(head.empty_resolved()),
    last_head_sig: ffi.new_ref(""),
    adopted: ffi.new_ref(False),
    adopted_waiters: ffi.vec_new(),
    deferred_paths: deferred_paths,
    restore_saved: restore_saved,
    features: features,
    emitted_root: ffi.vec_new(),
    log_enabled: log_enabled,
    log: ffi.vec_new(),
    log_seq: ffi.new_ref(0),
    shared_rounds: ffi.new_ref(0),
    disposed: ffi.new_ref(False),
  )
}

fn build_mounted_root(
  tree: Tree(host_node),
  root_inst: Instance(host_node),
) -> MountedRoot(msg) {
  renderer.make_mounted_root(
    fn(msg) { send_erased(tree, root_inst, ffi.unsafe_coerce(msg)) },
    fn() { flush(tree) },
    fn() { dispose_tree(tree) },
    fn(cb) {
      case ffi.get_ref(tree.adopted) {
        True -> cb()
        False -> ffi.vec_push(tree.adopted_waiters, cb)
      }
    },
    fn() { ffi.get_ref(tree.adopted) },
    fn() { ffi.get_ref(tree.last_head) },
    ffi.unsafe_coerce(tree),
  )
}

fn dispose_tree(tree: Tree(host_node)) -> Nil {
  case ffi.get_ref(tree.disposed) {
    True -> Nil
    False -> {
      ffi.set_ref(tree.disposed, True)
      case ffi.get_ref(tree.root) {
        None -> Nil
        Some(root_inst) -> {
          let mounted = instance.mounted(root_inst)
          dispose_instance(tree, root_inst)
          case
            path_ns.is_html_custom_element(
              tree.root_namespace,
              tree.host.tag_name(tree.container),
            )
          {
            True ->
              kernel.remove_mounted_dom(tree.host, mounted, tree.container)
            False -> tree.host.clear_children(tree.container)
          }
        }
      }
      ffi.set_clear(tree.dirty)
      ffi.set_clear(tree.subs_dirty)
      ffi.set_clear(tree.observers_dirty)
      ffi.set_clear(tree.parked_dirty)
      ffi.vec_clear(tree.pending_on_change)
      ffi.vec_clear(tree.starts)
      ffi.vec_clear(tree.work)
      ffi.vec_clear(tree.committed)
      ffi.vec_clear(tree.before_commit_mounts)
      ffi.vec_clear(tree.after_commit_mounts)
      ffi.vec_clear(tree.adopted_waiters)
      ffi.vec_clear(tree.emitted_root)
      ffi.map_clear(tree.instances_by_id)
      ffi.set_clear(tree.cmd_instances)
      tree.host.dispose_host()
    }
  }
}

fn mark_adopted_tree(tree: Tree(host_node)) -> Nil {
  case ffi.get_ref(tree.adopted) {
    True -> Nil
    False -> {
      ffi.set_ref(tree.adopted, True)
      let waiters = ffi.vec_copy(tree.adopted_waiters)
      ffi.vec_clear(tree.adopted_waiters)
      run_thunks_vec(waiters, 0, ffi.vec_length(waiters))
    }
  }
}

fn resolve_deferred_path(tree: Tree(host_node), path: String) -> Nil {
  case ffi.set_delete(tree.deferred_paths, path) {
    True ->
      case ffi.set_size(tree.deferred_paths) == 0 {
        True -> mark_adopted_tree(tree)
        False -> Nil
      }
    False -> Nil
  }
}

// --- Instance Creation & Mounting ---

fn inst_namespace(inst: Instance(host_node)) -> Namespace {
  case instance.is_svg(inst) {
    True -> Svg
    False -> Html
  }
}

fn set_inst_namespace(inst: Instance(host_node), ns: Namespace) -> Nil {
  instance.set_svg(inst, case ns {
    Svg -> True
    Html -> False
  })
}

fn make_base_instance(
  tree: Tree(host_node),
  parent: Option(Instance(host_node)),
  declarer: Option(Instance(host_node)),
  name: String,
  key: String,
  explicit_path: Option(String),
  path_prefix: Option(String),
  depth: Int,
  ns: Namespace,
  is_headless: Bool,
  comp_def: Erased,
  props: Erased,
  on_emit: Option(fn(Erased) -> Option(Erased)),
  slots: List(#(String, Node(Erased))),
  fallback: Option(fn(String) -> Node(Erased)),
  on_failure: Option(fn(String) -> Option(Erased)),
  headless_render: Option(fn(Erased) -> Node(Erased)),
  parent_dom: host_node,
  initial_anchor: Option(host_node),
  has_head: Bool,
  restore: Bool,
  state_codec: Option(Codec(Erased)),
) -> Instance(host_node) {
  let id = ffi.next_uid()
  let inst =
    instance.new(
      id,
      name,
      key,
      explicit_path,
      path_prefix,
      depth,
      is_headless,
      has_head,
      restore,
      parent,
      declarer,
      comp_def,
      props,
      on_emit,
      slots,
      fallback,
      on_failure,
      headless_render,
      parent_dom,
      initial_anchor,
      state_codec,
      MountedEmpty,
    )
  set_inst_namespace(inst, ns)
  case is_headless {
    True -> kernel.ensure_in_id_map(tree, inst)
    False -> Nil
  }
  let parent_parked = case parent {
    Some(p) -> {
      ffi.set_add(instance.children_set(p), inst)
      instance.is_parked(p)
    }
    None -> False
  }
  case parent_parked {
    True -> instance.set_parked(inst, True)
    False -> Nil
  }
  case has_head && !parent_parked {
    True -> {
      ffi.set_ref(tree.has_head_count, ffi.get_ref(tree.has_head_count) + 1)
      ffi.set_ref(tree.head_dirty, True)
      instance.adjust_head_subtree(inst, 1)
    }
    False -> Nil
  }
  inst
}

fn try_restore_state(
  tree: Tree(host_node),
  inst: Instance(host_node),
  restore: Bool,
  state_codec: Option(Codec(Erased)),
) -> Option(Erased) {
  case restore, tree.restore_saved {
    False, _ | _, None -> None
    True, Some(restore_fn) -> {
      let path = instance.path(inst)
      case restore_fn(path, state_codec) {
        Ok(val_opt) -> val_opt
        Error(err) -> {
          report_error(tree, path, "hydrate_decode", err)
          None
        }
      }
    }
  }
}

fn mount_normal_instance(
  tree: Tree(host_node),
  parent: Option(Instance(host_node)),
  declarer: Option(Instance(host_node)),
  explicit_path: Option(String),
  path_prefix: Option(String),
  depth: Int,
  ns: Namespace,
  comp: ErasedComponent,
  key: String,
  props: Erased,
  on_emit: Option(fn(Erased) -> Option(Erased)),
  slots: List(#(String, Node(Erased))),
  fallback: Option(fn(String) -> Node(Erased)),
  on_failure: Option(fn(String) -> Option(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> Instance(host_node) {
  let ld = comp_logic_data(comp)
  let has_head = option.is_some(ld.head) || option.is_some(ld.head_reducer)
  let inst =
    make_base_instance(
      tree,
      parent,
      declarer,
      ld.name,
      key,
      explicit_path,
      path_prefix,
      depth,
      ns,
      False,
      ffi.unsafe_coerce(comp),
      props,
      on_emit,
      slots,
      fallback,
      on_failure,
      None,
      parent_dom,
      anchor,
      has_head,
      ld.restore,
      ld.state_codec,
    )
  instance.set_def_id(inst, component.component_def_id(comp))
  mount_instance_body(
    tree,
    inst,
    False,
    ld.name,
    ld.reads,
    ld.shares,
    ld.init,
    ld.restore,
    ld.state_codec,
    option.is_some(ld.subscriptions),
    ld.observers,
    props,
    inst,
    None,
    parent_dom,
    anchor,
    cursor,
  )
}

fn mount_headless_instance(
  tree: Tree(host_node),
  parent: Option(Instance(host_node)),
  declarer: Option(Instance(host_node)),
  explicit_path: Option(String),
  path_prefix: Option(String),
  depth: Int,
  ns: Namespace,
  comp: ErasedHeadless,
  key: String,
  props: Erased,
  on_emit: Option(fn(Erased) -> Option(Erased)),
  render: fn(Erased) -> Node(Erased),
  fallback: Option(fn(String) -> Node(Erased)),
  on_failure: Option(fn(String) -> Option(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> Instance(host_node) {
  let ld = headless_logic_data(comp)
  let has_head = option.is_some(ld.head) || option.is_some(ld.head_reducer)
  let inst =
    make_base_instance(
      tree,
      parent,
      declarer,
      ld.name,
      key,
      explicit_path,
      path_prefix,
      depth,
      ns,
      True,
      ffi.unsafe_coerce(comp),
      props,
      on_emit,
      [],
      fallback,
      on_failure,
      Some(render),
      parent_dom,
      anchor,
      has_head,
      ld.restore,
      ld.state_codec,
    )
  instance.set_def_id(inst, component.headless_def_id(comp))
  let consumer_scope = option.unwrap(declarer, inst)
  mount_instance_body(
    tree,
    inst,
    True,
    ld.name,
    ld.reads,
    ld.shares,
    ld.init,
    ld.restore,
    ld.state_codec,
    option.is_some(ld.subscriptions),
    ld.observers,
    props,
    consumer_scope,
    Some(render),
    parent_dom,
    anchor,
    cursor,
  )
}

fn mount_instance_body(
  tree: Tree(host_node),
  inst: Instance(host_node),
  is_headless: Bool,
  comp_name: String,
  reads: List(ReadSpec(Erased)),
  shares: List(ShareSpec(Erased, Erased, Erased)),
  init_fn: fn(Erased) -> Step(Erased, Erased, Erased),
  restore: Bool,
  state_codec: Option(Codec(Erased)),
  has_subs: Bool,
  observers: List(fn(Erased, Erased) -> Observer),
  props: Erased,
  dispatch_scope: Instance(host_node),
  headless_render: Option(fn(Erased) -> Node(Erased)),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> Instance(host_node) {
  log_inst_event(tree, inst, LogMounted, comp_name)

  // Bind shared-state reads first (errors if a required read has no enclosing owner)
  let reads_ok = case reads {
    [] -> Ok(Nil)
    _ -> bind_reads(inst, reads)
  }
  case reads_ok {
    Error(err) -> {
      fail_instance_at(tree, inst, "reads", err, cursor)
      inst
    }
    Ok(Nil) -> {
      let init_res = case try_restore_state(tree, inst, restore, state_codec) {
        Some(restored_model) -> Ok(#(restored_model, None))
        None ->
          case ffi.try_call1(init_fn, props) {
            Ok(init_step) -> Ok(#(init_step.model, Some(init_step)))
            Error(err) -> Error(err)
          }
      }
      case init_res {
        Error(err) -> {
          fail_instance_at(tree, inst, "init", err, cursor)
          inst
        }
        Ok(#(initial_model, opt_step)) -> {
          instance.set_model(inst, initial_model)
          let shares_ok = case shares {
            [] -> Ok(Nil)
            _ -> init_shares(inst, shares, initial_model, props)
          }
          case shares_ok {
            Error(err) -> {
              fail_instance_at(tree, inst, "shares", err, cursor)
              inst
            }
            Ok(Nil) -> {
              instance.set_rendering(inst, True)
              let outcome =
                ffi.try_finally(
                  fn() {
                    let obs_res = case observers {
                      [] -> Ok([])
                      fns ->
                        case renderer.mount_is_server(tree.opts) {
                          True -> Ok([])
                          False -> evaluate_observers(fns, initial_model, props)
                        }
                    }
                    case obs_res {
                      Error(err) -> Error(#("observer", err))
                      Ok(captured_obs) -> {
                        let render_res = case is_headless {
                          False -> {
                            let comp: ErasedComponent =
                              ffi.unsafe_coerce(instance.comp_def(inst))
                            let vctx = make_view_context(inst)
                            case
                              ffi.try_call3(
                                component.component_view_fn(comp),
                                vctx,
                                initial_model,
                                props,
                              )
                            {
                              Ok(vnode) -> Ok(vnode)
                              Error(err) -> Error(#("view", err))
                            }
                          }
                          True -> {
                            let comp: ErasedHeadless =
                              ffi.unsafe_coerce(instance.comp_def(inst))
                            let pctx = make_part_context(inst)
                            case
                              ffi.try_call3(
                                component.headless_parts_fn(comp),
                                pctx,
                                initial_model,
                                props,
                              )
                            {
                              Error(err) -> Error(#("parts", err))
                              Ok(parts) -> {
                                instance.set_last_parts(inst, parts)
                                case headless_render {
                                  Some(render) ->
                                    case ffi.try_call1(render, parts) {
                                      Ok(vnode) -> Ok(vnode)
                                      Error(err) ->
                                        Error(#("headless_render", err))
                                    }
                                  None -> Ok(view.empty())
                                }
                              }
                            }
                          }
                        }
                        case render_res {
                          Error(e) -> Error(e)
                          Ok(vnode) -> {
                            let scope =
                              RenderScope(
                                tree: tree,
                                dispatch_scope: dispatch_scope,
                                tree_parent: inst,
                                path_prefix: None,
                                namespace: inst_namespace(inst),
                              )
                            case cursor {
                              Some(_) -> instance.set_mount_cursor(inst, cursor)
                              None -> Nil
                            }
                            let mounted =
                              ffi.try_finally(
                                fn() {
                                  mount_or_hydrate(
                                    tree,
                                    scope,
                                    vnode,
                                    parent_dom,
                                    anchor,
                                    cursor,
                                  )
                                },
                                fn() {
                                  case cursor {
                                    Some(_) ->
                                      instance.set_mount_cursor(inst, None)
                                    None -> Nil
                                  }
                                },
                              )
                            case instance.is_failed(inst) {
                              True -> {
                                kernel.unmount_and_remove(
                                  tree,
                                  mounted,
                                  parent_dom,
                                  True,
                                )
                                Ok(None)
                              }
                              False -> {
                                instance.set_mounted(inst, mounted)
                                kernel.bind_instance_wrapper_anchor(
                                  tree,
                                  inst,
                                  mounted,
                                )
                                Ok(Some(captured_obs))
                              }
                            }
                          }
                        }
                      }
                    }
                  },
                  fn() { instance.set_rendering(inst, False) },
                )
              case outcome {
                Error(#(phase, err)) -> {
                  fail_instance_at(tree, inst, phase, err, cursor)
                  inst
                }
                Ok(None) -> inst
                Ok(Some(captured_obs)) -> {
                  log_inst_event(tree, inst, LogDrawn, comp_name)
                  case captured_obs {
                    [] -> Nil
                    _ -> queue_pending_observers(tree, inst, captured_obs)
                  }
                  case opt_step {
                    Some(st) -> apply_step(tree, inst, st)
                    None -> Nil
                  }
                  case has_subs {
                    True -> mark_subs_dirty(tree, inst)
                    False -> Nil
                  }
                  inst
                }
              }
            }
          }
        }
      }
    }
  }
}

// --- Child & Headless Spec Hooks (called by kernel VDOM) ---

fn mount_resolved_child(
  scope: RenderScope(host_node),
  spec: ChildSpec(Erased),
  comp: ErasedComponent,
  explicit_path: Option(String),
  depth: Int,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> MountedNode(host_node) {
  let key = view.child_key(spec)
  let name = view.child_name(spec)
  let inst =
    mount_normal_instance(
      scope.tree,
      Some(scope.tree_parent),
      Some(scope.dispatch_scope),
      explicit_path,
      scope.path_prefix,
      depth,
      scope.namespace,
      comp,
      key,
      view.child_props(spec),
      view.child_on_emit(spec),
      view.child_slots(spec),
      view.child_fallback(spec),
      view.child_on_failure(spec),
      parent_dom,
      anchor,
      cursor,
    )
  case explicit_path {
    Some(p) -> resolve_deferred_path(scope.tree, p)
    None -> Nil
  }
  MountedChild(
    key: key,
    comp_name: name,
    impl_token: kernel.child_spec_token(spec),
    instance: inst,
  )
}

fn mount_loading_placeholder(
  tree: Tree(host_node),
  parent: Instance(host_node),
  declarer: Instance(host_node),
  ns: Namespace,
  spec: ChildSpec(Erased),
  path: String,
  depth: Int,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> Instance(host_node) {
  let placeholder =
    make_placeholder_instance(
      tree,
      parent,
      declarer,
      ns,
      spec,
      path,
      depth,
      parent_dom,
      anchor,
      True,
    )
  let loading_vnode = case view.child_loading_fallback(spec) {
    Some(f) ->
      case ffi.try_call(f) {
        Ok(n) -> n
        Error(_) -> view.empty()
      }
    None -> view.empty()
  }
  let loading_scope =
    RenderScope(
      tree: tree,
      dispatch_scope: declarer,
      tree_parent: placeholder,
      path_prefix: Some(path),
      namespace: ns,
    )
  let mounted =
    mount_or_hydrate(
      tree,
      loading_scope,
      loading_vnode,
      parent_dom,
      anchor,
      cursor,
    )
  instance.set_mounted(placeholder, mounted)
  kernel.bind_instance_wrapper_anchor(tree, placeholder, mounted)
  placeholder
}

fn mount_failed_placeholder(
  tree: Tree(host_node),
  parent: Instance(host_node),
  declarer: Instance(host_node),
  ns: Namespace,
  spec: ChildSpec(Erased),
  path: String,
  depth: Int,
  phase: String,
  err: String,
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> MountedNode(host_node) {
  let placeholder =
    make_placeholder_instance(
      tree,
      parent,
      declarer,
      ns,
      spec,
      path,
      depth,
      parent_dom,
      anchor,
      False,
    )
  resolve_deferred_path(tree, path)
  fail_instance_at(tree, placeholder, phase, err, cursor)
  MountedChild(
    key: view.child_key(spec),
    comp_name: view.child_name(spec),
    impl_token: kernel.child_spec_token(spec),
    instance: placeholder,
  )
}

fn mount_child_spec(
  scope: RenderScope(host_node),
  spec: ChildSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let parent = scope.tree_parent
  let declarer = scope.dispatch_scope
  let depth = instance.depth(parent) + 1
  let ns = scope.namespace
  let comp_name = view.child_name(spec)
  let key = view.child_key(spec)

  case view.child_kind(spec) {
    NormalChildKind ->
      mount_resolved_child(
        scope,
        spec,
        ffi.unsafe_coerce(view.child_kind_payload(spec)),
        None,
        depth,
        parent_dom,
        anchor,
        cursor,
      )

    ProvidedSyncKind -> {
      let path =
        kernel.scope_path_prefix(scope)
        <> "/"
        <> path_ns.child_segment(comp_name, key)
      mount_resolved_child(
        scope,
        spec,
        ffi.unsafe_coerce(view.child_kind_payload(spec)),
        Some(path),
        depth,
        parent_dom,
        anchor,
        cursor,
      )
    }

    FeatureChildKind -> {
      let feature_id = view.child_kind_feature_id(spec)
      let path =
        kernel.scope_path_prefix(scope)
        <> "/"
        <> path_ns.child_segment(comp_name, key)
      case ffi.map_get(tree.features, feature_id) {
        Some(comp_erased) ->
          mount_resolved_child(
            scope,
            spec,
            ffi.unsafe_coerce(comp_erased),
            Some(path),
            depth,
            parent_dom,
            anchor,
            cursor,
          )
        None ->
          case renderer.mount_is_server(tree.opts) {
            True -> {
              let placeholder =
                mount_loading_placeholder(
                  tree,
                  parent,
                  declarer,
                  ns,
                  spec,
                  path,
                  depth,
                  parent_dom,
                  anchor,
                  cursor,
                )
              MountedChild(
                key: key,
                comp_name: comp_name,
                impl_token: kernel.child_spec_token(spec),
                instance: placeholder,
              )
            }
            False ->
              mount_failed_placeholder(
                tree,
                parent,
                declarer,
                ns,
                spec,
                path,
                depth,
                "feature",
                "Missing feature: " <> feature_id,
                parent_dom,
                anchor,
                cursor,
              )
          }
      }
    }

    LazyChildKind | ProvidedLazyKind -> {
      let path =
        kernel.scope_path_prefix(scope)
        <> "/"
        <> path_ns.child_segment(comp_name, key)
      let lazy_comp: ErasedLazy =
        ffi.unsafe_coerce(view.child_kind_payload(spec))
      case component.lazy_state(lazy_comp) {
        LazyLoaded(comp) ->
          mount_resolved_child(
            scope,
            spec,
            comp,
            Some(path),
            depth,
            parent_dom,
            anchor,
            cursor,
          )
        LazyFailed(err) ->
          mount_failed_placeholder(
            tree,
            parent,
            declarer,
            ns,
            spec,
            path,
            depth,
            "lazy",
            err,
            parent_dom,
            anchor,
            cursor,
          )
        LazyIdle | LazyLoading(_) -> {
          let placeholder =
            mount_loading_placeholder(
              tree,
              parent,
              declarer,
              ns,
              spec,
              path,
              depth,
              parent_dom,
              anchor,
              cursor,
            )
          case renderer.mount_is_server(tree.opts) {
            True -> Nil
            False -> {
              instance.set_lazy_subscribed(placeholder, True)
              let unsub =
                component.lazy_subscribe(lazy_comp, fn() {
                  case
                    instance.is_disposed(placeholder)
                    || instance.is_disposed(declarer)
                    || ffi.get_ref(tree.disposed)
                  {
                    True -> Nil
                    False -> {
                      mark_dirty(tree, declarer)
                      schedule_flush(tree)
                    }
                  }
                })
              instance.set_lazy_unsub(placeholder, Some(unsub))
            }
          }
          MountedChild(
            key: key,
            comp_name: comp_name,
            impl_token: kernel.child_spec_token(spec),
            instance: placeholder,
          )
        }
      }
    }
  }
}

fn make_placeholder_instance(
  tree: Tree(host_node),
  parent: Instance(host_node),
  declarer: Instance(host_node),
  ns: Namespace,
  spec: ChildSpec(Erased),
  path: String,
  depth: Int,
  parent_dom: host_node,
  anchor: Option(host_node),
  is_deferred: Bool,
) -> Instance(host_node) {
  let inst =
    make_base_instance(
      tree,
      Some(parent),
      Some(declarer),
      view.child_name(spec),
      view.child_key(spec),
      Some(path),
      None,
      depth,
      ns,
      False,
      ffi.unsafe_coerce(Nil),
      view.child_props(spec),
      view.child_on_emit(spec),
      view.child_slots(spec),
      view.child_fallback(spec),
      view.child_on_failure(spec),
      None,
      parent_dom,
      anchor,
      False,
      False,
      None,
    )
  instance.set_deferred(inst, is_deferred)
  instance.set_placeholder(inst, True)
  inst
}

fn replace_deferred_child(
  scope: RenderScope(host_node),
  inst: Instance(host_node),
  spec: ChildSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let insert_anchor = case kernel.first_dom(instance.mounted(inst)) {
    Some(d) -> Some(d)
    None -> anchor
  }
  let next_mounted =
    mount_child_spec(scope, spec, parent_dom, insert_anchor, None)
  let old_dom = instance.mounted(inst)
  dispose_instance(tree, inst)
  kernel.remove_mounted_dom(tree.host, old_dom, parent_dom)
  next_mounted
}

fn patch_child_spec(
  scope: RenderScope(host_node),
  old_mounted: MountedNode(host_node),
  inst: Instance(host_node),
  spec: ChildSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree

  // Handle deferred LazyChild / ProvidedLazyFeature transitioning to Loaded or Failed
  case instance.is_deferred(inst) {
    True ->
      case view.child_kind(spec) {
        LazyChildKind | ProvidedLazyKind -> {
          let lazy_comp: ErasedLazy =
            ffi.unsafe_coerce(view.child_kind_payload(spec))
          case component.lazy_state(lazy_comp) {
            LazyLoaded(_) | LazyFailed(_) ->
              replace_deferred_child(scope, inst, spec, parent_dom, anchor)
            LazyIdle | LazyLoading(_) -> {
              instance.update_callbacks(
                inst,
                view.child_on_emit(spec),
                view.child_fallback(spec),
                view.child_on_failure(spec),
              )
              old_mounted
            }
          }
        }
        NormalChildKind | ProvidedSyncKind | FeatureChildKind ->
          replace_deferred_child(scope, inst, spec, parent_dom, anchor)
      }

    False ->
      case instance.is_failed(inst) || instance.is_placeholder(inst) {
        // Failed error boundary or placeholder remains failed until remounted
        True -> old_mounted
        False ->
          case view.child_kind(spec) {
            NormalChildKind | ProvidedSyncKind -> {
              let comp: ErasedComponent =
                ffi.unsafe_coerce(view.child_kind_payload(spec))
              patch_resolved_child(
                scope,
                old_mounted,
                inst,
                comp,
                spec,
                parent_dom,
                anchor,
              )
            }
            FeatureChildKind | LazyChildKind | ProvidedLazyKind ->
              case resolve_child_component(tree, spec) {
                None ->
                  replace_deferred_child(scope, inst, spec, parent_dom, anchor)
                Some(comp) ->
                  patch_resolved_child(
                    scope,
                    old_mounted,
                    inst,
                    comp,
                    spec,
                    parent_dom,
                    anchor,
                  )
              }
          }
      }
  }
}

fn patch_resolved_child(
  scope: RenderScope(host_node),
  old_mounted: MountedNode(host_node),
  inst: Instance(host_node),
  comp: ErasedComponent,
  spec: ChildSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  case instance.def_id(inst) == component.component_def_id(comp) {
    False -> replace_deferred_child(scope, inst, spec, parent_dom, anchor)
    True -> {
      let tree = scope.tree
      // Confirmed same definition: refresh parent callbacks without stale closures.
      instance.update_callbacks(
        inst,
        view.child_on_emit(spec),
        view.child_fallback(spec),
        view.child_on_failure(spec),
      )
      let ld = comp_logic_data(comp)
      let comp_erased: Erased = ffi.unsafe_coerce(comp)
      instance.set_comp_def(inst, comp_erased)
      let ns_changed =
        !path_ns.same_namespace(inst_namespace(inst), scope.namespace)
      case ns_changed {
        True -> set_inst_namespace(inst, scope.namespace)
        False -> Nil
      }
      let old_props = instance.props(inst)
      let next_props = view.child_props(spec)
      case props_equal(ld.props_equal, old_props, next_props) {
        Error(err) -> {
          fail_instance(tree, inst, "props_equal", err)
          old_mounted
        }
        Ok(same_props) -> {
          let is_dirty = instance.is_dirty(inst)

          // Update slots (O(1) zero-alloc when `slots == []`)
          instance.set_slots_list(inst, view.child_slots(spec))

          case same_props && !is_dirty && !ns_changed {
            // SKIP re-rendering child completely! Still refresh any SlotOutlets in place!
            True -> {
              case instance.has_slot_outlets(inst) {
                True -> refresh_all_slot_outlets(tree, inst)
                False -> Nil
              }
              old_mounted
            }
            False -> {
              instance.set_props(inst, next_props)
              case is_dirty {
                True -> {
                  instance.set_dirty(inst, False)
                  let _ = ffi.set_delete(tree.dirty, inst)
                  Nil
                }
                False -> Nil
              }
              case same_props {
                True -> Nil
                False -> {
                  sync_shares(tree, inst)
                  case ld.subscriptions {
                    Some(_) -> mark_subs_dirty(tree, inst)
                    None -> Nil
                  }
                  mark_head_dirty_if_needed(tree, inst)
                }
              }
              render_instance_now(tree, inst)
              old_mounted
            }
          }
        }
      }
    }
  }
}

fn resolve_child_component(
  tree: Tree(host_node),
  spec: ChildSpec(Erased),
) -> Option(ErasedComponent) {
  case view.child_kind(spec) {
    NormalChildKind | ProvidedSyncKind ->
      Some(ffi.unsafe_coerce(view.child_kind_payload(spec)))
    FeatureChildKind ->
      case ffi.map_get(tree.features, view.child_kind_feature_id(spec)) {
        Some(raw) -> Some(ffi.unsafe_coerce(raw))
        None -> None
      }
    LazyChildKind | ProvidedLazyKind -> {
      let lc: ErasedLazy = ffi.unsafe_coerce(view.child_kind_payload(spec))
      case component.lazy_state(lc) {
        LazyLoaded(c) -> Some(c)
        LazyIdle | LazyLoading(_) | LazyFailed(_) -> None
      }
    }
  }
}

fn refresh_all_slot_outlets(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  let outlets = instance.slot_outlets_vec(inst)
  refresh_outlets_loop(tree, inst, outlets, 0, ffi.vec_length(outlets))
}

fn refresh_outlets_loop(
  tree: Tree(host_node),
  inst: Instance(host_node),
  outlets: Vec(kernel.SlotOutletState(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let outlet = ffi.vec_get(outlets, idx)
      let vnode = instance.get_slot(inst, outlet.name, view.empty())
      kernel.refresh_slot_outlet(tree, inst, outlet, vnode)
      refresh_outlets_loop(tree, inst, outlets, idx + 1, len)
    }
  }
}

fn mount_headless_spec(
  scope: RenderScope(host_node),
  spec: HeadlessSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
  cursor: Option(HydrationCursor(host_node)),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let parent = scope.tree_parent
  let declarer = scope.dispatch_scope
  let depth = instance.depth(parent) + 1
  let comp: ErasedHeadless = ffi.unsafe_coerce(view.headless_component(spec))
  let key = view.headless_key(spec)
  let name = view.headless_name(spec)
  let inst =
    mount_headless_instance(
      tree,
      Some(parent),
      Some(declarer),
      None,
      scope.path_prefix,
      depth,
      scope.namespace,
      comp,
      key,
      view.headless_props(spec),
      view.headless_on_emit(spec),
      view.headless_render(spec),
      view.headless_fallback(spec),
      view.headless_on_failure(spec),
      parent_dom,
      anchor,
      cursor,
    )
  MountedHeadless(
    key: key,
    comp_name: name,
    def_id: component.headless_def_id(comp),
    instance: inst,
  )
}

fn patch_headless_spec(
  scope: RenderScope(host_node),
  old_mounted: MountedNode(host_node),
  inst: Instance(host_node),
  spec: HeadlessSpec(Erased),
  parent_dom: host_node,
  anchor: Option(host_node),
) -> MountedNode(host_node) {
  let tree = scope.tree
  let comp_raw = view.headless_component(spec)
  let comp: ErasedHeadless = ffi.unsafe_coerce(comp_raw)
  case instance.def_id(inst) == component.headless_def_id(comp) {
    False -> {
      let insert_anchor = case kernel.first_dom(instance.mounted(inst)) {
        Some(d) -> Some(d)
        None -> anchor
      }
      let next_mounted =
        mount_headless_spec(scope, spec, parent_dom, insert_anchor, None)
      let old_dom = instance.mounted(inst)
      dispose_instance(tree, inst)
      kernel.remove_mounted_dom(tree.host, old_dom, parent_dom)
      next_mounted
    }
    True -> {
      let ld = headless_logic_data(comp)
      instance.set_comp_def(inst, comp_raw)
      instance.update_callbacks(
        inst,
        view.headless_on_emit(spec),
        view.headless_fallback(spec),
        view.headless_on_failure(spec),
      )

      case instance.is_failed(inst) {
        True -> old_mounted
        False -> {
          let ns_changed =
            !path_ns.same_namespace(inst_namespace(inst), scope.namespace)
          case ns_changed {
            True -> set_inst_namespace(inst, scope.namespace)
            False -> Nil
          }
          let old_props = instance.props(inst)
          let next_props = view.headless_props(spec)
          case props_equal(ld.props_equal, old_props, next_props) {
            Error(err) -> {
              fail_instance(tree, inst, "props_equal", err)
              old_mounted
            }
            Ok(same_props) -> {
              let is_dirty = instance.is_dirty(inst)
              let render_fn = view.headless_render(spec)
              let same_render = instance.update_headless_render(inst, render_fn)

              case same_props && !is_dirty && !ns_changed {
                True ->
                  case same_render {
                    True -> old_mounted
                    False -> {
                      // Reuse cached `parts` without re-running `comp.parts`, but re-run consumer `render`
                      // so captured parent closure data (e.g. row label edits) updates cleanly!
                      case instance.has_last_parts(inst) {
                        True ->
                          render_headless_with_parts(
                            tree,
                            inst,
                            instance.last_parts_unchecked(inst),
                            render_fn,
                          )
                        False -> render_instance_now(tree, inst)
                      }
                      old_mounted
                    }
                  }
                False -> {
                  instance.set_props(inst, next_props)
                  case is_dirty {
                    True -> {
                      instance.set_dirty(inst, False)
                      let _ = ffi.set_delete(tree.dirty, inst)
                      Nil
                    }
                    False -> Nil
                  }
                  case same_props {
                    True -> Nil
                    False -> {
                      sync_shares(tree, inst)
                      case ld.subscriptions {
                        Some(_) -> mark_subs_dirty(tree, inst)
                        None -> Nil
                      }
                      mark_head_dirty_if_needed(tree, inst)
                    }
                  }
                  render_instance_now(tree, inst)
                  old_mounted
                }
              }
            }
          }
        }
      }
    }
  }
}

fn props_equal(
  custom: Option(fn(Erased, Erased) -> Bool),
  old_props: Erased,
  new_props: Erased,
) -> Result(Bool, String) {
  case ffi.identical_erased(old_props, new_props) {
    True -> eq_true
    False ->
      case custom {
        Some(eq) -> ffi.try_call2(eq, old_props, new_props)
        None ->
          case old_props == new_props {
            True -> eq_true
            False -> eq_false
          }
      }
  }
}

// --- Instance Re-Rendering ---

fn render_instance_now(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case
    instance.is_disposed_or_failed(inst)
    || instance.is_deferred(inst)
    || instance.is_placeholder(inst)
  {
    True -> Nil
    False -> {
      instance.set_rendering(inst, True)
      let model = instance.model(inst)
      let props = instance.props(inst)
      case instance.is_headless(inst) {
        False -> {
          let outcome =
            ffi.try_finally(
              fn() {
                let comp: ErasedComponent =
                  ffi.unsafe_coerce(instance.comp_def(inst))
                let ld = comp_logic_data(comp)
                let obs_res = case ld.observers {
                  [] -> Ok([])
                  fns ->
                    case renderer.mount_is_server(tree.opts) {
                      True -> Ok([])
                      False -> evaluate_observers(fns, model, props)
                    }
                }
                case obs_res {
                  Error(err) -> Error(#("observer", err))
                  Ok(captured_obs) -> {
                    let vctx = make_view_context(inst)
                    case
                      ffi.try_call3(
                        component.component_view_fn(comp),
                        vctx,
                        model,
                        props,
                      )
                    {
                      Error(err) -> Error(#("view", err))
                      Ok(vnode) -> {
                        let inst_ns = inst_namespace(inst)
                        let scope =
                          RenderScope(
                            tree: tree,
                            dispatch_scope: inst,
                            tree_parent: inst,
                            path_prefix: None,
                            namespace: inst_ns,
                          )
                        let parent_dom = instance.parent_dom(inst)
                        let old_mounted = instance.mounted(inst)
                        let anchor = case old_mounted, view.node_kind(vnode) {
                          MountedElement(tag: ot, namespace: ons, ..),
                            ElementKind
                          -> {
                            let nt = view.element_tag(vnode)
                            case
                              ot == nt
                              && path_ns.same_namespace(
                                ons,
                                path_ns.resolve_element_namespace(inst_ns, nt),
                              )
                            {
                              True -> None
                              False ->
                                kernel.resolve_anchor_after_instance(tree, inst)
                            }
                          }
                          _, _ ->
                            kernel.resolve_anchor_after_instance(tree, inst)
                        }
                        let next_mounted =
                          kernel.patch_node(
                            scope,
                            old_mounted,
                            vnode,
                            parent_dom,
                            anchor,
                          )
                        case instance.is_failed(inst) {
                          True -> Ok(None)
                          False -> {
                            instance.set_mounted(inst, next_mounted)
                            kernel.bind_instance_wrapper_anchor(
                              tree,
                              inst,
                              next_mounted,
                            )
                            Ok(Some(captured_obs))
                          }
                        }
                      }
                    }
                  }
                }
              },
              fn() { instance.set_rendering(inst, False) },
            )
          case outcome {
            Error(#(phase, err)) -> fail_instance(tree, inst, phase, err)
            Ok(None) -> Nil
            Ok(Some(captured_obs)) -> {
              case captured_obs {
                [] -> Nil
                _ -> queue_pending_observers(tree, inst, captured_obs)
              }
              case instance.has_kept_children(inst) {
                True -> sweep_owner_kept_evictions(tree, inst)
                False -> Nil
              }
              log_inst_event(tree, inst, LogDrawn, instance.name(inst))
            }
          }
        }
        True -> {
          let parts_res =
            ffi.try_finally(
              fn() {
                let comp: ErasedHeadless =
                  ffi.unsafe_coerce(instance.comp_def(inst))
                let ld = headless_logic_data(comp)
                let obs_res = case ld.observers {
                  [] -> Ok([])
                  fns ->
                    case renderer.mount_is_server(tree.opts) {
                      True -> Ok([])
                      False -> evaluate_observers(fns, model, props)
                    }
                }
                case obs_res {
                  Error(err) -> Error(#("observer", err))
                  Ok(captured_obs) -> {
                    let pctx = make_part_context(inst)
                    case
                      ffi.try_call3(
                        component.headless_parts_fn(comp),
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
            Error(#(phase, err)) -> fail_instance(tree, inst, phase, err)
            Ok(#(captured_obs, parts)) -> {
              instance.set_last_parts(inst, parts)
              case instance.headless_render(inst) {
                None -> Nil
                Some(render_fn) ->
                  render_headless_with_parts(tree, inst, parts, render_fn)
              }
              case instance.is_disposed_or_failed(inst) {
                True -> Nil
                False ->
                  case captured_obs {
                    [] -> Nil
                    _ -> queue_pending_observers(tree, inst, captured_obs)
                  }
              }
            }
          }
        }
      }
    }
  }
}

fn render_headless_with_parts(
  tree: Tree(host_node),
  inst: Instance(host_node),
  parts: Erased,
  render_fn: fn(Erased) -> Node(Erased),
) -> Nil {
  instance.set_rendering(inst, True)
  let outcome =
    ffi.try_finally(
      fn() {
        case ffi.try_call1(render_fn, parts) {
          Error(err) -> Error(err)
          Ok(vnode) -> {
            let consumer_scope = option.unwrap(instance.declarer(inst), inst)
            let inst_ns = inst_namespace(inst)
            let scope =
              RenderScope(
                tree: tree,
                dispatch_scope: consumer_scope,
                tree_parent: inst,
                path_prefix: None,
                namespace: inst_ns,
              )
            let parent_dom = instance.parent_dom(inst)
            let old_mounted = instance.mounted(inst)
            let anchor = case old_mounted, view.node_kind(vnode) {
              MountedElement(tag: ot, namespace: ons, ..), ElementKind -> {
                let nt = view.element_tag(vnode)
                case
                  ot == nt
                  && path_ns.same_namespace(
                    ons,
                    path_ns.resolve_element_namespace(inst_ns, nt),
                  )
                {
                  True -> None
                  False -> kernel.resolve_anchor_after_instance(tree, inst)
                }
              }
              _, _ -> kernel.resolve_anchor_after_instance(tree, inst)
            }
            let next_mounted =
              kernel.patch_node(scope, old_mounted, vnode, parent_dom, anchor)
            case instance.is_failed(inst) {
              True -> Ok(False)
              False -> {
                instance.set_mounted(inst, next_mounted)
                kernel.bind_instance_wrapper_anchor(tree, inst, next_mounted)
                Ok(True)
              }
            }
          }
        }
      },
      fn() { instance.set_rendering(inst, False) },
    )
  case outcome {
    Error(err) -> fail_instance(tree, inst, "headless_render", err)
    Ok(False) -> Nil
    Ok(True) -> {
      case instance.has_kept_children(inst) {
        True -> sweep_owner_kept_evictions(tree, inst)
        False -> Nil
      }
      log_inst_event(tree, inst, LogDrawn, instance.name(inst))
    }
  }
}

// --- Instance Disposal & KeepAlive Helpers ---

fn dispose_instance(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case instance.is_disposed(inst) {
    True -> Nil
    False -> {
      let was_dirty = instance.is_dirty(inst)
      instance.set_disposed(inst, True)
      instance.set_dirty(inst, False)
      case instance.is_deferred(inst) {
        True -> resolve_deferred_path(tree, instance.path(inst))
        False -> Nil
      }
      case instance.is_lazy_subscribed(inst) {
        True -> {
          instance.set_lazy_subscribed(inst, False)
          case instance.lazy_unsub(inst) {
            Some(unsub) -> {
              instance.set_lazy_unsub(inst, None)
              unsub()
            }
            None -> Nil
          }
        }
        False -> Nil
      }
      case was_dirty {
        True -> {
          let _ = ffi.set_delete(tree.dirty, inst)
          Nil
        }
        False -> Nil
      }
      case ffi.set_size(tree.subs_dirty) > 0 {
        True -> {
          let _ = ffi.set_delete(tree.subs_dirty, inst)
          Nil
        }
        False -> Nil
      }
      case ffi.set_size(tree.observers_dirty) > 0 {
        True -> {
          let _ = ffi.set_delete(tree.observers_dirty, inst)
          Nil
        }
        False -> Nil
      }
      case ffi.set_size(tree.parked_dirty) > 0 {
        True -> {
          let _ = ffi.set_delete(tree.parked_dirty, inst)
          Nil
        }
        False -> Nil
      }
      case instance.is_in_id_map(inst) {
        True -> {
          let _ = ffi.map_delete(tree.instances_by_id, instance.id(inst))
          Nil
        }
        False -> Nil
      }
      case instance.parent(inst) {
        Some(p) -> instance.delete_child(p, inst)
        None -> Nil
      }
      case
        instance.has_head(inst)
        && !instance.is_parked(inst)
        && !instance.is_deferred(inst)
      {
        True -> {
          ffi.set_ref(tree.has_head_count, ffi.get_ref(tree.has_head_count) - 1)
          ffi.set_ref(tree.head_dirty, True)
          instance.adjust_head_subtree(inst, -1)
        }
        False -> Nil
      }

      // Stop subscriptions, observers & cancel in-flight/queued commands (skip when lazy maps unallocated!)
      case instance.has_active_subs(inst) {
        True -> stop_all_subscriptions(tree, inst)
        False -> Nil
      }
      case
        instance.has_active_observers(inst)
        || option.is_some(instance.pending_observers(inst))
      {
        True -> stop_all_observers(inst)
        False -> Nil
      }
      case instance.has_running_cmds(inst) {
        True -> {
          let _ = ffi.set_delete(tree.cmd_instances, inst)
          cancel_all_commands(tree, inst)
        }
        False -> Nil
      }

      // Unsubscribe from shared state owners
      case instance.has_read_bindings(inst) {
        True -> unbind_reads(inst)
        False -> Nil
      }
      instance.clear_shared_channels(inst)

      // Dispose all parked KeepAlive entries owned by this instance
      case instance.has_kept_children(inst) {
        True -> {
          let kept_vec = instance.kept_children_vec(inst)
          release_kept_vec(tree, kept_vec, 0, ffi.vec_length(kept_vec))
          instance.clear_kept_children(inst)
        }
        False -> Nil
      }

      // Release mounted subtree (disposing = True ensures KeepAlives inside also dispose!)
      let _ = kernel.release_node(tree, instance.mounted(inst), True)

      // Dispose any remaining child instances (safety net)
      case instance.has_children(inst) {
        True -> {
          let children_vec = instance.children_vec(inst)
          dispose_children_vec(
            tree,
            children_vec,
            0,
            ffi.vec_length(children_vec),
          )
          instance.clear_children(inst)
        }
        False -> Nil
      }
      instance.clear_slot_outlets(inst)
      instance.clear_refs(inst)

      log_inst_event(tree, inst, LogUnmounted, instance.name(inst))
    }
  }
}

fn release_kept_vec(
  tree: Tree(host_node),
  vec: Vec(KeptEntry(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let _ = kernel.release_node(tree, ffi.vec_get(vec, idx).mounted, True)
      release_kept_vec(tree, vec, idx + 1, len)
    }
  }
}

fn dispose_children_vec(
  tree: Tree(host_node),
  vec: Vec(Instance(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      dispose_instance(tree, ffi.vec_get(vec, idx))
      dispose_children_vec(tree, vec, idx + 1, len)
    }
  }
}

fn sweep_owner_kept_evictions(
  tree: Tree(host_node),
  owner: Instance(host_node),
) -> Nil {
  ffi.call_ka_sweep(kernel.make_ka_env(tree), owner)
}

// --- Error Boundaries ---

fn fail_instance(
  tree: Tree(host_node),
  inst: Instance(host_node),
  phase: String,
  err: String,
) -> Nil {
  fail_instance_at(tree, inst, phase, err, None)
}

fn fail_instance_at(
  tree: Tree(host_node),
  inst: Instance(host_node),
  phase: String,
  err: String,
  cursor: Option(HydrationCursor(host_node)),
) -> Nil {
  case instance.is_disposed_or_failed(inst) {
    True -> Nil
    False -> {
      let path = instance.path(inst)
      instance.fail(inst, err)
      instance.set_dirty(inst, False)
      let _ = ffi.set_delete(tree.dirty, inst)
      let _ = ffi.set_delete(tree.subs_dirty, inst)
      let _ = ffi.set_delete(tree.observers_dirty, inst)
      report_error(tree, path, phase, err)
      log_event(tree, path, LogFailed, phase <> ": " <> err)

      case instance.has_head(inst) && !instance.is_parked(inst) {
        True -> ffi.set_ref(tree.head_dirty, True)
        False -> Nil
      }

      // Close failed subtree cleanly
      case instance.has_active_subs(inst) {
        True -> stop_all_subscriptions(tree, inst)
        False -> Nil
      }
      case
        instance.has_active_observers(inst)
        || option.is_some(instance.pending_observers(inst))
      {
        True -> stop_all_observers(inst)
        False -> Nil
      }
      case instance.has_running_cmds(inst) {
        True -> {
          let _ = ffi.set_delete(tree.cmd_instances, inst)
          cancel_all_commands(tree, inst)
        }
        False -> Nil
      }
      case instance.has_read_bindings(inst) {
        True -> unbind_reads(inst)
        False -> Nil
      }
      instance.clear_shared_channels(inst)
      case instance.has_kept_children(inst) {
        True -> {
          let kept_vec = instance.kept_children_vec(inst)
          release_kept_vec(tree, kept_vec, 0, ffi.vec_length(kept_vec))
          instance.clear_kept_children(inst)
        }
        False -> Nil
      }

      // Determine fallback node & scope (parent fallback -> component on_error -> root_fallback -> Empty)
      let #(fallback_vnode, fb_dispatch) = resolve_fallback(tree, inst, err)
      let fb_scope =
        RenderScope(
          tree: tree,
          dispatch_scope: fb_dispatch,
          tree_parent: option.unwrap(instance.parent(inst), inst),
          path_prefix: Some(path),
          namespace: inst_namespace(inst),
        )

      let parent_dom = instance.parent_dom(inst)
      let old_mounted = instance.mounted(inst)
      let anchor = case kernel.first_dom(old_mounted) {
        Some(d) -> Some(d)
        None ->
          case cursor {
            Some(_) -> kernel.resolve_anchor_after_instance(tree, inst)
            None ->
              case instance.mount_cursor(inst) {
                Some(mc) ->
                  case kernel.cursor_current_opt(mc) {
                    Some(next_dom) -> Some(next_dom)
                    None -> kernel.resolve_anchor_after_instance(tree, inst)
                  }
                None -> kernel.resolve_anchor_after_instance(tree, inst)
              }
          }
      }
      let next_mounted =
        mount_or_hydrate(
          tree,
          fb_scope,
          fallback_vnode,
          parent_dom,
          anchor,
          cursor,
        )
      kernel.unmount_and_remove(tree, old_mounted, parent_dom, True)
      instance.set_mounted(inst, next_mounted)
      kernel.bind_instance_wrapper_anchor(tree, inst, next_mounted)

      // Fire parent `on_failure` callback into the same flush cycle
      case instance.on_failure(inst), instance.declarer(inst) {
        Some(on_fail), Some(parent) ->
          case instance.is_disposed(parent) {
            True -> Nil
            False ->
              case ffi.try_call1(on_fail, err) {
                Ok(Some(parent_msg)) -> send_erased(tree, parent, parent_msg)
                Ok(None) -> Nil
                Error(cb_err) ->
                  fail_instance(tree, parent, "on_failure", cb_err)
              }
          }
        _, _ -> Nil
      }
    }
  }
}

fn resolve_fallback(
  tree: Tree(host_node),
  inst: Instance(host_node),
  err: String,
) -> #(Node(Erased), Instance(host_node)) {
  let parent_scope = option.unwrap(instance.declarer(inst), inst)
  case instance.fallback(inst) {
    Some(fb) ->
      case ffi.try_call1(fb, err) {
        Ok(node) -> #(node, parent_scope)
        Error(_) -> #(view.empty(), parent_scope)
      }
    None ->
      case
        !instance.is_headless(inst)
        && !instance.is_deferred(inst)
        && !instance.is_placeholder(inst)
      {
        True -> {
          let comp: ErasedComponent = ffi.unsafe_coerce(instance.comp_def(inst))
          case component.component_on_error(comp) {
            Some(on_err) ->
              case ffi.try_call1(on_err, err) {
                Ok(node) -> #(node, inst)
                Error(_) -> #(view.empty(), inst)
              }
            None -> resolve_root_fallback(tree, inst, err)
          }
        }
        False -> resolve_root_fallback(tree, inst, err)
      }
  }
}

fn resolve_root_fallback(
  tree: Tree(host_node),
  inst: Instance(host_node),
  err: String,
) -> #(Node(Erased), Instance(host_node)) {
  case instance.parent(inst), renderer.mount_root_fallback(tree.opts) {
    None, Some(rfb) ->
      case ffi.try_call1(rfb, err) {
        Ok(node) -> #(node, inst)
        Error(_) -> #(view.empty(), inst)
      }
    _, _ -> #(view.empty(), inst)
  }
}

fn report_error(
  tree: Tree(host_node),
  path: String,
  phase: String,
  err: String,
) -> Nil {
  case renderer.mount_on_error(tree.opts) {
    Some(cb) -> cb(path, phase, err)
    None -> Nil
  }
}

// --- Shared State (delegated to tree-shakeable `share_engine`) ---

fn unpack_share_spec(raw: Erased) -> ShareSpecData {
  let spec: ShareSpec(Erased, Erased, Erased) = ffi.unsafe_coerce(raw)
  ShareSpecData(
    key_id: component.share_spec_key_id(spec),
    compute: component.share_spec_compute(spec),
    receive: component.share_spec_receive(spec),
    value_equal: component.share_spec_value_equal(spec),
  )
}

fn unpack_read_spec(raw: Erased) -> ReadSpecData {
  let spec: ReadSpec(Erased) = ffi.unsafe_coerce(raw)
  ReadSpecData(
    key_id: component.read_spec_key_id(spec),
    optional: component.read_spec_optional(spec),
    on_change: component.read_spec_on_change(spec),
  )
}

fn make_share_env(tree: Tree(host_node)) -> ShareEnv(host_node) {
  ShareEnv(
    mark_dirty: fn(inst) { mark_dirty(tree, inst) },
    push_on_change: fn(reader, on_ch, val) {
      ffi.vec_push(
        tree.pending_on_change,
        PendingOnChange(reader: reader, on_change: on_ch, value: val),
      )
    },
    send_erased: fn(inst, msg) { send_erased(tree, inst, msg) },
    fail_instance: fn(inst, phase, err) {
      fail_instance(tree, inst, phase, err)
    },
    report_error: fn(path, phase, err) { report_error(tree, path, phase, err) },
    log_shared_updated: fn(inst, key_id) {
      log_inst_event(tree, inst, LogSharedUpdated, key_id)
    },
  )
}

fn init_shares(
  inst: Instance(host_node),
  shares: List(ShareSpec(Erased, Erased, Erased)),
  model: Erased,
  props: Erased,
) -> Result(Nil, String) {
  ffi.call_share_init(
    inst,
    ffi.unsafe_coerce(shares),
    unpack_share_spec,
    model,
    props,
  )
}

fn bind_reads(
  inst: Instance(host_node),
  reads: List(ReadSpec(Erased)),
) -> Result(Nil, String) {
  ffi.call_share_bind(inst, ffi.unsafe_coerce(reads), unpack_read_spec)
}

fn unbind_reads(inst: Instance(host_node)) -> Nil {
  ffi.call_share_unbind(inst)
}

fn sync_shares(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case instance.has_shared_channels(inst) {
    False -> Nil
    True -> ffi.call_share_sync(make_share_env(tree), inst)
  }
}

fn deliver_owner_send(
  tree: Tree(host_node),
  inst: Instance(host_node),
  send: OwnerSend,
) -> Nil {
  ffi.call_share_send(
    make_share_env(tree),
    inst,
    step.owner_send_key_id(send),
    step.owner_send_message(send),
  )
}

// --- Zero-Closure Live ViewContext & PartContext Builders (No `inst.extra` Caching) ---

fn make_view_context(inst: Instance(host_node)) -> view.ViewContext(Erased) {
  view.make_live_context(ffi.instance_context(inst))
}

fn make_part_context(
  inst: Instance(host_node),
) -> component.PartContext(Erased) {
  component.make_live_part_context(ffi.instance_context(inst))
}

// --- Scheduler: enter/leave, send, render_above, Microtask Flush (`hops === 0`) ---

fn enter(tree: Tree(host_node)) -> Nil {
  ffi.set_ref(tree.entered, ffi.get_ref(tree.entered) + 1)
}

fn leave(tree: Tree(host_node)) -> Nil {
  let cur = ffi.get_ref(tree.entered)
  let next = case cur > 0 {
    True -> cur - 1
    False -> 0
  }
  ffi.set_ref(tree.entered, next)
  case next == 0 {
    True -> drain_starts(tree, 0)
    False -> Nil
  }
}

fn drain_starts(tree: Tree(host_node), rounds: Int) -> Nil {
  case
    ffi.vec_length(tree.starts) == 0
    || ffi.get_ref(tree.disposed)
    || renderer.mount_is_server(tree.opts)
  {
    True -> Nil
    False ->
      case rounds >= max_start_rounds {
        True -> {
          ffi.vec_clear(tree.starts)
          report_error(
            tree,
            "",
            "command_starts",
            "Exceeded maximum inline command start rounds (100)",
          )
        }
        False -> {
          let batch = ffi.vec_copy(tree.starts)
          ffi.vec_clear(tree.starts)
          ffi.set_ref(tree.entered, ffi.get_ref(tree.entered) + 1)
          ffi.try_finally(
            fn() { run_thunks_vec(batch, 0, ffi.vec_length(batch)) },
            fn() {
              let cur = ffi.get_ref(tree.entered)
              let next = case cur > 0 {
                True -> cur - 1
                False -> 0
              }
              ffi.set_ref(tree.entered, next)
            },
          )
          drain_starts(tree, rounds + 1)
        }
      }
  }
}

fn mark_dirty(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case instance.is_disposed_or_failed(inst) || ffi.get_ref(tree.disposed) {
    True -> Nil
    False ->
      case instance.is_dirty(inst) {
        True -> Nil
        False -> {
          instance.set_dirty(inst, True)
          ffi.set_add(tree.dirty, inst)
        }
      }
  }
}

fn mark_subs_dirty(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case
    renderer.mount_is_server(tree.opts)
    || instance.is_disposed(inst)
    || instance.is_placeholder(inst)
  {
    True -> Nil
    False ->
      case option.is_some(inst_logic_data(inst).subscriptions) {
        True -> ffi.set_add(tree.subs_dirty, inst)
        False -> Nil
      }
  }
}

fn mark_head_dirty_if_needed(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case instance.has_head(inst) && !instance.is_parked(inst) {
    True -> ffi.set_ref(tree.head_dirty, True)
    False -> Nil
  }
}

fn schedule_flush(tree: Tree(host_node)) -> Nil {
  case
    ffi.get_ref(tree.scheduled)
    || ffi.get_ref(tree.flushing)
    || ffi.get_ref(tree.disposed)
  {
    True -> Nil
    False -> {
      ffi.set_ref(tree.scheduled, True)
      let sched = case tree.host.schedule {
        Some(custom) -> custom
        None -> ffi.schedule_microtask
      }
      sched(fn() { flush(tree) })
    }
  }
}

fn dispatch_by_id(tree: Tree(host_node), inst_id: Int, msg: Erased) -> Nil {
  case ffi.map_get(tree.instances_by_id, inst_id) {
    Some(inst) -> send_erased(tree, inst, msg)
    None -> Nil
  }
}

/// Before running `update` on `inst`, synchronously render any dirty ancestors top-down
/// so `inst`'s `props` are always fresh (and dead instances are skipped).
fn render_above(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case ffi.set_size(tree.dirty) == 0 {
    True -> Nil
    False -> {
      let dirty_ancestors = collect_dirty_ancestors(instance.parent(inst), [])
      render_ancestors_top_down(tree, dirty_ancestors)
    }
  }
}

fn collect_dirty_ancestors(
  cursor: Option(Instance(host_node)),
  acc: List(Instance(host_node)),
) -> List(Instance(host_node)) {
  case cursor {
    None -> acc
    Some(anc) -> {
      let next_acc = case
        instance.is_dirty(anc)
        && !instance.is_disposed_or_failed(anc)
        && !instance.is_rendering(anc)
      {
        True -> [anc, ..acc]
        False -> acc
      }
      collect_dirty_ancestors(instance.parent(anc), next_acc)
    }
  }
}

fn render_ancestors_top_down(
  tree: Tree(host_node),
  ancestors: List(Instance(host_node)),
) -> Nil {
  case ancestors {
    [] -> Nil
    [anc, ..rest] -> {
      case
        instance.is_dirty(anc)
        && !instance.is_disposed_or_failed(anc)
        && !instance.is_rendering(anc)
      {
        True -> {
          instance.set_dirty(anc, False)
          let _ = ffi.set_delete(tree.dirty, anc)
          render_instance_now(tree, anc)
        }
        False -> Nil
      }
      render_ancestors_top_down(tree, rest)
    }
  }
}

fn send_erased(
  tree: Tree(host_node),
  inst: Instance(host_node),
  msg: Erased,
) -> Nil {
  case
    ffi.get_ref(tree.disposed)
    || instance.is_disposed_or_failed(inst)
    || instance.is_deferred(inst)
    || instance.is_placeholder(inst)
  {
    True -> Nil
    False -> {
      enter(tree)
      ffi.try_finally(
        fn() {
          render_above(tree, inst)
          case instance.is_disposed_or_failed(inst) {
            True -> Nil
            False -> {
              log_inst_event(tree, inst, LogMessage, instance.name(inst))
              let old_model = instance.model(inst)
              let props = instance.props(inst)
              let uctx: component.UpdateContext(Erased) =
                component.make_live_update_context(
                  props,
                  ffi.instance_context(inst),
                )
              let ld = inst_logic_data(inst)
              case ffi.try_call3(ld.update, uctx, old_model, msg) {
                Error(err) -> fail_instance(tree, inst, "update", err)
                Ok(next_step) -> {
                  let model_changed =
                    !ffi.identical_erased(old_model, next_step.model)
                  case model_changed {
                    True -> {
                      instance.set_model(inst, next_step.model)
                      mark_dirty(tree, inst)
                      sync_shares(tree, inst)
                      mark_subs_dirty(tree, inst)
                      mark_head_dirty_if_needed(tree, inst)
                      case instance.is_parked(inst) {
                        True -> ffi.set_add(tree.parked_dirty, inst)
                        False -> Nil
                      }
                    }
                    False -> Nil
                  }
                  apply_step(tree, inst, next_step)
                  case has_pending_flush_work(tree) {
                    True -> schedule_flush(tree)
                    False -> Nil
                  }
                }
              }
            }
          }
        },
        fn() { leave(tree) },
      )
    }
  }
}

fn apply_step(
  tree: Tree(host_node),
  inst: Instance(host_node),
  st: Step(Erased, Erased, Erased),
) -> Nil {
  // Fast zero-work exit for `step.stay(model)` (99% of init & update steps!)
  case st.emitted_events, st.owner_sends, st.list_actions, st.commands {
    [], [], [], [] -> Nil
    emitted, owner_sends, list_actions, commands -> {
      // 1. Emitted events -> synchronous dispatch to declaring parent's `on_emit`
      case emitted {
        [] -> Nil
        _ ->
          list.each(emitted, fn(ev) {
            log_inst_event(tree, inst, LogEmitted, instance.name(inst))
            case instance.declarer(inst) {
              None ->
                case tree.log_enabled {
                  True -> ffi.vec_push(tree.emitted_root, ev)
                  False -> Nil
                }
              Some(parent) ->
                case instance.on_emit(inst) {
                  None -> Nil
                  Some(on_emit_fn) ->
                    case instance.is_disposed(parent) {
                      True -> Nil
                      False ->
                        case ffi.try_call1(on_emit_fn, ev) {
                          Ok(Some(parent_msg)) ->
                            send_erased(tree, parent, parent_msg)
                          Ok(None) -> Nil
                          Error(err) ->
                            fail_instance(tree, parent, "on_emit", err)
                        }
                    }
                }
            }
          })
      }

      // 2. Owner sends (`step.send`) -> synchronous dispatch to nearest enclosing shared owner
      case owner_sends {
        [] -> Nil
        _ ->
          list.each(owner_sends, fn(os) { deliver_owner_send(tree, inst, os) })
      }

      // 3. List actions (infinite query LoadMore / ResetQuery)
      case list_actions, renderer.mount_on_list_action(tree.opts) {
        [], _ | _, None -> Nil
        actions, Some(cb) -> list.each(actions, cb)
      }

      // 4. Commands (`Normal` -> starts, `OnWork` -> work, `OnCommit` -> committed)
      case commands {
        [] -> Nil
        cmds ->
          list.each(cmds, fn(cmd) {
            list.each(command.flatten(cmd), fn(leaf) {
              enqueue_command(tree, inst, leaf)
            })
          })
      }
    }
  }
}

fn has_pending_flush_work(tree: Tree(host_node)) -> Bool {
  ffi.set_size(tree.dirty) > 0
  || ffi.set_size(tree.subs_dirty) > 0
  || ffi.set_size(tree.observers_dirty) > 0
  || ffi.set_size(tree.parked_dirty) > 0
  || ffi.vec_length(tree.pending_on_change) > 0
  || ffi.vec_length(tree.work) > 0
  || ffi.vec_length(tree.committed) > 0
  || ffi.vec_length(tree.before_commit_mounts) > 0
  || ffi.vec_length(tree.after_commit_mounts) > 0
  || ffi.get_ref(tree.head_dirty)
}

fn flush(tree: Tree(host_node)) -> Nil {
  case ffi.get_ref(tree.disposed) || ffi.get_ref(tree.flushing) {
    True -> Nil
    False -> {
      ffi.set_ref(tree.scheduled, False)
      case has_pending_flush_work(tree) {
        False -> Nil
        True -> {
          ffi.set_ref(tree.flushing, True)
          ffi.try_finally(
            fn() {
              ffi.set_ref(tree.shared_rounds, 0)
              flush_convergence_loop(tree, 0)
              sync_head(tree)
              tree.host.commit()
            },
            fn() { ffi.set_ref(tree.flushing, False) },
          )
          drain_post_commit(tree)
        }
      }
    }
  }
}

fn flush_convergence_loop(tree: Tree(host_node), loop_count: Int) -> Nil {
  case ffi.get_ref(tree.disposed) || loop_count >= max_flush_loops {
    True -> Nil
    False -> {
      // 1. Evaluate KeepAlive `KeepWhen` eviction predicates for parked instances that updated
      drain_parked_evictions(tree)

      // 2. Drain `shares` `on_change` rounds (guarded by 100-round cycle cap)
      drain_pending_on_change(tree)

      // 3. Drain `OnWork` commands
      case ffi.vec_length(tree.work) > 0 {
        True -> {
          let batch = ffi.vec_copy(tree.work)
          ffi.vec_clear(tree.work)
          enter(tree)
          ffi.try_finally(
            fn() { run_thunks_vec(batch, 0, ffi.vec_length(batch)) },
            fn() { leave(tree) },
          )
        }
        False -> Nil
      }

      // 4. Drain dirty instances sorted shallowest-depth first (`depth` ascending!)
      case ffi.set_size(tree.dirty) > 0 {
        True -> {
          let batch = ffi.set_to_vec(tree.dirty)
          ffi.set_clear(tree.dirty)
          let len = ffi.vec_length(batch)
          case len > 1 {
            True ->
              ffi.vec_sort_by(batch, fn(a, b) {
                instance.depth(a) - instance.depth(b)
              })
            False -> Nil
          }
          render_dirty_batch(tree, batch, 0, len)
        }
        False -> Nil
      }

      // 5. Reconcile subscriptions (strict teardown-before-start)
      case ffi.set_size(tree.subs_dirty) > 0 {
        True -> {
          let batch = ffi.set_to_vec(tree.subs_dirty)
          ffi.set_clear(tree.subs_dirty)
          reconcile_subs_batch(tree, batch, 0, ffi.vec_length(batch))
        }
        False -> Nil
      }

      // 6. Run `before_commit` element mounts (folding synchronous updates into same frame!)
      case ffi.vec_length(tree.before_commit_mounts) > 0 {
        True -> {
          let batch = ffi.vec_copy(tree.before_commit_mounts)
          ffi.vec_clear(tree.before_commit_mounts)
          enter(tree)
          ffi.try_finally(
            fn() { run_thunks_vec(batch, 0, ffi.vec_length(batch)) },
            fn() { leave(tree) },
          )
        }
        False -> Nil
      }

      // Continue converging if more pre-commit work was produced
      let more =
        ffi.set_size(tree.dirty) > 0
        || ffi.set_size(tree.subs_dirty) > 0
        || ffi.set_size(tree.parked_dirty) > 0
        || ffi.vec_length(tree.pending_on_change) > 0
        || ffi.vec_length(tree.work) > 0
        || ffi.vec_length(tree.before_commit_mounts) > 0
      case more {
        True -> flush_convergence_loop(tree, loop_count + 1)
        False -> Nil
      }
    }
  }
}

fn drain_parked_evictions(tree: Tree(host_node)) -> Nil {
  case ffi.set_size(tree.parked_dirty) == 0 {
    True -> Nil
    False -> {
      let batch = ffi.set_to_vec(tree.parked_dirty)
      ffi.set_clear(tree.parked_dirty)
      ffi.call_ka_evict(kernel.make_ka_env(tree), batch)
    }
  }
}

fn drain_pending_on_change(tree: Tree(host_node)) -> Nil {
  case ffi.vec_length(tree.pending_on_change) == 0 {
    True -> Nil
    False -> {
      let rounds = ffi.get_ref(tree.shared_rounds)
      case rounds >= max_shared_rounds {
        True -> {
          ffi.vec_clear(tree.pending_on_change)
          report_error(
            tree,
            "",
            "shared",
            "Shared state on_change cycle limit (100) exceeded",
          )
        }
        False -> {
          ffi.set_ref(tree.shared_rounds, rounds + 1)
          let batch = ffi.vec_copy(tree.pending_on_change)
          ffi.vec_clear(tree.pending_on_change)
          enter(tree)
          ffi.try_finally(
            fn() { run_on_change_batch(tree, batch, 0, ffi.vec_length(batch)) },
            fn() { leave(tree) },
          )
          drain_pending_on_change(tree)
        }
      }
    }
  }
}

fn run_on_change_batch(
  tree: Tree(host_node),
  batch: Vec(PendingOnChange(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let item = ffi.vec_get(batch, idx)
      case instance.is_disposed_or_failed(item.reader) {
        True -> Nil
        False ->
          case ffi.try_call1(item.on_change, item.value) {
            Ok(Some(msg)) -> send_erased(tree, item.reader, msg)
            Ok(None) -> Nil
            Error(err) ->
              fail_instance(tree, item.reader, "read_on_change", err)
          }
      }
      run_on_change_batch(tree, batch, idx + 1, len)
    }
  }
}

fn render_dirty_batch(
  tree: Tree(host_node),
  batch: Vec(Instance(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(batch, idx)
      case instance.is_dirty(inst) && !instance.is_disposed_or_failed(inst) {
        True -> {
          instance.set_dirty(inst, False)
          render_instance_now(tree, inst)
        }
        False -> Nil
      }
      render_dirty_batch(tree, batch, idx + 1, len)
    }
  }
}

fn reconcile_subs_batch(
  tree: Tree(host_node),
  batch: Vec(Instance(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(batch, idx)
      case instance.is_disposed_or_failed(inst) {
        True -> Nil
        False -> reconcile_subscriptions(tree, inst)
      }
      reconcile_subs_batch(tree, batch, idx + 1, len)
    }
  }
}

fn drain_post_commit(tree: Tree(host_node)) -> Nil {
  let has_observers = ffi.set_size(tree.observers_dirty) > 0
  let has_after = ffi.vec_length(tree.after_commit_mounts) > 0
  let has_committed = ffi.vec_length(tree.committed) > 0
  case has_observers || has_after || has_committed {
    False -> Nil
    True -> {
      let observers = case has_observers {
        True -> {
          let copy = ffi.set_to_vec(tree.observers_dirty)
          ffi.set_clear(tree.observers_dirty)
          Some(copy)
        }
        False -> None
      }
      let after = case has_after {
        True -> {
          let copy = ffi.vec_copy(tree.after_commit_mounts)
          ffi.vec_clear(tree.after_commit_mounts)
          Some(copy)
        }
        False -> None
      }
      let committed = case has_committed {
        True -> {
          let copy = ffi.vec_copy(tree.committed)
          ffi.vec_clear(tree.committed)
          Some(copy)
        }
        False -> None
      }
      enter(tree)
      ffi.try_finally(
        fn() {
          case observers {
            Some(obs_vec) ->
              reconcile_observers_batch(
                tree,
                obs_vec,
                0,
                ffi.vec_length(obs_vec),
              )
            None -> Nil
          }
          case after {
            Some(a) -> run_thunks_vec(a, 0, ffi.vec_length(a))
            None -> Nil
          }
          case committed {
            Some(c) -> run_thunks_vec(c, 0, ffi.vec_length(c))
            None -> Nil
          }
        },
        fn() { leave(tree) },
      )
    }
  }
}

fn run_thunks_vec(vec: Vec(fn() -> Nil), idx: Int, len: Int) -> Nil {
  case idx >= len {
    True -> Nil
    False -> {
      let f = ffi.vec_get(vec, idx)
      f()
      run_thunks_vec(vec, idx + 1, len)
    }
  }
}

// --- Command, Subscription & Observer Engines (delegated to tree-shakeable engines) ---

fn make_cmd_env(tree: Tree(host_node)) -> CmdEnv(host_node) {
  CmdEnv(
    is_server: renderer.mount_is_server(tree.opts),
    tree_disposed: tree.disposed,
    log_enabled: tree.log_enabled,
    on_invalidate: renderer.mount_on_invalidate(tree.opts),
    starts: tree.starts,
    work: tree.work,
    committed: tree.committed,
    add_cmd_inst: fn(inst) { ffi.set_add(tree.cmd_instances, inst) },
    mark_dirty_and_schedule: fn(inst) {
      mark_dirty(tree, inst)
      schedule_flush(tree)
    },
    send_erased: fn(inst, msg) { send_erased(tree, inst, msg) },
    fail_instance: fn(inst, phase, err) {
      fail_instance(tree, inst, phase, err)
    },
    log_started: fn(inst, name) {
      log_inst_event(tree, inst, LogCommandStarted, name)
    },
    log_completed: fn(inst, name) {
      log_inst_event(tree, inst, LogCommandCompleted, name)
    },
    log_interrupted: fn(inst, name) {
      log_inst_event(tree, inst, LogCommandInterrupted, name)
    },
  )
}

fn enqueue_command(
  tree: Tree(host_node),
  inst: Instance(host_node),
  cmd: Command(Erased),
) -> Nil {
  ffi.call_cmd_enqueue(make_cmd_env(tree), inst, cmd)
}

fn cancel_all_commands(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case instance.has_running_cmds(inst) {
    False -> Nil
    True -> ffi.call_cmd_cancel_all(make_cmd_env(tree), inst)
  }
}

fn make_sub_env(tree: Tree(host_node)) -> SubEnv(host_node) {
  SubEnv(
    tree_disposed: tree.disposed,
    send_erased: fn(inst, msg) { send_erased(tree, inst, msg) },
    fail_instance: fn(inst, phase, err) {
      fail_instance(tree, inst, phase, err)
    },
    log_started: fn(inst, fk) {
      log_inst_event(tree, inst, LogSubscriptionStarted, fk)
    },
    log_stopped: fn(inst, fk) {
      log_inst_event(tree, inst, LogSubscriptionStopped, fk)
    },
  )
}

fn reconcile_subscriptions(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case
    renderer.mount_is_server(tree.opts)
    || instance.is_disposed(inst)
    || instance.is_placeholder(inst)
  {
    True -> Nil
    False ->
      case inst_logic_data(inst).subscriptions {
        None -> Nil
        Some(subs_fn) ->
          case
            ffi.try_call2(subs_fn, instance.model(inst), instance.props(inst))
          {
            Error(err) -> fail_instance(tree, inst, "subscriptions", err)
            Ok(sub_tree) ->
              ffi.call_sub_reconcile(make_sub_env(tree), inst, sub_tree)
          }
      }
  }
}

fn stop_all_subscriptions(
  tree: Tree(host_node),
  inst: Instance(host_node),
) -> Nil {
  case instance.has_active_subs(inst) {
    False -> Nil
    True -> ffi.call_sub_stop_all(make_sub_env(tree), inst)
  }
}

fn make_observer_env(tree: Tree(host_node)) -> ObserverEnv(host_node) {
  ObserverEnv(
    tree_disposed: tree.disposed,
    mark_dirty_and_schedule: fn(inst) {
      mark_dirty(tree, inst)
      schedule_flush(tree)
    },
    schedule_reconcile: fn(inst, desired) {
      queue_pending_observers(tree, inst, desired)
      schedule_flush(tree)
    },
    fail_instance: fn(inst, phase, err) {
      fail_instance(tree, inst, phase, err)
    },
  )
}

fn evaluate_observers(
  fns: List(fn(Erased, Erased) -> Observer),
  model: Erased,
  props: Erased,
) -> Result(List(ObserverData), String) {
  evaluate_observers_loop(fns, model, props, [])
}

fn evaluate_observers_loop(
  fns: List(fn(Erased, Erased) -> Observer),
  model: Erased,
  props: Erased,
  acc: List(ObserverData),
) -> Result(List(ObserverData), String) {
  case fns {
    [] -> Ok(list.reverse(acc))
    [make, ..rest] ->
      case ffi.try_call2(make, model, props) {
        Error(err) -> Error(err)
        Ok(obs) -> {
          let data =
            ObserverData(
              key: obs.key,
              revision: obs.revision,
              current_revision: obs.current_revision,
              subscribe: obs.subscribe,
            )
          evaluate_observers_loop(rest, model, props, [data, ..acc])
        }
      }
  }
}

fn queue_pending_observers(
  tree: Tree(host_node),
  inst: Instance(host_node),
  desired: List(ObserverData),
) -> Nil {
  instance.set_pending_observers(inst, Some(desired))
  ffi.set_add(tree.observers_dirty, inst)
}

fn reconcile_observers_batch(
  tree: Tree(host_node),
  batch: Vec(Instance(host_node)),
  idx: Int,
  len: Int,
) -> Nil {
  case idx >= len || ffi.get_ref(tree.disposed) {
    True -> Nil
    False -> {
      let inst = ffi.vec_get(batch, idx)
      case instance.is_disposed_or_failed(inst) {
        True -> instance.set_pending_observers(inst, None)
        False -> {
          let pending_opt: Option(List(ObserverData)) =
            instance.pending_observers(inst)
          case pending_opt {
            None -> Nil
            Some(desired) -> {
              instance.set_pending_observers(inst, None)
              ffi.call_observer_reconcile(
                make_observer_env(tree),
                inst,
                desired,
              )
            }
          }
        }
      }
      reconcile_observers_batch(tree, batch, idx + 1, len)
    }
  }
}

fn stop_all_observers(inst: Instance(host_node)) -> Nil {
  instance.set_pending_observers(inst, None)
  case instance.has_active_observers(inst) {
    False -> Nil
    True -> ffi.call_observer_stop_all(inst)
  }
}

fn on_unpark_instance(tree: Tree(host_node), inst: Instance(host_node)) -> Nil {
  case
    renderer.mount_is_server(tree.opts)
    || instance.is_disposed_or_failed(inst)
    || instance.is_placeholder(inst)
    || instance.is_deferred(inst)
  {
    True -> Nil
    False -> {
      let ld = inst_logic_data(inst)
      case ld.observers {
        [] -> Nil
        fns ->
          case
            evaluate_observers(fns, instance.model(inst), instance.props(inst))
          {
            Error(err) -> fail_instance(tree, inst, "observer", err)
            Ok(fresh) ->
              ffi.call_observer_unpark(make_observer_env(tree), inst, fresh)
          }
      }
    }
  }
}

// --- Head Folding Engine (O(active head nodes) via `head_subtree_count`, Tree-Shakeable!) ---

fn sync_head(tree: Tree(host_node)) -> Nil {
  case ffi.get_ref(tree.head_dirty) {
    False -> Nil
    True -> {
      ffi.set_ref(tree.head_dirty, False)
      case ffi.get_ref(tree.has_head_count) <= 0 {
        True ->
          case ffi.get_ref(tree.last_head_sig) {
            "" -> Nil
            _ -> {
              let empty = head.empty_resolved()
              ffi.set_ref(tree.last_head, empty)
              ffi.set_ref(tree.last_head_sig, "")
              tree.host.apply_head(empty)
              case renderer.mount_on_head_change(tree.opts) {
                Some(cb) -> cb(empty)
                None -> Nil
              }
            }
          }
        False -> {
          let resolved = compute_current_head(tree)
          let sig = ffi.call_head_sig(resolved)
          case sig == ffi.get_ref(tree.last_head_sig) {
            True -> Nil
            False -> {
              ffi.set_ref(tree.last_head, resolved)
              ffi.set_ref(tree.last_head_sig, sig)
              tree.host.apply_head(resolved)
              case renderer.mount_on_head_change(tree.opts) {
                Some(cb) -> cb(resolved)
                None -> Nil
              }
            }
          }
        }
      }
    }
  }
}

fn compute_current_head(tree: Tree(host_node)) -> ResolvedHead {
  case ffi.get_ref(tree.has_head_count) <= 0, ffi.get_ref(tree.root) {
    True, _ | _, None -> head.empty_resolved()
    False, Some(root_inst) ->
      case build_head_node(root_inst) {
        None -> head.empty_resolved()
        Some(hn) -> {
          let empty = head.empty_resolved()
          case ffi.try_call2(ffi.call_head_fold, hn, empty) {
            Ok(resolved) -> resolved
            Error(_) -> empty
          }
        }
      }
  }
}

fn build_head_node(inst: Instance(host_node)) -> Option(HeadNode) {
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
      // O(active head subtrees): skip ALL children when no descendant declares `head`!
      let child_nodes = case
        subtree_count > own_active && instance.has_children(inst)
      {
        False -> []
        True -> {
          let children_vec = instance.children_vec(inst)
          collect_head_children(
            children_vec,
            0,
            ffi.vec_length(children_vec),
            [],
          )
        }
      }
      let path = instance.path(inst)
      case instance.is_failed(inst) {
        True ->
          Some(HeadNode(
            path: path,
            entries: [],
            reducer: None,
            children: child_nodes,
          ))
        False ->
          case own_active == 0 {
            True ->
              Some(HeadNode(
                path: path,
                entries: [],
                reducer: None,
                children: child_nodes,
              ))
            False -> {
              let model = instance.model(inst)
              let props = instance.props(inst)
              let ld = inst_logic_data(inst)
              let es = case ld.head {
                None -> []
                Some(f) ->
                  case ffi.try_call2(f, model, props) {
                    Ok(xs) -> xs
                    Error(_) -> []
                  }
              }
              let red = case ld.head_reducer {
                None -> None
                Some(r) -> Some(fn(rh) { r(model, props, rh) })
              }
              Some(HeadNode(
                path: path,
                entries: es,
                reducer: red,
                children: child_nodes,
              ))
            }
          }
      }
    }
  }
}

fn collect_head_children(
  vec: Vec(Instance(host_node)),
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
          case build_head_node(child) {
            Some(hn) -> [hn, ..acc]
            None -> acc
          }
      }
      collect_head_children(vec, idx + 1, len, next_acc)
    }
  }
}

// --- Logging (Silent No-Op in Production, Enabled in `play`) ---

fn log_event(
  tree: Tree(host_node),
  path: String,
  kind: LogKind,
  detail: String,
) -> Nil {
  case tree.log_enabled {
    False -> Nil
    True -> {
      let seq = ffi.get_ref(tree.log_seq) + 1
      ffi.set_ref(tree.log_seq, seq)
      ffi.vec_push(
        tree.log,
        LogEntry(seq: seq, path: path, kind: kind, detail: detail),
      )
    }
  }
}

fn log_inst_event(
  tree: Tree(host_node),
  inst: Instance(host_node),
  kind: LogKind,
  detail: String,
) -> Nil {
  case tree.log_enabled {
    False -> Nil
    True -> log_event(tree, instance.path(inst), kind, detail)
  }
}
