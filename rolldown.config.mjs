import path from "node:path";
import { defineConfig } from "rolldown";

const buildRoot = path.resolve(import.meta.dirname, "build/dev/javascript/lui");
const TESTING_ENTRY_ID = "virtual:lui/testing";
const RESOLVED_TESTING_ENTRY_ID = `\0${TESTING_ENTRY_ID}`;

function testingBarrelPlugin() {
  const testingDir = path.join(buildRoot, "lui/testing");
  const barrelCode = [
    `export * as play from ${JSON.stringify(path.join(testingDir, "play.mjs"))};`,
    `export * as scene from ${JSON.stringify(path.join(testingDir, "scene.mjs"))};`,
    `export * as story from ${JSON.stringify(path.join(testingDir, "story.mjs"))};`,
    `export * as test_host from ${JSON.stringify(path.join(testingDir, "test_host.mjs"))};`,
  ].join("\n");

  return {
    name: "lui-testing-entry",
    resolveId(id) {
      if (id === TESTING_ENTRY_ID) {
        return RESOLVED_TESTING_ENTRY_ID;
      }
      return null;
    },
    load(id) {
      if (id === RESOLVED_TESTING_ENTRY_ID) {
        return barrelCode;
      }
      return null;
    },
  };
}

export default defineConfig([
  {
    input: {
      lui: path.join(buildRoot, "lui.mjs"),
      html: path.join(buildRoot, "lui/html.mjs"),
      server: path.join(buildRoot, "lui/html/server.mjs"),
      hydrate: path.join(buildRoot, "lui/html/hydrate.mjs"),
      testing: TESTING_ENTRY_ID,
    },
    platform: "browser",
    treeshake: true,
    plugins: [testingBarrelPlugin()],
    output: {
      dir: "dist",
      cleanDir: true,
      format: "esm",
      entryFileNames: "[name].js",
      chunkFileNames: "chunks/[name]-[hash].js",
    },
  },
  {
    input: path.join(buildRoot, "lui.mjs"),
    platform: "browser",
    treeshake: true,
    output: {
      file: "dist/lui.min.js",
      format: "esm",
      minify: true,
      codeSplitting: false,
    },
  },
]);
