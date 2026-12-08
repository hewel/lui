// Atomic CSS declarations, conditions, theme variable setters, and `unset*`
// tombstones for `lusx-ts` (TypeScript).
// GENERATED FROM `packages/lusx/spec/lusx-catalog.json` + `tailwind-tokens.json` — DO NOT EDIT BY HAND.
import type { Decl } from "../compiler/ir.ts";
import {
  __fmt_color as fmtColor,
  __fmt_content as fmtContent,
  __fmt_frac as fmtFrac,
  __fmt_grid as fmtGrid,
  __fmt_int as fmtInt,
  __fmt_ms as fmtMs,
  __fmt_opacity as fmtOpacity,
  __fmt_pct as fmtPct,
  __fmt_px as fmtPx,
  __fmt_raw as fmtRaw,
  __fmt_rem as fmtRem,
  __fmt_space as fmtSpace,
  __fmt_span as fmtSpan,
} from "../runtime.ts";
import { colorVarName, lenVarName, type ColorVarValue, type LenVarValue } from "../var.ts";
import type { ColorValue } from "./c.ts";

export const block: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "block" });
export const inlineBlock: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "inline-block" });
export const inline: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "inline" });
export const flex: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "flex" });
export const inlineFlex: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "inline-flex" });
export const grid: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "grid" });
export const inlineGrid: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "inline-grid" });
export const contents: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "contents" });
export const hidden: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "display", prop: "display", value: "none" });
export const boxBorder: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "box_sizing", prop: "box-sizing", value: "border-box" });
export const boxContent: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "box_sizing", prop: "box-sizing", value: "content-box" });
export const flexRow: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_dir", prop: "flex-direction", value: "row" });
export const flexRowReverse: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_dir", prop: "flex-direction", value: "row-reverse" });
export const flexCol: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_dir", prop: "flex-direction", value: "column" });
export const flexColReverse: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_dir", prop: "flex-direction", value: "column-reverse" });
export const flexWrap: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_wrap", prop: "flex-wrap", value: "wrap" });
export const flexNowrap: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_wrap", prop: "flex-wrap", value: "nowrap" });
export const flex1: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex", prop: "flex", value: "1 1 0%" });
export const flexAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex", prop: "flex", value: "1 1 auto" });
export const flexNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex", prop: "flex", value: "none" });
export const grow: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_grow", prop: "flex-grow", value: "1" });
export const grow0: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_grow", prop: "flex-grow", value: "0" });
export const shrink: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_shrink", prop: "flex-shrink", value: "1" });
export const shrink0: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "flex_shrink", prop: "flex-shrink", value: "0" });
export const itemsStart: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "items", prop: "align-items", value: "flex-start" });
export const itemsCenter: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "items", prop: "align-items", value: "center" });
export const itemsEnd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "items", prop: "align-items", value: "flex-end" });
export const itemsStretch: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "items", prop: "align-items", value: "stretch" });
export const itemsBaseline: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "items", prop: "align-items", value: "baseline" });
export const selfAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "self", prop: "align-self", value: "auto" });
export const selfStart: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "self", prop: "align-self", value: "flex-start" });
export const selfCenter: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "self", prop: "align-self", value: "center" });
export const selfEnd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "self", prop: "align-self", value: "flex-end" });
export const selfStretch: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "self", prop: "align-self", value: "stretch" });
export const justifyStart: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "flex-start" });
export const justifyCenter: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "center" });
export const justifyEnd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "flex-end" });
export const justifyBetween: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "space-between" });
export const justifyAround: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "space-around" });
export const justifyEvenly: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "justify", prop: "justify-content", value: "space-evenly" });
export const relative: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pos", prop: "position", value: "relative" });
export const absolute: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pos", prop: "position", value: "absolute" });
export const fixed: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pos", prop: "position", value: "fixed" });
export const sticky: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pos", prop: "position", value: "sticky" });
export const mAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "mt", prop: "margin-top", value: "auto" }, { $: "atom", slot: "mr", prop: "margin-right", value: "auto" }, { $: "atom", slot: "mb", prop: "margin-bottom", value: "auto" }, { $: "atom", slot: "ml", prop: "margin-left", value: "auto" }] });
export const mxAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "ml", prop: "margin-left", value: "auto" }, { $: "atom", slot: "mr", prop: "margin-right", value: "auto" }] });
export const mlAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "ml", prop: "margin-left", value: "auto" });
export const mrAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "mr", prop: "margin-right", value: "auto" });
export const wFull: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "100%" });
export const wScreen: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "100vw" });
export const wAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "auto" });
export const wFit: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "fit-content" });
export const wMin: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "min-content" });
export const wMax: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "w", prop: "width", value: "max-content" });
export const hFull: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "h", prop: "height", value: "100%" });
export const hScreen: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "h", prop: "height", value: "100vh" });
export const hDvh: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "h", prop: "height", value: "100dvh" });
export const hAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "h", prop: "height", value: "auto" });
export const hFit: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "h", prop: "height", value: "fit-content" });
export const maxWMd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "max_w", prop: "max-width", value: "28rem" });
export const maxWLg: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "max_w", prop: "max-width", value: "32rem" });
export const maxWXl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "max_w", prop: "max-width", value: "36rem" });
export const maxWFull: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "max_w", prop: "max-width", value: "100%" });
export const textXs: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "0.75rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(1 / 0.75)" }] });
export const textSm: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "0.875rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(1.25 / 0.875)" }] });
export const textBase: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "1rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(1.5 / 1)" }] });
export const textLg: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "1.125rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(1.75 / 1.125)" }] });
export const textXl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "1.25rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(1.75 / 1.25)" }] });
export const text2xl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "1.5rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(2 / 1.5)" }] });
export const text3xl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "font_size", prop: "font-size", value: "1.875rem" }, { $: "atom", slot: "line_height", prop: "line-height", value: "calc(2.25 / 1.875)" }] });
export const leadingNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "line_height", prop: "line-height", value: "1" });
export const leadingTight: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "line_height", prop: "line-height", value: "1.25" });
export const leadingNormal: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "line_height", prop: "line-height", value: "1.5" });
export const leadingRelaxed: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "line_height", prop: "line-height", value: "1.625" });
export const fontNormal: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "font_weight", prop: "font-weight", value: "400" });
export const fontMedium: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "font_weight", prop: "font-weight", value: "500" });
export const fontSemibold: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "font_weight", prop: "font-weight", value: "600" });
export const fontBold: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "font_weight", prop: "font-weight", value: "700" });
export const textLeft: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_align", prop: "text-align", value: "left" });
export const textCenter: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_align", prop: "text-align", value: "center" });
export const textRight: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_align", prop: "text-align", value: "right" });
export const textJustify: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_align", prop: "text-align", value: "justify" });
export const underline: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_decor", prop: "text-decoration-line", value: "underline" });
export const noUnderline: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "text_decor", prop: "text-decoration-line", value: "none" });
export const trackingTight: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "tracking", prop: "letter-spacing", value: "-0.025em" });
export const trackingNormal: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "tracking", prop: "letter-spacing", value: "0em" });
export const trackingWide: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "tracking", prop: "letter-spacing", value: "0.025em" });
export const truncate: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "overflow", prop: "overflow", value: "hidden" }, { $: "atom", slot: "text_overflow", prop: "text-overflow", value: "ellipsis" }, { $: "atom", slot: "white_space", prop: "white-space", value: "nowrap" }] });
export const border: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: "1px" }, { $: "atom", slot: "brw", prop: "border-right-width", value: "1px" }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: "1px" }, { $: "atom", slot: "blw", prop: "border-left-width", value: "1px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const border0: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: "0" }, { $: "atom", slot: "brw", prop: "border-right-width", value: "0" }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: "0" }, { $: "atom", slot: "blw", prop: "border-left-width", value: "0" }] });
export const border2: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: "2px" }, { $: "atom", slot: "brw", prop: "border-right-width", value: "2px" }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: "2px" }, { $: "atom", slot: "blw", prop: "border-left-width", value: "2px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const border4: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: "4px" }, { $: "atom", slot: "brw", prop: "border-right-width", value: "4px" }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: "4px" }, { $: "atom", slot: "blw", prop: "border-left-width", value: "4px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const borderT: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: "1px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const borderR: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "brw", prop: "border-right-width", value: "1px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const borderB: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "bbw", prop: "border-bottom-width", value: "1px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const borderL: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "blw", prop: "border-left-width", value: "1px" }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] });
export const roundedNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0" }] });
export const roundedSm: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0.25rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0.25rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0.25rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0.25rem" }] });
export const rounded: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0.25rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0.25rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0.25rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0.25rem" }] });
export const roundedMd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0.375rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0.375rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0.375rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0.375rem" }] });
export const roundedLg: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0.5rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0.5rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0.5rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0.5rem" }] });
export const roundedXl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "0.75rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "0.75rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "0.75rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "0.75rem" }] });
export const rounded2xl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "1rem" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "1rem" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "1rem" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "1rem" }] });
export const roundedFull: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: "9999px" }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: "9999px" }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: "9999px" }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: "9999px" }] });
export const shadowNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "none" });
export const shadowSm: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)" });
export const shadow: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)" });
export const shadowMd: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)" });
export const shadowLg: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)" });
export const shadowXl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "shadow", prop: "box-shadow", value: "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)" });
export const overflowHidden: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow", prop: "overflow", value: "hidden" });
export const overflowAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow", prop: "overflow", value: "auto" });
export const overflowScroll: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow", prop: "overflow", value: "scroll" });
export const overflowVisible: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow", prop: "overflow", value: "visible" });
export const overflowXAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow_x", prop: "overflow-x", value: "auto" });
export const overflowYAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "overflow_y", prop: "overflow-y", value: "auto" });
export const cursorPointer: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "cursor", prop: "cursor", value: "pointer" });
export const cursorDefault: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "cursor", prop: "cursor", value: "default" });
export const cursorNotAllowed: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "cursor", prop: "cursor", value: "not-allowed" });
export const selectNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "user_select", prop: "user-select", value: "none" });
export const pointerEventsNone: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pointer_events", prop: "pointer-events", value: "none" });
export const pointerEventsAuto: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "atom", slot: "pointer_events", prop: "pointer-events", value: "auto" });
export const transition: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "trans_prop", prop: "transition-property", value: "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter" }, { $: "atom", slot: "trans_ease", prop: "transition-timing-function", value: "cubic-bezier(0.4, 0, 0.2, 1)" }, { $: "atom", slot: "trans_dur", prop: "transition-duration", value: "150ms" }] });
export const transitionColors: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "many", items: [{ $: "atom", slot: "trans_prop", prop: "transition-property", value: "color, background-color, border-color, text-decoration-color, fill, stroke" }, { $: "atom", slot: "trans_ease", prop: "transition-timing-function", value: "cubic-bezier(0.4, 0, 0.2, 1)" }, { $: "atom", slot: "trans_dur", prop: "transition-duration", value: "150ms" }] });

