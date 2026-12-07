// Uncompiled runtime fallback for `lusx.style(decls)`.
// Used during `gleam test` (without Rolldown plugin). When the Rolldown plugin
// folds all `lusx.style` / `lusx.inline` / `lusx.part_inline` calls, this file
// and `lusx_engine.mjs` are tree-shaken to 0 bytes.

import { compileDeclList } from "./lusx_engine.mjs";

export function compile_decls(declList) {
  return { s: compileDeclList(declList, null, "media") };
}
