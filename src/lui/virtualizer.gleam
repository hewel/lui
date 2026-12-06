import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order

/// Edge tolerance (px) used for `at_start` / `at_end` detection (matches `@effect/ui`).
pub const edge_threshold: Float = 1.0

/// Sub-pixel comparison tolerance (px) for scroll metrics and item sizes.
pub const metric_tolerance: Float = 0.5

/// Alignment target when scrolling an item into view via `scroll_to_index`.
pub type ScrollAlign {
  AlignStart
  AlignCenter
  AlignEnd
  AlignNearest
}

/// Configuration for a pure host-agnostic virtual list or multi-lane grid.
pub type Config {
  Config(
    count: Int,
    item_size: Float,
    measured_sizes: Dict(Int, Float),
    use_average_estimate: Bool,
    overscan: Int,
    lanes: Int,
    gap: Float,
    padding_start: Float,
    padding_end: Float,
  )
}

/// Layout geometry for a single virtualized item.
pub type VirtualItem {
  VirtualItem(
    index: Int,
    row: Int,
    lane: Int,
    start: Float,
    size: Float,
    end: Float,
  )
}

/// Computed viewport slice, padding spacers, and boundary flags for a virtual list/grid.
pub type VisibleRange {
  VisibleRange(
    /// Inclusive first rendered item index (including overscan).
    start_index: Int,
    /// Exclusive end rendered item index (including overscan).
    end_index: Int,
    /// Inclusive first item intersecting the visible viewport (excluding overscan).
    first_visible: Int,
    /// Inclusive last item intersecting the visible viewport (excluding overscan).
    last_visible: Int,
    /// Total scrollable extent along the primary axis (including padding & gaps).
    total_size: Float,
    /// Leading spacer size before `start_index`.
    before_size: Float,
    /// Trailing spacer size after `end_index`.
    after_size: Float,
    /// Ordered geometry entries for every item in the rendered window.
    items: List(VirtualItem),
    /// `True` when scroll offset is at or near the start boundary.
    at_start: Bool,
    /// `True` when viewport reaches or exceeds the end boundary.
    at_end: Bool,
  )
}

