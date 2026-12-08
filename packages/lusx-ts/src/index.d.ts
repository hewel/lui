import type {
  ColorVar,
  Decl,
  LenVar,
  LusxAttrs,
  LusxProps,
  ResolvedStyle,
  Style,
  StyleInput,
} from "./types.d.ts";

export type {
  Color,
  ColorVar,
  Decl,
  EmptyStyleInput,
  LenVar,
  LusxAttrs,
  LusxCssVars,
  LusxProps,
  ResolvedStyle,
  Style,
  StyleInput,
} from "./types.d.ts";

/** Frozen empty style constant. */
export declare const empty: Style;

/** Build an atomic `Style` from a list of declarations. */
export declare function style(decls: readonly Decl[]): Style;

/**
 * Merge styles left-to-right (last writer wins per slot), preserving `null`
 * tombstones from `unset*` declarations for downstream merges.
 */
export declare function merge(...styles: StyleInput[]): Style;

/** Project merged styles into React/Preact props `{ className?, style? }`. */
export declare function props(...styles: StyleInput[]): LusxProps;

/** Project merged styles into HTML/Vue/Solid/Svelte attributes `{ class?, style? }`. */
export declare function attrs(...styles: StyleInput[]): LusxAttrs;

/** Inline React/Preact props fast-path equivalent to `props(style(decls))`. */
export declare function inlineProps(decls: readonly Decl[]): LusxProps;

/** Inline HTML/Vue/Solid/Svelte attributes fast-path equivalent to `attrs(style(decls))`. */
export declare function inlineAttrs(decls: readonly Decl[]): LusxAttrs;

/** Resolve merged styles into `{ className, vars }` for custom renderers or CSSOM. */
export declare function resolve(...styles: StyleInput[]): ResolvedStyle;

/** Resolve merged styles into a space-separated atomic class string. */
export declare function toClassString(...styles: StyleInput[]): string;

/** Create a typed color CSS custom property token (auto-prefixed with `--`). */
export declare function colorVar(name: string): ColorVar;

/** Create a typed length CSS custom property token (auto-prefixed with `--`). */
export declare function lenVar(name: string): LenVar;

/** Count active (non-unset) slots after merging `styles`. */
export declare function activeSlotCount(...styles: StyleInput[]): number;

/** Look up the resolved class name for a specific slot key (or `""` if absent/unset). */
export declare function slotClass(styles: StyleInput, slotKey: string): string;

/** Look up the dynamic CSS variable binding `"--x-...=val"` for a slot key (or `""`). */
export declare function slotVar(styles: StyleInput, slotKey: string): string;
