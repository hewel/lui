import { UiSchema } from "@effect/ui";
import { Html } from "@effect/ui/html";
import { Schema } from "effect";
import {
  activeSlotCount,
  attrs as sx,
  type Color,
  inlineAttrs,
  merge,
  slotClass,
  slotVar,
  style,
} from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { baseCard, cardView } from "./Card";
import { Disclosure, disclosureTriggerStyle } from "./Disclosure";
import {
  accentBrand,
  accentHover,
  accentInk,
  bgChip,
  bgPage,
  bgSubtle,
  borderColor,
  darkTheme,
  fgMuted,
  fgPrimary,
  lightTheme,
} from "./tokens";

const PadMode = Schema.Literals(["default", "pt-0", "unset-p"]);
type PadMode = typeof PadMode.Type;

const AccentKey = Schema.Literals(["pink", "emerald", "amber", "blue"]);
type AccentKey = typeof AccentKey.Type;

const Model = Schema.Struct({
  dark: Schema.Boolean,
  padMode: PadMode,
  progress: Schema.Number,
  accent: AccentKey,
  forceFull: Schema.Boolean,
});
type Model = typeof Model.Type;

const Message = UiSchema.TaggedEnum({
  ToggleTheme: {},
  SetPadMode: { mode: PadMode },
  StepProgress: { delta: Schema.Number },
  SetAccent: { accent: AccentKey },
  ToggleForceFull: {},
});

const ACCENTS: Record<AccentKey, { readonly label: string; readonly color: Color }> = {
  pink: { label: "Faff Pink", color: c.hex("#ffaff3") },
  emerald: { label: "Emerald", color: c.emerald500 },
  amber: { label: "Amber", color: c.amber500 },
  blue: { label: "Blue", color: c.blue500 },
};

const pageShell = style([
  s.hDvh,
  s.overflowYAuto,
  s.bg(c.var(bgPage)),
  s.color(c.var(fgPrimary)),
  s.transitionColors,
  s.duration(200),
]);

const buttonBase = style([
  s.inlineFlex,
  s.itemsCenter,
  s.justifyCenter,
  s.shrink0,
  s.minH(10),
  s.px(4),
  s.py(2),
  s.roundedFull,
  s.border,
  s.borderColor(c.alpha(c.var(borderColor), 70)),
  s.bg(c.var(bgSubtle)),
  s.color(c.var(fgPrimary)),
  s.textXs,
  s.fontMedium,
  s.cursorPointer,
  s.selectNone,
  s.transitionColors,
  s.hover([s.borderColor(c.var(accentBrand))]),
  s.active([s.opacity(80)]),
]);

const buttonActive = style([
  s.bg(c.var(accentBrand)),
  s.borderColor(c.var(accentBrand)),
  s.color(c.var(accentInk)),
  s.fontSemibold,
  s.shadowSm,
  s.hover([s.bg(c.var(accentHover)), s.borderColor(c.var(accentHover))]),
]);

const zeroTopOverride = style([s.pt(0), s.borderColor(c.var(accentBrand))]);

const unsetPadOverride = merge(
  style([s.border2, s.borderColor(c.amber500)]),
  style([s.unsetP]),
);

const fullWidthOverride = style([s.wFull]);

function progressFill(percent: number, accent: Color) {
  return style([
    s.h(3),
    s.roundedFull,
    s.wPct(percent),
    s.bg(accent),
    s.hover([s.bg(c.alpha(accent, 80))]),
    s.transition,
    s.duration(200),
  ]);
}

function formatSlot(cls: string): string {
  return cls === "" ? "unset" : `.${cls}`;
}

function inspectorChip<Msg>(h: Html.Tags<Msg>, label: string, value: string) {
  return h.span
    .attrs(
      inlineAttrs([
        s.inlineFlex,
        s.itemsCenter,
        s.gap(1),
        s.px(2),
        s.py(1),
        s.roundedMd,
        s.textPx(11),
        s.bg(c.var(bgChip)),
        s.border,
        s.borderColor(c.alpha(c.var(borderColor), 60)),
      ]),
    )
    .children(
      h.span.attrs(inlineAttrs([s.color(c.var(fgMuted))])).children(`${label}:`),
      h.code.attrs(inlineAttrs([s.fontSemibold, s.color(c.var(fgPrimary))])).children(value),
    );
}

