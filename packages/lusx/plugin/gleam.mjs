import * as nodeModule from "node:module";
import { basename, dirname, relative, resolve as resolvePath } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { AMBIGUOUS, STYLE_CALL, isFile, memo, posix, stripQuery, unwrap } from "./engine.mjs";

const GLEAM_MODULES = new Map([
  ["lusx.mjs", "lusx"],
  ["lusx/s.mjs", "lusx/s"],
  ["lusx/c.mjs", "lusx/c"],
  ["lusx/var.mjs", "lusx/var"],
]);
const LIST_HELPERS = ["toList", "prepend", "Empty", "List$Empty$const"];
const GLEAM_CALL_SITES = new Map([
  ["style", STYLE_CALL],
  ["inline", { kind: "CallKind$InlineCall$const", arity: 2, emission: "targetInline", submodule: "html" }],
  ["part_inline", { kind: "CallKind$PartInlineCall$const", arity: 2, emission: "targetInline", submodule: "part" }],
]);
const GLEAM_LANGUAGES = new Map([[".js", "js"], [".mjs", "js"]]);

let watchGeneration = 0;
let watchResolverRegistered = false;

function resolvePlannerWatch(specifier, context, nextResolve) {
  const { parentURL } = context;
  if (parentURL?.startsWith("file:") && parentURL.includes("?lusx_watch=") && specifier.startsWith(".")) {
    const parent = new URL(parentURL);
    const root = new URL(parent.pathname.endsWith("/gleam.mjs") ? "./" : "../../", parent);
    const dep = new URL(specifier, parent);
    if (dep.href.startsWith(root.href)) {
      const path = dep.href.slice(root.href.length);
      if (path === "lusx/internal/planner.mjs" || path === "lusx/internal/catalog.mjs" || path === "gleam.mjs") {
        dep.search = parent.search;
        return nextResolve(dep.href, context);
      }
    }
  }
  return nextResolve(specifier, context);
}

function registerPlannerWatchResolver() {
  if (watchResolverRegistered) return;
  // The planner and the emitter must use the same catalog constructors.
  if (nodeModule.registerHooks) {
    nodeModule.registerHooks({ resolve: resolvePlannerWatch });
  } else {
    const source = `${resolvePlannerWatch}\nexport { resolvePlannerWatch as resolve };`;
    nodeModule.register(`data:text/javascript,${encodeURIComponent(source)}`);
  }
  watchResolverRegistered = true;
}

