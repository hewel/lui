// Rolldown compile-time plugin for `lusx`.
//
// Operates on Gleam's compiled ESM `.mjs` files:
//   - Folds static `lusx.style([...])` into hoisted module-level `$rt.__c(...)`
//   - Collapses static `lusx.inline(...)` / `lusx.part_inline(...)` directly to
//     `html.class` / `part.class` (zero runtime merge overhead)
//   - Automatically compiles dynamic expressions inside utilities to StyleX-style
//     `var(--x-*)` atomic CSS rules + scoped inline CSS variables
//   - Emits a single deduplicated, deterministically priority-ordered `.css` asset

import { readFile, stat } from "node:fs/promises";
import * as nodeModule from "node:module";
import { basename, dirname, extname, isAbsolute, relative, resolve as resolvePath } from "node:path";
import { RolldownMagicString } from "rolldown";
import { parseSync } from "rolldown/utils";
import { fileURLToPath, pathToFileURL } from "node:url";

const LUSX_MODULES = new Map([
  ["lusx.mjs", "lusx"],
  ["lusx/s.mjs", "s"],
  ["lusx/c.mjs", "c"],
  ["lusx/var.mjs", "var"],
]);
const LIST_HELPERS = ["toList", "prepend", "Empty", "List$Empty$const"];
const CALL_SITES = new Map([
  ["style", ["CallKind$StyleCall$const", 1]],
  ["inline", ["CallKind$InlineCall$const", 2]],
  ["part_inline", ["CallKind$PartInlineCall$const", 2]],
]);
const FALLBACK_ROOT = new URL("../build/dev/javascript/lusx/", import.meta.url);
const PARSER_OPTIONS = { sourceType: "module", preserveParens: false };
const DEFAULT_BINDING = Symbol("default");
const NAMESPACE = Symbol("namespace");
const AMBIGUOUS = Symbol("ambiguous export");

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
  // The planner's static imports must share the generation of our direct
  // imports, including the catalog's formatter constructors.
  if (nodeModule.registerHooks) {
    nodeModule.registerHooks({ resolve: resolvePlannerWatch });
  } else {
    const source = `${resolvePlannerWatch}\nexport { resolvePlannerWatch as resolve };`;
    nodeModule.register(`data:text/javascript,${encodeURIComponent(source)}`);
  }
  watchResolverRegistered = true;
}

function memo(map, key, create) {
  if (!map.has(key)) map.set(key, create());
  return map.get(key);
}

async function isFile(path) {
  return (await stat(path).catch(() => null))?.isFile() === true;
}

function normalizeGleamJsExport(name) {
  // Gleam appends `$` to JS reserved words (e.g. `var` -> `var$`, `class` -> `class$`).
  return name.endsWith("$") ? name.slice(0, -1) : name;
}

function toPosixRelativeImport(fromFile, toFile) {
  let rel = (isAbsolute(fromFile) ? relative(dirname(fromFile), toFile) : toFile).replace(/\\/g, "/");
  if (!isAbsolute(rel) && !rel.startsWith("./") && !rel.startsWith("../")) rel = "./" + rel;
  return rel;
}

function forEachChild(node, visit) {
  for (const [key, child] of Object.entries(node)) {
    if (Array.isArray(child)) {
      for (const item of child) if (item?.type) visit(item, key);
    } else if (child?.type) {
      visit(child, key);
    }
  }
}

function forEachPatternBinding(node, visit) {
  if (!node) return;
  switch (node.type) {
    case "Identifier":
      visit(node.name);
      break;
    case "ObjectPattern":
      for (const p of node.properties) forEachPatternBinding(p.type === "RestElement" ? p : p.value, visit);
      break;
    case "ArrayPattern":
      for (const element of node.elements) forEachPatternBinding(element, visit);
      break;
    case "RestElement":
      forEachPatternBinding(node.argument, visit);
      break;
    case "AssignmentPattern":
      forEachPatternBinding(node.left, visit);
      break;
  }
}

function declarePattern(node, bindings) {
  forEachPatternBinding(node, (name) => bindings.add(name));
}

function isShadowed(name, scope) {
  for (; scope.parent; scope = scope.parent) {
    if (scope.bindings.has(name)) return true;
  }
  return false;
}

