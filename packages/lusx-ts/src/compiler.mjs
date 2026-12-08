// Private host compiler entry bundled into `dist/_compiler.js`.
// Exports matching physical instances of `planner`, `catalog`, `gleam`, and `option`
// alongside the generated JS-to-canonical identifier lookup tables.

import * as planner from "../../lusx/build/dev/javascript/lusx/lusx/internal/planner.mjs";
import * as catalog from "../../lusx/build/dev/javascript/lusx/lusx/internal/catalog.mjs";
import * as gleam from "../../lusx/build/dev/javascript/lusx/gleam.mjs";
import * as option from "../../lusx/build/dev/javascript/gleam_stdlib/gleam/option.mjs";

export { planner, catalog, gleam, option };
export {
  JS_S_TO_CANONICAL,
  JS_C_TO_CANONICAL,
  JS_VAR_TO_CANONICAL,
} from "./generated/names.mjs";
