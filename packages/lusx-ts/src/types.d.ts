// Shared branded types and host-compatible prop/attribute types for `lusx`.

declare const styleBrand: unique symbol;
declare const declBrand: unique symbol;
declare const colorBrand: unique symbol;
declare const colorVarBrand: unique symbol;
declare const lenVarBrand: unique symbol;

export interface Style {
  readonly [styleBrand]: true;
}

export type EmptyStyleInput = false | null | undefined;
export type StyleInput = Style | EmptyStyleInput | readonly StyleInput[];

export interface Decl {
  readonly [declBrand]: true;
}

export interface Color {
  readonly [colorBrand]: true;
}

export interface ColorVar {
  readonly [colorVarBrand]: true;
  readonly name: string;
}

export interface LenVar {
  readonly [lenVarBrand]: true;
  readonly name: string;
}

/**
 * Closed object type alias (non-augmentable) so `LusxProps["style"]` is
 * assignable to React `CSSProperties` and Preact JSX `style` under both
 * `exactOptionalPropertyTypes: false` and `exactOptionalPropertyTypes: true`.
 */
export type LusxCssVars = {
  readonly [varName: `--${string}`]: string;
  /** @internal */
  readonly all?: never;
};

/**
 * Closed object type aliases so `LusxProps` and `LusxAttrs` are directly
 * assignable to index-signature attribute maps (e.g. `@effect/ui`
 * `Html.Attributes`, `Record<string, string | undefined>`, React/Preact props).
 */
export type LusxProps = {
  readonly className?: string;
  readonly style?: LusxCssVars;
};

export type LusxAttrs = {
  readonly class?: string;
  readonly style?: string;
};

export interface ResolvedStyle {
  readonly className: string;
  readonly vars: readonly (readonly [name: string, value: string])[];
}

export type LusxDarkMode = "media" | "class" | { readonly selector: string };
