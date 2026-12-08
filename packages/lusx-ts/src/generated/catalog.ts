// Single-source-of-truth compiler catalog generated from `packages/lusx/spec/lusx-catalog.json`
// + `packages/lusx/spec/tailwind-tokens.json`. DO NOT EDIT BY HAND.
import {
  fmtColorAlpha,
  fmtContent,
  fmtFrac,
  fmtGrid,
  fmtInt,
  fmtMs,
  fmtOklch,
  fmtOpacity,
  fmtPct,
  fmtPx,
  fmtRem,
  fmtSpace,
  fmtSpan,
  normalizeVarName,
} from "../compiler/fmt.ts";
import type { Condition, Decl, FmtKind, ParamType, SimpleConditionKind } from "../compiler/ir.ts";
export {
  CATALOG_VERSION,
  SLOT_INDEX,
  SHORTHAND_SLOTS,
  breakpointHeader,
  breakpointQuery,
  isShorthandSlot,
  slotOrderIndex,
} from "./meta.ts";

export interface SlotSpec {
  readonly id: string;
  readonly shorthand: boolean;
  readonly order: number;
}

export interface AtomSpec {
  readonly slot: string;
  readonly prop: string;
  readonly value: string;
}

export interface TargetSpec {
  readonly slot: string;
  readonly prop: string;
  readonly conditionalNonZero?: string;
}

export interface ParamUtilSpec {
  readonly name: string;
  readonly params: readonly ParamType[];
  readonly fmt: FmtKind;
  readonly targets: readonly TargetSpec[];
  readonly dynamicSupported: boolean;
  readonly exclusionReason: string | undefined;
}

export interface DynamicRecipe {
  readonly name: string;
  readonly params: readonly ParamType[];
  readonly fmt: FmtKind;
  readonly targets: readonly { readonly slot: string; readonly prop: string }[];
}

export interface VarSetterSpec {
  readonly name: string;
  readonly varKind: "ColorVar" | "LenVar";
  readonly fmt: FmtKind;
}

export interface ConditionSpec {
  readonly name: string;
  readonly kind: string;
  readonly category:
    | "pseudo_class"
    | "pseudo_elem"
    | "dark"
    | "breakpoint"
    | "at_rule"
    | "attr"
    | "attr_preset";
  readonly selector: string;
  readonly query: string;
  readonly tier: number;
  readonly arity: number;
  readonly preset: readonly [string, string] | undefined;
}

export type ParamArg =
  | { readonly $: "int"; readonly value: number }
  | { readonly $: "float"; readonly value: number }
  | { readonly $: "string"; readonly value: string }
  | { readonly $: "var_name"; readonly value: string };

export type CArg =
  | { readonly $: "string"; readonly value: string }
  | { readonly $: "int"; readonly value: number }
  | { readonly $: "float"; readonly value: number };

export const SLOT_ORDER: readonly SlotSpec[] = [
  { id: "display", shorthand: false, order: 1 },
  { id: "box_sizing", shorthand: false, order: 2 },
  { id: "flex_dir", shorthand: false, order: 3 },
  { id: "flex_wrap", shorthand: false, order: 4 },
  { id: "flex", shorthand: true, order: 5 },
  { id: "flex_grow", shorthand: false, order: 6 },
  { id: "flex_shrink", shorthand: false, order: 7 },
  { id: "items", shorthand: false, order: 8 },
  { id: "self", shorthand: false, order: 9 },
  { id: "justify", shorthand: false, order: 10 },
  { id: "grid_cols", shorthand: false, order: 11 },
  { id: "grid_rows", shorthand: false, order: 12 },
  { id: "col_span", shorthand: false, order: 13 },
  { id: "row_span", shorthand: false, order: 14 },
  { id: "row_gap", shorthand: false, order: 15 },
  { id: "col_gap", shorthand: false, order: 16 },
  { id: "pos", shorthand: false, order: 17 },
  { id: "top", shorthand: false, order: 18 },
  { id: "right", shorthand: false, order: 19 },
  { id: "bottom", shorthand: false, order: 20 },
  { id: "left", shorthand: false, order: 21 },
  { id: "z", shorthand: false, order: 22 },
  { id: "pt", shorthand: false, order: 23 },
  { id: "pr", shorthand: false, order: 24 },
  { id: "pb", shorthand: false, order: 25 },
  { id: "pl", shorthand: false, order: 26 },
  { id: "mt", shorthand: false, order: 27 },
  { id: "mr", shorthand: false, order: 28 },
  { id: "mb", shorthand: false, order: 29 },
  { id: "ml", shorthand: false, order: 30 },
  { id: "w", shorthand: false, order: 31 },
  { id: "h", shorthand: false, order: 32 },
  { id: "min_w", shorthand: false, order: 33 },
  { id: "min_h", shorthand: false, order: 34 },
  { id: "max_w", shorthand: false, order: 35 },
  { id: "max_h", shorthand: false, order: 36 },
  { id: "color", shorthand: false, order: 37 },
  { id: "font_size", shorthand: false, order: 38 },
  { id: "line_height", shorthand: false, order: 39 },
  { id: "font_weight", shorthand: false, order: 40 },
  { id: "text_align", shorthand: false, order: 41 },
  { id: "text_decor", shorthand: false, order: 42 },
  { id: "tracking", shorthand: false, order: 43 },
  { id: "text_overflow", shorthand: false, order: 44 },
  { id: "white_space", shorthand: false, order: 45 },
  { id: "bg", shorthand: false, order: 46 },
  { id: "btw", shorthand: false, order: 47 },
  { id: "brw", shorthand: false, order: 48 },
  { id: "bbw", shorthand: false, order: 49 },
  { id: "blw", shorthand: false, order: 50 },
  { id: "border_style", shorthand: false, order: 51 },
  { id: "border_color", shorthand: false, order: 52 },
  { id: "rtl", shorthand: false, order: 53 },
  { id: "rtr", shorthand: false, order: 54 },
  { id: "rbr", shorthand: false, order: 55 },
  { id: "rbl", shorthand: false, order: 56 },
  { id: "shadow", shorthand: false, order: 57 },
  { id: "opacity", shorthand: false, order: 58 },
  { id: "overflow", shorthand: true, order: 59 },
  { id: "overflow_x", shorthand: false, order: 60 },
  { id: "overflow_y", shorthand: false, order: 61 },
  { id: "cursor", shorthand: false, order: 62 },
  { id: "user_select", shorthand: false, order: 63 },
  { id: "pointer_events", shorthand: false, order: 64 },
  { id: "trans_prop", shorthand: false, order: 65 },
  { id: "trans_ease", shorthand: false, order: 66 },
  { id: "trans_dur", shorthand: false, order: 67 },
  { id: "content", shorthand: false, order: 68 },
];