export function gridCols(n: number): Decl {
  return { $: "atom", slot: "grid_cols", prop: "grid-template-columns", value: fmtGrid(n) };
}

export function gridRows(n: number): Decl {
  return { $: "atom", slot: "grid_rows", prop: "grid-template-rows", value: fmtGrid(n) };
}

export function colSpan(n: number): Decl {
  return { $: "atom", slot: "col_span", prop: "grid-column", value: fmtSpan(n) };
}

export function rowSpan(n: number): Decl {
  return { $: "atom", slot: "row_span", prop: "grid-row", value: fmtSpan(n) };
}

export function inset(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "top", prop: "top", value: v }, { $: "atom", slot: "right", prop: "right", value: v }, { $: "atom", slot: "bottom", prop: "bottom", value: v }, { $: "atom", slot: "left", prop: "left", value: v }] };
}

export function insetX(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "left", prop: "left", value: v }, { $: "atom", slot: "right", prop: "right", value: v }] };
}

export function insetY(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "top", prop: "top", value: v }, { $: "atom", slot: "bottom", prop: "bottom", value: v }] };
}

export function top(n: number): Decl {
  return { $: "atom", slot: "top", prop: "top", value: fmtSpace(n) };
}

export function right(n: number): Decl {
  return { $: "atom", slot: "right", prop: "right", value: fmtSpace(n) };
}

