import type { CustomAtRules, Targets, TransformOptions } from "lightningcss";
import type { Plugin } from "vite";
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

export interface LusxViteOptions {
  readonly virtualModuleId?: string;
  readonly darkMode?: LusxDarkMode;
  readonly fileName?: string;
  readonly emitCss?: boolean;
  readonly onCss?: (css: string) => void;
  readonly onUnsupported?: "warn" | "error";
  readonly lightningcss?: boolean | LusxLightningCssOptions;
}

export declare function lusx(options?: LusxViteOptions): Plugin[];
export declare const lusxVite: typeof lusx;
export default lusx;
