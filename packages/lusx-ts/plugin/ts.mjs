import { dirname, isAbsolute, relative, resolve as resolvePath } from "node:path";
import { fileURLToPath } from "node:url";
import {
  DEFAULT_LANGUAGES,
  STYLE_CALL,
  isFile,
  memo,
  mergeMemberAccesses,
  posix,
  retainReferences,
  stripQuery,
  toPosixRelativeImport,
} from "../../lusx/plugin/engine.mjs";

export const PACKAGE_NAME = "lusx-ts";
const RUNTIME_SUBPATH = `${PACKAGE_NAME}/runtime`;
const VAR_SUBPATH = `${PACKAGE_NAME}/var`;
const S_SUBPATH = `${PACKAGE_NAME}/s`;
const C_SUBPATH = `${PACKAGE_NAME}/c`;

const TS_MODULES = new Map([
  ["dist/index.js", "lusx"], ["src/index.mjs", "lusx"],
  ["dist/s.js", "lusx/s"], ["src/generated/s.mjs", "lusx/s"],
  ["dist/c.js", "lusx/c"], ["src/generated/c.mjs", "lusx/c"],
  ["dist/var.js", "lusx/var"], ["src/var.mjs", "lusx/var"],
]);
const DSL_KINDS = new Set(TS_MODULES.values());
const DSL_SPECIFIERS = new Set([PACKAGE_NAME, S_SUBPATH, C_SUBPATH, VAR_SUBPATH]);
const TS_RUNTIME_EXPORTS = new Set([
  "empty", "merge", "props", "attrs", "resolve", "toClassString",
  "activeSlotCount", "slotClass", "slotVar",
]);
const TS_VAR_EXPORTS = new Set(["colorVar", "lenVar"]);
const TS_CALL_SITES = new Map([
  ["style", STYLE_CALL],
  ["inlineProps", { kind: "CallKind$InlinePropsCall$const", arity: 1, emission: "objectInline", propKind: "props" }],
  ["inlineAttrs", { kind: "CallKind$InlineAttrsCall$const", arity: 1, emission: "objectInline", propKind: "attrs" }],
]);

function resolvePackageExportTarget(entry) {
  if (typeof entry === "string") return entry;
  if (entry && typeof entry === "object") {
    for (const key of ["import", "default", "module"]) {
      const target = resolvePackageExportTarget(entry[key]);
      if (target) return target;
    }
  }
  return null;
}

