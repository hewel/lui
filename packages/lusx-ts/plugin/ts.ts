import { dirname, isAbsolute, relative, resolve as resolvePath } from "node:path";
import { fileURLToPath } from "node:url";
import type { EvalStep, ExprNode } from "../src/compiler/ir.ts";
import {
  type AstNode,
  type CallSiteSpec,
  type ClassifiedModule,
  type CompilerConfigFn,
  DEFAULT_LANGUAGES,
  type LoadedCompiler,
  type LusxDialect,
  type MagicStringLike,
  type PluginContextLike,
  STYLE_CALL,
  isFile,
  memo,
  mergeMemberAccesses,
  posix,
  retainReferences,
  stripQuery,
  toPosixRelativeImport,
} from "./engine.ts";

export const PACKAGE_NAME = "lusx-ts";
const RUNTIME_SUBPATH = `${PACKAGE_NAME}/runtime`;
const VAR_SUBPATH = `${PACKAGE_NAME}/var`;
const S_SUBPATH = `${PACKAGE_NAME}/s`;
const C_SUBPATH = `${PACKAGE_NAME}/c`;

const TS_MODULES = new Map<string, string>([
  ["dist/index.js", "lusx"],
  ["src/index.ts", "lusx"],
  ["dist/s.js", "lusx/s"],
  ["src/generated/s.ts", "lusx/s"],
  ["dist/c.js", "lusx/c"],
  ["src/generated/c.ts", "lusx/c"],
  ["dist/var.js", "lusx/var"],
  ["src/var.ts", "lusx/var"],
]);
const DSL_KINDS = new Set(TS_MODULES.values());
const DSL_SPECIFIERS = new Set([PACKAGE_NAME, S_SUBPATH, C_SUBPATH, VAR_SUBPATH]);
const TS_RUNTIME_EXPORTS = new Set([
  "empty",
  "merge",
  "props",
  "attrs",
  "resolve",
  "toClassString",
  "activeSlotCount",
  "slotClass",
  "slotVar",
]);
const TS_VAR_EXPORTS = new Set(["colorVar", "lenVar"]);
const TS_CALL_SITES = new Map<string, CallSiteSpec>([
  ["style", STYLE_CALL],
  ["inlineProps", { kind: "inlineProps", arity: 1, emission: "objectInline", propKind: "props" }],
  ["inlineAttrs", { kind: "inlineAttrs", arity: 1, emission: "objectInline", propKind: "attrs" }],
]);

function resolvePackageExportTarget(entry: unknown): string | null {
  if (typeof entry === "string") return entry;
  if (entry && typeof entry === "object") {
    const obj = entry as Record<string, unknown>;
    for (const key of ["import", "default", "module"]) {
      const target = resolvePackageExportTarget(obj[key]);
      if (target) return target;
    }
  }
  return null;
}

function inlineNeedsSlotSort(
  evalSteps: readonly EvalStep[],
  slotOrder: readonly string[],
): boolean {
  const order = new Map<string, number>();
  for (const step of evalSteps) {
    for (const target of step.survivingTargets) order.set(target.slotKey, order.size);
  }
  let previous = -1;
  for (const slot of slotOrder) {
    const index = order.get(slot);
    if (index === undefined) continue;
    if (index < previous) return true;
    previous = index;
  }
  return false;
}

function formatTypeSpecifier(code: string, importedNode: AstNode, localNode: AstNode): string {
  const importedRaw = code.slice(importedNode.start, importedNode.end);
  const localRaw = code.slice(localNode.start, localNode.end);
  return importedRaw === localRaw ? localRaw : `${importedRaw} as ${localRaw}`;
}

function exportName(node: AstNode | undefined): string {
  return node?.type === "Identifier" ? node.name : node?.value;
}

function looksLikeTsBarrel(source: string, names: readonly string[]): boolean {
  const path = posix(stripQuery(source));
  if (
    DSL_SPECIFIERS.has(path) ||
    [...TS_MODULES.keys()].some((entry) => path.endsWith(`/${entry}`))
  ) {
    return true;
  }
  if (path === RUNTIME_SUBPATH || path === VAR_SUBPATH) return false;
  return names.some((name) => TS_RUNTIME_EXPORTS.has(name) || TS_VAR_EXPORTS.has(name));
}

