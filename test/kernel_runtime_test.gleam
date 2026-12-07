@target(javascript)
import gleam/dict
@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/set
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import lui
@target(javascript)
import lui/command
@target(javascript)
import lui/component
@target(javascript)
import lui/head.{HtmlClass, Lang, Meta, Title, TitleTemplate}
@target(javascript)
import lui/html
@target(javascript)
import lui/internal/ffi.{type Ref}
@target(javascript)
import lui/mount
@target(javascript)
import lui/renderer
@target(javascript)
import lui/subscription
@target(javascript)
import lui/testing/play
@target(javascript)
import lui/testing/test_host
@target(javascript)
import lui/view.{EmptyPayload}

// =============================================================================
// Shared Test Helpers
// =============================================================================

@target(javascript)
fn inc_ref(r: Ref(Int)) -> Int {
  let next = ffi.get_ref(r) + 1
  ffi.set_ref(r, next)
  next
}

@target(javascript)
fn push_log(r: Ref(List(a)), item: a) -> Nil {
  ffi.set_ref(r, list.append(ffi.get_ref(r), [item]))
}

@target(javascript)
fn int_range_loop(from: Int, current: Int, acc: List(Int)) -> List(Int) {
  case current < from {
    True -> acc
    False -> int_range_loop(from, current - 1, [current, ..acc])
  }
}

@target(javascript)
fn int_range(from: Int, to: Int) -> List(Int) {
  int_range_loop(from, to, [])
}

@target(javascript)
fn nth_or_panic(items: List(a), idx: Int) -> a {
  case list.drop(items, idx) {
    [x, ..] -> x
    [] -> panic as "index out of bounds in test helper"
  }
}

@target(javascript)
fn swap_at(items: List(a), i: Int, j: Int) -> List(a) {
  let vi = nth_or_panic(items, i)
  let vj = nth_or_panic(items, j)
  list.index_map(items, fn(item, idx) {
    case idx == i, idx == j {
      True, _ -> vj
      _, True -> vi
      _, _ -> item
    }
  })
}

@target(javascript)
fn li_node_ids(p: play.Play(props, model, msg, event)) -> List(Int) {
  play.query_tag(p, "li")
  |> list.map(test_host.node_id)
}

@target(javascript)
fn li_texts(p: play.Play(props, model, msg, event)) -> List(String) {
  play.query_tag(p, "li")
  |> list.map(test_host.text_content)
}

@target(javascript)
fn meta_content(
  resolved: head.ResolvedHead,
  meta_name: String,
) -> Option(String) {
  list.find_map(resolved.metas, fn(tag) {
    case tag.name {
      Some(n) if n == meta_name -> Ok(tag.content)
      _ -> Error(Nil)
    }
  })
  |> option.from_result
}

// =============================================================================
// 1. Keyed Reconciliation
// =============================================================================

@target(javascript)
type KeyedListMsg {
  SetRows(List(Int))
  SwapRows(Int, Int)
  ReverseRows
  RemoveAt(Int)
  PrependRows(List(Int))
  AppendRows(List(Int))
  ClearRows
}

@target(javascript)
fn keyed_list_component() {
  lui.component(
    name: "keyed-list",
    init: fn(initial: List(Int)) { lui.stay(initial) },
    update: fn(rows, msg, _props) {
      case msg {
        SetRows(next) -> lui.stay(next)
        SwapRows(i, j) -> lui.stay(swap_at(rows, i, j))
        ReverseRows -> lui.stay(list.reverse(rows))
        RemoveAt(idx) -> {
          let next = list.append(list.take(rows, idx), list.drop(rows, idx + 1))
          lui.stay(next)
        }
        PrependRows(prefix) -> lui.stay(list.append(prefix, rows))
        AppendRows(suffix) -> lui.stay(list.append(rows, suffix))
        ClearRows -> lui.stay([])
      }
    },
    view: fn(_ctx, rows, _props) {
      html.ul(
        list.map(rows, fn(id) {
          let label = "row-" <> int.to_string(id)
          html.li([html.text(label)])
          |> html.key("k-" <> int.to_string(id))
          |> html.data("row", int.to_string(id))
        }),
      )
      |> html.id("rows")
    },
  )
}

@target(javascript)
pub fn keyed_reconcile_1000_rows_swap_1_and_998_preserves_exact_node_identity_test() {
  let initial_rows = int_range(0, 999)
  let p = play.mount(keyed_list_component(), initial_rows)

  let initial_ids = li_node_ids(p)
  list.length(initial_ids) |> should.equal(1000)

  let id_at_1 = nth_or_panic(initial_ids, 1)
  let id_at_998 = nth_or_panic(initial_ids, 998)
  should.not_equal(id_at_1, id_at_998)

  play.send(p, SwapRows(1, 998))

  let after_ids = li_node_ids(p)
  let after_texts = li_texts(p)

  list.length(after_ids) |> should.equal(1000)
  nth_or_panic(after_ids, 1) |> should.equal(id_at_998)
  nth_or_panic(after_ids, 998) |> should.equal(id_at_1)
  nth_or_panic(after_texts, 1) |> should.equal("row-998")
  nth_or_panic(after_texts, 998) |> should.equal("row-1")
  nth_or_panic(after_texts, 0) |> should.equal("row-0")
  nth_or_panic(after_texts, 999) |> should.equal("row-999")

  // Every single one of the 1000 DOM nodes must preserve exact identity
  after_ids |> should.equal(swap_at(initial_ids, 1, 998))

  play.dispose(p)
}

@target(javascript)
pub fn keyed_reconcile_reverse_1000_rows_preserves_exact_node_identity_test() {
  let initial_rows = int_range(0, 999)
  let p = play.mount(keyed_list_component(), initial_rows)

  let initial_ids = li_node_ids(p)
  let initial_texts = li_texts(p)
  list.length(initial_ids) |> should.equal(1000)

  play.send(p, ReverseRows)

  li_node_ids(p) |> should.equal(list.reverse(initial_ids))
  li_texts(p) |> should.equal(list.reverse(initial_texts))

  // Reversing back restores original DOM identity order
  play.send(p, ReverseRows)
  li_node_ids(p) |> should.equal(initial_ids)
  li_texts(p) |> should.equal(initial_texts)

  play.dispose(p)
}

@target(javascript)
pub fn keyed_reconcile_remove_middle_preserves_remaining_identities_test() {
  let initial_rows = int_range(0, 24)
  let p = play.mount(keyed_list_component(), initial_rows)

  let initial_ids = li_node_ids(p)
  list.length(initial_ids) |> should.equal(25)

  play.send(p, RemoveAt(12))

  let expected_ids =
    list.append(list.take(initial_ids, 12), list.drop(initial_ids, 13))
  li_node_ids(p) |> should.equal(expected_ids)

  let after_texts = li_texts(p)
  list.length(after_texts) |> should.equal(24)
  list.contains(after_texts, "row-12") |> should.be_false
  nth_or_panic(after_texts, 11) |> should.equal("row-11")
  nth_or_panic(after_texts, 12) |> should.equal("row-13")

  play.dispose(p)
}

@target(javascript)
pub fn keyed_reconcile_prepend_and_append_preserves_existing_identities_test() {
  let p = play.mount(keyed_list_component(), [10, 11, 12, 13, 14])

  let orig_ids = li_node_ids(p)
  let orig_set = set.from_list(orig_ids)
  list.length(orig_ids) |> should.equal(5)

  // Prepend 2 rows
  play.send(p, PrependRows([1, 2]))
  let after_prepend_ids = li_node_ids(p)
  list.length(after_prepend_ids) |> should.equal(7)
  list.drop(after_prepend_ids, 2) |> should.equal(orig_ids)
  list.all(list.take(after_prepend_ids, 2), fn(id) {
    !set.contains(orig_set, id)
  })
  |> should.be_true
  li_texts(p)
  |> should.equal([
    "row-1", "row-2", "row-10", "row-11", "row-12", "row-13", "row-14",
  ])

  // Append 2 rows
  let before_append_set = set.from_list(after_prepend_ids)
  play.send(p, AppendRows([20, 21]))
  let after_append_ids = li_node_ids(p)
  list.length(after_append_ids) |> should.equal(9)
  list.take(after_append_ids, 7) |> should.equal(after_prepend_ids)
  list.all(list.drop(after_append_ids, 7), fn(id) {
    !set.contains(before_append_set, id)
  })
  |> should.be_true
  li_texts(p)
  |> should.equal([
    "row-1", "row-2", "row-10", "row-11", "row-12", "row-13", "row-14", "row-20",
    "row-21",
  ])

  // Simultaneous prepend + append in one patch
  play.send(p, SetRows([0, 1, 2, 10, 11, 12, 13, 14, 20, 21, 99]))
  let after_both_ids = li_node_ids(p)
  list.length(after_both_ids) |> should.equal(11)
  after_both_ids
  |> list.drop(1)
  |> list.take(9)
  |> should.equal(after_append_ids)

  play.dispose(p)
}

@target(javascript)
pub fn keyed_reconcile_full_replace_and_clear_test() {
  let p = play.mount(keyed_list_component(), [1, 2, 3, 4, 5])

  let old_ids = li_node_ids(p)
  let old_set = set.from_list(old_ids)
  list.length(old_ids) |> should.equal(5)

  // Full replace with disjoint keys
  play.send(p, SetRows([100, 101, 102, 103]))
  let replaced_ids = li_node_ids(p)
  list.length(replaced_ids) |> should.equal(4)
  li_texts(p) |> should.equal(["row-100", "row-101", "row-102", "row-103"])
  list.all(replaced_ids, fn(id) { !set.contains(old_set, id) })
  |> should.be_true

  // Clear (N -> 0 fast path)
  play.send(p, ClearRows)
  li_node_ids(p) |> should.equal([])
  let assert Some(ul) = play.query_by_id(p, "rows")
  test_host.get_children(ul) |> should.equal([])

  // Repopulate from empty (0 -> N fast path)
  let replaced_set = set.from_list(replaced_ids)
  play.send(p, SetRows([200, 201]))
  let repop_ids = li_node_ids(p)
  list.length(repop_ids) |> should.equal(2)
  li_texts(p) |> should.equal(["row-200", "row-201"])
  list.all(repop_ids, fn(id) { !set.contains(replaced_set, id) })
  |> should.be_true

  play.dispose(p)
}

