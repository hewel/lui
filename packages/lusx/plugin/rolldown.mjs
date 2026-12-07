// Rolldown compile-time plugin for `lusx`.
//
// Operates on Gleam's compiled ESM `.mjs` files:
//   - Folds static `lusx.style([...])` into hoisted module-level `$rt.__c(...)`
//   - Collapses static `lusx.inline(...)` / `lusx.part_inline(...)` directly to
//     `html.class` / `part.class` (zero runtime merge overhead)
//   - Automatically compiles dynamic expressions inside utilities to StyleX-style
//     `var(--x-*)` atomic CSS rules + scoped inline CSS variables
//   - Emits a single deduplicated, deterministically priority-ordered `.css` asset

import { readFile } from "node:fs/promises";
import { dirname, relative, resolve as resolvePath } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { RolldownMagicString } from "rolldown";
import {
  CONDITION_FNS,
  DYNAMIC_UTILS,
  compileDeclArray,
  computeRuleMeta,
  conditionKey,
  hashVar,
  makeSlotKey,
  renderStylesheet,
} from "../src/lusx_engine.mjs";

const PLUGIN_DIR = dirname(fileURLToPath(import.meta.url));
const FALLBACK_BUILD_LUSX_DIR = resolvePath(PLUGIN_DIR, "../build/dev/javascript/lusx");

// ---------------------------------------------------------------------------
// Module Specifier Classification
// ---------------------------------------------------------------------------

function classifyImportSource(source) {
  const norm = source.replace(/\\/g, "/");
  if (/(?:^|\/)lusx\.mjs$/.test(norm)) return "lusx";
  if (/(?:^|\/)lusx\/s\.mjs$/.test(norm)) return "s";
  if (/(?:^|\/)lusx\/c\.mjs$/.test(norm)) return "c";
  if (/(?:^|\/)lusx\/var\.mjs$/.test(norm)) return "var";
  if (/(?:^|\/)lui\/html\.mjs$/.test(norm)) return "lui_html";
  if (/(?:^|\/)lui\/part\.mjs$/.test(norm)) return "lui_part";
  if (/(?:^|\/)lui\/view\.mjs$/.test(norm)) return "lui_view";
  if (/(?:^|\/)gleam\.mjs$/.test(norm)) return "gleam";
  return null;
}

function normalizeGleamJsExport(name) {
  // Gleam appends `$` to JS reserved words (e.g. `var` -> `var$`, `class` -> `class$`).
  return name.endsWith("$") ? name.slice(0, -1) : name;
}

function toPosixRelativeImport(fromFile, toFile) {
  let rel = relative(dirname(fromFile), toFile).replace(/\\/g, "/");
  if (!rel.startsWith(".")) rel = "./" + rel;
  return rel;
}

// ---------------------------------------------------------------------------
// AST Walking Helpers (ESTree from Rolldown's Oxc `this.parse`)
// ---------------------------------------------------------------------------

function walkAst(node, visitor, parent = null) {
  if (!node || typeof node !== "object") return;
  if (Array.isArray(node)) {
    for (let i = 0; i < node.length; i++) walkAst(node[i], visitor, parent);
    return;
  }
  if (typeof node.type !== "string") return;
  if (visitor(node, parent) === false) return;
  for (const key of Object.keys(node)) {
    if (key === "type" || key === "start" || key === "end") continue;
    const child = node[key];
    if (child && typeof child === "object") {
      walkAst(child, visitor, node);
    }
  }
}

function getMemberPropertyName(node) {
  if (!node || node.type !== "MemberExpression" || node.computed) return null;
  return node.property && node.property.type === "Identifier" ? node.property.name : null;
}

function normalizeVarName(name) {
  return name.startsWith("--") ? name : "--" + name;
}

// ---------------------------------------------------------------------------
// Import & Constant Environment Collection
// ---------------------------------------------------------------------------