async function rewriteImports(
  ast: AstNode,
  code: string,
  ms: MagicStringLike,
  resolved: ReadonlyMap<string, ClassifiedModule>,
  used: ReadonlySet<string>,
  usedMemberProps: ReadonlyMap<string, Set<string> | null>,
  pruneUnused: boolean,
  resolveSubpath: (
    mod: ClassifiedModule,
    subpath: string,
    distFile: string,
    srcFile: string,
  ) => Promise<string>,
): Promise<boolean> {
  let changed = false;
  for (const stmt of ast.body) {
    if (stmt.type === "ImportDeclaration") {
      if (stmt.importKind === "type" || stmt.specifiers.length === 0) continue;
      if (stmt.attributes?.length) continue;
      const mod = resolved.get(stmt.source.value);
      if (mod?.mode !== "ts" || !DSL_KINDS.has(mod.kind)) continue;
      const kept: AstNode[] = pruneUnused
        ? stmt.specifiers.filter((s: AstNode) => s.importKind === "type" || used.has(s.local.name))
        : stmt.specifiers;
      if (kept.length === 0) {
        ms.remove(stmt.start, stmt.end);
        changed = true;
        continue;
      }
      const origSource = code.slice(stmt.source.start, stmt.source.end);
      if (mod.kind !== "lusx") {
        if (kept.length === stmt.specifiers.length) continue;
        const typeSpecs: string[] = [];
        const leading: string[] = [];
        const named: string[] = [];
        for (const spec of kept) {
          if (spec.importKind === "type") {
            typeSpecs.push(formatTypeSpecifier(code, spec.imported, spec.local));
          } else {
            const text = code.slice(spec.start, spec.end);
            (spec.type === "ImportSpecifier" ? named : leading).push(text);
          }
        }
        const out: string[] = [];
        if (typeSpecs.length)
          out.push(`import type { ${typeSpecs.join(", ")} } from ${origSource};`);
        if (leading.length || named.length) {
          if (named.length) leading.push(`{ ${named.join(", ")} }`);
          out.push(`import ${leading.join(", ")} from ${origSource};`);
        }
        ms.overwrite(stmt.start, stmt.end, out.join("\n"));
        changed = true;
        continue;
      }

      // Root barrel: redirect proven runtime-only exports to `<pkg>/runtime`
      // and token constructors to `<pkg>/var` so native ESM dev never loads dist/_uncompiled.js.
      const typeSpecs: string[] = [];
      const runtimeSpecs: string[] = [];
      const varSpecs: string[] = [];
      const runtimeNs: string[] = [];
      const varNs: string[] = [];
      const rootLeading: string[] = [];
      const rootNamed: string[] = [];
      for (const spec of kept) {
        if (spec.importKind === "type") {
          typeSpecs.push(formatTypeSpecifier(code, spec.imported, spec.local));
          continue;
        }
        if (spec.type === "ImportSpecifier") {
          const imported = exportName(spec.imported);
          const text = code.slice(spec.start, spec.end);
          if (TS_RUNTIME_EXPORTS.has(imported)) runtimeSpecs.push(text);
          else if (TS_VAR_EXPORTS.has(imported)) varSpecs.push(text);
          else rootNamed.push(text);
          continue;
        }
        if (spec.type === "ImportNamespaceSpecifier") {
          const props = usedMemberProps.get(spec.local.name);
          const text = code.slice(spec.start, spec.end);
          if (props instanceof Set && props.size > 0) {
            if ([...props].every((p) => TS_RUNTIME_EXPORTS.has(p))) {
              runtimeNs.push(text);
              continue;
            }
            if ([...props].every((p) => TS_VAR_EXPORTS.has(p))) {
              varNs.push(text);
              continue;
            }
          }
          rootLeading.push(text);
          continue;
        }
        rootLeading.push(code.slice(spec.start, spec.end));
      }

      const redirected =
        runtimeSpecs.length > 0 || varSpecs.length > 0 || runtimeNs.length > 0 || varNs.length > 0;
      const onlyTypesLeft =
        typeSpecs.length > 0 && rootLeading.length === 0 && rootNamed.length === 0;
      if (!redirected && kept.length === stmt.specifiers.length && !onlyTypesLeft) continue;

      const out: string[] = [];
      if (typeSpecs.length) out.push(`import type { ${typeSpecs.join(", ")} } from ${origSource};`);
      if (runtimeNs.length || runtimeSpecs.length) {
        const rtSpec = JSON.stringify(
          await resolveSubpath(mod, RUNTIME_SUBPATH, "dist/runtime.js", "src/runtime.ts"),
        );
        for (const ns of runtimeNs) out.push(`import ${ns} from ${rtSpec};`);
        if (runtimeSpecs.length) out.push(`import { ${runtimeSpecs.join(", ")} } from ${rtSpec};`);
      }
      if (varNs.length || varSpecs.length) {
        const varSpec = JSON.stringify(
          await resolveSubpath(mod, VAR_SUBPATH, "dist/var.js", "src/var.ts"),
        );
        for (const ns of varNs) out.push(`import ${ns} from ${varSpec};`);
        if (varSpecs.length) out.push(`import { ${varSpecs.join(", ")} } from ${varSpec};`);
      }
      if (rootLeading.length || rootNamed.length) {
        const parts = [
          ...rootLeading,
          ...(rootNamed.length ? [`{ ${rootNamed.join(", ")} }`] : []),
        ];
        out.push(`import ${parts.join(", ")} from ${origSource};`);
      }
      ms.overwrite(stmt.start, stmt.end, out.join("\n"));
      changed = true;
    } else if (
      stmt.type === "ExportNamedDeclaration" &&
      stmt.source &&
      stmt.exportKind !== "type" &&
      stmt.specifiers.length > 0
    ) {
      if (stmt.attributes?.length) continue;
      const mod = resolved.get(stmt.source.value);
      if (mod?.mode !== "ts" || mod.kind !== "lusx") continue;
      const origSource = code.slice(stmt.source.start, stmt.source.end);
      const typeSpecs: string[] = [];
      const runtimeSpecs: string[] = [];
      const varSpecs: string[] = [];
      const rootSpecs: string[] = [];
      for (const spec of stmt.specifiers) {
        if (spec.exportKind === "type") {
          typeSpecs.push(formatTypeSpecifier(code, spec.local, spec.exported));
          continue;
        }
        const imported = exportName(spec.local);
        const text = code.slice(spec.start, spec.end);
        if (TS_RUNTIME_EXPORTS.has(imported)) runtimeSpecs.push(text);
        else if (TS_VAR_EXPORTS.has(imported)) varSpecs.push(text);
        else rootSpecs.push(text);
      }
      if (!runtimeSpecs.length && !varSpecs.length) continue;
      const out: string[] = [];
      if (typeSpecs.length) out.push(`export type { ${typeSpecs.join(", ")} } from ${origSource};`);
      if (runtimeSpecs.length) {
        const rtSpec = JSON.stringify(
          await resolveSubpath(mod, RUNTIME_SUBPATH, "dist/runtime.js", "src/runtime.ts"),
        );
        out.push(`export { ${runtimeSpecs.join(", ")} } from ${rtSpec};`);
      }
      if (varSpecs.length) {
        const varSpec = JSON.stringify(
          await resolveSubpath(mod, VAR_SUBPATH, "dist/var.js", "src/var.ts"),
        );
        out.push(`export { ${varSpecs.join(", ")} } from ${varSpec};`);
      }
      if (rootSpecs.length) out.push(`export { ${rootSpecs.join(", ")} } from ${origSource};`);
      ms.overwrite(stmt.start, stmt.end, out.join("\n"));
      changed = true;
    }
  }
  return changed;
}

