/** @jsxImportSource preact */
import type { JSX as PreactJSX } from "preact";
import {
  attrs,
  empty,
  inlineAttrs,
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
const active = style([s.bg(c.blue600)]);
const merged = merge(card, [false, null, undefined, empty, active]);

function StrictBox(_props: {
  className?: string;
  style?: PreactJSX.CSSProperties;
}) {
  return null;
}

export function PreactCard({ cond }: { cond: boolean }) {
  const p: LusxProps = props(card, cond && active);
  const cssVars: LusxCssVars | undefined = p.style;

  // Verify LusxCssVars and LusxProps assignability against Preact JSX types.
  const preactStyle: PreactJSX.CSSProperties | undefined = cssVars;
  const allCssStyle: PreactJSX.AllCSSProperties | undefined = cssVars;
  const directPreactStyle: PreactJSX.CSSProperties = {} as LusxCssVars;
  const directAllCssStyle: PreactJSX.AllCSSProperties = {} as LusxCssVars;
  const mergedAfter: PreactJSX.CSSProperties = { ...p.style, color: "red" };
  const mergedBefore: PreactJSX.CSSProperties = { color: "red", ...p.style };
  const mergedAllAfter: PreactJSX.AllCSSProperties = { ...p.style, color: "red" };
  const divAttrs: PreactJSX.HTMLAttributes<HTMLDivElement> = p;

  return (
    <div {...props(card, cond && active)}>
      <div {...divAttrs} style={preactStyle} />
      <div style={allCssStyle} />
      <div className={p.className} style={p.style} />
      <div style={directPreactStyle} />
      <div style={directAllCssStyle} />
      <div style={mergedAfter} />
      <div style={mergedBefore} />
      <div style={mergedAllAfter} />
      <span {...inlineProps([s.flex, s.p(4)] as const)} />
      <div style={{ ...p.style, color: "red" }} />
      <div style={{ color: "red", ...p.style }} />
      <div style={{ ...p.style }} />
      <div style={{ all: "unset", ...p.style }} />
      <div {...attrs(card, cond && active)} />
      <span {...inlineAttrs([s.flex, s.p(4)] as const)} />
      <button type="button" {...props(card, cond && active)} disabled={!cond} />
      <StrictBox {...props(card, cond && active)} />
      <StrictBox {...inlineProps([s.flex, s.p(4)] as const)} />
      <section {...props(merged, cond ? active : null, undefined, false)} />
    </div>
  );
}