function inlineNeedsSlotSort(evalSteps, slotOrder) {
  const order = new Map();
  for (const step of evalSteps) {
    for (const target of step.surviving_targets) order.set(target.slot_key, order.size);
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

function formatTypeSpecifier(code, importedNode, localNode) {
  const importedRaw = code.slice(importedNode.start, importedNode.end);
  const localRaw = code.slice(localNode.start, localNode.end);
  return importedRaw === localRaw ? localRaw : `${importedRaw} as ${localRaw}`;
}

function exportName(node) {
  return node?.type === "Identifier" ? node.name : node?.value;
}

function looksLikeTsBarrel(source, names) {
  const path = posix(stripQuery(source));
  if (DSL_SPECIFIERS.has(path) || [...TS_MODULES.keys()].some((entry) => path.endsWith(`/${entry}`))) return true;
  if (path === RUNTIME_SUBPATH || path === VAR_SUBPATH) return false;
  return names.some((name) => TS_RUNTIME_EXPORTS.has(name) || TS_VAR_EXPORTS.has(name));
}

async function rewriteImports(ast, code, ms, resolved, used, usedMemberProps, pruneUnused, resolveSubpath) {
  let changed = false;
  for (const stmt of ast.body) {
    if (stmt.type === "ImportDeclaration") {
      if (stmt.importKind === "type" || stmt.specifiers.length === 0) continue;
      if (stmt.attributes?.length) continue;
      const mod = resolved.get(stmt.source.value);
      if (mod?.mode !== "ts" || !DSL_KINDS.has(mod.kind)) continue;
      const kept = pruneUnused
        ? stmt.specifiers.filter((s) => s.importKind === "type" || used.has(s.local.name))
        : stmt.specifiers;
      if (kept.length === 0) {
        ms.remove(stmt.start, stmt.end);
        changed = true;
        continue;
      }
      const origSource = code.slice(stmt.source.start, stmt.source.end);
      if (mod.kind !== "lusx") {
        if (kept.length === stmt.specifiers.length) continue;
        const typeSpecs = [];
        const leading = [];
        const named = [];
        for (const spec of kept) {
          if (spec.importKind === "type") {
            typeSpecs.push(formatTypeSpecifier(code, spec.imported, spec.local));
          } else {
            const text = code.slice(spec.start, spec.end);
            (spec.type === "ImportSpecifier" ? named : leading).push(text);
          }
        }
        const out = [];
        if (typeSpecs.length) out.push(`import type { ${typeSpecs.join(", ")} } from ${origSource};`);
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
      const typeSpecs = [];
      const runtimeSpecs = [];
      const varSpecs = [];
      const runtimeNs = [];
      const varNs = [];
      const rootLeading = [];
      const rootNamed = [];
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
          const props = usedMemberProps?.get(spec.local.name);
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

      const redirected = runtimeSpecs.length > 0 || varSpecs.length > 0 || runtimeNs.length > 0 || varNs.length > 0;
      const onlyTypesLeft = typeSpecs.length > 0 && rootLeading.length === 0 && rootNamed.length === 0;
      if (!redirected && kept.length === stmt.specifiers.length && !onlyTypesLeft) continue;

      const out = [];
      if (typeSpecs.length) out.push(`import type { ${typeSpecs.join(", ")} } from ${origSource};`);
      if (runtimeNs.length || runtimeSpecs.length) {
        const rtSpec = JSON.stringify(await resolveSubpath(mod, RUNTIME_SUBPATH, "dist/runtime.js", "src/runtime.mjs"));
        for (const ns of runtimeNs) out.push(`import ${ns} from ${rtSpec};`);
        if (runtimeSpecs.length) out.push(`import { ${runtimeSpecs.join(", ")} } from ${rtSpec};`);
      }
      if (varNs.length || varSpecs.length) {
        const varSpec = JSON.stringify(await resolveSubpath(mod, VAR_SUBPATH, "dist/var.js", "src/var.mjs"));
        for (const ns of varNs) out.push(`import ${ns} from ${varSpec};`);
        if (varSpecs.length) out.push(`import { ${varSpecs.join(", ")} } from ${varSpec};`);
      }
      if (rootLeading.length || rootNamed.length) {
        const parts = [...rootLeading, ...(rootNamed.length ? [`{ ${rootNamed.join(", ")} }`] : [])];
        out.push(`import ${parts.join(", ")} from ${origSource};`);
      }
      ms.overwrite(stmt.start, stmt.end, out.join("\n"));
      changed = true;
    } else if (stmt.type === "ExportNamedDeclaration" && stmt.source && stmt.exportKind !== "type" && stmt.specifiers.length > 0) {
      if (stmt.attributes?.length) continue;
      const mod = resolved.get(stmt.source.value);
      if (mod?.mode !== "ts" || mod.kind !== "lusx") continue;
      const origSource = code.slice(stmt.source.start, stmt.source.end);
      const typeSpecs = [];
      const runtimeSpecs = [];
      const varSpecs = [];
      const rootSpecs = [];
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
      const out = [];
      if (typeSpecs.length) out.push(`export type { ${typeSpecs.join(", ")} } from ${origSource};`);
      if (runtimeSpecs.length) {
        const rtSpec = JSON.stringify(await resolveSubpath(mod, RUNTIME_SUBPATH, "dist/runtime.js", "src/runtime.mjs"));
        out.push(`export { ${runtimeSpecs.join(", ")} } from ${rtSpec};`);
      }
      if (varSpecs.length) {
        const varSpec = JSON.stringify(await resolveSubpath(mod, VAR_SUBPATH, "dist/var.js", "src/var.mjs"));
        out.push(`export { ${varSpecs.join(", ")} } from ${varSpec};`);
      }
      if (rootSpecs.length) out.push(`export { ${rootSpecs.join(", ")} } from ${origSource};`);
      ms.overwrite(stmt.start, stmt.end, out.join("\n"));
      changed = true;
    }
  }
  return changed;
}

export function createTsDialect({ pluginUrl = import.meta.url } = {}) {
  const packageNames = new Map();
  let hostCompiler;

  async function loadHostCompiler(compilerConfig) {
    for (const candidateRel of ["./_compiler.js", "../dist/_compiler.js", "../src/compiler.mjs"]) {
      const candidate = new URL(candidateRel, pluginUrl);
      if (!await isFile(fileURLToPath(candidate))) continue;
      const abi = await import(candidate);
      const { planner, catalog, gleam: { Empty, prepend, toList }, option: { Some } } = abi;
      return { ...abi, ...compilerConfig(planner, catalog), Empty, prepend, toList, Some, watched: [] };
    }
    throw new Error(`[lusx] Cannot find the host compiler; build ${PACKAGE_NAME} first.`);
  }

  async function resolveTsSubpath(ctx, moduleId, filePath, host, subpath, distFile, srcFile, classifyModule) {
    const bare = await ctx.resolve(subpath, moduleId).catch(() => null);
    if (bare) {
      if (bare.external) return subpath;
      if (isAbsolute(bare.id) && (await classifyModule(bare.id))?.root === host.root) return subpath;
    }
    const distPath = resolvePath(host.root, distFile);
    const target = await isFile(distPath) ? distPath : resolvePath(host.root, srcFile);
    return toPosixRelativeImport(filePath, target);
  }

  async function collectRewritableImports(ast, resolved, findBinding, pruneAll) {
    const candidates = new Set();
    for (const stmt of ast.body) {
      if (stmt.type === "ImportDeclaration" && stmt.importKind !== "type" && stmt.specifiers.length > 0) {
        const src = stmt.source.value;
        const names = stmt.specifiers
          .filter((s) => s.importKind !== "type" && s.type === "ImportSpecifier")
          .map((s) => exportName(s.imported));
        if (resolved.has(src) || (pruneAll && looksLikeTsBarrel(src, names)) ||
            (!pruneAll && looksLikeTsBarrel(src, names) && !src.endsWith("/s") && src !== S_SUBPATH && src !== C_SUBPATH)) {
          candidates.add(src);
        }
      } else if (stmt.type === "ExportNamedDeclaration" && stmt.source && stmt.exportKind !== "type" && stmt.specifiers.length > 0) {
        const src = stmt.source.value;
        const names = stmt.specifiers
          .filter((s) => s.exportKind !== "type")
          .map((s) => exportName(s.local));
        if (resolved.has(src) || looksLikeTsBarrel(src, names)) candidates.add(src);
      }
    }
    const map = new Map();
    for (const src of candidates) {
      const mod = (await findBinding({ source: src }))?.mod;
      if (mod?.mode === "ts" && DSL_KINDS.has(mod.kind)) map.set(src, mod);
    }
    return map;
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
      const parents = [];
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
          try { return { name: JSON.parse(src).name }; } catch { return {}; }
        });
        if (!pkg) continue;
        const rel = posix(relative(dir, real));
        return pkg.name === PACKAGE_NAME && /^(dist|src)\//.test(rel)
          ? { mode: "ts", root: dir, kind: TS_MODULES.get(rel) ?? "internal" } : null;
      }
      return null;
    },

    async shouldSkipFile(filePath, { classifyModule }) {
      const mod = await classifyModule(filePath);
      return mod?.mode === "ts";
    },

    isOpaqueBarrel(mod) {
      return mod?.mode === "ts" && DSL_KINDS.has(mod.kind);
    },

    async resolveExternal(id, spec, resolvedId, { readFile }) {
      if (resolvedId && isAbsolute(resolvedId)) return resolvedId;
      const raw = stripQuery(spec);
      if (!raw || raw.startsWith(".") || raw.startsWith("/") || raw.startsWith("\0") || raw.includes(":")) return null;
      const parts = raw.split("/");
      const pkgName = raw.startsWith("@") ? (parts.length >= 2 ? `${parts[0]}/${parts[1]}` : null) : parts[0];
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
          let pkg;
          try { pkg = JSON.parse(src); } catch { return null; }
          if (pkg?.name !== PACKAGE_NAME) return null;
          const exportsField = pkg.exports;
          const entry = typeof exportsField === "string"
            ? (subpath === "." ? exportsField : null)
            : exportsField?.[subpath];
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
      return hostCompiler ??= loadHostCompiler(compilerConfig).catch((err) => {
        hostCompiler = undefined;
        throw err;
      });
    },

    canonicalName({ kind }, name, compiler) {
      if (kind === "lusx/s") return compiler.JS_S_TO_CANONICAL[name];
      if (kind === "lusx/c") return compiler.JS_C_TO_CANONICAL[name];
      if (kind === "lusx/var" || kind === "lusx") return compiler.JS_VAR_TO_CANONICAL[name];
      return undefined;
    },

    tokenConstructor(kind, name, init, planner) {
      if (init || (kind !== "lusx/var" && kind !== "lusx")) return null;
      if (name === "color_var") return planner.LusxColorVar;
      if (name === "len_var") return planner.LusxLenVar;
      return null;
    },

    async projectList({ node, project, unsupported, compiler }) {
      if (node.type !== "ArrayExpression") return null;
      const { planner, toList } = compiler;
      const badList = () => unsupported("declaration arrays cannot contain holes or spreads");
      const items = [];
      for (const element of node.elements) {
        if (!element || element.type === "SpreadElement") return badList();
        const item = await project(element);
        if (!item) return null;
        items.push(item);
      }
      return new planner.LitList(toList(items));
    },

    shouldSortInlineSlots(site, evalSteps, slotOrder) {
      return site.emission === "objectInline" && inlineNeedsSlotSort(evalSteps, slotOrder);
    },

    async prepareHosts(ctx, moduleId, filePath, hosts, { classifyModule }) {
      const runtimeByHost = new Map();
      for (const host of hosts) {
        runtimeByHost.set(
          host,
          await resolveTsSubpath(ctx, moduleId, filePath, host, RUNTIME_SUBPATH, "dist/runtime.js", "src/runtime.mjs", classifyModule),
        );
      }
      return runtimeByHost;
    },

    resolveSiteHelpers(site, { dynamic, hasEvalSteps, hostState, helperImport }) {
      const { emission, host } = site;
      const rt = emission === "style" || dynamic || hasEvalSteps
        ? helperImport(hostState.get(host), "$lusx_rt")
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

    async rewriteZeroSiteModule({ ctx, moduleId, filePath, ast, code, ms, references, resolved, findBinding, classifyModule }) {
      const rewritable = await collectRewritableImports(ast, resolved, findBinding, false);
      if (rewritable.size === 0) return false;
      const used = new Set();
      const usedMemberProps = new Map();
      retainReferences(references, 0, code.length, used, usedMemberProps);
      const resolveSubpath = (host, sub, distFile, srcFile) =>
        resolveTsSubpath(ctx, moduleId, filePath, host, sub, distFile, srcFile, classifyModule);
      return rewriteImports(ast, code, ms, rewritable, used, usedMemberProps, false, resolveSubpath);
    },

    async rewriteModuleImports({ ctx, moduleId, filePath, ast, code, ms, references, resolved, findBinding, classifyModule, edits }) {
      const used = new Set();
      const usedMemberProps = new Map();
      let start = 0;
      for (const edit of edits) {
        retainReferences(references, start, edit.start, used, usedMemberProps);
        for (const name of edit.used) used.add(name);
        mergeMemberAccesses(usedMemberProps, edit.usedMemberProps);
        start = edit.end;
      }
      retainReferences(references, start, code.length, used, usedMemberProps);
      const rewritable = await collectRewritableImports(ast, resolved, findBinding, true);
      const resolveSubpath = (host, sub, distFile, srcFile) =>
        resolveTsSubpath(ctx, moduleId, filePath, host, sub, distFile, srcFile, classifyModule);
      await rewriteImports(ast, code, ms, rewritable, used, usedMemberProps, true, resolveSubpath);
    },
  };
}
