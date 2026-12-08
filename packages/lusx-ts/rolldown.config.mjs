import fs from "node:fs";
import path from "node:path";
import { defineConfig } from "rolldown";

const pkgRoot = import.meta.dirname;
const distDir = path.resolve(pkgRoot, "dist");

const DTS_FILES = [
  { src: "src/types.d.ts", dest: "types.d.ts" },
  { src: "src/index.d.ts", dest: "index.d.ts" },
  { src: "src/var.d.ts", dest: "var.d.ts" },
  { src: "src/runtime.d.ts", dest: "runtime.d.ts" },
  { src: "src/rolldown.d.ts", dest: "rolldown.d.ts" },
  { src: "src/vite.d.ts", dest: "vite.d.ts" },
  { src: "src/generated/s.d.ts", dest: "s.d.ts" },
  { src: "src/generated/c.d.ts", dest: "c.d.ts" },
];

function normalizeDtsImports(source) {
  return source
    .replaceAll('from "../types.d.ts"', 'from "./types.d.ts"')
    .replaceAll("from '../types.d.ts'", "from './types.d.ts'")
    .replaceAll('from "../var.d.ts"', 'from "./var.d.ts"')
    .replaceAll("from '../var.d.ts'", "from './var.d.ts'");
}

function emitTypesPlugin() {
  return {
    name: "lusx-emit-dts",
    generateBundle() {
      for (const { src, dest } of DTS_FILES) {
        const absSrc = path.resolve(pkgRoot, src);
        const raw = fs.readFileSync(absSrc, "utf8");
        this.emitFile({
          type: "asset",
          fileName: dest,
          source: normalizeDtsImports(raw),
        });
      }
    },
  };
}

export default defineConfig([
  // Config 1: Pure-TS browser-safe ESM entries (zero Gleam dependencies).
  {
    input: {
      index: path.resolve(pkgRoot, "src/index.ts"),
      s: path.resolve(pkgRoot, "src/generated/s.ts"),
      c: path.resolve(pkgRoot, "src/generated/c.ts"),
      var: path.resolve(pkgRoot, "src/var.ts"),
      runtime: path.resolve(pkgRoot, "src/runtime.ts"),
      _uncompiled: path.resolve(pkgRoot, "src/uncompiled.ts"),
    },
    platform: "neutral",
    treeshake: { moduleSideEffects: false },
    preserveEntrySignatures: "allow-extension",
    plugins: [emitTypesPlugin()],
    output: {
      dir: distDir,
      cleanDir: true,
      format: "esm",
      entryFileNames: "[name].js",
      chunkFileNames: "chunks/[name]-[hash].js",
    },
  },
  // Config 2: Node/host compiler bundle and bundler plugins (`rolldown`, `vite`).
  // Keep shared plugin chunks at the top of `dist/` (`_plugin-[name]-[hash].js`) so
  // `new URL("./_compiler.js", import.meta.url)` inside shared plugin core resolves
  // directly to `dist/_compiler.js`.
  {
    input: {
      _compiler: path.resolve(pkgRoot, "src/compiler/index.ts"),
      rolldown: path.resolve(pkgRoot, "plugin/rolldown.ts"),
      vite: path.resolve(pkgRoot, "plugin/vite.ts"),
    },
    platform: "node",
    treeshake: { moduleSideEffects: false },
    preserveEntrySignatures: "allow-extension",
    external: [
      "rolldown",
      "rolldown/utils",
      "vite",
      "magic-string",
      "lightningcss",
      /^node:/,
      /(?:^|\/)_compiler\.js$/,
    ],
    output: {
      dir: distDir,
      cleanDir: false,
      format: "esm",
      entryFileNames: "[name].js",
      chunkFileNames: "_plugin-[name]-[hash].js",
    },
  },
]);
