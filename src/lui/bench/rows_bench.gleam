import gleam/int
import gleam/list
import gleam/option.{Some}
import lui/component.{type Component}
import lui/head
import lui/html
import lui/html/browser_host.{type DomNode}
import lui/html/hydrate
import lui/html/server.{type SsrResult}
import lui/internal/ffi.{type Erased, type Vec}
import lui/renderer.{type MountedRoot}
import lui/step.{type Step}
import lui/view.{type Node}

// =============================================================================
// Domain Model & Messages (exact mirror of @effect/ui benchmark/rows)
// =============================================================================

pub type Row {
  Row(id: Int, label: String)
}

pub type Model {
  Model(rows: List(Row), selected: Int, next_id: Int, seed: Int)
}

pub type Msg {
  Run(count: Int)
  Add(count: Int)
  Update
  Clear
  Swap
  Select(id: Int)
  Remove(id: Int)
}

pub type RowMsg {
  RowSelect
  RowRemove
}

pub type RowProps {
  RowProps(row: Row, selected: Bool)
}

// =============================================================================
// Deterministic PRNG & Label Tables (exact mirror of harness.ts)
// =============================================================================

fn next_random(seed: Int, max: Int) -> #(Int, Int) {
  let next_seed = { seed * 1_103_515_245 + 12_345 } % 2_147_483_648
  #(next_seed, next_seed % max)
}

fn adjective(index: Int) -> String {
  case index {
    0 -> "pretty"
    1 -> "large"
    2 -> "big"
    3 -> "small"
    4 -> "tall"
    5 -> "short"
    6 -> "long"
    7 -> "handsome"
    8 -> "plain"
    9 -> "quaint"
    10 -> "clean"
    11 -> "elegant"
    12 -> "easy"
    13 -> "angry"
    14 -> "crazy"
    15 -> "helpful"
    16 -> "mushy"
    17 -> "odd"
    18 -> "unsightly"
    19 -> "adorable"
    20 -> "important"
    21 -> "inexpensive"
    22 -> "cheap"
    23 -> "expensive"
    _ -> "fancy"
  }
}

fn colour(index: Int) -> String {
  case index {
    0 -> "red"
    1 -> "yellow"
    2 -> "blue"
    3 -> "green"
    4 -> "pink"
    5 -> "brown"
    6 -> "purple"
    7 -> "brown"
    8 -> "white"
    9 -> "black"
    _ -> "orange"
  }
}

fn noun(index: Int) -> String {
  case index {
    0 -> "table"
    1 -> "chair"
    2 -> "house"
    3 -> "bbq"
    4 -> "desk"
    5 -> "car"
    6 -> "pony"
    7 -> "cookie"
    8 -> "sandwich"
    9 -> "burger"
    10 -> "pizza"
    11 -> "mouse"
    _ -> "keyboard"
  }
}

pub fn build_rows(from: Int, count: Int, seed: Int) -> #(List(Row), Int) {
  build_rows_loop(from, 0, count, seed, [])
}

fn build_rows_loop(
  from: Int,
  i: Int,
  count: Int,
  seed: Int,
  acc: List(Row),
) -> #(List(Row), Int) {
  case i >= count {
    True -> #(list.reverse(acc), seed)
    False -> {
      let #(s1, adj_i) = next_random(seed, 25)
      let #(s2, col_i) = next_random(s1, 11)
      let #(s3, noun_i) = next_random(s2, 13)
      let label =
        adjective(adj_i) <> " " <> colour(col_i) <> " " <> noun(noun_i)
      let row = Row(id: from + i, label: label)
      build_rows_loop(from, i + 1, count, s3, [row, ..acc])
    }
  }
}

// =============================================================================
// State Transitions (exact mirror of harness.ts)
// =============================================================================

pub fn init_model() -> Model {
  Model(rows: [], selected: 0, next_id: 1, seed: 1)
}

pub fn update_model(model: Model, msg: Msg) -> Model {
  case msg {
    Run(count) -> {
      let #(rows, next_seed) = build_rows(model.next_id, count, model.seed)
      Model(
        rows: rows,
        selected: 0,
        next_id: model.next_id + count,
        seed: next_seed,
      )
    }

    Add(count) -> {
      let #(extra, next_seed) = build_rows(model.next_id, count, model.seed)
      Model(
        ..model,
        rows: list.append(model.rows, extra),
        next_id: model.next_id + count,
        seed: next_seed,
      )
    }

    Update -> Model(..model, rows: update_every_10th(model.rows))

    Clear -> Model(..model, rows: [], selected: 0)

    Swap ->
      case swap_rows(model.rows) {
        Ok(rows) -> Model(..model, rows: rows)
        Error(Nil) -> model
      }

    Select(id) -> Model(..model, selected: id)

    Remove(id) ->
      Model(..model, rows: list.filter(model.rows, fn(row) { row.id != id }))
  }
}