@target(javascript)
pub fn keyed_reconcile_mixed_lis_reorder_insert_and_delete_test() {
  let initial = [1, 2, 3, 4, 5, 6, 7, 8]
  let p = play.mount(keyed_list_component(), initial)

  let initial_ids = li_node_ids(p)
  let id_by_key = dict.from_list(list.zip(initial, initial_ids))
  let orig_set = set.from_list(initial_ids)

  // Delete 3 & 7, insert 99, 88, 77, reorder survivors non-monotonically
  let next_rows = [99, 6, 2, 4, 88, 5, 1, 8, 77]
  play.send(p, SetRows(next_rows))

  let after_ids = li_node_ids(p)
  list.length(after_ids) |> should.equal(9)
  li_texts(p)
  |> should.equal([
    "row-99", "row-6", "row-2", "row-4", "row-88", "row-5", "row-1", "row-8",
    "row-77",
  ])

  list.each(list.zip(next_rows, after_ids), fn(pair) {
    let #(key, dom_id) = pair
    case dict.get(id_by_key, key) {
      Ok(expected_id) -> dom_id |> should.equal(expected_id)
      Error(Nil) -> set.contains(orig_set, dom_id) |> should.be_false
    }
  })

  play.dispose(p)
}

// =============================================================================
// 2. html.lazy & html.lazy2 Memoization
// =============================================================================

@target(javascript)
type LazyArg {
  LazyArg(label: String, level: Int)
}

@target(javascript)
type LazyModel {
  LazyModel(arg: LazyArg, unrelated: Int, clicked: Int)
}

@target(javascript)
type LazyMsg {
  BumpUnrelated
  SetLazyArg(LazyArg)
  LazyBtnClicked
}

@target(javascript)
pub fn html_lazy_skips_when_arg_equal_and_reinvokes_when_changed_test() {
  let invocations = ffi.new_ref(0)

  let comp =
    lui.simple(
      name: "lazy-test",
      init: fn() {
        lui.stay(LazyModel(arg: LazyArg("alpha", 1), unrelated: 0, clicked: 0))
      },
      update: fn(m, msg) {
        case msg {
          BumpUnrelated -> lui.stay(LazyModel(..m, unrelated: m.unrelated + 1))
          SetLazyArg(a) -> lui.stay(LazyModel(..m, arg: a))
          LazyBtnClicked -> lui.stay(LazyModel(..m, clicked: m.clicked + 1))
        }
      },
      view: fn(_ctx, m) {
        html.div([
          html.span([html.text("u:" <> int.to_string(m.unrelated))])
            |> html.id("unrelated"),
          html.span([html.text("c:" <> int.to_string(m.clicked))])
            |> html.id("clicked"),
          html.lazy("box", m.arg, fn(a) {
            let _ = inc_ref(invocations)
            html.div([
              html.span([html.text(a.label <> ":" <> int.to_string(a.level))])
                |> html.id("lazy-val"),
              html.button([html.text("tap")])
                |> html.id("lazy-btn")
                |> html.on_click(LazyBtnClicked),
            ])
            |> html.id("lazy-box")
          }),
        ])
      },
    )

  let p = play.mount(comp, Nil)
  ffi.get_ref(invocations) |> should.equal(1)
  let assert Some(box_node) = play.query_by_id(p, "lazy-box")
  let box_id = test_host.node_id(box_node)
  let assert Some(val_node) = play.query_by_id(p, "lazy-val")
  test_host.text_content(val_node) |> should.equal("alpha:1")

  // Unrelated parent updates must NOT re-invoke lazy thunk
  play.send(p, BumpUnrelated)
  play.send(p, BumpUnrelated)
  ffi.get_ref(invocations) |> should.equal(1)
  let assert Some(unrel_node) = play.query_by_id(p, "unrelated")
  test_host.text_content(unrel_node) |> should.equal("u:2")
  let assert Some(box_after) = play.query_by_id(p, "lazy-box")
  test_host.node_id(box_after) |> should.equal(box_id)

  // Events inside memoized subtree still dispatch cleanly without re-invoking thunk
  let assert Ok(True) = play.click_by_id(p, "lazy-btn")
  ffi.get_ref(invocations) |> should.equal(1)
  let assert Ok(m_lazy) = play.model(p)
  m_lazy.clicked |> should.equal(1)

  // Freshly allocated structurally equal arg must NOT re-invoke lazy thunk
  play.send(p, SetLazyArg(LazyArg(string.concat(["al", "pha"]), 1)))
  ffi.get_ref(invocations) |> should.equal(1)

  // Changing arg MUST re-invoke thunk and patch DOM
  play.send(p, SetLazyArg(LazyArg("beta", 2)))
  ffi.get_ref(invocations) |> should.equal(2)
  let assert Some(val_after) = play.query_by_id(p, "lazy-val")
  test_host.text_content(val_after) |> should.equal("beta:2")

  // Subsequent unrelated update again skips thunk
  play.send(p, BumpUnrelated)
  ffi.get_ref(invocations) |> should.equal(2)

  play.dispose(p)
}

@target(javascript)
type Lazy2Model {
  Lazy2Model(first: String, second: Int, unrelated: Int)
}

@target(javascript)
type Lazy2Msg {
  BumpLazy2Unrelated
  SetFirst(String)
  SetSecond(Int)
  SetBoth(String, Int)
}

@target(javascript)
pub fn html_lazy2_skips_when_both_args_equal_and_reinvokes_on_either_change_test() {
  let invocations = ffi.new_ref(0)

  let comp =
    lui.simple(
      name: "lazy2-test",
      init: fn() { lui.stay(Lazy2Model(first: "a", second: 1, unrelated: 0)) },
      update: fn(m, msg) {
        case msg {
          BumpLazy2Unrelated ->
            lui.stay(Lazy2Model(..m, unrelated: m.unrelated + 1))
          SetFirst(s) -> lui.stay(Lazy2Model(..m, first: s))
          SetSecond(n) -> lui.stay(Lazy2Model(..m, second: n))
          SetBoth(s, n) -> lui.stay(Lazy2Model(..m, first: s, second: n))
        }
      },
      view: fn(_ctx, m) {
        html.div([
          html.span([html.text("u:" <> int.to_string(m.unrelated))]),
          html.lazy2("pair", m.first, m.second, fn(a, b) {
            let _ = inc_ref(invocations)
            html.span([html.text(a <> ":" <> int.to_string(b))])
            |> html.id("lazy2-out")
          }),
        ])
      },
    )

  let p = play.mount(comp, Nil)
  ffi.get_ref(invocations) |> should.equal(1)
  let assert Some(out0) = play.query_by_id(p, "lazy2-out")
  let out_id = test_host.node_id(out0)
  test_host.text_content(out0) |> should.equal("a:1")

  // Unrelated update -> skipped
  play.send(p, BumpLazy2Unrelated)
  ffi.get_ref(invocations) |> should.equal(1)
  let assert Some(out1) = play.query_by_id(p, "lazy2-out")
  test_host.node_id(out1) |> should.equal(out_id)

  // First arg changes -> re-invoked
  play.send(p, SetFirst("b"))
  ffi.get_ref(invocations) |> should.equal(2)
  let assert Some(out2) = play.query_by_id(p, "lazy2-out")
  test_host.text_content(out2) |> should.equal("b:1")

  // Unrelated update -> skipped
  play.send(p, BumpLazy2Unrelated)
  ffi.get_ref(invocations) |> should.equal(2)

  // Second arg changes -> re-invoked
  play.send(p, SetSecond(2))
  ffi.get_ref(invocations) |> should.equal(3)
  let assert Some(out3) = play.query_by_id(p, "lazy2-out")
  test_host.text_content(out3) |> should.equal("b:2")

  // Setting equal values -> skipped
  play.send(p, SetBoth("b", 2))
  ffi.get_ref(invocations) |> should.equal(3)

  // Changing both args -> single re-invocation
  play.send(p, SetBoth("c", 3))
  ffi.get_ref(invocations) |> should.equal(4)
  let assert Some(out4) = play.query_by_id(p, "lazy2-out")
  test_host.text_content(out4) |> should.equal("c:3")

  play.dispose(p)
}

// =============================================================================
// 3. Child Component Props-Equality Skip & Same-Flush on_emit
// =============================================================================

@target(javascript)
type SkipChildProps {
  SkipChildProps(label: String, version: Int)
}

@target(javascript)
type SkipChildMsg {
  ChildLocalInc
}

@target(javascript)
type SkipParentModel {
  SkipParentModel(label: String, version: Int, parent_tick: Int)
}

@target(javascript)
type SkipParentMsg {
  BumpParentTick
  SetChildLabel(String)
  SetChildVersion(Int)
}

