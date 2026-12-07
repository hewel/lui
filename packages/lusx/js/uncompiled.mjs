// Uncompiled fallback entry for `lusx` (shares one physical Gleam IR/prelude
// chunk with `js/generated/s.mjs` when bundled into `dist/`).

import { toList } from "../build/dev/javascript/lusx/gleam.mjs";
import { fold_to_slot_entries } from "../build/dev/javascript/lusx/lusx/internal/uncompiled.mjs";
import { __from_fold_slots } from "../src/lusx_runtime_ffi.mjs";
import { attrs, props } from "./runtime.mjs";

export function style(decls) {
  return __from_fold_slots(fold_to_slot_entries(toList(Array.from(decls))));
}

export function inlineProps(decls) {
  return props(style(decls));
}

export function inlineAttrs(decls) {
  return attrs(style(decls));
}