/// Headless stateful virtualizer model (ported from `@effect/ui`'s `Virtualizer.ts`).
pub type Model {
  Model(
    epoch: Int,
    scroll_offset: Float,
    viewport_size: Float,
    lead: Float,
    sizes: Dict(Int, Float),
    lanes: Int,
    gap: Float,
    focused: Option(Int),
    sticky: List(Int),
    follow_end: Bool,
    at_end: Bool,
    pending_scroll: Option(#(Int, ScrollAlign)),
  )
}

/// Pure render plan supporting non-contiguous merged ranges (viewport + sticky + focused).
pub type Plan {
  Plan(
    epoch: Int,
    count: Int,
    lanes: Int,
    gap: Float,
    total_size: Float,
    items: List(VirtualItem),
    before_size: Float,
    /// Spacer height immediately preceding the first item of each non-contiguous block after the first.
    gaps: Dict(Int, Float),
    after_size: Float,
    first_visible: Int,
    last_visible: Int,
    at_start: Bool,
    at_end: Bool,
    target_scroll: Option(Float),
  )
}

/// Reusable geometry. Unmeasured rows are stored as runs, not individual rows.
pub opaque type PreparedLayout {
  PreparedLayout(
    count: Int,
    lanes: Int,
    total_rows: Int,
    fallback_size: Float,
    gap: Float,
    padding_start: Float,
    padding_end: Float,
    measured_sizes: Dict(Int, Float),
    rows: RowTree,
    positive_rows: RowTree,
    total_size: Float,
  )
}

type RowSpan {
  RowSpan(first: Int, end: Int, start: Float, height: Float, measured: Bool)
}

type RowTree {
  NoRows
  Rows(span: RowSpan, before: RowTree, after: RowTree)
}

// --- Config Constructors & Builders ---

/// Create a fixed-size single-column virtual list configuration.
pub fn fixed(count: Int, item_size: Float) -> Config {
  Config(
    count: int.max(0, count),
    item_size: float.max(0.0, item_size),
    measured_sizes: dict.new(),
    use_average_estimate: False,
    overscan: 3,
    lanes: 1,
    gap: 0.0,
    padding_start: 0.0,
    padding_end: 0.0,
  )
}

/// Create a variable-size virtual list configuration with an estimated fallback size
/// and known/measured per-index sizes.
pub fn variable(
  count: Int,
  estimate: Float,
  measured_sizes: Dict(Int, Float),
) -> Config {
  Config(
    count: int.max(0, count),
    item_size: float.max(0.0, estimate),
    measured_sizes: measured_sizes,
    use_average_estimate: False,
    overscan: 3,
    lanes: 1,
    gap: 0.0,
    padding_start: 0.0,
    padding_end: 0.0,
  )
}

/// Create a fixed-row-height multi-lane virtual grid configuration.
pub fn grid(count: Int, row_size: Float, lanes: Int, gap: Float) -> Config {
  Config(
    count: int.max(0, count),
    item_size: float.max(0.0, row_size),
    measured_sizes: dict.new(),
    use_average_estimate: False,
    overscan: 3,
    lanes: int.max(1, lanes),
    gap: float.max(0.0, gap),
    padding_start: 0.0,
    padding_end: 0.0,
  )
}

/// Set the number of extra rows rendered above and below the viewport.
pub fn with_overscan(config: Config, overscan: Int) -> Config {
  Config(..config, overscan: int.max(0, overscan))
}

/// Set the number of parallel lanes (columns in a vertical grid).
pub fn with_lanes(config: Config, lanes: Int) -> Config {
  Config(..config, lanes: int.max(1, lanes))
}

/// Set the gap (px) between consecutive rows.
pub fn with_gap(config: Config, gap: Float) -> Config {
  Config(..config, gap: float.max(0.0, gap))
}

/// Set leading and trailing padding along the scroll axis.
pub fn with_padding(config: Config, start: Float, end: Float) -> Config {
  Config(
    ..config,
    padding_start: float.max(0.0, start),
    padding_end: float.max(0.0, end),
  )
}

/// Enable or disable running-average estimation from measured sizes for unmeasured items.
pub fn with_average_estimate(config: Config, enabled: Bool) -> Config {
  Config(..config, use_average_estimate: enabled)
}

/// Record a measured size for item `index`.
pub fn with_measured(config: Config, index: Int, size: Float) -> Config {
  case index >= 0 && size >. 0.0 {
    True ->
      Config(
        ..config,
        measured_sizes: dict.insert(
          into: config.measured_sizes,
          for: index,
          insert: size,
        ),
      )
    False -> config
  }
}

/// Record multiple `#(index, size)` measurements at once.
pub fn with_measured_many(
  config: Config,
  sizes: List(#(Int, Float)),
) -> Config {
  list.fold(sizes, config, fn(acc, entry) {
    with_measured(acc, entry.0, entry.1)
  })
}

/// Clear all recorded per-item size measurements.
pub fn clear_measured(config: Config) -> Config {
  Config(..config, measured_sizes: dict.new())
}

// --- Pure Layout & Range Calculations ---

/// Return the number of rows for `config` (`ceil(count / lanes)`).
pub fn row_count(config: Config) -> Int {
  let count = int.max(0, config.count)
  let lanes = int.max(1, config.lanes)
  case count <= 0 {
    True -> 0
    False -> 1 + { count - 1 } / lanes
  }
}

/// Return the effective size of item `index` (measured size, running average if enabled, or fallback).
pub fn item_size_at(config: Config, index: Int) -> Float {
  case dict.get(config.measured_sizes, index) {
    Ok(measured) if index >= 0 && index < config.count && measured >. 0.0 ->
      measured
    Ok(_) | Error(Nil) -> fallback_item_size(config)
  }
}

/// Calculate total scrollable extent along the primary axis (including gaps and padding).
pub fn total_size(config: Config) -> Float {
  prepared_total_size(prepare(config))
}

/// Calculate the start offset (px) of item `index` along the primary axis.
pub fn item_offset(config: Config, index: Int) -> Float {
  prepared_item_offset(prepare(config), index)
}

/// Find the item index whose row contains `offset` (binary search for variable sizes, O(1) for fixed).
pub fn index_at_offset(config: Config, offset: Float) -> Int {
  prepared_index_at_offset(prepare(config), offset)
}

/// Compute the visible + overscan range, spacers, and per-item geometry for a scroll offset & viewport size.
pub fn visible_range(
  config: Config,
  scroll_offset: Float,
  viewport_size: Float,
) -> VisibleRange {
  prepared_visible_range(
    prepare(config),
    scroll_offset,
    viewport_size,
    config.overscan,
  )
}

/// Compute the clamped target scroll offset needed to bring `index` into view with `align`.
pub fn scroll_to_index(
  config: Config,
  index: Int,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
) -> Float {
  scroll_to_index_in(
    prepare(config),
    index,
    align,
    current_scroll,
    viewport_size,
  )
}

/// Prepare geometry for reuse until count, measurements, estimates, lanes, gap, or padding change.
pub fn prepare(config: Config) -> PreparedLayout {
  let count = int.max(0, config.count)
  let lanes = int.max(1, config.lanes)
  let total_rows = row_count(config)
  let gap = float.max(0.0, config.gap)
  let padding_start = float.max(0.0, config.padding_start)
  let padding_end = float.max(0.0, config.padding_end)
  let #(rows, sum, measured_count) = summarize_measurements(config, lanes)
  let fallback = estimate_or_average(config, sum, measured_count)
  let #(first, start, spans) =
    rows
    |> dict.to_list
    |> list.sort(by: fn(a, b) { int.compare(a.0, b.0) })
    |> list.fold(#(0, padding_start, []), fn(acc, entry) {
      let #(first, start, spans) = acc
      let #(row, #(measured_count, measured_height)) = entry
      let #(start, spans) =
        add_span(RowSpan(first, row, start, fallback, False), gap, spans)
      let items_in_row = int.min(lanes, count - row * lanes)
      let height = case measured_count == items_in_row {
        True -> measured_height
        False -> float.max(fallback, measured_height)
      }
      let #(start, spans) =
        add_span(RowSpan(row, row + 1, start, height, True), gap, spans)
      #(row + 1, start, spans)
    })
  let #(_, spans) =
    add_span(RowSpan(first, total_rows, start, fallback, False), gap, spans)
  let content_end = case spans {
    [] -> padding_start
    [last, ..] -> span_end(last, gap)
  }
  let spans = list.reverse(spans)
  let tree = span_tree(spans)
  let positive_rows = case fallback >. 0.0 {
    True -> tree
    False -> spans |> list.filter(fn(span) { span.height >. 0.0 }) |> span_tree
  }
  PreparedLayout(
    count,
    lanes,
    total_rows,
    fallback,
    gap,
    padding_start,
    padding_end,
    config.measured_sizes,
    tree,
    positive_rows,
    content_end +. padding_end,
  )
}

/// Prepare a model's measurements with its lane and gap settings.
pub fn prepare_for_model(
  model: Model,
  count: Int,
  item_size: Float,
) -> PreparedLayout {
  prepare(Config(
    count,
    item_size,
    model.sizes,
    True,
    0,
    model.lanes,
    model.gap,
    0.0,
    0.0,
  ))
}

pub fn prepared_total_size(layout: PreparedLayout) -> Float {
  layout.total_size
}

pub fn prepared_item_offset(layout: PreparedLayout, index: Int) -> Float {
  case layout.count {
    0 -> layout.padding_start
    _ -> row_geometry(layout.rows, clamped_row(layout, index), layout.gap).0
  }
}

pub fn prepared_index_at_offset(layout: PreparedLayout, offset: Float) -> Int {
  case layout.total_rows, layout.positive_rows, layout.gap {
    0, _, _ -> 0
    _, NoRows, gap if gap == 0.0 -> 0
    _, NoRows, _ | _, Rows(..), _ -> {
      let row = last_row_started(layout.rows, offset, layout.gap, True, 0)
      row * layout.lanes
    }
  }
}

/// Compute visibility against half-open bounds; an empty range has `(0, -1)` visible indices.
pub fn prepared_visible_range(
  layout: PreparedLayout,
  scroll_offset: Float,
  viewport_size: Float,
  overscan: Int,
) -> VisibleRange {
  let viewport = float.max(0.0, viewport_size)
  let visible =
    intersecting_rows(layout, scroll_offset, scroll_offset +. viewport)
  let #(first_visible, last_visible) = visible_indices(layout, visible)
  let #(start, end) = expand_rows(layout, visible, overscan)
  let #(before, after, items) = case start < end {
    False -> #(layout.padding_start, unrendered_after(layout), [])
    True -> #(
      row_start_of(layout, start),
      float.max(0.0, layout.total_size -. row_end_of(layout, end - 1)),
      list.reverse(collect_tree_items(layout, layout.rows, start, end, [])),
    )
  }
  VisibleRange(
    start_index: start * layout.lanes,
    end_index: int.min(layout.count, end * layout.lanes),
    first_visible: first_visible,
    last_visible: last_visible,
    total_size: layout.total_size,
    before_size: before,
    after_size: after,
    items: items,
    at_start: layout.count == 0 || scroll_offset <=. edge_threshold,
    at_end: at_end_of(layout, scroll_offset, viewport),
  )
}