export function bottom(n: number): Decl {
  return { $: "atom", slot: "bottom", prop: "bottom", value: fmtSpace(n) };
}

export function left(n: number): Decl {
  return { $: "atom", slot: "left", prop: "left", value: fmtSpace(n) };
}

export function topPx(n: number): Decl {
  return { $: "atom", slot: "top", prop: "top", value: fmtPx(n) };
}

export function rightPx(n: number): Decl {
  return { $: "atom", slot: "right", prop: "right", value: fmtPx(n) };
}

export function bottomPx(n: number): Decl {
  return { $: "atom", slot: "bottom", prop: "bottom", value: fmtPx(n) };
}

export function leftPx(n: number): Decl {
  return { $: "atom", slot: "left", prop: "left", value: fmtPx(n) };
}

export function z(n: number): Decl {
  return { $: "atom", slot: "z", prop: "z-index", value: fmtInt(n) };
}

export function p(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }, { $: "atom", slot: "pl", prop: "padding-left", value: v }] };
}

export function px(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "pl", prop: "padding-left", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }] };
}

export function py(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }] };
}

export function pt(n: number): Decl {
  return { $: "atom", slot: "pt", prop: "padding-top", value: fmtSpace(n) };
}

export function pr(n: number): Decl {
  return { $: "atom", slot: "pr", prop: "padding-right", value: fmtSpace(n) };
}

