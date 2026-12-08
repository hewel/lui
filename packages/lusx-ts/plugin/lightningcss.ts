import {
  type CustomAtRules,
  type Targets,
  type TransformOptions,
  transform as lightningTransform,
} from "lightningcss";
import type { LusxCssTargets, LusxLightningCssOptions } from "../src/rolldown.d.ts";

const decoder = new TextDecoder();

type BrowserKey = keyof Targets;

const BROWSER_MAP: Readonly<Record<string, BrowserKey | false>> = {
  android: "android",
  chrome: "chrome",
  edge: "edge",
  firefox: "firefox",
  ie: "ie",
  ios: "ios_saf",
  ios_saf: "ios_saf",
  opera: "opera",
  safari: "safari",
  samsung: "samsung",
  // Non-browser JS runtimes can appear when inheriting Vite's `build.target`.
  bun: false,
  deno: false,
  hermes: false,
  node: false,
  rhino: false,
};

const NAMED_TARGETS: Readonly<Record<string, readonly string[]>> = {
  "baseline-widely-available": ["chrome111", "edge111", "firefox114", "safari16.4", "ios16.4"],
  modules: ["chrome87", "edge88", "firefox78", "safari14"],
  es6: ["chrome49", "edge13", "safari10", "ios10", "firefox44", "opera36"],
  es2015: ["chrome49", "edge13", "safari10", "ios10", "firefox44", "opera36"],
  es2016: ["chrome50", "edge13", "safari10", "ios10", "firefox43", "opera37"],
  es2017: ["chrome58", "edge15", "safari11", "ios11", "firefox52", "opera45"],
  es2018: ["chrome63", "edge79", "safari12", "ios12", "firefox58", "opera50"],
  es2019: ["chrome73", "edge79", "safari12.1", "ios12.1", "firefox64", "opera60"],
  es2020: ["chrome80", "edge80", "safari14.1", "ios14.5", "firefox80", "opera67"],
  es2021: ["chrome85", "edge85", "safari14.1", "ios14.5", "firefox80", "opera71"],
  es2022: ["chrome94", "edge94", "safari16.4", "ios16.4", "firefox93", "opera80"],
  es2023: ["chrome110", "edge110", "safari16.4", "ios16.4", "firefox146", "opera96"],
  es2024: ["chrome119", "edge119", "safari17.4", "ios17.4", "firefox145", "opera105"],
  es2025: ["chrome136", "edge136", "safari26.0", "ios26.0", "firefox138", "opera121"],
};

const BROWSER_VERSION_RE = /^([a-z_]+)\s*(\d+(?:\.\d+){0,2})$/i;

// Safe stylesheet-level options inherited from Vite's `css.lightningcss` config.
// Intentionally excludes `cssModules` (would rename lusx atomic hashes),
// `analyzeDependencies`, `visitor`, and `customAtRules`.
const VITE_INHERITED_KEYS = [
  "include",
  "exclude",
  "drafts",
  "nonStandard",
  "pseudoClasses",
  "errorRecovery",
] as const;

// Explicit options accepted on `options.lightningcss`.
const USER_PASSTHROUGH_KEYS = [
  "include",
  "exclude",
  "drafts",
  "nonStandard",
  "pseudoClasses",
  "unusedSymbols",
  "errorRecovery",
  "visitor",
  "customAtRules",
] as const;

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function normalizeTargets(input: LusxCssTargets | null | undefined): Targets | undefined {
  if (input === undefined || input === null || input === false) return undefined;
  if (isPlainObject(input)) {
    return Object.keys(input).length > 0 ? input : undefined;
  }
  if (typeof input !== "string" && !Array.isArray(input)) {
    throw new TypeError(`[lusx] Invalid Lightning CSS targets: ${typeof input}`);
  }

  const rawEntries = typeof input === "string" ? [input] : input;
  const expanded: string[] = [];
  for (const raw of rawEntries) {
    if (typeof raw !== "string") {
      throw new TypeError(`[lusx] Invalid Lightning CSS target entry: ${String(raw)}`);
    }
    const trimmed = raw.trim();
    const lower = trimmed.toLowerCase();
    if (lower === "esnext") continue;
    const preset = NAMED_TARGETS[lower];
    if (preset) expanded.push(...preset);
    else expanded.push(trimmed);
  }

  const targets: Targets = {};
  for (const entry of expanded) {
    const match = BROWSER_VERSION_RE.exec(entry);
    if (!match) {
      throw new Error(`[lusx] Unsupported Lightning CSS target "${entry}"`);
    }
    const browser = BROWSER_MAP[match[1].toLowerCase()];
    if (browser === false) continue;
    if (!browser) {
      throw new Error(`[lusx] Unsupported Lightning CSS target "${entry}"`);
    }
    const parts = match[2].split(".").map((part) => Number.parseInt(part, 10));
    const [major, minor = 0, patch = 0] = parts;
    if (major > 65535 || minor > 255 || patch > 255) {
      throw new Error(`[lusx] Unsupported Lightning CSS target "${entry}"`);
    }
    const version = ((major << 16) | (minor << 8) | patch) >>> 0;
    const existing = targets[browser];
    if (existing === undefined || version < existing) {
      targets[browser] = version;
    }
  }
  return Object.keys(targets).length > 0 ? targets : undefined;
}