pub fn prepared_scroll_to_index(
  layout: PreparedLayout,
  index: Int,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
) -> Float {
  scroll_to_index_in(layout, index, align, current_scroll, viewport_size)
}

fn scroll_to_index_in(
  layout: PreparedLayout,
  index: Int,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
) -> Float {
  case layout.count {
    0 -> 0.0
    _ -> {
      let #(start, size) =
        row_geometry(layout.rows, clamped_row(layout, index), layout.gap)
      aligned_start(
        start,
        size,
        align,
        current_scroll,
        viewport_size,
        layout.total_size,
      )
    }
  }
}

/// Pure scroll alignment math (matches `@effect/ui`'s `alignedStart`).
pub fn aligned_start(
  item_start: Float,
  item_size: Float,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
  total: Float,
) -> Float {
  let vp = float.max(0.0, viewport_size)
  let item_end = item_start +. item_size
  let max_scroll = float.max(0.0, total -. vp)
  let raw = case align {
    AlignStart -> item_start
    AlignEnd -> item_end -. vp
    AlignCenter -> item_start +. { item_size -. vp } /. 2.0
    AlignNearest -> {
      let view_start = float.max(0.0, current_scroll)
      let view_end = view_start +. vp
      case within(item_start, item_end, view_start, view_end) {
        True -> view_start
        False ->
          case item_start <. view_start {
            True -> item_start
            False -> float.min(item_end -. vp, item_start)
          }
      }
    }
  }
  float.clamp(raw, min: 0.0, max: max_scroll)
}

