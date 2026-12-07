@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/json
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import lui/codec
@target(javascript)
import lui/command
@target(javascript)
import lui/component
@target(javascript)
import lui/head
@target(javascript)
import lui/html
@target(javascript)
import lui/html/hydrate
@target(javascript)
import lui/html/server
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/renderer.{LogDrawn, LogMessage, LogMounted}
@target(javascript)
import lui/step
@target(javascript)
import lui/testing/play
@target(javascript)
import lui/testing/scene
@target(javascript)
import lui/testing/story
@target(javascript)
import lui/testing/test_host
@target(javascript)
import lui/view.{type Part, Attribute, EventOptions, PreventAlways}

@target(javascript)
@external(javascript, "./dom_shim_ffi.mjs", "throw_error")
fn throw_error(message: String) -> Nil

// =============================================================================
// 1. Headless `parts` Component (`Disclosure` Pattern)
// =============================================================================

@target(javascript)
type DisclosureMsg {
  ToggleDisclosure
  SetDisclosure(Bool)
}

@target(javascript)
type DisclosureParts {
  DisclosureParts(
    is_open: Bool,
    trigger_id: String,
    panel_id: String,
    trigger: Part,
    panel: Part,
  )
}

@target(javascript)
type AccordionMsg {
  IncParent
}

@target(javascript)
type AccordionModel {
  AccordionModel(parent_count: Int)
}

@target(javascript)
fn make_disclosure(
  parts_counter: ffi.Ref(Int),
) -> component.HeadlessComponent(
  Bool,
  Bool,
  DisclosureMsg,
  Bool,
  DisclosureParts,
) {
  component.new_headless(
    name: "Disclosure",
    init: fn(initial_open: Bool) { step.stay(initial_open) },
    update: fn(is_open, msg, _props) {
      case msg {
        ToggleDisclosure -> {
          let next = !is_open
          step.stay(next) |> step.emit(next)
        }
        SetDisclosure(next) -> step.stay(next) |> step.emit(next)
      }
    },
    parts: fn(p, is_open, _props) {
      ffi.set_ref(parts_counter, ffi.get_ref(parts_counter) + 1)
      let trigger_id = component.part_id(p, "trigger")
      let panel_id = component.part_id(p, "panel")
      let trigger =
        component.enhance(
          p,
          [
            Attribute("id", trigger_id),
            Attribute("aria-expanded", case is_open {
              True -> "true"
              False -> "false"
            }),
            Attribute("aria-controls", panel_id),
          ],
          [
            view.static_handler(
              "click",
              view.default_event_options(),
              ToggleDisclosure,
            ),
          ],
        )
      let panel_attrs = case is_open {
        True -> [Attribute("id", panel_id), Attribute("role", "region")]
        False -> [
          Attribute("id", panel_id),
          Attribute("role", "region"),
          Attribute("hidden", ""),
        ]
      }
      let panel = component.enhance(p, panel_attrs, [])
      DisclosureParts(
        is_open: is_open,
        trigger_id: trigger_id,
        panel_id: panel_id,
        trigger: trigger,
        panel: panel,
      )
    },
  )
}

@target(javascript)
pub fn headless_disclosure_parts_scoped_ids_and_isolation_test() {
  let parent_renders = ffi.new_ref(0)
  let d1_parts_renders = ffi.new_ref(0)
  let d2_parts_renders = ffi.new_ref(0)

  let disclosure_a = make_disclosure(d1_parts_renders)
  let disclosure_b = make_disclosure(d2_parts_renders)

  let accordion_page =
    component.simple(
      name: "AccordionPage",
      init: fn() { step.stay(AccordionModel(parent_count: 0)) },
      update: fn(model, msg) {
        case msg {
          IncParent ->
            step.stay(AccordionModel(parent_count: model.parent_count + 1))
        }
      },
      view: fn(_ctx, model) {
        ffi.set_ref(parent_renders, ffi.get_ref(parent_renders) + 1)
        html.div([
          html.span([html.text("parent:" <> int.to_string(model.parent_count))])
            |> html.id("parent-count"),
          html.button([html.text("Inc Parent")])
            |> html.id("inc-parent")
            |> html.on_click(IncParent),
          // First headless instance: apply_part on trigger, html.with_part on panel
          component.headless_child(
            disclosure_a,
            "alpha",
            False,
            fn(_) { None },
            fn(parts) {
              html.section([
                html.button([html.text("Alpha Trigger")])
                  |> html.data("slot", "alpha-trigger")
                  |> component.apply_part(parts.trigger),
                html.div([html.text("Alpha Body")])
                  |> html.data("slot", "alpha-panel")
                  |> html.with_part(parts.panel),
              ])
            },
          ),
          // Second headless instance: html.with_part on trigger, apply_part on panel
          component.headless_child(
            disclosure_b,
            "beta",
            False,
            fn(_) { None },
            fn(parts) {
              html.section([
                html.button([html.text("Beta Trigger")])
                  |> html.data("slot", "beta-trigger")
                  |> html.with_part(parts.trigger),
                html.div([html.text("Beta Body")])
                  |> html.data("slot", "beta-panel")
                  |> component.apply_part(parts.panel),
              ])
            },
          ),
        ])
      },
    )

  let p = play.mount(accordion_page, Nil)

  // Locate both instances' triggers and panels
  let assert Some(alpha_btn) =
    play.query_by_attr(p, "data-slot", "alpha-trigger")
  let assert Some(alpha_panel) =
    play.query_by_attr(p, "data-slot", "alpha-panel")
  let assert Some(beta_btn) = play.query_by_attr(p, "data-slot", "beta-trigger")
  let assert Some(beta_panel) = play.query_by_attr(p, "data-slot", "beta-panel")

  // Scoped IDs from `component.part_id(p, ...)` are unique per instance and linked via aria-controls
  let assert Some(alpha_trig_id) = test_host.get_attr(alpha_btn, "id")
  let assert Some(alpha_panel_id) = test_host.get_attr(alpha_panel, "id")
  let assert Some(beta_trig_id) = test_host.get_attr(beta_btn, "id")
  let assert Some(beta_panel_id) = test_host.get_attr(beta_panel, "id")

  { alpha_trig_id != beta_trig_id } |> should.be_true
  { alpha_panel_id != beta_panel_id } |> should.be_true
  string.contains(alpha_trig_id, "alpha") |> should.be_true
  string.contains(beta_trig_id, "beta") |> should.be_true
  test_host.get_attr(alpha_btn, "aria-controls")
  |> should.equal(Some(alpha_panel_id))
  test_host.get_attr(beta_btn, "aria-controls")
  |> should.equal(Some(beta_panel_id))

  // Initial state: both closed (aria-expanded="false", hidden present)
  test_host.get_attr(alpha_btn, "aria-expanded") |> should.equal(Some("false"))
  test_host.get_attr(alpha_panel, "hidden") |> should.equal(Some(""))
  test_host.get_attr(beta_btn, "aria-expanded") |> should.equal(Some("false"))
  test_host.get_attr(beta_panel, "hidden") |> should.equal(Some(""))

  // Advance parent state first to prove parent state survives headless updates
  let assert Ok(True) = play.click_by_id(p, "inc-parent")
  let assert Ok(True) = play.click_by_id(p, "inc-parent")
  let assert Ok(m0) = play.model(p)
  m0.parent_count |> should.equal(2)

  let parent_renders_before = ffi.get_ref(parent_renders)
  let d1_before = ffi.get_ref(d1_parts_renders)
  let d2_before = ffi.get_ref(d2_parts_renders)

  // Click alpha trigger -> ONLY alpha updates; beta & parent are untouched!
  let assert Ok(True) = play.click_by_id(p, alpha_trig_id)

  test_host.get_attr(alpha_btn, "aria-expanded") |> should.equal(Some("true"))
  test_host.get_attr(alpha_panel, "hidden") |> should.equal(None)
  test_host.get_attr(beta_btn, "aria-expanded") |> should.equal(Some("false"))
  test_host.get_attr(beta_panel, "hidden") |> should.equal(Some(""))

  // Verify isolation: only alpha re-ran parts; parent kept state and did not re-render
  ffi.get_ref(d1_parts_renders) |> should.equal(d1_before + 1)
  ffi.get_ref(d2_parts_renders) |> should.equal(d2_before)
  ffi.get_ref(parent_renders) |> should.equal(parent_renders_before)
  let assert Ok(m1) = play.model(p)
  m1.parent_count |> should.equal(2)
  let assert Some(count_el) = play.query_by_id(p, "parent-count")
  test_host.text_content(count_el) |> should.equal("parent:2")

  // Click alpha trigger again -> closes alpha; beta still closed; parent still 2
  let assert Ok(True) = play.click_by_id(p, alpha_trig_id)
  test_host.get_attr(alpha_btn, "aria-expanded") |> should.equal(Some("false"))
  test_host.get_attr(alpha_panel, "hidden") |> should.equal(Some(""))
  test_host.get_attr(beta_btn, "aria-expanded") |> should.equal(Some("false"))
  let assert Ok(m2) = play.model(p)
  m2.parent_count |> should.equal(2)

  // Click beta trigger -> opens ONLY beta
  let assert Ok(True) = play.click_by_id(p, beta_trig_id)
  test_host.get_attr(beta_btn, "aria-expanded") |> should.equal(Some("true"))
  test_host.get_attr(beta_panel, "hidden") |> should.equal(None)
  test_host.get_attr(alpha_btn, "aria-expanded") |> should.equal(Some("false"))
  test_host.get_attr(alpha_panel, "hidden") |> should.equal(Some(""))
  ffi.get_ref(d2_parts_renders) |> should.equal(d2_before + 1)
  ffi.get_ref(parent_renders) |> should.equal(parent_renders_before)
  let assert Ok(m3) = play.model(p)
  m3.parent_count |> should.equal(2)

  play.dispose(p)
}