export const STATIC_CONSTS: ReadonlyMap<string, readonly AtomSpec[]> = new Map([
  ["block", [{ slot: "display", prop: "display", value: "block" }]],
  ["inline_block", [{ slot: "display", prop: "display", value: "inline-block" }]],
  ["inline", [{ slot: "display", prop: "display", value: "inline" }]],
  ["flex", [{ slot: "display", prop: "display", value: "flex" }]],
  ["inline_flex", [{ slot: "display", prop: "display", value: "inline-flex" }]],
  ["grid", [{ slot: "display", prop: "display", value: "grid" }]],
  ["inline_grid", [{ slot: "display", prop: "display", value: "inline-grid" }]],
  ["contents", [{ slot: "display", prop: "display", value: "contents" }]],
  ["hidden", [{ slot: "display", prop: "display", value: "none" }]],
  ["box_border", [{ slot: "box_sizing", prop: "box-sizing", value: "border-box" }]],
  ["box_content", [{ slot: "box_sizing", prop: "box-sizing", value: "content-box" }]],
  ["flex_row", [{ slot: "flex_dir", prop: "flex-direction", value: "row" }]],
  ["flex_row_reverse", [{ slot: "flex_dir", prop: "flex-direction", value: "row-reverse" }]],
  ["flex_col", [{ slot: "flex_dir", prop: "flex-direction", value: "column" }]],
  ["flex_col_reverse", [{ slot: "flex_dir", prop: "flex-direction", value: "column-reverse" }]],
  ["flex_wrap", [{ slot: "flex_wrap", prop: "flex-wrap", value: "wrap" }]],
  ["flex_nowrap", [{ slot: "flex_wrap", prop: "flex-wrap", value: "nowrap" }]],
  ["flex_1", [{ slot: "flex", prop: "flex", value: "1 1 0%" }]],
  ["flex_auto", [{ slot: "flex", prop: "flex", value: "1 1 auto" }]],
  ["flex_none", [{ slot: "flex", prop: "flex", value: "none" }]],
  ["grow", [{ slot: "flex_grow", prop: "flex-grow", value: "1" }]],
  ["grow_0", [{ slot: "flex_grow", prop: "flex-grow", value: "0" }]],
  ["shrink", [{ slot: "flex_shrink", prop: "flex-shrink", value: "1" }]],
  ["shrink_0", [{ slot: "flex_shrink", prop: "flex-shrink", value: "0" }]],
  ["items_start", [{ slot: "items", prop: "align-items", value: "flex-start" }]],
  ["items_center", [{ slot: "items", prop: "align-items", value: "center" }]],
  ["items_end", [{ slot: "items", prop: "align-items", value: "flex-end" }]],
  ["items_stretch", [{ slot: "items", prop: "align-items", value: "stretch" }]],
  ["items_baseline", [{ slot: "items", prop: "align-items", value: "baseline" }]],
  ["self_auto", [{ slot: "self", prop: "align-self", value: "auto" }]],
  ["self_start", [{ slot: "self", prop: "align-self", value: "flex-start" }]],
  ["self_center", [{ slot: "self", prop: "align-self", value: "center" }]],
  ["self_end", [{ slot: "self", prop: "align-self", value: "flex-end" }]],
  ["self_stretch", [{ slot: "self", prop: "align-self", value: "stretch" }]],
  ["justify_start", [{ slot: "justify", prop: "justify-content", value: "flex-start" }]],
  ["justify_center", [{ slot: "justify", prop: "justify-content", value: "center" }]],
  ["justify_end", [{ slot: "justify", prop: "justify-content", value: "flex-end" }]],
  ["justify_between", [{ slot: "justify", prop: "justify-content", value: "space-between" }]],
  ["justify_around", [{ slot: "justify", prop: "justify-content", value: "space-around" }]],
  ["justify_evenly", [{ slot: "justify", prop: "justify-content", value: "space-evenly" }]],
  ["relative", [{ slot: "pos", prop: "position", value: "relative" }]],
  ["absolute", [{ slot: "pos", prop: "position", value: "absolute" }]],
  ["fixed", [{ slot: "pos", prop: "position", value: "fixed" }]],
  ["sticky", [{ slot: "pos", prop: "position", value: "sticky" }]],
  ["m_auto", [{ slot: "mt", prop: "margin-top", value: "auto" }, { slot: "mr", prop: "margin-right", value: "auto" }, { slot: "mb", prop: "margin-bottom", value: "auto" }, { slot: "ml", prop: "margin-left", value: "auto" }]],
  ["mx_auto", [{ slot: "ml", prop: "margin-left", value: "auto" }, { slot: "mr", prop: "margin-right", value: "auto" }]],
  ["ml_auto", [{ slot: "ml", prop: "margin-left", value: "auto" }]],
  ["mr_auto", [{ slot: "mr", prop: "margin-right", value: "auto" }]],
  ["w_full", [{ slot: "w", prop: "width", value: "100%" }]],
  ["w_screen", [{ slot: "w", prop: "width", value: "100vw" }]],
  ["w_auto", [{ slot: "w", prop: "width", value: "auto" }]],
  ["w_fit", [{ slot: "w", prop: "width", value: "fit-content" }]],
  ["w_min", [{ slot: "w", prop: "width", value: "min-content" }]],
  ["w_max", [{ slot: "w", prop: "width", value: "max-content" }]],
  ["h_full", [{ slot: "h", prop: "height", value: "100%" }]],
  ["h_screen", [{ slot: "h", prop: "height", value: "100vh" }]],
  ["h_dvh", [{ slot: "h", prop: "height", value: "100dvh" }]],
  ["h_auto", [{ slot: "h", prop: "height", value: "auto" }]],
  ["h_fit", [{ slot: "h", prop: "height", value: "fit-content" }]],
  ["max_w_md", [{ slot: "max_w", prop: "max-width", value: "28rem" }]],
  ["max_w_lg", [{ slot: "max_w", prop: "max-width", value: "32rem" }]],
  ["max_w_xl", [{ slot: "max_w", prop: "max-width", value: "36rem" }]],
  ["max_w_full", [{ slot: "max_w", prop: "max-width", value: "100%" }]],
  ["text_xs", [{ slot: "font_size", prop: "font-size", value: "0.75rem" }, { slot: "line_height", prop: "line-height", value: "calc(1 / 0.75)" }]],
  ["text_sm", [{ slot: "font_size", prop: "font-size", value: "0.875rem" }, { slot: "line_height", prop: "line-height", value: "calc(1.25 / 0.875)" }]],
  ["text_base", [{ slot: "font_size", prop: "font-size", value: "1rem" }, { slot: "line_height", prop: "line-height", value: "calc(1.5 / 1)" }]],
  ["text_lg", [{ slot: "font_size", prop: "font-size", value: "1.125rem" }, { slot: "line_height", prop: "line-height", value: "calc(1.75 / 1.125)" }]],
  ["text_xl", [{ slot: "font_size", prop: "font-size", value: "1.25rem" }, { slot: "line_height", prop: "line-height", value: "calc(1.75 / 1.25)" }]],
  ["text_2xl", [{ slot: "font_size", prop: "font-size", value: "1.5rem" }, { slot: "line_height", prop: "line-height", value: "calc(2 / 1.5)" }]],
  ["text_3xl", [{ slot: "font_size", prop: "font-size", value: "1.875rem" }, { slot: "line_height", prop: "line-height", value: "calc(2.25 / 1.875)" }]],
  ["leading_none", [{ slot: "line_height", prop: "line-height", value: "1" }]],
  ["leading_tight", [{ slot: "line_height", prop: "line-height", value: "1.25" }]],
  ["leading_normal", [{ slot: "line_height", prop: "line-height", value: "1.5" }]],
  ["leading_relaxed", [{ slot: "line_height", prop: "line-height", value: "1.625" }]],
  ["font_normal", [{ slot: "font_weight", prop: "font-weight", value: "400" }]],
  ["font_medium", [{ slot: "font_weight", prop: "font-weight", value: "500" }]],
  ["font_semibold", [{ slot: "font_weight", prop: "font-weight", value: "600" }]],
  ["font_bold", [{ slot: "font_weight", prop: "font-weight", value: "700" }]],
  ["text_left", [{ slot: "text_align", prop: "text-align", value: "left" }]],
  ["text_center", [{ slot: "text_align", prop: "text-align", value: "center" }]],
  ["text_right", [{ slot: "text_align", prop: "text-align", value: "right" }]],
  ["text_justify", [{ slot: "text_align", prop: "text-align", value: "justify" }]],
  ["underline", [{ slot: "text_decor", prop: "text-decoration-line", value: "underline" }]],
  ["no_underline", [{ slot: "text_decor", prop: "text-decoration-line", value: "none" }]],
  ["tracking_tight", [{ slot: "tracking", prop: "letter-spacing", value: "-0.025em" }]],
  ["tracking_normal", [{ slot: "tracking", prop: "letter-spacing", value: "0em" }]],
  ["tracking_wide", [{ slot: "tracking", prop: "letter-spacing", value: "0.025em" }]],
  ["truncate", [{ slot: "overflow", prop: "overflow", value: "hidden" }, { slot: "text_overflow", prop: "text-overflow", value: "ellipsis" }, { slot: "white_space", prop: "white-space", value: "nowrap" }]],
  ["border", [{ slot: "btw", prop: "border-top-width", value: "1px" }, { slot: "brw", prop: "border-right-width", value: "1px" }, { slot: "bbw", prop: "border-bottom-width", value: "1px" }, { slot: "blw", prop: "border-left-width", value: "1px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_0", [{ slot: "btw", prop: "border-top-width", value: "0" }, { slot: "brw", prop: "border-right-width", value: "0" }, { slot: "bbw", prop: "border-bottom-width", value: "0" }, { slot: "blw", prop: "border-left-width", value: "0" }]],
  ["border_2", [{ slot: "btw", prop: "border-top-width", value: "2px" }, { slot: "brw", prop: "border-right-width", value: "2px" }, { slot: "bbw", prop: "border-bottom-width", value: "2px" }, { slot: "blw", prop: "border-left-width", value: "2px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_4", [{ slot: "btw", prop: "border-top-width", value: "4px" }, { slot: "brw", prop: "border-right-width", value: "4px" }, { slot: "bbw", prop: "border-bottom-width", value: "4px" }, { slot: "blw", prop: "border-left-width", value: "4px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_t", [{ slot: "btw", prop: "border-top-width", value: "1px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_r", [{ slot: "brw", prop: "border-right-width", value: "1px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_b", [{ slot: "bbw", prop: "border-bottom-width", value: "1px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["border_l", [{ slot: "blw", prop: "border-left-width", value: "1px" }, { slot: "border_style", prop: "border-style", value: "solid" }]],
  ["rounded_none", [{ slot: "rtl", prop: "border-top-left-radius", value: "0" }, { slot: "rtr", prop: "border-top-right-radius", value: "0" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0" }]],
  ["rounded_sm", [{ slot: "rtl", prop: "border-top-left-radius", value: "0.25rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "0.25rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0.25rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0.25rem" }]],
  ["rounded", [{ slot: "rtl", prop: "border-top-left-radius", value: "0.25rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "0.25rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0.25rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0.25rem" }]],
  ["rounded_md", [{ slot: "rtl", prop: "border-top-left-radius", value: "0.375rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "0.375rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0.375rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0.375rem" }]],
  ["rounded_lg", [{ slot: "rtl", prop: "border-top-left-radius", value: "0.5rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "0.5rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0.5rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0.5rem" }]],
  ["rounded_xl", [{ slot: "rtl", prop: "border-top-left-radius", value: "0.75rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "0.75rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "0.75rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "0.75rem" }]],
  ["rounded_2xl", [{ slot: "rtl", prop: "border-top-left-radius", value: "1rem" }, { slot: "rtr", prop: "border-top-right-radius", value: "1rem" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "1rem" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "1rem" }]],
  ["rounded_full", [{ slot: "rtl", prop: "border-top-left-radius", value: "9999px" }, { slot: "rtr", prop: "border-top-right-radius", value: "9999px" }, { slot: "rbr", prop: "border-bottom-right-radius", value: "9999px" }, { slot: "rbl", prop: "border-bottom-left-radius", value: "9999px" }]],
  ["shadow_none", [{ slot: "shadow", prop: "box-shadow", value: "none" }]],
  ["shadow_sm", [{ slot: "shadow", prop: "box-shadow", value: "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)" }]],
  ["shadow", [{ slot: "shadow", prop: "box-shadow", value: "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)" }]],
  ["shadow_md", [{ slot: "shadow", prop: "box-shadow", value: "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)" }]],
  ["shadow_lg", [{ slot: "shadow", prop: "box-shadow", value: "0 10px 15px -3px rgb(0 0 0 / 0.1), 0 4px 6px -4px rgb(0 0 0 / 0.1)" }]],
  ["shadow_xl", [{ slot: "shadow", prop: "box-shadow", value: "0 20px 25px -5px rgb(0 0 0 / 0.1), 0 8px 10px -6px rgb(0 0 0 / 0.1)" }]],
  ["overflow_hidden", [{ slot: "overflow", prop: "overflow", value: "hidden" }]],
  ["overflow_auto", [{ slot: "overflow", prop: "overflow", value: "auto" }]],
  ["overflow_scroll", [{ slot: "overflow", prop: "overflow", value: "scroll" }]],
  ["overflow_visible", [{ slot: "overflow", prop: "overflow", value: "visible" }]],
  ["overflow_x_auto", [{ slot: "overflow_x", prop: "overflow-x", value: "auto" }]],
  ["overflow_y_auto", [{ slot: "overflow_y", prop: "overflow-y", value: "auto" }]],
  ["cursor_pointer", [{ slot: "cursor", prop: "cursor", value: "pointer" }]],
  ["cursor_default", [{ slot: "cursor", prop: "cursor", value: "default" }]],
  ["cursor_not_allowed", [{ slot: "cursor", prop: "cursor", value: "not-allowed" }]],
  ["select_none", [{ slot: "user_select", prop: "user-select", value: "none" }]],
  ["pointer_events_none", [{ slot: "pointer_events", prop: "pointer-events", value: "none" }]],
  ["pointer_events_auto", [{ slot: "pointer_events", prop: "pointer-events", value: "auto" }]],
  ["transition", [{ slot: "trans_prop", prop: "transition-property", value: "color, background-color, border-color, text-decoration-color, fill, stroke, opacity, box-shadow, transform, filter" }, { slot: "trans_ease", prop: "transition-timing-function", value: "cubic-bezier(0.4, 0, 0.2, 1)" }, { slot: "trans_dur", prop: "transition-duration", value: "150ms" }]],
  ["transition_colors", [{ slot: "trans_prop", prop: "transition-property", value: "color, background-color, border-color, text-decoration-color, fill, stroke" }, { slot: "trans_ease", prop: "transition-timing-function", value: "cubic-bezier(0.4, 0, 0.2, 1)" }, { slot: "trans_dur", prop: "transition-duration", value: "150ms" }]],
]);

export const UNSETS: ReadonlyMap<string, readonly string[]> = new Map([
  ["unset_p", ["pt", "pr", "pb", "pl"]],
  ["unset_px", ["pl", "pr"]],
  ["unset_py", ["pt", "pb"]],
  ["unset_pt", ["pt"]],
  ["unset_pr", ["pr"]],
  ["unset_pb", ["pb"]],
  ["unset_pl", ["pl"]],
  ["unset_m", ["mt", "mr", "mb", "ml"]],
  ["unset_mx", ["ml", "mr"]],
  ["unset_my", ["mt", "mb"]],
  ["unset_mt", ["mt"]],
  ["unset_mr", ["mr"]],
  ["unset_mb", ["mb"]],
  ["unset_ml", ["ml"]],
  ["unset_w", ["w"]],
  ["unset_h", ["h"]],
  ["unset_bg", ["bg"]],
  ["unset_color", ["color"]],
  ["unset_border", ["btw", "brw", "bbw", "blw", "border_style"]],
  ["unset_rounded", ["rtl", "rtr", "rbr", "rbl"]],
  ["unset_shadow", ["shadow"]],
]);

export const PARAM_UTILS: ReadonlyMap<string, ParamUtilSpec> = new Map([
  ["grid_cols", { name: "grid_cols", params: ["Int"], fmt: "grid", targets: [{ slot: "grid_cols", prop: "grid-template-columns" }], dynamicSupported: true, exclusionReason: undefined }],
  ["grid_rows", { name: "grid_rows", params: ["Int"], fmt: "grid", targets: [{ slot: "grid_rows", prop: "grid-template-rows" }], dynamicSupported: true, exclusionReason: undefined }],
  ["col_span", { name: "col_span", params: ["Int"], fmt: "span", targets: [{ slot: "col_span", prop: "grid-column" }], dynamicSupported: true, exclusionReason: undefined }],
  ["row_span", { name: "row_span", params: ["Int"], fmt: "span", targets: [{ slot: "row_span", prop: "grid-row" }], dynamicSupported: true, exclusionReason: undefined }],
  ["inset", { name: "inset", params: ["Int"], fmt: "space", targets: [{ slot: "top", prop: "top" }, { slot: "right", prop: "right" }, { slot: "bottom", prop: "bottom" }, { slot: "left", prop: "left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["inset_x", { name: "inset_x", params: ["Int"], fmt: "space", targets: [{ slot: "left", prop: "left" }, { slot: "right", prop: "right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["inset_y", { name: "inset_y", params: ["Int"], fmt: "space", targets: [{ slot: "top", prop: "top" }, { slot: "bottom", prop: "bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["top", { name: "top", params: ["Int"], fmt: "space", targets: [{ slot: "top", prop: "top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["right", { name: "right", params: ["Int"], fmt: "space", targets: [{ slot: "right", prop: "right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["bottom", { name: "bottom", params: ["Int"], fmt: "space", targets: [{ slot: "bottom", prop: "bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["left", { name: "left", params: ["Int"], fmt: "space", targets: [{ slot: "left", prop: "left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["top_px", { name: "top_px", params: ["Int"], fmt: "px", targets: [{ slot: "top", prop: "top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["right_px", { name: "right_px", params: ["Int"], fmt: "px", targets: [{ slot: "right", prop: "right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["bottom_px", { name: "bottom_px", params: ["Int"], fmt: "px", targets: [{ slot: "bottom", prop: "bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["left_px", { name: "left_px", params: ["Int"], fmt: "px", targets: [{ slot: "left", prop: "left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["z", { name: "z", params: ["Int"], fmt: "int", targets: [{ slot: "z", prop: "z-index" }], dynamicSupported: true, exclusionReason: undefined }],
  ["p", { name: "p", params: ["Int"], fmt: "space", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pr", prop: "padding-right" }, { slot: "pb", prop: "padding-bottom" }, { slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["px", { name: "px", params: ["Int"], fmt: "space", targets: [{ slot: "pl", prop: "padding-left" }, { slot: "pr", prop: "padding-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["py", { name: "py", params: ["Int"], fmt: "space", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pb", prop: "padding-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pt", { name: "pt", params: ["Int"], fmt: "space", targets: [{ slot: "pt", prop: "padding-top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pr", { name: "pr", params: ["Int"], fmt: "space", targets: [{ slot: "pr", prop: "padding-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pb", { name: "pb", params: ["Int"], fmt: "space", targets: [{ slot: "pb", prop: "padding-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pl", { name: "pl", params: ["Int"], fmt: "space", targets: [{ slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["p_px", { name: "p_px", params: ["Int"], fmt: "px", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pr", prop: "padding-right" }, { slot: "pb", prop: "padding-bottom" }, { slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["px_px", { name: "px_px", params: ["Int"], fmt: "px", targets: [{ slot: "pl", prop: "padding-left" }, { slot: "pr", prop: "padding-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["py_px", { name: "py_px", params: ["Int"], fmt: "px", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pb", prop: "padding-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pt_px", { name: "pt_px", params: ["Int"], fmt: "px", targets: [{ slot: "pt", prop: "padding-top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pr_px", { name: "pr_px", params: ["Int"], fmt: "px", targets: [{ slot: "pr", prop: "padding-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pb_px", { name: "pb_px", params: ["Int"], fmt: "px", targets: [{ slot: "pb", prop: "padding-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["pl_px", { name: "pl_px", params: ["Int"], fmt: "px", targets: [{ slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["p_rem", { name: "p_rem", params: ["Float"], fmt: "rem", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pr", prop: "padding-right" }, { slot: "pb", prop: "padding-bottom" }, { slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["p_raw", { name: "p_raw", params: ["String"], fmt: "raw", targets: [{ slot: "pt", prop: "padding-top" }, { slot: "pr", prop: "padding-right" }, { slot: "pb", prop: "padding-bottom" }, { slot: "pl", prop: "padding-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["m", { name: "m", params: ["Int"], fmt: "space", targets: [{ slot: "mt", prop: "margin-top" }, { slot: "mr", prop: "margin-right" }, { slot: "mb", prop: "margin-bottom" }, { slot: "ml", prop: "margin-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mx", { name: "mx", params: ["Int"], fmt: "space", targets: [{ slot: "ml", prop: "margin-left" }, { slot: "mr", prop: "margin-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["my", { name: "my", params: ["Int"], fmt: "space", targets: [{ slot: "mt", prop: "margin-top" }, { slot: "mb", prop: "margin-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mt", { name: "mt", params: ["Int"], fmt: "space", targets: [{ slot: "mt", prop: "margin-top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mr", { name: "mr", params: ["Int"], fmt: "space", targets: [{ slot: "mr", prop: "margin-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mb", { name: "mb", params: ["Int"], fmt: "space", targets: [{ slot: "mb", prop: "margin-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["ml", { name: "ml", params: ["Int"], fmt: "space", targets: [{ slot: "ml", prop: "margin-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["m_px", { name: "m_px", params: ["Int"], fmt: "px", targets: [{ slot: "mt", prop: "margin-top" }, { slot: "mr", prop: "margin-right" }, { slot: "mb", prop: "margin-bottom" }, { slot: "ml", prop: "margin-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mt_px", { name: "mt_px", params: ["Int"], fmt: "px", targets: [{ slot: "mt", prop: "margin-top" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mr_px", { name: "mr_px", params: ["Int"], fmt: "px", targets: [{ slot: "mr", prop: "margin-right" }], dynamicSupported: true, exclusionReason: undefined }],
  ["mb_px", { name: "mb_px", params: ["Int"], fmt: "px", targets: [{ slot: "mb", prop: "margin-bottom" }], dynamicSupported: true, exclusionReason: undefined }],
  ["ml_px", { name: "ml_px", params: ["Int"], fmt: "px", targets: [{ slot: "ml", prop: "margin-left" }], dynamicSupported: true, exclusionReason: undefined }],
  ["gap", { name: "gap", params: ["Int"], fmt: "space", targets: [{ slot: "row_gap", prop: "row-gap" }, { slot: "col_gap", prop: "column-gap" }], dynamicSupported: true, exclusionReason: undefined }],
  ["gap_x", { name: "gap_x", params: ["Int"], fmt: "space", targets: [{ slot: "col_gap", prop: "column-gap" }], dynamicSupported: true, exclusionReason: undefined }],
  ["gap_y", { name: "gap_y", params: ["Int"], fmt: "space", targets: [{ slot: "row_gap", prop: "row-gap" }], dynamicSupported: true, exclusionReason: undefined }],
  ["gap_px", { name: "gap_px", params: ["Int"], fmt: "px", targets: [{ slot: "row_gap", prop: "row-gap" }, { slot: "col_gap", prop: "column-gap" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w", { name: "w", params: ["Int"], fmt: "space", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h", { name: "h", params: ["Int"], fmt: "space", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["size", { name: "size", params: ["Int"], fmt: "space", targets: [{ slot: "w", prop: "width" }, { slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_px", { name: "w_px", params: ["Int"], fmt: "px", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h_px", { name: "h_px", params: ["Int"], fmt: "px", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_rem", { name: "w_rem", params: ["Float"], fmt: "rem", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h_rem", { name: "h_rem", params: ["Float"], fmt: "rem", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_pct", { name: "w_pct", params: ["Float"], fmt: "pct", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h_pct", { name: "h_pct", params: ["Float"], fmt: "pct", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_frac", { name: "w_frac", params: ["Int", "Int"], fmt: "frac", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h_frac", { name: "h_frac", params: ["Int", "Int"], fmt: "frac", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_raw", { name: "w_raw", params: ["String"], fmt: "raw", targets: [{ slot: "w", prop: "width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["h_raw", { name: "h_raw", params: ["String"], fmt: "raw", targets: [{ slot: "h", prop: "height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["w_var", { name: "w_var", params: ["LenVar"], fmt: "len_var", targets: [{ slot: "w", prop: "width" }], dynamicSupported: false, exclusionReason: "len_var_token_must_be_static_const" }],
  ["h_var", { name: "h_var", params: ["LenVar"], fmt: "len_var", targets: [{ slot: "h", prop: "height" }], dynamicSupported: false, exclusionReason: "len_var_token_must_be_static_const" }],
  ["min_w", { name: "min_w", params: ["Int"], fmt: "space", targets: [{ slot: "min_w", prop: "min-width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["min_h", { name: "min_h", params: ["Int"], fmt: "space", targets: [{ slot: "min_h", prop: "min-height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["max_w", { name: "max_w", params: ["Int"], fmt: "space", targets: [{ slot: "max_w", prop: "max-width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["max_h", { name: "max_h", params: ["Int"], fmt: "space", targets: [{ slot: "max_h", prop: "max-height" }], dynamicSupported: true, exclusionReason: undefined }],
  ["max_w_px", { name: "max_w_px", params: ["Int"], fmt: "px", targets: [{ slot: "max_w", prop: "max-width" }], dynamicSupported: true, exclusionReason: undefined }],
  ["color", { name: "color", params: ["Color"], fmt: "color", targets: [{ slot: "color", prop: "color" }], dynamicSupported: true, exclusionReason: undefined }],
  ["text_px", { name: "text_px", params: ["Int"], fmt: "px", targets: [{ slot: "font_size", prop: "font-size" }], dynamicSupported: true, exclusionReason: undefined }],
  ["bg", { name: "bg", params: ["Color"], fmt: "color", targets: [{ slot: "bg", prop: "background-color" }], dynamicSupported: true, exclusionReason: undefined }],
  ["border_color", { name: "border_color", params: ["Color"], fmt: "color", targets: [{ slot: "border_color", prop: "border-color" }], dynamicSupported: true, exclusionReason: undefined }],
  ["border_w", { name: "border_w", params: ["Int"], fmt: "border_w", targets: [{ slot: "btw", prop: "border-top-width" }, { slot: "brw", prop: "border-right-width" }, { slot: "bbw", prop: "border-bottom-width" }, { slot: "blw", prop: "border-left-width" }, { slot: "border_style", prop: "border-style", conditionalNonZero: "solid" }], dynamicSupported: false, exclusionReason: "conditional_border_style_depends_on_zero_check" }],
  ["rounded_px", { name: "rounded_px", params: ["Int"], fmt: "px", targets: [{ slot: "rtl", prop: "border-top-left-radius" }, { slot: "rtr", prop: "border-top-right-radius" }, { slot: "rbr", prop: "border-bottom-right-radius" }, { slot: "rbl", prop: "border-bottom-left-radius" }], dynamicSupported: true, exclusionReason: undefined }],
  ["rounded_var", { name: "rounded_var", params: ["LenVar"], fmt: "len_var", targets: [{ slot: "rtl", prop: "border-top-left-radius" }, { slot: "rtr", prop: "border-top-right-radius" }, { slot: "rbr", prop: "border-bottom-right-radius" }, { slot: "rbl", prop: "border-bottom-left-radius" }], dynamicSupported: false, exclusionReason: "len_var_token_must_be_static_const" }],
  ["rounded_tl_px", { name: "rounded_tl_px", params: ["Int"], fmt: "px", targets: [{ slot: "rtl", prop: "border-top-left-radius" }], dynamicSupported: true, exclusionReason: undefined }],
  ["rounded_tr_px", { name: "rounded_tr_px", params: ["Int"], fmt: "px", targets: [{ slot: "rtr", prop: "border-top-right-radius" }], dynamicSupported: true, exclusionReason: undefined }],
  ["rounded_br_px", { name: "rounded_br_px", params: ["Int"], fmt: "px", targets: [{ slot: "rbr", prop: "border-bottom-right-radius" }], dynamicSupported: true, exclusionReason: undefined }],
  ["rounded_bl_px", { name: "rounded_bl_px", params: ["Int"], fmt: "px", targets: [{ slot: "rbl", prop: "border-bottom-left-radius" }], dynamicSupported: true, exclusionReason: undefined }],
  ["opacity", { name: "opacity", params: ["Int"], fmt: "opacity", targets: [{ slot: "opacity", prop: "opacity" }], dynamicSupported: true, exclusionReason: undefined }],
  ["duration", { name: "duration", params: ["Int"], fmt: "ms", targets: [{ slot: "trans_dur", prop: "transition-duration" }], dynamicSupported: true, exclusionReason: undefined }],
  ["content", { name: "content", params: ["String"], fmt: "content", targets: [{ slot: "content", prop: "content" }], dynamicSupported: true, exclusionReason: undefined }],
]);

export const VAR_SETTERS: ReadonlyMap<string, VarSetterSpec> = new Map([
  ["set_color", { name: "set_color", varKind: "ColorVar", fmt: "color" }],
  ["set_len_px", { name: "set_len_px", varKind: "LenVar", fmt: "px" }],
  ["set_len_rem", { name: "set_len_rem", varKind: "LenVar", fmt: "rem" }],
  ["set_len_raw", { name: "set_len_raw", varKind: "LenVar", fmt: "raw" }],
]);

export const CONDITIONS: ReadonlyMap<string, ConditionSpec> = new Map([
  ["hover", { name: "hover", kind: "hover", category: "pseudo_class", selector: ":hover", query: "", tier: 304, arity: 0, preset: undefined }],
  ["focus", { name: "focus", kind: "focus", category: "pseudo_class", selector: ":focus", query: "", tier: 305, arity: 0, preset: undefined }],
  ["focus_visible", { name: "focus_visible", kind: "focus_visible", category: "pseudo_class", selector: ":focus-visible", query: "", tier: 306, arity: 0, preset: undefined }],
  ["focus_within", { name: "focus_within", kind: "focus_within", category: "pseudo_class", selector: ":focus-within", query: "", tier: 303, arity: 0, preset: undefined }],
  ["active", { name: "active", kind: "active", category: "pseudo_class", selector: ":active", query: "", tier: 307, arity: 0, preset: undefined }],
  ["disabled", { name: "disabled", kind: "disabled", category: "pseudo_class", selector: ":disabled", query: "", tier: 308, arity: 0, preset: undefined }],
  ["checked", { name: "checked", kind: "checked", category: "pseudo_class", selector: ":checked", query: "", tier: 309, arity: 0, preset: undefined }],
  ["before", { name: "before", kind: "before", category: "pseudo_elem", selector: "::before", query: "", tier: 401, arity: 0, preset: undefined }],
  ["after", { name: "after", kind: "after", category: "pseudo_elem", selector: "::after", query: "", tier: 402, arity: 0, preset: undefined }],
  ["placeholder", { name: "placeholder", kind: "placeholder", category: "pseudo_elem", selector: "::placeholder", query: "", tier: 403, arity: 0, preset: undefined }],
  ["dark", { name: "dark", kind: "dark", category: "dark", selector: "", query: "", tier: 505, arity: 0, preset: undefined }],
  ["sm", { name: "sm", kind: "sm", category: "breakpoint", selector: "", query: "(min-width: 40rem)", tier: 510, arity: 0, preset: undefined }],
  ["md", { name: "md", kind: "md", category: "breakpoint", selector: "", query: "(min-width: 48rem)", tier: 520, arity: 0, preset: undefined }],
  ["lg", { name: "lg", kind: "lg", category: "breakpoint", selector: "", query: "(min-width: 64rem)", tier: 530, arity: 0, preset: undefined }],
  ["xl", { name: "xl", kind: "xl", category: "breakpoint", selector: "", query: "(min-width: 80rem)", tier: 540, arity: 0, preset: undefined }],
  ["xl2", { name: "xl2", kind: "xl2", category: "breakpoint", selector: "", query: "(min-width: 96rem)", tier: 550, arity: 0, preset: undefined }],
  ["media", { name: "media", kind: "media", category: "at_rule", selector: "", query: "", tier: 600, arity: 1, preset: undefined }],
  ["container", { name: "container", kind: "container", category: "at_rule", selector: "", query: "", tier: 620, arity: 2, preset: undefined }],
  ["data", { name: "data", kind: "data", category: "attr", selector: "", query: "", tier: 350, arity: 2, preset: undefined }],
  ["aria", { name: "aria", kind: "aria", category: "attr", selector: "", query: "", tier: 350, arity: 2, preset: undefined }],
  ["aria_expanded", { name: "aria_expanded", kind: "aria", category: "attr_preset", selector: "", query: "", tier: 350, arity: 0, preset: ["expanded", "true"] }],
  ["aria_selected", { name: "aria_selected", kind: "aria", category: "attr_preset", selector: "", query: "", tier: 350, arity: 0, preset: ["selected", "true"] }],
  ["aria_disabled", { name: "aria_disabled", kind: "aria", category: "attr_preset", selector: "", query: "", tier: 350, arity: 0, preset: ["disabled", "true"] }],
]);

export const COLORS: ReadonlyMap<string, string> = new Map([
  ["transparent", "transparent"],
  ["current", "currentColor"],
  ["white", "#fff"],
  ["black", "#000"],
  ["slate_50", "oklch(98.4% 0.003 247.858)"],
  ["slate_100", "oklch(96.8% 0.007 247.896)"],
  ["slate_200", "oklch(92.9% 0.013 255.508)"],
  ["slate_300", "oklch(86.9% 0.022 252.894)"],
  ["slate_400", "oklch(70.4% 0.04 256.788)"],
  ["slate_500", "oklch(55.4% 0.046 257.417)"],
  ["slate_600", "oklch(44.6% 0.043 257.281)"],
  ["slate_700", "oklch(37.2% 0.044 257.287)"],
  ["slate_800", "oklch(27.9% 0.041 260.031)"],
  ["slate_900", "oklch(20.8% 0.042 265.755)"],
  ["slate_950", "oklch(12.9% 0.042 264.695)"],
  ["gray_50", "oklch(98.5% 0.002 247.839)"],
  ["gray_100", "oklch(96.7% 0.003 264.542)"],
  ["gray_200", "oklch(92.8% 0.006 264.531)"],
  ["gray_300", "oklch(87.2% 0.01 258.338)"],
  ["gray_400", "oklch(70.7% 0.022 261.325)"],
  ["gray_500", "oklch(55.1% 0.027 264.364)"],
  ["gray_600", "oklch(44.6% 0.03 256.802)"],
  ["gray_700", "oklch(37.3% 0.034 259.733)"],
  ["gray_800", "oklch(27.8% 0.033 256.848)"],
  ["gray_900", "oklch(21% 0.034 264.665)"],
  ["gray_950", "oklch(13% 0.028 261.692)"],
  ["zinc_50", "oklch(98.5% 0 none)"],
  ["zinc_100", "oklch(96.7% 0.001 286.375)"],
  ["zinc_200", "oklch(92% 0.004 286.32)"],
  ["zinc_300", "oklch(87.1% 0.006 286.286)"],
  ["zinc_400", "oklch(70.5% 0.015 286.067)"],
  ["zinc_500", "oklch(55.2% 0.016 285.938)"],
  ["zinc_600", "oklch(44.2% 0.017 285.786)"],
  ["zinc_700", "oklch(37% 0.013 285.805)"],
  ["zinc_800", "oklch(27.4% 0.006 286.033)"],
  ["zinc_900", "oklch(21% 0.006 285.885)"],
  ["zinc_950", "oklch(14.1% 0.005 285.823)"],
  ["blue_50", "oklch(97% 0.014 254.604)"],
  ["blue_100", "oklch(93.2% 0.032 255.585)"],
  ["blue_200", "oklch(88.2% 0.059 254.128)"],
  ["blue_300", "oklch(80.9% 0.105 251.813)"],
  ["blue_400", "oklch(70.7% 0.165 254.624)"],
  ["blue_500", "oklch(62.3% 0.214 259.815)"],
  ["blue_600", "oklch(54.6% 0.245 262.881)"],
  ["blue_700", "oklch(48.8% 0.243 264.376)"],
  ["blue_800", "oklch(42.4% 0.199 265.638)"],
  ["blue_900", "oklch(37.9% 0.146 265.522)"],
  ["blue_950", "oklch(28.2% 0.091 267.935)"],
  ["emerald_50", "oklch(97.9% 0.021 166.113)"],
  ["emerald_100", "oklch(95% 0.052 163.051)"],
  ["emerald_200", "oklch(90.5% 0.093 164.15)"],
  ["emerald_300", "oklch(84.5% 0.143 164.978)"],
  ["emerald_400", "oklch(76.5% 0.177 163.223)"],
  ["emerald_500", "oklch(69.6% 0.17 162.48)"],
  ["emerald_600", "oklch(59.6% 0.145 163.225)"],
  ["emerald_700", "oklch(50.8% 0.118 165.612)"],
  ["emerald_800", "oklch(43.2% 0.095 166.913)"],
  ["emerald_900", "oklch(37.8% 0.077 168.94)"],
  ["emerald_950", "oklch(26.2% 0.051 172.552)"],
  ["amber_50", "oklch(98.7% 0.022 95.277)"],
  ["amber_100", "oklch(96.2% 0.059 95.617)"],
  ["amber_200", "oklch(92.4% 0.12 95.746)"],
  ["amber_300", "oklch(87.9% 0.169 91.605)"],
  ["amber_400", "oklch(82.8% 0.189 84.429)"],
  ["amber_500", "oklch(76.9% 0.188 70.08)"],
  ["amber_600", "oklch(66.6% 0.179 58.318)"],
  ["amber_700", "oklch(55.5% 0.163 48.998)"],
  ["amber_800", "oklch(47.3% 0.137 46.201)"],
  ["amber_900", "oklch(41.4% 0.112 45.904)"],
  ["amber_950", "oklch(27.9% 0.077 45.635)"],
  ["red_50", "oklch(97.1% 0.013 17.38)"],
  ["red_100", "oklch(93.6% 0.032 17.717)"],
  ["red_200", "oklch(88.5% 0.062 18.334)"],
  ["red_300", "oklch(80.8% 0.114 19.571)"],
  ["red_400", "oklch(70.4% 0.191 22.216)"],
  ["red_500", "oklch(63.7% 0.237 25.331)"],
  ["red_600", "oklch(57.7% 0.245 27.325)"],
  ["red_700", "oklch(50.5% 0.213 27.518)"],
  ["red_800", "oklch(44.4% 0.177 26.899)"],
  ["red_900", "oklch(39.6% 0.141 25.723)"],
  ["red_950", "oklch(25.8% 0.092 26.042)"],
]);

export function lookupStatic(name: string): readonly AtomSpec[] | undefined {
  return STATIC_CONSTS.get(name);
}

export function lookupUnset(name: string): readonly string[] | undefined {
  return UNSETS.get(name);
}

export function lookupParamUtil(name: string): ParamUtilSpec | undefined {
  return PARAM_UTILS.get(name);
}

export function lookupDynamicExclusion(name: string): string | undefined {
  const spec = PARAM_UTILS.get(name);
  return spec && !spec.dynamicSupported ? spec.exclusionReason : undefined;
}

export function lookupDynamicRecipe(name: string): DynamicRecipe | undefined {
  const spec = PARAM_UTILS.get(name);
  if (!spec || !spec.dynamicSupported) return undefined;
  return {
    name: spec.name,
    params: spec.params,
    fmt: spec.fmt,
    targets: spec.targets,
  };
}

export function lookupVarSetter(name: string): VarSetterSpec | undefined {
  return VAR_SETTERS.get(name);
}

export function lookupCondition(name: string): ConditionSpec | undefined {
  return CONDITIONS.get(name);
}

export function evalStaticConst(name: string): Decl | undefined {
  const atoms = STATIC_CONSTS.get(name);
  if (!atoms) return undefined;
  if (atoms.length === 1) {
    const a = atoms[0];
    return { $: "atom", slot: a.slot, prop: a.prop, value: a.value };
  }
  return {
    $: "many",
    items: atoms.map((a) => ({ $: "atom", slot: a.slot, prop: a.prop, value: a.value })),
  };
}

export function evalUnset(name: string): Decl | undefined {
  const slots = UNSETS.get(name);
  return slots ? { $: "unset", slots } : undefined;
}

export function evalSConst(name: string): Decl | undefined {
  return evalStaticConst(name) ?? evalUnset(name);
}

export function evalCConst(name: string): string | undefined {
  return COLORS.get(name);
}

export function evalCCall(
  name: string,
  args: readonly CArg[],
): { readonly ok: true; readonly value: string } | { readonly ok: false; readonly error: string } {
  if (name === "hex" && args.length === 1 && args[0].$ === "string") {
    return { ok: true, value: args[0].value };
  }
  if (
    name === "oklch" &&
    args.length === 3 &&
    args[0].$ === "float" &&
    args[1].$ === "float" &&
    args[2].$ === "float"
  ) {
    return { ok: true, value: fmtOklch(args[0].value, args[1].value, args[2].value) };
  }
  if (name === "alpha" && args.length === 2 && args[0].$ === "string" && args[1].$ === "int") {
    return { ok: true, value: fmtColorAlpha(args[0].value, args[1].value) };
  }
  if (name === "var" && args.length === 1 && args[0].$ === "string") {
    return { ok: true, value: `var(${normalizeVarName(args[0].value)})` };
  }
  return { ok: false, error: `Invalid c.${name} call` };
}

function formatStaticParamValue(fmt: FmtKind, args: readonly ParamArg[]): string | undefined {
  switch (fmt) {
    case "space":
      return args.length === 1 && args[0].$ === "int" ? fmtSpace(args[0].value) : undefined;
    case "px":
    case "border_w":
      return args.length === 1 && args[0].$ === "int" ? fmtPx(args[0].value) : undefined;
    case "rem":
      return args.length === 1 && args[0].$ === "float" ? fmtRem(args[0].value) : undefined;
    case "pct":
      return args.length === 1 && args[0].$ === "float" ? fmtPct(args[0].value) : undefined;
    case "frac":
      return args.length === 2 && args[0].$ === "int" && args[1].$ === "int"
        ? fmtFrac(args[0].value, args[1].value)
        : undefined;
    case "raw":
    case "color":
      return args.length === 1 && args[0].$ === "string" ? args[0].value : undefined;
    case "int":
      return args.length === 1 && args[0].$ === "int" ? fmtInt(args[0].value) : undefined;
    case "ms":
      return args.length === 1 && args[0].$ === "int" ? fmtMs(args[0].value) : undefined;
    case "opacity":
      return args.length === 1 && args[0].$ === "int" ? fmtOpacity(args[0].value) : undefined;
    case "grid":
      return args.length === 1 && args[0].$ === "int" ? fmtGrid(args[0].value) : undefined;
    case "span":
      return args.length === 1 && args[0].$ === "int" ? fmtSpan(args[0].value) : undefined;
    case "content":
      return args.length === 1 && args[0].$ === "string" ? fmtContent(args[0].value) : undefined;
    case "len_var":
      return args.length === 1 && args[0].$ === "var_name"
        ? `var(${normalizeVarName(args[0].value)})`
        : undefined;
  }
}

export function evalStaticParam(
  name: string,
  args: readonly ParamArg[],
): { readonly ok: true; readonly value: Decl } | { readonly ok: false; readonly error: string } {
  const paramSpec = PARAM_UTILS.get(name);
  if (paramSpec) {
    const val = formatStaticParamValue(paramSpec.fmt, args);
    if (val === undefined) return { ok: false, error: `Invalid arguments for s.${name}` };
    if (paramSpec.fmt === "border_w") {
      const isZero = args[0].$ === "int" && args[0].value === 0;
      const items: Decl[] = [];
      for (const t of paramSpec.targets) {
        if (t.conditionalNonZero === undefined) {
          items.push({ $: "atom", slot: t.slot, prop: t.prop, value: val });
        } else if (!isZero) {
          items.push({ $: "atom", slot: t.slot, prop: t.prop, value: t.conditionalNonZero });
        }
      }
      return { ok: true, value: { $: "many", items } };
    }
    if (paramSpec.targets.length === 1) {
      const t = paramSpec.targets[0];
      return { ok: true, value: { $: "atom", slot: t.slot, prop: t.prop, value: val } };
    }
    return {
      ok: true,
      value: {
        $: "many",
        items: paramSpec.targets.map((t) => ({ $: "atom", slot: t.slot, prop: t.prop, value: val })),
      },
    };
  }

  const setter = VAR_SETTERS.get(name);
  if (setter) {
    if (args.length === 2 && args[0].$ === "var_name") {
      const vn = normalizeVarName(args[0].value);
      const a1 = args[1];
      if (setter.varKind === "ColorVar" && setter.fmt === "color" && a1.$ === "string") {
        return { ok: true, value: { $: "var", name: vn, value: a1.value } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "px" && a1.$ === "int") {
        return { ok: true, value: { $: "var", name: vn, value: fmtPx(a1.value) } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "rem" && a1.$ === "float") {
        return { ok: true, value: { $: "var", name: vn, value: fmtRem(a1.value) } };
      }
      if (setter.varKind === "LenVar" && setter.fmt === "raw" && a1.$ === "string") {
        return { ok: true, value: { $: "var", name: vn, value: a1.value } };
      }
    }
    return { ok: false, error: `Invalid arguments for s.${name}` };
  }

  return { ok: false, error: `Unknown s.${name} utility` };
}

export function evalCondition(
  name: string,
  args: readonly string[],
  children: readonly Decl[],
): { readonly ok: true; readonly value: Condition; readonly decl: Decl } | { readonly ok: false; readonly error: string } {
  const spec = CONDITIONS.get(name);
  if (!spec) return { ok: false, error: `Unknown condition s.${name}` };

  let cond: Condition;
  if (spec.category === "attr_preset" && spec.preset) {
    if (args.length !== 0) return { ok: false, error: `Invalid arguments for s.${name}` };
    cond =
      spec.kind === "data"
        ? { kind: "data", name: spec.preset[0], value: spec.preset[1] }
        : { kind: "aria", name: spec.preset[0], value: spec.preset[1] };
  } else if (spec.arity === 0) {
    if (args.length !== 0) return { ok: false, error: `Invalid arguments for s.${name}` };
    cond = { kind: spec.kind as SimpleConditionKind };
  } else if (spec.arity === 1) {
    if (args.length !== 1) return { ok: false, error: `Invalid arguments for s.${name}` };
    cond = { kind: "media", query: args[0] };
  } else if (spec.arity === 2) {
    if (args.length !== 2) return { ok: false, error: `Invalid arguments for s.${name}` };
    if (spec.kind === "container") {
      cond = { kind: "container", name: args[0], query: args[1] };
    } else if (spec.kind === "data") {
      cond = { kind: "data", name: args[0], value: args[1] };
    } else if (spec.kind === "aria") {
      cond = { kind: "aria", name: args[0], value: args[1] };
    } else {
      return { ok: false, error: `Unsupported condition: ${name}` };
    }
  } else {
    return { ok: false, error: `Unsupported condition: ${name}` };
  }

  return { ok: true, value: cond, decl: { $: "cond", cond, decls: children } };
}