@target(javascript)
pub fn child_props_equality_skip_default_and_custom_predicate_test() {
  let default_views = ffi.new_ref(0)
  let custom_views = ffi.new_ref(0)

  let default_child =
    lui.component(
      name: "default-skip-child",
      init: fn(_p: SkipChildProps) { lui.stay(0) },
      update: fn(m, msg, _p) {
        case msg {
          ChildLocalInc -> lui.stay(m + 1)
        }
      },
      view: fn(_ctx, m, props) {
        let _ = inc_ref(default_views)
        html.div([
          html.span([
            html.text(
              props.label
              <> ":v"
              <> int.to_string(props.version)
              <> ":m"
              <> int.to_string(m),
            ),
          ])
            |> html.id("def-text"),
          html.button([html.text("inc")])
            |> html.id("def-inc")
            |> html.on_click(ChildLocalInc),
        ])
        |> html.id("def-child")
      },
    )

  // Custom props_equal: compares ONLY `label`, ignoring `version`
  let custom_child =
    component.logic(
      name: "custom-skip-child",
      init: fn(_p: SkipChildProps) { lui.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { lui.stay(m) },
    )
    |> component.with_props_equal(fn(a, b) { a.label == b.label })
    |> component.with_view(fn(_ctx, _m, props) {
      let _ = inc_ref(custom_views)
      html.span([
        html.text(props.label <> ":v" <> int.to_string(props.version)),
      ])
      |> html.id("custom-text")
    })

  let parent =
    lui.simple(
      name: "skip-parent",
      init: fn() {
        lui.stay(SkipParentModel(label: "init", version: 1, parent_tick: 0))
      },
      update: fn(m, msg) {
        case msg {
          BumpParentTick ->
            lui.stay(SkipParentModel(..m, parent_tick: m.parent_tick + 1))
          SetChildLabel(l) -> lui.stay(SkipParentModel(..m, label: l))
          SetChildVersion(v) -> lui.stay(SkipParentModel(..m, version: v))
        }
      },
      view: fn(_ctx, m) {
        let child_props = SkipChildProps(label: m.label, version: m.version)
        html.div([
          html.span([html.text("tick:" <> int.to_string(m.parent_tick))])
            |> html.id("parent-tick"),
          lui.child_plain(default_child, "d", child_props),
          lui.child_plain(custom_child, "c", child_props),
        ])
      },
    )

  let p = play.mount(parent, Nil)
  ffi.get_ref(default_views) |> should.equal(1)
  ffi.get_ref(custom_views) |> should.equal(1)
  let assert Some(def_el) = play.query_by_id(p, "def-child")
  let def_id = test_host.node_id(def_el)

  // Parent re-renders with identical child props -> BOTH children skip view
  play.send(p, BumpParentTick)
  play.send(p, BumpParentTick)
  ffi.get_ref(default_views) |> should.equal(1)
  ffi.get_ref(custom_views) |> should.equal(1)
  let assert Some(tick_el) = play.query_by_id(p, "parent-tick")
  test_host.text_content(tick_el) |> should.equal("tick:2")
  let assert Some(def_el2) = play.query_by_id(p, "def-child")
  test_host.node_id(def_el2) |> should.equal(def_id)

  // Change `version` only: default child re-renders, custom child (ignoring version) skips!
  play.send(p, SetChildVersion(2))
  ffi.get_ref(default_views) |> should.equal(2)
  ffi.get_ref(custom_views) |> should.equal(1)
  let assert Some(def_txt) = play.query_by_id(p, "def-text")
  test_host.text_content(def_txt) |> should.equal("init:v2:m0")
  let assert Some(cust_txt) = play.query_by_id(p, "custom-text")
  test_host.text_content(cust_txt) |> should.equal("init:v1")

  // Change `label`: BOTH children re-render
  play.send(p, SetChildLabel("next"))
  ffi.get_ref(default_views) |> should.equal(3)
  ffi.get_ref(custom_views) |> should.equal(2)
  let assert Some(def_txt2) = play.query_by_id(p, "def-text")
  test_host.text_content(def_txt2) |> should.equal("next:v2:m0")
  let assert Some(cust_txt2) = play.query_by_id(p, "custom-text")
  test_host.text_content(cust_txt2) |> should.equal("next:v2")

  // Child's own local message re-renders child even when parent props didn't change
  let assert Ok(True) = play.click_by_id(p, "def-inc")
  ffi.get_ref(default_views) |> should.equal(4)
  ffi.get_ref(custom_views) |> should.equal(2)
  let assert Some(def_txt3) = play.query_by_id(p, "def-text")
  test_host.text_content(def_txt3) |> should.equal("next:v2:m1")

  play.dispose(p)
}

@target(javascript)
type EmitChildMsg {
  FireEmit
}

@target(javascript)
type EmitChildEvent {
  EmittedValue(Int)
}

@target(javascript)
type EmitParentModel {
  EmitParentModel(ack: Int, tag: String, log: List(String))
}

@target(javascript)
type EmitParentMsg {
  OnChildEmitted(String, Int)
  SetParentTag(String)
}

@target(javascript)
pub fn child_on_emit_bubbles_to_parent_in_same_flush_and_avoids_stale_closures_test() {
  let child_views = ffi.new_ref(0)
  let scheduled_flushes = ffi.new_ref([])

  let emit_child =
    lui.component(
      name: "emit-child",
      init: fn(_ack: Int) { lui.stay(0) },
      update: fn(count, msg, _ack) {
        case msg {
          FireEmit -> {
            let next = count + 1
            lui.stay(next) |> lui.emit(EmittedValue(next))
          }
        }
      },
      view: fn(_ctx, count, ack) {
        let _ = inc_ref(child_views)
        html.div([
          html.span([
            html.text(
              "self:" <> int.to_string(count) <> "|ack:" <> int.to_string(ack),
            ),
          ])
            |> html.id("child-summary"),
          html.button([html.text("emit")])
            |> html.id("emit-btn")
            |> html.on_click(FireEmit),
        ])
      },
    )

  let parent =
    lui.simple(
      name: "emit-parent",
      init: fn() { lui.stay(EmitParentModel(ack: 0, tag: "v1", log: [])) },
      update: fn(m, msg) {
        case msg {
          OnChildEmitted(captured_tag, val) ->
            lui.stay(
              EmitParentModel(
                ..m,
                ack: val,
                log: list.append(m.log, [
                  captured_tag <> ":" <> int.to_string(val),
                ]),
              ),
            )
          SetParentTag(next_tag) ->
            lui.stay(EmitParentModel(..m, tag: next_tag))
        }
      },
      view: fn(_ctx, m) {
        let current_tag = m.tag
        html.div([
          html.span([html.text("parent-ack:" <> int.to_string(m.ack))])
            |> html.id("parent-ack"),
          html.span([html.text(string.join(m.log, ","))])
            |> html.id("parent-log"),
          lui.child(emit_child, "c1", m.ack, fn(ev) {
            case ev {
              EmittedValue(v) -> Some(OnChildEmitted(current_tag, v))
            }
          }),
        ])
      },
    )

  // Mount with deterministic custom scheduler to verify exact single-flush coalescing
  let p =
    play.mount_with_schedule(
      parent,
      Nil,
      renderer.default_mount_options(),
      fn(cb) { push_log(scheduled_flushes, cb) },
    )
  let tree = play.tree(p)

  test_host.commits(tree) |> should.equal(1)
  ffi.get_ref(child_views) |> should.equal(1)
  list.length(ffi.get_ref(scheduled_flushes)) |> should.equal(0)

  // Click child's emit button: child updates AND bubbles on_emit synchronously before flush
  let assert Some(btn) = test_host.query_by_id(tree.root, "emit-btn")
  test_host.fire_event(btn, "click", EmptyPayload) |> should.be_true

  // Exactly ONE flush was scheduled for both child update + parent on_emit handling
  let pending = ffi.get_ref(scheduled_flushes)
  list.length(pending) |> should.equal(1)
  ffi.set_ref(scheduled_flushes, [])

  // Run that single scheduled flush: BOTH child & parent commit in ONE commit cycle!
  list.each(pending, fn(cb) { cb() })
  test_host.commits(tree) |> should.equal(2)
  list.length(ffi.get_ref(scheduled_flushes)) |> should.equal(0)

  let assert Some(parent_ack) = test_host.query_by_id(tree.root, "parent-ack")
  test_host.text_content(parent_ack) |> should.equal("parent-ack:1")
  let assert Some(child_sum) = test_host.query_by_id(tree.root, "child-summary")
  test_host.text_content(child_sum) |> should.equal("self:1|ack:1")
  let assert Some(parent_log) = test_host.query_by_id(tree.root, "parent-log")
  test_host.text_content(parent_log) |> should.equal("v1:1")

  // Change parent's captured `tag` WITHOUT changing child's `ack` prop:
  // child view MUST be skipped, yet `on_emit` MUST use fresh closure ("v2")!
  let views_before_tag = ffi.get_ref(child_views)
  play.send(p, SetParentTag("v2"))
  ffi.set_ref(scheduled_flushes, [])
  ffi.get_ref(child_views) |> should.equal(views_before_tag)

  let assert Some(btn2) = test_host.query_by_id(tree.root, "emit-btn")
  test_host.fire_event(btn2, "click", EmptyPayload) |> should.be_true
  let commits_before = test_host.commits(tree)
  play.flush(p)
  test_host.commits(tree) |> should.equal(commits_before + 1)

  let assert Some(parent_log2) = test_host.query_by_id(tree.root, "parent-log")
  test_host.text_content(parent_log2) |> should.equal("v1:1,v2:2")
  let assert Some(child_sum2) =
    test_host.query_by_id(tree.root, "child-summary")
  test_host.text_content(child_sum2) |> should.equal("self:2|ack:2")

  play.dispose(p)
}

// =============================================================================
// 4. Slots: Update Without Re-Rendering Child & Dispatch Events to Parent
// =============================================================================

@target(javascript)
type SlotCardMsg {
  CardOwnClick
}

@target(javascript)
type SlotParentModel {
  SlotParentModel(header: String, slot_clicks: Int, child_prop: String)
}

@target(javascript)
type SlotParentMsg {
  UpdateSlotHeader(String)
  SlotButtonClicked
}

@target(javascript)
pub fn slots_update_without_rerendering_child_and_events_dispatch_to_parent_test() {
  let child_views = ffi.new_ref(0)
  let child_updates = ffi.new_ref(0)
  let parent_updates = ffi.new_ref(0)

  let card =
    lui.component(
      name: "slot-card",
      init: fn(_title: String) { lui.stay(0) },
      update: fn(own_clicks, msg, _title) {
        let _ = inc_ref(child_updates)
        case msg {
          CardOwnClick -> lui.stay(own_clicks + 1)
        }
      },
      view: fn(_ctx, own_clicks, title) {
        let _ = inc_ref(child_views)
        html.div([
          html.h2([html.text(title)]) |> html.id("card-title"),
          html.header([html.slot("header")]) |> html.id("card-header-wrap"),
          html.section([html.slot("body")]) |> html.id("card-body-wrap"),
          html.button([html.text("child:" <> int.to_string(own_clicks))])
            |> html.id("card-own-btn")
            |> html.on_click(CardOwnClick),
        ])
        |> html.id("card-shell")
      },
    )

  let parent =
    lui.simple(
      name: "slot-parent",
      init: fn() {
        lui.stay(SlotParentModel(
          header: "Welcome",
          slot_clicks: 0,
          child_prop: "CardTitle",
        ))
      },
      update: fn(m, msg) {
        let _ = inc_ref(parent_updates)
        case msg {
          UpdateSlotHeader(h) -> lui.stay(SlotParentModel(..m, header: h))
          SlotButtonClicked ->
            lui.stay(SlotParentModel(..m, slot_clicks: m.slot_clicks + 1))
        }
      },
      view: fn(_ctx, m) {
        let opts =
          component.child_options("card-1")
          |> component.with_slots([
            #("header", html.span([html.text(m.header)]) |> html.id("slot-hdr")),
            #(
              "body",
              html.button([
                html.text("slot-clicks:" <> int.to_string(m.slot_clicks)),
              ])
                |> html.id("slot-action-btn")
                |> html.on_click(SlotButtonClicked),
            ),
          ])
        html.div([lui.child_with(card, m.child_prop, opts)])
      },
    )

  let p = play.mount(parent, Nil)
  ffi.get_ref(child_views) |> should.equal(1)
  let assert Some(shell) = play.query_by_id(p, "card-shell")
  let shell_id = test_host.node_id(shell)

  let assert Some(hdr0) = play.query_by_id(p, "slot-hdr")
  test_host.text_content(hdr0) |> should.equal("Welcome")

  // Parent updates slot content while child props stay unchanged:
  // child `view` MUST NOT re-render, yet slot DOM updates in place!
  play.send(p, UpdateSlotHeader("Updated Header"))
  ffi.get_ref(child_views) |> should.equal(1)
  let assert Some(hdr1) = play.query_by_id(p, "slot-hdr")
  test_host.text_content(hdr1) |> should.equal("Updated Header")
  let assert Some(shell2) = play.query_by_id(p, "card-shell")
  test_host.node_id(shell2) |> should.equal(shell_id)

  // Clicking button inside slot MUST dispatch to PARENT (not child),
  // updating slot DOM STILL without re-rendering child `view`!
  let assert Ok(True) = play.click_by_id(p, "slot-action-btn")
  let assert Ok(m_slot) = play.model(p)
  m_slot.slot_clicks |> should.equal(1)
  ffi.get_ref(parent_updates) |> should.equal(2)
  ffi.get_ref(child_updates) |> should.equal(0)
  ffi.get_ref(child_views) |> should.equal(1)
  let assert Some(slot_btn) = play.query_by_id(p, "slot-action-btn")
  test_host.text_content(slot_btn) |> should.equal("slot-clicks:1")

  // Clicking child's own button dispatches to CHILD (not parent),
  // preserving parent's slot DOM intact
  let assert Ok(True) = play.click_by_id(p, "card-own-btn")
  ffi.get_ref(child_updates) |> should.equal(1)
  ffi.get_ref(child_views) |> should.equal(2)
  ffi.get_ref(parent_updates) |> should.equal(2)
  let assert Some(own_btn) = play.query_by_id(p, "card-own-btn")
  test_host.text_content(own_btn) |> should.equal("child:1")
  let assert Some(hdr2) = play.query_by_id(p, "slot-hdr")
  test_host.text_content(hdr2) |> should.equal("Updated Header")

  play.dispose(p)
}

