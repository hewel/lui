import { readFile, realpath, stat } from "node:fs/promises";
import { dirname, extname, isAbsolute, relative, resolve as resolvePath } from "node:path";

export const STYLE_CALL = { kind: "CallKind$StyleCall$const", arity: 1, emission: "style" };
export const DEFAULT_LANGUAGES = new Map([
  [".js", "js"], [".mjs", "js"], [".ts", "ts"], [".mts", "ts"], [".tsx", "tsx"],
]);
const TYPE_ONLY = new Set([
  "TSInterfaceDeclaration", "TSTypeAliasDeclaration", "TSDeclareFunction",
  "TSTypeAnnotation", "TSTypeParameterDeclaration", "TSTypeParameterInstantiation",
]);
const TRANSPARENT = new Set([
  "TSAsExpression", "TSSatisfiesExpression", "TSTypeAssertion", "TSNonNullExpression", "ParenthesizedExpression",
]);
export const DEFAULT_BINDING = Symbol("default");
export const NAMESPACE = Symbol("namespace");
export const AMBIGUOUS = Symbol("ambiguous export");

export function memo(map, key, create) {
  if (!map.has(key)) map.set(key, create());
  return map.get(key);
}

export async function isFile(path) {
  return (await stat(path).catch(() => null))?.isFile() === true;
}