export const App = Html.component({
  name: "LusxEffectUiShowcase",
  model: Model,
  message: Message,
}).make({
  init: (): Model => ({
    dark: true,
    padMode: "default",
    progress: 65,
    accent: "pink",
    forceFull: false,
  }),
  update: ({ model }, message): Model =>
    Message.match(message, {
      ToggleTheme: () => ({ ...model, dark: !model.dark }),
      SetPadMode: ({ mode }) => ({ ...model, padMode: mode }),
      StepProgress: ({ delta }) => ({
        ...model,
        forceFull: false,
        progress: Math.max(0, Math.min(100, model.progress + delta)),
      }),
      SetAccent: ({ accent }) => ({ ...model, accent }),
      ToggleForceFull: () => ({ ...model, forceFull: !model.forceFull }),
    }),
  view: (h, model) => {
    const cardOverride =
      model.padMode === "pt-0"
        ? zeroTopOverride
        : model.padMode === "unset-p"
          ? unsetPadOverride
          : undefined;

    const cardStyles = [baseCard, cardOverride] as const;
    const cardSlots = activeSlotCount(cardStyles);

    const fillStyle = progressFill(model.progress, ACCENTS[model.accent].color);
    const barStyles = [fillStyle, model.forceFull && fullWidthOverride] as const;
    const widthClass = formatSlot(slotClass(barStyles, "w"));
    const widthVar =
      slotVar(barStyles, "w") || (model.forceFull ? "stripped (wFull)" : "static");
    const bgVar = slotVar(barStyles, "bg") || "token";

    const padModes: ReadonlyArray<readonly [PadMode, string]> = [
      ["default", "Default (p-6)"],
      ["pt-0", "Override pt-0"],
      ["unset-p", "Tombstone unsetP"],
    ];

    const accentKeys: ReadonlyArray<AccentKey> = ["pink", "emerald", "amber", "blue"];

    return h.div
      .attr("data-theme", model.dark ? "dark" : "light")
      .attrs(sx(model.dark ? darkTheme : lightTheme, pageShell))
      .children(
        h.main
          .attrs(
            inlineAttrs([
              s.maxWXl,
              s.mxAuto,
              s.px(4),
              s.md([s.px(8)]),
              s.py(8),
              s.flex,
              s.flexCol,
              s.gap(5),
            ]),
          )
          .children(
            h.header
              .attrs(inlineAttrs([s.flex, s.itemsCenter, s.justifyBetween, s.gap(4)]))
              .children(
                h.div.children(
                  h.h1
                    .attrs(inlineAttrs([s.m(0), s.text2xl, s.fontBold, s.trackingTight]))
                    .children("lusx-ts + @effect/ui"),
                  h.p
                    .attrs(inlineAttrs([s.m(0), s.mt(1), s.textXs, s.color(c.var(fgMuted))]))
                    .children("Compile-time atomic CSS · Element.attrs() & headless parts"),
                ),
                h.button
                  .attr("type", "button")
                  .attrs(sx(buttonBase))
                  .on("click", Message.ToggleTheme())
                  .children(model.dark ? "Theme: Dark → Light" : "Theme: Light → Dark"),
              ),

            cardView(h, {
              title: "1. Deterministic Override & s.unsetP",
              subtitle:
                "baseCard defines s.p(6); override only pt(0) or propagate s.unsetP tombstones through merge().",
              override: cardOverride,
              body: [
                h.div
                  .attrs(inlineAttrs([s.flex, s.flexWrap, s.gap(2), s.mb(3)]))
                  .children(
                    ...padModes.map(([mode, label]) =>
                      h.button
                        .key(mode)
                        .attr("type", "button")
                        .attrs(sx(buttonBase, model.padMode === mode && buttonActive))
                        .on("click", Message.SetPadMode({ mode }))
                        .children(label),
                    ),
                  ),
                h.div
                  .attrs(
                    inlineAttrs([
                      s.flex,
                      s.flexWrap,
                      s.gap(2),
                      s.p(3),
                      s.roundedLg,
                      s.bg(c.var(bgSubtle)),
                    ]),
                  )
                  .children(
                    inspectorChip(h, "slots", String(cardSlots)),
                    inspectorChip(h, "pt", formatSlot(slotClass(cardStyles, "pt"))),
                    inspectorChip(h, "pr", formatSlot(slotClass(cardStyles, "pr"))),
                    inspectorChip(h, "pb", formatSlot(slotClass(cardStyles, "pb"))),
                    inspectorChip(h, "pl", formatSlot(slotClass(cardStyles, "pl"))),
                  ),
              ],
            }),

            cardView(h, {
              title: "2. Dynamic var(--x-*) & Static Cleanup",
              subtitle:
                "Runtime s.wPct / s.bg lower to scoped CSS vars; enabling static s.wFull strips the stale width var.",
              body: [
                h.div
                  .attrs(
                    inlineAttrs([
                      s.wFull,
                      s.h(3),
                      s.roundedFull,
                      s.bg(c.var(bgSubtle)),
                      s.overflowHidden,
                      s.mb(4),
                    ]),
                  )
                  .children(h.div.attrs(sx(fillStyle, model.forceFull && fullWidthOverride))),
                h.div
                  .attrs(inlineAttrs([s.flex, s.flexWrap, s.itemsCenter, s.gap(2), s.mb(3)]))
                  .children(
                    h.button
                      .attr("type", "button")
                      .attrs(sx(buttonBase))
                      .on("click", Message.StepProgress({ delta: -15 }))
                      .children("-15%"),
                    h.button
                      .attr("type", "button")
                      .attrs(sx(buttonBase))
                      .on("click", Message.StepProgress({ delta: 15 }))
                      .children("+15%"),
                    h.button
                      .attr("type", "button")
                      .attrs(sx(buttonBase, model.forceFull && buttonActive))
                      .on("click", Message.ToggleForceFull())
                      .children(model.forceFull ? "s.wFull active ✓" : "Force w-full"),
                  ),
                h.div
                  .attrs(inlineAttrs([s.flex, s.flexWrap, s.gap(2), s.mb(3)]))
                  .children(
                    ...accentKeys.map((key) =>
                      h.button
                        .key(key)
                        .attr("type", "button")
                        .attrs(sx(buttonBase, model.accent === key && buttonActive))
                        .on("click", Message.SetAccent({ accent: key }))
                        .children(ACCENTS[key].label),
                    ),
                  ),
                h.div
                  .attrs(
                    inlineAttrs([
                      s.flex,
                      s.flexWrap,
                      s.gap(2),
                      s.p(3),
                      s.roundedLg,
                      s.bg(c.var(bgSubtle)),
                    ]),
                  )
                  .children(
                    inspectorChip(h, "w class", widthClass),
                    inspectorChip(h, "w var", widthVar),
                    inspectorChip(h, "bg var", bgVar),
                  ),
              ],
            }),

            cardView(h, {
              title: "3. Headless @effect/ui Parts & oklch Tokens",
              subtitle:
                "Headless Disclosure parts bind aria-expanded + data-state; caller pipes parts then applies lusx-ts.",
              body: [
                Disclosure(h, {
                  key: "showcase-disclosure",
                  view: (disclosure) =>
                    h.div.children(
                      h.button
                        .pipe(disclosure.trigger)
                        .attrs(sx(disclosureTriggerStyle))
                        .children(
                          h.span("Inspect Tailwind v4 oklch tokens & headless parts"),
                          h.span
                            .attrs(inlineAttrs([s.shrink0, s.textXs, s.color(c.var(fgMuted))]))
                            .children(disclosure.open ? "open −" : "closed +"),
                        ),
                      h.div
                        .pipe(disclosure.panel)
                        .attrs(
                          inlineAttrs([
                            s.mt(3),
                            s.p(4),
                            s.roundedLg,
                            s.border,
                            s.borderColor(c.alpha(c.var(borderColor), 60)),
                            s.bg(c.var(bgSubtle)),
                            s.textXs,
                            s.leadingRelaxed,
                            s.color(c.var(fgMuted)),
                          ]),
                        )
                        .children(
                          h.p
                            .attrs(inlineAttrs([s.m(0), s.mb(3)]))
                            .children(
                              "This disclosure is a headless @effect/ui component whose parts bind ",
                              h.code("aria-expanded"),
                              " and ",
                              h.code("data-state"),
                              ", styled at the call site via compile-time lusx-ts selectors.",
                            ),
                          h.div
                            .attrs(inlineAttrs([s.flex, s.flexWrap, s.gap(2)]))
                            .children(
                              h.span
                                .attrs(
                                  inlineAttrs([
                                    s.px(2),
                                    s.py(1),
                                    s.roundedSm,
                                    s.textXs,
                                    s.fontMedium,
                                    s.bg(c.blue600),
                                    s.color(c.white),
                                  ]),
                                )
                                .children("blue-600"),
                              h.span
                                .attrs(
                                  inlineAttrs([
                                    s.px(2),
                                    s.py(1),
                                    s.roundedSm,
                                    s.textXs,
                                    s.fontMedium,
                                    s.bg(c.emerald600),
                                    s.color(c.white),
                                  ]),
                                )
                                .children("emerald-600"),
                              h.span
                                .attrs(
                                  inlineAttrs([
                                    s.px(2),
                                    s.py(1),
                                    s.roundedSm,
                                    s.textXs,
                                    s.fontMedium,
                                    s.bg(c.amber500),
                                    s.color(c.hex("#151515")),
                                  ]),
                                )
                                .children("amber-500"),
                              h.span
                                .attrs(
                                  inlineAttrs([
                                    s.px(2),
                                    s.py(1),
                                    s.roundedSm,
                                    s.textXs,
                                    s.fontMedium,
                                    s.bg(c.red600),
                                    s.color(c.white),
                                  ]),
                                )
                                .children("red-600"),
                            ),
                        ),
                    ),
                }),
              ],
            }),
          ),
      );
  },
});