function indexScopes(ast, imports, collectSites = true) {
  const moduleScope = { parent: null, bindings: new Set(imports.keys()), moduleEvaluation: true };
  const names = new Set();
  const calls = [];
  const statementStarts = new Set();
  const writes = [];
  const childScope = (parent, moduleEvaluation = parent.moduleEvaluation) => ({
    parent, moduleEvaluation, bindings: new Set(),
  });

  function visit(node, scope, varScope) {
    switch (node.type) {
      case "Program":
      case "SwitchCase":
        if (!collectSites) break;
        for (const stmt of node.body ?? node.consequent) {
          if (stmt.type === "ExpressionStatement") statementStarts.add(stmt.start);
        }
        break;
      case "Identifier":
        if (collectSites) names.add(node.name);
        break;
      case "CallExpression":
        if (collectSites) calls.push({ node, scope });
        break;
      case "AssignmentExpression":
      case "UpdateExpression":
        writes.push({ target: node.left ?? node.argument, scope });
        break;
      case "VariableDeclaration":
        for (const d of node.declarations) {
          declarePattern(d.id, (node.kind === "var" ? varScope : scope).bindings);
        }
        break;
      case "FunctionDeclaration":
        declarePattern(node.id, scope.bindings);
        // falls through
      case "FunctionExpression":
      case "ArrowFunctionExpression": {
        const params = childScope(scope, false);
        if (node.type === "FunctionExpression") declarePattern(node.id, params.bindings);
        for (const p of node.params) declarePattern(p, params.bindings);
        // Default parameters cannot see var declarations in the function body.
        const body = childScope(params);
        forEachChild(node, (child, key) => {
          if (key === "body") visit(child, body, body);
          else visit(child, params, varScope);
        });
        return;
      }
      case "ClassDeclaration":
        declarePattern(node.id, scope.bindings);
        // falls through
      case "ClassExpression":
        scope = childScope(scope);
        declarePattern(node.id, scope.bindings);
        break;
      case "BlockStatement":
        if (collectSites) {
          for (const stmt of node.body) {
            if (stmt.type === "ExpressionStatement") statementStarts.add(stmt.start);
          }
        }
        scope = childScope(scope);
        break;
      case "ForStatement":
        scope = childScope(scope);
        break;
      case "ForInStatement":
      case "ForOfStatement":
        scope = childScope(scope);
        if (node.left.type !== "VariableDeclaration") writes.push({ target: node.left, scope });
        break;
      case "StaticBlock":
        scope = varScope = childScope(scope);
        if (collectSites) {
          for (const stmt of node.body) {
            if (stmt.type === "ExpressionStatement") statementStarts.add(stmt.start);
          }
        }
        break;
      case "CatchClause":
        scope = childScope(scope);
        declarePattern(node.param, scope.bindings);
        break;
      case "SwitchStatement": {
        const cases = childScope(scope);
        visit(node.discriminant, scope, varScope);
        for (const c of node.cases) visit(c, cases, varScope);
        return;
      }
    }
    forEachChild(node, (child) => visit(child, scope, varScope));
  }

  // Resolve calls and writes only after the whole walk has populated every scope.
  visit(ast, moduleScope, moduleScope);
  const reassigned = new Set();
  for (const { target, scope } of writes) {
    forEachPatternBinding(target, (name) => {
      if (moduleScope.bindings.has(name) && !isShadowed(name, scope)) reassigned.add(name);
    });
  }
  function fresh(base) {
    let name = base;
    for (let i = 1; names.has(name); i++) name = `${base}$${i}`;
    names.add(name);
    return name;
  }
  return { calls, moduleScope, fresh, statementStarts, reassigned };
}

function getMemberPropertyName(node) {
  if (!node || node.type !== "MemberExpression" || node.computed) return null;
  return node.property && node.property.type === "Identifier" ? node.property.name : null;
}

function importRef(node, scope, imports) {
  if (node?.type === "Identifier" && !isShadowed(node.name, scope)) {
    const binding = imports.get(node.name);
    if (binding && binding.imported !== NAMESPACE) return { binding, name: binding.imported };
  }
  if (node?.type === "MemberExpression" && node.object.type === "Identifier" &&
      !isShadowed(node.object.name, scope)) {
    const binding = imports.get(node.object.name);
    const name = getMemberPropertyName(node);
    if (binding?.imported === NAMESPACE && name !== null) return { binding, name };
  }
  return null;
}

function resolveRef(node, scope, env) {
  const ref = importRef(node, scope, env.imports);
  const mod = ref && env.kinds.get(ref.binding.path);
  return mod ? { ...mod, name: ref.name } : null;
}

function projectList(node, helper, project, unsupported, { planner, toList, prepend }) {
  if (node.type === "NewExpression" && helper === "Empty") {
    return node.arguments.length === 0 ? new planner.LitList(toList([])) : unsupported();
  }
  if (node.type !== "CallExpression") return null;
  const [head, tail] = node.arguments;
  if (helper === "toList") {
    if (node.arguments.length < 1 || node.arguments.length > 2 || head.type !== "ArrayExpression") {
      return unsupported();
    }
    const items = [];
    for (const element of head.elements) {
      if (!element || element.type === "SpreadElement") return unsupported();
      const item = project(element);
      if (!item) return null;
      items.push(item);
    }
    if (!tail) return new planner.LitList(toList(items));
    const rest = project(tail);
    if (!(rest instanceof planner.LitList)) return unsupported();
    return new planner.LitList(toList(items, rest.items));
  }
  if (helper === "prepend") {
    if (node.arguments.length !== 2 || head.type === "SpreadElement") return unsupported();
    const item = project(head);
    if (!item) return null;
    const rest = project(tail);
    if (!(rest instanceof planner.LitList)) return unsupported();
    return new planner.LitList(prepend(item, rest.items));
  }
  return null;
}

