import { posix } from "node:path";
import MagicString from "magic-string";
import { type Plugin, type ResolvedConfig, type ViteDevServer, parseSync } from "vite";
import type { LusxCssTargets, LusxViteOptions } from "../src/vite.d.ts";
import {
  type ModuleRuleEntry,
  createLusxEngine,
  renderBundleCss,
  renderCss,
  stripQuery,
} from "./engine.ts";
import { processCss, validateLightningCssOption } from "./lightningcss.ts";
import { PACKAGE_NAME, createTsDialect } from "./ts.ts";

interface EnvState {
  readonly engine: ReturnType<typeof createLusxEngine>;
  readonly moduleRules: Map<string, ModuleRuleEntry>;
  readonly depToOwners: Map<string, Set<string>>;
  readonly ownerToDeps: Map<string, Set<string>>;
  readonly revisions: Map<string, number>;
  readonly fileRevisions: Map<string, number>;
  revision: number;
  lastRenderedCss: string;
  lastUpdate: number;
}

function fileKey(id: string): string {
  return stripQuery(id).replace(/\\/g, "/");
}

function updateDependencies(state: EnvState, id: string, deps: Set<string> | null): void {
  const previous = state.ownerToDeps.get(id);
  if (previous) {
    for (const file of previous) {
      if (deps?.has(file)) continue;
      const owners = state.depToOwners.get(file);
      if (owners) {
        owners.delete(id);
        if (owners.size === 0) state.depToOwners.delete(file);
      }
    }
  }
  if (!deps?.size) {
    state.ownerToDeps.delete(id);
    return;
  }
  state.ownerToDeps.set(id, deps);
  for (const file of deps) {
    let owners = state.depToOwners.get(file);
    if (!owners) state.depToOwners.set(file, (owners = new Set()));
    owners.add(id);
  }
}

const RAW_TEXT_TAGS = new Set([
  "script",
  "style",
  "title",
  "textarea",
  "xmp",
  "iframe",
  "noembed",
  "noframes",
  "noscript",
]);
const HTML_TAG_RE = /<(\/?)([A-Za-z][^\s/>]*)/y;
const MAX_STALE_RETRIES = 4;

// Locate the real closing `</head>` tag while skipping comments, declarations,
// quoted attributes, and rawtext/RCDATA elements such as `<script>` and `<style>`.
function findHeadCloseIndex(html: string): number {
  const len = html.length;
  let i = 0;
  while (i < len) {
    const lt = html.indexOf("<", i);
    if (lt === -1) return -1;
    if (html.startsWith("<!--", lt)) {
      if (html.startsWith("<!-->", lt)) {
        i = lt + 5;
        continue;
      }
      if (html.startsWith("<!--->", lt)) {
        i = lt + 6;
        continue;
      }
      const end = html.indexOf("-->", lt + 4);
      if (end === -1) return -1;
      i = end + 3;
      continue;
    }
    if (html.startsWith("<![CDATA[", lt)) {
      const end = html.indexOf("]]>", lt + 9);
      if (end === -1) return -1;
      i = end + 3;
      continue;
    }
    const next = html[lt + 1];
    if (next === "!" || next === "?") {
      const end = html.indexOf(">", lt + 2);
      if (end === -1) return -1;
      i = end + 1;
      continue;
    }
    HTML_TAG_RE.lastIndex = lt;
    const match = HTML_TAG_RE.exec(html);
    if (!match) {
      i = lt + 1;
      continue;
    }
    const isClosing = match[1] === "/";
    const tagName = match[2].toLowerCase();
    if (isClosing) {
      const gt = html.indexOf(">", lt + match[0].length);
      if (gt === -1) return -1;
      if (tagName === "head") return lt;
      i = gt + 1;
      continue;
    }
    let j = lt + match[0].length;
    let quote = "";
    while (j < len) {
      const ch = html[j];
      if (quote) {
        if (ch === quote) quote = "";
      } else if (ch === '"' || ch === "'") {
        quote = ch;
      } else if (ch === ">") {
        break;
      }
      j++;
    }
    if (j >= len) return -1;
    i = j + 1;
    if (RAW_TEXT_TAGS.has(tagName)) {
      const closeRe = new RegExp(`</${tagName}(?=[\\s/>])`, "gi");
      closeRe.lastIndex = i;
      const closeMatch = closeRe.exec(html);
      if (!closeMatch) return -1;
      const closeGt = html.indexOf(">", closeMatch.index + closeMatch[0].length);
      if (closeGt === -1) return -1;
      i = closeGt + 1;
    }
  }
  return -1;
}

function injectHeadLink(html: string, link: string): string {
  const head = findHeadCloseIndex(html);
  if (head !== -1) return `${html.slice(0, head)}${link}\n${html.slice(head)}`;
  const doctype = /^\s*<!doctype\b[^>]*>/i.exec(html);
  if (doctype)
    return `${html.slice(0, doctype[0].length)}\n${link}${html.slice(doctype[0].length)}`;
  return `${link}\n${html}`;
}

