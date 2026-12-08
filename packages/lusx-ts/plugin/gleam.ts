import { basename, dirname, relative, resolve as resolvePath } from "node:path";
import type { ExprNode } from "../src/compiler/ir.ts";
import * as planner from "../src/compiler/planner.ts";
import {
  AMBIGUOUS,
  type CallSiteSpec,
  type LoadedCompiler,
  type LusxDialect,
  STYLE_CALL,
  isFile,
  memo,
  posix,
  stripQuery,
  unwrap,
} from "./engine.ts";

const GLEAM_MODULES = new Map<string, string>([
  ["lusx.mjs", "lusx"],
  ["lusx/s.mjs", "lusx/s"],
  ["lusx/c.mjs", "lusx/c"],
  ["lusx/var.mjs", "lusx/var"],
]);

const LIST_HELPERS = ["toList", "prepend", "Empty", "List$Empty$const"] as const;

const GLEAM_CALL_SITES = new Map<string, CallSiteSpec>([
  ["style", STYLE_CALL],
  ["inline", { kind: "inline", arity: 2, emission: "targetInline", submodule: "html" }],
  ["part_inline", { kind: "part_inline", arity: 2, emission: "targetInline", submodule: "part" }],
]);

const GLEAM_LANGUAGES: ReadonlyMap<string, "js" | "ts" | "tsx"> = new Map([
  [".js", "js"],
  [".mjs", "js"],
]);

