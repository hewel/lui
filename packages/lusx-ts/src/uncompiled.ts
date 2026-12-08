// Pure TypeScript uncompiled fallback entry for `lusx-ts`.
// Uses only `fold` + `hash` + `meta` (never pulls in `catalog` or `planner`).

import { foldDeclsToSlotsObject } from "./compiler/fold.ts";
import type { Decl } from "./compiler/ir.ts";
import { attrs, props, type RuntimeAttrs, type RuntimeProps, type StyleValue } from "./runtime.ts";

export function style(decls: Iterable<Decl>): StyleValue {
  return { s: foldDeclsToSlotsObject(decls) };
}

export function inlineProps(decls: Iterable<Decl>): RuntimeProps {
  return props(style(decls));
}

export function inlineAttrs(decls: Iterable<Decl>): RuntimeAttrs {
  return attrs(style(decls));
}
