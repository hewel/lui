// Uncompiled fallback FFI bridge for Gleam `packages/lusx`.
// Bundled into `packages/lusx/src/lusx_fold_ffi.mjs` so Gleam tests and
// uncompiled runtime calls reuse the single TypeScript folder & hasher.

import { foldDeclsToSlotsObject } from "./compiler/fold.ts";
import type { Condition, Decl, SimpleConditionKind } from "./compiler/ir.ts";

interface GleamList<T> {
  readonly head?: T;
  readonly tail?: GleamList<T>;
}

type GleamDecl =
  | { readonly slot: string; readonly prop: string; readonly value: string }
  | { readonly items: GleamList<GleamDecl> }
  | { readonly slots: GleamList<string> }
  | {
      readonly kind: string;
      readonly a: string;
      readonly b: string;
      readonly decls: GleamList<GleamDecl>;
    }
  | { readonly name: string; readonly value: string };

function gleamListToArray<T>(list: GleamList<T> | undefined): T[] {
  const out: T[] = [];
  let cur = list;
  while (cur && cur.head !== undefined) {
    out.push(cur.head);
    cur = cur.tail;
  }
  return out;
}

function toCondition(kind: string, a: string, b: string): Condition {
  switch (kind) {
    case "media":
      return { kind: "media", query: a };
    case "container":
      return { kind: "container", name: a, query: b };
    case "data":
      return { kind: "data", name: a, value: b };
    case "aria":
      return { kind: "aria", name: a, value: b };
    default:
      return { kind: kind as SimpleConditionKind };
  }
}

function toDecl(raw: GleamDecl): Decl {
  if ("slot" in raw) {
    return { $: "atom", slot: raw.slot, prop: raw.prop, value: raw.value };
  }
  if ("items" in raw) {
    return { $: "many", items: gleamListToArray(raw.items).map(toDecl) };
  }
  if ("slots" in raw) {
    return { $: "unset", slots: gleamListToArray(raw.slots) };
  }
  if ("kind" in raw) {
    return {
      $: "cond",
      cond: toCondition(raw.kind, raw.a, raw.b),
      decls: gleamListToArray(raw.decls).map(toDecl),
    };
  }
  return { $: "var", name: raw.name, value: raw.value };
}

export function compile_style(decls: GleamList<GleamDecl>): {
  readonly s: Record<string, string | null>;
} {
  return { s: foldDeclsToSlotsObject(gleamListToArray(decls).map(toDecl)) };
}