export function createGleamDialect({ legacyVirtualMjs = true } = {}) {
  const gleamRoots = new Map();
  const containingRoots = new Map();
  const gleamCache = new Map();
  const plannerCache = new Map();
  let plannerGeneration = 0;

  function isLusxRoot(root) {
    return memo(gleamRoots, root, async () =>
      await isFile(resolvePath(root, "lusx.mjs")) &&
      await isFile(resolvePath(root, "lusx/s.mjs")) &&
      await isFile(resolvePath(root, "lusx_runtime_ffi.mjs")));
  }

  function containingLusxRoot(dir) {
    return memo(containingRoots, dir, async () => {
      if (await isLusxRoot(dir)) return dir;
      const parent = dirname(dir);
      return parent === dir ? null : containingLusxRoot(parent);
    });
  }

  function verifyGleam(ctx, id, resolveImport, resolveExport) {
    return memo(gleamCache, id, async () => {
      const prelude = await resolveImport(ctx, id, "../prelude.mjs");
      if (!prelude || basename(stripQuery(prelude)) !== "prelude.mjs") return null;
      const watched = new Set();
      const helpers = new Set();
      // Allow only these two explicitly resolved Gleam helper files under node_modules.
      const allowed = new Set([id, prelude]);
      for (const name of LIST_HELPERS) {
        const binding = await resolveExport(ctx, id, name, watched, new Map(), allowed);
        const expected = await resolveExport(ctx, prelude, name, watched, new Map(), allowed);
        if (binding && expected && binding !== AMBIGUOUS && expected !== AMBIGUOUS &&
            binding.id === expected.id && binding.name === expected.name) helpers.add(name);
      }
      return helpers.has("toList") && helpers.has("prepend") && helpers.has("Empty") ? { helpers, watched } : null;
    });
  }

  return {
    mode: "gleam",
    languages: GLEAM_LANGUAGES,
    callSites: GLEAM_CALL_SITES,
    defaultOnUnsupported: "warn",
    arrowGetters: false,
    rejectMutableArrayConsts: false,
    validateDeadEvalSteps: false,
    allowLegacyVirtualMjs: legacyVirtualMjs,

    resetCaches() {
      for (const cache of [gleamRoots, containingRoots, gleamCache, plannerCache]) cache.clear();
    },

    watchChange() {
      plannerGeneration = ++watchGeneration;
    },

    async classifyModule(path) {
      const dir = dirname(path);
      const root = basename(path) === "lusx.mjs" ? dir : dirname(dir);
      const gleamKind = GLEAM_MODULES.get(posix(relative(root, path)));
      if (gleamKind && await isLusxRoot(root)) return { mode: "gleam", root, kind: gleamKind };
      return null;
    },

    async shouldSkipFile(filePath) {
      const root = await containingLusxRoot(dirname(filePath));
      if (!root) return false;
      const rel = posix(relative(root, filePath));
      return !rel.startsWith("fixtures/") && !rel.endsWith("_test.mjs");
    },

    loadCompiler({ root }, compilerConfig) {
      return memo(plannerCache, root, async () => {
        const generation = plannerGeneration;
        const base = pathToFileURL(root + "/");
        const urls = ["lusx/internal/planner.mjs", "lusx/internal/catalog.mjs", "gleam.mjs"].map((path) => new URL(path, base));
        if (generation > 0) {
          registerPlannerWatchResolver();
          for (const url of urls) url.searchParams.set("lusx_watch", generation);
        }
        const [planner, catalog, { Empty, prepend, toList }, { Some }] = await Promise.all([
          ...urls.map((url) => import(url)),
          import(new URL("../gleam_stdlib/gleam/option.mjs", base)),
        ]);
        return { ...compilerConfig(planner, catalog), Empty, prepend, toList, Some, watched: urls.map(fileURLToPath) };
      });
    },

    canonicalName(_mod, name) {
      return name.endsWith("$") ? name.slice(0, -1) : name;
    },

    tokenConstructor(kind, name, init, planner) {
      if (kind !== "lusx/var" && kind !== "lusx") return null;
      if (init) {
        if (kind === "lusx/var" && name === "ColorVar") return planner.LusxColorVar;
        if (kind === "lusx/var" && name === "LenVar") return planner.LusxLenVar;
      } else {
        if (name === "color_var" || (kind === "lusx/var" && name === "ColorVar$ColorVar")) return planner.LusxColorVar;
        if (name === "len_var" || (kind === "lusx/var" && name === "LenVar$LenVar")) return planner.LusxLenVar;
      }
      return null;
    },

    async projectList({ node, call, init, ref, resolved, project, unsupported, compiler, helpers }) {
      if (!resolved?.path || resolved.external || !ref || !LIST_HELPERS.includes(ref.name)) return null;
      if (basename(stripQuery(resolved.path)) !== "gleam.mjs") return null;
      const verified = await verifyGleam(helpers.ctx, resolved.path, helpers.resolveImport, helpers.resolveExport);
      if (!verified || !verified.helpers.has(ref.name)) return null;
      helpers.watch(verified.watched);

      const { planner, toList, prepend } = compiler;
      const badList = () => unsupported("declarations are not a statically known Gleam list");
      const helper = ref.name;
      if (!call && !init && helper === "List$Empty$const") return new planner.LitList(toList([]));
      if (node.type === "NewExpression" && helper === "Empty") {
        return node.arguments.length === 0 ? new planner.LitList(toList([])) : badList();
      }
      const args = node.arguments;
      if (node.type === "CallExpression" && helper === "prepend") {
        if (args.length !== 2 || args[0].type === "SpreadElement") return badList();
        const item = await project(args[0]);
        if (!item) return null;
        const rest = await project(args[1]);
        return rest instanceof planner.LitList ? new planner.LitList(prepend(item, rest.items)) : badList();
      }
      if (node.type !== "CallExpression" || helper !== "toList") return null;
      const array = unwrap(args[0]);
      if (array?.type !== "ArrayExpression" || args.length > 2) return badList();
      const items = [];
      for (const element of array.elements) {
        if (!element || element.type === "SpreadElement") return badList();
        const item = await project(element);
        if (!item) return null;
        items.push(item);
      }
      if (args.length === 1) return new planner.LitList(toList(items));
      const rest = await project(args[1]);
      return rest instanceof planner.LitList ? new planner.LitList(toList(items, rest.items)) : badList();
    },

    async prepareCallSite(ctx, moduleId, site, { resolveImport, unsupported }) {
      if (site.emission !== "targetInline") return null;
      const path = resolvePath(dirname(site.host.root), "lui", "lui", `${site.submodule}.mjs`);
      if (await resolveImport(ctx, moduleId, path) !== path) {
        return unsupported(`cannot resolve sibling lui/${site.submodule}`);
      }
      site.lui = path;
      return null;
    },

    resolveSiteHelpers(site, { dynamic, filePath, helperImport, toPosixRelativeImport }) {
      const { plan, emission, host, compiler } = site;
      const { Empty } = compiler;
      const lui = emission === "targetInline" && (dynamic || !(plan.inline_classes instanceof Empty))
        ? helperImport(toPosixRelativeImport(filePath, site.lui), `$${site.submodule}`) : null;
      const rt = emission === "style" || dynamic
        ? helperImport(toPosixRelativeImport(filePath, resolvePath(host.root, "lusx_runtime_ffi.mjs")), "$lusx_rt")
        : null;
      return { rt, extra: lui };
    },

    emitInlineBody({ targetName, empty, classes, dyns, rt, extra: lui, needs_iife }) {
      if (dyns.length) {
        return `${rt}.__apply_inline(${targetName}, ${classes}, [${dyns.join(", ")}], ${lui}.class$, ${lui}.style)`;
      }
      if (!empty) return `${lui}.class$(${targetName}, ${classes})`;
      return needs_iife ? targetName : `(0, ${targetName})`;
    },
  };
}