// =============================================================================
// 5. keep_alive: Model Preservation & Off-DOM Detachment
// =============================================================================

@target(javascript)
type KeptChildMsg {
  KeptInc
}

@target(javascript)
type KeptParentMsg {
  ToggleVisible
}

@target(javascript)
pub fn keep_alive_preserves_model_and_detaches_dom_when_hidden_test() {
  let init_count = ffi.new_ref(0)
  let mount_starts = ffi.new_ref(0)
  let mount_cleanups = ffi.new_ref(0)

  let kept_counter =
    lui.component(
      name: "kept-counter",
      init: fn(_: Nil) {
        let _ = inc_ref(init_count)
        lui.stay(0)
      },
      update: fn(count, msg, _) {
        case msg {
          KeptInc -> lui.stay(count + 1)
        }
      },
      view: fn(_ctx, count, _) {
        html.div([
          html.span([html.text("count:" <> int.to_string(count))])
            |> html.id("kept-count"),
          html.button([html.text("+1")])
            |> html.id("kept-inc")
            |> html.on_click(KeptInc),
        ])
        |> html.id("kept-panel")
        |> html.on_mount(
          mount.make("panel-hook", "v1", fn(_node, _dispatch) {
            let _ = inc_ref(mount_starts)
            fn() {
              let _ = inc_ref(mount_cleanups)
              Nil
            }
          }),
        )
      },
    )

  let parent =
    lui.simple(
      name: "keep-alive-parent",
      init: fn() { lui.stay(True) },
      update: fn(visible, msg) {
        case msg {
          ToggleVisible -> lui.stay(!visible)
        }
      },
      view: fn(_ctx, visible) {
        html.div([
          html.when(visible, fn() {
            html.keep_alive(
              "saved-panel",
              lui.child_plain(kept_counter, "c1", Nil),
            )
          }),
        ])
        |> html.id("host-wrap")
      },
    )

  let p = play.mount(parent, Nil)
  ffi.get_ref(init_count) |> should.equal(1)
  ffi.get_ref(mount_starts) |> should.equal(1)
  ffi.get_ref(mount_cleanups) |> should.equal(0)

  // Mutate child model to 3
  let assert Ok(True) = play.click_by_id(p, "kept-inc")
  let assert Ok(True) = play.click_by_id(p, "kept-inc")
  let assert Ok(True) = play.click_by_id(p, "kept-inc")
  let assert Some(val0) = play.query_by_id(p, "kept-count")
  test_host.text_content(val0) |> should.equal("count:3")

  let assert Some(panel_node) = play.query_by_id(p, "kept-panel")
  let panel_id = test_host.node_id(panel_node)
  let assert Some(host_wrap) = play.query_by_id(p, "host-wrap")
  let host_wrap_id = test_host.node_id(host_wrap)

  // Hide child -> DOM MUST be detached from live tree and element mounts paused
  play.send(p, ToggleVisible)
  play.query_by_id(p, "kept-panel") |> should.equal(None)
  test_host.get_children(host_wrap) |> should.equal([])
  string.contains(play.html(p), "count:3") |> should.be_false
  ffi.get_ref(mount_cleanups) |> should.equal(1)

  // Verify the parked node's parent is an off-DOM TestContainer, not live DOM
  let assert Some(park_parent) = test_host.get_parent(panel_node)
  test_host.node_kind(park_parent) |> should.equal(test_host.TestContainer)
  should.not_equal(test_host.node_id(park_parent), host_wrap_id)
  test_host.get_parent(park_parent) |> should.equal(None)

  // Show child again -> model preserved (still 3), NOT re-initialized, exact DOM restored!
  play.send(p, ToggleVisible)
  ffi.get_ref(init_count) |> should.equal(1)
  ffi.get_ref(mount_starts) |> should.equal(2)
  let assert Some(restored_panel) = play.query_by_id(p, "kept-panel")
  test_host.node_id(restored_panel) |> should.equal(panel_id)
  let assert Some(val1) = play.query_by_id(p, "kept-count")
  test_host.text_content(val1) |> should.equal("count:3")

  // Child resumes interactivity seamlessly
  let assert Ok(True) = play.click_by_id(p, "kept-inc")
  let assert Some(val2) = play.query_by_id(p, "kept-count")
  test_host.text_content(val2) |> should.equal("count:4")

  // Hide then dispose parent -> parked child's resources are fully released
  play.send(p, ToggleVisible)
  ffi.get_ref(mount_cleanups) |> should.equal(2)
  play.dispose(p)
}

@target(javascript)
pub fn keep_alive_when_predicate_evicts_or_retains_based_on_model_test() {
  let init_count = ffi.new_ref(0)

  let draft_child =
    lui.component(
      name: "draft-child",
      init: fn(_: Nil) {
        let _ = inc_ref(init_count)
        lui.stay(0)
      },
      update: fn(count, msg, _) {
        case msg {
          KeptInc -> lui.stay(count + 1)
        }
      },
      view: fn(_ctx, count, _) {
        html.div([
          html.span([html.text("draft:" <> int.to_string(count))])
            |> html.id("draft-val"),
          html.button([html.text("edit")])
            |> html.id("draft-edit")
            |> html.on_click(KeptInc),
        ])
      },
    )

  let parent =
    lui.simple(
      name: "draft-parent",
      init: fn() { lui.stay(True) },
      update: fn(visible, msg) {
        case msg {
          ToggleVisible -> lui.stay(!visible)
        }
      },
      view: fn(_ctx, visible) {
        html.div([
          html.when(visible, fn() {
            // Only keep alive when user made edits (model > 0)
            component.keep_alive_child_plain(
              draft_child,
              "d1",
              Nil,
              fn(model, _props) { model > 0 },
            )
          }),
        ])
      },
    )

  let p = play.mount(parent, Nil)
  ffi.get_ref(init_count) |> should.equal(1)

  // Model == 0 -> hiding does NOT keep alive, re-showing re-initializes
  play.send(p, ToggleVisible)
  play.query_by_id(p, "draft-val") |> should.equal(None)
  play.send(p, ToggleVisible)
  ffi.get_ref(init_count) |> should.equal(2)

  // Edit (model == 2) -> hiding DOES keep alive, re-showing preserves state!
  let assert Ok(True) = play.click_by_id(p, "draft-edit")
  let assert Ok(True) = play.click_by_id(p, "draft-edit")
  play.send(p, ToggleVisible)
  play.query_by_id(p, "draft-val") |> should.equal(None)

  play.send(p, ToggleVisible)
  ffi.get_ref(init_count) |> should.equal(2)
  let assert Some(val) = play.query_by_id(p, "draft-val")
  test_host.text_content(val) |> should.equal("draft:2")

  play.dispose(p)
}

// =============================================================================
// 6. Head Folding: Title, TitleTemplate, Nested Override & Unmount Cleanup
// =============================================================================

@target(javascript)
type HeadPage {
  RootOnly
  SectionOnly
  SectionWithLeaf
}

@target(javascript)
type HeadParentMsg {
  ShowHeadPage(HeadPage)
  SetRootTitle(String)
}

@target(javascript)
type HeadParentModel {
  HeadParentModel(root_title: String, page: HeadPage)
}

