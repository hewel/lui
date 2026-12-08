import type { CSSProperties, HTMLAttributes } from "react";
import {
  empty,
  inlineProps,
  merge,
  props,
  style,
  type LusxCssVars,
  type LusxProps,
} from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";

const card = style([s.flex, s.flexCol, s.p(4), s.bg(c.blue500)]);
const active = style([s.bg(c.blue600), s.hover([s.bg(c.blue700)])]);
const merged = merge(card, [false, null, undefined, empty, active]);

function StrictBox(_props: { className?: string; style?: CSSProperties }) {
  return null;
}

export function ReactCard({ cond }: { cond: boolean }) {
  const p: LusxProps = props(card, cond && active);
  const cssVars: LusxCssVars | undefined = p.style;

  // Verify direct assignability to React CSSProperties & HTMLAttributes.
  const reactStyle: CSSProperties | undefined = cssVars;
  const directStyle: CSSProperties = {} as LusxCssVars;
  const mergedAfter: CSSProperties = { ...p.style, color: "red" };
  const mergedBefore: CSSProperties = { color: "red", ...p.style };
  const divAttrs: HTMLAttributes<HTMLDivElement> = p;

  return (
    <div {...props(card, cond && active)}>
      <div {...divAttrs} style={reactStyle} />
      <div className={p.className} style={p.style} />
      <div style={directStyle} />
      <div style={mergedAfter} />
      <div style={mergedBefore} />
      <span {...inlineProps([s.flex, s.p(4)] as const)} />
      <div style={{ ...p.style, color: "red" }} />
      <div style={{ color: "red", ...p.style }} />
      <div style={{ ...p.style }} />
      <div style={{ all: "unset", ...p.style }} />
      <button type="button" {...props(card, cond && active)} disabled={!cond} />
      <StrictBox {...props(card, cond && active)} />
      <StrictBox {...inlineProps([s.flex, s.p(4)] as const)} />
      <section {...props(merged, cond ? active : null, undefined, false)} />
    </div>
  );
}
