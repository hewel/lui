import { RolldownMagicString } from "rolldown";
import { parseSync } from "rolldown/utils";
import { createLusxEngine, renderBundleCss } from "../../lusx/plugin/engine.mjs";
import { isRolldownMinifyEnabled, processCss, validateLightningCssOption } from "../../lusx/plugin/lightningcss.mjs";
import { createTsDialect } from "./ts.mjs";

export function lusxPlugin(options = {}) {
  const fileName = options.fileName ?? "lusx.css";
  const emitCss = options.emitCss ?? true;
  const { onCss, lightningcss } = options;
  validateLightningCssOption(lightningcss);
  const engine = createLusxEngine({
    parseSync,
    createMagicString: (code) => new RolldownMagicString(code),
    dialect: createTsDialect({ pluginUrl: import.meta.url }),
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

    generateBundle(outputOptions, bundle) {
      const rawCss = renderBundleCss(moduleRules, bundle);
      const css = processCss(rawCss, {
        fileName,
        lightningcss,
        defaultMinify: isRolldownMinifyEnabled(outputOptions),
        warn: (warning) => this.warn(warning),
      });
      onCss?.(css);
      if (emitCss && css.length > 0) this.emitFile({ type: "asset", fileName, source: css });
    },
  };
}