@target(javascript)
pub fn head_folding_title_template_nested_override_and_unmount_cleanup_test() {
  let leaf =
    component.logic(
      name: "head-leaf",
      init: fn(_: Nil) { lui.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { lui.stay(m) },
    )
    |> component.with_head(fn(_, _) {
      [
        Title("Security"),
        Meta("description", "Security desc"),
        HtmlClass("security"),
      ]
    })
    |> component.with_view(fn(_ctx, _, _) { html.span([html.text("leaf")]) })

  let section =
    component.logic(
      name: "head-section",
      init: fn(_show_leaf: Bool) { lui.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { lui.stay(m) },
    )
    |> component.with_head(fn(_, _) {
      [
        Title("Settings"),
        TitleTemplate("%s - Settings"),
        Meta("description", "Settings desc"),
        Lang("de"),
        HtmlClass("settings"),
      ]
    })
    |> component.with_view(fn(_ctx, _, show_leaf) {
      html.div([
        html.when(show_leaf, fn() { lui.child_plain(leaf, "leaf", Nil) }),
      ])
    })

  let root =
    component.logic(
      name: "head-root",
      init: fn(_: Nil) {
        lui.stay(HeadParentModel(root_title: "Home", page: RootOnly))
      },
      update: fn(_ctx, m, msg) {
        case msg {
          ShowHeadPage(pg) -> lui.stay(HeadParentModel(..m, page: pg))
          SetRootTitle(t) -> lui.stay(HeadParentModel(..m, root_title: t))
        }
      },
    )
    |> component.with_head(fn(m, _) {
      [
        Title(m.root_title),
        TitleTemplate("%s | App"),
        Meta("description", "Root desc"),
        Lang("en"),
        HtmlClass("app-shell"),
      ]
    })
    |> component.with_view(fn(_ctx, m, _) {
      html.div([
        case m.page {
          RootOnly -> html.empty()
          SectionOnly -> lui.child_plain(section, "sec", False)
          SectionWithLeaf -> lui.child_plain(section, "sec", True)
        },
      ])
    })

  let p = play.mount(root, Nil)

  // 1) Root only: TitleTemplate must NOT wrap root's own Title
  let h0 = play.head(p)
  h0.title |> should.equal(Some("Home"))
  play.host_head(p) |> should.equal(h0)
  h0.lang |> should.equal(Some("en"))
  meta_content(h0, "description") |> should.equal(Some("Root desc"))
  h0.html_classes |> should.equal(["app-shell"])

  // Updating root's own Title updates resolved head
  play.send(p, SetRootTitle("Welcome"))
  play.head(p).title |> should.equal(Some("Welcome"))

  // 2) Mount Section child: Root's TitleTemplate wraps child's Title; descendant overrides Lang & Meta
  play.send(p, ShowHeadPage(SectionOnly))
  let h1 = play.head(p)
  h1.title |> should.equal(Some("Settings | App"))
  play.host_head(p) |> should.equal(h1)
  h1.lang |> should.equal(Some("de"))
  meta_content(h1, "description") |> should.equal(Some("Settings desc"))
  h1.html_classes |> should.equal(["app-shell", "settings"])

  // 3) Mount Leaf grandchild: nested TitleTemplates fold bottom-up ("%s - Settings" -> "%s | App")
  play.send(p, ShowHeadPage(SectionWithLeaf))
  let h2 = play.head(p)
  h2.title |> should.equal(Some("Security - Settings | App"))
  play.host_head(p) |> should.equal(h2)
  meta_content(h2, "description") |> should.equal(Some("Security desc"))
  h2.html_classes |> should.equal(["app-shell", "settings", "security"])

  // 4) Unmount Leaf grandchild -> reverts cleanly to Section
  play.send(p, ShowHeadPage(SectionOnly))
  let h3 = play.head(p)
  h3.title |> should.equal(Some("Settings | App"))
  play.host_head(p) |> should.equal(h3)
  meta_content(h3, "description") |> should.equal(Some("Settings desc"))
  h3.html_classes |> should.equal(["app-shell", "settings"])

  // 5) Unmount Section child -> reverts cleanly to Root
  play.send(p, ShowHeadPage(RootOnly))
  let h4 = play.head(p)
  h4.title |> should.equal(Some("Welcome"))
  play.host_head(p) |> should.equal(h4)
  h4.lang |> should.equal(Some("en"))
  meta_content(h4, "description") |> should.equal(Some("Root desc"))
  h4.html_classes |> should.equal(["app-shell"])

  play.dispose(p)
}

@target(javascript)
type HeadCleanMsg {
  SetActiveChildren(Bool, Bool)
}

@target(javascript)
pub fn head_unmount_clears_to_empty_and_resolves_sibling_conflicts_test() {
  let child_a =
    component.logic(
      name: "head-a",
      init: fn(_: Nil) { lui.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { lui.stay(m) },
    )
    |> component.with_head(fn(_, _) {
      [Title("Alpha"), Meta("robots", "noindex")]
    })
    |> component.with_view(fn(_ctx, _, _) { html.span([html.text("a")]) })

  let child_b =
    component.logic(
      name: "head-b",
      init: fn(_: Nil) { lui.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { lui.stay(m) },
    )
    |> component.with_head(fn(_, _) { [Title("Beta")] })
    |> component.with_view(fn(_ctx, _, _) { html.span([html.text("b")]) })

  // Root itself contributes NO head entries
  let root =
    lui.simple(
      name: "no-head-root",
      init: fn() { lui.stay(#(True, False)) },
      update: fn(_m, msg) {
        case msg {
          SetActiveChildren(a, b) -> lui.stay(#(a, b))
        }
      },
      view: fn(_ctx, state) {
        let #(show_a, show_b) = state
        html.div([
          html.when(show_a, fn() { lui.child_plain(child_a, "a", Nil) }),
          html.when(show_b, fn() { lui.child_plain(child_b, "b", Nil) }),
        ])
      },
    )

  let p = play.mount(root, Nil)
  play.head(p).title |> should.equal(Some("Alpha"))
  meta_content(play.head(p), "robots") |> should.equal(Some("noindex"))

  // Both siblings mounted with different Titles -> conflict omits title & records conflict
  play.send(p, SetActiveChildren(True, True))
  let conflicted = play.head(p)
  conflicted.title |> should.equal(None)
  list.length(conflicted.conflicts) |> should.equal(1)

  // Unmount child_a -> conflict clears and child_b's Title resolves
  play.send(p, SetActiveChildren(False, True))
  let only_b = play.head(p)
  only_b.title |> should.equal(Some("Beta"))
  only_b.conflicts |> should.equal([])
  meta_content(only_b, "robots") |> should.equal(None)

  // Unmount last head-contributing child -> resets to empty_resolved on host too!
  play.send(p, SetActiveChildren(False, False))
  play.head(p) |> should.equal(head.empty_resolved())
  play.host_head(p) |> should.equal(head.empty_resolved())

  play.dispose(p)
}

// =============================================================================
// 7. Error Boundaries (on_failure + fallback)
// =============================================================================

@target(javascript)
type CrashUpdateChildMsg {
  CrashNow
  SafeInc
}

@target(javascript)
type CrashParentModel {
  CrashParentModel(caught: Option(String), child_key: String, pings: Int)
}

@target(javascript)
type CrashParentMsg {
  ChildFailed(String)
  RemountChild(String)
  ParentPing
}

@target(javascript)
pub fn error_boundary_catches_child_throw_in_update_test() {
  let reported_errors = ffi.new_ref([])
  let sub_stopped = ffi.new_ref(False)
  let cmd_cancelled = ffi.new_ref(False)

  let crashy_child =
    component.logic(
      name: "crash-update-child",
      init: fn(_: Nil) {
        let inflight =
          command.task_cancellable("bg", fn(_resolve, _fail) {
            fn() { ffi.set_ref(cmd_cancelled, True) }
          })
        lui.stay(0) |> lui.run(inflight)
      },
      update: fn(_ctx, count, msg) {
        case msg {
          SafeInc -> lui.stay(count + 1)
          CrashNow -> panic as "boom in update"
        }
      },
    )
    |> component.with_subscriptions(fn(_, _) {
      subscription.make("child-sub", "1", fn(_emit) {
        fn() { ffi.set_ref(sub_stopped, True) }
      })
    })
    |> component.with_view(fn(_ctx, count, _) {
      html.div([
        html.span([html.text("alive:" <> int.to_string(count))])
          |> html.id("child-alive"),
        html.button([html.text("crash")])
          |> html.id("crash-btn")
          |> html.on_click(CrashNow),
      ])
    })

  let parent =
    lui.simple(
      name: "update-boundary-parent",
      init: fn() {
        lui.stay(CrashParentModel(caught: None, child_key: "k1", pings: 0))
      },
      update: fn(m, msg) {
        case msg {
          ChildFailed(err) -> lui.stay(CrashParentModel(..m, caught: Some(err)))
          RemountChild(next_key) ->
            lui.stay(CrashParentModel(..m, caught: None, child_key: next_key))
          ParentPing -> lui.stay(CrashParentModel(..m, pings: m.pings + 1))
        }
      },
      view: fn(_ctx, m) {
        let opts =
          component.child_options(m.child_key)
          |> component.with_fallback(fn(err) {
            html.div([html.text("fallback:" <> err)])
            |> html.id("update-fallback")
          })
          |> component.with_on_failure(fn(err) { Some(ChildFailed(err)) })
        html.div([
          html.span([html.text("before")]) |> html.id("before-sib"),
          lui.child_with(crashy_child, Nil, opts),
          html.span([html.text("after")]) |> html.id("after-sib"),
          html.span([html.text("caught:" <> option.unwrap(m.caught, "none"))])
            |> html.id("parent-caught"),
        ])
        |> html.id("boundary-root")
      },
    )

  let mount_opts =
    renderer.default_mount_options()
    |> renderer.with_on_error(fn(path, phase, err) {
      push_log(reported_errors, #(path, phase, err))
    })

  let p = play.mount_with(parent, Nil, mount_opts)
  let assert Some(alive) = play.query_by_id(p, "child-alive")
  test_host.text_content(alive) |> should.equal("alive:0")
  ffi.get_ref(sub_stopped) |> should.be_false
  ffi.get_ref(cmd_cancelled) |> should.be_false

  // Trigger panic inside child's update
  let assert Ok(True) = play.click_by_id(p, "crash-btn")

  // 1) Old child DOM is removed and fallback renders cleanly between siblings
  play.query_by_id(p, "child-alive") |> should.equal(None)
  play.query_by_id(p, "crash-btn") |> should.equal(None)
  let assert Some(fb) = play.query_by_id(p, "update-fallback")
  string.contains(test_host.text_content(fb), "boom in update")
  |> should.be_true

  let assert Some(root_div) = play.query_by_id(p, "boundary-root")
  let child_ids =
    test_host.get_children(root_div)
    |> list.filter_map(fn(n) {
      option.to_result(test_host.get_attr(n, "id"), Nil)
    })
  child_ids
  |> should.equal([
    "before-sib", "update-fallback", "after-sib", "parent-caught",
  ])

  // 2) on_failure notified parent synchronously in same flush
  let assert Ok(m_crash) = play.model(p)
  let assert Some(caught_err) = m_crash.caught
  string.contains(caught_err, "boom in update") |> should.be_true
  let assert Some(status) = play.query_by_id(p, "parent-caught")
  string.contains(test_host.text_content(status), "boom in update")
  |> should.be_true

  // 3) Failed child's active subscription & command were cleaned up
  ffi.get_ref(sub_stopped) |> should.be_true
  ffi.get_ref(cmd_cancelled) |> should.be_true

  // 4) on_error hook observed phase "update"
  let assert [#(_path, phase, reported_err)] = ffi.get_ref(reported_errors)
  phase |> should.equal("update")
  string.contains(reported_err, "boom in update") |> should.be_true

  // 5) Parent remains completely operational and can remount child cleanly with a new key
  play.send(p, ParentPing)
  let assert Ok(m_ping) = play.model(p)
  m_ping.pings |> should.equal(1)
  play.send(p, RemountChild("k2"))
  let assert Some(recovered) = play.query_by_id(p, "child-alive")
  test_host.text_content(recovered) |> should.equal("alive:0")
  play.query_by_id(p, "update-fallback") |> should.equal(None)

  play.dispose(p)
}

@target(javascript)
type ViewCrashParentModel {
  ViewCrashParentModel(should_crash: Bool, caught: Option(String))
}

@target(javascript)
type ViewCrashParentMsg {
  TriggerViewCrash
  ViewCrashReported(String)
}

@target(javascript)
pub fn error_boundary_catches_child_throw_in_view_initial_and_rerender_test() {
  let reported_phases = ffi.new_ref([])

  let view_crash_child =
    lui.component(
      name: "crash-view-child",
      init: fn(_: Bool) { lui.stay(Nil) },
      update: fn(m, _msg: Nil, _) { lui.stay(m) },
      view: fn(_ctx, _, should_crash) {
        case should_crash {
          True -> panic as "boom in view"
          False -> html.span([html.text("healthy-view")]) |> html.id("healthy")
        }
      },
    )

  let make_parent = fn(initial_crash: Bool) {
    lui.simple(
      name: "view-boundary-parent",
      init: fn() {
        lui.stay(ViewCrashParentModel(should_crash: initial_crash, caught: None))
      },
      update: fn(m, msg) {
        case msg {
          TriggerViewCrash ->
            lui.stay(ViewCrashParentModel(..m, should_crash: True))
          ViewCrashReported(err) ->
            lui.stay(ViewCrashParentModel(..m, caught: Some(err)))
        }
      },
      view: fn(_ctx, m) {
        let opts =
          component.child_options("vc")
          |> component.with_fallback(fn(err) {
            html.div([html.text("view-fallback:" <> err)])
            |> html.id("view-fallback")
          })
          |> component.with_on_failure(fn(err) { Some(ViewCrashReported(err)) })
        html.div([
          html.span([html.text("left")]) |> html.id("left"),
          lui.child_with(view_crash_child, m.should_crash, opts),
          html.span([html.text("right")]) |> html.id("right"),
        ])
        |> html.id("view-boundary-root")
      },
    )
  }

  let mount_opts =
    renderer.default_mount_options()
    |> renderer.with_on_error(fn(_path, phase, _err) {
      push_log(reported_phases, phase)
    })

  // Case A: child throws during INITIAL view mount
  let p_init = play.mount_with(make_parent(True), Nil, mount_opts)
  let assert Some(fb_init) = play.query_by_id(p_init, "view-fallback")
  string.contains(test_host.text_content(fb_init), "boom in view")
  |> should.be_true
  let assert Ok(m_init) = play.model(p_init)
  let assert Some(caught_init) = m_init.caught
  string.contains(caught_init, "boom in view") |> should.be_true
  ffi.get_ref(reported_phases) |> should.equal(["view"])
  play.dispose(p_init)

  // Case B: child mounts cleanly, then throws during a subsequent view re-render
  ffi.set_ref(reported_phases, [])
  let p_re = play.mount_with(make_parent(False), Nil, mount_opts)
  let assert Some(ok_node) = play.query_by_id(p_re, "healthy")
  test_host.text_content(ok_node) |> should.equal("healthy-view")
  let assert Ok(m_re0) = play.model(p_re)
  m_re0.caught |> should.equal(None)

  play.send(p_re, TriggerViewCrash)

  play.query_by_id(p_re, "healthy") |> should.equal(None)
  let assert Some(fb_re) = play.query_by_id(p_re, "view-fallback")
  string.contains(test_host.text_content(fb_re), "boom in view")
  |> should.be_true
  let assert Ok(m_re1) = play.model(p_re)
  let assert Some(caught_re) = m_re1.caught
  string.contains(caught_re, "boom in view") |> should.be_true
  ffi.get_ref(reported_phases) |> should.equal(["view"])

  // Sibling DOM order around the fallback remains exact
  let assert Some(root_el) = play.query_by_id(p_re, "view-boundary-root")
  let ids =
    test_host.get_children(root_el)
    |> list.filter_map(fn(n) {
      option.to_result(test_host.get_attr(n, "id"), Nil)
    })
  ids |> should.equal(["left", "view-fallback", "right"])

  play.dispose(p_re)
}

// =============================================================================
// 8. Command Modes, Subscription Diffing, and Mount Lifecycle
// =============================================================================

@target(javascript)
type CmdTestMsg {
  IssueCmd(String)
  CmdDone(String)
  InterruptSearch
}

@target(javascript)
type PendingTaskHandle {
  PendingTaskHandle(tag: String, resolve: fn() -> Nil)
}

@target(javascript)
pub fn command_concurrent_mode_runs_all_in_parallel_test() {
  let started = ffi.new_ref([])
  let handles = ffi.new_ref([])

  let comp =
    lui.simple(
      name: "cmd-concurrent",
      init: fn() { lui.stay([]) },
      update: fn(results, msg) {
        case msg {
          IssueCmd(tag) -> {
            let cmd =
              command.task_cancellable("fetch", fn(resolve, _fail) {
                push_log(started, tag)
                push_log(
                  handles,
                  PendingTaskHandle(tag: tag, resolve: fn() {
                    resolve(Some(CmdDone(tag)))
                  }),
                )
                fn() { Nil }
              })
              |> command.with_mode(command.Concurrent)
            lui.stay(results) |> lui.run(cmd)
          }
          CmdDone(tag) -> lui.stay(list.append(results, [tag]))
          InterruptSearch -> lui.stay(results)
        }
      },
      view: fn(ctx, results) {
        let running = case view.is_running(ctx, "fetch") {
          True -> "true"
          False -> "false"
        }
        html.div([
          html.span([html.text("running:" <> running)]) |> html.id("running"),
          html.span([html.text(string.join(results, ","))])
            |> html.id("results"),
        ])
      },
    )

  let p = play.mount(comp, Nil)
  play.send(p, IssueCmd("a"))
  play.send(p, IssueCmd("b"))
  play.send(p, IssueCmd("c"))

  // All 3 tasks started immediately in parallel
  ffi.get_ref(started) |> should.equal(["a", "b", "c"])
  list.length(play.pending_commands(p)) |> should.equal(3)
  let assert Some(run_el) = play.query_by_id(p, "running")
  test_host.text_content(run_el) |> should.equal("running:true")

  // Resolve out of order: b, then c, then a
  let assert [ha, hb, hc] = ffi.get_ref(handles)
  hb.resolve()
  play.flush(p)
  hc.resolve()
  play.flush(p)
  ha.resolve()
  play.flush(p)

  play.model(p) |> should.equal(Ok(["b", "c", "a"]))
  play.pending_commands(p) |> should.equal([])
  let assert Some(run_after) = play.query_by_id(p, "running")
  test_host.text_content(run_after) |> should.equal("running:false")

  play.dispose(p)
}

@target(javascript)
pub fn command_queue_mode_executes_strictly_fifo_test() {
  let started = ffi.new_ref([])
  let handles = ffi.new_ref([])

  let comp =
    lui.simple(
      name: "cmd-queue",
      init: fn() { lui.stay([]) },
      update: fn(results, msg) {
        case msg {
          IssueCmd(tag) -> {
            let cmd =
              command.task_cancellable("save", fn(resolve, _fail) {
                push_log(started, tag)
                push_log(
                  handles,
                  PendingTaskHandle(tag: tag, resolve: fn() {
                    resolve(Some(CmdDone(tag)))
                  }),
                )
                fn() { Nil }
              })
              |> command.with_mode(command.Queue("doc"))
            lui.stay(results) |> lui.run(cmd)
          }
          CmdDone(tag) -> lui.stay(list.append(results, [tag]))
          InterruptSearch -> lui.stay(results)
        }
      },
      view: fn(ctx, _results) {
        let running = case view.is_running_group(ctx, "save", "doc") {
          True -> "true"
          False -> "false"
        }
        html.span([html.text("queued-running:" <> running)])
        |> html.id("q-running")
      },
    )

  let p = play.mount(comp, Nil)
  play.send(p, IssueCmd("1"))
  play.send(p, IssueCmd("2"))
  play.send(p, IssueCmd("3"))

  // Only first task started; tasks 2 & 3 remain queued
  ffi.get_ref(started) |> should.equal(["1"])
  let pending = play.pending_commands(p)
  list.length(pending) |> should.equal(3)
  list.map(pending, fn(info) { info.status })
  |> should.equal(["running", "queued", "queued"])
  let assert Some(qr) = play.query_by_id(p, "q-running")
  test_host.text_content(qr) |> should.equal("queued-running:true")

  // Completing task 1 automatically starts task 2 (not task 3)
  let assert [h1] = ffi.get_ref(handles)
  h1.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok(["1"]))
  ffi.get_ref(started) |> should.equal(["1", "2"])

  // Completing task 2 starts task 3
  let assert [_, h2] = ffi.get_ref(handles)
  h2.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok(["1", "2"]))
  ffi.get_ref(started) |> should.equal(["1", "2", "3"])

  // Completing task 3 drains the queue completely
  let assert [_, _, h3] = ffi.get_ref(handles)
  h3.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok(["1", "2", "3"]))
  play.pending_commands(p) |> should.equal([])
  let assert Some(qr_done) = play.query_by_id(p, "q-running")
  test_host.text_content(qr_done) |> should.equal("queued-running:false")

  play.dispose(p)
}

@target(javascript)
pub fn command_switch_mode_cancels_previous_and_ignores_stale_resolve_test() {
  let started = ffi.new_ref([])
  let cancelled = ffi.new_ref([])
  let handles = ffi.new_ref([])

  let comp =
    lui.simple(
      name: "cmd-switch",
      init: fn() { lui.stay([]) },
      update: fn(results, msg) {
        case msg {
          IssueCmd(tag) -> {
            let cmd =
              command.task_cancellable("search", fn(resolve, _fail) {
                push_log(started, tag)
                push_log(
                  handles,
                  PendingTaskHandle(tag: tag, resolve: fn() {
                    resolve(Some(CmdDone(tag)))
                  }),
                )
                fn() { push_log(cancelled, tag) }
              })
              |> command.with_mode(command.Switch("box"))
            lui.stay(results) |> lui.run(cmd)
          }
          CmdDone(tag) -> lui.stay(list.append(results, [tag]))
          InterruptSearch ->
            lui.stay(results)
            |> lui.run(command.interrupt_group("search", "box"))
        }
      },
      view: fn(_ctx, results) {
        html.span([html.text(string.join(results, ","))])
      },
    )

  let p = play.mount(comp, Nil)
  play.send(p, IssueCmd("q1"))
  ffi.get_ref(started) |> should.equal(["q1"])
  ffi.get_ref(cancelled) |> should.equal([])

  // Issuing q2 under Switch("box") immediately cancels q1 and starts q2
  play.send(p, IssueCmd("q2"))
  ffi.get_ref(started) |> should.equal(["q1", "q2"])
  ffi.get_ref(cancelled) |> should.equal(["q1"])

  // Late resolve of cancelled q1 MUST be ignored
  let assert [h1, h2] = ffi.get_ref(handles)
  h1.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok([]))

  // Resolving latest q2 delivers its message
  h2.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok(["q2"]))

  // Explicit interrupt_group cancels active q3 and ignores its stale resolve
  play.send(p, IssueCmd("q3"))
  play.send(p, InterruptSearch)
  ffi.get_ref(cancelled) |> should.equal(["q1", "q3"])
  let assert [_, _, h3] = ffi.get_ref(handles)
  h3.resolve()
  play.flush(p)
  play.model(p) |> should.equal(Ok(["q2"]))

  play.dispose(p)
}

@target(javascript)
type UnmountCmdChildMsg {
  TaskResult(String)
  StreamChunk(String)
}

@target(javascript)
type UnmountCmdParentMsg {
  UnmountChild
}

@target(javascript)
pub fn command_unmount_cancels_active_task_and_stream_test() {
  let task_cancelled = ffi.new_ref(False)
  let stream_cancelled = ffi.new_ref(False)
  let task_resolve_ref = ffi.new_ref(fn() { Nil })
  let stream_emit_ref = ffi.new_ref(fn(_s: String) { Nil })
  let stream_done_ref = ffi.new_ref(fn() { Nil })
  let child_received = ffi.new_ref([])

  let worker_child =
    lui.component(
      name: "cmd-worker",
      init: fn(_: Nil) {
        let t =
          command.task_cancellable("slow-task", fn(resolve, _fail) {
            ffi.set_ref(task_resolve_ref, fn() {
              resolve(Some(TaskResult("late-task")))
            })
            fn() { ffi.set_ref(task_cancelled, True) }
          })
        let s =
          command.stream("live-stream", fn(emit, done, _fail) {
            ffi.set_ref(stream_emit_ref, fn(chunk) { emit(StreamChunk(chunk)) })
            ffi.set_ref(stream_done_ref, done)
            fn() { ffi.set_ref(stream_cancelled, True) }
          })
        lui.stay([]) |> lui.run(command.batch([t, s]))
      },
      update: fn(items, msg, _) {
        case msg {
          TaskResult(v) -> {
            push_log(child_received, v)
            lui.stay(list.append(items, [v]))
          }
          StreamChunk(c) -> {
            push_log(child_received, c)
            lui.stay(list.append(items, [c]))
          }
        }
      },
      view: fn(_ctx, items, _) {
        html.span([html.text(string.join(items, ","))]) |> html.id("worker-out")
      },
    )

  let parent =
    lui.simple(
      name: "unmount-cmd-parent",
      init: fn() { lui.stay(True) },
      update: fn(_mounted, msg) {
        case msg {
          UnmountChild -> lui.stay(False)
        }
      },
      view: fn(_ctx, show_worker) {
        html.div([
          html.when(show_worker, fn() {
            lui.child_plain(worker_child, "w1", Nil)
          }),
        ])
      },
    )

  let p = play.mount(parent, Nil)
  ffi.get_ref(task_cancelled) |> should.be_false
  ffi.get_ref(stream_cancelled) |> should.be_false

  // Stream delivers while mounted
  ffi.get_ref(stream_emit_ref)("chunk1")
  play.flush(p)
  ffi.get_ref(child_received) |> should.equal(["chunk1"])
  let assert Some(out) = play.query_by_id(p, "worker-out")
  test_host.text_content(out) |> should.equal("chunk1")

  // Unmount child -> BOTH active commands are cancelled immediately
  play.send(p, UnmountChild)
  ffi.get_ref(task_cancelled) |> should.be_true
  ffi.get_ref(stream_cancelled) |> should.be_true
  play.pending_commands(p) |> should.equal([])

  // Late task resolve & stream emit/done after unmount are safely ignored
  ffi.get_ref(task_resolve_ref)()
  ffi.get_ref(stream_emit_ref)("chunk2-stale")
  ffi.get_ref(stream_done_ref)()
  play.flush(p)
  ffi.get_ref(child_received) |> should.equal(["chunk1"])

  play.dispose(p)
}

@target(javascript)
type SubModel {
  SubModel(
    room: String,
    prefix: String,
    extra_on: Bool,
    multiplier: Int,
    messages: List(String),
    direct_values: List(Int),
  )
}

@target(javascript)
type SubMsg {
  ChangeRoom(String)
  ChangePrefix(String)
  SetExtra(Bool)
  SetMultiplier(Int)
  GotRoomMsg(String)
  GotExtraMsg(String)
  GotDirectVal(Int)
}

@target(javascript)
pub fn subscription_lifecycle_diffing_teardown_before_start_and_direct_test() {
  let events = ffi.new_ref([])
  let room_emitters = ffi.new_ref(dict.new())
  let direct_trigger = ffi.new_ref(fn(_n: Int) { Nil })

  let comp =
    component.logic(
      name: "sub-lifecycle",
      init: fn(_: Nil) {
        lui.stay(
          SubModel(
            room: "a",
            prefix: "p1",
            extra_on: False,
            multiplier: 2,
            messages: [],
            direct_values: [],
          ),
        )
      },
      update: fn(_ctx, m, msg) {
        case msg {
          ChangeRoom(r) -> lui.stay(SubModel(..m, room: r))
          ChangePrefix(pr) -> lui.stay(SubModel(..m, prefix: pr))
          SetExtra(on) -> lui.stay(SubModel(..m, extra_on: on))
          SetMultiplier(k) -> lui.stay(SubModel(..m, multiplier: k))
          GotRoomMsg(s) ->
            lui.stay(SubModel(..m, messages: list.append(m.messages, [s])))
          GotExtraMsg(s) ->
            lui.stay(SubModel(..m, messages: list.append(m.messages, [s])))
          GotDirectVal(v) ->
            lui.stay(
              SubModel(..m, direct_values: list.append(m.direct_values, [v])),
            )
        }
      },
    )
    |> component.with_subscriptions({
      let room_key: subscription.SubKey(String) = subscription.sub_key("room")
      let extra_key: subscription.SubKey(String) = subscription.sub_key("extra")
      let direct_key: subscription.DirectKey(Int, SubMsg) =
        subscription.direct_key("direct")
      fn(m: SubModel, _) {
        let room_name = m.room
        let current_prefix = m.prefix
        let room_sub =
          subscription.make_keyed(
            room_key,
            subscription.key_of("room", [subscription.StrDep(room_name)]),
            fn(emit) {
              push_log(events, "start:room:" <> room_name)
              ffi.set_ref(
                room_emitters,
                dict.insert(ffi.get_ref(room_emitters), room_name, emit),
              )
              fn() { push_log(events, "stop:room:" <> room_name) }
            },
          )
          |> subscription.map(fn(raw) {
            GotRoomMsg(current_prefix <> ":" <> raw)
          })

        let extra_sub = case m.extra_on {
          False -> subscription.none()
          True ->
            subscription.make_keyed(extra_key, "v1", fn(_emit) {
              push_log(events, "start:extra")
              fn() { push_log(events, "stop:extra") }
            })
            |> subscription.map(GotExtraMsg)
        }

        let direct_sub =
          subscription.direct(
            direct_key,
            "stable",
            m.multiplier,
            fn(get_state, emit) {
              push_log(events, "start:direct")
              ffi.set_ref(direct_trigger, fn(n) {
                emit(GotDirectVal(n * get_state()))
              })
              fn() { push_log(events, "stop:direct") }
            },
          )

        subscription.batch([room_sub, extra_sub, direct_sub])
      }
    })
    |> component.with_view(fn(_ctx, m, _) {
      html.div([html.text(string.join(m.messages, ","))])
    })

  let p = play.mount(comp, Nil)
  ffi.get_ref(events) |> should.equal(["start:room:a", "start:direct"])

  // Emit on room "a" and direct sub
  let assert Ok(emit_a) = dict.get(ffi.get_ref(room_emitters), "a")
  emit_a("hi")
  ffi.get_ref(direct_trigger)(5)
  play.flush(p)
  let assert Ok(sub_m1) = play.model(p)
  sub_m1.messages |> should.equal(["p1:hi"])
  sub_m1.direct_values |> should.equal([10])

  // Change unrelated prefix & direct multiplier while keys stay unchanged:
  // ZERO restarts, yet subscription.map closure & direct get_state() stay fresh!
  play.send(p, ChangePrefix("p2"))
  play.send(p, SetMultiplier(10))
  ffi.get_ref(events) |> should.equal(["start:room:a", "start:direct"])

  emit_a("yo")
  ffi.get_ref(direct_trigger)(5)
  play.flush(p)
  let assert Ok(sub_m2) = play.model(p)
  sub_m2.messages |> should.equal(["p1:hi", "p2:yo"])
  sub_m2.direct_values |> should.equal([10, 50])

  // Add optional "extra" subscription -> only "extra" starts
  play.send(p, SetExtra(True))
  ffi.get_ref(events)
  |> should.equal(["start:room:a", "start:direct", "start:extra"])

  // Change room dep ("a" -> "b") -> strict teardown-before-start!
  play.send(p, ChangeRoom("b"))
  ffi.get_ref(events)
  |> should.equal([
    "start:room:a", "start:direct", "start:extra", "stop:room:a", "start:room:b",
  ])

  // Stale room "a" emitter is ignored; new room "b" emitter delivers with fresh prefix "p2"
  emit_a("stale")
  let assert Ok(emit_b) = dict.get(ffi.get_ref(room_emitters), "b")
  emit_b("fresh")
  play.flush(p)
  let assert Ok(sub_m3) = play.model(p)
  sub_m3.messages |> should.equal(["p1:hi", "p2:yo", "p2:fresh"])

  // Remove "extra" -> only "extra" stops
  play.send(p, SetExtra(False))
  ffi.get_ref(events)
  |> should.equal([
    "start:room:a", "start:direct", "start:extra", "stop:room:a", "start:room:b",
    "stop:extra",
  ])

  // Dispose tears down all remaining subscriptions and ignores late emissions
  play.dispose(p)
  let final_events = ffi.get_ref(events)
  list.contains(final_events, "stop:room:b") |> should.be_true
  list.contains(final_events, "stop:direct") |> should.be_true
  emit_b("after-dispose")
  let assert Ok(sub_m4) = play.model(p)
  sub_m4.messages |> should.equal(["p1:hi", "p2:yo", "p2:fresh"])
}

@target(javascript)
type MountSimpleModel {
  MountSimpleModel(
    args_key: String,
    attach: Bool,
    tick: Int,
    tag: String,
    dispatched: List(String),
  )
}

@target(javascript)
type MountSimpleMsg {
  SetMountArgs(String)
  SetMountAttached(Bool)
  BumpMountTick
  SetMountTag(String)
  FromMount(String)
}

@target(javascript)
pub fn mount_simple_lifecycle_args_diff_map_and_cleanup_test() {
  let log = ffi.new_ref([])
  let seen_node_id = ffi.new_ref(-1)
  let commit_at_start = ffi.new_ref(-1)
  let saved_dispatch = ffi.new_ref(fn(_s: String) { Nil })
  let tree_ref = ffi.new_ref(None)

  let widget_key: mount.MountKey(String) = mount.mount_key("widget")

  let comp =
    lui.simple(
      name: "mount-simple",
      init: fn() {
        lui.stay(
          MountSimpleModel(
            args_key: "v1",
            attach: True,
            tick: 0,
            tag: "t1",
            dispatched: [],
          ),
        )
      },
      update: fn(m, msg) {
        case msg {
          SetMountArgs(k) -> lui.stay(MountSimpleModel(..m, args_key: k))
          SetMountAttached(b) -> lui.stay(MountSimpleModel(..m, attach: b))
          BumpMountTick -> lui.stay(MountSimpleModel(..m, tick: m.tick + 1))
          SetMountTag(t) -> lui.stay(MountSimpleModel(..m, tag: t))
          FromMount(s) ->
            lui.stay(
              MountSimpleModel(..m, dispatched: list.append(m.dispatched, [s])),
            )
        }
      },
      view: fn(_ctx, m) {
        let base =
          html.div([html.text("tick:" <> int.to_string(m.tick))])
          |> html.id("mount-target")
        case m.attach {
          False -> base
          True -> {
            let k = m.args_key
            let current_tag = m.tag
            let hook =
              mount.make_keyed(widget_key, k, fn(host_node, dispatch) {
                let assert Ok(tn) = test_host.to_test_node(host_node)
                ffi.set_ref(seen_node_id, test_host.node_id(tn))
                case ffi.get_ref(tree_ref) {
                  Some(tr) ->
                    ffi.set_ref(commit_at_start, test_host.commits(tr))
                  None -> Nil
                }
                ffi.set_ref(saved_dispatch, dispatch)
                push_log(log, "start:" <> k)
                fn() { push_log(log, "cleanup:" <> k) }
              })
              |> mount.map(fn(raw) { FromMount(current_tag <> ":" <> raw) })
            base |> html.on_mount(hook)
          }
        }
      },
    )

  let #(host, tree) = test_host.make_test_host()
  ffi.set_ref(tree_ref, Some(tree))
  let p =
    play.mount_on_host(host, tree, comp, Nil, renderer.default_mount_options())

  // Received exact mounted TestNode and executed post-commit (commits == 1)
  let assert Some(target) = test_host.query_by_id(tree.root, "mount-target")
  ffi.get_ref(seen_node_id) |> should.equal(test_host.node_id(target))
  ffi.get_ref(commit_at_start) |> should.equal(1)
  ffi.get_ref(log) |> should.equal(["start:v1"])

  // Unrelated re-render with unchanged args_key keeps mount alive (no restart)
  play.send(p, BumpMountTick)
  ffi.get_ref(log) |> should.equal(["start:v1"])

  // Updating mount.map closure (via `tag`) does NOT restart mount, yet dispatches fresh tag!
  play.send(p, SetMountTag("t2"))
  ffi.get_ref(log) |> should.equal(["start:v1"])
  ffi.get_ref(saved_dispatch)("ping")
  play.flush(p)
  let assert Ok(model1) = play.model(p)
  model1.dispatched |> should.equal(["t2:ping"])

  // Changing args_key tears down v1 BEFORE starting v2
  play.send(p, SetMountArgs("v2"))
  ffi.get_ref(log) |> should.equal(["start:v1", "cleanup:v1", "start:v2"])

  // Removing on_mount hook runs cleanup
  play.send(p, SetMountAttached(False))
  ffi.get_ref(log)
  |> should.equal(["start:v1", "cleanup:v1", "start:v2", "cleanup:v2"])

  play.dispose(p)
}

@target(javascript)
type LiveMountModel {
  LiveMountModel(args_key: String, show: Bool, tick: Int)
}

@target(javascript)
type LiveMountMsg {
  SetLiveArgs(String)
  HideLiveEl
  BumpLiveTick
}

@target(javascript)
pub fn mount_live_updates_in_place_and_cleans_up_on_unmount_test() {
  let log = ffi.new_ref([])

  let comp =
    lui.simple(
      name: "mount-live",
      init: fn() {
        lui.stay(LiveMountModel(args_key: "a", show: True, tick: 0))
      },
      update: fn(m, msg) {
        case msg {
          SetLiveArgs(k) -> lui.stay(LiveMountModel(..m, args_key: k))
          HideLiveEl -> lui.stay(LiveMountModel(..m, show: False))
          BumpLiveTick -> lui.stay(LiveMountModel(..m, tick: m.tick + 1))
        }
      },
      view: fn(_ctx, m) {
        html.div([
          html.when(m.show, fn() {
            html.div([html.text("live:" <> int.to_string(m.tick))])
            |> html.on_mount(
              mount.make_live("chart", m.args_key, fn(_node, _dispatch) {
                push_log(log, "start")
                #(fn(next_args) { push_log(log, "update:" <> next_args) }, fn() {
                  push_log(log, "cleanup")
                })
              }),
            )
          }),
        ])
      },
    )

  let p = play.mount(comp, Nil)
  ffi.get_ref(log) |> should.equal(["start"])

  // Same args_key re-render -> no update, no restart
  play.send(p, BumpLiveTick)
  ffi.get_ref(log) |> should.equal(["start"])

  // Changing args_key invokes on_update in place without cleanup/restart!
  play.send(p, SetLiveArgs("b"))
  play.send(p, SetLiveArgs("c"))
  ffi.get_ref(log) |> should.equal(["start", "update:b", "update:c"])

  // Unmounting element runs cleanup once
  play.send(p, HideLiveEl)
  ffi.get_ref(log)
  |> should.equal(["start", "update:b", "update:c", "cleanup"])

  play.dispose(p)
}

@target(javascript)
type BeforeCommitMsg {
  MeasuredSync
}

@target(javascript)
pub fn mount_before_commit_runs_pre_commit_and_folds_state_into_same_frame_test() {
  let commits_seen_inside = ffi.new_ref(-1)
  let tree_ref = ffi.new_ref(None)

  let comp =
    lui.simple(
      name: "before-commit-mount",
      init: fn() { lui.stay(False) },
      update: fn(_measured, msg) {
        case msg {
          MeasuredSync -> lui.stay(True)
        }
      },
      view: fn(_ctx, measured) {
        let label = case measured {
          True -> "measured:true"
          False -> "measured:false"
        }
        html.div([html.text(label)])
        |> html.id("bc-el")
        |> html.on_mount(
          mount.make("measure", "once", fn(_node, dispatch) {
            case ffi.get_ref(tree_ref) {
              Some(tr) ->
                ffi.set_ref(commits_seen_inside, test_host.commits(tr))
              None -> Nil
            }
            dispatch(MeasuredSync)
            fn() { Nil }
          })
          |> mount.before_commit,
        )
      },
    )

  let #(host, tree) = test_host.make_test_host()
  ffi.set_ref(tree_ref, Some(tree))
  let p =
    play.mount_on_host(host, tree, comp, Nil, renderer.default_mount_options())

  // Ran strictly BEFORE host.commit() (commits was 0 inside run)
  ffi.get_ref(commits_seen_inside) |> should.equal(0)

  // Synchronous dispatch inside before_commit folded into the EXACT SAME initial commit (total commits == 1)!
  test_host.commits(tree) |> should.equal(1)
  let assert Some(el) = test_host.query_by_id(tree.root, "bc-el")
  test_host.text_content(el) |> should.equal("measured:true")

  play.dispose(p)
}

@internal
pub type JsOnlyTarget