/// Return `True` if `[start, end]` lies completely inside `[view_start, view_end]`.
pub fn within(
  start: Float,
  end: Float,
  view_start: Float,
  view_end: Float,
) -> Bool {
  start >=. view_start && end <=. view_end
}

/// Compare two layout/scroll metrics within the sub-pixel tolerance (`0.5` px).
pub fn same(a: Float, b: Float) -> Bool {
  float.absolute_value(a -. b) <=. metric_tolerance
}

// --- Stateful Headless Virtualizer Model & Plan (Sticky + Focus + Directional Lead) ---

/// Initialize a headless virtualizer `Model`.
pub fn init(lanes: Int, gap: Float, follow_end: Bool) -> Model {
  Model(
    epoch: 0,
    scroll_offset: 0.0,
    viewport_size: 0.0,
    lead: 0.0,
    sizes: dict.new(),
    lanes: int.max(1, lanes),
    gap: float.max(0.0, gap),
    focused: None,
    sticky: [],
    follow_end: follow_end,
    at_end: follow_end,
    pending_scroll: None,
  )
}

/// Reset measurements and increment `epoch` when dataset identity or viewport width changes.
pub fn reset_measurements(model: Model) -> Model {
  Model(..model, epoch: model.epoch + 1, sizes: dict.new())
}

/// Update viewport position and compute directional scroll-ahead `lead` (clamped to `viewport_size`).
pub fn on_scroll(
  model: Model,
  scroll_offset: Float,
  viewport_size: Float,
  total: Float,
) -> Model {
  let next_scroll = float.max(0.0, scroll_offset)
  let next_vp = float.max(0.0, viewport_size)
  let delta = next_scroll -. model.scroll_offset
  let lead = case float.absolute_value(delta) <=. next_vp {
    True -> delta
    False -> 0.0
  }
  let at_end =
    total <=. next_vp +. edge_threshold
    || next_scroll +. next_vp >=. total -. edge_threshold
  Model(
    ..model,
    scroll_offset: next_scroll,
    viewport_size: next_vp,
    lead: lead,
    at_end: at_end,
    pending_scroll: None,
  )
}