function collectImports(ast) {
  const nsImports = new Map(); // localName -> { kind, source }
  const namedImports = new Map(); // localName -> { kind, imported, source }
  const otherNsImports = new Map(); // localName -> source
  const otherNamedImports = new Map(); // localName -> { imported, source }
  const sourcesByKind = new Map(); // kind -> source
  let lastImportEnd = 0;

  // Gleam list helper identifiers
  const listHelpers = {
    toList: new Set(["toList"]),
    prepend: new Set(["listPrepend", "prepend"]),
    emptyConst: new Set(["$List$Empty$const", "List$Empty$const"]),
    emptyClass: new Set(["Empty"]),
  };

  for (const stmt of ast.body) {
    if (stmt.type !== "ImportDeclaration") continue;
    if (stmt.end > lastImportEnd) lastImportEnd = stmt.end;
    const source = stmt.source.value;
    const kind = classifyImportSource(source);

    if (kind && !sourcesByKind.has(kind)) {
      sourcesByKind.set(kind, source);
    }

    for (const spec of stmt.specifiers) {
      if (spec.type === "ImportNamespaceSpecifier") {
        const local = spec.local.name;
        if (kind) nsImports.set(local, { kind, source });
        else otherNsImports.set(local, source);
      } else if (spec.type === "ImportSpecifier") {
        const local = spec.local.name;
        const imported =
          spec.imported.type === "Identifier" ? spec.imported.name : spec.imported.value;
        if (kind === "gleam") {
          if (imported === "toList") listHelpers.toList.add(local);
          else if (imported === "prepend") listHelpers.prepend.add(local);
          else if (imported === "List$Empty$const") listHelpers.emptyConst.add(local);
          else if (imported === "Empty") listHelpers.emptyClass.add(local);
        }
        if (kind) namedImports.set(local, { kind, imported, source });
        else otherNamedImports.set(local, { imported, source });
      }
    }
  }

  return {
    nsImports,
    namedImports,
    otherNsImports,
    otherNamedImports,
    sourcesByKind,
    listHelpers,
    lastImportEnd,
  };
}

function resolveRef(node, env) {
  if (!node) return null;
  if (node.type === "Identifier") {
    const named = env.namedImports.get(node.name);
    if (named) return { kind: named.kind, name: named.imported };
    return null;
  }
  if (node.type === "MemberExpression" && !node.computed && node.object.type === "Identifier") {
    const ns = env.nsImports.get(node.object.name);
    const prop = getMemberPropertyName(node);
    if (ns && prop) return { kind: ns.kind, name: prop };
  }
  return null;
}