export function createGleamDialect({ legacyVirtualMjs = true } = {}): LusxDialect {
  const gleamRoots = new Map<string, Promise<boolean>>();
  const containingRoots = new Map<string, Promise<string | null>>();
  const gleamCache = new Map<
    string,
    Promise<{ readonly helpers: Set<string>; readonly watched: Set<string> } | null>
  >();
  let hostCompiler: LoadedCompiler | undefined;

  function isLusxRoot(root: string): Promise<boolean> {
    return memo(
      gleamRoots,
      root,
      async () =>
        (await isFile(resolvePath(root, "lusx.mjs"))) &&
        (await isFile(resolvePath(root, "lusx/s.mjs"))) &&
        (await isFile(resolvePath(root, "lusx_runtime_ffi.mjs"))),
    );
  }

  function containingLusxRoot(dir: string): Promise<string | null> {
    return memo(containingRoots, dir, async () => {
      if (await isLusxRoot(dir)) return dir;
      const parent = dirname(dir);
      return parent === dir ? null : containingLusxRoot(parent);
    });
  }

  function verifyGleam(
    ctx: Parameters<NonNullable<LusxDialect["projectList"]>>[0]["helpers"]["ctx"],
    id: string,
    resolveImport: Parameters<
      NonNullable<LusxDialect["projectList"]>
    >[0]["helpers"]["resolveImport"],
    resolveExport: Parameters<
      NonNullable<LusxDialect["projectList"]>
    >[0]["helpers"]["resolveExport"],
  ) {
    return memo(gleamCache, id, async () => {
      const prelude = await resolveImport(ctx, id, "../prelude.mjs");
      if (!prelude || basename(stripQuery(prelude)) !== "prelude.mjs") return null;
      const watched = new Set<string>();
      const helpers = new Set<string>();
      // Allow only these two explicitly resolved Gleam helper files under node_modules.
      const allowed = new Set([id, prelude]);
      for (const name of LIST_HELPERS) {
        const binding = await resolveExport(ctx, id, name, watched, new Map(), allowed);
        const expected = await resolveExport(ctx, prelude, name, watched, new Map(), allowed);
        if (
          binding &&
          expected &&
          binding !== AMBIGUOUS &&
          expected !== AMBIGUOUS &&
          binding.id === expected.id &&
          binding.name === expected.name
        ) {
          helpers.add(name);
        }
      }
      return helpers.has("toList") && helpers.has("prepend") && helpers.has("Empty")
        ? { helpers, watched }
        : null;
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
      gleamRoots.clear();
      containingRoots.clear();
      gleamCache.clear();
    },

    async classifyModule(path) {
      const dir = dirname(path);
      const root = basename(path) === "lusx.mjs" ? dir : dirname(dir);
      const gleamKind = GLEAM_MODULES.get(posix(relative(root, path)));
      if (gleamKind && (await isLusxRoot(root))) return { mode: "gleam", root, kind: gleamKind };
      return null;
    },

    async shouldSkipFile(filePath) {
      const root = await containingLusxRoot(dirname(filePath));
      if (!root) return false;
      const rel = posix(relative(root, filePath));
      return !rel.startsWith("fixtures/") && !rel.endsWith("_test.mjs");
    },

    async loadCompiler(_host, compilerConfig) {
      return (hostCompiler ??= { ...compilerConfig(planner), watched: [] });
    },

    canonicalName(_mod, name) {
      return name.endsWith("$") ? name.slice(0, -1) : name;
    },

    tokenConstructor(kind, name, init) {
      if (kind !== "lusx/var" && kind !== "lusx") return null;
      if (init) {
        if (kind === "lusx/var" && name === "ColorVar") return "color_var";
        if (kind === "lusx/var" && name === "LenVar") return "len_var";
      } else {
        if (name === "color_var" || (kind === "lusx/var" && name === "ColorVar$ColorVar")) {
          return "color_var";
        }
        if (name === "len_var" || (kind === "lusx/var" && name === "LenVar$LenVar")) {
          return "len_var";
        }
      }
      return null;
    },

    async projectList({ node, call, init, ref, resolved, project, unsupported, helpers }) {
      if (
        !resolved?.path ||
        resolved.external ||
        !ref ||
        !(LIST_HELPERS as readonly string[]).includes(ref.name)
      ) {
        return null;
      }
      if (basename(stripQuery(resolved.path)) !== "gleam.mjs") return null;
      const verified = await verifyGleam(
        helpers.ctx,
        resolved.path,
        helpers.resolveImport,
        helpers.resolveExport,
      );
      if (!verified || !verified.helpers.has(ref.name)) return null;
      helpers.watch(verified.watched);

      const badList = () => unsupported("declarations are not a statically known Gleam list");
      const helper = ref.name;
      if (!call && !init && helper === "List$Empty$const") return { $: "lit_list", items: [] };
      if (node.type === "NewExpression" && helper === "Empty") {
        return node.arguments.length === 0 ? { $: "lit_list", items: [] } : badList();
      }
      const args = node.arguments;
      if (node.type === "CallExpression" && helper === "prepend") {
        if (args.length !== 2 || args[0].type === "SpreadElement") return badList();
        const item = await project(args[0]);
        if (!item) return null;
        const rest = await project(args[1]);
        return rest?.$ === "lit_list" ? { $: "lit_list", items: [item, ...rest.items] } : badList();
      }
      if (node.type !== "CallExpression" || helper !== "toList") return null;
      const array = unwrap(args[0]);
      if (array?.type !== "ArrayExpression" || args.length > 2) return badList();
      const items: ExprNode[] = [];
      for (const element of array.elements) {
        if (!element || element.type === "SpreadElement") return badList();
        const item = await project(element);
        if (!item) return null;
        items.push(item);
      }
      if (args.length === 1) return { $: "lit_list", items };
      const rest = await project(args[1]);
      return rest?.$ === "lit_list"
        ? { $: "lit_list", items: [...items, ...rest.items] }
        : badList();
    },

    async prepareCallSite(ctx, moduleId, site, { resolveImport, unsupported }) {
      if (site.emission !== "targetInline") return null;
      const path = resolvePath(dirname(site.host.root), "lui", "lui", `${site.submodule}.mjs`);
      if ((await resolveImport(ctx, moduleId, path)) !== path) {
        return unsupported(`cannot resolve sibling lui/${site.submodule}`);
      }
      site.lui = path;
      return null;
    },

    resolveSiteHelpers(site, { dynamic, filePath, helperImport, toPosixRelativeImport }) {
      const { plan, emission, host } = site;
      const lui =
        emission === "targetInline" && (dynamic || (plan?.inlineClasses.length ?? 0) > 0)
          ? helperImport(toPosixRelativeImport(filePath, site.lui!), `$${site.submodule}`)
          : null;
      const rt =
        emission === "style" || dynamic
          ? helperImport(
              toPosixRelativeImport(filePath, resolvePath(host.root, "lusx_runtime_ffi.mjs")),
              "$lusx_rt",
            )
          : null;
      return { rt, extra: lui };
    },

    emitInlineBody({ targetName, empty, classes, dyns, rt, extra: lui, needsIife }) {
      if (dyns.length) {
        return `${rt}.__apply_inline(${targetName}, ${classes}, [${dyns.join(", ")}], ${lui}.class$, ${lui}.style)`;
      }
      if (!empty) return `${lui}.class$(${targetName}, ${classes})`;
      return needsIife ? targetName! : `(0, ${targetName})`;
    },
  };
}