export function validateLightningCssOption(
  option: boolean | LusxLightningCssOptions | undefined,
): void {
  if (option === undefined || typeof option === "boolean") return;
  if (!isPlainObject(option)) {
    throw new TypeError("[lusx] `lightningcss` option must be a boolean or an options object");
  }
  if (option.targets !== undefined) {
    normalizeTargets(option.targets);
  }
}

export function isRolldownMinifyEnabled(
  outputOptions: { readonly minify?: unknown } | undefined,
): boolean {
  const minify = outputOptions?.minify;
  return Boolean(minify && minify !== "dce-only");
}

export type WarningArg =
  | string
  | {
      readonly message: string;
      readonly loc?: { readonly file: string; readonly line: number; readonly column: number };
    };

export interface ProcessCssOptions {
  readonly fileName?: string;
  readonly lightningcss?: boolean | LusxLightningCssOptions;
  readonly defaultMinify?: boolean;
  readonly defaultTargets?: LusxCssTargets;
  readonly viteOptions?: Record<string, unknown>;
  readonly warn?: (warning: WarningArg) => void;
}

interface LightningErrorLike {
  readonly message?: string;
  readonly fileName?: string;
  readonly loc?: { readonly line: number; readonly column?: number };
}

export function processCss(
  css: string,
  {
    fileName = "lusx.css",
    lightningcss,
    defaultMinify = false,
    defaultTargets,
    viteOptions,
    warn,
  }: ProcessCssOptions = {},
): string {
  validateLightningCssOption(lightningcss);
  if (!css || lightningcss === false) return css;

  const user = isPlainObject(lightningcss) ? lightningcss : {};
  const transformOptions: Record<string, unknown> = {};

  if (isPlainObject(viteOptions)) {
    for (const key of VITE_INHERITED_KEYS) {
      if (viteOptions[key] !== undefined) transformOptions[key] = viteOptions[key];
    }
  }
  for (const key of USER_PASSTHROUGH_KEYS) {
    if (user[key] !== undefined) transformOptions[key] = user[key];
  }

  const rawTargets = (user.targets !== undefined ? user.targets : defaultTargets) as
    | LusxCssTargets
    | undefined;
  const targets = normalizeTargets(rawTargets);
  if (targets !== undefined) transformOptions.targets = targets;

  transformOptions.filename = fileName;
  transformOptions.code = Buffer.from(css);
  transformOptions.minify = Boolean(user.minify ?? defaultMinify);

  let result: ReturnType<typeof lightningTransform>;
  try {
    result = lightningTransform(transformOptions as unknown as TransformOptions<CustomAtRules>);
  } catch (rawErr) {
    const err = rawErr as LightningErrorLike | undefined;
    const locStr = err?.loc
      ? ` (${err.fileName ?? fileName}:${err.loc.line}:${err.loc.column})`
      : "";
    const wrapped = new Error(
      `[lusx] Lightning CSS failed to transform ${fileName}${locStr}: ${err?.message ?? String(rawErr)}`,
      { cause: rawErr },
    ) as Error & { loc?: { file: string; line: number; column: number } };
    if (err?.loc) {
      wrapped.loc = {
        file: err.fileName ?? fileName,
        line: err.loc.line,
        column: Math.max(0, (err.loc.column ?? 1) - 1),
      };
    }
    throw wrapped;
  }

  if (warn && result.warnings?.length) {
    for (const warning of result.warnings) {
      const loc = warning.loc
        ? {
            file: warning.loc.filename ?? fileName,
            line: warning.loc.line,
            column: Math.max(0, (warning.loc.column ?? 1) - 1),
          }
        : undefined;
      warn(
        loc
          ? { message: `[lusx] Lightning CSS: ${warning.message}`, loc }
          : `[lusx] Lightning CSS: ${warning.message}`,
      );
    }
  }

  return decoder.decode(result.code);
}