fn update_every_10th(rows: List(Row)) -> List(Row) {
  update_every_10th_loop(rows, 0, [])
  |> list.reverse
}

fn update_every_10th_loop(
  rows: List(Row),
  idx: Int,
  acc: List(Row),
) -> List(Row) {
  case rows {
    [] -> acc
    [row, ..rest] -> {
      let next_row = case idx % 10 == 0 {
        True -> Row(id: row.id, label: row.label <> " !!!")
        False -> row
      }
      update_every_10th_loop(rest, idx + 1, [next_row, ..acc])
    }
  }
}

/// Swap index 1 and index 998 in O(999) while preserving every `Row` reference.
fn swap_rows(rows: List(Row)) -> Result(List(Row), Nil) {
  case rows {
    [r0, r1, ..rest] ->
      case split_middle(rest, 996, []) {
        Ok(#(rev_middle, r998, tail)) -> {
          let after_r998 = prepend_reversed(rev_middle, [r1, ..tail])
          Ok([r0, r998, ..after_r998])
        }
        Error(Nil) -> Error(Nil)
      }
    _ -> Error(Nil)
  }
}

fn split_middle(
  rows: List(Row),
  remaining: Int,
  acc: List(Row),
) -> Result(#(List(Row), Row, List(Row)), Nil) {
  case remaining == 0 {
    True ->
      case rows {
        [target, ..tail] -> Ok(#(acc, target, tail))
        [] -> Error(Nil)
      }
    False ->
      case rows {
        [head, ..rest] -> split_middle(rest, remaining - 1, [head, ..acc])
        [] -> Error(Nil)
      }
  }
}

fn prepend_reversed(rev: List(a), tail: List(a)) -> List(a) {
  case rev {
    [] -> tail
    [head, ..rest] -> prepend_reversed(rest, [head, ..tail])
  }
}

// =============================================================================
// Lossless SSR State Codec (flat JS array encoding via Vec for O(N) JSON)
// =============================================================================

fn encode_model(model: Model) -> Result(Erased, String) {
  let rows_vec = ffi.vec_new()
  push_encoded_rows(model.rows, rows_vec)
  Ok(ffi.unsafe_coerce(#(rows_vec, model.selected, model.next_id, model.seed)))
}

fn push_encoded_rows(rows: List(Row), out: Vec(#(Int, String))) -> Nil {
  case rows {
    [] -> Nil
    [row, ..rest] -> {
      ffi.vec_push(out, #(row.id, row.label))
      push_encoded_rows(rest, out)
    }
  }
}

fn decode_model(raw: Erased) -> Result(Model, String) {
  let #(rows_vec, selected, next_id, seed): #(
    Vec(#(Int, String)),
    Int,
    Int,
    Int,
  ) = ffi.unsafe_coerce(raw)
  let rows = decode_rows_loop(rows_vec, ffi.vec_length(rows_vec) - 1, [])
  Ok(Model(rows: rows, selected: selected, next_id: next_id, seed: seed))
}

fn decode_rows_loop(
  vec: Vec(#(Int, String)),
  index: Int,
  acc: List(Row),
) -> List(Row) {
  case index < 0 {
    True -> acc
    False -> {
      let #(id, label) = ffi.vec_get(vec, index)
      decode_rows_loop(vec, index - 1, [Row(id: id, label: label), ..acc])
    }
  }
}

fn attach_model_codec(
  comp: Component(Nil, Model, Msg, Nil),
) -> Component(Nil, Model, Msg, Nil) {
  component.with_state_codec(comp, encode_model, decode_model)
}

// =============================================================================
// Views & Components (all 4 benchmark variants)
// =============================================================================

fn plain_row(row: Row, selected: Bool) -> Node(Msg) {
  let id_str = int.to_string(row.id)
  html.tr([
    html.td([html.text(id_str)]) |> html.class("col-md-1"),
    html.td([
      html.a([html.text(row.label)]) |> html.on_click(Select(row.id)),
    ])
      |> html.class("col-md-4"),
    html.td([
      html.a([
        html.span([])
        |> html.class("glyphicon glyphicon-remove")
        |> html.attr("aria-hidden", "true"),
      ])
      |> html.on_click(Remove(row.id)),
    ])
      |> html.class("col-md-1"),
    html.td([]) |> html.class("col-md-6"),
  ])
  |> html.key(id_str)
  |> html.class_if("danger", selected)
}

fn make_row_view() -> Component(RowProps, Nil, RowMsg, Msg) {
  component.new(
    name: "Row",
    init: fn(_props: RowProps) { step.stay(Nil) },
    update: fn(model, msg, props: RowProps) {
      case msg {
        RowSelect -> step.stay(model) |> step.emit(Select(props.row.id))
        RowRemove -> step.stay(model) |> step.emit(Remove(props.row.id))
      }
    },
    view: fn(_ctx, _model, props: RowProps) {
      let id_str = int.to_string(props.row.id)
      html.tr([
        html.td([html.text(id_str)]) |> html.class("col-md-1"),
        html.td([
          html.a([html.text(props.row.label)]) |> html.on_click(RowSelect),
        ])
          |> html.class("col-md-4"),
        html.td([
          html.a([
            html.span([])
            |> html.class("glyphicon glyphicon-remove")
            |> html.attr("aria-hidden", "true"),
          ])
          |> html.on_click(RowRemove),
        ])
          |> html.class("col-md-1"),
        html.td([]) |> html.class("col-md-6"),
      ])
      |> html.class_if("danger", props.selected)
    },
  )
}

fn component_rows(
  row_comp: Component(RowProps, Nil, RowMsg, Msg),
  model: Model,
) -> Node(Msg) {
  html.table([
    html.tbody(
      list.map(model.rows, fn(row) {
        component.child(
          row_comp,
          int.to_string(row.id),
          RowProps(row: row, selected: row.id == model.selected),
          Some,
        )
      }),
    ),
  ])
  |> html.class("table")
}

fn table_update(model: Model, msg: Msg) -> Step(Model, Msg, Nil) {
  step.stay(update_model(model, msg))
}

fn empty_init() -> Step(Model, Msg, Nil) {
  step.stay(init_model())
}

fn full_init() -> Step(Model, Msg, Nil) {
  step.stay(update_model(init_model(), Run(1000)))
}

fn make_table(
  variant: String,
  start: fn() -> Step(Model, Msg, Nil),
) -> Component(Nil, Model, Msg, Nil) {
  case variant {
    "lui-plain" | "plain" ->
      component.simple(
        name: "Table",
        init: start,
        update: table_update,
        view: fn(_ctx, model) {
          html.table([
            html.tbody(
              list.map(model.rows, fn(row) {
                plain_row(row, row.id == model.selected)
              }),
            ),
          ])
          |> html.class("table")
        },
      )
      |> attach_model_codec

    "lui-lazy" | "lazy" ->
      component.simple(
        name: "Table",
        init: start,
        update: table_update,
        view: fn(_ctx, model) {
          html.table([
            html.tbody(
              list.map(model.rows, fn(row) {
                html.lazy2(
                  int.to_string(row.id),
                  row,
                  row.id == model.selected,
                  plain_row,
                )
              }),
            ),
          ])
          |> html.class("table")
        },
      )
      |> attach_model_codec

    "lui-component" | "component" -> {
      let row_comp = make_row_view()
      component.simple(
        name: "Table",
        init: start,
        update: table_update,
        view: fn(_ctx, model) { component_rows(row_comp, model) },
      )
      |> attach_model_codec
    }

    "lui-titled" | "titled" -> {
      let row_comp = make_row_view()
      component.simple(
        name: "Table",
        init: start,
        update: table_update,
        view: fn(_ctx, model) { component_rows(row_comp, model) },
      )
      |> attach_model_codec
      |> component.with_head(fn(_model, _props) { [head.Title("Rows")] })
    }

    _ -> ffi.throw_error("rows_bench: unknown variant " <> variant)
  }
}

// =============================================================================
// JS-Callable Entry Helpers
// =============================================================================

pub fn mount_variant(variant: String, container: DomNode) -> MountedRoot(Msg) {
  let comp = make_table(variant, empty_init)
  browser_host.mount(comp, Nil, container)
}

pub fn send_run(root: MountedRoot(Msg), count: Int) -> Nil {
  renderer.send(root, Run(count))
}

pub fn send_add(root: MountedRoot(Msg), count: Int) -> Nil {
  renderer.send(root, Add(count))
}

pub fn send_update(root: MountedRoot(Msg)) -> Nil {
  renderer.send(root, Update)
}

pub fn send_clear(root: MountedRoot(Msg)) -> Nil {
  renderer.send(root, Clear)
}

pub fn send_swap(root: MountedRoot(Msg)) -> Nil {
  renderer.send(root, Swap)
}

pub fn send_select(root: MountedRoot(Msg), id: Int) -> Nil {
  renderer.send(root, Select(id))
}

pub fn send_remove(root: MountedRoot(Msg), id: Int) -> Nil {
  renderer.send(root, Remove(id))
}

pub fn dispose_root(root: MountedRoot(Msg)) -> Nil {
  renderer.dispose(root)
}

pub fn on_root_adopted(root: MountedRoot(Msg), cb: fn() -> Nil) -> Nil {
  renderer.on_adopted(root, cb)
}

pub fn render_ssr(variant: String) -> SsrResult {
  let comp = make_table(variant, full_init)
  server.render_to_html(comp, Nil)
}

pub fn hydrate_ssr(
  variant: String,
  container: DomNode,
  state_json: String,
) -> MountedRoot(Msg) {
  let comp = make_table(variant, full_init)
  hydrate.hydrate(comp, Nil, container, state_json)
}
