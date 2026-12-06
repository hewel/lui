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

/// Internal layout representation (O(1) uniform fast-path vs O(N) variable prefix table).
type Layout {
  UniformLayout(
    count: Int,
    lanes: Int,
    total_rows: Int,
    item_size: Float,
    gap: Float,
    padding_start: Float,
    total_size: Float,
  )
  VariableLayout(
    count: Int,
    lanes: Int,
    total_rows: Int,
    fallback_size: Float,
    measured_sizes: Dict(Int, Float),
    padding_start: Float,
    /// Row index -> `#(row_start, row_height)`
    rows: Dict(Int, #(Float, Float)),
    total_size: Float,
  )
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
    False -> { count + lanes - 1 } / lanes
  }
}

/// Return the effective size of item `index` (measured size, running average if enabled, or fallback).
pub fn item_size_at(config: Config, index: Int) -> Float {
  case dict.get(config.measured_sizes, index) {
    Ok(measured) if measured >. 0.0 -> measured
    _ -> fallback_item_size(config)
  }
}

/// Calculate total scrollable extent along the primary axis (including gaps and padding).
pub fn total_size(config: Config) -> Float {
  let layout = build_layout(config)
  layout_total_size(layout)
}

/// Calculate the start offset (px) of item `index` along the primary axis.
pub fn item_offset(config: Config, index: Int) -> Float {
  let layout = build_layout(config)
  let count = int.max(0, config.count)
  case count <= 0 {
    True -> float.max(0.0, config.padding_start)
    False -> {
      let clamped = int.clamp(index, min: 0, max: count - 1)
      let row = clamped / int.max(1, config.lanes)
      row_start_of(layout, row)
    }
  }
}

/// Find the item index whose row contains `offset` (binary search for variable sizes, O(1) for fixed).
pub fn index_at_offset(config: Config, offset: Float) -> Int {
  let layout = build_layout(config)
  let count = int.max(0, config.count)
  case count <= 0 {
    True -> 0
    False -> {
      let lanes = int.max(1, config.lanes)
      let row = row_at_offset(layout, offset)
      int.min(count - 1, row * lanes)
    }
  }
}

/// Compute the visible + overscan range, spacers, and per-item geometry for a scroll offset & viewport size.
pub fn visible_range(
  config: Config,
  scroll_offset: Float,
  viewport_size: Float,
) -> VisibleRange {
  let layout = build_layout(config)
  let count = layout_count(layout)
  let lanes = layout_lanes(layout)
  let total = layout_total_size(layout)
  let pad_start = float.max(0.0, config.padding_start)
  let pad_end = float.max(0.0, config.padding_end)
  let overscan = int.max(0, config.overscan)

  case count <= 0 {
    True ->
      VisibleRange(
        start_index: 0,
        end_index: 0,
        first_visible: 0,
        last_visible: 0,
        total_size: total,
        before_size: pad_start,
        after_size: pad_end,
        items: [],
        at_start: True,
        at_end: True,
      )
    False -> {
      let total_rows = layout_total_rows(layout)
      let clamped_scroll = float.max(0.0, scroll_offset)
      let vp = float.max(0.0, viewport_size)
      let view_start = clamped_scroll
      let view_end = clamped_scroll +. vp

      let first_row = first_visible_row(layout, view_start)
      let last_row = last_visible_row(layout, first_row, view_end)

      let start_row = int.max(0, first_row - overscan)
      let end_row_excl = int.min(total_rows, last_row + 1 + overscan)

      let start_index = start_row * lanes
      let end_index = int.min(count, end_row_excl * lanes)
      let first_visible = int.min(count - 1, first_row * lanes)
      let last_visible = int.min(count - 1, { last_row + 1 } * lanes - 1)

      let before_size = row_start_of(layout, start_row)
      let last_rendered_end = row_end_of(layout, end_row_excl - 1)
      let after_size = float.max(0.0, total -. last_rendered_end)

      let items = build_items_for_rows(layout, start_row, end_row_excl)
      let at_start = clamped_scroll <=. edge_threshold
      let at_end =
        total <=. vp +. edge_threshold
        || clamped_scroll +. vp >=. total -. edge_threshold

      VisibleRange(
        start_index: start_index,
        end_index: end_index,
        first_visible: first_visible,
        last_visible: last_visible,
        total_size: total,
        before_size: before_size,
        after_size: after_size,
        items: items,
        at_start: at_start,
        at_end: at_end,
      )
    }
  }
}

