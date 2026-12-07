import type {
  Color,
  LusxAttrs,
  LusxProps,
  ResolvedStyle,
  Style,
  StyleInput,
} from "./types.d.ts";

export type {
  Color,
  EmptyStyleInput,
  LusxAttrs,
  LusxCssVars,
  LusxProps,
  ResolvedStyle,
  Style,
  StyleInput,
} from "./types.d.ts";

/** Frozen empty style constant. */
export declare const empty: Style;

/**
 * Merge styles left-to-right (last writer wins per slot), preserving `null`
 * tombstones from `unset*` declarations for downstream merges.
 */
export declare function merge(...styles: StyleInput[]): Style;

/** Resolve merged styles into `{ className, vars }` for custom renderers or CSSOM. */
export declare function resolve(...styles: StyleInput[]): ResolvedStyle;

/** Resolve merged styles into a space-separated atomic class string. */
export declare function toClassString(...styles: StyleInput[]): string;

/** Project merged styles into React/Preact props `{ className?, style? }`. */
export declare function props(...styles: StyleInput[]): LusxProps;

/** Project merged styles into HTML/Vue/Solid/Svelte attributes `{ class?, style? }`. */
export declare function attrs(...styles: StyleInput[]): LusxAttrs;

/** Count active (non-unset) slots after merging `styles`. */
export declare function activeSlotCount(...styles: StyleInput[]): number;

/** Look up the resolved class name for a specific slot key (or `""` if absent/unset). */
export declare function slotClass(styles: StyleInput, slotKey: string): string;

/** Look up the dynamic CSS variable binding `"--x-...=val"` for a slot key (or `""`). */
export declare function slotVar(styles: StyleInput, slotKey: string): string;

/** @internal */
export declare function __c(slots: Record<string, string | null>): Style;

/** @internal */
export declare function __d(
  baseSlots: Record<string, string | null>,
  dynamicEntries: readonly (
    | readonly [string, string, string, string]
    | readonly (readonly [string, string, string, string])[]
  )[],
): Style;

/** @internal */
export declare function __dm(
  specs: readonly (readonly [string, string, string])[],
  formattedValue: string,
): readonly (readonly [string, string, string, string])[];

/** @internal */
export declare function __inlineProps(
  classes: string,
  dynPairs: readonly (readonly [string | readonly string[], string])[],
): LusxProps;

/** @internal */
export declare function __inlineAttrs(
  classes: string,
  dynPairs: readonly (readonly [string | readonly string[], string])[],
): LusxAttrs;

/** @internal */
export declare function __fmt_space(n: number): string;
/** @internal */
export declare function __fmt_px(n: number): string;
/** @internal */
export declare function __fmt_rem(n: number): string;
/** @internal */
export declare function __fmt_pct(n: number): string;
/** @internal */
export declare function __fmt_frac(num: number, den: number): string;
/** @internal */
export declare function __fmt_raw(s: string): string;
/** @internal */
export declare function __fmt_int(n: number): string;
/** @internal */
export declare function __fmt_ms(n: number): string;
/** @internal */
export declare function __fmt_color(color: Color | string): string;
/** @internal */
export declare function __fmt_color_alpha(color: Color | string, pct: number): string;
/** @internal */
export declare function __fmt_oklch(l: number, ch: number, h: number): string;
/** @internal */
export declare function __fmt_opacity(n: number): string;
/** @internal */
export declare function __fmt_grid(n: number): string;
/** @internal */
export declare function __fmt_span(n: number): string;
/** @internal */
export declare function __fmt_content(text: string): string;
