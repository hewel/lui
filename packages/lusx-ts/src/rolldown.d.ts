import type { Plugin } from "rolldown";
import type { LusxDarkMode } from "./types.d.ts";

export type { LusxDarkMode } from "./types.d.ts";

export interface LusxRolldownOptions {
  readonly fileName?: string;
  readonly darkMode?: LusxDarkMode;
  readonly emitCss?: boolean;
  readonly onCss?: (css: string) => void;
  readonly onUnsupported?: "warn" | "error";
}

export declare function lusxPlugin(options?: LusxRolldownOptions): Plugin;