export function pb(n: number): Decl {
  return { $: "atom", slot: "pb", prop: "padding-bottom", value: fmtSpace(n) };
}

export function pl(n: number): Decl {
  return { $: "atom", slot: "pl", prop: "padding-left", value: fmtSpace(n) };
}

export function pPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }, { $: "atom", slot: "pl", prop: "padding-left", value: v }] };
}

export function pxPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "pl", prop: "padding-left", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }] };
}

export function pyPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }] };
}

export function ptPx(n: number): Decl {
  return { $: "atom", slot: "pt", prop: "padding-top", value: fmtPx(n) };
}

export function prPx(n: number): Decl {
  return { $: "atom", slot: "pr", prop: "padding-right", value: fmtPx(n) };
}

export function pbPx(n: number): Decl {
  return { $: "atom", slot: "pb", prop: "padding-bottom", value: fmtPx(n) };
}

export function plPx(n: number): Decl {
  return { $: "atom", slot: "pl", prop: "padding-left", value: fmtPx(n) };
}

export function pRem(n: number): Decl {
  const v = fmtRem(n);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }, { $: "atom", slot: "pl", prop: "padding-left", value: v }] };
}

export function pRaw(raw: string): Decl {
  const v = fmtRaw(raw);
  return { $: "many", items: [{ $: "atom", slot: "pt", prop: "padding-top", value: v }, { $: "atom", slot: "pr", prop: "padding-right", value: v }, { $: "atom", slot: "pb", prop: "padding-bottom", value: v }, { $: "atom", slot: "pl", prop: "padding-left", value: v }] };
}

export function m(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "mt", prop: "margin-top", value: v }, { $: "atom", slot: "mr", prop: "margin-right", value: v }, { $: "atom", slot: "mb", prop: "margin-bottom", value: v }, { $: "atom", slot: "ml", prop: "margin-left", value: v }] };
}

export function mx(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "ml", prop: "margin-left", value: v }, { $: "atom", slot: "mr", prop: "margin-right", value: v }] };
}

export function my(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "mt", prop: "margin-top", value: v }, { $: "atom", slot: "mb", prop: "margin-bottom", value: v }] };
}

export function mt(n: number): Decl {
  return { $: "atom", slot: "mt", prop: "margin-top", value: fmtSpace(n) };
}

export function mr(n: number): Decl {
  return { $: "atom", slot: "mr", prop: "margin-right", value: fmtSpace(n) };
}

export function mb(n: number): Decl {
  return { $: "atom", slot: "mb", prop: "margin-bottom", value: fmtSpace(n) };
}

export function ml(n: number): Decl {
  return { $: "atom", slot: "ml", prop: "margin-left", value: fmtSpace(n) };
}

export function mPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "mt", prop: "margin-top", value: v }, { $: "atom", slot: "mr", prop: "margin-right", value: v }, { $: "atom", slot: "mb", prop: "margin-bottom", value: v }, { $: "atom", slot: "ml", prop: "margin-left", value: v }] };
}

export function mtPx(n: number): Decl {
  return { $: "atom", slot: "mt", prop: "margin-top", value: fmtPx(n) };
}

export function mrPx(n: number): Decl {
  return { $: "atom", slot: "mr", prop: "margin-right", value: fmtPx(n) };
}

export function mbPx(n: number): Decl {
  return { $: "atom", slot: "mb", prop: "margin-bottom", value: fmtPx(n) };
}

