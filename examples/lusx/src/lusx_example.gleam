import card
import gleam/int
import gleam/option.{None, Some}
import lui
import lui/html
import lui/part
import lusx
import lusx/c
import lusx/s
import tokens

type Accent {
  Blue
  Emerald
  Amber
  Red
}

type PadMode {
  DefaultPad
  ZeroTopPad
  UnsetAllPad
}

type Model {
  Model(
    dark: Bool,
    pad_mode: PadMode,
    progress: Int,
    force_full: Bool,
    accent: Accent,
  )
}

type Msg {
  ToggleTheme
  SetPadMode(PadMode)
  AdjustProgress(Int)
  ToggleForceFull
  SetAccent(Accent)
}

// ---------------------------------------------------------------------------
// Theme Tokens (Pure CSS Custom Properties — Tailwind v4 oklch palette)
// ---------------------------------------------------------------------------

fn light_theme() -> lusx.Style {
  lusx.style([
    s.set_color(tokens.bg_page, c.slate_50),
    s.set_color(tokens.bg_card, c.white),
    s.set_color(tokens.bg_subtle, c.slate_100),
    s.set_color(tokens.fg_primary, c.slate_900),
    s.set_color(tokens.fg_muted, c.slate_500),
    s.set_color(tokens.border_subtle, c.slate_200),
    s.set_len_px(tokens.radius_card, 12),
  ])
}

fn dark_theme() -> lusx.Style {
  lusx.style([
    s.set_color(tokens.bg_page, c.zinc_950),
    s.set_color(tokens.bg_card, c.zinc_900),
    s.set_color(tokens.bg_subtle, c.zinc_800),
    s.set_color(tokens.fg_primary, c.zinc_50),
    s.set_color(tokens.fg_muted, c.zinc_400),
    s.set_color(tokens.border_subtle, c.zinc_800),
    s.set_len_px(tokens.radius_card, 12),
  ])
}

fn page_shell() -> lusx.Style {
  lusx.style([
    s.min_h(0),
    s.h_dvh,
    s.overflow_y_auto,
    s.bg(c.var(tokens.bg_page)),
    s.color(c.var(tokens.fg_primary)),
    s.py(8),
    s.px(4),
    s.md([s.px(8)]),
    s.transition_colors,
  ])
}

fn button_base() -> lusx.Style {
  lusx.style([
    s.inline_flex,
    s.items_center,
    s.justify_center,
    s.gap(2),
    s.px(3),
    s.py(2),
    s.rounded_md,
    s.text_sm,
    s.font_medium,
    s.border,
    s.border_color(c.var(tokens.border_subtle)),
    s.bg(c.var(tokens.bg_subtle)),
    s.color(c.var(tokens.fg_primary)),
    s.cursor_pointer,
    s.select_none,
    s.transition_colors,
    s.hover([s.bg(c.slate_200)]),
    s.dark([s.hover([s.bg(c.zinc_700)])]),
    s.active([s.opacity(80)]),
  ])
}

fn button_active() -> lusx.Style {
  lusx.style([
    s.bg(c.blue_600),
    s.color(c.white),
    s.border_color(c.blue_600),
    s.hover([s.bg(c.blue_700)]),
    s.dark([s.hover([s.bg(c.blue_500)])]),
  ])
}

// Reusable merged override proving `s.unset_p` tombstones propagate through `lusx.merge`
fn unset_pad_override() -> lusx.Style {
  lusx.merge([
    lusx.style([s.border_2, s.border_color(c.amber_500)]),
    lusx.style([s.unset_p]),
  ])
}

// Dynamic StyleX atoms: `percent` and `accent_color` automatically compile to
// `.x...{width:var(--x-...)}` & `.x...{background-color:var(--x-...)}`
fn progress_fill(percent: Float, accent_color: c.Color) -> lusx.Style {
  lusx.style([
    s.h(3),
    s.rounded_full,
    s.w_pct(percent),
    s.bg(accent_color),
    s.hover([s.bg(c.alpha(accent_color, 80))]),
    s.transition,
    s.duration(200),
  ])
}

fn accent_to_color(accent: Accent) -> c.Color {
  case accent {
    Blue -> c.blue_600
    Emerald -> c.emerald_600
    Amber -> c.amber_500
    Red -> c.red_600
  }
}

fn badge(label: String, bg_style: lusx.Style) -> lui.Node(Msg) {
  html.span([html.text(label)])
  |> lusx.apply([
    lusx.style([
      s.inline_flex,
      s.items_center,
      s.px(2),
      s.py(1),
      s.rounded_sm,
      s.text_xs,
      s.font_medium,
      s.color(c.white),
      s.shadow_sm,
    ]),
    bg_style,
  ])
}

// ---------------------------------------------------------------------------
// Headless Disclosure Component (Showcasing `lusx.part` + `aria_expanded`/`data`)
// ---------------------------------------------------------------------------