/// Apply measured `#(index, size)` entries if `epoch` matches the model's current epoch.
pub fn on_measured(
  model: Model,
  epoch: Int,
  measured: List(#(Int, Float)),
) -> Model {
  case epoch == model.epoch {
    False -> model
    True -> {
      let next_sizes =
        list.fold(measured, model.sizes, fn(acc, entry) {
          case entry.0 >= 0 && entry.1 >. 0.0 {
            True -> dict.insert(into: acc, for: entry.0, insert: entry.1)
            False -> acc
          }
        })
      Model(..model, sizes: next_sizes)
    }
  }
}

/// Record the currently focused item index so its neighbors remain mounted.
pub fn set_focused(model: Model, index: Option(Int)) -> Model {
  Model(..model, focused: index)
}

/// Set sticky item indices (sorted ascending); the active sticky item at/before the viewport stays mounted.
pub fn set_sticky(model: Model, indices: List(Int)) -> Model {
  let sorted =
    indices
    |> list.filter(fn(i) { i >= 0 })
    |> list.sort(by: int.compare)
  Model(..model, sticky: sorted)
}

/// Request a programmatic scroll to `index` with `align`.
pub fn request_scroll(model: Model, index: Int, align: ScrollAlign) -> Model {
  Model(..model, pending_scroll: Some(#(index, align)))
}

/// Produce a full `Plan` combining directional overscan, sticky header retention,
/// focus neighbor retention, `follow_end` pinning, and non-contiguous `gaps`.
pub fn plan(model: Model, count: Int, item_size: Float, overscan: Int) -> Plan {
  plan_with_layout(prepare_for_model(model, count, item_size), model, overscan)
}

/// Plan a viewport using existing geometry. Reprepare after geometry inputs change.
/// Range lookup is logarithmic in the number of measured rows, plus rendered items and sticky indices.
pub fn plan_with_layout(
  layout: PreparedLayout,
  model: Model,
  overscan: Int,
) -> Plan {
  let viewport = float.max(0.0, model.viewport_size)
  let target_scroll = case layout.count, model.pending_scroll {
    0, _ -> None
    _, Some(#(index, align)) ->
      Some(scroll_to_index_in(
        layout,
        index,
        align,
        model.scroll_offset,
        viewport,
      ))
    _, None ->
      case model.follow_end && model.at_end && viewport >. 0.0 {
        True -> Some(float.max(0.0, layout.total_size -. viewport))
        False -> None
      }
  }
  let scroll = case target_scroll {
    Some(target) -> target
    None -> model.scroll_offset
  }
  let view_end = scroll +. viewport
  let visible = intersecting_rows(layout, scroll, view_end)
  let lead = case model.pending_scroll {
    Some(_) -> 0.0
    None -> model.lead
  }
  let led_rows = case viewport >. 0.0 && lead != 0.0 {
    True ->
      intersecting_rows(
        layout,
        scroll +. float.min(0.0, lead),
        view_end +. float.max(0.0, lead),
      )
    False -> visible
  }
  let base = expand_rows(layout, led_rows, overscan)
  let ranges = case model.focused {
    Some(index) if index >= 0 && index < layout.count -> {
      let row = index / layout.lanes
      [#(int.max(0, row - 1), int.min(layout.total_rows, row + 2)), base]
    }
    Some(_) | None -> [base]
  }
  let ranges = case active_sticky_index(model.sticky, layout, scroll) {
    Some(index) -> {
      let row = index / layout.lanes
      [#(row, row + 1), ..ranges]
    }
    None -> ranges
  }
  let #(items, before_size, gaps, after_size) =
    materialize_plan_ranges(layout, merge_row_ranges(ranges))
  let #(first_visible, last_visible) = visible_indices(layout, visible)
  Plan(
    epoch: model.epoch,
    count: layout.count,
    lanes: layout.lanes,
    gap: layout.gap,
    total_size: layout.total_size,
    items: items,
    before_size: before_size,
    gaps: gaps,
    after_size: after_size,
    first_visible: first_visible,
    last_visible: last_visible,
    at_start: layout.count == 0 || scroll <=. edge_threshold,
    at_end: at_end_of(layout, scroll, viewport),
    target_scroll: target_scroll,
  )
}

// --- Internal Layout & Binary Search Helpers ---

fn fallback_item_size(config: Config) -> Float {
  case config.use_average_estimate && config.count > 0 {
    False -> float.max(0.0, config.item_size)
    True -> {
      let #(sum, count) =
        dict.fold(config.measured_sizes, #(0.0, 0), fn(acc, index, size) {
          case valid_measurement(config.count, index, size) {
            True -> #(acc.0 +. size, acc.1 + 1)
            False -> acc
          }
        })
      estimate_or_average(config, sum, count)
    }
  }
}

fn estimate_or_average(config: Config, sum: Float, count: Int) -> Float {
  case config.use_average_estimate && count > 0 {
    True -> sum /. int.to_float(count)
    False -> float.max(0.0, config.item_size)
  }
}

fn valid_measurement(count: Int, index: Int, size: Float) -> Bool {
  index >= 0 && index < count && size >. 0.0
}

fn summarize_measurements(
  config: Config,
  lanes: Int,
) -> #(Dict(Int, #(Int, Float)), Float, Int) {
  let empty = #(dict.new(), 0.0, 0)
  case config.count > 0 {
    False -> empty
    True ->
      dict.fold(config.measured_sizes, empty, fn(acc, index, size) {
        case valid_measurement(config.count, index, size) {
          False -> acc
          True -> {
            let rows =
              dict.upsert(acc.0, index / lanes, fn(row) {
                case row {
                  None -> #(1, size)
                  Some(#(count, height)) -> #(
                    count + 1,
                    float.max(height, size),
                  )
                }
              })
            case config.use_average_estimate {
              True -> #(rows, acc.1 +. size, acc.2 + 1)
              False -> #(rows, acc.1, acc.2)
            }
          }
        }
      })
  }
}

fn add_span(
  span: RowSpan,
  gap: Float,
  spans: List(RowSpan),
) -> #(Float, List(RowSpan)) {
  case span.first < span.end {
    True -> #(span_end(span, gap) +. gap, [span, ..spans])
    False -> #(span.start, spans)
  }
}

fn span_start(span: RowSpan, row: Int, gap: Float) -> Float {
  span.start +. int.to_float(row - span.first) *. { span.height +. gap }
}

fn span_end(span: RowSpan, gap: Float) -> Float {
  span_start(span, span.end - 1, gap) +. span.height
}

fn span_tree(spans: List(RowSpan)) -> RowTree {
  take_span_tree(spans, list.length(spans)).0
}

fn take_span_tree(
  spans: List(RowSpan),
  length: Int,
) -> #(RowTree, List(RowSpan)) {
  case length, spans {
    0, _ | _, [] -> #(NoRows, spans)
    _, [_, ..] -> {
      let half = length / 2
      let #(before, remaining) = take_span_tree(spans, half)
      case remaining {
        [] -> #(before, [])
        [span, ..rest] -> {
          let #(after, remaining) = take_span_tree(rest, length - half - 1)
          #(Rows(span, before, after), remaining)
        }
      }
    }
  }
}

fn clamped_row(layout: PreparedLayout, index: Int) -> Int {
  int.clamp(index, min: 0, max: layout.count - 1) / layout.lanes
}

fn row_geometry(tree: RowTree, row: Int, gap: Float) -> #(Float, Float) {
  case tree {
    NoRows -> #(0.0, 0.0)
    Rows(span, before, after) ->
      case row < span.first, row >= span.end {
        True, _ -> row_geometry(before, row, gap)
        False, True -> row_geometry(after, row, gap)
        False, False -> #(span_start(span, row, gap), span.height)
      }
  }
}

fn row_start_of(layout: PreparedLayout, row: Int) -> Float {
  row_geometry(layout.rows, row, layout.gap).0
}

fn row_end_of(layout: PreparedLayout, row: Int) -> Float {
  let #(start, height) = row_geometry(layout.rows, row, layout.gap)
  start +. height
}

fn at_end_of(layout: PreparedLayout, scroll: Float, viewport: Float) -> Bool {
  layout.count == 0
  || float.max(0.0, scroll) +. viewport >=. layout.total_size -. edge_threshold
}

fn unrendered_after(layout: PreparedLayout) -> Float {
  case layout.count {
    0 -> layout.padding_end
    _ -> layout.total_size -. layout.padding_start
  }
}

fn intersecting_rows(
  layout: PreparedLayout,
  start: Float,
  end: Float,
) -> #(Int, Int) {
  case end >. start {
    False -> #(0, 0)
    True -> {
      let first =
        first_row_ending_after(
          layout.positive_rows,
          start,
          layout.gap,
          layout.total_rows,
        )
      let last =
        last_row_started(layout.positive_rows, end, layout.gap, False, -1)
      case first <= last {
        True -> #(first, last + 1)
        False -> #(0, 0)
      }
    }
  }
}

