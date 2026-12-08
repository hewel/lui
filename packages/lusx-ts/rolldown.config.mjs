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

function stripBuildPathCommentsPlugin() {
  return {
    name: "lusx-strip-build-path-comments",
    renderChunk(code) {
      if (!code.includes("build/dev/javascript")) return null;
      return code.replace(/^\/\/\s+.*build\/dev\/javascript\/.*\r?\n/gm, "");
    },
  };
}

export default defineConfig([
  // Config 1: Browser-safe ESM entries + shared physical IR/prelude chunk for `s` and `_uncompiled`.
  {
    input: {
      index: path.resolve(pkgRoot, "src/index.mjs"),
      s: path.resolve(pkgRoot, "src/generated/s.mjs"),
      c: path.resolve(pkgRoot, "src/generated/c.mjs"),
      var: path.resolve(pkgRoot, "src/var.mjs"),
      runtime: path.resolve(pkgRoot, "src/runtime.mjs"),
      _uncompiled: path.resolve(pkgRoot, "src/uncompiled.mjs"),
    },
    platform: "neutral",
    treeshake: { moduleSideEffects: false },
    preserveEntrySignatures: "allow-extension",
    plugins: [emitTypesPlugin(), stripBuildPathCommentsPlugin()],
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
      _compiler: path.resolve(pkgRoot, "src/compiler.mjs"),
      rolldown: path.resolve(pkgRoot, "plugin/rolldown.mjs"),
      vite: path.resolve(pkgRoot, "plugin/vite.mjs"),
    },
    platform: "node",
    treeshake: { moduleSideEffects: false },
    preserveEntrySignatures: "allow-extension",
    plugins: [stripBuildPathCommentsPlugin()],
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