type DisclosureMsg {
  ToggleDisclosure
}

type DisclosureParts {
  DisclosureParts(trigger: lui.Part, panel: lui.Part, open: Bool)
}

fn disclosure_trigger_style() -> lusx.Style {
  lusx.style([
    s.w_full,
    s.flex,
    s.items_center,
    s.justify_between,
    s.px(4),
    s.py(3),
    s.rounded_md,
    s.border,
    s.border_color(c.var(tokens.border_subtle)),
    s.bg(c.var(tokens.bg_subtle)),
    s.color(c.var(tokens.fg_primary)),
    s.text_sm,
    s.font_medium,
    s.cursor_pointer,
    s.transition_colors,
    s.aria_expanded([s.border_color(c.blue_500)]),
    s.data("state", "open", [s.bg(c.alpha(c.blue_500, 12))]),
  ])
}

fn disclosure() -> lui.HeadlessComponent(
  Nil,
  Bool,
  DisclosureMsg,
  Nil,
  DisclosureParts,
) {
  lui.new_headless(
    name: "Disclosure",
    init: fn(_props) { lui.stay(False) },
    update: fn(open, msg, _props) {
      case msg {
        ToggleDisclosure -> lui.stay(!open)
      }
    },
    parts: fn(p, open, _props) {
      let state = case open {
        True -> "open"
        False -> "closed"
      }
      let trigger =
        part.new()
        |> part.role("button")
        |> part.aria_expanded(open)
        |> part.data("state", state)
        |> part.on_click(ToggleDisclosure)
        |> lusx.part([disclosure_trigger_style()])
        |> part.bind(p)

      let panel =
        part.new()
        |> part.hidden(!open)
        |> part.data("state", state)
        |> lusx.part_inline([
          s.mt(2),
          s.p(4),
          s.rounded_md,
          s.text_sm,
          s.bg(c.var(tokens.bg_subtle)),
          s.color(c.var(tokens.fg_muted)),
        ])
        |> part.bind(p)

      DisclosureParts(trigger: trigger, panel: panel, open: open)
    },
  )
}

// ---------------------------------------------------------------------------
// Root Playground Component
// ---------------------------------------------------------------------------

fn btn(label: String, is_active: Bool, msg: Msg) -> lui.Node(Msg) {
  html.button([html.text(label)])
  |> html.on_click(msg)
  |> lusx.apply([button_base(), lusx.when(is_active, button_active())])
}

