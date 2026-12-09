import {
  activeSlotCount,
  attrs,
  colorVar,
  empty,
  inlineAttrs,
  lenVar,
  merge,
  props,
  resolve,
  slotClass,
  slotVar,
  style,
  toClassString,
  type LusxAttrs,
  type ResolvedStyle,
} from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { colorVarName, lenVarName } from "lusx-ts/var";

const accent = colorVar("--x");
const widthTok = lenVar("--w");

export const tokenNameChecks: readonly [string, string] = [
  colorVarName(accent),
  lenVarName(widthTok),
];

export const validStyle = style([
  s.flex,
  s.p(4),
  s.bg(c.var(accent)),
  s.color(c.alpha(c.blue500, 80)),
  s.wVar(widthTok),
  s.setColor(accent, c.emerald500),
  s.setLenPx(widthTok, 240),
]);

const a: LusxAttrs = attrs(validStyle, false, null, undefined, [empty]);
const ia: LusxAttrs = inlineAttrs([s.flex, s.p(4), s.wVar(widthTok)] as const);

// Verify `attrs` / `inlineAttrs` expose `class?: string` and `style?: string`
// and remain assignable to index-signature attribute maps (`@effect/ui`, etc.).
export const attrClass: string | undefined = a.class;
export const attrStyle: string | undefined = a.style;
export const inlineAttrClass: string | undefined = ia.class;
export const inlineAttrStyle: string | undefined = ia.style;
export const attrRecord: Readonly<Record<string, string | undefined>> = a;
export const inlineAttrRecord: Readonly<Record<string, string | undefined>> = ia;

export const resolved: ResolvedStyle = resolve(validStyle);
export const classString: string = toClassString(validStyle);
export const slotCount: number = activeSlotCount(validStyle);
export const bgCls: string = slotClass(validStyle, "bg");
export const bgVar: string = slotVar(validStyle, "bg");

// ---------------------------------------------------------------------------
// Negative type assertions (`@ts-expect-error`)
// ---------------------------------------------------------------------------

// Raw string must be rejected where `Color` is required.
// @ts-expect-error raw string is not assignable to Color
export const badBg = s.bg("#fff");

// `LenVar` must be rejected where `ColorVar` is required.
// @ts-expect-error LenVar is not assignable to ColorVar
export const badColorVar = c.var(lenVar("--w"));

// `ColorVar` must be rejected where `LenVar` is required.
// @ts-expect-error ColorVar is not assignable to LenVar
export const badLenVar = s.wVar(colorVar("--c"));

// `0` must be rejected by `props` / `attrs` / `merge` (only Style | false | null | undefined).
// @ts-expect-error 0 is not a valid StyleInput
export const badPropsZero = props(0);

// @ts-expect-error 0 is not a valid StyleInput
export const badAttrsZero = attrs(0);

// @ts-expect-error 0 is not a valid StyleInput
export const badMergeZero = merge(0);
