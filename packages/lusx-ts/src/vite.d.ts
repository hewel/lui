import type { Plugin } from "vite";
import type { LusxDarkMode } from "./types.d.ts";

export type { LusxDarkMode } from "./types.d.ts";

export interface LusxViteOptions {
  readonly virtualModuleId?: string;
  readonly darkMode?: LusxDarkMode;
  readonly fileName?: string;
  readonly emitCss?: boolean;
  readonly onCss?: (css: string) => void;
  readonly onUnsupported?: "warn" | "error";
}

export declare function lusx(options?: LusxViteOptions): Plugin[];
export declare const lusxVite: typeof lusx;
export default lusx;
