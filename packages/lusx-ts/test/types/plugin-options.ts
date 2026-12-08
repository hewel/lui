import { lusxPlugin, type LusxLightningCssOptions, type LusxRolldownOptions } from "lusx-ts/rolldown";
import { lusx, type LusxViteOptions } from "lusx-ts/vite";

const sharedLightningCss: LusxLightningCssOptions = {
  minify: true,
  targets: ["chrome111", "safari16.4"],
  errorRecovery: true,
};

export const rolldownDefaults = lusxPlugin();
export const rolldownDisabled = lusxPlugin({ lightningcss: false });
export const rolldownObjectTargets = lusxPlugin({
  lightningcss: { targets: { chrome: 111 << 16, safari: (16 << 16) | (4 << 8) } },
});
export const rolldownStringTarget = lusxPlugin({
  lightningcss: { targets: "safari16.4" },
});
export const rolldownDisableTargets = lusxPlugin({
  lightningcss: { targets: false },
});
export const rolldownFull: LusxRolldownOptions = { lightningcss: sharedLightningCss };

export const viteDefaults = lusx();
export const viteDisabled = lusx({ lightningcss: false });
export const viteConfigured: LusxViteOptions = {
  lightningcss: {
    minify: false,
    targets: ["chrome100", "safari15"],
  },
};
export const vitePlugins = lusx(viteConfigured);

// `cssModules` must not be allowed because renaming atomic classes breaks runtime lookups.
export const badCssModules = lusxPlugin({
  lightningcss: {
    // @ts-expect-error cssModules is intentionally disallowed on LusxLightningCssOptions
    cssModules: true,
  },
});

export const badTargets = lusx({
  lightningcss: {
    // @ts-expect-error numeric literal is not assignable to LusxCssTargets
    targets: 111,
  },
});
