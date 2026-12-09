import { useState } from "react";
import {
  activeSlotCount,
  type Color,
  inlineProps,
  merge,
  props,
  slotClass,
  slotVar,
  style,
} from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { baseCard, Card } from "./Card";
import { Disclosure } from "./Disclosure";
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

type PadMode = "default" | "pt-0" | "unset-p";
type AccentKey = "pink" | "emerald" | "amber" | "blue";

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

function InspectorChip({ label, value }: { readonly label: string; readonly value: string }) {
  return (
    <span
      {...inlineProps([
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
      ])}
    >
      <span {...inlineProps([s.color(c.var(fgMuted))])}>{label}:</span>
      <code {...inlineProps([s.fontSemibold, s.color(c.var(fgPrimary))])}>{value}</code>
    </span>
  );
}

export function App() {
  const [dark, setDark] = useState(true);
  const [padMode, setPadMode] = useState<PadMode>("default");
  const [progress, setProgress] = useState(65);
  const [accent, setAccent] = useState<AccentKey>("pink");
  const [forceFull, setForceFull] = useState(false);

  const cardOverride =
    padMode === "pt-0"
      ? zeroTopOverride
      : padMode === "unset-p"
        ? unsetPadOverride
        : undefined;

  const cardStyles = [baseCard, cardOverride] as const;
  const cardSlots = activeSlotCount(cardStyles);

  const fillStyle = progressFill(progress, ACCENTS[accent].color);
  const barStyles = [fillStyle, forceFull && fullWidthOverride] as const;
  const widthClass = formatSlot(slotClass(barStyles, "w"));
  const widthVar = slotVar(barStyles, "w") || (forceFull ? "stripped (wFull)" : "static");
  const bgVar = slotVar(barStyles, "bg") || "token";

  const clampProgress = (delta: number) => {
    setForceFull(false);
    setProgress((prev) => Math.max(0, Math.min(100, prev + delta)));
  };

  return (
    <div
      data-theme={dark ? "dark" : "light"}
      {...props(dark ? darkTheme : lightTheme, pageShell)}
    >
      <main
        {...inlineProps([
          s.maxWXl,
          s.mxAuto,
          s.px(4),
          s.md([s.px(8)]),
          s.py(8),
          s.flex,
          s.flexCol,
          s.gap(5),
        ])}
      >
        <header {...inlineProps([s.flex, s.itemsCenter, s.justifyBetween, s.gap(4)])}>
          <div>
            <h1 {...inlineProps([s.m(0), s.text2xl, s.fontBold, s.trackingTight])}>
              lusx-ts + React
            </h1>
            <p {...inlineProps([s.m(0), s.mt(1), s.textXs, s.color(c.var(fgMuted))])}>
              Compile-time atomic CSS · React props() &amp; inlineProps()
            </p>
          </div>
          <button
            type="button"
            onClick={() => setDark((prev) => !prev)}
            {...props(buttonBase)}
          >
            {dark ? "Theme: Dark → Light" : "Theme: Light → Dark"}
          </button>
        </header>

        <Card
          title="1. Deterministic Override & s.unsetP"
          subtitle="baseCard defines s.p(6); override only pt(0) or propagate s.unsetP tombstones through merge()."
          override={cardOverride}
        >
          <div {...inlineProps([s.flex, s.flexWrap, s.gap(2), s.mb(3)])}>
            {(
              [
                ["default", "Default (p-6)"],
                ["pt-0", "Override pt-0"],
                ["unset-p", "Tombstone unsetP"],
              ] as const
            ).map(([mode, label]) => (
              <button
                key={mode}
                type="button"
                onClick={() => setPadMode(mode)}
                {...props(buttonBase, padMode === mode && buttonActive)}
              >
                {label}
              </button>
            ))}
          </div>

          <div
            {...inlineProps([
              s.flex,
              s.flexWrap,
              s.gap(2),
              s.p(3),
              s.roundedLg,
              s.bg(c.var(bgSubtle)),
            ])}
          >
            <InspectorChip label="slots" value={String(cardSlots)} />
            <InspectorChip label="pt" value={formatSlot(slotClass(cardStyles, "pt"))} />
            <InspectorChip label="pr" value={formatSlot(slotClass(cardStyles, "pr"))} />
            <InspectorChip label="pb" value={formatSlot(slotClass(cardStyles, "pb"))} />
            <InspectorChip label="pl" value={formatSlot(slotClass(cardStyles, "pl"))} />
          </div>
        </Card>

        <Card
          title="2. Dynamic var(--x-*) & Static Cleanup"
          subtitle="Runtime s.wPct / s.bg lower to scoped CSS vars; enabling static s.wFull strips the stale width var."
        >
          <div
            {...inlineProps([
              s.wFull,
              s.h(3),
              s.roundedFull,
              s.bg(c.var(bgSubtle)),
              s.overflowHidden,
              s.mb(4),
            ])}
          >
            <div {...props(fillStyle, forceFull && fullWidthOverride)} />
          </div>

          <div {...inlineProps([s.flex, s.flexWrap, s.itemsCenter, s.gap(2), s.mb(3)])}>
            <button type="button" onClick={() => clampProgress(-15)} {...props(buttonBase)}>
              -15%
            </button>
            <button type="button" onClick={() => clampProgress(15)} {...props(buttonBase)}>
              +15%
            </button>
            <button
              type="button"
              onClick={() => setForceFull((prev) => !prev)}
              {...props(buttonBase, forceFull && buttonActive)}
            >
              {forceFull ? "s.wFull active ✓" : "Force w-full"}
            </button>
          </div>

          <div {...inlineProps([s.flex, s.flexWrap, s.gap(2), s.mb(3)])}>
            {(Object.keys(ACCENTS) as AccentKey[]).map((key) => (
              <button
                key={key}
                type="button"
                onClick={() => setAccent(key)}
                {...props(buttonBase, accent === key && buttonActive)}
              >
                {ACCENTS[key].label}
              </button>
            ))}
          </div>

          <div
            {...inlineProps([
              s.flex,
              s.flexWrap,
              s.gap(2),
              s.p(3),
              s.roundedLg,
              s.bg(c.var(bgSubtle)),
            ])}
          >
            <InspectorChip label="w class" value={widthClass} />
            <InspectorChip label="w var" value={widthVar} />
            <InspectorChip label="bg var" value={bgVar} />
          </div>
        </Card>

        <Card
          title="3. ARIA / Data Selectors & oklch Tokens"
          subtitle="s.ariaExpanded + s.data('state', 'open') drive accessible states alongside oklch palette badges."
        >
          <Disclosure label="Inspect Tailwind v4 oklch tokens & aria-expanded">
            <p {...inlineProps([s.m(0), s.mb(3)])}>
              This panel uses native <code>aria-expanded</code> and <code>data-state</code> attributes
              styled by compile-time selectors extracted into Lightning-minified CSS.
            </p>
            <div {...inlineProps([s.flex, s.flexWrap, s.gap(2)])}>
              <span {...inlineProps([s.px(2), s.py(1), s.roundedSm, s.textXs, s.fontMedium, s.bg(c.blue600), s.color(c.white)])}>
                blue-600
              </span>
              <span {...inlineProps([s.px(2), s.py(1), s.roundedSm, s.textXs, s.fontMedium, s.bg(c.emerald600), s.color(c.white)])}>
                emerald-600
              </span>
              <span {...inlineProps([s.px(2), s.py(1), s.roundedSm, s.textXs, s.fontMedium, s.bg(c.amber500), s.color(c.hex("#151515"))])}>
                amber-500
              </span>
              <span {...inlineProps([s.px(2), s.py(1), s.roundedSm, s.textXs, s.fontMedium, s.bg(c.red600), s.color(c.white)])}>
                red-600
              </span>
            </div>
          </Disclosure>
        </Card>
      </main>
    </div>
  );
}