fn visible_indices(layout: PreparedLayout, rows: #(Int, Int)) -> #(Int, Int) {
  case rows.0 < rows.1 {
    True -> #(
      rows.0 * layout.lanes,
      int.min(layout.count, rows.1 * layout.lanes) - 1,
    )
    False -> #(0, -1)
  }
}

fn expand_rows(
  layout: PreparedLayout,
  rows: #(Int, Int),
  overscan: Int,
) -> #(Int, Int) {
  case rows.0 < rows.1 {
    False -> rows
    True -> {
      let overscan = int.max(0, overscan)
      #(
        int.max(0, rows.0 - overscan),
        int.min(layout.total_rows, rows.1 + overscan),
      )
    }
  }
}

fn first_row_ending_after(
  tree: RowTree,
  offset: Float,
  gap: Float,
  otherwise: Int,
) -> Int {
  case tree {
    NoRows -> otherwise
    Rows(span, before, after) ->
      case span_end(span, gap) <=. offset, span.start >. offset {
        True, _ -> first_row_ending_after(after, offset, gap, otherwise)
        False, True -> first_row_ending_after(before, offset, gap, span.first)
        False, False -> {
          let row = row_started_in_span(span, offset, gap, True)
          case span_start(span, row, gap) +. span.height >. offset {
            True -> row
            False -> row + 1
          }
        }
      }
  }
}