export function stripQuery(id) {
  return id.split(/[?#]/, 1)[0];
}

export function scriptPath(id, languages = DEFAULT_LANGUAGES) {
  if (!id || id.startsWith("\0") || /[?&](raw|url|worker|sharedworker|inline)(?:&|$)/.test(id.split("#", 1)[0])) return null;
  const path = stripQuery(id);
  return languages.has(extname(path)) ? path : null;
}

export function posix(path) {
  return path.replace(/\\/g, "/");
}

export function toPosixRelativeImport(fromFile, toFile) {
  let rel = posix(isAbsolute(fromFile) ? relative(dirname(fromFile), toFile) : toFile);
  if (!isAbsolute(rel) && !rel.startsWith("./") && !rel.startsWith("../")) rel = "./" + rel;
  return rel;
}

export function forEachChild(node, visit) {
  for (const [key, child] of Object.entries(node)) {
    if (Array.isArray(child)) {
      for (const item of child) if (item?.type) visit(item, key);
    } else if (child?.type) {
      visit(child, key);
    }
  }
}

export function unwrap(node) {
  while (TRANSPARENT.has(node?.type)) node = node.expression;
  return node;
}

function forEachPatternBinding(node, visit) {
  node = unwrap(node);
  switch (node?.type) {
    case "Identifier":
      visit(node);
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
    case "TSParameterProperty":
      forEachPatternBinding(node.parameter, visit);
      break;
  }
}

export function isShadowed(name, scope) {
  for (; scope.parent; scope = scope.parent) {
    if (scope.bindings.has(name)) return true;
  }
  return false;
}

function isReference(node, parent, key) {
  switch (parent?.type) {
    case "MemberExpression":
    case "Property":
    case "MethodDefinition":
    case "PropertyDefinition":
    case "AccessorProperty":
      return (key !== "key" && key !== "property") || parent.computed;
    case "ExportSpecifier":
      return key === "local" && parent.exportKind !== "type";
    case "LabeledStatement":
    case "BreakStatement":
    case "ContinueStatement":
      return key !== "label";
    case "MetaProperty":
    case "JSXAttribute":
    case "JSXNamespacedName":
      return false;
    case "JSXMemberExpression":
      return key === "object";
    case "JSXOpeningElement":
    case "JSXClosingElement":
      return /^[A-Z_$]/.test(node.name);
    default:
      return true;
  }
}

function indexScopes(ast, imports, collectSites = true) {
  const moduleScope = {
    parent: null, bindings: new Set(imports.keys()),
    moduleEvaluation: true, hoisted: false, earliestExec: null,
  };
  const names = new Set(imports.keys());
  const calls = [];
  const references = [];
  const statementStarts = new Set();
  const bindingNodes = new WeakSet();
  const writes = [];
  const childScope = (
    parent,
    moduleEvaluation = parent.moduleEvaluation,
    hoisted = parent.hoisted,
    earliestExec = parent.earliestExec,
  ) => ({
    parent, moduleEvaluation, hoisted, earliestExec, bindings: new Set(),
  });
  const declare = (pattern, scope) => forEachPatternBinding(pattern, (node) => {
    bindingNodes.add(node);
    scope.bindings.add(node.name);
  });
  const declareNamespaceExport = (decl, targetScope) => {
    switch (decl?.type) {
      case "VariableDeclaration":
        for (const d of decl.declarations) declare(d.id, targetScope);
        break;
      case "FunctionDeclaration":
      case "ClassDeclaration":
      case "TSEnumDeclaration":
      case "TSImportEqualsDeclaration":
        declare(decl.id, targetScope);
        break;
      case "TSModuleDeclaration":
        if (!decl.declare && decl.kind !== "global" && decl.id?.type === "Identifier") {
          declare(decl.id, targetScope);
        }
        break;
    }
  };
  const recordStatements = (body) => {
    if (!collectSites) return;
    for (const stmt of body) if (stmt.type === "ExpressionStatement") statementStarts.add(stmt.start);
  };

  function visit(node, scope, varScope, parent, key) {
    if (TYPE_ONLY.has(node.type)) return;
    switch (node.type) {
      case "ImportDeclaration":
        return;
      case "ExportNamedDeclaration":
        if (node.source || node.exportKind === "type") return;
        break;
      case "TSImportEqualsDeclaration":
        declare(node.id, scope);
        break;
      case "TSModuleDeclaration": {
        if (node.declare || node.kind === "global" || !node.body) return;
        const nsName = node.id?.type === "Identifier" ? node.id.name : null;
        if (nsName) declare(node.id, scope);
        // Merged TypeScript namespaces share exported members across blocks.
        const exportScope = nsName
          ? memo(scope.namespaces ??= new Map(), nsName, () => childScope(scope))
          : childScope(scope);
        if (node.body.type === "TSModuleBlock") {
          const blockScope = childScope(exportScope);
          recordStatements(node.body.body);
          for (const stmt of node.body.body) {
            if (stmt.type === "ExportNamedDeclaration" && stmt.declaration) {
              declareNamespaceExport(stmt.declaration, exportScope);
            }
            visit(stmt, blockScope, blockScope, node.body, "body");
          }
        } else {
          visit(node.body, exportScope, exportScope, node, "body");
        }
        return;
      }
      case "Program":
      case "SwitchCase":
        recordStatements(node.body ?? node.consequent);
        break;
      case "Identifier":
      case "JSXIdentifier":
        if (collectSites) {
          names.add(node.name);
          if (imports.has(node.name) && !bindingNodes.has(node) && isReference(node, parent, key)) {
            const memberProp = parent?.type === "MemberExpression" && key === "object" &&
              !parent.computed && !parent.optional ? parent.property.name : null;
            references.push({ node, scope, memberProp });
          }
        }
        break;
      case "CallExpression":
        if (collectSites) calls.push({ node, scope });
        break;
      case "AssignmentExpression":
      case "UpdateExpression":
        writes.push({ target: node.left ?? node.argument, scope });
        break;
      case "VariableDeclaration":
        for (const d of node.declarations) declare(d.id, node.kind === "var" ? varScope : scope);
        break;
      case "FunctionDeclaration":
        declare(node.id, scope);
        // falls through
      case "FunctionExpression":
      case "ArrowFunctionExpression": {
        const hoisted = scope.hoisted || (node.type === "FunctionDeclaration" && scope.moduleEvaluation);
        const earliestExec = hoisted ? null : (scope.moduleEvaluation ? node.start : scope.earliestExec);
        const params = childScope(scope, false, hoisted, earliestExec);
        if (node.type === "FunctionExpression") declare(node.id, params);
        for (const p of node.params) declare(p, params);
        // Default parameters cannot see var declarations in the function body.
        const body = childScope(params);
        forEachChild(node, (child, key) => visit(child, key === "body" ? body : params,
          key === "body" ? body : varScope, node, key));
        return;
      }
      case "TSEnumDeclaration":
        declare(node.id, scope);
        break;
      case "ClassDeclaration":
        declare(node.id, scope);
        // falls through
      case "ClassExpression":
        scope = childScope(scope);
        declare(node.id, scope);
        break;
      case "PropertyDefinition":
      case "AccessorProperty":
        if (node.static) break;
        // Computed keys run at class definition; instance initializers run at construction.
        forEachChild(node, (child, key) => visit(
          child,
          key === "value"
            ? childScope(scope, false, scope.hoisted, scope.hoisted ? null : (scope.moduleEvaluation ? node.start : scope.earliestExec))
            : scope,
          varScope, node, key,
        ));
        return;
      case "BlockStatement":
        recordStatements(node.body);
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
        recordStatements(node.body);
        break;
      case "CatchClause":
        scope = childScope(scope);
        declare(node.param, scope);
        break;
      case "SwitchStatement": {
        const cases = childScope(scope);
        visit(node.discriminant, scope, varScope, node, "discriminant");
        for (const c of node.cases) visit(c, cases, varScope, node, "cases");
        return;
      }
    }
    // Oxc uses the same expression node shape for value and type wrappers.
    forEachChild(node, (child, key) => {
      if (!TRANSPARENT.has(node.type) || key === "expression") visit(child, scope, varScope, node, key);
    });
  }

  // Resolve calls, references and writes after all bindings (including TDZ bindings) are known.
  visit(ast, moduleScope, moduleScope);
  const reassigned = new Set();
  for (const { target, scope } of writes) {
    forEachPatternBinding(target, ({ name }) => {
      if (moduleScope.bindings.has(name) && !isShadowed(name, scope)) reassigned.add(name);
    });
  }
  function fresh(base) {
    let name = base;
    for (let i = 1; names.has(name); i++) name = `${base}$${i}`;
    names.add(name);
    return name;
  }
  return { calls, moduleScope, fresh, statementStarts, reassigned, references: references
    .filter(({ node, scope }) => !isShadowed(node.name, scope))
    .map(({ node, memberProp }) => ({ start: node.start, name: node.name, memberProp }))
    .sort((a, b) => a.start - b.start) };
}

export function importRef(node, scope, imports) {
  node = unwrap(node);
  if (node?.type === "Identifier" && !isShadowed(node.name, scope)) {
    const binding = imports.get(node.name);
    if (binding && binding.imported !== NAMESPACE) return { binding, name: binding.imported };
  }
  if (node?.type === "MemberExpression" && !node.computed && !node.optional) {
    const object = unwrap(node.object);
    if (object.type !== "Identifier" || isShadowed(object.name, scope)) return null;
    const binding = imports.get(object.name);
    if (binding?.imported === NAMESPACE) return { binding, name: node.property.name };
  }
  return null;
}

function collectImports(staticImports) {
  const imports = new Map();
  for (const stmt of staticImports) {
    for (const entry of stmt.entries) {
      if (entry.isType || entry.importName.kind === "Source") continue;
      const imported = entry.importName.kind === "NamespaceObject" ? NAMESPACE
        : entry.importName.kind === "Default" ? "default" : entry.importName.name;
      imports.set(entry.localName.value, { source: stmt.moduleRequest.value, imported });
    }
  }
  return imports;
}

function extractLiteral(outer) {
  const node = unwrap(outer);
  if (node.type === "Literal" && !node.regex) return node.value;
  if (node.type === "UnaryExpression" && (node.operator === "-" || node.operator === "+")) {
    const arg = unwrap(node.argument);
    if (arg.type === "Literal" && typeof arg.value === "number") return node.operator === "-" ? -arg.value : arg.value;
  }
  if (node.type === "TemplateLiteral" && node.expressions.length === 0) return node.quasis[0].value.cooked;
  return undefined;
}

function utilityConst(mod, exported, compiler, dialect) {
  const name = dialect.canonicalName(mod, exported, compiler);
  if (!name) return null;
  if (mod.kind === "lusx/s") return new compiler.planner.LusxSConst(name);
  if (mod.kind === "lusx/c") return new compiler.planner.LusxCConst(name);
  return null;
}

function collectRuntimeDeps(ast) {
  const deps = [];
  const seen = new Set();
  const add = (source) => {
    if (source && !seen.has(source)) {
      seen.add(source);
      deps.push(source);
    }
  };
  for (const stmt of ast.body) {
    if (stmt.type === "ImportDeclaration") {
      if (stmt.importKind === "type") continue;
      if (stmt.specifiers.length > 0 && stmt.specifiers.every((s) => s.importKind === "type")) continue;
      add(stmt.source?.value);
    } else if (stmt.type === "ExportAllDeclaration") {
      if (stmt.exportKind === "type") continue;
      add(stmt.source?.value);
    } else if (stmt.type === "ExportNamedDeclaration") {
      if (!stmt.source || stmt.exportKind === "type") continue;
      if (stmt.specifiers.length > 0 && stmt.specifiers.every((s) => s.exportKind === "type")) continue;
      add(stmt.source.value);
    }
  }
  return deps;
}

async function computePurePrefixEnd(ast, imports, resolveBinding, compiler, dialect, isCyclic) {
  if (await isCyclic()) return -Infinity;
  const declared = new Set(imports.keys());
  const topScope = { parent: null, bindings: declared };
  let end = -Infinity;

  async function isPureExpr(outer) {
    const node = unwrap(outer);
    if (!node) return false;
    if (extractLiteral(node) !== undefined) return true;
    switch (node.type) {
      case "ArrowFunctionExpression":
      case "FunctionExpression":
        return true;
      case "UnaryExpression":
        return (node.operator === "+" || node.operator === "-" || node.operator === "!" ||
          node.operator === "~" || node.operator === "typeof" || node.operator === "void") &&
          await isPureExpr(node.argument);
      case "Identifier":
        return declared.has(node.name);
      case "MemberExpression": {
        if (node.computed || node.optional) return false;
        const ref = importRef(node, topScope, imports);
        if (!ref) return false;
        const mod = (await resolveBinding(ref.binding))?.mod;
        return Boolean(mod && (mod.kind === "lusx/s" || mod.kind === "lusx/c" || mod.kind === "lusx/var"));
      }
      case "CallExpression":
      case "NewExpression": {
        if (node.optional) return false;
        const ref = importRef(node.callee, topScope, imports);
        if (!ref) return false;
        const mod = (await resolveBinding(ref.binding))?.mod;
        if (!mod) return false;
        const name = dialect.canonicalName(mod, ref.name, compiler);
        const isToken = Boolean(dialect.tokenConstructor(mod.kind, name, node.type === "NewExpression", compiler.planner));
        const isColorCall = node.type === "CallExpression" && mod.kind === "lusx/c" &&
          (name === "hex" || name === "oklch" || name === "alpha" || name === "var");
        if (!isToken && !isColorCall) return false;
        for (const arg of node.arguments) {
          if (arg.type === "SpreadElement" || !await isPureExpr(arg)) return false;
        }
        return true;
      }
      default:
        return false;
    }
  }

  for (const stmt of ast.body) {
    if (stmt.type === "ImportDeclaration" || stmt.type === "FunctionDeclaration" ||
        stmt.type === "EmptyStatement" || stmt.type === "ExportAllDeclaration" ||
        TYPE_ONLY.has(stmt.type) || (stmt.type === "TSModuleDeclaration" && stmt.declare) ||
        stmt.directive || (stmt.type === "ExpressionStatement" && typeof stmt.expression?.value === "string")) {
      end = stmt.end;
      continue;
    }
    if (stmt.type === "ExportNamedDeclaration" && (stmt.source || stmt.exportKind === "type" || !stmt.declaration)) {
      end = stmt.end;
      continue;
    }
    const decl = (stmt.type === "ExportNamedDeclaration" || stmt.type === "ExportDefaultDeclaration")
      ? stmt.declaration : stmt;
    if (decl?.type === "FunctionDeclaration" || TYPE_ONLY.has(decl?.type) ||
        (decl?.type === "TSModuleDeclaration" && decl.declare)) {
      end = stmt.end;
      continue;
    }
    if (decl?.type === "VariableDeclaration" && decl.kind === "const") {
      let ok = true;
      for (const d of decl.declarations) {
        if (d.id.type !== "Identifier" || !d.init || !await isPureExpr(d.init)) {
          ok = false;
          break;
        }
        declared.add(d.id.name);
      }
      if (!ok) break;
      end = stmt.end;
      continue;
    }
    if (stmt.type === "ExportDefaultDeclaration" && await isPureExpr(decl)) {
      end = stmt.end;
      continue;
    }
    // Any other statement can invoke a hoisted function before later consts initialize.
    break;
  }
  return end;
}

function createProjector({ imports, consts, moduleScope, resolveBinding, lookupImported, compiler, host, dialect, getPurePrefixEnd, listHelpers }) {
  const { planner, toList } = compiler;
  const values = new Map();
  const active = new Set();
  const matchesHost = (mod) => mod?.root === host.root && mod.mode === host.mode;

  async function lookupLocal(name, before, getter, site) {
    const decl = consts.get(name);
    if (!decl || Boolean(decl.getter) !== getter) return null;
    if (decl.initEnd > before) {
      return site && getter && dialect.rejectMutableArrayConsts
        ? new planner.UnsupportedExpr(site.start, `getter "${name}" is used before initialization`)
        : null;
    }
    // An array initializer is not immutable just because its binding is const.
    if (dialect.rejectMutableArrayConsts && !getter && unwrap(decl.expr).type === "ArrayExpression") return null;
    // Getter bodies execute at the use site; const initializers at their own position.
    const cacheable = !getter || before === Infinity;
    if (cacheable && values.has(decl)) return values.get(decl);
    if (active.has(decl)) return null;
    active.add(decl);
    try {
      const value = await project(decl.expr, moduleScope, null, getter ? before : undefined);
      if (dialect.rejectMutableArrayConsts && !getter && value instanceof planner.LitList) return null;
      if (cacheable) values.set(decl, value);
      return value;
    } finally {
      active.delete(decl);
    }
  }

  async function lookup(ref, resolved, node, scope, getter, before, site) {
    if (ref) {
      return resolved?.path && !resolved.mod && !resolved.external
        ? lookupImported(resolved.path, ref.name, getter) : null;
    }
    if (node.type !== "Identifier" || isShadowed(node.name, scope)) return null;
    const decl = consts.get(node.name);
    if (!decl || Boolean(decl.getter) !== getter) return null;
    const position = before ?? (scope.hoisted ? await getPurePrefixEnd()
      : scope.moduleEvaluation ? node.start : scope.earliestExec);
    return lookupLocal(node.name, position, getter, scope.moduleEvaluation && !scope.hoisted ? site : null);
  }

  async function project(outer, scope, site, before) {
    const node = unwrap(outer);
    const literal = extractLiteral(node);
    if (typeof literal === "string") return new planner.LitString(literal);
    if (typeof literal === "boolean") return new planner.LitBool(literal);
    if (typeof literal === "number") {
      if (!Number.isFinite(literal)) return site ? new planner.UnsupportedExpr(site.start, "expected a finite number") : null;
      return Number.isInteger(literal) ? new planner.LitInt(literal) : new planner.LitFloat(literal);
    }

    const call = node.type === "CallExpression" && !node.optional;
    const init = node.type === "NewExpression";
    const subject = unwrap(call || init ? node.callee : node);
    const ref = importRef(subject, scope, imports);
    const resolved = ref && await resolveBinding(ref.binding);
    const mod = resolved?.mod;
    const projectChild = (child) => project(child, scope, site, before);
    const unsupported = (reason) => site ? new planner.UnsupportedExpr(site.start, reason) : null;

    const listVal = await dialect.projectList({
      node, call, init, ref, resolved, project: projectChild, unsupported, compiler, helpers: listHelpers,
    });
    if (listVal) return listVal;

    if (!call && !init) {
      const constant = (matchesHost(mod) && utilityConst(mod, ref.name, compiler, dialect)) ||
        await lookup(ref, resolved, node, scope, false, before);
      if (constant) return constant;
    } else {
      const args = node.arguments;
      if (call && args.length === 0) {
        const value = await lookup(ref, resolved, subject, scope, true, before, site);
        if (value) return value;
      }
      if (matchesHost(mod)) {
        const name = dialect.canonicalName(mod, ref.name, compiler);
        const token = dialect.tokenConstructor(mod.kind, name, init, planner);
        if (token) {
          if (args.length !== 1 || args[0].type === "SpreadElement") return unsupported(`invalid ${name} arguments`);
          const value = await project(args[0], scope, null, before);
          return value instanceof planner.LitString ? new token(value.value)
            : unsupported(`${name} requires a static string argument`);
        }
        if (call && name && (mod.kind === "lusx/s" || mod.kind === "lusx/c")) {
          if (args.some((arg) => arg.type === "SpreadElement")) return unsupported(`spread arguments to ${mod.kind}.${name}`);
          const projected = [];
          for (const arg of args) {
            const value = await projectChild(arg);
            if (!value) return null;
            projected.push(value);
          }
          const Expr = mod.kind === "lusx/s" ? planner.LusxSCall : planner.LusxCCall;
          return new Expr(name, toList(projected));
        }
      }
    }
    return site ? site.runtime(outer) : null;
  }

  return { project, lookupLocal };
}

function getterExpression(body) {
  if (body?.type !== "BlockStatement") return body;
  const [ret] = body.body;
  return body.body.length === 1 && ret.type === "ReturnStatement" ? ret.argument : null;
}

function scanTopLevelConsts(ast, getReassigned, arrowGetters) {
  let reassigned;
  const consts = new Map();
  for (const stmt of ast.body) {
    const isDefault = stmt.type === "ExportDefaultDeclaration";
    const decl = (isDefault || stmt.type === "ExportNamedDeclaration") ? stmt.declaration : stmt;
    if (!decl) continue;
    if (decl.type === "VariableDeclaration" && decl.kind === "const") {
      for (const d of decl.declarations) {
        if (d.id.type !== "Identifier" || !d.init) continue;
        const init = unwrap(d.init);
        if (arrowGetters && init.type === "ArrowFunctionExpression" && !init.async && init.params.length === 0) {
          const expr = getterExpression(init.body);
          if (expr) consts.set(d.id.name, { expr, initEnd: d.init.end, getter: true });
        } else {
          consts.set(d.id.name, { expr: d.init, initEnd: d.init.end });
        }
      }
    } else if (decl.type === "FunctionDeclaration") {
      if (decl.async || decl.generator || decl.params.length !== 0) continue;
      const expr = getterExpression(decl.body);
      if (!expr || (decl.id && (reassigned ??= getReassigned()).has(decl.id.name))) continue;
      const getter = { expr, initEnd: -Infinity, getter: true };
      if (decl.id) consts.set(decl.id.name, getter);
      if (isDefault) consts.set(DEFAULT_BINDING, getter);
    } else if (isDefault) {
      const init = unwrap(decl);
      if (arrowGetters && init.type === "ArrowFunctionExpression" && !init.async && init.params.length === 0) {
        const expr = getterExpression(init.body);
        if (expr) consts.set(DEFAULT_BINDING, { expr, initEnd: decl.end, getter: true });
      } else {
        consts.set(DEFAULT_BINDING, { expr: decl, initEnd: decl.end });
      }
    }
  }
  return consts;
}

function hasIifeHazard(node) {
  if (node.type === "AwaitExpression" || node.type === "YieldExpression" || node.type === "Super" ||
      (node.type === "Identifier" && node.name === "arguments")) return true;
  let hazard = false;
  forEachChild(node, (child) => { if (!hazard) hazard = hasIifeHazard(child); });
  return hazard;
}

export function createFormatters(catalog) {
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

function emitSite(site, runtimeExprs, slice, fresh, rt, extra, hoisted, dialect) {
  const { plan, target, emission, compiler } = site;
  const { planner, Empty, Some, formatters } = compiler;
  const { needs_iife, static_slots, eval_steps, inline_classes, slot_order } = plan;
  const statements = needs_iife ? [] : null;
  const targetName = target && (needs_iife ? fresh("_t") : slice(target));
  if (target && needs_iife) statements.push(`const ${targetName} = ${slice(target)};`);

  function operand(op) {
    if (op instanceof planner.OpExpr) return slice(runtimeExprs[op.expr_id]);
    if (op instanceof planner.OpColorAlpha) return `${rt}.__fmt_color_alpha(${operand(op.color)}, ${operand(op.alpha)})`;
    if (planner.OpColorOklch && op instanceof planner.OpColorOklch) {
      return `${rt}.__fmt_oklch(${operand(op.l)}, ${operand(op.ch)}, ${operand(op.h)})`;
    }
    if (op instanceof planner.OpString) return JSON.stringify(op.value);
    if (op instanceof planner.OpInt || op instanceof planner.OpFloat) return Object.is(op.value, -0) ? "-0" : String(op.value);
    throw new Error("Unknown lusx dynamic operand");
  }

  const dyns = [];
  const sortInline = emission !== "style" && rt && dialect.shouldSortInlineSlots?.(site, eval_steps, slot_order);
  const pairsBySlot = sortInline ? new Map() : null;
  const formatParams = pairsBySlot && !needs_iife ? [] : null;
  const formatArgs = formatParams && [];
  let deadCount = 0;
  let valCount = 0;
  for (const { eval_expr_ids, fmt, operands, surviving_targets } of eval_steps) {
    if (surviving_targets instanceof Empty) {
      if (needs_iife) {
        if (dialect.validateDeadEvalSteps) {
          const formatter = formatters.get(fmt.constructor);
          if (!formatter) throw new Error("Unknown lusx runtime formatter");
          // Evaluate and validate overwritten utilities in source order; discard only the dead slot write.
          statements.push(`${rt}.${formatter}(${Array.from(operands, operand).join(", ")});`);
        } else {
          for (const id of eval_expr_ids) {
            statements.push(`const ${fresh(`_e${deadCount++}`)} = ${slice(runtimeExprs[id])};`);
          }
        }
      }
      continue;
    }
    const formatter = formatters.get(fmt.constructor);
    if (!formatter) throw new Error("Unknown lusx runtime formatter");
    const rawValue = `${rt}.${formatter}(${Array.from(operands, operand).join(", ")})`;
    let value = rawValue;
    if (needs_iife) {
      // Evaluate and validate each surviving step in source order before later operands execute.
      const temp = fresh(`_v${valCount++}`);
      statements.push(`const ${temp} = ${rawValue};`);
      value = temp;
    }
    if (emission === "style") {
      if (surviving_targets.hasLength(1)) {
        const { slot_key, cls, var_name } = surviving_targets.head;
        dyns.push(`[${JSON.stringify(slot_key)}, ${JSON.stringify(cls)}, ${JSON.stringify(var_name)}, ${value}]`);
      } else {
        const specs = Array.from(surviving_targets, (t) => [t.slot_key, t.cls, t.var_name]);
        dyns.push(`${rt}.__dm(${JSON.stringify(specs)}, ${value})`);
      }
    } else if (pairsBySlot) {
      let ref = value;
      if (!needs_iife) {
        ref = fresh(`_v${valCount++}`);
        formatParams.push(ref);
        formatArgs.push(rawValue);
      }
      for (const t of surviving_targets) pairsBySlot.set(t.slot_key, `[${JSON.stringify(t.var_name)}, ${ref}]`);
    } else {
      const names = surviving_targets.hasLength(1)
        ? surviving_targets.head.var_name
        : Array.from(surviving_targets, (t) => t.var_name);
      dyns.push(`[${JSON.stringify(names)}, ${value}]`);
    }
  }
  if (pairsBySlot?.size) {
    for (const key of slot_order) if (pairsBySlot.has(key)) dyns.push(pairsBySlot.get(key));
  }

  let body;
  if (emission === "style") {
    const name = fresh(`$lusx_${hoisted.length}`);
    const slots = Object.create(null);
    if (dyns.length && slot_order) for (const key of slot_order) slots[key] = null;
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
    const empty = inline_classes instanceof Empty;
    const classes = empty ? '""' : JSON.stringify(inline_classes.toArray().join(" "));
    body = dialect.emitInlineBody({ site, targetName, empty, classes, dyns, rt, extra, needs_iife });
  }
  if (formatParams?.length) body = `((${formatParams.join(", ")}) => ${body})(${formatArgs.join(", ")})`;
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

export function recordMemberAccess(usedMemberProps, name, memberProp) {
  if (!usedMemberProps) return;
  if (!memberProp) {
    usedMemberProps.set(name, null);
    return;
  }
  const existing = usedMemberProps.get(name);
  if (existing === null) return;
  if (existing) existing.add(memberProp);
  else usedMemberProps.set(name, new Set([memberProp]));
}

export function mergeMemberAccesses(target, source) {
  if (!target || !source) return;
  for (const [name, props] of source) {
    if (props === null) target.set(name, null);
    else for (const prop of props) recordMemberAccess(target, name, prop);
  }
}

export function retainReferences(references, start, end, used, usedMemberProps) {
  let lo = 0;
  let hi = references.length;
  while (lo < hi) {
    const mid = (lo + hi) >>> 1;
    if (references[mid].start < start) lo = mid + 1;
    else hi = mid;
  }
  for (; lo < references.length && references[lo].start < end; lo++) {
    const ref = references[lo];
    used.add(ref.name);
    recordMemberAccess(usedMemberProps, ref.name, ref.memberProp);
  }
}

function sliceExpression(code, expr, edits, references, used, usedMemberProps) {
  let start = expr.start;
  let text = "";
  for (const edit of edits) {
    if (edit.start < start) continue;
    if (edit.end > expr.end) break;
    text += code.slice(start, edit.start) + edit.text;
    retainReferences(references, start, edit.start, used, usedMemberProps);
    for (const name of edit.used) used.add(name);
    mergeMemberAccesses(usedMemberProps, edit.usedMemberProps);
    start = edit.end;
  }
  text += code.slice(start, expr.end);
  retainReferences(references, start, expr.end, used, usedMemberProps);
  return expr.type === "SequenceExpression" ? `(${text})` : text;
}

function injectionPoint(ast, code) {
  const hashbangEnd = code.startsWith("#!") ? code.indexOf("\n") + 1 : 0;
  let prologueEnd = hashbangEnd || 0;
  let lastImportEnd = prologueEnd;
  let firstExecutable;
  let inPrologue = true;
  for (const stmt of ast.body) {
    if (inPrologue && (stmt.directive || (stmt.type === "ExpressionStatement" &&
        typeof stmt.expression.value === "string" && /['"]/.test(code[stmt.start])))) {
      prologueEnd = stmt.end;
      continue;
    }
    inPrologue = false;
    if (stmt.type === "ImportDeclaration") lastImportEnd = stmt.end;
    else firstExecutable ??= stmt.start;
  }
  return Math.max(prologueEnd, Math.min(lastImportEnd, firstExecutable ?? lastImportEnd));
}

export function renderCss(entries) {
  let compiler;
  const rules = [];
  for (const entry of entries) {
    compiler ??= entry.compiler;
    for (const list of entry.ruleLists) for (const rule of list) rules.push(rule);
  }
  return compiler ? compiler.planner.render_css(compiler.toList(rules)) : "";
}

export function renderBundleCss(moduleRules, bundle) {
  const included = new Map();
  for (const chunk of Object.values(bundle)) {
    if (chunk.type !== "chunk") continue;
    for (const [id, mod] of Object.entries(chunk.modules)) {
      const entry = moduleRules.get(id);
      if (entry && mod.renderedLength > 0) included.set(id, entry);
    }
  }
  return renderCss(included.values());
}

export function createLusxEngine({ parseSync, createMagicString, dialect, options = {} }) {
  const languages = dialect.languages ?? DEFAULT_LANGUAGES;
  const resolutionCache = new Map();
  const realPaths = new Map();
  const classifications = new Map();
  const moduleCache = new Map();

  function compilerConfig(planner, catalog) {
    const mode = options.darkMode;
    const darkMode = mode === "class" ? planner.dark_class()
      : mode?.selector ? planner.dark_selector(mode.selector) : planner.dark_media();
    return { planner, darkMode, formatters: createFormatters(catalog) };
  }

  function resetScanCaches() {
    for (const cache of [resolutionCache, realPaths, classifications, moduleCache]) cache.clear();
    dialect.resetCaches?.();
  }

  function watchChange() {
    dialect.watchChange?.();
    resetScanCaches();
  }

  function physicalPath(path) {
    return memo(realPaths, path, () => realpath(path).catch(() => resolvePath(path)));
  }

  const dialectHelpers = { isFile, readFile, physicalPath };

  function classifyModule(id) {
    const path = stripQuery(id);
    return memo(classifications, path, () => dialect.classifyModule(path, dialectHelpers));
  }

  function resolveImportWithMeta(ctx, id, spec) {
    return memo(memo(resolutionCache, id, () => new Map()), spec, async () => {
      const res = await ctx.resolve(spec, id);
      if (!res) return null;
      if (!res.external && isAbsolute(res.id)) return { path: res.id, external: false };
      if (res.external && dialect.resolveExternal) {
        const resolved = await dialect.resolveExternal(id, spec, res.id, dialectHelpers);
        return { path: resolved, external: true };
      }
      return res.external ? { path: null, external: true } : null;
    });
  }

  async function resolveImport(ctx, id, spec) {
    const res = await resolveImportWithMeta(ctx, id, spec);
    return res && !res.external ? res.path : null;
  }

  async function resolveBinding(ctx, id, { source }) {
    const res = await resolveImportWithMeta(ctx, id, source);
    if (!res) return null;
    const mod = res.path && scriptPath(res.path, languages) ? await classifyModule(res.path) : null;
    if (res.external) return { path: mod ? res.path : null, mod, external: true };
    return res.path ? { path: res.path, mod, external: false } : null;
  }

  function parse(path, code) {
    return parseSync(path, code, { sourceType: "module", preserveParens: false, lang: languages.get(extname(path)) ?? "js" });
  }

  function readModule(id) {
    return memo(moduleCache, id, async () => {
      // Do not fold from disk when a query/hash variant may be transformed by another loader.
      if (id !== stripQuery(id)) return null;
      const path = scriptPath(id, languages) ?? (extname(id) === "" ? id : null);
      if (!path) return null;
      const src = await readFile(path, "utf8").catch(() => null);
      if (src === null) return null;
      const parsed = parse(path, src);
      if (parsed.errors.length > 0) return null;
      const { staticImports, staticExports } = parsed.module;
      const imports = collectImports(staticImports);
      const deps = collectRuntimeDeps(parsed.program);
      const explicit = new Map();
      const stars = new Set();
      for (const stmt of staticExports) {
        for (const entry of stmt.entries) {
          if (entry.isType) continue;
          const source = entry.moduleRequest?.value;
          if (entry.importName.kind === "AllButDefault") {
            if (source) stars.add(source);
            continue;
          }
          if (entry.exportName.kind === "None") continue;
          const exported = entry.exportName.kind === "Default" ? "default" : entry.exportName.name;
          const name = source
            ? (entry.importName.kind === "All" ? NAMESPACE : entry.importName.name)
            : (entry.localName.kind === "Name" ? entry.localName.name : DEFAULT_BINDING);
          explicit.set(exported, { source, name });
        }
      }
      const getReassigned = () => indexScopes(parsed.program, imports, false).reassigned;
      let consts;
      return {
        ast: parsed.program, imports, deps, explicit, stars,
        consts: () => consts ??= scanTopLevelConsts(parsed.program, getReassigned, Boolean(dialect.arrowGetters)),
      };
    });
  }

  async function canReach(ctx, startId, targetId, used) {
    const targetPath = stripQuery(targetId.startsWith("\0") ? targetId.slice(1) : targetId);
    const targetPhys = targetId.startsWith("\0") ? targetId : await physicalPath(targetPath);
    const visited = new Set();
    async function dfs(currentId) {
      const currentPath = stripQuery(currentId);
      const currentPhys = currentId.startsWith("\0") ? currentId : await physicalPath(currentPath);
      if (currentPhys === targetPhys) return true;
      if (visited.has(currentPhys)) return false;
      visited.add(currentPhys);
      const mod = scriptPath(currentId, languages) && await classifyModule(currentId);
      if (mod) return false;
      if (posix(currentPhys).includes("/node_modules/")) return false;
      // Query-qualified local modules have unknown semantics; assume a cycle is possible.
      if (currentId !== currentPath) return true;
      if (!scriptPath(currentId, languages) && extname(currentPath) !== "") return false;
      used?.add(currentPath);
      const parsed = await readModule(currentId);
      if (!parsed) return true;
      for (const spec of parsed.deps) {
        const dep = await resolveImport(ctx, currentId, spec);
        if (!dep) continue;
        if (await dfs(dep)) return true;
      }
      return false;
    }
    return dfs(startId);
  }

  // Resolve bindings before values: different star paths can reach the same
  // binding, and even an unsupported value can make a star export ambiguous.
  async function resolveExport(ctx, id, name, used, activeStack = new Map(), allowedNodeModules = null) {
    const active = memo(activeStack, id, () => new Set());
    if (active.has(name)) return null;
    active.add(name);
    try {
      const path = stripQuery(id);
      const mod = scriptPath(id, languages) && await classifyModule(id);
      if (mod && dialect.isOpaqueBarrel?.(mod)) {
        // Read this package's export table, not the implementation behind it.
        const entry = await readModule(path);
        return entry ? (entry.explicit.has(name) ? { id: path, name } : null) : AMBIGUOUS;
      }
      if (id !== path) return AMBIGUOUS;
      if (!allowedNodeModules?.has(id) && posix(await physicalPath(path)).includes("/node_modules/")) return AMBIGUOUS;
      used.add(path);
      const module = await readModule(id);
      if (!module) return AMBIGUOUS;
      const entry = module.explicit.get(name);
      if (entry) {
        const imported = module.imports.get(entry.name);
        const source = entry.source ?? imported?.source;
        if (!source) return { id, name: entry.name };
        const res = await resolveImportWithMeta(ctx, id, source);
        const dep = res && (!res.external ? res.path
          : (res.path && await classifyModule(res.path) ? res.path : null));
        if (!dep) return null;
        const importedName = entry.source ? entry.name : imported.imported;
        return importedName === NAMESPACE ? { id: dep, name: NAMESPACE }
          : await resolveExport(ctx, dep, importedName, used, activeStack, allowedNodeModules);
      }
      if (name === "default") return null;
      let found = null;
      for (const source of module.stars) {
        const res = await resolveImportWithMeta(ctx, id, source);
        const dep = res && (!res.external ? res.path
          : (res.path && await classifyModule(res.path) ? res.path : null));
        if (!dep) return AMBIGUOUS;
        const candidate = await resolveExport(ctx, dep, name, used, activeStack, allowedNodeModules);
        if (candidate === AMBIGUOUS) return AMBIGUOUS;
        if (!candidate) continue;
        if (found && (found.id !== candidate.id || found.name !== candidate.name)) return AMBIGUOUS;
        found = candidate;
      }
      return found;
    } finally {
      active.delete(name);
    }
  }

  function moduleProjector(ctx, ownerId, ownerAst, ownerDeps, imports, consts, moduleScope, host, compiler, watch, usedDependencies, findBinding) {
    const readers = new Map();
    const exports = new Map();
    const reachCache = new Map();
    const purePrefixCache = new Map();
    const listHelpers = { ctx, resolveImport, resolveExport, watch };

    function checkCycle(fromId, targetId) {
      return memo(memo(reachCache, fromId, () => new Map()), targetId,
        () => canReach(ctx, fromId, targetId, usedDependencies));
    }

    async function hasIncomingCycle(id, deps) {
      for (const spec of deps) {
        const dep = await resolveImport(ctx, id, spec);
        if (!dep) continue;
        if (await checkCycle(dep, id)) return true;
      }
      return false;
    }

    function projector(id, ast, deps, imports, consts, moduleScope) {
      const bindResolver = id === ownerId ? findBinding : (binding) => resolveBinding(ctx, id, binding);
      const getPurePrefixEnd = () => memo(purePrefixCache, id,
        () => computePurePrefixEnd(ast, imports, bindResolver, compiler, dialect, () => hasIncomingCycle(id, deps)));

      async function lookupImported(path, name, getter) {
        const binding = await memo(memo(exports, path, () => new Map()), name,
          () => resolveExport(ctx, path, name, usedDependencies));
        if (!binding || binding === AMBIGUOUS || binding.name === NAMESPACE || binding.id === id) return null;
        const mod = await classifyModule(binding.id);
        if (mod?.root === host.root && mod.mode === host.mode) return getter ? null : utilityConst(mod, binding.name, compiler, dialect);
        if (mod) return null;
        const cyclic = await checkCycle(binding.id, id);
        const reader = await memo(readers, binding.id, async () => {
          const remote = await readModule(binding.id);
          return remote && projector(binding.id, remote.ast, remote.deps, remote.imports, remote.consts(),
            { parent: null, moduleEvaluation: true, hoisted: false, earliestExec: null });
        });
        // Across an ESM cycle, binding.id may not have evaluated its top-level consts yet.
        return reader?.lookupLocal(binding.name, cyclic ? -Infinity : Infinity, getter);
      }

      return createProjector({
        imports, consts, moduleScope, host, compiler, dialect, lookupImported,
        resolveBinding: bindResolver, getPurePrefixEnd, listHelpers,
      });
    }
    return projector(ownerId, ownerAst, ownerDeps, imports, consts, moduleScope);
  }

  async function transform(ctx, code, moduleId) {
    const virtual = moduleId?.startsWith("\0");
    const legacyVirtual = virtual && Boolean(dialect.allowLegacyVirtualMjs) && extname(stripQuery(moduleId)) === ".mjs";
    const filePath = scriptPath(legacyVirtual ? moduleId.slice(1) : moduleId, languages);
    if (!filePath) return null;
    if (isAbsolute(filePath) && dialect.shouldSkipFile) {
      if (await dialect.shouldSkipFile(filePath, { ...dialectHelpers, classifyModule })) return null;
    }

    const parsed = parse(filePath, code);
    const hasValueReExports = parsed.module.staticExports.some((s) =>
      s.entries.some((e) => e.moduleRequest && !e.isType));
    if (parsed.errors.length > 0 || (parsed.module.staticImports.length === 0 && !hasValueReExports)) return null;
    const ast = parsed.program;
    const bindings = collectImports(parsed.module.staticImports);
    const { calls, moduleScope, fresh, statementStarts, reassigned, references } = bindings.size > 0
      ? indexScopes(ast, bindings)
      : { calls: [], moduleScope: null, fresh: null, statementStarts: null, reassigned: null, references: [] };
    const sites = [];
    const groups = new Map();
    const resolved = new Map();
    const findBinding = (binding) => memo(resolved, binding.source, () => resolveBinding(ctx, moduleId, binding));

    for (const { node, scope } of calls) {
      const ref = importRef(node.callee, scope, bindings);
      if (!ref || !dialect.callSites.has(ref.name)) continue;
      const bound = await findBinding(ref.binding);
      const mod = bound?.mod;
      if (!mod && bound?.external && !legacyVirtual && dialect.onUnresolvedExternalCall) {
        dialect.onUnresolvedExternalCall(ctx, ref, node, options);
        continue;
      }
      const call = mod?.kind === "lusx" && dialect.callSites.get(ref.name);
      if (!call) continue;
      const site = { ...call, id: sites.length, node, scope, host: mod, children: [] };
      sites.push(site);
      memo(groups, mod, () => []).push(site);
    }

    const rewriteHelpers = {
      ctx, moduleId, filePath, ast, code, references, resolved, findBinding,
      classifyModule, isFile, toPosixRelativeImport,
    };

    if (sites.length === 0) {
      if (legacyVirtual || !dialect.rewriteZeroSiteModule) return null;
      const ms = createMagicString(code);
      const changed = await dialect.rewriteZeroSiteModule({ ...rewriteHelpers, ms });
      if (!changed) return null;
      return {
        result: { code: ms.toString(), map: ms.generateMap({ source: filePath, hires: true }) },
        rules: null,
        usedDependencies: new Set(),
      };
    }

    const watched = new Set();
    const usedDependencies = new Set();
    const ownerDeps = collectRuntimeDeps(ast);
    const watch = (paths) => {
      for (const path of paths) {
        if (watched.has(path)) continue;
        watched.add(path);
        ctx.addWatchFile?.(path);
      }
    };
    const localConsts = scanTopLevelConsts(ast, () => reassigned, Boolean(dialect.arrowGetters));
    const runtimeExprs = [];
    const ruleLists = [];
    let ruleCompiler;
    let hasPlans = false;
    for (const [host, rootSites] of groups) {
      const compiler = await dialect.loadCompiler(host, compilerConfig);
      watch(compiler.watched);
      const { planner, darkMode, toList, Empty } = compiler;
      const { project } = moduleProjector(ctx, moduleId, ast, ownerDeps, bindings, localConsts, moduleScope, host, compiler,
        watch, usedDependencies, findBinding);
      function runtime(node) {
        const id = runtimeExprs.length;
        runtimeExprs.push(node);
        return new planner.RuntimeExpr(id, hasIifeHazard(node));
      }
      const inputs = [];
      for (const site of rootSites) {
        const { node, scope, kind, arity, emission } = site;
        const { start, arguments: args } = node;
        const callKind = planner[kind];
        const unsupported = (reason) => new planner.UnsupportedExpr(start, reason);
        const target = emission === "targetInline" ? args[0] : null;
        let decls;
        if (node.optional || args.length !== arity || args.some((arg) => arg.type === "SpreadElement")) {
          decls = unsupported("unsupported argument list");
        } else if (dialect.prepareCallSite) {
          decls = await dialect.prepareCallSite(ctx, moduleId, site, { resolveImport, unsupported });
        }
        site.target = target;
        decls ??= await project(args[arity - 1], scope, { start, runtime });
        inputs.push(new planner.CallSiteInput(site.id, callKind, start, !!target && hasIifeHazard(target), decls));
      }
      const plan = planner.plan_module(toList(inputs), darkMode);
      const policy = options.onUnsupported ?? dialect.defaultOnUnsupported;
      for (const diag of plan.diagnostics) {
        if (policy === "error") ctx.error(diag.message, diag.start);
        else ctx.warn(diag.message, diag.start);
      }
      for (const sitePlan of plan.sites) {
        Object.assign(sites[sitePlan.site_id], { plan: sitePlan, compiler });
        hasPlans = true;
      }
      if (!(plan.rules instanceof Empty)) {
        ruleCompiler ??= compiler;
        ruleLists.push(plan.rules);
      }
    }
    watch(usedDependencies);
    if (!hasPlans) return { result: null, rules: null, usedDependencies };

    const ms = createMagicString(code);
    const imports = new Map();
    const hoisted = [];
    const hostState = dialect.prepareHosts
      ? await dialect.prepareHosts(ctx, moduleId, filePath, groups.keys(), { classifyModule, isFile, toPosixRelativeImport })
      : null;
    const helperImport = (spec, base) => memo(imports, spec, () => fresh(base));
    const rewriteSite = (site) => {
      const edits = site.children.flatMap(rewriteSite);
      const { plan, node, compiler } = site;
      if (!plan) return edits;
      const { Empty } = compiler;
      let dynamic = false;
      for (const step of plan.eval_steps) {
        if (!(step.surviving_targets instanceof Empty)) {
          dynamic = true;
          break;
        }
      }
      const hasEvalSteps = !(plan.eval_steps instanceof Empty);
      const { rt, extra } = dialect.resolveSiteHelpers(site, {
        dynamic, hasEvalSteps, filePath, hostState, helperImport, toPosixRelativeImport,
      });
      const { start, end } = node;
      const used = new Set();
      const usedMemberProps = new Map();
      let text = emitSite(site, runtimeExprs,
        (expr) => sliceExpression(code, expr, edits, references, used, usedMemberProps),
        fresh, rt, extra, hoisted, dialect);
      if (text.startsWith("(") && statementStarts.has(start)) text = ";" + text;
      return [{ start, end, text, used, usedMemberProps }];
    };

    const edits = nestCallSites(sites).flatMap(rewriteSite);
    for (const { start, end, text } of edits) ms.overwrite(start, end, text);
    if (dialect.rewriteModuleImports) {
      await dialect.rewriteModuleImports({ ...rewriteHelpers, ms, edits });
    }
    if (imports.size || hoisted.length) {
      const lines = Array.from(imports, ([spec, name]) =>
        `import * as ${name} from ${JSON.stringify(spec)};`);
      ms.appendRight(injectionPoint(ast, code), `\n${lines.concat(hoisted).join("\n")}\n`);
    }
    return {
      result: { code: ms.toString(), map: ms.generateMap({ source: filePath, hires: true }) },
      rules: ruleCompiler ? { compiler: ruleCompiler, ruleLists } : null,
      usedDependencies,
    };
  }

  return { transform, resetScanCaches, watchChange };
}