@target(javascript)
type LayeredHostMsg {
  ConsumerClicked
  HeadlessEmitted(Bool)
}

@target(javascript)
pub fn headless_part_composition_token_merge_and_event_layering_test() {
  let order = ffi.vec_new()

  let composed_disclosure =
    component.new_headless(
      name: "ComposedDisclosure",
      init: fn(open: Bool) { step.stay(open) },
      update: fn(open, msg, _props) {
        case msg {
          ToggleDisclosure -> {
            ffi.vec_push(order, "headless")
            let next = !open
            step.stay(next) |> step.emit(next)
          }
          SetDisclosure(next) -> step.stay(next) |> step.emit(next)
        }
      },
      parts: fn(ctx, open, _props) {
        let base_part =
          component.enhance_full(
            ctx,
            "hl-base shared-tok",
            [
              Attribute("aria-describedby", "hint-a"),
              Attribute("data-owner", "base"),
            ],
            [#("cursor", "pointer")],
            [],
            [],
          )
        let extra_part =
          component.enhance_full(
            ctx,
            "hl-extra shared-tok",
            [
              Attribute("aria-describedby", "hint-b hint-a"),
              Attribute("aria-expanded", case open {
                True -> "true"
                False -> "false"
              }),
              Attribute("data-owner", "extra"),
            ],
            [],
            [
              view.static_handler(
                "click",
                EventOptions(
                  ..view.default_event_options(),
                  prevent_default: PreventAlways,
                ),
                ToggleDisclosure,
              ),
            ],
            [],
          )
        component.compose_parts(base_part, extra_part)
      },
    )

  // Non-element node passed to apply_part is returned safely unchanged
  let plain_text = html.text("unchanged")
  let untouched = component.apply_part(plain_text, view.empty_part())
  untouched |> should.equal(plain_text)

  let host_comp =
    component.simple(
      name: "LayeredHost",
      init: fn() { step.stay(#(0, [])) },
      update: fn(state, msg) {
        let #(clicks, emitted) = state
        case msg {
          ConsumerClicked -> {
            ffi.vec_push(order, "consumer")
            step.stay(#(clicks + 1, emitted))
          }
          HeadlessEmitted(v) -> step.stay(#(clicks, list.append(emitted, [v])))
        }
      },
      view: fn(_ctx, state) {
        let #(clicks, _) = state
        html.div([
          component.headless_child(
            composed_disclosure,
            "c1",
            False,
            fn(v) { Some(HeadlessEmitted(v)) },
            fn(trigger_part) {
              html.button([html.text("Clicks:" <> int.to_string(clicks))])
              |> html.id("layered-btn")
              |> html.class("consumer-cls shared-tok")
              |> html.aria("describedby", "consumer-hint")
              |> html.on_click(ConsumerClicked)
              |> html.with_part(trigger_part)
            },
          ),
        ])
      },
    )

  let p = play.mount(host_comp, Nil)
  let assert Some(btn) = play.query_by_id(p, "layered-btn")

  // Token-list attrs (`class`, `aria-describedby`) merge additively without duplicates
  test_host.get_class(btn)
  |> should.equal("consumer-cls shared-tok hl-base hl-extra")
  test_host.get_attr(btn, "aria-describedby")
  |> should.equal(Some("consumer-hint hint-a hint-b"))
  // Regular attributes override in compose order (extra wins over base)
  test_host.get_attr(btn, "data-owner") |> should.equal(Some("extra"))
  test_host.get_style(btn, "cursor") |> should.equal(Some("pointer"))

  // Click runs headless BoundEvent BEFORE consumer on_click, and PreventAlways propagates
  let assert Ok(True) = play.click_by_id(p, "layered-btn")
  let assert Some(fire_res) = play.last_fire_result(p)
  fire_res.handled |> should.be_true
  fire_res.default_prevented |> should.be_true

  ffi.vec_to_list(order) |> should.equal(["headless", "consumer"])
  test_host.get_attr(btn, "aria-expanded") |> should.equal(Some("true"))
  play.model(p) |> should.equal(Ok(#(1, [True])))

  play.dispose(p)
}

// =============================================================================
// 2. `shares` / `reads` / `step.send` Fine-Grained Selective Re-Rendering
// =============================================================================

@target(javascript)
type ProviderModel {
  ProviderModel(open: Bool, touches: Int)
}

@target(javascript)
type ProviderMsg {
  Touch
  Open
  Close
}

@target(javascript)
type PokerMsg {
  SendTouch
  SendOpen
  SendClose
}

@target(javascript)
type OnChangeReaderMsg {
  ObservedOpen(Bool)
}

@target(javascript)
pub fn shares_reads_step_send_selective_rerender_test() {
  let open_key: step.SharedKey(Bool, ProviderMsg) =
    step.shared_key("test:provider-open")
  let open_read = step.to_read_key(open_key)

  let reader_renders = ffi.new_ref(0)
  let on_change_renders = ffi.new_ref(0)
  let on_change_events = ffi.vec_new()
  let unrelated_renders = ffi.new_ref(0)
  let poker_renders = ffi.new_ref(0)

  let reader_row =
    component.logic(
      name: "ReaderRow",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_read(open_read)
    |> component.with_view(fn(ctx, _m, _p) {
      ffi.set_ref(reader_renders, ffi.get_ref(reader_renders) + 1)
      let is_open = view.read_or(ctx, open_read, False)
      html.div([
        html.text(case is_open {
          True -> "OPEN"
          False -> "CLOSED"
        }),
      ])
      |> html.id("reader-row")
    })

  let on_change_reader =
    component.logic(
      name: "OnChangeReader",
      init: fn(_: Nil) { step.stay("init") },
      update: fn(_ctx, _m, msg) {
        case msg {
          ObservedOpen(v) -> {
            ffi.vec_push(on_change_events, v)
            step.stay(case v {
              True -> "seen-open"
              False -> "seen-closed"
            })
          }
        }
      },
    )
    |> component.with_read_on_change(open_read, fn(next) {
      Some(ObservedOpen(next))
    })
    |> component.with_view(fn(_ctx, label, _p) {
      ffi.set_ref(on_change_renders, ffi.get_ref(on_change_renders) + 1)
      html.span([html.text(label)]) |> html.id("onchange-row")
    })

  let unrelated_row =
    component.new(
      name: "UnrelatedRow",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      view: fn(_ctx, _m, _p) {
        ffi.set_ref(unrelated_renders, ffi.get_ref(unrelated_renders) + 1)
        html.span([html.text("STATIC")]) |> html.id("unrelated-row")
      },
    )

  let poker =
    component.new(
      name: "Poker",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, msg, _p) {
        case msg {
          SendTouch -> step.stay(m) |> step.send(open_key, Touch)
          SendOpen -> step.stay(m) |> step.send(open_key, Open)
          SendClose -> step.stay(m) |> step.send(open_key, Close)
        }
      },
      view: fn(_ctx, _m, _p) {
        ffi.set_ref(poker_renders, ffi.get_ref(poker_renders) + 1)
        html.div([
          html.button([html.text("Touch")])
            |> html.id("poke-touch")
            |> html.on_click(SendTouch),
          html.button([html.text("Open")])
            |> html.id("poke-open")
            |> html.on_click(SendOpen),
          html.button([html.text("Close")])
            |> html.id("poke-close")
            |> html.on_click(SendClose),
        ])
      },
    )

  let provider =
    component.logic(
      name: "Provider",
      init: fn(_: Nil) { step.stay(ProviderModel(open: False, touches: 0)) },
      update: fn(_ctx, model, msg) {
        case msg {
          Touch -> step.stay(ProviderModel(..model, touches: model.touches + 1))
          Open -> step.stay(ProviderModel(..model, open: True))
          Close -> step.stay(ProviderModel(..model, open: False))
        }
      },
    )
    |> component.with_shares(open_key, fn(m, _p) { m.open }, fn(msg) { msg })
    |> component.with_view(fn(_ctx, model, _p) {
      html.div([
        html.span([html.text("touches:" <> int.to_string(model.touches))])
          |> html.id("provider-touches"),
        component.child_plain(reader_row, "r1", Nil),
        component.child_plain(on_change_reader, "r2", Nil),
        component.child_plain(unrelated_row, "u1", Nil),
        component.child_plain(poker, "p1", Nil),
      ])
    })

  let p = play.mount(provider, Nil)

  // Initial mount renders each child once
  ffi.get_ref(reader_renders) |> should.equal(1)
  ffi.get_ref(on_change_renders) |> should.equal(1)
  ffi.get_ref(unrelated_renders) |> should.equal(1)
  ffi.get_ref(poker_renders) |> should.equal(1)

  let assert Some(reader_el) = play.query_by_id(p, "reader-row")
  let assert Some(touches_el) = play.query_by_id(p, "provider-touches")
  let assert Some(onchange_el) = play.query_by_id(p, "onchange-row")
  test_host.text_content(reader_el) |> should.equal("CLOSED")
  test_host.text_content(touches_el) |> should.equal("touches:0")
  test_host.text_content(onchange_el) |> should.equal("init")

  // Poker sends `Touch` twice -> Provider updates `touches`, but `open` is unchanged!
  // ReaderRow, OnChangeReader, UnrelatedRow, and Poker MUST NOT re-render!
  let assert Ok(True) = play.click_by_id(p, "poke-touch")
  let assert Ok(True) = play.click_by_id(p, "poke-touch")

  play.model(p) |> should.equal(Ok(ProviderModel(open: False, touches: 2)))
  test_host.text_content(touches_el) |> should.equal("touches:2")
  test_host.text_content(reader_el) |> should.equal("CLOSED")
  ffi.get_ref(reader_renders) |> should.equal(1)
  ffi.get_ref(on_change_renders) |> should.equal(1)
  ffi.vec_to_list(on_change_events) |> should.equal([])
  ffi.get_ref(unrelated_renders) |> should.equal(1)
  ffi.get_ref(poker_renders) |> should.equal(1)

  // Poker sends `Open` -> shared `open` flips False -> True!
  // ReaderRow & OnChangeReader MUST update; UnrelatedRow & Poker still do NOT re-render!
  let assert Ok(True) = play.click_by_id(p, "poke-open")

  play.model(p) |> should.equal(Ok(ProviderModel(open: True, touches: 2)))
  test_host.text_content(reader_el) |> should.equal("OPEN")
  test_host.text_content(onchange_el) |> should.equal("seen-open")
  ffi.get_ref(reader_renders) |> should.equal(2)
  let on_change_after_open = ffi.get_ref(on_change_renders)
  { on_change_after_open > 1 } |> should.be_true
  ffi.vec_to_list(on_change_events) |> should.equal([True])
  ffi.get_ref(unrelated_renders) |> should.equal(1)
  ffi.get_ref(poker_renders) |> should.equal(1)

  // Sending `Open` again (no change) and `Touch` again -> still zero extra renders
  let assert Ok(True) = play.click_by_id(p, "poke-open")
  let assert Ok(True) = play.click_by_id(p, "poke-touch")
  test_host.text_content(touches_el) |> should.equal("touches:3")
  ffi.get_ref(reader_renders) |> should.equal(2)
  ffi.get_ref(on_change_renders) |> should.equal(on_change_after_open)
  ffi.vec_to_list(on_change_events) |> should.equal([True])

  // Poker sends `Close` -> shared `open` flips True -> False -> readers update again!
  let assert Ok(True) = play.click_by_id(p, "poke-close")
  test_host.text_content(reader_el) |> should.equal("CLOSED")
  test_host.text_content(onchange_el) |> should.equal("seen-closed")
  ffi.get_ref(reader_renders) |> should.equal(3)
  { ffi.get_ref(on_change_renders) > on_change_after_open } |> should.be_true
  ffi.vec_to_list(on_change_events) |> should.equal([True, False])
  ffi.get_ref(unrelated_renders) |> should.equal(1)

  play.dispose(p)
}

@target(javascript)
type ScopeMsg {
  SetScope(String)
}

@target(javascript)
type ScopePokerMsg {
  PokeScope(String)
}

@target(javascript)
pub fn shares_reads_optional_and_nested_shadowing_test() {
  let scope_key: step.SharedKey(String, ScopeMsg) =
    step.shared_key("test:scope-label")
  let scope_read = step.to_read_key(scope_key)

  let opt_reader =
    component.logic(
      name: "OptReader",
      init: fn(_: String) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_read_optional(scope_read)
    |> component.with_view(fn(ctx, _m, id_str: String) {
      let label = view.read_or(ctx, scope_read, "fallback")
      html.span([html.text(label)]) |> html.id(id_str)
    })

  let scope_poker =
    component.new(
      name: "ScopePoker",
      init: fn(_) { step.stay(Nil) },
      update: fn(m, msg, _p) {
        case msg {
          PokeScope(next) ->
            step.stay(m) |> step.send(scope_key, SetScope(next))
        }
      },
      view: fn(_ctx, _m, target_val: String) {
        html.button([html.text("Set " <> target_val)])
        |> html.id("btn-" <> target_val)
        |> html.on_click(PokeScope(target_val))
      },
    )

  // Standalone optional reader without any provider gets its fallback default
  let standalone = play.mount(opt_reader, "alone")
  let assert Some(alone_el) = play.query_by_id(standalone, "alone")
  test_host.text_content(alone_el) |> should.equal("fallback")
  play.dispose(standalone)

  // Nested provider shadows outer provider for its subtree and intercepts step.send
  let inner_provider =
    component.logic(
      name: "InnerScope",
      init: fn(initial: String) { step.stay(initial) },
      update: fn(_ctx, _m, msg) {
        case msg {
          SetScope(v) -> step.stay(v)
        }
      },
    )
    |> component.with_shares(scope_key, fn(m, _p) { m }, fn(msg) { msg })
    |> component.with_view(fn(_ctx, _m, _p) {
      html.div([
        component.child_plain(opt_reader, "in-r", "inner-read"),
        component.child_plain(scope_poker, "in-p", "inner-updated"),
      ])
    })

  let outer_provider =
    component.logic(
      name: "OuterScope",
      init: fn(initial: String) { step.stay(initial) },
      update: fn(_ctx, _m, msg) {
        case msg {
          SetScope(v) -> step.stay(v)
        }
      },
    )
    |> component.with_shares(scope_key, fn(m, _p) { m }, fn(msg) { msg })
    |> component.with_view(fn(_ctx, _m, _p) {
      html.div([
        component.child_plain(opt_reader, "out-r", "outer-read"),
        component.child_plain(inner_provider, "inner", "inner-init"),
      ])
    })

  let p = play.mount(outer_provider, "outer-init")
  let assert Some(outer_el) = play.query_by_id(p, "outer-read")
  let assert Some(inner_el) = play.query_by_id(p, "inner-read")
  test_host.text_content(outer_el) |> should.equal("outer-init")
  test_host.text_content(inner_el) |> should.equal("inner-init")

  // Inner poker updates ONLY inner provider; outer provider stays "outer-init"
  let assert Ok(True) = play.click_by_id(p, "btn-inner-updated")
  test_host.text_content(inner_el) |> should.equal("inner-updated")
  test_host.text_content(outer_el) |> should.equal("outer-init")

  play.dispose(p)
}

// =============================================================================
// 3. `server.render_to_html` Escaping, Void Tags, Boolean Attrs, Absent Class & Full Composition
// =============================================================================

@target(javascript)
pub fn server_render_escaping_void_boolean_and_absent_class_test() {
  let ssr_comp =
    component.simple(
      name: "EscapingPage",
      init: fn() { step.stay(Nil) },
      update: fn(m, _msg: Nil) { step.stay(m) },
      view: fn(_ctx, _m) {
        html.div([
          // XSS-safe text escaping
          html.p([html.text("<script>alert(\"xss\") & 'boom'</script>")])
            |> html.id("xss-text"),
          // XSS-safe attribute escaping
          html.span([html.text("safe")])
            |> html.id("xss-attr")
            |> html.title("\" onclick=\"alert(1)\" < & >"),
          // Blocked URL sanitization vs safe URL escaping
          html.a([html.text("bad-js")])
            |> html.id("bad-link")
            |> html.href("javascript:alert(1)"),
          html.img()
            |> html.id("bad-img")
            |> html.src("  vbscript:evil()")
            |> html.alt("pic"),
          html.a([html.text("good")])
            |> html.id("good-link")
            |> html.href("https://example.com/?a=1&b=2"),
          // Void tags (must NOT emit closing tags)
          html.input()
            |> html.type_("checkbox")
            |> html.name("agree")
            |> html.checked(True),
          html.br(),
          html.hr(),
          html.img() |> html.src("/logo.png") |> html.alt("Lui"),
          // Textarea controlled value escapes HTML inside body
          html.textarea() |> html.value("<b>raw & bold</b>"),
          // Standard HTML boolean attrs (`hidden`, `disabled`) vs custom `data-done`
          html.div([html.text("secret")])
            |> html.id("hidden-true")
            |> html.hidden(True)
            |> html.disabled(True),
          html.div([html.text("visible")])
            |> html.id("hidden-false")
            |> html.hidden(False)
            |> html.disabled(False),
          html.div([html.text("done")])
            |> html.id("data-done-true")
            |> html.bool_attr("data-done", True),
          html.div([html.text("pending")])
            |> html.id("data-done-false")
            |> html.bool_attr("data-done", False),
          // Absent class omitted vs explicit class rendered
          html.p([html.text("no-class-default")]),
          html.p([html.text("empty-class")])
            |> html.class("")
            |> html.class_if("never", False),
          html.p([html.text("with-class")])
            |> html.class("card primary"),
        ])
      },
    )

  let ssr = server.render_to_html(ssr_comp, Nil)

  // 1. XSS-safe text escaping
  string.contains(
    ssr.html,
    "<p id=\"xss-text\">&lt;script&gt;alert(\"xss\") &amp; 'boom'&lt;/script&gt;</p>",
  )
  |> should.be_true
  string.contains(ssr.html, "<script>") |> should.be_false

  // 2. XSS-safe attribute escaping
  string.contains(
    ssr.html,
    "<span id=\"xss-attr\" title=\"&quot; onclick=&quot;alert(1)&quot; &lt; &amp; &gt;\">safe</span>",
  )
  |> should.be_true

  // 3. Blocked URLs stripped; safe URL preserved with escaped `&`
  string.contains(ssr.html, "javascript:") |> should.be_false
  string.contains(ssr.html, "vbscript:") |> should.be_false
  string.contains(ssr.html, "<a id=\"bad-link\">bad-js</a>") |> should.be_true
  string.contains(ssr.html, "<img id=\"bad-img\" alt=\"pic\">")
  |> should.be_true
  string.contains(
    ssr.html,
    "<a id=\"good-link\" href=\"https://example.com/?a=1&amp;b=2\">good</a>",
  )
  |> should.be_true

  // 4. Void tags emit no closing tags, textarea escapes body
  string.contains(ssr.html, "<input type=\"checkbox\" name=\"agree\" checked>")
  |> should.be_true
  string.contains(ssr.html, "<br><hr><img src=\"/logo.png\" alt=\"Lui\">")
  |> should.be_true
  string.contains(ssr.html, "</input>") |> should.be_false
  string.contains(ssr.html, "</br>") |> should.be_false
  string.contains(ssr.html, "</hr>") |> should.be_false
  string.contains(ssr.html, "</img>") |> should.be_false
  string.contains(
    ssr.html,
    "<textarea>&lt;b&gt;raw &amp; bold&lt;/b&gt;</textarea>",
  )
  |> should.be_true

  // 5. Boolean attrs: `hidden`/`disabled` are valueless; `data-done` uses `=""`; False omits both
  string.contains(
    ssr.html,
    "<div id=\"hidden-true\" hidden disabled>secret</div>",
  )
  |> should.be_true
  string.contains(ssr.html, "hidden=\"\"") |> should.be_false
  string.contains(ssr.html, "<div id=\"hidden-false\">visible</div>")
  |> should.be_true
  string.contains(
    ssr.html,
    "<div id=\"data-done-true\" data-done=\"\">done</div>",
  )
  |> should.be_true
  string.contains(ssr.html, "<div id=\"data-done-false\">pending</div>")
  |> should.be_true

  // 6. Absent / empty `class` is omitted completely
  string.contains(ssr.html, "<p>no-class-default</p>") |> should.be_true
  string.contains(ssr.html, "<p>empty-class</p>") |> should.be_true
  string.contains(ssr.html, "class=\"\"") |> should.be_false
  string.contains(ssr.html, "<p class=\"card primary\">with-class</p>")
  |> should.be_true
}

@target(javascript)
pub fn server_render_full_composition_nested_headless_shared_slots_head_error_test() {
  let banner_key: step.ReadKey(String) = step.read_key("ssr:banner")
  let missing_key: step.ReadKey(String) = step.read_key("ssr:missing")

  let d_counter = ffi.new_ref(0)
  let disclosure = make_disclosure(d_counter)

  // Shared reader component rendered inside a slot
  let banner_reader =
    component.logic(
      name: "BannerReader",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_read(banner_key)
    |> component.with_view(fn(ctx, _m, _p) {
      let val = view.read_or(ctx, banner_key, "NONE")
      html.strong([html.text("SHARED:" <> val)]) |> html.id("ssr-shared")
    })

  // Nested card component with slots, state codec, and child head entries
  let card_shell =
    component.logic(
      name: "CardShell",
      init: fn(seed: Int) { step.stay(seed) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_state_codec(codec.int())
    |> component.with_head(fn(_m, _p) {
      [
        head.Title("Dashboard"),
        head.Meta("description", "SSR <safe> & \"quoted\""),
      ]
    })
    |> component.with_view(fn(_ctx, count, _p) {
      html.article([
        html.header([view.slot("header")]),
        html.div([
          html.span([html.text("count:" <> int.to_string(count))]),
          view.slot("body"),
        ])
          |> html.class("card-body"),
      ])
    })

  // Crashing child with component-level `on_error` and state codec (state must roll back!)
  let crashing_child =
    component.logic(
      name: "CrashingWidget",
      init: fn(_: Nil) { step.stay("leaked-state") },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_state_codec(codec.string())
    |> component.with_view(fn(_ctx, _m, _p) {
      html.div([
        html.span([html.text("PARTIAL_MUST_ROLLBACK")]),
        html.lazy("crash", 1, fn(_) {
          let _ = throw_error("widget-exploded")
          html.empty()
        }),
      ])
    })
    |> component.with_on_error(fn(err) {
      html.div([html.text("COMP_FALLBACK:" <> err)]) |> html.id("comp-fb")
    })

  // Child missing required shared key -> caught by parent `ChildOptions` fallback
  let missing_read_child =
    component.logic(
      name: "MissingReadChild",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_read(missing_key)
    |> component.with_view(fn(_ctx, _m, _p) { html.div([html.text("NEVER")]) })

  // Failing headless component -> caught by `HeadlessOptions` fallback
  let failing_headless =
    component.new_headless(
      name: "BrokenHeadless",
      init: fn(_) {
        let _ = throw_error("headless-crash")
        step.stay(Nil)
      },
      update: fn(m, _msg: Nil, _p) { step.stay(m) },
      parts: fn(_ctx, _m, _p) { Nil },
    )

  let root_page =
    component.logic(
      name: "SsrApp",
      init: fn(_: Nil) { step.stay("SSR-BANNER") },
      update: fn(_ctx, m, _msg: Nil) { step.stay(m) },
    )
    |> component.with_shares_readonly(banner_key, fn(m, _p) { m })
    |> component.with_head(fn(_m, _p) {
      [
        head.TitleTemplate("%s | Lui"),
        head.Lang("en"),
        head.Dir(head.Ltr),
        head.HtmlClass("app-shell"),
        head.BodyData("data-theme", "dark"),
        head.JsonLd("{\"msg\":\"</script>\"}", Some("ld-main")),
      ]
    })
    |> component.with_view(fn(_ctx, _banner, _p) {
      html.main([
        // Nested component with named slots + shared reader inside slot + headless inside slot
        component.child_with(
          card_shell,
          42,
          component.child_options("main-card")
            |> component.with_slots([
              #("header", html.h1([html.text("Slot Header")])),
              #(
                "body",
                html.fragment([
                  component.child_plain(banner_reader, "br", Nil),
                  component.headless_child(
                    disclosure,
                    "faq",
                    False,
                    fn(_) { None },
                    fn(parts) {
                      html.div([
                        html.button([html.text("FAQ")])
                          |> html.with_part(parts.trigger),
                        html.div([html.text("FAQ Answer")])
                          |> component.apply_part(parts.panel),
                      ])
                    },
                  ),
                ]),
              ),
            ]),
        ),
        // Error fallbacks
        component.child_plain(crashing_child, "boom", Nil),
        component.child_with(
          missing_read_child,
          Nil,
          component.child_options("miss")
            |> component.with_fallback(fn(err) {
              html.span([html.text("PARENT_FALLBACK:" <> err)])
              |> html.id("parent-fb")
            }),
        ),
        component.headless_child_with(
          failing_headless,
          Nil,
          component.headless_options("hl-boom")
            |> component.with_headless_fallback(fn(err) {
              html.span([html.text("HL_FALLBACK:" <> err)])
              |> html.id("hl-fb")
            }),
          fn(_) { html.div([]) },
        ),
      ])
    })

  let ssr = server.render_to_html(root_page, Nil)

  // Nested component + slots + shared state + headless parts all rendered cleanly
  string.contains(ssr.html, "<header><h1>Slot Header</h1></header>")
  |> should.be_true
  string.contains(ssr.html, "<span>count:42</span>") |> should.be_true
  string.contains(
    ssr.html,
    "<strong id=\"ssr-shared\">SHARED:SSR-BANNER</strong>",
  )
  |> should.be_true
  string.contains(ssr.html, "aria-expanded=\"false\"") |> should.be_true
  string.contains(ssr.html, " role=\"region\" hidden>FAQ Answer</div>")
  |> should.be_true

  // Error boundaries rendered and partial pre-throw HTML rolled back
  string.contains(ssr.html, "PARTIAL_MUST_ROLLBACK") |> should.be_false
  string.contains(ssr.html, "COMP_FALLBACK:widget-exploded") |> should.be_true
  string.contains(
    ssr.html,
    "PARENT_FALLBACK:Missing required shared state owner for key: ",
  )
  |> should.be_true
  string.contains(ssr.html, "/ssr:missing") |> should.be_true
  string.contains(ssr.html, "HL_FALLBACK:headless-crash") |> should.be_true

  // State JSON keeps healthy CardShell state and rolled back CrashingWidget state
  let assert Ok(parsed) = hydrate.parse_state(ssr.state_json)
  let card_path = "SsrApp[]/CardShell[main-card]"
  let crash_path = "SsrApp[]/CrashingWidget[boom]"
  hydrate.state_at(parsed, card_path) |> option.is_some |> should.be_true
  hydrate.state_at(parsed, crash_path) |> option.is_none |> should.be_true
  let assert Some(raw_card) = hydrate.state_at(parsed, card_path)
  codec.from_dynamic(codec.int(), raw_card) |> should.equal(Ok(42))

  // Head folding + render_head_markup (title template, meta escaping, script-safe JSON-LD, html/body attrs)
  ssr.head.title |> should.equal(Some("Dashboard | Lui"))
  ssr.head.lang |> should.equal(Some("en"))
  ssr.head.dir |> should.equal(Some(head.Ltr))

  let hm = server.render_head_markup(ssr.head)
  string.contains(hm.head_html, "<title>Dashboard | Lui</title>")
  |> should.be_true
  string.contains(
    hm.head_html,
    "content=\"SSR &lt;safe&gt; &amp; &quot;quoted&quot;\"",
  )
  |> should.be_true
  string.contains(hm.head_html, "\\u003c/script>") |> should.be_true
  string.contains(hm.head_html, "{\"msg\":\"</script>\"}") |> should.be_false
  string.contains(hm.html_attrs, "lang=\"en\"") |> should.be_true
  string.contains(hm.html_attrs, "dir=\"ltr\"") |> should.be_true
  string.contains(hm.html_attrs, "class=\"app-shell\"") |> should.be_true
  hm.body_attrs |> should.equal("data-theme=\"dark\"")
}

// =============================================================================
// 4. `hydrate` Adoption Using `TestHost` (`runtime.hydrate_root`)
// =============================================================================

@target(javascript)
type HydrateMsg {
  HydrateInc
}

@target(javascript)
type HydrateModel {
  HydrateModel(count: Int, status: String)
}

@target(javascript)
pub fn hydrate_root_test_host_adoption_preserves_node_ids_and_live_clicks_test() {
  let init_calls = ffi.new_ref(0)
  let hydrate_codec =
    codec.json(
      encode: fn(m: HydrateModel) { json.int(m.count) },
      decode: decode.map(decode.int, fn(count) {
        HydrateModel(count: count, status: "restored")
      }),
    )

  let counter_card =
    component.logic(
      name: "HydrateCard",
      init: fn(start: Int) {
        ffi.set_ref(init_calls, ffi.get_ref(init_calls) + 1)
        step.stay(HydrateModel(count: start, status: "initial"))
      },
      update: fn(_ctx, model, msg) {
        case msg {
          HydrateInc ->
            step.stay(HydrateModel(count: model.count + 1, status: "clicked"))
        }
      },
    )
    |> component.with_state_codec(hydrate_codec)
    |> component.with_view(fn(_ctx, model, _p) {
      html.section([
        html.h2([html.text("Count: " <> int.to_string(model.count))])
          |> html.id("h-title"),
        html.button([html.text("Increment")])
          |> html.id("h-btn")
          |> html.type_("button")
          |> html.on_click(HydrateInc),
        html.span([html.text(model.status)]) |> html.id("h-status"),
      ])
      |> html.id("h-card")
      |> html.class("hydrate-card")
    })

  // Produce real SSR state_json for count=5 so hydration restores state & skips init
  let ssr = server.render_to_html(counter_card, 5)
  // Reset init_calls after SSR run so we can verify hydration skips `init`
  ffi.set_ref(init_calls, 0)

  // Pre-populate `TestHost` with matching DOM tree + an extra trailing SSR comment
  let #(hydration_host, tree) = test_host.make_hydration_host()
  let host = hydration_host.host

  let pre_section = host.create_element("section")
  host.set_attr(pre_section, "id", "h-card")
  host.set_class(pre_section, "hydrate-card")

  let pre_h2 = host.create_element("h2")
  host.set_attr(pre_h2, "id", "h-title")
  let pre_h2_text = host.create_text("Count: 5")
  host.append_child(pre_h2, pre_h2_text)

  let pre_btn = host.create_element("button")
  host.set_attr(pre_btn, "id", "h-btn")
  host.set_attr(pre_btn, "type", "button")
  let pre_btn_text = host.create_text("Increment")
  host.append_child(pre_btn, pre_btn_text)

  let pre_span = host.create_element("span")
  host.set_attr(pre_span, "id", "h-status")
  let pre_span_text = host.create_text("restored")
  host.append_child(pre_span, pre_span_text)

  let stale_comment = host.create_comment("ssr-trailing-comment")

  host.append_child(pre_section, pre_h2)
  host.append_child(pre_section, pre_btn)
  host.append_child(pre_section, pre_span)
  host.append_child(tree.root, pre_section)
  host.append_child(tree.root, stale_comment)

  // Record every pre-hydration TestNode ID
  let section_id = test_host.node_id(pre_section)
  let h2_id = test_host.node_id(pre_h2)
  let h2_text_id = test_host.node_id(pre_h2_text)
  let btn_id = test_host.node_id(pre_btn)
  let btn_text_id = test_host.node_id(pre_btn_text)
  let span_id = test_host.node_id(pre_span)
  let span_text_id = test_host.node_id(pre_span_text)

  // Hydrate onto the pre-populated TestHost root via `play.hydrate`
  let opts =
    hydrate.default_options()
    |> hydrate.with_state_json(ssr.state_json)
  let p = play.hydrate(hydration_host, tree, counter_card, 0, opts)

  // Adopted immediately, state restored (count=5, status="restored"), init skipped!
  play.is_adopted(p) |> should.be_true
  ffi.get_ref(init_calls) |> should.equal(0)

  // Extra trailing comment was drained from root container
  list.length(test_host.get_children(tree.root)) |> should.equal(1)

  // Every matched element AND text node preserved its exact TestNode ID in place!
  let assert Some(adopted_section) = play.query_by_id(p, "h-card")
  let assert Some(adopted_h2) = play.query_by_id(p, "h-title")
  let assert Some(adopted_btn) = play.query_by_id(p, "h-btn")
  let assert Some(adopted_span) = play.query_by_id(p, "h-status")

  test_host.node_id(adopted_section) |> should.equal(section_id)
  test_host.node_id(adopted_h2) |> should.equal(h2_id)
  test_host.node_id(adopted_btn) |> should.equal(btn_id)
  test_host.node_id(adopted_span) |> should.equal(span_id)

  let assert [adopted_h2_text] = test_host.get_children(adopted_h2)
  let assert [adopted_btn_text] = test_host.get_children(adopted_btn)
  let assert [adopted_span_text] = test_host.get_children(adopted_span)
  test_host.node_id(adopted_h2_text) |> should.equal(h2_text_id)
  test_host.node_id(adopted_btn_text) |> should.equal(btn_text_id)
  test_host.node_id(adopted_span_text) |> should.equal(span_text_id)
  test_host.text_content(adopted_h2) |> should.equal("Count: 5")
  test_host.text_content(adopted_span) |> should.equal("restored")

  // Clicking the PRE-EXISTING button TestNode triggers live updates in place!
  play.click_node(p, pre_btn) |> should.be_true

  test_host.text_content(adopted_h2) |> should.equal("Count: 6")
  test_host.text_content(adopted_span) |> should.equal("clicked")

  // Click a second time and re-verify all TestNode IDs remain identical
  play.click_node(p, pre_btn) |> should.be_true

  test_host.text_content(adopted_h2) |> should.equal("Count: 7")
  let assert Some(after_h2) = play.query_by_id(p, "h-title")
  let assert Some(after_btn) = play.query_by_id(p, "h-btn")
  let assert Some(after_span) = play.query_by_id(p, "h-status")
  test_host.node_id(after_h2) |> should.equal(h2_id)
  test_host.node_id(after_btn) |> should.equal(btn_id)
  test_host.node_id(after_span) |> should.equal(span_id)
  let assert [after_h2_text] = test_host.get_children(after_h2)
  test_host.node_id(after_h2_text) |> should.equal(h2_text_id)

  play.dispose(p)
  test_host.is_disposed(tree) |> should.be_true
}

@target(javascript)
pub fn hydrate_root_test_host_replaces_mismatched_tag_and_adopts_siblings_test() {
  let comp =
    component.simple(
      name: "MismatchCard",
      init: fn() { step.stay(0) },
      update: fn(n, msg: HydrateMsg) {
        case msg {
          HydrateInc -> step.stay(n + 1)
        }
      },
      view: fn(_ctx, n) {
        html.div([
          html.p([html.text("val:" <> int.to_string(n))]) |> html.id("m-val"),
          html.button([html.text("Go")])
            |> html.id("m-btn")
            |> html.on_click(HydrateInc),
          html.footer([html.text("end")]) |> html.id("m-foot"),
        ])
        |> html.id("m-root")
      },
    )

  let #(hydration_host, tree) = test_host.make_hydration_host()
  let host = hydration_host.host
  let pre_root = host.create_element("div")
  let pre_p = host.create_element("p")
  host.append_child(pre_p, host.create_text("val:0"))
  // Intentionally wrong tag (`span` instead of `button`)
  let wrong_span = host.create_element("span")
  host.append_child(wrong_span, host.create_text("Go"))
  let pre_footer = host.create_element("footer")
  host.append_child(pre_footer, host.create_text("end"))

  host.append_child(pre_root, pre_p)
  host.append_child(pre_root, wrong_span)
  host.append_child(pre_root, pre_footer)
  host.append_child(tree.root, pre_root)

  let root_id = test_host.node_id(pre_root)
  let p_id = test_host.node_id(pre_p)
  let wrong_id = test_host.node_id(wrong_span)
  let footer_id = test_host.node_id(pre_footer)

  let p =
    play.hydrate(hydration_host, tree, comp, Nil, hydrate.default_options())

  let assert Some(adopted_root) = play.query_by_id(p, "m-root")
  let assert Some(adopted_p) = play.query_by_id(p, "m-val")
  let assert Some(new_btn) = play.query_by_id(p, "m-btn")
  let assert Some(adopted_footer) = play.query_by_id(p, "m-foot")

  // Matching parent & siblings kept their IDs; mismatched middle element was replaced
  test_host.node_id(adopted_root) |> should.equal(root_id)
  test_host.node_id(adopted_p) |> should.equal(p_id)
  test_host.node_id(adopted_footer) |> should.equal(footer_id)
  { test_host.node_id(new_btn) != wrong_id } |> should.be_true
  test_host.tag_name(new_btn) |> should.equal("button")

  // Replaced button is wired and interactive
  play.click_node(p, new_btn) |> should.be_true
  test_host.text_content(adopted_p) |> should.equal("val:1")

  play.dispose(p)
}

// =============================================================================
// 5. `Story`, `Scene`, `Play` Testing Helpers End-to-End
// =============================================================================

@target(javascript)
type CounterStoryMsg {
  StoryInc
  StoryDec
  StorySave
  StoryClamp(Int)
}

@target(javascript)
type CounterStoryEvent {
  StorySaved(Int)
}

@target(javascript)
type AuditMsg {
  AuditSaved(Int)
}

@target(javascript)
pub fn story_helper_end_to_end_test() {
  let limit_key: step.ReadKey(Int) = step.read_key("story:limit")
  let audit_key: step.SharedKey(Nil, AuditMsg) = step.shared_key("story:audit")

  let bounded_logic =
    component.logic(
      name: "BoundedCounter",
      init: fn(start: Int) { step.stay(start) },
      update: fn(ctx, count, msg) {
        let max_limit = component.update_read_or(ctx, limit_key, 3)
        case msg {
          StoryInc ->
            case count < max_limit {
              True -> step.stay(count + 1)
              False -> step.stay(count)
            }
          StoryDec ->
            case count > 0 {
              True -> step.stay(count - 1)
              False -> step.stay(count)
            }
          StorySave ->
            step.stay(count)
            |> step.emit(StorySaved(count))
            |> step.run(command.noop_task("persist_count", fn() { Nil }))
            |> step.send(audit_key, AuditSaved(count))
            |> step.view_transition(["count-save"])
          StoryClamp(next_limit) ->
            case count > next_limit {
              True -> step.stay(next_limit)
              False -> step.stay(count)
            }
        }
      },
    )
    |> component.with_read_on_change(limit_key, fn(new_limit) {
      Some(StoryClamp(new_limit))
    })
    |> component.with_head(fn(count, label_start) {
      [
        head.Title(
          "Counter "
          <> int.to_string(count)
          <> " (from "
          <> int.to_string(label_start)
          <> ")",
        ),
      ]
    })

  let bounded_comp =
    bounded_logic
    |> component.with_view(fn(_ctx, count, _p) {
      html.span([html.text(int.to_string(count))])
    })

  // 1. `story.start` with shared state, send/send_all, effects, head, notify_shared, clear_effects
  let s =
    story.start(bounded_comp, 0)
    |> story.with_shared(limit_key, 3)
    |> story.send_all([StoryInc, StoryInc, StoryInc, StoryInc])

  story.model(s) |> should.equal(3)
  story.props(s) |> should.equal(0)

  let s = story.send(s, StorySave)
  story.emitted(s) |> should.equal([StorySaved(3)])
  story.command_names(s) |> should.equal(["persist_count"])
  story.owner_sends_for(s, audit_key) |> should.equal([AuditSaved(3)])
  story.view_transition(s) |> should.equal(Some(["count-save"]))
  story.head(s).title |> should.equal(Some("Counter 3 (from 0)"))

  // `notify_shared` triggers `with_read_on_change` -> clamps 3 down to 2
  let s =
    s
    |> story.clear_effects
    |> story.update_props(10)
    |> story.notify_shared(limit_key, 2)
  story.model(s) |> should.equal(2)
  story.props(s) |> should.equal(10)
  story.emitted(s) |> should.equal([])
  story.command_names(s) |> should.equal([])
  story.owner_sends_for(s, audit_key) |> should.equal([])
  story.head(s).title |> should.equal(Some("Counter 2 (from 10)"))

  // `given` jumps directly to a target model
  let s = story.given(s, 1) |> story.send(StoryDec)
  story.model(s) |> should.equal(0)

  // 2. `story.start_logic` & `story.start_headless`
  let ls = story.start_logic(bounded_logic, 1) |> story.send(StoryInc)
  story.model(ls) |> should.equal(2)

  let d_counter = ffi.new_ref(0)
  let hs =
    story.start_headless(make_disclosure(d_counter), False)
    |> story.send(ToggleDisclosure)
  story.model(hs) |> should.equal(True)
  story.emitted(hs) |> should.equal([True])

  // 3. `story.explore` BFS state-space invariant verification
  let msgs = fn(_m) { [StoryInc, StoryDec] }
  let ok_res =
    story.explore(bounded_comp, 0, msgs, fn(m) { m >= 0 && m <= 3 }, 10, 50)
  ok_res |> should.equal(Ok(4))

  let fail_res = story.explore(bounded_comp, 0, msgs, fn(m) { m < 2 }, 10, 50)
  fail_res |> should.equal(Error([StoryInc, StoryInc]))
}

@target(javascript)
type ProfileMsg {
  NameChanged(String)
  ToggleNotify
  SubmitProfile
  RoleUpdated(String)
}

@target(javascript)
type ProfileModel {
  ProfileModel(name: String, notify: Bool, role_seen: String, saves: Int)
}

@target(javascript)
type ProfileEvent {
  ProfileSubmitted(String)
}

@target(javascript)
type RoleOwnerMsg {
  RequestPromotion(String)
}

@target(javascript)
pub fn scene_helper_end_to_end_test() {
  let role_key: step.SharedKey(String, RoleOwnerMsg) =
    step.shared_key("scene:role")
  let role_read = step.to_read_key(role_key)

  let dummy_badge =
    component.simple(
      name: "AvatarBadge",
      init: fn() { step.stay(Nil) },
      update: fn(m, _msg: Nil) { step.stay(m) },
      view: fn(_ctx, _m) { html.span([html.text("avatar")]) },
    )

  let profile_card =
    component.logic(
      name: "ProfileCard",
      init: fn(initial_name: String) {
        step.stay(ProfileModel(
          name: initial_name,
          notify: False,
          role_seen: "",
          saves: 0,
        ))
      },
      update: fn(_ctx, model, msg) {
        case msg {
          NameChanged(next) -> step.stay(ProfileModel(..model, name: next))
          ToggleNotify ->
            step.stay(ProfileModel(..model, notify: !model.notify))
          SubmitProfile ->
            step.stay(ProfileModel(..model, saves: model.saves + 1))
            |> step.emit(ProfileSubmitted(model.name))
            |> step.send(role_key, RequestPromotion(model.name))
          RoleUpdated(r) -> step.stay(ProfileModel(..model, role_seen: r))
        }
      },
    )
    |> component.with_read_on_change(role_read, fn(r) { Some(RoleUpdated(r)) })
    |> component.with_head(fn(m, _p) { [head.Title("Profile: " <> m.name)] })
    |> component.with_view(fn(ctx, model, _p) {
      let role = view.read_or(ctx, role_read, "guest")
      let saving = view.is_running(ctx, "save_profile")
      let input_id = view.id(ctx, "name-input")
      html.section([
        html.h2([html.text(model.name <> " (" <> role <> ")")])
          |> html.data("testid", "profile-heading"),
        html.input()
          |> html.id(input_id)
          |> html.value(model.name)
          |> html.on_input(NameChanged),
        html.input()
          |> html.id("notify-chk")
          |> html.type_("checkbox")
          |> html.checked(model.notify)
          |> html.on_click(ToggleNotify),
        html.div([
          html.span([
            html.text(case saving {
              True -> "Saving..."
              False -> "Save Profile"
            }),
          ])
          |> html.class("btn-label"),
        ])
          |> html.id("save-wrapper")
          |> html.class("action-box")
          |> html.on_click(SubmitProfile),
        html.div([view.slot("actions")]) |> html.id("slot-host"),
        component.child_plain(dummy_badge, "av1", Nil),
      ])
    })

  let sc =
    scene.render(profile_card, "Ada")
    |> scene.with_path("App/ProfileCard[main]")
    |> scene.with_shared(role_read, "editor")
    |> scene.with_slot(
      "actions",
      html.button([html.text("Extra Action")]) |> html.id("slot-btn"),
    )
    |> scene.with_running("save_profile")

  // Queries: test_id, id, slot content, running command, child_specs, props/attrs
  let assert Some(heading) = scene.query_by_test_id(sc, "profile-heading")
  heading.text |> should.equal("Ada (editor)")
  string.contains(scene.html(sc), "Saving...") |> should.be_true
  string.contains(scene.text(sc), "Extra Action") |> should.be_true
  scene.query_by_id(sc, "slot-btn") |> option.is_some |> should.be_true
  scene.child_specs(sc) |> should.equal([#("AvatarBadge", "av1")])
  list.length(scene.query_all_by_tag(sc, "input")) |> should.equal(2)
  list.length(scene.query_all_by_class(sc, "action-box")) |> should.equal(1)

  let expected_input_id =
    view.id_of("App/ProfileCard[main]", "name-input", None)
  let assert Some(input_el) = scene.query_by_id(sc, expected_input_id)
  scene.get_value(input_el) |> should.equal(Some("Ada"))
  let assert Some(chk_el) = scene.query_by_id(sc, "notify-chk")
  scene.get_checked(chk_el) |> should.be_false

  // Interactions: input_by_id, click_by_id, click_by_text (bubbles from span -> div!)
  let assert Ok(sc) = scene.input_by_id(sc, expected_input_id, "Grace")
  let assert Ok(sc) = scene.click_by_id(sc, "notify-chk")
  let assert Ok(sc) = scene.click_by_text(sc, "Saving...")
  scene.last_handled(sc) |> should.be_true

  scene.model(sc)
  |> should.equal(ProfileModel(
    name: "Grace",
    notify: True,
    role_seen: "",
    saves: 1,
  ))
  let assert Some(chk_after) = scene.query_by_id(sc, "notify-chk")
  scene.get_checked(chk_after) |> should.be_true
  scene.emitted(sc) |> should.equal([ProfileSubmitted("Grace")])
  scene.owner_sends_for(sc, role_key)
  |> should.equal([RequestPromotion("Grace")])
  scene.head(sc).title |> should.equal(Some("Profile: Grace"))

  // `notify_shared` updates shared value + dispatches `with_read_on_change`
  let sc = sc |> scene.clear_effects |> scene.notify_shared(role_read, "admin")
  scene.emitted(sc) |> should.equal([])
  scene.model(sc).role_seen |> should.equal("admin")
  let assert Some(heading_after) = scene.query_by_test_id(sc, "profile-heading")
  heading_after.text |> should.equal("Grace (admin)")
}

@target(javascript)
type TodoItemMsg {
  ClickRemove
}

@target(javascript)
type TodoItemEvent {
  RemoveTodo(String)
}

@target(javascript)
type TodoAppMsg {
  DraftChanged(String)
  AddTodo
  ChildRemoved(String)
  BumpCounter
}

@target(javascript)
type TodoAppModel {
  TodoAppModel(draft: String, items: List(String), bumps: Int)
}

@target(javascript)
type TodoAppEvent {
  TodoAdded(String)
}

@target(javascript)
pub fn play_helper_end_to_end_test() {
  let prefix_key: step.ReadKey(String) = step.read_key("play:todo-prefix")

  let todo_item =
    component.logic(
      name: "TodoItem",
      init: fn(_: String) { step.stay(Nil) },
      update: fn(ctx, m, msg) {
        let label = component.update_props(ctx)
        case msg {
          ClickRemove -> step.stay(m) |> step.emit(RemoveTodo(label))
        }
      },
    )
    |> component.with_read(prefix_key)
    |> component.with_view(fn(ctx, _m, label: String) {
      let prefix = view.read_or(ctx, prefix_key, "")
      html.li([
        html.span([html.text(prefix <> label)]) |> html.class("todo-label"),
        html.button([html.text("Remove " <> label)])
          |> html.class("remove-btn")
          |> html.on_click(ClickRemove),
      ])
      |> html.class("todo-row")
    })

  let todo_app =
    component.logic(
      name: "TodoApp",
      init: fn(_title: String) {
        step.stay(TodoAppModel(draft: "", items: ["milk"], bumps: 0))
      },
      update: fn(_ctx, model, msg) {
        case msg {
          DraftChanged(val) -> step.stay(TodoAppModel(..model, draft: val))
          AddTodo ->
            case string.trim(model.draft) {
              "" -> step.stay(model)
              trimmed ->
                step.stay(
                  TodoAppModel(
                    ..model,
                    draft: "",
                    items: list.append(model.items, [trimmed]),
                  ),
                )
                |> step.emit(TodoAdded(trimmed))
            }
          ChildRemoved(target) ->
            step.stay(
              TodoAppModel(
                ..model,
                items: list.filter(model.items, fn(x) { x != target }),
              ),
            )
          BumpCounter ->
            step.stay(TodoAppModel(..model, bumps: model.bumps + 1))
        }
      },
    )
    |> component.with_shares_readonly(prefix_key, fn(_m, title) {
      title <> ": "
    })
    |> component.with_head(fn(model, title) {
      [head.Title(title <> " - " <> int.to_string(list.length(model.items)))]
    })
    |> component.with_view(fn(_ctx, model, title: String) {
      html.div([
        html.h1([
          html.text(title <> " (" <> int.to_string(model.bumps) <> ")"),
        ])
          |> html.data("testid", "app-title"),
        html.form([
          html.input()
            |> html.id("todo-input")
            |> html.value(model.draft)
            |> html.on_input(DraftChanged),
          html.button([html.text("Add")]) |> html.type_("submit"),
        ])
          |> html.id("todo-form")
          |> html.on_submit(AddTodo),
        html.ul(
          list.map(model.items, fn(item) {
            component.child(todo_item, item, item, fn(ev) {
              case ev {
                RemoveTodo(label) -> Some(ChildRemoved(label))
              }
            })
          }),
        ),
      ])
    })

  let p = play.mount(todo_app, "Tasks")

  // Initial assertions: DOM queries, shared value in child, head & host_head
  let assert Some(title_el) = play.query_by_test_id(p, "app-title")
  test_host.text_content(title_el) |> should.equal("Tasks (0)")
  list.length(play.query_tag(p, "li")) |> should.equal(1)
  list.length(play.query_class(p, "todo-row")) |> should.equal(1)
  string.contains(play.text(p), "Tasks: milk") |> should.be_true
  play.head(p).title |> should.equal(Some("Tasks - 1"))
  play.host_head(p).title |> should.equal(Some("Tasks - 1"))

  // Input + form submit -> prevents default, adds item, emits root event, updates head
  let assert Ok(True) = play.input_by_id(p, "todo-input", "eggs")
  let assert Ok(True) = play.submit_by_id(p, "todo-form", [#("item", "eggs")])
  let assert Some(submit_res) = play.last_fire_result(p)
  submit_res.handled |> should.be_true
  submit_res.default_prevented |> should.be_true

  let assert Ok(tm1) = play.model(p)
  tm1.items |> should.equal(["milk", "eggs"])
  play.emitted(p) |> should.equal([TodoAdded("eggs")])
  list.length(play.query_tag(p, "li")) |> should.equal(2)
  string.contains(play.html(p), "Tasks: eggs") |> should.be_true
  play.head(p).title |> should.equal(Some("Tasks - 2"))

  // Clicking child button removes item via emitted child event
  let assert Ok(True) = play.click_by_text(p, "Remove milk")
  let assert Ok(tm2) = play.model(p)
  tm2.items |> should.equal(["eggs"])
  list.length(play.query_tag(p, "li")) |> should.equal(1)

  // Async batching: multiple `send_async` settle in a single commit on `play.flush`
  let commits_before = play.commits(p)
  play.send_async(p, BumpCounter)
  play.send_async(p, BumpCounter)
  play.send_async(p, BumpCounter)
  play.commits(p) |> should.equal(commits_before)
  play.flush(p)
  play.commits(p) |> should.equal(commits_before + 1)
  let assert Ok(tm3) = play.model(p)
  tm3.bumps |> should.equal(3)

  // `set_props` updates root props and propagates shared prefix to child!
  play.set_props(p, "Groceries")
  test_host.text_content(title_el) |> should.equal("Groceries (3)")
  string.contains(play.text(p), "Groceries: eggs") |> should.be_true
  play.head(p).title |> should.equal(Some("Groceries - 1"))

  // Diagnostics: `snapshot` and `log`
  let snap = play.snapshot(p)
  snap.root_path |> should.equal("TodoApp[]")
  snap.head.title |> should.equal(Some("Groceries - 1"))

  let entries = play.log(p)
  list.any(entries, fn(e) { e.kind == LogMounted }) |> should.be_true
  list.any(entries, fn(e) { e.kind == LogMessage }) |> should.be_true
  list.any(entries, fn(e) { e.kind == LogDrawn }) |> should.be_true

  play.dispose(p)
  test_host.is_disposed(play.tree(p)) |> should.be_true
}

@internal
pub type JsOnlyTarget