fn last_row_started(
  tree: RowTree,
  offset: Float,
  gap: Float,
  inclusive: Bool,
  otherwise: Int,
) -> Int {
  case tree {
    NoRows -> otherwise
    Rows(span, before, after) ->
      case
        precedes(span.start, offset, inclusive),
        precedes(span_start(span, span.end - 1, gap), offset, inclusive)
      {
        False, _ -> last_row_started(before, offset, gap, inclusive, otherwise)
        True, True ->
          last_row_started(after, offset, gap, inclusive, span.end - 1)
        True, False -> row_started_in_span(span, offset, gap, inclusive)
      }
  }
}

fn precedes(start: Float, offset: Float, inclusive: Bool) -> Bool {
  start <. offset || inclusive && start == offset
}

fn row_started_in_span(
  span: RowSpan,
  offset: Float,
  gap: Float,
  inclusive: Bool,
) -> Int {
  let relative =
    float.truncate(float.floor(
      { offset -. span.start } /. { span.height +. gap },
    ))
  let row = int.clamp(span.first + relative, min: span.first, max: span.end - 1)
  // Use the actual endpoints to correct rounding at exact row boundaries.
  case precedes(span_start(span, row, gap), offset, inclusive) {
    False -> row - 1
    True ->
      case
        row + 1 < span.end
        && precedes(span_start(span, row + 1, gap), offset, inclusive)
      {
        True -> row + 1
        False -> row
      }
  }
}

fn collect_tree_items(
  layout: PreparedLayout,
  tree: RowTree,
  first: Int,
  end: Int,
  acc: List(VirtualItem),
) -> List(VirtualItem) {
  case tree {
    NoRows -> acc
    Rows(span, before, after) -> {
      let acc = case first < span.first {
        True -> collect_tree_items(layout, before, first, end, acc)
        False -> acc
      }
      let acc =
        collect_span_items(
          layout,
          span,
          int.max(first, span.first),
          int.min(end, span.end),
          acc,
        )
      case end > span.end {
        True -> collect_tree_items(layout, after, first, end, acc)
        False -> acc
      }
    }
  }
}

