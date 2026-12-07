import { defineConfig } from "rolldown";
import { lusxPlugin } from "../../packages/lusx/plugin/rolldown.mjs";

export default defineConfig({
  input: "./entry.mjs",
  platform: "browser",
  treeshake: { moduleSideEffects: false },
  plugins: [
    lusxPlugin({
      fileName: "lusx.css",
      darkMode: { selector: '[data-theme="dark"]' },
    }),
  ],
  output: {
    dir: "./dist",
    entryFileNames: "app.js",
    format: "esm",
    minify: true,
  },
});
