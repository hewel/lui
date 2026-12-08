import path from "node:path";
import { defineConfig } from "rolldown";

const pkgRoot = import.meta.dirname;
const tsPkgRoot = path.resolve(pkgRoot, "../lusx-ts");

export default defineConfig([
  // Self-contained Gleam Rolldown plugin bundle built from the single TS compiler/engine.
  {
    input: path.resolve(tsPkgRoot, "plugin/gleam-rolldown.ts"),
    platform: "node",
    treeshake: { moduleSideEffects: false },
    external: ["rolldown", "rolldown/utils", "lightningcss", /^node:/],
    output: {
      file: path.resolve(pkgRoot, "dist/rolldown.mjs"),
      format: "esm",
    },
  },
  // Self-contained browser/Node uncompiled fallback FFI for `gleam test` & dev fallback.
  // Tree-shakes to 0 bytes in compiled production Rolldown bundles.
  {
    input: path.resolve(tsPkgRoot, "src/gleam-uncompiled.ts"),
    platform: "neutral",
    treeshake: { moduleSideEffects: false },
    output: {
      file: path.resolve(pkgRoot, "src/lusx_fold_ffi.mjs"),
      format: "esm",
    },
  },
]);
