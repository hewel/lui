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
      codec: path.join(buildRoot, "lui/codec.mjs"),
      command: path.join(buildRoot, "lui/command.mjs"),
      component: path.join(buildRoot, "lui/component.mjs"),
      feature: path.join(buildRoot, "lui/feature.mjs"),
      head: path.join(buildRoot, "lui/head.mjs"),
      html: path.join(buildRoot, "lui/html.mjs"),
      browser_host: path.join(buildRoot, "lui/html/browser_host.mjs"),
      html_subscription: path.join(buildRoot, "lui/html/subscription.mjs"),
      server: path.join(buildRoot, "lui/html/server.mjs"),
      hydrate: path.join(buildRoot, "lui/html/hydrate.mjs"),
      mount: path.join(buildRoot, "lui/mount.mjs"),
      part: path.join(buildRoot, "lui/part.mjs"),
      query: path.join(buildRoot, "lui/query.mjs"),
      renderer: path.join(buildRoot, "lui/renderer.mjs"),
      route: path.join(buildRoot, "lui/route.mjs"),
      router: path.join(buildRoot, "lui/router.mjs"),
      step: path.join(buildRoot, "lui/step.mjs"),
      subscription: path.join(buildRoot, "lui/subscription.mjs"),
      validation: path.join(buildRoot, "lui/validation.mjs"),
      view: path.join(buildRoot, "lui/view.mjs"),
      virtualizer: path.join(buildRoot, "lui/virtualizer.mjs"),
      testing: TESTING_ENTRY_ID,
      play: path.join(buildRoot, "lui/testing/play.mjs"),
      scene: path.join(buildRoot, "lui/testing/scene.mjs"),
      story: path.join(buildRoot, "lui/testing/story.mjs"),
      test_host: path.join(buildRoot, "lui/testing/test_host.mjs"),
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
