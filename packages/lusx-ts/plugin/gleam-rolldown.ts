import { type Plugin, RolldownMagicString } from "rolldown";
import { parseSync } from "rolldown/utils";
import type { LusxRolldownOptions } from "../src/rolldown.d.ts";
import { type ModuleRuleEntry, createLusxEngine, renderBundleCss } from "./engine.ts";
import { createGleamDialect } from "./gleam.ts";
import { isRolldownMinifyEnabled, processCss, validateLightningCssOption } from "./lightningcss.ts";

export function lusxPlugin(options: LusxRolldownOptions = {}): Plugin {
  const fileName = options.fileName ?? "lusx.css";
  const emitCss = options.emitCss ?? true;
  const { onCss, lightningcss } = options;
  validateLightningCssOption(lightningcss);
  const engine = createLusxEngine({
    parseSync,
    createMagicString: (code) => new RolldownMagicString(code),
    dialect: createGleamDialect({ legacyVirtualMjs: true }),
    options,
  });
  const moduleRules = new Map<string, ModuleRuleEntry>();
  const revisions = new Map<string, number>();

  return {
    name: "lusx",
    buildStart() {
      engine.resetScanCaches();
    },
    watchChange() {
      engine.watchChange();
    },

    async transform(code, id) {
      const revision = (revisions.get(id) ?? 0) + 1;
      revisions.set(id, revision);
      const extracted = await engine.transform(this as any, code, id);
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
