import { type ReactNode, useId, useState } from "react";
import { inlineProps, props, style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { accentBrand, bgSubtle, borderColor, fgMuted, fgPrimary } from "./tokens";

const triggerStyle = style([
  s.flex,
  s.itemsCenter,
  s.justifyBetween,
  s.gap(3),
  s.wFull,
  s.px(4),
  s.py(3),
  s.roundedLg,
  s.border,
  s.borderColor(c.alpha(c.var(borderColor), 70)),
  s.bg(c.var(bgSubtle)),
  s.color(c.var(fgPrimary)),
  s.textXs,
  s.fontMedium,
  s.cursorPointer,
  s.selectNone,
  s.transitionColors,
  s.ariaExpanded([s.borderColor(c.var(accentBrand))]),
  s.data("state", "open", [s.bg(c.alpha(c.var(accentBrand), 14))]),
]);

export interface DisclosureProps {
  readonly label: string;
  readonly children: ReactNode;
}

export function Disclosure({ label, children }: DisclosureProps) {
  const [open, setOpen] = useState(false);
  const panelId = useId();
  const state = open ? "open" : "closed";

  return (
    <div>
      <button
        type="button"
        aria-expanded={open}
        aria-controls={panelId}
        data-state={state}
        onClick={() => setOpen((prev) => !prev)}
        {...props(triggerStyle)}
      >
        <span>{label}</span>
        <span {...inlineProps([s.shrink0, s.textXs, s.color(c.var(fgMuted))])}>
          {open ? "open −" : "closed +"}
        </span>
      </button>

      <div
        id={panelId}
        hidden={!open}
        data-state={state}
        {...inlineProps([
          s.mt(3),
          s.p(4),
          s.roundedLg,
          s.border,
          s.borderColor(c.alpha(c.var(borderColor), 60)),
          s.bg(c.var(bgSubtle)),
          s.textXs,
          s.leadingRelaxed,
          s.color(c.var(fgMuted)),
        ])}
      >
        {children}
      </div>
    </div>
  );
}