function unwrapGleamList(node, listHelpers) {
  if (!node) return null;
  if (node.type === "Identifier" && listHelpers.emptyConst.has(node.name)) {
    return [];
  }
  if (
    node.type === "NewExpression" &&
    node.callee.type === "Identifier" &&
    listHelpers.emptyClass.has(node.callee.name)
  ) {
    return [];
  }
  if (node.type === "CallExpression" && node.callee.type === "Identifier") {
    const name = node.callee.name;
    if (listHelpers.toList.has(name) && node.arguments.length >= 1) {
      const arg0 = node.arguments[0];
      if (arg0.type === "ArrayExpression") {
        // Reject spreads
        if (arg0.elements.some((el) => !el || el.type === "SpreadElement")) return null;
        return arg0.elements;
      }
      return null;
    }
    if (listHelpers.prepend.has(name) && node.arguments.length === 2) {
      const rest = unwrapGleamList(node.arguments[1], listHelpers);
      if (rest === null) return null;
      return [node.arguments[0], ...rest];
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Static Value Evaluator (literals, tokens, colors, pure s.* / c.* calls)
// ---------------------------------------------------------------------------

function extractLiteral(node) {
  if (!node) return undefined;
  if (node.type === "Literal") return node.value;
  if (node.type === "UnaryExpression" && node.operator === "-" && node.argument.type === "Literal") {
    if (typeof node.argument.value === "number") return -node.argument.value;
  }
  if (node.type === "UnaryExpression" && node.operator === "+" && node.argument.type === "Literal") {
    if (typeof node.argument.value === "number") return +node.argument.value;
  }
  if (node.type === "TemplateLiteral" && node.expressions.length === 0 && node.quasis.length === 1) {
    return node.quasis[0].value.cooked;
  }
  return undefined;
}

function createModuleEvaluator({ env, localConsts, remoteConsts, sMod, cMod, varMod }) {
  function lookupUserConst(node) {
    if (node.type === "Identifier") {
      if (localConsts.has(node.name)) return localConsts.get(node.name);
      const otherNamed = env.otherNamedImports.get(node.name);
      if (otherNamed) {
        const modMap = remoteConsts.get(otherNamed.source);
        if (modMap && modMap.has(otherNamed.imported)) {
          return modMap.get(otherNamed.imported);
        }
      }
    } else if (
      node.type === "MemberExpression" &&
      !node.computed &&
      node.object.type === "Identifier"
    ) {
      const otherSource = env.otherNsImports.get(node.object.name);
      const prop = getMemberPropertyName(node);
      if (otherSource && prop) {
        const modMap = remoteConsts.get(otherSource);
        if (modMap && modMap.has(prop)) {
          return modMap.get(prop);
        }
      }
    }
    return undefined;
  }

  function evalStaticValue(node) {
    const lit = extractLiteral(node);
    if (lit !== undefined) return { ok: true, value: lit };

    // Known local or imported token / color const
    const userConst = lookupUserConst(node);
    if (userConst !== undefined) return { ok: true, value: userConst };

    // Reference to `lusx/c` constant (e.g. `c.blue_600`)
    const ref = resolveRef(node, env);
    if (ref && ref.kind === "c" && cMod && ref.name in cMod && typeof cMod[ref.name] !== "function") {
      return { ok: true, value: cMod[ref.name] };
    }

    // `new ColorVar("--...")` / `new LenVar("--...")` (Gleam `pub const` constructor)
    if (node.type === "NewExpression") {
      const ctorRef = resolveRef(node.callee, env);
      if (ctorRef && ctorRef.kind === "var" && node.arguments.length === 1) {
        const a0 = evalStaticValue(node.arguments[0]);
        if (a0.ok && typeof a0.value === "string") {
          if (ctorRef.name === "ColorVar") return { ok: true, value: varMod.color_var(a0.value) };
          if (ctorRef.name === "LenVar") return { ok: true, value: varMod.len_var(a0.value) };
        }
      }
      return { ok: false };
    }

    // Call to `lusx.color_var(...)`, `lusx.len_var(...)`, `lusx/c.*(...)`, or zero-arg token getter
    if (node.type === "CallExpression") {
      // Zero-arg local or imported token/color getter function (e.g. `tokens.surface()`)
      if (node.arguments.length === 0) {
        const getterVal = lookupUserConst(node.callee);
        if (getterVal !== undefined && getterVal && getterVal.__lusx_getter) {
          return { ok: true, value: getterVal.value };
        }
      }

      const calleeRef = resolveRef(node.callee, env);
      if (!calleeRef) return { ok: false };

      if ((calleeRef.kind === "lusx" || calleeRef.kind === "var") && calleeRef.name === "color_var") {
        if (node.arguments.length !== 1) return { ok: false };
        const a0 = evalStaticValue(node.arguments[0]);
        if (!a0.ok || typeof a0.value !== "string") return { ok: false };
        return { ok: true, value: varMod.color_var(a0.value) };
      }

      if ((calleeRef.kind === "lusx" || calleeRef.kind === "var") && calleeRef.name === "len_var") {
        if (node.arguments.length !== 1) return { ok: false };
        const a0 = evalStaticValue(node.arguments[0]);
        if (!a0.ok || typeof a0.value !== "string") return { ok: false };
        return { ok: true, value: varMod.len_var(a0.value) };
      }

      if (calleeRef.kind === "c" && cMod) {
        const fn = cMod[calleeRef.name];
        if (typeof fn !== "function") return { ok: false };
        const evaluatedArgs = [];
        for (const arg of node.arguments) {
          const ev = evalStaticValue(arg);
          if (!ev.ok) return { ok: false };
          evaluatedArgs.push(ev.value);
        }
        return { ok: true, value: fn(...evaluatedArgs) };
      }
    }

    return { ok: false };
  }

  return { evalStaticValue };
}

function scanTopLevelConsts(ast, env, cMod, varMod, remoteConsts) {
  const localConsts = new Map();
  const { evalStaticValue } = createModuleEvaluator({
    env,
    localConsts,
    remoteConsts,
    sMod: null,
    cMod,
    varMod,
  });

  for (const stmt of ast.body) {
    const decl =
      stmt.type === "ExportNamedDeclaration" && stmt.declaration
        ? stmt.declaration
        : stmt;
    if (decl.type === "VariableDeclaration") {
      for (const d of decl.declarations) {
        if (d.id.type !== "Identifier" || !d.init) continue;
        const ev = evalStaticValue(d.init);
        if (ev.ok) {
          localConsts.set(d.id.name, ev.value);
        }
      }
    } else if (
      decl.type === "FunctionDeclaration" &&
      decl.id &&
      decl.params.length === 0 &&
      decl.body &&
      decl.body.body.length === 1 &&
      decl.body.body[0].type === "ReturnStatement" &&
      decl.body.body[0].argument
    ) {
      const ev = evalStaticValue(decl.body.body[0].argument);
      if (ev.ok) {
        localConsts.set(decl.id.name, { __lusx_getter: true, value: ev.value });
      }
    }
  }
  return localConsts;
}

// ---------------------------------------------------------------------------
// Main Rolldown Plugin
// ---------------------------------------------------------------------------

export function lusxPlugin(options = {}) {
  const fileName = options.fileName ?? "lusx.css";
  const darkMode = options.darkMode ?? "media";
  const emitCss = options.emitCss ?? true;
  const onCss = options.onCss ?? null;

  let rulesMap = new Map();
  const loadedModCache = new Map(); // absPath -> Promise<module>
  const remoteConstCache = new Map(); // absPath -> Map<exportName, value>

  async function importCompiledModule(absPath) {
    if (!loadedModCache.has(absPath)) {
      loadedModCache.set(absPath, import(pathToFileURL(absPath).href));
    }
    return loadedModCache.get(absPath);
  }

  async function resolveLusxSubmodules(ctx, id, env) {
    const resolveMod = async (kind, fallbackRel) => {
      const spec = env.sourcesByKind.get(kind);
      if (spec) {
        const res = await ctx.resolve(spec, id);
        if (res && res.id && !res.id.startsWith("\0")) {
          return res.id;
        }
      }
      // Derive from lusx.mjs if present
      const lusxSpec = env.sourcesByKind.get("lusx");
      if (lusxSpec) {
        const lusxRes = await ctx.resolve(lusxSpec, id);
        if (lusxRes && lusxRes.id && !lusxRes.id.startsWith("\0")) {
          return resolvePath(dirname(lusxRes.id), fallbackRel);
        }
      }
      return resolvePath(FALLBACK_BUILD_LUSX_DIR, fallbackRel);
    };

    const [sPath, cPath, varPath, rtPath] = await Promise.all([
      resolveMod("s", "lusx/s.mjs"),
      resolveMod("c", "lusx/c.mjs"),
      resolveMod("var", "lusx/var.mjs"),
      resolveMod("lusx", "lusx_runtime_ffi.mjs").then((p) =>
        p.endsWith("lusx.mjs") ? resolvePath(dirname(p), "lusx_runtime_ffi.mjs") : p,
      ),
    ]);

    const [sMod, cMod, varMod] = await Promise.all([
      importCompiledModule(sPath),
      importCompiledModule(cPath),
      importCompiledModule(varPath),
    ]);

    return { sPath, cPath, varPath, rtPath, sMod, cMod, varMod };
  }

  async function loadRemoteConsts(ctx, id, env, cMod, varMod) {
    const remoteConsts = new Map();
    const sources = new Set([
      ...env.otherNsImports.values(),
      ...Array.from(env.otherNamedImports.values(), (v) => v.source),
    ]);

    for (const source of sources) {
      // Only scan relative ESM modules (user Gleam modules like `./tokens.mjs`)
      if (!source.startsWith(".")) continue;
      const res = await ctx.resolve(source, id);
      if (!res || !res.id || res.id.startsWith("\0")) continue;
      const absPath = res.id;

      if (!remoteConstCache.has(absPath)) {
        try {
          const src = await readFile(absPath, "utf8");
          if (
            !src.includes("color_var") &&
            !src.includes("len_var") &&
            !src.includes("lusx/var") &&
            !src.includes("lusx/c")
          ) {
            remoteConstCache.set(absPath, new Map());
          } else {
            const subAst = ctx.parse(src);
            const subEnv = collectImports(subAst);
            const consts = scanTopLevelConsts(subAst, subEnv, cMod, varMod, new Map());
            remoteConstCache.set(absPath, consts);
          }
        } catch {
          remoteConstCache.set(absPath, new Map());
        }
      }
      remoteConsts.set(source, remoteConstCache.get(absPath));
    }
    return remoteConsts;
  }

  return {
    name: "lusx",

    buildStart() {
      rulesMap = new Map();
      remoteConstCache.clear();
    },

    async transform(code, id) {
      if (!id || id.startsWith("\0") || !/\.(?:m?js)$/.test(id)) return null;
      // Fast bail-out if the module doesn't reference lusx at all
      if (!code.includes("lusx")) return null;
      // Skip lusx's own internal implementation files
      const normId = id.replace(/\\/g, "/");
      if (
        normId.endsWith("/lusx.mjs") ||
        normId.endsWith("/lusx_engine.mjs") ||
        normId.endsWith("/lusx_runtime_ffi.mjs") ||
        normId.endsWith("/lusx_uncompiled_ffi.mjs") ||
        normId.endsWith("/lusx/s.mjs") ||
        normId.endsWith("/lusx/c.mjs") ||
        normId.endsWith("/lusx/var.mjs")
      ) {
        return null;
      }

      const ast = this.parse(code);
      const env = collectImports(ast);

      if (!env.sourcesByKind.has("lusx")) return null;

      const { rtPath, sMod, cMod, varMod } = await resolveLusxSubmodules(this, id, env);
      const remoteConsts = await loadRemoteConsts(this, id, env, cMod, varMod);
      const localConsts = scanTopLevelConsts(ast, env, cMod, varMod, remoteConsts);
      const { evalStaticValue } = createModuleEvaluator({
        env,
        localConsts,
        remoteConsts,
        sMod,
        cMod,
        varMod,
      });

      // Compile a list of declaration AST nodes into ordered slot entries
      function processDeclNodes(declNodes, conds, slotEntries) {
        for (const node of declNodes) {
          // 1) Zero-arg `pub const Decl` reference: `$s.flex`, `$s.unset_pt`, ...
          const directRef = resolveRef(node, env);
          if (directRef && directRef.kind === "s" && directRef.name in sMod) {
            const val = sMod[directRef.name];
            if (typeof val !== "function") {
              const localRules = new Map();
              const compiled = compileDeclArray(
                conds.length === 0 ? [val] : [wrapCondDecl(conds, val, sMod)],
                localRules,
                darkMode,
              );
              for (const [ck, meta] of localRules) rulesMap.set(ck, meta);
              for (const [sk, cls] of Object.entries(compiled)) {
                slotEntries.set(sk, cls === null ? { kind: "unset" } : { kind: "static", cls });
              }
              continue;
            }
          }

          if (node.type !== "CallExpression") return false;
          const calleeRef = resolveRef(node.callee, env);
          if (!calleeRef || calleeRef.kind !== "s") return false;
          const fnName = normalizeGleamJsExport(calleeRef.name);

          // 2) Condition wrapper: `s.hover([...])`, `s.md([...])`, `s.data("state", "open", [...])`
          if (fnName in CONDITION_FNS) {
            const cSpec = CONDITION_FNS[fnName];
            const expectedArgs = cSpec.staticArgs + 1;
            if (node.arguments.length !== expectedArgs) return false;
            let arg1 = "";
            let arg2 = "";
            if (cSpec.preset) {
              arg1 = cSpec.preset[0];
              arg2 = cSpec.preset[1];
            } else {
              if (cSpec.staticArgs >= 1) {
                const ev1 = evalStaticValue(node.arguments[0]);
                if (!ev1.ok || typeof ev1.value !== "string") return false;
                arg1 = ev1.value;
              }
              if (cSpec.staticArgs >= 2) {
                const ev2 = evalStaticValue(node.arguments[1]);
                if (!ev2.ok || typeof ev2.value !== "string") return false;
                arg2 = ev2.value;
              }
            }
            const innerDecls = unwrapGleamList(node.arguments[cSpec.staticArgs], env.listHelpers);
            if (innerDecls === null) return false;
            const nextConds = conds.concat([{ kind: cSpec.kind, arg: arg1, arg2 }]);
            if (!processDeclNodes(innerDecls, nextConds, slotEntries)) return false;
            continue;
          }

          // 3) Try pure static evaluation using compiled `sMod[calleeRef.name]`
          const fn = sMod[calleeRef.name];
          if (typeof fn !== "function") return false;
          const staticArgs = [];
          let allStatic = true;
          for (const arg of node.arguments) {
            const ev = evalStaticValue(arg);
            if (!ev.ok) {
              allStatic = false;
              break;
            }
            staticArgs.push(ev.value);
          }

          if (allStatic) {
            const declObj = fn(...staticArgs);
            const localRules = new Map();
            const compiled = compileDeclArray(
              conds.length === 0 ? [declObj] : [wrapCondDecl(conds, declObj, sMod)],
              localRules,
              darkMode,
            );
            for (const [ck, meta] of localRules) rulesMap.set(ck, meta);
            for (const [sk, cls] of Object.entries(compiled)) {
              slotEntries.set(sk, cls === null ? { kind: "unset" } : { kind: "static", cls });
            }
            continue;
          }

          // 4) Dynamic theme variable setter: `s.set_color(token, dynVal)` / `s.set_len_*(token, dynVal)`
          if (
            fnName === "set_color" ||
            fnName === "set_len_px" ||
            fnName === "set_len_rem" ||
            fnName === "set_len_raw"
          ) {
            if (node.arguments.length !== 2) return false;
            const tokEv = evalStaticValue(node.arguments[0]);
            if (!tokEv.ok || !tokEv.value || typeof tokEv.value.name !== "string") return false;
            const cssVarName = normalizeVarName(tokEv.value.name);
            const fmt =
              fnName === "set_color"
                ? "__fmt_color"
                : fnName === "set_len_px"
                  ? "__fmt_px"
                  : fnName === "set_len_rem"
                    ? "__fmt_rem"
                    : "__fmt_raw";
            const argCode = code.slice(node.arguments[1].start, node.arguments[1].end);
            const slot = "var:" + cssVarName;
            const slotKey = makeSlotKey(conds, slot);
            if (conds.length === 0) {
              slotEntries.set(slotKey, {
                kind: "dynamic",
                targets: [{ slotKey, cls: "", varName: cssVarName }],
                fmt,
                argCodes: [argCode],
              });
            } else {
              const scopedVar = hashVar(conditionKey(conds), slot);
              const meta = computeRuleMeta(conds, slot, cssVarName, `var(${scopedVar})`, darkMode);
              rulesMap.set(meta.canonicalKey, meta);
              slotEntries.set(slotKey, {
                kind: "dynamic",
                targets: [{ slotKey, cls: meta.cls, varName: scopedVar }],
                fmt,
                argCodes: [argCode],
              });
            }
            continue;
          }

          // 5) Dynamic atomic utility from `DYNAMIC_UTILS`
          const dynSpec = DYNAMIC_UTILS[fnName];
          if (!dynSpec) return false;
          const arity = dynSpec.arity ?? 1;
          if (node.arguments.length !== arity) return false;

          const argCodes = node.arguments.map((a) => code.slice(a.start, a.end));
          const ck = conditionKey(conds);
          const groupId = Symbol("dynGroup");
          const groupTargets = [];

          for (const t of dynSpec.targets) {
            const varName = hashVar(ck, t.slot);
            const meta = computeRuleMeta(conds, t.slot, t.prop, `var(${varName})`, darkMode);
            rulesMap.set(meta.canonicalKey, meta);
            const targetEntry = { slotKey: meta.slotKey, cls: meta.cls, varName };
            groupTargets.push(targetEntry);
            slotEntries.set(meta.slotKey, {
              kind: "dynamic",
              groupId,
              target: targetEntry,
              groupTargets,
              fmt: dynSpec.fmt,
              argCodes,
            });
          }
        }
        return true;
      }

      // Collect candidate `lusx.style`, `lusx.inline`, `lusx.part_inline` call sites
      const callSites = [];
      const collectSite = (node) => {
        if (node.type !== "CallExpression") return;
        const ref = resolveRef(node.callee, env);
        if (!ref || ref.kind !== "lusx") return;
        if (ref.name === "style" && node.arguments.length === 1) {
          callSites.push({ kind: "style", node });
          return false;
        }
        if ((ref.name === "inline" || ref.name === "part_inline") && node.arguments.length === 2) {
          callSites.push({ kind: ref.name, node });
          walkAst(node.arguments[0], collectSite);
          return false;
        }
      };
      walkAst(ast, collectSite);

      if (callSites.length === 0) return null;

      // Sort innermost-first so nested rewrites compose cleanly without overlap
      // Wait: since `inline` arg0 may wrap another `inline` or `style`, track non-overlapping ranges!
      callSites.sort((a, b) => a.node.start - b.node.start || b.node.end - a.node.end);

      const s = new RolldownMagicString(code);
      const hoistedDecls = [];
      let hoistCounter = 0;
      let needsRuntime = false;
      let needsHtmlClass = false;
      let needsHtmlStyle = false;
      let needsPartClass = false;
      let needsPartStyle = false;
      let changed = false;

      // Find existing html/part references if imported
      const existingHtmlNs = findNamespaceForKind(env, "lui_html");
      const existingPartNs = findNamespaceForKind(env, "lui_part");
      const htmlClassRef = existingHtmlNs ? `${existingHtmlNs}.class$` : "$$lusx_html_class";
      const htmlStyleRef = existingHtmlNs ? `${existingHtmlNs}.style` : "$$lusx_html_style";
      const partClassRef = existingPartNs ? `${existingPartNs}.class$` : "$$lusx_part_class";
      const partStyleRef = existingPartNs ? `${existingPartNs}.style` : "$$lusx_part_style";

      // Process call sites; if an outer `inline` contains an inner `inline` in arg0,
      // overwrite ONLY the wrapper around arg0 (`callee(` and `, arg1)`), preserving arg0 edits!
      for (const site of callSites) {
        const { kind, node } = site;
        const declListArg = kind === "style" ? node.arguments[0] : node.arguments[1];
        const declNodes = unwrapGleamList(declListArg, env.listHelpers);
        if (declNodes === null) continue;

        const slotEntries = new Map();
        const ok = processDeclNodes(declNodes, [], slotEntries);
        if (!ok) continue;

        // Partition final entries into static slots & surviving dynamic groups
        const staticSlots = Object.create(null);
        const dynGroups = new Map(); // groupId -> { targets: [], fmt, argCodes }
        const standaloneDyns = [];

        for (const [slotKey, entry] of slotEntries) {
          if (entry.kind === "static") {
            staticSlots[slotKey] = entry.cls;
          } else if (entry.kind === "unset") {
            staticSlots[slotKey] = null;
          } else if (entry.kind === "dynamic") {
            if (entry.groupId) {
              let g = dynGroups.get(entry.groupId);
              if (!g) {
                g = { targets: [], fmt: entry.fmt, argCodes: entry.argCodes };
                dynGroups.set(entry.groupId, g);
              }
              g.targets.push(entry.target);
            } else {
              standaloneDyns.push(entry);
            }
          }
        }

        const allDynGroups = [
          ...standaloneDyns.map((d) => ({ targets: d.targets, fmt: d.fmt, argCodes: d.argCodes })),
          ...Array.from(dynGroups.values()),
        ];

        if (kind === "style") {
          needsRuntime = true;
          const hoistName = `$$lusx_${hoistCounter++}`;
          const staticJson = JSON.stringify(staticSlots);

          if (allDynGroups.length === 0) {
            hoistedDecls.push(`const ${hoistName} = /* @__PURE__ */ $$lusx_rt.__c(${staticJson});`);
            s.overwrite(node.start, node.end, hoistName);
          } else {
            hoistedDecls.push(`const ${hoistName} = ${staticJson};`);
            const dynExprs = allDynGroups.map((g) => {
              const fmtCall = `$$lusx_rt.${g.fmt}(${g.argCodes.join(", ")})`;
              if (g.targets.length === 1) {
                const t = g.targets[0];
                return `[${JSON.stringify(t.slotKey)}, ${JSON.stringify(t.cls)}, ${JSON.stringify(t.varName)}, ${fmtCall}]`;
              }
              const specArr = JSON.stringify(g.targets.map((t) => [t.slotKey, t.cls, t.varName]));
              return `$$lusx_rt.__dm(${specArr}, ${fmtCall})`;
            });
            s.overwrite(node.start, node.end, `$$lusx_rt.__d(${hoistName}, [${dynExprs.join(", ")}])`);
          }
          changed = true;
        } else {
          // `inline` or `part_inline`
          const targetArg = node.arguments[0];
          const isPart = kind === "part_inline";

          const classTokens = [];
          for (const v of Object.values(staticSlots)) {
            if (typeof v === "string" && v !== "") classTokens.push(v);
          }
          for (const g of allDynGroups) {
            for (const t of g.targets) {
              if (t.cls) classTokens.push(t.cls);
            }
          }
          const classStr = classTokens.join(" ");

          if (allDynGroups.length === 0) {
            if (classStr === "") {
              // Empty inline decls -> preserve targetArg unchanged
              s.remove(node.start, targetArg.start);
              s.remove(targetArg.end, node.end);
            } else {
              const clsFn = isPart ? partClassRef : htmlClassRef;
              if (isPart) {
                if (!existingPartNs) needsPartClass = true;
              } else {
                if (!existingHtmlNs) needsHtmlClass = true;
              }
              s.overwrite(node.start, targetArg.start, `${clsFn}(`);
              s.overwrite(targetArg.end, node.end, `, ${JSON.stringify(classStr)})`);
            }
          } else {
            needsRuntime = true;
            const clsFn = isPart ? partClassRef : htmlClassRef;
            const styFn = isPart ? partStyleRef : htmlStyleRef;
            if (isPart) {
              if (!existingPartNs) {
                needsPartClass = true;
                needsPartStyle = true;
              }
            } else {
              if (!existingHtmlNs) {
                needsHtmlClass = true;
                needsHtmlStyle = true;
              }
            }
            const varPairs = allDynGroups.map((g) => {
              const fmtCall = `$$lusx_rt.${g.fmt}(${g.argCodes.join(", ")})`;
              if (g.targets.length === 1) {
                return `[${JSON.stringify(g.targets[0].varName)}, ${fmtCall}]`;
              }
              const names = JSON.stringify(g.targets.map((t) => t.varName));
              return `[${names}, ${fmtCall}]`;
            });
            s.overwrite(node.start, targetArg.start, `$$lusx_rt.__apply_inline(`);
            s.overwrite(
              targetArg.end,
              node.end,
              `, ${JSON.stringify(classStr)}, [${varPairs.join(", ")}], ${clsFn}, ${styFn})`,
            );
          }
          changed = true;
        }
      }

      if (!changed) return null;

      // Inject required helper imports and hoisted compiled constants right after imports
      const injectedLines = [];
      if (needsRuntime) {
        const rtImport = toPosixRelativeImport(id, rtPath);
        injectedLines.push(`import * as $$lusx_rt from ${JSON.stringify(rtImport)};`);
      }

      if (needsHtmlClass || needsHtmlStyle) {
        const htmlPath = await resolveLuiModule(this, id, env, rtPath, "lui/html.mjs");
        const htmlImport = toPosixRelativeImport(id, htmlPath);
        const specs = [];
        if (needsHtmlClass) specs.push("class$ as $$lusx_html_class");
        if (needsHtmlStyle) specs.push("style as $$lusx_html_style");
        injectedLines.push(`import { ${specs.join(", ")} } from ${JSON.stringify(htmlImport)};`);
      }

      if (needsPartClass || needsPartStyle) {
        const partPath = await resolveLuiModule(this, id, env, rtPath, "lui/part.mjs");
        const partImport = toPosixRelativeImport(id, partPath);
        const specs = [];
        if (needsPartClass) specs.push("class$ as $$lusx_part_class");
        if (needsPartStyle) specs.push("style as $$lusx_part_style");
        injectedLines.push(`import { ${specs.join(", ")} } from ${JSON.stringify(partImport)};`);
      }

      if (hoistedDecls.length > 0) {
        injectedLines.push(...hoistedDecls);
      }

      if (injectedLines.length > 0) {
        const prefix = (env.lastImportEnd > 0 ? "\n" : "") + injectedLines.join("\n") + "\n";
        s.appendRight(env.lastImportEnd, prefix);
      }

      return {
        code: s.toString(),
        map: s.generateMap({ hires: true }),
      };
    },

    generateBundle() {
      const css = rulesMap.size > 0 ? renderStylesheet(rulesMap) : "";
      if (onCss) onCss(css);
      if (emitCss && css.length > 0) {
        this.emitFile({
          type: "asset",
          fileName,
          source: css,
        });
      }
    },
  };
}

// ---------------------------------------------------------------------------
// Internal Helpers
// ---------------------------------------------------------------------------

function findNamespaceForKind(env, kind) {
  for (const [local, info] of env.nsImports) {
    if (info.kind === kind) return local;
  }
  return null;
}

async function resolveLuiModule(ctx, id, env, rtPath, subPath) {
  const kind = subPath === "lui/html.mjs" ? "lui_html" : "lui_part";
  const existingSpec = env.sourcesByKind.get(kind);
  if (existingSpec) {
    const res = await ctx.resolve(existingSpec, id);
    if (res && res.id) return res.id;
  }
  // In Gleam build output, sibling packages live at `../lui/lui/<mod>.mjs` beside `lusx/`
  return resolvePath(dirname(rtPath), "../lui", subPath);
}

// Wrap a compiled Gleam Decl value in nested `Cond` objects matching `conds`
function wrapCondDecl(conds, decl, sMod) {
  // Build a Gleam-compatible 1-element list `{ head, tail: {} }` using `sMod` condition fns
  let current = decl;
  for (let i = conds.length - 1; i >= 0; i--) {
    const c = conds[i];
    const list1 = { head: current, tail: {} };
    if (c.kind === "data") current = sMod.data(c.arg, c.arg2, list1);
    else if (c.kind === "aria") current = sMod.aria(c.arg, c.arg2, list1);
    else if (c.kind === "media") current = sMod.media(c.arg, list1);
    else if (c.kind === "container") current = sMod.container(c.arg, c.arg2, list1);
    else current = sMod[c.kind](list1);
  }
  return current;
}
