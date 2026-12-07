import { RolldownMagicString } from "rolldown";
import { parseSync } from "rolldown/utils";
import { createLusxEngine, renderBundleCss } from "./core.mjs";

export function lusxPlugin(options = {}) {
  const fileName = options.fileName ?? "lusx.css";
  const emitCss = options.emitCss ?? true;
  const { onCss } = options;
  const engine = createLusxEngine({
    parseSync,
    createMagicString: (code) => new RolldownMagicString(code),
    pluginUrl: import.meta.url,
    // Preserve extraction from existing synthetic Gleam .mjs entrypoints.
    legacyGleamVirtual: true,
    options,
  });
  const moduleRules = new Map();
  const revisions = new Map();

  return {
    name: "lusx",
    buildStart: engine.resetScanCaches,
    watchChange: engine.watchChange,

    async transform(code, id) {
      const revision = (revisions.get(id) ?? 0) + 1;
      revisions.set(id, revision);
      const extracted = await engine.transform(this, code, id);
      if (revisions.get(id) === revision) {
        if (extracted?.rules) moduleRules.set(id, extracted.rules);
        else moduleRules.delete(id);
      }
      return extracted?.result ?? null;
    },

    generateBundle(_options, bundle) {
      const css = renderBundleCss(moduleRules, bundle);
      onCss?.(css);
      if (emitCss && css.length > 0) this.emitFile({ type: "asset", fileName, source: css });
    },
  };
}