async function resolveTsSubpath(
  ctx: PluginContextLike,
  moduleId: string,
  filePath: string,
  host: ClassifiedModule,
  subpath: string,
  distFile: string,
  srcFile: string,
  classifyModule: (id: string) => Promise<ClassifiedModule | null>,
): Promise<string> {
  const bare = await ctx.resolve(subpath, moduleId).catch(() => null);
  if (bare) {
    if (bare.external) return subpath;
    if (isAbsolute(bare.id) && (await classifyModule(bare.id))?.root === host.root) {
      return subpath;
    }
  }
  const distPath = resolvePath(host.root, distFile);
  const target = (await isFile(distPath)) ? distPath : resolvePath(host.root, srcFile);
  return toPosixRelativeImport(filePath, target);
}

async function collectRewritableImports(
  ast: AstNode,
  resolved: ReadonlyMap<string, unknown>,
  findBinding: (binding: {
    readonly source: string;
  }) => Promise<{ readonly mod: ClassifiedModule | null } | null>,
  pruneAll: boolean,
): Promise<Map<string, ClassifiedModule>> {
  const candidates = new Set<string>();
  for (const stmt of ast.body) {
    if (
      stmt.type === "ImportDeclaration" &&
      stmt.importKind !== "type" &&
      stmt.specifiers.length > 0
    ) {
      const src: string = stmt.source.value;
      const names: string[] = stmt.specifiers
        .filter((s: AstNode) => s.importKind !== "type" && s.type === "ImportSpecifier")
        .map((s: AstNode) => exportName(s.imported));
      if (
        resolved.has(src) ||
        (pruneAll && looksLikeTsBarrel(src, names)) ||
        (!pruneAll &&
          looksLikeTsBarrel(src, names) &&
          !src.endsWith("/s") &&
          src !== S_SUBPATH &&
          src !== C_SUBPATH)
      ) {
        candidates.add(src);
      }
    } else if (
      stmt.type === "ExportNamedDeclaration" &&
      stmt.source &&
      stmt.exportKind !== "type" &&
      stmt.specifiers.length > 0
    ) {
      const src: string = stmt.source.value;
      const names: string[] = stmt.specifiers
        .filter((s: AstNode) => s.exportKind !== "type")
        .map((s: AstNode) => exportName(s.local));
      if (resolved.has(src) || looksLikeTsBarrel(src, names)) candidates.add(src);
    }
  }
  const map = new Map<string, ClassifiedModule>();
  for (const src of candidates) {
    const mod = (await findBinding({ source: src }))?.mod;
    if (mod?.mode === "ts" && DSL_KINDS.has(mod.kind)) map.set(src, mod);
  }
  return map;
}