/// Compute the clamped target scroll offset needed to bring `index` into view with `align`.
pub fn scroll_to_index(
  config: Config,
  index: Int,
  align: ScrollAlign,
  current_scroll: Float,
  viewport_size: Float,
) -> Float {
  let layout = build_layout(config)
  let count = layout_count(layout)
  case count <= 0 {
    True -> 0.0
    False -> {
      let clamped_idx = int.clamp(index, min: 0, max: count - 1)
      let row = clamped_idx / layout_lanes(layout)
      let start = row_start_of(layout, row)
      let size = row_height_of(layout, row)
      let total = layout_total_size(layout)
      aligned_start(start, size, align, current_scroll, viewport_size, total)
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
  Model(..model, epoch: model.epoch + 1, sizes: dict.new(), focused: None)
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
  let config =
    Config(
      count: int.max(0, count),
      item_size: float.max(0.0, item_size),
      measured_sizes: model.sizes,
      use_average_estimate: True,
      overscan: int.max(0, overscan),
      lanes: int.max(1, model.lanes),
      gap: float.max(0.0, model.gap),
      padding_start: 0.0,
      padding_end: 0.0,
    )
  let layout = build_layout(config)
  let total = layout_total_size(layout)
  let lanes = layout_lanes(layout)
  let total_rows = layout_total_rows(layout)
  let safe_count = layout_count(layout)
  let safe_overscan = int.max(0, overscan)

  case safe_count <= 0 {
    True ->
      Plan(
        epoch: model.epoch,
        count: 0,
        lanes: lanes,
        gap: config.gap,
        total_size: 0.0,
        items: [],
        before_size: 0.0,
        gaps: dict.new(),
        after_size: 0.0,
        first_visible: 0,
        last_visible: 0,
        at_start: True,
        at_end: True,
        target_scroll: None,
      )
    False -> {
      let vp = float.max(0.0, model.viewport_size)
      let target_scroll = case model.pending_scroll {
        Some(#(idx, align)) ->
          Some(scroll_to_index(config, idx, align, model.scroll_offset, vp))
        None ->
          case model.follow_end && model.at_end && vp >. 0.0 {
            True -> Some(float.max(0.0, total -. vp))
            False -> None
          }
      }
      let effective_scroll = case target_scroll {
        Some(t) -> t
        None -> float.max(0.0, model.scroll_offset)
      }
      let lead = case model.pending_scroll {
        Some(_) -> 0.0
        None -> model.lead
      }
      let view_start = effective_scroll
      let view_end = effective_scroll +. vp

      let first_row = first_visible_row(layout, view_start)
      let last_row = last_visible_row(layout, first_row, view_end)

      let lead_start_offset = case lead <. 0.0 {
        True -> float.max(0.0, view_start +. lead)
        False -> view_start
      }
      let lead_end_offset = case lead >. 0.0 {
        True -> view_end +. lead
        False -> view_end
      }
      let lead_first = first_visible_row(layout, lead_start_offset)
      let lead_last = last_visible_row(layout, lead_first, lead_end_offset)

      let base_start = int.max(0, lead_first - safe_overscan)
      let base_end = int.min(total_rows, lead_last + 1 + safe_overscan)

      let raw_ranges = [#(base_start, base_end)]
      let with_focus = case model.focused {
        Some(idx) if idx >= 0 && idx < safe_count -> {
          let r = idx / lanes
          let f_start = int.max(0, r - 1)
          let f_end = int.min(total_rows, r + 2)
          [#(f_start, f_end), ..raw_ranges]
        }
        _ -> raw_ranges
      }
      let with_sticky = case
        active_sticky_index(model.sticky, layout, view_start)
      {
        Some(idx) if idx >= 0 && idx < safe_count -> {
          let r = idx / lanes
          [#(r, int.min(total_rows, r + 1)), ..with_focus]
        }
        _ -> with_focus
      }

      let merged = merge_row_ranges(with_sticky)
      let #(items, before_size, gaps, after_size) =
        materialize_plan_ranges(layout, merged, total)

      let first_visible = int.min(safe_count - 1, first_row * lanes)
      let last_visible = int.min(safe_count - 1, { last_row + 1 } * lanes - 1)
      let at_start = effective_scroll <=. edge_threshold
      let at_end =
        total <=. vp +. edge_threshold
        || effective_scroll +. vp >=. total -. edge_threshold

      Plan(
        epoch: model.epoch,
        count: safe_count,
        lanes: lanes,
        gap: config.gap,
        total_size: total,
        items: items,
        before_size: before_size,
        gaps: gaps,
        after_size: after_size,
        first_visible: first_visible,
        last_visible: last_visible,
        at_start: at_start,
        at_end: at_end,
        target_scroll: target_scroll,
      )
    }
  }
}

// --- Internal Layout & Binary Search Helpers ---

fn fallback_item_size(config: Config) -> Float {
  let base = float.max(0.0, config.item_size)
  case config.use_average_estimate {
    False -> base
    True -> {
      let #(sum, n) =
        dict.fold(config.measured_sizes, #(0.0, 0), fn(acc, _idx, size) {
          case size >. 0.0 {
            True -> #(acc.0 +. size, acc.1 + 1)
            False -> acc
          }
        })
      case n > 0 {
        True -> sum /. int.to_float(n)
        False -> base
      }
    }
  }
}

fn build_layout(config: Config) -> Layout {
  let count = int.max(0, config.count)
  let lanes = int.max(1, config.lanes)
  let gap = float.max(0.0, config.gap)
  let pad_start = float.max(0.0, config.padding_start)
  let pad_end = float.max(0.0, config.padding_end)
  let total_rows = case count <= 0 {
    True -> 0
    False -> { count + lanes - 1 } / lanes
  }

  case dict.size(config.measured_sizes) == 0 {
    True -> {
      let item_size = float.max(0.0, config.item_size)
      let content_size = case total_rows <= 0 {
        True -> 0.0
        False ->
          int.to_float(total_rows)
          *. item_size
          +. int.to_float(total_rows - 1)
          *. gap
      }
      UniformLayout(
        count: count,
        lanes: lanes,
        total_rows: total_rows,
        item_size: item_size,
        gap: gap,
        padding_start: pad_start,
        total_size: pad_start +. content_size +. pad_end,
      )
    }
    False -> {
      let fallback = fallback_item_size(config)
      let #(rows, end_offset) =
        build_variable_rows(
          0,
          total_rows,
          count,
          lanes,
          gap,
          fallback,
          config.measured_sizes,
          pad_start,
          dict.new(),
        )
      VariableLayout(
        count: count,
        lanes: lanes,
        total_rows: total_rows,
        fallback_size: fallback,
        measured_sizes: config.measured_sizes,
        padding_start: pad_start,
        rows: rows,
        total_size: end_offset +. pad_end,
      )
    }
  }
}

fn build_variable_rows(
  row: Int,
  total_rows: Int,
  count: Int,
  lanes: Int,
  gap: Float,
  fallback: Float,
  measured: Dict(Int, Float),
  cursor: Float,
  acc: Dict(Int, #(Float, Float)),
) -> #(Dict(Int, #(Float, Float)), Float) {
  case row >= total_rows {
    True -> #(acc, cursor)
    False -> {
      let first_idx = row * lanes
      let end_idx = int.min(count, first_idx + lanes)
      let height =
        max_item_size_in_row(first_idx, end_idx, fallback, measured, 0.0)
      let next_acc = dict.insert(into: acc, for: row, insert: #(cursor, height))
      let next_cursor = case row + 1 < total_rows {
        True -> cursor +. height +. gap
        False -> cursor +. height
      }
      build_variable_rows(
        row + 1,
        total_rows,
        count,
        lanes,
        gap,
        fallback,
        measured,
        next_cursor,
        next_acc,
      )
    }
  }
}

fn max_item_size_in_row(
  idx: Int,
  end_idx: Int,
  fallback: Float,
  measured: Dict(Int, Float),
  best: Float,
) -> Float {
  case idx >= end_idx {
    True -> best
    False -> {
      let size = case dict.get(measured, idx) {
        Ok(s) if s >. 0.0 -> s
        _ -> fallback
      }
      max_item_size_in_row(
        idx + 1,
        end_idx,
        fallback,
        measured,
        float.max(best, size),
      )
    }
  }
}

fn layout_count(layout: Layout) -> Int {
  case layout {
    UniformLayout(count: c, ..) -> c
    VariableLayout(count: c, ..) -> c
  }
}

fn layout_lanes(layout: Layout) -> Int {
  case layout {
    UniformLayout(lanes: l, ..) -> l
    VariableLayout(lanes: l, ..) -> l
  }
}

fn layout_total_rows(layout: Layout) -> Int {
  case layout {
    UniformLayout(total_rows: r, ..) -> r
    VariableLayout(total_rows: r, ..) -> r
  }
}

fn layout_total_size(layout: Layout) -> Float {
  case layout {
    UniformLayout(total_size: t, ..) -> t
    VariableLayout(total_size: t, ..) -> t
  }
}

fn row_start_of(layout: Layout, row: Int) -> Float {
  case layout {
    UniformLayout(item_size: s, gap: g, padding_start: ps, ..) ->
      ps +. int.to_float(row) *. { s +. g }
    VariableLayout(rows: rows, padding_start: ps, ..) ->
      case dict.get(rows, row) {
        Ok(#(start, _)) -> start
        Error(Nil) -> ps
      }
  }
}

fn row_height_of(layout: Layout, row: Int) -> Float {
  case layout {
    UniformLayout(item_size: s, ..) -> s
    VariableLayout(rows: rows, fallback_size: fb, ..) ->
      case dict.get(rows, row) {
        Ok(#(_, h)) -> h
        Error(Nil) -> fb
      }
  }
}

fn row_end_of(layout: Layout, row: Int) -> Float {
  row_start_of(layout, row) +. row_height_of(layout, row)
}

fn layout_item_size(layout: Layout, index: Int) -> Float {
  case layout {
    UniformLayout(item_size: s, ..) -> s
    VariableLayout(fallback_size: fb, measured_sizes: m, ..) ->
      case dict.get(m, index) {
        Ok(s) if s >. 0.0 -> s
        _ -> fb
      }
  }
}

fn row_at_offset(layout: Layout, offset: Float) -> Int {
  let total_rows = layout_total_rows(layout)
  case total_rows <= 1 {
    True -> 0
    False ->
      case layout {
        UniformLayout(item_size: s, gap: g, padding_start: ps, ..) -> {
          let stride = s +. g
          case stride <=. 0.0 {
            True -> 0
            False -> {
              let raw = float.truncate(float.floor({ offset -. ps } /. stride))
              int.clamp(raw, min: 0, max: total_rows - 1)
            }
          }
        }
        VariableLayout(..) ->
          binary_search_row(layout, offset, 0, total_rows - 1)
      }
  }
}

fn binary_search_row(
  layout: Layout,
  offset: Float,
  low: Int,
  high: Int,
) -> Int {
  case low >= high {
    True -> low
    False -> {
      let mid = low + { high - low } / 2
      case row_end_of(layout, mid) <=. offset {
        True -> binary_search_row(layout, offset, mid + 1, high)
        False -> binary_search_row(layout, offset, low, mid)
      }
    }
  }
}

fn first_visible_row(layout: Layout, view_start: Float) -> Int {
  let total_rows = layout_total_rows(layout)
  case total_rows <= 1 {
    True -> 0
    False ->
      case layout {
        UniformLayout(item_size: s, gap: g, padding_start: ps, ..) -> {
          let stride = s +. g
          case stride <=. 0.0 || view_start <=. ps {
            True -> 0
            False -> {
              let r =
                float.truncate(float.floor({ view_start -. ps } /. stride))
              let clamped = int.clamp(r, min: 0, max: total_rows - 1)
              case
                clamped + 1 < total_rows
                && row_end_of(layout, clamped) <=. view_start
              {
                True -> clamped + 1
                False -> clamped
              }
            }
          }
        }
        VariableLayout(..) ->
          binary_search_row(layout, view_start, 0, total_rows - 1)
      }
  }
}

fn last_visible_row(layout: Layout, first_row: Int, view_end: Float) -> Int {
  let total_rows = layout_total_rows(layout)
  case total_rows <= 1 {
    True -> 0
    False ->
      case layout {
        UniformLayout(item_size: s, gap: g, padding_start: ps, ..) -> {
          let stride = s +. g
          case stride <=. 0.0 {
            True -> total_rows - 1
            False -> {
              let raw =
                float.truncate(float.floor({ view_end -. ps } /. stride))
              let clamped = int.clamp(raw, min: first_row, max: total_rows - 1)
              case
                clamped > first_row
                && row_start_of(layout, clamped) >=. view_end
              {
                True -> clamped - 1
                False -> clamped
              }
            }
          }
        }
        VariableLayout(..) ->
          binary_search_last_visible(
            layout,
            view_end,
            first_row,
            total_rows - 1,
          )
      }
  }
}

fn binary_search_last_visible(
  layout: Layout,
  view_end: Float,
  low: Int,
  high: Int,
) -> Int {
  case low >= high {
    True -> low
    False -> {
      let mid = low + { high - low + 1 } / 2
      case row_start_of(layout, mid) <. view_end {
        True -> binary_search_last_visible(layout, view_end, mid, high)
        False -> binary_search_last_visible(layout, view_end, low, mid - 1)
      }
    }
  }
}

fn build_items_for_rows(
  layout: Layout,
  start_row: Int,
  end_row_excl: Int,
) -> List(VirtualItem) {
  let lanes = layout_lanes(layout)
  let count = layout_count(layout)
  collect_row_items(layout, start_row, end_row_excl, lanes, count, [])
  |> list.reverse
}

fn collect_row_items(
  layout: Layout,
  row: Int,
  end_row_excl: Int,
  lanes: Int,
  count: Int,
  acc: List(VirtualItem),
) -> List(VirtualItem) {
  case row >= end_row_excl {
    True -> acc
    False -> {
      let start = row_start_of(layout, row)
      let first_idx = row * lanes
      let end_idx = int.min(count, first_idx + lanes)
      let next_acc =
        collect_lane_items(layout, row, start, first_idx, end_idx, lanes, acc)
      collect_row_items(layout, row + 1, end_row_excl, lanes, count, next_acc)
    }
  }
}

fn collect_lane_items(
  layout: Layout,
  row: Int,
  row_start: Float,
  idx: Int,
  end_idx: Int,
  lanes: Int,
  acc: List(VirtualItem),
) -> List(VirtualItem) {
  case idx >= end_idx {
    True -> acc
    False -> {
      let size = layout_item_size(layout, idx)
      let item =
        VirtualItem(
          index: idx,
          row: row,
          lane: idx % lanes,
          start: row_start,
          size: size,
          end: row_start +. size,
        )
      collect_lane_items(layout, row, row_start, idx + 1, end_idx, lanes, [
        item,
        ..acc
      ])
    }
  }
}

fn active_sticky_index(
  sticky: List(Int),
  layout: Layout,
  view_start: Float,
) -> Option(Int) {
  let lanes = layout_lanes(layout)
  let count = layout_count(layout)
  list.fold(sticky, None, fn(acc, idx) {
    case idx >= 0 && idx < count {
      False -> acc
      True -> {
        let r = idx / lanes
        case row_start_of(layout, r) <=. view_start {
          True -> Some(idx)
          False -> acc
        }
      }
    }
  })
}

fn merge_row_ranges(ranges: List(#(Int, Int))) -> List(#(Int, Int)) {
  let non_empty = list.filter(ranges, fn(r) { r.1 > r.0 })
  let sorted =
    list.sort(non_empty, by: fn(a, b) {
      case int.compare(a.0, with: b.0) {
        order.Eq -> int.compare(a.1, with: b.1)
        other -> other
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
  layout: Layout,
  ranges: List(#(Int, Int)),
  total: Float,
) -> #(List(VirtualItem), Float, Dict(Int, Float), Float) {
  case ranges {
    [] -> #([], 0.0, dict.new(), total)
    [#(first_start, _), ..] -> {
      let before_size = row_start_of(layout, first_start)
      let lanes = layout_lanes(layout)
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
                    for: r_start * lanes,
                    insert: gap_h,
                  )
                False -> gaps_acc
              }
            }
          }
          let block_items = build_items_for_rows(layout, r_start, r_end)
          let next_items =
            list.fold(block_items, items_acc, fn(i_acc, item) {
              [item, ..i_acc]
            })
          let next_end = row_end_of(layout, r_end - 1)
          #(next_items, next_gaps, next_end)
        })
      let after_size = float.max(0.0, total -. last_end)
      #(list.reverse(items_rev), before_size, gaps, after_size)
    }
  }
}
