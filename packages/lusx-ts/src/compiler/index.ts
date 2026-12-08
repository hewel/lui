// Private host compiler entry bundled into `dist/_compiler.js`.
// Pure TypeScript implementation with zero Gleam runtime overhead.

import * as catalog from "../generated/catalog.ts";
import * as fmt from "./fmt.ts";
import * as fold from "./fold.ts";
import * as hash from "./hash.ts";
import * as planner from "./planner.ts";

export { planner, catalog, fold, hash, fmt };
export { JS_S_TO_CANONICAL, JS_C_TO_CANONICAL, JS_VAR_TO_CANONICAL } from "../generated/names.ts";