fn app() -> lui.Component(Nil, Model, Msg, Nil) {
  let disc = disclosure()

  lui.simple(
    name: "LusxExample",
    init: fn() {
      lui.stay(Model(
        dark: True,
        pad_mode: DefaultPad,
        progress: 55,
        force_full: False,
        accent: Blue,
      ))
    },
    update: fn(model, msg) {
      case msg {
        ToggleTheme -> lui.stay(Model(..model, dark: !model.dark))
        SetPadMode(mode) -> lui.stay(Model(..model, pad_mode: mode))
        AdjustProgress(delta) -> {
          let next = int.clamp(model.progress + delta, min: 0, max: 100)
          lui.stay(Model(..model, progress: next, force_full: False))
        }
        ToggleForceFull ->
          lui.stay(Model(..model, force_full: !model.force_full))
        SetAccent(accent) -> lui.stay(Model(..model, accent: accent))
      }
    },
    view: fn(_ctx, model) {
      let theme_attr = case model.dark {
        True -> "dark"
        False -> "light"
      }
      let theme_style = case model.dark {
        True -> dark_theme()
        False -> light_theme()
      }

      let card_override = case model.pad_mode {
        DefaultPad -> None
        ZeroTopPad -> Some(lusx.style([s.pt(0), s.border_color(c.blue_500)]))
        UnsetAllPad -> Some(unset_pad_override())
      }

      let accent_color = accent_to_color(model.accent)
      let shown_pct = case model.force_full {
        True -> "100% (static w_full override — --x-* var stripped!)"
        False -> int.to_string(model.progress) <> "% (dynamic var(--x-*))"
      }

      html.div([
        html.main([
          // Header
          html.header([
            html.div([
              html.h1([html.text("lusx example")])
                |> lusx.inline([
                  s.m(0),
                  s.text_2xl,
                  s.font_bold,
                  s.tracking_tight,
                ]),
              html.p([
                html.text(
                  "StyleX-style compile-time atomic CSS powered by a pure Gleam core & Tailwind v4 tokens",
                ),
              ])
                |> lusx.inline([
                  s.m(0),
                  s.text_sm,
                  s.color(c.var(tokens.fg_muted)),
                ]),
            ])
              |> lusx.inline([s.flex, s.flex_col, s.gap(1)]),
            btn(
              case model.dark {
                True -> "Switch to Light"
                False -> "Switch to Dark"
              },
              False,
              ToggleTheme,
            ),
          ])
            |> lusx.inline([
              s.flex,
              s.items_center,
              s.justify_between,
              s.gap(4),
              s.mb(6),
            ]),

          // Card 1: StyleX Shorthand -> Longhand Override & merged unset_*
          card.view(
            "1. Shorthand -> Longhand Override & unset_p",
            "Base Card defines s.p(6) (expanded to pt/pr/pb/pl). Caller overrides specific slots or propagates s.unset_p via lusx.merge.",
            card_override,
            [
              html.div([
                btn(
                  "Default s.p(6)",
                  model.pad_mode == DefaultPad,
                  SetPadMode(DefaultPad),
                ),
                btn(
                  "Override s.pt(0)",
                  model.pad_mode == ZeroTopPad,
                  SetPadMode(ZeroTopPad),
                ),
                btn(
                  "Merged s.unset_p",
                  model.pad_mode == UnsetAllPad,
                  SetPadMode(UnsetAllPad),
                ),
              ])
              |> lusx.inline([s.flex, s.flex_wrap, s.gap(2)]),
            ],
          ),

          // Card 2: Dynamic var(--x-*) Atoms & Static Override Cleanup
          card.view(
            "2. Dynamic var(--x-*) Atoms",
            "Non-constant args compile to scoped var(--x-*) rules; static overrides strip stale inline vars.",
            None,
            [
              html.div([
                html.div([])
                |> lusx.apply([
                  progress_fill(int.to_float(model.progress), accent_color),
                  lusx.when(model.force_full, lusx.style([s.w_full])),
                ]),
              ])
                |> lusx.inline([
                  s.w_full,
                  s.rounded_full,
                  s.overflow_hidden,
                  s.bg(c.var(tokens.bg_subtle)),
                ]),
              html.div([html.text(shown_pct)])
                |> lusx.inline([s.text_xs, s.color(c.var(tokens.fg_muted))]),
              html.div([
                btn("-15%", False, AdjustProgress(-15)),
                btn("+15%", False, AdjustProgress(15)),
                btn(
                  "Toggle s.w_full override",
                  model.force_full,
                  ToggleForceFull,
                ),
              ])
                |> lusx.inline([s.flex, s.flex_wrap, s.gap(2)]),
              html.div([
                btn("Blue", model.accent == Blue, SetAccent(Blue)),
                btn("Emerald", model.accent == Emerald, SetAccent(Emerald)),
                btn("Amber", model.accent == Amber, SetAccent(Amber)),
                btn("Red", model.accent == Red, SetAccent(Red)),
              ])
                |> lusx.inline([s.flex, s.flex_wrap, s.gap(2)]),
            ],
          ),

          // Card 3: Headless lui/part + Tailwind v4 Token Highlights
          card.view(
            "3. Headless lui/part & Tailwind v4 Tokens",
            "Synced from pinned tailwindcss@4.3.5 theme.css (oklch colors, rem breakpoints, calc line-heights, v4 shadows & radii).",
            None,
            [
              html.div([
                badge("oklch blue_600", lusx.style([s.bg(c.blue_600)])),
                badge("oklch emerald_600", lusx.style([s.bg(c.emerald_600)])),
                badge("oklch amber_600", lusx.style([s.bg(c.amber_600)])),
                badge("oklch red_600", lusx.style([s.bg(c.red_600)])),
              ])
                |> lusx.inline([s.flex, s.flex_wrap, s.gap(2)]),
              lui.headless_child_plain(disc, "info", Nil, fn(parts) {
                html.div([
                  html.button([
                    html.span([
                      html.text("Inspect how lusx compiles this example"),
                    ]),
                    html.span([
                      html.text(case parts.open {
                        True -> "−"
                        False -> "+"
                      }),
                    ]),
                  ])
                    |> html.with_part(parts.trigger),
                  html.div([
                    html.text(
                      "Rolldown uses built-in rolldown/utils parseSync to feed a pure Gleam atomic core & planner (lusx/internal/*), folds lusx.style into hoisted __c({...}) tables, collapses static lusx.inline into html.class, tree-shakes lusx/s & all lusx/internal/* to 0 rendered bytes, and emits one priority-sorted Tailwind v4 lusx.css.",
                    ),
                  ])
                    |> html.with_part(parts.panel),
                ])
              }),
            ],
          ),
        ])
        |> lusx.inline([s.max_w_xl, s.mx_auto, s.flex, s.flex_col, s.gap(5)]),
      ])
      |> html.data("theme", theme_attr)
      |> lusx.apply([theme_style, page_shell()])
    },
  )
}

pub fn main() -> Nil {
  let _ = lui.mount_by_id(app(), Nil, "app")
  Nil
}
