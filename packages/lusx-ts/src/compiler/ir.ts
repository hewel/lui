// Canonical IR types shared across the TypeScript compiler core, uncompiled
// fallback, and bundler plugins.

export type SimpleConditionKind =
  | "link"
  | "visited"
  | "focus_within"
  | "hover"
  | "focus"
  | "focus_visible"
  | "active"
  | "disabled"
  | "checked"
  | "before"
  | "after"
  | "placeholder"
  | "dark"
  | "sm"
  | "md"
  | "lg"
  | "xl"
  | "xl2";

export type Condition =
  | { readonly kind: SimpleConditionKind }
  | { readonly kind: "media"; readonly query: string }
  | { readonly kind: "container"; readonly name: string; readonly query: string }
  | { readonly kind: "data"; readonly name: string; readonly value: string }
  | { readonly kind: "aria"; readonly name: string; readonly value: string };

export type Decl =
  | {
      readonly $: "atom";
      readonly slot: string;
      readonly prop: string;
      readonly value: string;
    }
  | { readonly $: "many"; readonly items: readonly Decl[] }
  | { readonly $: "unset"; readonly slots: readonly string[] }
  | { readonly $: "cond"; readonly cond: Condition; readonly decls: readonly Decl[] }
  | { readonly $: "var"; readonly name: string; readonly value: string };

export type DarkMode =
  | { readonly kind: "media" }
  | { readonly kind: "class" }
  | { readonly kind: "selector"; readonly selector: string };

export interface RuleMeta {
  readonly canonicalKey: string;
  readonly cls: string;
  readonly slotKey: string;
  readonly outerTier: number;
  readonly subTier: number;
  readonly slotOrder: number;
  readonly css: string;
}

export type FmtKind =
  | "space"
  | "px"
  | "rem"
  | "pct"
  | "frac"
  | "raw"
  | "int"
  | "ms"
  | "color"
  | "opacity"
  | "grid"
  | "span"
  | "content"
  | "len_var"
  | "border_w";

export type ParamType = "Int" | "Float" | "String" | "Color" | "LenVar";

export type CallKind = "style" | "inline" | "part_inline" | "inlineProps" | "inlineAttrs";

export type ExprNode =
  | { readonly $: "lit_string"; readonly value: string }
  | { readonly $: "lit_int"; readonly value: number }
  | { readonly $: "lit_float"; readonly value: number }
  | { readonly $: "lit_bool"; readonly value: boolean }
  | { readonly $: "lit_list"; readonly items: readonly ExprNode[] }
  | { readonly $: "c_const"; readonly name: string }
  | { readonly $: "c_call"; readonly name: string; readonly args: readonly ExprNode[] }
  | { readonly $: "s_const"; readonly name: string }
  | { readonly $: "s_call"; readonly name: string; readonly args: readonly ExprNode[] }
  | { readonly $: "color_var"; readonly name: string }
  | { readonly $: "len_var"; readonly name: string }
  | { readonly $: "runtime"; readonly exprId: number; readonly hasIifeHazard: boolean }
  | { readonly $: "unsupported"; readonly start: number; readonly reason: string };

export interface CallSiteInput {
  readonly siteId: number;
  readonly kind: CallKind;
  readonly start: number;
  readonly targetHasIifeHazard: boolean;
  readonly decls: ExprNode;
}

export type DynOperand =
  | { readonly $: "expr"; readonly exprId: number }
  | { readonly $: "string"; readonly value: string }
  | { readonly $: "int"; readonly value: number }
  | { readonly $: "float"; readonly value: number }
  | { readonly $: "color_alpha"; readonly color: DynOperand; readonly alpha: DynOperand }
  | {
      readonly $: "color_oklch";
      readonly l: DynOperand;
      readonly ch: DynOperand;
      readonly h: DynOperand;
    };

export interface DynTarget {
  readonly slotKey: string;
  readonly cls: string;
  readonly varName: string;
  readonly direct: boolean;
}

export interface EvalStep {
  readonly evalExprIds: readonly number[];
  readonly fmt: FmtKind;
  readonly operands: readonly DynOperand[];
  readonly survivingTargets: readonly DynTarget[];
}

export interface SitePlan {
  readonly siteId: number;
  readonly kind: CallKind;
  readonly staticSlots: readonly (readonly [string, string | null])[];
  readonly evalSteps: readonly EvalStep[];
  readonly needsIife: boolean;
  readonly allEvalExprIds: readonly number[];
  readonly inlineClasses: readonly string[];
  readonly slotOrder: readonly string[];
}

export type DiagSeverity = "warn" | "error";

export interface Diagnostic {
  readonly start: number;
  readonly severity: DiagSeverity;
  readonly code: "LUSX_UNSUPPORTED_EXPR" | "LUSX_UNSUPPORTED_DYNAMIC" | "LUSX_IIFE_HAZARD";
  readonly message: string;
}

export interface ModulePlan {
  readonly sites: readonly SitePlan[];
  readonly rules: readonly RuleMeta[];
  readonly diagnostics: readonly Diagnostic[];
}