fn collect_span_items(
  layout: PreparedLayout,
  span: RowSpan,
  row: Int,
  end: Int,
  acc: List(VirtualItem),
) -> List(VirtualItem) {
  case row < end {
    False -> acc
    True -> {
      let first = row * layout.lanes
      let stop = int.min(layout.count, first + layout.lanes)
      let start = span_start(span, row, layout.gap)
      let acc =
        collect_lane_items(layout, span.measured, row, start, first, stop, acc)
      collect_span_items(layout, span, row + 1, end, acc)
    }
  }
}

fn collect_lane_items(
  layout: PreparedLayout,
  measured: Bool,
  row: Int,
  start: Float,
  index: Int,
  end: Int,
  acc: List(VirtualItem),
) -> List(VirtualItem) {
  case index < end {
    False -> acc
    True -> {
      let size = case measured {
        False -> layout.fallback_size
        True ->
          case dict.get(layout.measured_sizes, index) {
            Ok(size) if size >. 0.0 -> size
            Ok(_) | Error(Nil) -> layout.fallback_size
          }
      }
      let item =
        VirtualItem(
          index,
          row,
          index % layout.lanes,
          start,
          size,
          start +. size,
        )
      collect_lane_items(layout, measured, row, start, index + 1, end, [
        item,
        ..acc
      ])
    }
  }
}

fn active_sticky_index(
  sticky: List(Int),
  layout: PreparedLayout,
  view_start: Float,
) -> Option(Int) {
  case sticky {
    [] -> None
    [_, ..] -> {
      let last_row =
        last_row_started(layout.rows, view_start, layout.gap, True, -1)
      let exclusive = int.min(layout.count, { last_row + 1 } * layout.lanes)
      let active =
        list.fold(sticky, -1, fn(active, index) {
          case index > active && index < exclusive {
            True -> index
            False -> active
          }
        })
      case active {
        -1 -> None
        _ -> Some(active)
      }
    }
  }
}

fn merge_row_ranges(ranges: List(#(Int, Int))) -> List(#(Int, Int)) {
  let sorted =
    list.filter(ranges, fn(r) { r.1 > r.0 })
    |> list.sort(by: fn(a, b) {
      case int.compare(a.0, with: b.0) {
        order.Eq -> int.compare(a.1, with: b.1)
        order.Lt -> order.Lt
        order.Gt -> order.Gt
      }
    })
  list.fold(sorted, [], fn(acc, range) {
    case acc {
      [] -> [range]
      [#(prev_start, prev_end), ..rest] ->
        case range.0 <= prev_end {
          True -> [#(prev_start, int.max(prev_end, range.1)), ..rest]
          False -> [range, #(prev_start, prev_end), ..rest]
        }
    }
  })
  |> list.reverse
}

fn materialize_plan_ranges(
  layout: PreparedLayout,
  ranges: List(#(Int, Int)),
) -> #(List(VirtualItem), Float, Dict(Int, Float), Float) {
  case ranges {
    [] -> #([], layout.padding_start, dict.new(), unrendered_after(layout))
    [#(first_start, _), ..] -> {
      let before_size = row_start_of(layout, first_start)
      let #(items_rev, gaps, last_end) =
        list.fold(ranges, #([], dict.new(), before_size), fn(acc, range) {
          let #(items_acc, gaps_acc, prev_end) = acc
          let #(r_start, r_end) = range
          let block_start = row_start_of(layout, r_start)
          let next_gaps = case items_acc {
            [] -> gaps_acc
            _ -> {
              let gap_h = float.max(0.0, block_start -. prev_end)
              case gap_h >. 0.0 {
                True ->
                  dict.insert(
                    into: gaps_acc,
                    for: r_start * layout.lanes,
                    insert: gap_h,
                  )
                False -> gaps_acc
              }
            }
          }
          let next_items =
            collect_tree_items(layout, layout.rows, r_start, r_end, items_acc)
          let next_end = row_end_of(layout, r_end - 1)
          #(next_items, next_gaps, next_end)
        })
      let after_size = float.max(0.0, layout.total_size -. last_end)
      #(list.reverse(items_rev), before_size, gaps, after_size)
    }
  }
}