export function mlPx(n: number): Decl {
  return { $: "atom", slot: "ml", prop: "margin-left", value: fmtPx(n) };
}

export function gap(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "row_gap", prop: "row-gap", value: v }, { $: "atom", slot: "col_gap", prop: "column-gap", value: v }] };
}

export function gapX(n: number): Decl {
  return { $: "atom", slot: "col_gap", prop: "column-gap", value: fmtSpace(n) };
}

export function gapY(n: number): Decl {
  return { $: "atom", slot: "row_gap", prop: "row-gap", value: fmtSpace(n) };
}

export function gapPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "row_gap", prop: "row-gap", value: v }, { $: "atom", slot: "col_gap", prop: "column-gap", value: v }] };
}

export function w(n: number): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtSpace(n) };
}

export function h(n: number): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtSpace(n) };
}

export function size(n: number): Decl {
  const v = fmtSpace(n);
  return { $: "many", items: [{ $: "atom", slot: "w", prop: "width", value: v }, { $: "atom", slot: "h", prop: "height", value: v }] };
}

export function wPx(n: number): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtPx(n) };
}

export function hPx(n: number): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtPx(n) };
}

export function wRem(n: number): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtRem(n) };
}

export function hRem(n: number): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtRem(n) };
}

export function wPct(n: number): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtPct(n) };
}

export function hPct(n: number): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtPct(n) };
}

export function wFrac(num: number, den: number): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtFrac(num, den) };
}

export function hFrac(num: number, den: number): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtFrac(num, den) };
}

export function wRaw(raw: string): Decl {
  return { $: "atom", slot: "w", prop: "width", value: fmtRaw(raw) };
}

export function hRaw(raw: string): Decl {
  return { $: "atom", slot: "h", prop: "height", value: fmtRaw(raw) };
}

export function wVar(token: LenVarValue): Decl {
  return { $: "atom", slot: "w", prop: "width", value: `var(${lenVarName(token)})` };
}

export function hVar(token: LenVarValue): Decl {
  return { $: "atom", slot: "h", prop: "height", value: `var(${lenVarName(token)})` };
}

export function minW(n: number): Decl {
  return { $: "atom", slot: "min_w", prop: "min-width", value: fmtSpace(n) };
}

export function minH(n: number): Decl {
  return { $: "atom", slot: "min_h", prop: "min-height", value: fmtSpace(n) };
}

export function maxW(n: number): Decl {
  return { $: "atom", slot: "max_w", prop: "max-width", value: fmtSpace(n) };
}

export function maxH(n: number): Decl {
  return { $: "atom", slot: "max_h", prop: "max-height", value: fmtSpace(n) };
}

export function maxWPx(n: number): Decl {
  return { $: "atom", slot: "max_w", prop: "max-width", value: fmtPx(n) };
}

export function color(val: ColorValue): Decl {
  return { $: "atom", slot: "color", prop: "color", value: fmtColor(val) };
}

export function textPx(n: number): Decl {
  return { $: "atom", slot: "font_size", prop: "font-size", value: fmtPx(n) };
}

export function bg(val: ColorValue): Decl {
  return { $: "atom", slot: "bg", prop: "background-color", value: fmtColor(val) };
}

export function borderColor(val: ColorValue): Decl {
  return { $: "atom", slot: "border_color", prop: "border-color", value: fmtColor(val) };
}

export function borderW(px: number): Decl {
  const v = fmtPx(px);
  return px === 0 ? { $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: v }, { $: "atom", slot: "brw", prop: "border-right-width", value: v }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: v }, { $: "atom", slot: "blw", prop: "border-left-width", value: v }] } : { $: "many", items: [{ $: "atom", slot: "btw", prop: "border-top-width", value: v }, { $: "atom", slot: "brw", prop: "border-right-width", value: v }, { $: "atom", slot: "bbw", prop: "border-bottom-width", value: v }, { $: "atom", slot: "blw", prop: "border-left-width", value: v }, { $: "atom", slot: "border_style", prop: "border-style", value: "solid" }] };
}

export function roundedPx(n: number): Decl {
  const v = fmtPx(n);
  return { $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: v }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: v }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: v }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: v }] };
}