const HTML_ESCAPE_MAP: Readonly<Record<string, string>> = {
  "&": "&amp;",
  '"': "&quot;",
  "<": "&lt;",
};

function cssHref(base: string, htmlFile: string, cssFile: string): string {
  let href: string;
  if (base === "./" || base === "") {
    const rel = posix.relative(posix.dirname(htmlFile), cssFile);
    href = rel.startsWith("../") ? rel : `./${rel}`;
  } else {
    href = `${base.replace(/\/+$/, "")}/${cssFile}`;
  }
  return href.replace(/[&"<]/g, (char) => HTML_ESCAPE_MAP[char]);
}

export function lusx(options: LusxViteOptions = {}): Plugin[] {
  const {
    virtualModuleId = "virtual:lusx.css",
    fileName = "lusx.css",
    emitCss = true,
    onCss,
    lightningcss,
  } = options;
  validateLightningCssOption(lightningcss);
  const resolvedVirtualId = "\0" + virtualModuleId;
  const states = new Map<string, EnvState>();
  let config: ResolvedConfig;
  let devServer: ViteDevServer | undefined;
  let hasRootCssTarget = false;
  let hasUserLightningTargets = false;
  let userEnvCssTargets = new Set<string>();

  function stateFor(environment?: { readonly name?: string }): EnvState {
    const name = environment?.name ?? "client";
    let state = states.get(name);
    if (!state) {
      state = {
        engine: createLusxEngine({
          parseSync,
          createMagicString: (code) => new MagicString(code),
          dialect: createTsDialect({ pluginUrl: import.meta.url }),
          options,
        }),
        moduleRules: new Map(),
        depToOwners: new Map(),
        ownerToDeps: new Map(),
        revisions: new Map(),
        fileRevisions: new Map(),
        revision: 0,
        lastRenderedCss: "",
        lastUpdate: 0,
      };
      states.set(name, state);
    }
    return state;
  }

  function refreshCss(state: EnvState, environment?: any): void {
    const css = renderCss(state.moduleRules.values());
    if (css === state.lastRenderedCss) return;
    state.lastRenderedCss = css;
    const graph = environment?.moduleGraph ?? devServer?.moduleGraph;
    const virtual = graph?.getModuleById(resolvedVirtualId);
    if (!virtual) return;
    const timestamp = (state.lastUpdate = Math.max(
      Date.now(),
      state.lastUpdate + 1,
      (virtual.lastHMRTimestamp ?? 0) + 1 || 0,
    ));
    graph.invalidateModule(virtual, new Set(), timestamp, true);
    const hot = environment?.hot ?? devServer?.ws;
    hot?.send({
      type: "update",
      updates: [
        {
          type: `${virtual.type ?? "js"}-update`,
          path: virtual.url,
          acceptedPath: virtual.url,
          timestamp,
        },
      ],
    });
  }

  const pre: Plugin = {
    name: "lusx:pre",
    enforce: "pre",
    config(userConfig) {
      hasRootCssTarget = userConfig.build?.cssTarget !== undefined;
      hasUserLightningTargets = userConfig.css?.lightningcss?.targets !== undefined;
      userEnvCssTargets = new Set();
      if (userConfig.environments) {
        for (const [envName, env] of Object.entries(userConfig.environments)) {
          if (env?.build?.cssTarget !== undefined) userEnvCssTargets.add(envName);
        }
      }
    },
    configEnvironment(name, envConfig) {
      const consumer = envConfig.consumer ?? (name === "client" ? "client" : "server");
      // Extract against the real package in dev and in server builds, where Vite
      // would otherwise resolve the import to an optimizer facade or external ID.
      const optimizeDeps = { exclude: [PACKAGE_NAME] };
      return consumer === "server" && envConfig.resolve?.noExternal !== true
        ? { optimizeDeps, resolve: { noExternal: [PACKAGE_NAME] } }
        : { optimizeDeps };
    },
    configResolved(resolved) {
      config = resolved;
    },
    buildStart() {
      stateFor(this.environment).engine.resetScanCaches();
    },
    watchChange() {
      if (config.command === "build") stateFor(this.environment).engine.watchChange();
    },
    configureServer(server) {
      devServer = server;
      server.watcher.on("unlink", (file) => {
        const path = fileKey(file);
        for (const [name, state] of states) {
          state.engine.resetScanCaches();
          state.fileRevisions.set(path, ++state.revision);
          let changed = false;
          for (const id of state.revisions.keys()) {
            if (fileKey(id) !== path) continue;
            state.revisions.delete(id);
            if (state.moduleRules.delete(id)) changed = true;
            updateDependencies(state, id, null);
          }
          if (changed) refreshCss(state, server.environments?.[name]);
        }
      });
    },
    resolveId(source) {
      return source === virtualModuleId ? resolvedVirtualId : null;
    },
    load(id) {
      if (id !== resolvedVirtualId) return null;
      return config.command === "serve" ? stateFor(this.environment).lastRenderedCss : "";
    },
    async transform(code, id) {
      if (this.environment?.mode === "scan") return null;
      const state = stateFor(this.environment);
      for (let attempt = 0; attempt <= MAX_STALE_RETRIES; attempt++) {
        const revision = ++state.revision;
        state.revisions.set(id, revision);
        const extracted = await state.engine.transform(this as any, code, id);
        if (state.revisions.get(id) !== revision) return extracted?.result ?? null;
        const deps = extracted?.usedDependencies?.size
          ? new Set(Array.from(extracted.usedDependencies, fileKey))
          : null;
        // Close the first-read HMR race: if any dependency changed after this
        // transform began (before reverse deps were published), retry against
        // fresh scan caches rather than committing stale JS/CSS.
        const depChanged =
          deps !== null && [...deps].some((dep) => (state.fileRevisions.get(dep) ?? 0) > revision);
        if (depChanged) {
          if (attempt < MAX_STALE_RETRIES) continue;
          // Exhausted retries under continuous edits: publish reverse deps and
          // invalidate the owner instead of committing stale rules.
          updateDependencies(state, id, deps);
          const graph = (this.environment as any)?.moduleGraph ?? devServer?.moduleGraph;
          const mod = graph?.getModuleById(id);
          if (mod) graph.invalidateModule(mod, new Set(), ++state.lastUpdate, true);
          return extracted?.result ?? null;
        }
        const changed = extracted?.rules
          ? (state.moduleRules.set(id, extracted.rules), true)
          : state.moduleRules.delete(id);
        updateDependencies(state, id, deps);
        if (changed && config.command === "serve") refreshCss(state, this.environment);
        return extracted?.result ?? null;
      }
      return null;
    },
    hotUpdate({ file, modules, server, timestamp }) {
      const environment = this.environment;
      const state = stateFor(environment);
      state.engine.resetScanCaches();
      const path = fileKey(file);
      state.fileRevisions.set(path, ++state.revision);
      const graph = (environment as any)?.moduleGraph ?? server.moduleGraph;
      const affected = new Set(modules);
      const invalidated = new Set();
      for (const mod of modules) {
        if (mod.id && state.revisions.has(mod.id)) state.revisions.set(mod.id, ++state.revision);
      }
      const owners = state.depToOwners.get(path);
      if (!owners?.size) return;
      for (const id of owners) {
        const mod = graph.getModuleById(id);
        if (mod) {
          graph.invalidateModule(mod, invalidated, timestamp, true);
          affected.add(mod);
        }
      }
      const virtual = graph.getModuleById(resolvedVirtualId);
      if (virtual) {
        graph.invalidateModule(virtual, invalidated, timestamp, true);
        affected.add(virtual);
      }
      return [...affected];
    },
  };

  const post: Plugin = {
    name: "lusx:post",
    enforce: "post",
    apply: "build",
    generateBundle: {
      order: "post",
      handler(_outputOptions, bundle) {
        const envName = this.environment?.name ?? "client";
        const envConfig = this.environment?.config ?? config;
        const buildConfig = envConfig.build ?? config.build;
        const viteLightning = envConfig.css?.lightningcss ?? config.css?.lightningcss;
        const cssTransformer = envConfig.css?.transformer ?? config.css?.transformer;
        const hasExplicitCssTarget = hasRootCssTarget || userEnvCssTargets.has(envName);
        const defaultTargets = (
          hasExplicitCssTarget
            ? buildConfig?.cssTarget
            : hasUserLightningTargets ||
                (cssTransformer !== "lightningcss" && viteLightning?.targets !== undefined)
              ? viteLightning?.targets
              : buildConfig?.cssTarget
        ) as LusxCssTargets | undefined;

        const rawCss = renderBundleCss(stateFor(this.environment).moduleRules, bundle);
        const css = processCss(rawCss, {
          fileName,
          lightningcss,
          defaultMinify: Boolean(buildConfig?.cssMinify),
          defaultTargets,
          viteOptions: viteLightning as Record<string, unknown> | undefined,
          warn: (warning) => this.warn(warning),
        });
        onCss?.(css);
        if (
          !emitCss ||
          !css ||
          this.environment?.config?.consumer === "server" ||
          config.build.ssr
        ) {
          return;
        }
        const ref = this.emitFile({ type: "asset", name: fileName, source: css });
        const emittedFileName = this.getFileName(ref);
        for (const asset of Object.values(bundle)) {
          if (asset.type !== "asset" || !asset.fileName.endsWith(".html")) continue;
          const html =
            typeof asset.source === "string"
              ? asset.source
              : new TextDecoder().decode(asset.source);
          const link = `<link rel="stylesheet" crossorigin href="${cssHref(config.base, asset.fileName, emittedFileName)}">`;
          asset.source = injectHeadLink(html, link);
        }
      },
    },
  };
  return [pre, post];
}

export const lusxVite = lusx;
export default lusx;