function extractLiteral(node) {
  if (!node) return undefined;
  if (node.type === "Literal" && !node.regex) return node.value;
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

function utilityConst(kind, name, planner) {
  if (kind === "s") return new planner.LusxSConst(normalizeGleamJsExport(name));
  if (kind === "c") return new planner.LusxCConst(normalizeGleamJsExport(name));
  return null;
}

function createProjector(env, consts, lookupImported, root, moduleScope, compiler) {
  const { planner, toList } = compiler;
  const values = new Map();
  const active = new Set();
  function lookupLocal(name, before, getter) {
    const decl = consts.get(name);
    if (!decl || Boolean(decl.getter) !== getter || (!getter && decl.expr.start >= before)) return null;
    // Getter bodies run at the call site; const initializers run at their own
    // positions and can be reused once their binding is initialized.
    const cacheable = !getter || before === Infinity;
    if (cacheable && values.has(decl)) return values.get(decl);
    if (active.has(decl)) return null;
    active.add(decl);
    const value = project(decl.expr, moduleScope, null, getter ? before : undefined);
    active.delete(decl);
    if (cacheable) values.set(decl, value);
    return value;
  }

  function lookupConst(node, scope, getter, before) {
    if (node.type === "Identifier" && !isShadowed(node.name, scope)) {
      const value = lookupLocal(node.name, before, getter);
      if (value) return value;
    }
    const ref = importRef(node, scope, env.imports);
    return ref ? lookupImported(ref.binding.path, ref.name, getter) : null;
  }

  function project(node, scope, site, before) {
    const literal = extractLiteral(node);
    if (typeof literal === "string") return new planner.LitString(literal);
    if (typeof literal === "boolean") return new planner.LitBool(literal);
    if (typeof literal === "number" && Number.isFinite(literal)) {
      return Number.isInteger(literal) ? new planner.LitInt(literal) : new planner.LitFloat(literal);
    }

    const position = before ?? (scope.moduleEvaluation ? node.start : Infinity);
    const ref = resolveRef(node, scope, env);
    const constant = (ref?.root === root && utilityConst(ref.kind, ref.name, planner)) || lookupConst(node, scope, false, position);
    if (constant) return constant;

    const call = node.type === "CallExpression";
    const init = node.type === "NewExpression";
    const projectChild = (child) => project(child, scope, site, before);
    const unsupported = (reason) => site ? new planner.UnsupportedExpr(site.start, reason) : null;
    const listRef = importRef(call || init ? node.callee : node, scope, env.listHelpers);
    if (listRef?.binding.helpers.has(listRef.name)) {
      if (!call && !init && listRef.name === "List$Empty$const") return new planner.LitList(toList([]));
      const list = projectList(node, listRef.name, projectChild,
        () => unsupported("declarations are not a statically known Gleam list"), compiler);
      if (list) return list;
    }

    if (call || init) {
      const { callee, arguments: args } = node;
      if (call && args.length === 0) {
        const value = lookupConst(callee, scope, true, position);
        if (value) return value;
      }
      const ref = resolveRef(callee, scope, env);
      if (ref?.root === root) {
        const name = normalizeGleamJsExport(ref.name);
        const kind = ref.kind;
        const token = tokenConstructor(kind, name, init, planner);
        if (token) {
          if (args.length !== 1 || args[0].type === "SpreadElement") {
            return unsupported(`invalid ${name} arguments`);
          }
          const value = project(args[0], scope, null, before);
          return value instanceof planner.LitString
            ? new token(value.value)
            : unsupported(`${name} requires a static string argument`);
        }
        if (call && (kind === "s" || kind === "c")) {
          if (args.some((arg) => arg.type === "SpreadElement")) {
            return unsupported(`spread arguments to ${kind}.${name}`);
          }
          const projected = [];
          for (const arg of args) {
            const value = projectChild(arg);
            if (!value) return null;
            projected.push(value);
          }
          return kind === "s"
            ? new planner.LusxSCall(name, toList(projected))
            : new planner.LusxCCall(name, toList(projected));
        }
      }
    }
    return site ? site.runtime(node) : null;
  }

  return { project, lookupLocal };
}

function tokenConstructor(kind, name, init, planner) {
  if (init) {
    if (kind === "var" && name === "ColorVar") return planner.LusxColorVar;
    if (kind === "var" && name === "LenVar") return planner.LusxLenVar;
  } else {
    if (kind === "var" && name === "ColorVar$ColorVar") return planner.LusxColorVar;
    if (kind === "var" && name === "LenVar$LenVar") return planner.LusxLenVar;
    if ((kind === "lusx" || kind === "var") && name === "color_var") return planner.LusxColorVar;
    if ((kind === "lusx" || kind === "var") && name === "len_var") return planner.LusxLenVar;
  }
  return null;
}

function scanTopLevelConsts(ast, getReassigned) {
  let reassigned;
  const consts = new Map();
  for (const stmt of ast.body) {
    const isDefault = stmt.type === "ExportDefaultDeclaration";
    const decl = (isDefault || stmt.type === "ExportNamedDeclaration") ? stmt.declaration : stmt;
    if (!decl) continue;
    if (decl.type === "VariableDeclaration" && decl.kind === "const") {
      for (const d of decl.declarations) {
        if (d.id.type === "Identifier" && d.init) consts.set(d.id.name, { expr: d.init });
      }
    } else if (decl.type === "FunctionDeclaration") {
      const [ret] = decl.body.body;
      if (!decl.async && !decl.generator && decl.params.length === 0 && decl.body.body.length === 1 &&
          ret.type === "ReturnStatement" && ret.argument) {
        if (decl.id && (reassigned ??= getReassigned()).has(decl.id.name)) continue;
        const getter = { expr: ret.argument, getter: true };
        if (decl.id) consts.set(decl.id.name, getter);
        if (isDefault) consts.set(DEFAULT_BINDING, getter);
      }
    } else if (isDefault) {
      consts.set(DEFAULT_BINDING, { expr: decl });
    }
  }
  return consts;
}

// Resolve bindings, not values: two stars can export the same binding via
// different paths, and an unsupported binding can still make a name ambiguous.
function resolveExport(graph, path, name, activeStack = new Map()) {
  const mod = graph.get(path);
  if (!mod) return null;
  const active = memo(activeStack, path, () => new Set());
  if (active.has(name)) return null;
  active.add(name);
  try {
    const entry = mod.explicit.get(name);
    if (entry) {
      if (entry.fromModule) {
        if (!entry.path) return null;
        return entry.name === NAMESPACE
          ? { path: entry.path, name: NAMESPACE }
          : resolveExport(graph, entry.path, entry.name, activeStack);
      }
      const imported = mod.env.imports.get(entry.name);
      if (!imported) return { path, name: entry.name };
      if (!imported.path) return null;
      return imported.imported === NAMESPACE
        ? { path: imported.path, name: NAMESPACE }
        : resolveExport(graph, imported.path, imported.imported, activeStack);
    }
    if (name === "default") return null;
    let found = null;
    for (const dep of mod.stars) {
      const candidate = resolveExport(graph, dep, name, activeStack);
      if (candidate === AMBIGUOUS) return AMBIGUOUS;
      if (!candidate) continue;
      if (found && (found.path !== candidate.path || found.name !== candidate.name)) return AMBIGUOUS;
      found = candidate;
    }
    return found;
  } finally {
    active.delete(name);
  }
}

function isJavaScript(path) {
  const ext = extname(path);
  return ext === ".mjs" || ext === ".js";
}

function hasIifeHazard(node) {
  if (node.type === "AwaitExpression" || node.type === "YieldExpression" || node.type === "Super" ||
      (node.type === "Identifier" && node.name === "arguments")) return true;
  let hazard = false;
  forEachChild(node, (child) => { if (!hazard) hazard = hasIifeHazard(child); });
  return hazard;
}

function createFormatters(catalog) {
  return new Map([
    [catalog.FmtSpace, "__fmt_space"],
    [catalog.FmtPx, "__fmt_px"],
    [catalog.FmtRem, "__fmt_rem"],
    [catalog.FmtPct, "__fmt_pct"],
    [catalog.FmtFrac, "__fmt_frac"],
    [catalog.FmtRaw, "__fmt_raw"],
    [catalog.FmtInt, "__fmt_int"],
    [catalog.FmtMs, "__fmt_ms"],
    [catalog.FmtColor, "__fmt_color"],
    [catalog.FmtOpacity, "__fmt_opacity"],
    [catalog.FmtGrid, "__fmt_grid"],
    [catalog.FmtSpan, "__fmt_span"],
    [catalog.FmtContent, "__fmt_content"],
  ]);
}

function emitSite(plan, target, runtimeExprs, slice, fresh, rt, lui, hoisted, compiler) {
  const { planner, Empty, Some, formatters } = compiler;
  const { needs_iife, all_eval_expr_ids, static_slots, eval_steps, inline_classes } = plan;
  const statements = [];
  const targetName = target && (needs_iife ? fresh("_t") : slice(target));
  if (target && needs_iife) statements.push(`const ${targetName} = ${slice(target)};`);
  const temps = new Map();
  if (needs_iife) {
    for (const id of all_eval_expr_ids) {
      const name = fresh(`_e${temps.size}`);
      temps.set(id, name);
      statements.push(`const ${name} = ${slice(runtimeExprs[id])};`);
    }
  }

  function operand(op) {
    if (op instanceof planner.OpExpr) return needs_iife ? temps.get(op.expr_id) : slice(runtimeExprs[op.expr_id]);
    if (op instanceof planner.OpColorAlpha) return `${rt}.__fmt_color_alpha(${operand(op.color)}, ${operand(op.alpha)})`;
    if (planner.OpColorOklch && op instanceof planner.OpColorOklch) {
      return `${rt}.__fmt_oklch(${operand(op.l)}, ${operand(op.ch)}, ${operand(op.h)})`;
    }
    if (op instanceof planner.OpString) return JSON.stringify(op.value);
    if (op instanceof planner.OpInt || op instanceof planner.OpFloat) return Object.is(op.value, -0) ? "-0" : String(op.value);
    throw new Error("Unknown lusx dynamic operand");
  }

  const dyns = [];
  for (const { fmt, operands, surviving_targets } of eval_steps) {
    if (surviving_targets instanceof Empty) continue;
    const formatter = formatters.get(fmt.constructor);
    if (!formatter) throw new Error("Unknown lusx runtime formatter");
    const value = `${rt}.${formatter}(${Array.from(operands, operand).join(", ")})`;
    if (target) {
      const names = surviving_targets.hasLength(1)
        ? surviving_targets.head.var_name
        : Array.from(surviving_targets, (t) => t.var_name);
      dyns.push(`[${JSON.stringify(names)}, ${value}]`);
    } else {
      const specs = Array.from(surviving_targets, (t) => [t.slot_key, t.cls, t.var_name]);
      if (specs.length === 1) {
        const [slot, cls, name] = specs[0].map(JSON.stringify);
        dyns.push(`[${slot}, ${cls}, ${name}, ${value}]`);
      } else {
        dyns.push(`${rt}.__dm(${JSON.stringify(specs)}, ${value})`);
      }
    }
  }

  let body;
  if (!target) {
    const name = fresh(`$lusx_${hoisted.length}`);
    const slots = Object.create(null);
    for (const [key, cls] of static_slots) slots[key] = cls instanceof Some ? cls[0] : null;
    const json = JSON.stringify(slots);
    if (dyns.length === 0) {
      hoisted.push(`const ${name} = /* @__PURE__ */ ${rt}.__c(${json});`);
      body = name;
    } else {
      hoisted.push(`const ${name} = ${json};`);
      body = `${rt}.__d(${name}, [${dyns.join(", ")}])`;
    }
  } else {
    const classes = JSON.stringify(inline_classes.toArray().join(" "));
    if (dyns.length) {
      body = `${rt}.__apply_inline(${targetName}, ${classes}, [${dyns.join(", ")}], ${lui}.class$, ${lui}.style)`;
    } else if (!(inline_classes instanceof Empty)) {
      body = `${lui}.class$(${targetName}, ${classes})`;
    } else {
      body = needs_iife ? targetName : `(0, ${targetName})`;
    }
  }
  return needs_iife ? `(() => { ${statements.join(" ")} return ${body}; })()` : body;
}

function nestCallSites(sites) {
  const roots = [];
  const parents = [];
  sites.sort((a, b) => a.node.start - b.node.start || b.node.end - a.node.end);
  for (const site of sites) {
    while (parents.length && parents.at(-1).node.end <= site.node.start) parents.pop();
    (parents.length ? parents.at(-1).children : roots).push(site);
    parents.push(site);
  }
  return roots;
}

function sliceExpression(code, expr, edits) {
  let start = expr.start;
  let text = "";
  for (const edit of edits) {
    if (edit.start < start) continue;
    if (edit.end > expr.end) break;
    text += code.slice(start, edit.start) + edit.text;
    start = edit.end;
  }
  text += code.slice(start, expr.end);
  return expr.type === "SequenceExpression" ? `(${text})` : text;
}

// ---------------------------------------------------------------------------
// Main Rolldown Plugin
// ---------------------------------------------------------------------------

export function lusxPlugin(options = {}) {
  const fileName = options.fileName ?? "lusx.css";
  const mode = options.darkMode;
  const emitCss = options.emitCss ?? true;
  const onCss = options.onCss ?? null;

  const moduleRules = new Map();
  const resolutionCache = new Map();
  const packageRoots = new Map();
  const containingRoots = new Map();
  const moduleCache = new Map();
  const gleamCache = new Map();
  const remoteConstCache = new Map();
  const plannerCache = new Map();
  let plannerGeneration = 0;

  function loadPlanner(root) {
    return memo(plannerCache, root, async () => {
      const generation = plannerGeneration;
      const base = await isFile(resolvePath(root, "lusx/internal/planner.mjs"))
        ? pathToFileURL(root + "/") : FALLBACK_ROOT;
      const plannerUrl = new URL("lusx/internal/planner.mjs", base);
      const catalogUrl = new URL("lusx/internal/catalog.mjs", base);
      const gleamUrl = new URL("gleam.mjs", base);
      const urls = [plannerUrl, catalogUrl, gleamUrl];
      if (generation > 0) {
        registerPlannerWatchResolver();
        for (const url of urls) url.searchParams.set("lusx_watch", generation);
      }
      const [planner, catalog, { Empty, prepend, toList }, { Some }] = await Promise.all([
        import(plannerUrl),
        import(catalogUrl),
        import(gleamUrl),
        import(new URL("../gleam_stdlib/gleam/option.mjs", base)),
      ]);
      const darkMode = mode === "class" ? planner.dark_class()
        : mode?.selector ? planner.dark_selector(mode.selector) : planner.dark_media();
      const watched = urls.map((url) => fileURLToPath(url));
      return { planner, Empty, prepend, toList, Some, darkMode, formatters: createFormatters(catalog), watched };
    });
  }

  function resetScanCaches() {
    resolutionCache.clear();
    packageRoots.clear();
    containingRoots.clear();
    moduleCache.clear();
    gleamCache.clear();
    remoteConstCache.clear();
    plannerCache.clear();
  }

  function resolveImport(ctx, id, spec) {
    return memo(memo(resolutionCache, id, () => new Map()), spec, async () => {
      const res = await ctx.resolve(spec, id);
      return res && !res.external && isAbsolute(res.id) ? res.id : null;
    });
  }

  function isLusxRoot(root) {
    return memo(packageRoots, root, async () =>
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

  async function classifyLusx(path) {
    const dir = dirname(path);
    const root = basename(path) === "lusx.mjs" ? dir : dirname(dir);
    const kind = LUSX_MODULES.get(relative(root, path).replace(/\\/g, "/"));
    return kind && await isLusxRoot(root) ? { kind, root } : null;
  }

  async function collectImports(ctx, id, staticImports) {
    const imports = new Map();
    const dependencies = new Set();
    const kinds = new Map();
    let lastImportEnd = 0;
    const paths = await Promise.all(staticImports.map((stmt) => resolveImport(ctx, id, stmt.moduleRequest.value)));
    for (let i = 0; i < staticImports.length; i++) {
      const stmt = staticImports[i];
      const path = paths[i];
      lastImportEnd = Math.max(lastImportEnd, stmt.end);
      if (path && !dependencies.has(path)) {
        dependencies.add(path);
        const kind = await classifyLusx(path);
        if (kind) kinds.set(path, kind);
      }
      for (const entry of stmt.entries) {
        if (entry.isType || entry.importName.kind === "Source") continue;
        const imported = entry.importName.kind === "NamespaceObject" ? NAMESPACE
          : entry.importName.kind === "Default" ? "default" : entry.importName.name;
        imports.set(entry.localName.value, { path, imported });
      }
    }
    return { imports, dependencies, kinds, lastImportEnd };
  }

  function readModule(ctx, id) {
    return memo(moduleCache, id, async () => {
      if (!isJavaScript(id) && extname(id) !== "") return null;
      const src = await readFile(id, "utf8").catch(() => null);
      if (src === null) return null;
      const parsed = parseSync(id, src, PARSER_OPTIONS);
      if (parsed.errors.length > 0) return null;
      const { staticImports, staticExports } = parsed.module;
      const env = await collectImports(ctx, id, staticImports);
      const explicit = new Map();
      const stars = new Set();
      for (const stmt of staticExports) {
        for (const entry of stmt.entries) {
          if (entry.isType) continue;
          const fromModule = entry.moduleRequest !== null;
          const path = fromModule ? await resolveImport(ctx, id, entry.moduleRequest.value) : null;
          if (path) env.dependencies.add(path);
          if (entry.importName.kind === "AllButDefault") {
            if (path) stars.add(path);
            continue;
          }
          if (entry.exportName.kind === "None") continue;
          const exported = entry.exportName.kind === "Default" ? "default" : entry.exportName.name;
          const name = fromModule
            ? (entry.importName.kind === "All" ? NAMESPACE : entry.importName.name)
            : (entry.localName.kind === "Name" ? entry.localName.name : DEFAULT_BINDING);
          explicit.set(exported, { fromModule, path, name });
        }
      }
      const consts = scanTopLevelConsts(parsed.program, () => indexScopes(parsed.program, env.imports, false).reassigned);
      return { env, explicit, stars, consts };
    });
  }

  async function loadModuleGraph(ctx, entry) {
    const graph = new Map();
    const watched = new Set();
    async function visit(id) {
      if (watched.has(id)) return;
      watched.add(id);
      const mod = await readModule(ctx, id);
      if (!mod) return;
      graph.set(id, mod);
      await Promise.all(Array.from(mod.env.dependencies, visit));
    }
    await visit(entry);
    return { graph, watched };
  }

  function verifyGleam(ctx, id) {
    return memo(gleamCache, id, async () => {
      const prelude = await resolveImport(ctx, id, "../prelude.mjs");
      if (!prelude || basename(prelude) !== "prelude.mjs") return null;
      const { graph, watched } = await loadModuleGraph(ctx, id);
      const helpers = new Set(LIST_HELPERS.filter((name) => {
        const binding = resolveExport(graph, id, name);
        const expected = resolveExport(graph, prelude, name);
        return binding && expected && binding !== AMBIGUOUS && expected !== AMBIGUOUS &&
          binding.path === expected.path && binding.name === expected.name;
      }));
      return helpers.has("toList") && helpers.has("prepend") && helpers.has("Empty")
        ? { helpers, watched } : null;
    });
  }

  async function listHelpers(ctx, env, watch) {
    const helpers = new Map();
    for (const [local, binding] of env.imports) {
      if (!binding.path || basename(binding.path) !== "gleam.mjs") continue;
      const verified = await verifyGleam(ctx, binding.path);
      if (!verified) continue;
      if (binding.imported === NAMESPACE || verified.helpers.has(binding.imported)) {
        helpers.set(local, { ...binding, helpers: verified.helpers });
      }
      watch(verified.watched);
    }
    return helpers;
  }

  function getModuleExportedConsts(ctx, id, root, compiler) {
    const cache = memo(remoteConstCache, root, () => new Map());
    return memo(cache, id, async () => {
      const { graph, watched } = await loadModuleGraph(ctx, id);
      const envs = new Map();
      const readers = new Map();
      const moduleScope = { parent: null, moduleEvaluation: true };
      await Promise.all(Array.from(graph, async ([path, { env }]) => {
        envs.set(path, { ...env, listHelpers: await listHelpers(ctx, env, (paths) => {
          for (const dep of paths) watched.add(dep);
        }) });
      }));

      function lookupImported(path, name, getter) {
        const binding = resolveExport(graph, path, name);
        if (!binding || binding === AMBIGUOUS || binding.name === NAMESPACE) return null;
        const { path: file } = binding;
        const kind = LUSX_MODULES.get(relative(root, file).replace(/\\/g, "/"));
        if (kind) return getter ? null : utilityConst(kind, binding.name, compiler.planner);
        const reader = memo(readers, file, () =>
          createProjector(envs.get(file), graph.get(file).consts, lookupImported, root, moduleScope, compiler));
        return reader.lookupLocal(binding.name, Infinity, getter);
      }

      const names = new Map();
      const getters = new Map();
      return {
        watched,
        lookup: (name, getter) => memo(getter ? getters : names, name, () => lookupImported(id, name, getter)),
      };
    });
  }

  async function loadRemoteConsts(ctx, env, root, watch, compiler) {
    const remoteConsts = new Map();
    const paths = new Set();
    for (const { path } of env.imports.values()) {
      if (path && !env.kinds.has(path)) paths.add(path);
    }
    await Promise.all(Array.from(paths, async (path) => {
      const { lookup, watched } = await getModuleExportedConsts(ctx, path, root, compiler);
      remoteConsts.set(path, lookup);
      watch(watched);
    }));
    return (path, name, getter) => remoteConsts.get(path)?.(name, getter);
  }

  return {
    name: "lusx",

    buildStart: resetScanCaches,
    watchChange() {
      plannerGeneration = ++watchGeneration;
      resetScanCaches();
    },

    async transform(code, id) {
      moduleRules.delete(id);
      if (!id || !isJavaScript(id)) return null;
      const root = isAbsolute(id) ? await containingLusxRoot(dirname(id)) : null;
      if (root) {
        const rel = relative(root, id).replace(/\\/g, "/");
        if (!rel.startsWith("fixtures/") && !rel.endsWith("_test.mjs")) return null;
      }

      const parsed = parseSync(id, code, PARSER_OPTIONS);
      if (parsed.errors.length > 0) return null;
      const { staticImports } = parsed.module;
      if (staticImports.length === 0) return null;
      const env = await collectImports(this, id, staticImports);
      if (![...env.kinds.values()].some(({ kind }) => kind === "lusx")) return null;

      const ast = parsed.program;
      const { calls, moduleScope, fresh, statementStarts, reassigned } = indexScopes(ast, env.imports);
      const sites = [];
      const sitesByRoot = new Map();
      for (const { node, scope } of calls) {
        const ref = resolveRef(node.callee, scope, env);
        const call = ref?.kind === "lusx" && CALL_SITES.get(ref.name);
        if (call) {
          const [kind, arity] = call;
          const site = { id: sites.length, node, scope, kind, arity, root: ref.root, children: [] };
          sites.push(site);
          memo(sitesByRoot, ref.root, () => []).push(site);
        }
      }
      if (sites.length === 0) return null;

      const watched = new Set();
      const watch = (paths) => {
        for (const path of paths) {
          if (!watched.has(path)) {
            this.addWatchFile(path);
            watched.add(path);
          }
        }
      };
      env.listHelpers = await listHelpers(this, env, watch);
      const localConsts = scanTopLevelConsts(ast, () => reassigned);
      const runtimeExprs = [];
      const ruleLists = [];
      let ruleCompiler;
      let hasPlans = false;
      for (const [root, rootSites] of sitesByRoot) {
        const compiler = await loadPlanner(root);
        watch(compiler.watched);
        const { planner, darkMode, toList, Empty } = compiler;
        let projector;
        const getProjector = () => projector ??= loadRemoteConsts(this, env, root, watch, compiler)
          .then((remote) => createProjector(env, localConsts, remote, root, moduleScope, compiler));
        function runtime(node) {
          const id = runtimeExprs.length;
          runtimeExprs.push(node);
          return new planner.RuntimeExpr(id, hasIifeHazard(node));
        }

        const inputs = await Promise.all(rootSites.map(async (site) => {
          const { node, scope, kind, arity } = site;
          const { start, arguments: args } = node;
          const callKind = planner[kind];
          const unsupported = (reason) =>
            new planner.CallSiteInput(site.id, callKind, start, false, new planner.UnsupportedExpr(start, reason));
          if (args.length !== arity || args.some((arg) => arg.type === "SpreadElement")) {
            return unsupported("unsupported argument list");
          }
          const target = arity === 2 ? args[0] : null;
          site.target = target;
          if (target) {
            const submodule = callKind instanceof planner.PartInlineCall ? "part" : "html";
            const path = resolvePath(dirname(root), "lui", "lui", `${submodule}.mjs`);
            if (await resolveImport(this, id, path) !== path) return unsupported(`cannot resolve sibling lui/${submodule}`);
            site.lui = { path, submodule };
          }
          const { project } = await getProjector();
          const decls = project(args[arity - 1], scope, { start, runtime });
          return new planner.CallSiteInput(site.id, callKind, start, target !== null && hasIifeHazard(target), decls);
        }));
        const plan = planner.plan_module(toList(inputs), darkMode);
        for (const diag of plan.diagnostics) this.warn(diag.message, diag.start);
        for (const sitePlan of plan.sites) {
          const site = sites[sitePlan.site_id];
          site.plan = sitePlan;
          site.compiler = compiler;
          hasPlans = true;
        }
        if (!(plan.rules instanceof Empty)) {
          ruleCompiler ??= compiler;
          ruleLists.push(plan.rules);
        }
      }
      if (!hasPlans) return null;

      const ms = new RolldownMagicString(code);
      const imports = new Map();
      const hoisted = [];
      const helperImport = (path, base) => memo(imports, path, () => fresh(base));
      const rewriteSite = (site) => {
        const edits = site.children.flatMap(rewriteSite);
        const { plan, target, node, compiler } = site;
        if (!plan) return edits;
        const { Empty } = compiler;
        let dynamic = false;
        for (const step of plan.eval_steps) {
          if (step.surviving_targets instanceof Empty) continue;
          dynamic = true;
          break;
        }
        const lui = target && (dynamic || !(plan.inline_classes instanceof Empty))
          ? helperImport(site.lui.path, `$${site.lui.submodule}`)
          : null;
        const rt = !target || dynamic
          ? helperImport(resolvePath(site.root, "lusx_runtime_ffi.mjs"), "$lusx_rt")
          : null;
        const { start, end } = node;
        let text = emitSite(plan, target, runtimeExprs,
          (expr) => sliceExpression(code, expr, edits), fresh, rt, lui, hoisted, compiler);
        if (text.startsWith("(") && statementStarts.has(start)) text = ";" + text;
        return [{ start, end, text }];
      };

      for (const site of nestCallSites(sites)) {
        for (const edit of rewriteSite(site)) ms.overwrite(edit.start, edit.end, edit.text);
      }

      if (imports.size) {
        const lines = Array.from(imports, ([path, name]) =>
          `import * as ${name} from ${JSON.stringify(toPosixRelativeImport(id, path))};`);
        ms.appendRight(env.lastImportEnd, `\n${lines.join("\n")}\n`);
      }
      if (hoisted.length) {
        const first = ast.body.find((stmt) => stmt.type !== "ImportDeclaration" && !stmt.directive);
        // Imports may occur anywhere in a module; initialize hoists before executable code.
        ms.appendRight(Math.min(first?.start ?? env.lastImportEnd, env.lastImportEnd), `\n${hoisted.join("\n")}\n`);
      }
      const result = { code: ms.toString(), map: ms.generateMap({ hires: true }) };
      if (ruleCompiler) moduleRules.set(id, { compiler: ruleCompiler, ruleLists });
      return result;
    },

    generateBundle(_options, bundle) {
      const activeRules = [];
      let compiler;
      const included = new Set();
      for (const chunk of Object.values(bundle)) {
        if (chunk.type !== "chunk") continue;
        for (const id of Object.keys(chunk.modules)) {
          const active = moduleRules.get(id);
          if (!active || !(chunk.modules[id]?.renderedLength > 0) || included.has(id)) continue;
          included.add(id);
          compiler ??= active.compiler;
          for (const rules of active.ruleLists) {
            for (const rule of rules) activeRules.push(rule);
          }
        }
      }
      const css = compiler ? compiler.planner.render_css(compiler.toList(activeRules)) : "";
      if (onCss) onCss(css);
      if (emitCss && css.length) this.emitFile({ type: "asset", fileName, source: css });
    },
  };
}