export function roundedVar(token: LenVarValue): Decl {
  const v = `var(${lenVarName(token)})`;
  return { $: "many", items: [{ $: "atom", slot: "rtl", prop: "border-top-left-radius", value: v }, { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: v }, { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: v }, { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: v }] };
}

export function roundedTlPx(n: number): Decl {
  return { $: "atom", slot: "rtl", prop: "border-top-left-radius", value: fmtPx(n) };
}

export function roundedTrPx(n: number): Decl {
  return { $: "atom", slot: "rtr", prop: "border-top-right-radius", value: fmtPx(n) };
}

export function roundedBrPx(n: number): Decl {
  return { $: "atom", slot: "rbr", prop: "border-bottom-right-radius", value: fmtPx(n) };
}

export function roundedBlPx(n: number): Decl {
  return { $: "atom", slot: "rbl", prop: "border-bottom-left-radius", value: fmtPx(n) };
}

export function opacity(n: number): Decl {
  return { $: "atom", slot: "opacity", prop: "opacity", value: fmtOpacity(n) };
}

export function duration(ms: number): Decl {
  return { $: "atom", slot: "trans_dur", prop: "transition-duration", value: fmtMs(ms) };
}

export function content(text: string): Decl {
  return { $: "atom", slot: "content", prop: "content", value: fmtContent(text) };
}

export const unsetP: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pt", "pr", "pb", "pl"] });
export const unsetPx: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pl", "pr"] });
export const unsetPy: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pt", "pb"] });
export const unsetPt: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pt"] });
export const unsetPr: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pr"] });
export const unsetPb: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pb"] });
export const unsetPl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["pl"] });
export const unsetM: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["mt", "mr", "mb", "ml"] });
export const unsetMx: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["ml", "mr"] });
export const unsetMy: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["mt", "mb"] });
export const unsetMt: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["mt"] });
export const unsetMr: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["mr"] });
export const unsetMb: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["mb"] });
export const unsetMl: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["ml"] });
export const unsetW: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["w"] });
export const unsetH: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["h"] });
export const unsetBg: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["bg"] });
export const unsetColor: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["color"] });
export const unsetBorder: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["btw", "brw", "bbw", "blw", "border_style"] });
export const unsetRounded: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["rtl", "rtr", "rbr", "rbl"] });
export const unsetShadow: Decl = /* @__PURE__ */ Object.freeze<Decl>({ $: "unset", slots: ["shadow"] });

export function setColor(token: ColorVarValue, val: ColorValue): Decl {
  return { $: "var", name: colorVarName(token), value: fmtColor(val) };
}

export function setLenPx(token: LenVarValue, px: number): Decl {
  return { $: "var", name: lenVarName(token), value: fmtPx(px) };
}

export function setLenRem(token: LenVarValue, rem: number): Decl {
  return { $: "var", name: lenVarName(token), value: fmtRem(rem) };
}

export function setLenRaw(token: LenVarValue, raw: string): Decl {
  return { $: "var", name: lenVarName(token), value: fmtRaw(raw) };
}

export function hover(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "hover" }, decls };
}

export function focus(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "focus" }, decls };
}

export function focusVisible(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "focus_visible" }, decls };
}

export function focusWithin(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "focus_within" }, decls };
}

export function active(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "active" }, decls };
}

export function disabled(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "disabled" }, decls };
}

export function checked(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "checked" }, decls };
}

export function before(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "before" }, decls };
}

export function after(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "after" }, decls };
}

export function placeholder(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "placeholder" }, decls };
}

export function dark(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "dark" }, decls };
}

export function sm(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "sm" }, decls };
}

export function md(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "md" }, decls };
}

export function lg(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "lg" }, decls };
}

export function xl(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "xl" }, decls };
}

export function xl2(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "xl2" }, decls };
}

export function media(query: string, decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "media", query }, decls };
}

export function container(name: string, query: string, decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "container", name, query }, decls };
}

export function data(name: string, value: string, decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "data", name, value }, decls };
}

export function aria(name: string, value: string, decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "aria", name, value }, decls };
}

export function ariaExpanded(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "aria", name: "expanded", value: "true" }, decls };
}

export function ariaSelected(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "aria", name: "selected", value: "true" }, decls };
}

export function ariaDisabled(decls: readonly Decl[]): Decl {
  return { $: "cond", cond: { kind: "aria", name: "disabled", value: "true" }, decls };
}