export function createTsDialect({ pluginUrl = import.meta.url } = {}): LusxDialect {
  const packageNames = new Map<string, Promise<{ readonly name?: string } | null>>();
  let hostCompiler: Promise<LoadedCompiler> | undefined;

  async function loadHostCompiler(compilerConfig: CompilerConfigFn): Promise<LoadedCompiler> {
    for (const candidateRel of [
      "./_compiler.js",
      "../dist/_compiler.js",
      "../src/compiler/index.ts",
    ]) {
      const candidate = new URL(candidateRel, pluginUrl);
      if (!(await isFile(fileURLToPath(candidate)))) continue;
      const abi = await import(candidate.href);
      return { ...abi, ...compilerConfig(abi.planner), watched: [] };
    }
    throw new Error(`[lusx] Cannot find the host compiler; build ${PACKAGE_NAME} first.`);
  }

  return {
    mode: "ts",
    languages: DEFAULT_LANGUAGES,
    callSites: TS_CALL_SITES,
    defaultOnUnsupported: "error",
    arrowGetters: true,
    rejectMutableArrayConsts: true,
    validateDeadEvalSteps: true,
    allowLegacyVirtualMjs: false,

    resetCaches() {
      packageNames.clear();
    },

    async classifyModule(path, { readFile, physicalPath }) {
      const real = await physicalPath(path);
      const parents: string[] = [];
      let parent = dirname(real);
      for (let depth = 0; depth < 3; depth++) {
        parents.push(parent);
        const next = dirname(parent);
        if (next === parent) break;
        parent = next;
      }
      if (!parents.some((dir) => /^(dist|src)\//.test(posix(relative(dir, real))))) return null;
      for (const dir of parents) {
        const pkg = await memo(packageNames, dir, async () => {
          const src = await readFile(resolvePath(dir, "package.json"), "utf8").catch(() => null);
          if (src === null) return null;
          try {
            return { name: (JSON.parse(src) as { name?: string }).name };
          } catch {
            return {};
          }
        });
        if (!pkg) continue;
        const rel = posix(relative(dir, real));
        return pkg.name === PACKAGE_NAME && /^(dist|src)\//.test(rel)
          ? { mode: "ts", root: dir, kind: TS_MODULES.get(rel) ?? "internal" }
          : null;
      }
      return null;
    },

    async shouldSkipFile(filePath, { classifyModule }) {
      const mod = await classifyModule(filePath);
      return mod?.mode === "ts";
    },

    isOpaqueBarrel(mod) {
      return mod.mode === "ts" && DSL_KINDS.has(mod.kind);
    },

    async resolveExternal(id, spec, resolvedId, { readFile }) {
      if (resolvedId && isAbsolute(resolvedId)) return resolvedId;
      const raw = stripQuery(spec);
      if (
        !raw ||
        raw.startsWith(".") ||
        raw.startsWith("/") ||
        raw.startsWith("\0") ||
        raw.includes(":")
      ) {
        return null;
      }
      const parts = raw.split("/");
      const pkgName = raw.startsWith("@")
        ? parts.length >= 2
          ? `${parts[0]}/${parts[1]}`
          : null
        : parts[0];
      if (!pkgName) return null;
      const subParts = parts.slice(raw.startsWith("@") ? 2 : 1);
      const subpath = subParts.length ? `./${subParts.join("/")}` : ".";
      const fromPath = stripQuery(id.startsWith("\0") ? id.slice(1) : id);
      if (!isAbsolute(fromPath)) return null;
      let dir = dirname(fromPath);
      while (true) {
        const pkgDir = resolvePath(dir, "node_modules", pkgName);
        const src = await readFile(resolvePath(pkgDir, "package.json"), "utf8").catch(() => null);
        if (src !== null) {
          let pkg: { name?: string; exports?: unknown };
          try {
            pkg = JSON.parse(src);
          } catch {
            return null;
          }
          if (pkg?.name !== PACKAGE_NAME) return null;
          const exportsField = pkg.exports;
          const entry =
            typeof exportsField === "string"
              ? subpath === "."
                ? exportsField
                : null
              : (exportsField as Record<string, unknown> | undefined)?.[subpath];
          const target = resolvePackageExportTarget(entry);
          if (target) {
            const full = resolvePath(pkgDir, target);
            if (await isFile(full)) return full;
          }
          return null;
        }
        const parent = dirname(dir);
        if (parent === dir) break;
        dir = parent;
      }
      return null;
    },

    onUnresolvedExternalCall(ctx, ref, node, options) {
      if (stripQuery(ref.binding.source) !== PACKAGE_NAME) return;
      const policy = options.onUnsupported ?? "error";
      const msg = `[lusx] Cannot extract ${ref.name} from externalized "${PACKAGE_NAME}" import because the ${PACKAGE_NAME} package could not be resolved for analysis.`;
      if (policy === "error") ctx.error(msg, node.start);
      else ctx.warn(msg, node.start);
    },

    loadCompiler(_host, compilerConfig) {
      return (hostCompiler ??= loadHostCompiler(compilerConfig).catch((err) => {
        hostCompiler = undefined;
        throw err;
      }));
    },

    canonicalName({ kind }, name, compiler) {
      if (kind === "lusx/s") return compiler.JS_S_TO_CANONICAL?.[name];
      if (kind === "lusx/c") return compiler.JS_C_TO_CANONICAL?.[name];
      if (kind === "lusx/var" || kind === "lusx") return compiler.JS_VAR_TO_CANONICAL?.[name];
      return undefined;
    },

    tokenConstructor(kind, name, init) {
      if (init || (kind !== "lusx/var" && kind !== "lusx")) return null;
      if (name === "color_var") return "color_var";
      if (name === "len_var") return "len_var";
      return null;
    },

    async projectList({ node, project, unsupported }) {
      if (node.type !== "ArrayExpression") return null;
      const badList = () => unsupported("declaration arrays cannot contain holes or spreads");
      const items: ExprNode[] = [];
      for (const element of node.elements) {
        if (!element || element.type === "SpreadElement") return badList();
        const item = await project(element);
        if (!item) return null;
        items.push(item);
      }
      return { $: "lit_list", items };
    },

    shouldSortInlineSlots(site, evalSteps, slotOrder) {
      return site.emission === "objectInline" && inlineNeedsSlotSort(evalSteps, slotOrder);
    },

    async prepareHosts(ctx, moduleId, filePath, hosts, { classifyModule }) {
      const runtimeByHost = new Map<ClassifiedModule, string>();
      for (const host of hosts) {
        runtimeByHost.set(
          host,
          await resolveTsSubpath(
            ctx,
            moduleId,
            filePath,
            host,
            RUNTIME_SUBPATH,
            "dist/runtime.js",
            "src/runtime.ts",
            classifyModule,
          ),
        );
      }
      return runtimeByHost;
    },

    resolveSiteHelpers(site, { dynamic, hasEvalSteps, hostState, helperImport }) {
      const { emission, host } = site;
      const rt =
        emission === "style" || dynamic || hasEvalSteps
          ? helperImport((hostState as Map<ClassifiedModule, string>).get(host)!, "$lusx_rt")
          : null;
      return { rt, extra: null };
    },

    emitInlineBody({ site, empty, classes, dyns, rt }) {
      const isProps = site.propKind === "props";
      if (dyns.length) {
        return `${rt}.${isProps ? "__inlineProps" : "__inlineAttrs"}(${classes}, [${dyns.join(", ")}])`;
      }
      return empty ? "({})" : `({ ${isProps ? "className" : "class"}: ${classes} })`;
    },

    async rewriteZeroSiteModule({
      ctx,
      moduleId,
      filePath,
      ast,
      code,
      ms,
      references,
      resolved,
      findBinding,
      classifyModule,
    }) {
      const rewritable = await collectRewritableImports(ast, resolved, findBinding, false);
      if (rewritable.size === 0) return false;
      const used = new Set<string>();
      const usedMemberProps = new Map<string, Set<string> | null>();
      retainReferences(references, 0, code.length, used, usedMemberProps);
      const resolveSubpath = (
        host: ClassifiedModule,
        sub: string,
        distFile: string,
        srcFile: string,
      ) => resolveTsSubpath(ctx, moduleId, filePath, host, sub, distFile, srcFile, classifyModule);
      return rewriteImports(
        ast,
        code,
        ms,
        rewritable,
        used,
        usedMemberProps,
        false,
        resolveSubpath,
      );
    },

    async rewriteModuleImports({
      ctx,
      moduleId,
      filePath,
      ast,
      code,
      ms,
      references,
      resolved,
      findBinding,
      classifyModule,
      edits,
    }) {
      const used = new Set<string>();
      const usedMemberProps = new Map<string, Set<string> | null>();
      let start = 0;
      for (const edit of edits) {
        retainReferences(references, start, edit.start, used, usedMemberProps);
        for (const name of edit.used) used.add(name);
        mergeMemberAccesses(usedMemberProps, edit.usedMemberProps);
        start = edit.end;
      }
      retainReferences(references, start, code.length, used, usedMemberProps);
      const rewritable = await collectRewritableImports(ast, resolved, findBinding, true);
      const resolveSubpath = (
        host: ClassifiedModule,
        sub: string,
        distFile: string,
        srcFile: string,
      ) => resolveTsSubpath(ctx, moduleId, filePath, host, sub, distFile, srcFile, classifyModule);
      await rewriteImports(ast, code, ms, rewritable, used, usedMemberProps, true, resolveSubpath);
    },
  };
}
