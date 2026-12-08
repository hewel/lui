import type { CustomAtRules, Targets, TransformOptions } from "lightningcss";
import type { Plugin } from "rolldown";
import type { LusxDarkMode } from "./types.d.ts";

export type { LusxDarkMode } from "./types.d.ts";

export type LusxCssTargets = Targets | string | readonly string[] | false;

export interface LusxLightningCssOptions
  extends Omit<
    TransformOptions<CustomAtRules>,
    | "filename"
    | "code"
    | "targets"
    | "sourceMap"
    | "inputSourceMap"
    | "projectRoot"
    | "cssModules"
    | "analyzeDependencies"
  > {
  readonly targets?: LusxCssTargets;
}

export interface LusxRolldownOptions {
  readonly fileName?: string;
  readonly darkMode?: LusxDarkMode;
  readonly emitCss?: boolean;
  readonly onCss?: (css: string) => void;
  readonly onUnsupported?: "warn" | "error";
  readonly lightningcss?: boolean | LusxLightningCssOptions;
}

export declare function lusxPlugin(options?: LusxRolldownOptions): Plugin;
