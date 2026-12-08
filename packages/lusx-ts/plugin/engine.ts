import { readFile, realpath, stat } from "node:fs/promises";
import { dirname, extname, isAbsolute, relative, resolve as resolvePath } from "node:path";
import type {
  CallKind,
  CallSiteInput,
  DarkMode,
  DynOperand,
  EvalStep,
  ExprNode,
  FmtKind,
  ModulePlan,
  RuleMeta,
  SitePlan,
} from "../src/compiler/ir.ts";
import type { LusxDarkMode } from "../src/types.d.ts";

export interface CallSiteSpec {
  readonly kind: CallKind;
  readonly arity: number;
  readonly emission: "style" | "targetInline" | "objectInline";
  readonly submodule?: string;
  readonly propKind?: "props" | "attrs";
}

export const STYLE_CALL: CallSiteSpec = { kind: "style", arity: 1, emission: "style" };
export const DEFAULT_LANGUAGES: ReadonlyMap<string, "js" | "ts" | "tsx"> = new Map([
  [".js", "js"],
  [".mjs", "js"],
  [".ts", "ts"],
  [".mts", "ts"],
  [".tsx", "tsx"],
]);

const TYPE_ONLY = new Set([
  "TSInterfaceDeclaration",
  "TSTypeAliasDeclaration",
  "TSDeclareFunction",
  "TSTypeAnnotation",
  "TSTypeParameterDeclaration",
  "TSTypeParameterInstantiation",
]);

const TRANSPARENT = new Set([
  "TSAsExpression",
  "TSSatisfiesExpression",
  "TSTypeAssertion",
  "TSNonNullExpression",
  "ParenthesizedExpression",
]);

const FORMATTER_MAP: Readonly<Partial<Record<FmtKind, string>>> = {
  space: "__fmt_space",
  px: "__fmt_px",
  rem: "__fmt_rem",
  pct: "__fmt_pct",
  frac: "__fmt_frac",
  raw: "__fmt_raw",
  int: "__fmt_int",
  ms: "__fmt_ms",
  color: "__fmt_color",
  opacity: "__fmt_opacity",
  grid: "__fmt_grid",
  span: "__fmt_span",
  content: "__fmt_content",
};

export const DEFAULT_BINDING = Symbol("default");
export const NAMESPACE = Symbol("namespace");
export const AMBIGUOUS = Symbol("ambiguous export");

export type AstNode = Record<string, any> & {
  type: string;
  start: number;
  end: number;
};

export interface Scope {
  parent: Scope | null;
  bindings: Set<string>;
  moduleEvaluation: boolean;
  hoisted: boolean;
  earliestExec: number | null;
  namespaces?: Map<string, Scope>;
}

export interface ImportBinding {
  readonly source: string;
  readonly imported: string | typeof NAMESPACE;
}

export interface ImportRef {
  readonly binding: ImportBinding;
  readonly name: string;
}

export interface ClassifiedModule {
  readonly mode: "ts" | "gleam";
  readonly root: string;
  readonly kind: string;
}

export interface ResolvedBinding {
  readonly path: string | null;
  readonly mod: ClassifiedModule | null;
  readonly external: boolean;
}

export interface ReferenceRecord {
  readonly start: number;
  readonly name: string;
  readonly memberProp: string | null;
}

export interface SiteEdit {
  readonly start: number;
  readonly end: number;
  readonly text: string;
  readonly used: Set<string>;
  readonly usedMemberProps: Map<string, Set<string> | null>;
}

export interface MagicStringLike {
  overwrite(start: number, end: number, content: string): unknown;
  remove(start: number, end: number): unknown;
  appendRight(index: number, content: string): unknown;
  toString(): string;
  generateMap(options?: { source?: string; hires?: boolean }): any;
}

export interface ParseResultLike {
  readonly errors: readonly unknown[];
  readonly program: AstNode;
  readonly module: {
    readonly staticImports: readonly any[];
    readonly staticExports: readonly any[];
  };
}

export type ParseSyncFn = (
  filename: string,
  sourceText: string,
  options?: Record<string, unknown>,
) => ParseResultLike;

export interface PluginContextLike {
  resolve(source: string, importer?: string): Promise<{ id: string; external?: boolean } | null>;
  warn(message: any, pos?: number): void;
  error(message: any, pos?: number): void;
  addWatchFile?(id: string): void;
}

export interface CompilerPlannerApi {
  readonly planModule: (sites: readonly CallSiteInput[], darkMode: DarkMode) => ModulePlan;
  readonly renderCss: (rules: Iterable<RuleMeta>) => string;
  readonly darkMedia: () => DarkMode;
  readonly darkClass: () => DarkMode;
  readonly darkSelector: (selector: string) => DarkMode;
}

export interface LoadedCompiler {
  readonly planner: CompilerPlannerApi;
  readonly darkMode: DarkMode;
  readonly watched: readonly string[];
  readonly JS_S_TO_CANONICAL?: Readonly<Record<string, string | undefined>>;
  readonly JS_C_TO_CANONICAL?: Readonly<Record<string, string | undefined>>;
  readonly JS_VAR_TO_CANONICAL?: Readonly<Record<string, string | undefined>>;
}

export interface DialectHelpers {
  readonly isFile: (path: string) => Promise<boolean>;
  readonly readFile: typeof readFile;
  readonly physicalPath: (path: string) => Promise<string>;
}

export interface TrackedSite extends CallSiteSpec {
  readonly id: number;
  readonly node: AstNode;
  readonly scope: Scope;
  readonly host: ClassifiedModule;
  readonly children: TrackedSite[];
  target?: AstNode | null;
  lui?: string;
  plan?: SitePlan;
  compiler?: LoadedCompiler;
}

export interface ModuleRuleEntry {
  readonly compiler: LoadedCompiler;
  readonly ruleLists: readonly (readonly RuleMeta[])[];
}

export interface EngineOptions {
  readonly darkMode?: LusxDarkMode;
  readonly onUnsupported?: "warn" | "error";
}

export type CompilerConfigFn = (planner: CompilerPlannerApi) => {
  readonly planner: CompilerPlannerApi;
  readonly darkMode: DarkMode;
};

export interface ProjectListArgs {
  readonly node: AstNode;
  readonly call: boolean;
  readonly init: boolean;
  readonly ref: ImportRef | null;
  readonly resolved: ResolvedBinding | null;
  readonly project: (child: AstNode) => Promise<ExprNode | null>;
  readonly unsupported: (reason: string) => ExprNode | null;
  readonly helpers: {
    readonly ctx: PluginContextLike;
    readonly resolveImport: (
      ctx: PluginContextLike,
      id: string,
      spec: string,
    ) => Promise<string | null>;
    readonly resolveExport: (
      ctx: PluginContextLike,
      id: string,
      name: string,
      used: Set<string>,
      activeStack?: Map<string, Set<string>>,
      allowedNodeModules?: Set<string> | null,
    ) => Promise<
      | { id: string; name: string | typeof NAMESPACE | typeof DEFAULT_BINDING }
      | typeof AMBIGUOUS
      | null
    >;
    readonly watch: (paths: Iterable<string>) => void;
  };
}

export interface RewriteHelpers {
  readonly ctx: PluginContextLike;
  readonly moduleId: string;
  readonly filePath: string;
  readonly ast: AstNode;
  readonly code: string;
  readonly references: readonly ReferenceRecord[];
  readonly resolved: Map<string, Promise<ResolvedBinding | null>>;
  readonly findBinding: (binding: { readonly source: string }) => Promise<ResolvedBinding | null>;
  readonly classifyModule: (id: string) => Promise<ClassifiedModule | null>;
  readonly isFile: (path: string) => Promise<boolean>;
  readonly toPosixRelativeImport: (fromFile: string, toFile: string) => string;
  readonly ms: MagicStringLike;
}

export interface LusxDialect {
  readonly mode: "ts" | "gleam";
  readonly languages?: ReadonlyMap<string, "js" | "ts" | "tsx">;
  readonly callSites: ReadonlyMap<string, CallSiteSpec>;
  readonly defaultOnUnsupported: "warn" | "error";
  readonly arrowGetters: boolean;
  readonly rejectMutableArrayConsts: boolean;
  readonly validateDeadEvalSteps: boolean;
  readonly allowLegacyVirtualMjs: boolean;
  resetCaches?(): void;
  watchChange?(): void;
  classifyModule(path: string, helpers: DialectHelpers): Promise<ClassifiedModule | null>;
  shouldSkipFile?(
    filePath: string,
    helpers: DialectHelpers & { classifyModule: (id: string) => Promise<ClassifiedModule | null> },
  ): Promise<boolean>;
  isOpaqueBarrel?(mod: ClassifiedModule): boolean;
  resolveExternal?(
    id: string,
    spec: string,
    resolvedId: string | undefined,
    helpers: DialectHelpers,
  ): Promise<string | null>;
  onUnresolvedExternalCall?(
    ctx: PluginContextLike,
    ref: ImportRef,
    node: AstNode,
    options: EngineOptions,
  ): void;
  loadCompiler(host: ClassifiedModule, compilerConfig: CompilerConfigFn): Promise<LoadedCompiler>;
  canonicalName(mod: ClassifiedModule, name: string, compiler: LoadedCompiler): string | undefined;
  tokenConstructor(
    kind: string,
    name: string | undefined,
    init: boolean,
  ): "color_var" | "len_var" | null;
  projectList(args: ProjectListArgs): Promise<ExprNode | null>;
  prepareCallSite?(
    ctx: PluginContextLike,
    moduleId: string,
    site: TrackedSite,
    helpers: {
      resolveImport: (ctx: PluginContextLike, id: string, spec: string) => Promise<string | null>;
      unsupported: (reason: string) => ExprNode;
    },
  ): Promise<ExprNode | null>;
  shouldSortInlineSlots?(
    site: TrackedSite,
    evalSteps: readonly EvalStep[],
    slotOrder: readonly string[],
  ): boolean;
  prepareHosts?(
    ctx: PluginContextLike,
    moduleId: string,
    filePath: string,
    hosts: Iterable<ClassifiedModule>,
    helpers: {
      classifyModule: (id: string) => Promise<ClassifiedModule | null>;
      isFile: (path: string) => Promise<boolean>;
      toPosixRelativeImport: (fromFile: string, toFile: string) => string;
    },
  ): Promise<unknown>;
  resolveSiteHelpers(
    site: TrackedSite,
    args: {
      dynamic: boolean;
      hasEvalSteps: boolean;
      filePath: string;
      hostState: any;
      helperImport: (spec: string, base: string) => string;
      toPosixRelativeImport: (fromFile: string, toFile: string) => string;
    },
  ): { rt: string | null; extra: string | null };
  emitInlineBody(args: {
    site: TrackedSite;
    targetName: string | null;
    empty: boolean;
    classes: string;
    dyns: readonly string[];
    rt: string | null;
    extra: string | null;
    needsIife: boolean;
  }): string;
  rewriteZeroSiteModule?(args: RewriteHelpers): Promise<boolean>;
  rewriteModuleImports?(args: RewriteHelpers & { edits: readonly SiteEdit[] }): Promise<void>;
}

export function memo<K, V>(map: Map<K, V>, key: K, create: () => V): V {
  if (!map.has(key)) map.set(key, create());
  return map.get(key)!;
}

export async function isFile(path: string): Promise<boolean> {
  return (await stat(path).catch(() => null))?.isFile() === true;
}

export function stripQuery(id: string): string {
  return id.split(/[?#]/, 1)[0];
}

export function scriptPath(
  id: string | undefined,
  languages: ReadonlyMap<string, "js" | "ts" | "tsx"> = DEFAULT_LANGUAGES,
): string | null {
  if (
    !id ||
    id.startsWith("\0") ||
    /[?&](raw|url|worker|sharedworker|inline)(?:&|$)/.test(id.split("#", 1)[0])
  ) {
    return null;
  }
  const path = stripQuery(id);
  return languages.has(extname(path)) ? path : null;
}

export function posix(path: string): string {
  return path.replace(/\\/g, "/");
}

export function toPosixRelativeImport(fromFile: string, toFile: string): string {
  let rel = posix(isAbsolute(fromFile) ? relative(dirname(fromFile), toFile) : toFile);
  if (!isAbsolute(rel) && !rel.startsWith("./") && !rel.startsWith("../")) rel = "./" + rel;
  return rel;
}

export function forEachChild(node: AstNode, visit: (child: AstNode, key: string) => void): void {
  for (const [key, child] of Object.entries(node)) {
    if (Array.isArray(child)) {
      for (const item of child) if (item?.type) visit(item as AstNode, key);
    } else if (child && typeof child === "object" && "type" in child) {
      visit(child as AstNode, key);
    }
  }
}

export function unwrap(node: AstNode | null | undefined): AstNode | null | undefined {
  let cur = node;
  while (cur && TRANSPARENT.has(cur.type)) cur = cur.expression as AstNode;
  return cur;
}

function forEachPatternBinding(
  rawNode: AstNode | null | undefined,
  visit: (node: AstNode) => void,
): void {
  const node = unwrap(rawNode);
  switch (node?.type) {
    case "Identifier":
      visit(node);
      break;
    case "ObjectPattern":
      for (const p of node.properties) {
        forEachPatternBinding(p.type === "RestElement" ? p : p.value, visit);
      }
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

export function isShadowed(name: string, scope: Scope): boolean {
  let cur: Scope | null = scope;
  for (; cur?.parent; cur = cur.parent) {
    if (cur.bindings.has(name)) return true;
  }
  return false;
}

function isReference(node: AstNode, parent: AstNode | undefined, key: string | undefined): boolean {
  switch (parent?.type) {
    case "MemberExpression":
    case "Property":
    case "MethodDefinition":
    case "PropertyDefinition":
    case "AccessorProperty":
      return (key !== "key" && key !== "property") || Boolean(parent.computed);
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

function indexScopes(
  ast: AstNode,
  imports: ReadonlyMap<string, ImportBinding>,
  collectSites = true,
) {
  const moduleScope: Scope = {
    parent: null,
    bindings: new Set(imports.keys()),
    moduleEvaluation: true,
    hoisted: false,
    earliestExec: null,
  };
  const names = new Set(imports.keys());
  const calls: { node: AstNode; scope: Scope }[] = [];
  const references: { node: AstNode; scope: Scope; memberProp: string | null }[] = [];
  const statementStarts = new Set<number>();
  const bindingNodes = new WeakSet<AstNode>();
  const writes: { target: AstNode; scope: Scope }[] = [];

  const childScope = (
    parent: Scope,
    moduleEvaluation = parent.moduleEvaluation,
    hoisted = parent.hoisted,
    earliestExec = parent.earliestExec,
  ): Scope => ({
    parent,
    moduleEvaluation,
    hoisted,
    earliestExec,
    bindings: new Set(),
  });

  const declare = (pattern: AstNode | null | undefined, scope: Scope): void => {
    forEachPatternBinding(pattern, (node) => {
      bindingNodes.add(node);
      scope.bindings.add(node.name);
    });
  };

  const declareNamespaceExport = (decl: AstNode | null | undefined, targetScope: Scope): void => {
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

  const recordStatements = (body: readonly AstNode[]): void => {
    if (!collectSites) return;
    for (const stmt of body) {
      if (stmt.type === "ExpressionStatement") statementStarts.add(stmt.start);
    }
  };

  function visit(
    node: AstNode,
    scope: Scope,
    varScope: Scope,
    parent?: AstNode,
    key?: string,
  ): void {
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
        const nsName: string | null = node.id?.type === "Identifier" ? node.id.name : null;
        if (nsName) declare(node.id, scope);
        // Merged TypeScript namespaces share exported members across blocks.
        const exportScope = nsName
          ? memo((scope.namespaces ??= new Map()), nsName, () => childScope(scope))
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
            const memberProp: string | null =
              parent?.type === "MemberExpression" &&
              key === "object" &&
              !parent.computed &&
              !parent.optional
                ? parent.property.name
                : null;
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
      case "FunctionExpression":
      case "ArrowFunctionExpression": {
        if (node.type === "FunctionDeclaration") declare(node.id, scope);
        const hoisted =
          scope.hoisted || (node.type === "FunctionDeclaration" && scope.moduleEvaluation);
        const earliestExec = hoisted
          ? null
          : scope.moduleEvaluation
            ? node.start
            : scope.earliestExec;
        const params = childScope(scope, false, hoisted, earliestExec);
        if (node.type === "FunctionExpression") declare(node.id, params);
        for (const p of node.params) declare(p, params);
        // Default parameters cannot see var declarations in the function body.
        const body = childScope(params);
        forEachChild(node, (child, childKey) =>
          visit(
            child,
            childKey === "body" ? body : params,
            childKey === "body" ? body : varScope,
            node,
            childKey,
          ),
        );
        return;
      }
      case "TSEnumDeclaration":
        declare(node.id, scope);
        break;
      case "ClassDeclaration":
      case "ClassExpression":
        if (node.type === "ClassDeclaration") declare(node.id, scope);
        scope = childScope(scope);
        declare(node.id, scope);
        break;
      case "PropertyDefinition":
      case "AccessorProperty":
        if (node.static) break;
        // Computed keys run at class definition; instance initializers run at construction.
        forEachChild(node, (child, childKey) =>
          visit(
            child,
            childKey === "value"
              ? childScope(
                  scope,
                  false,
                  scope.hoisted,
                  scope.hoisted ? null : scope.moduleEvaluation ? node.start : scope.earliestExec,
                )
              : scope,
            varScope,
            node,
            childKey,
          ),
        );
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
    forEachChild(node, (child, childKey) => {
      if (!TRANSPARENT.has(node.type) || childKey === "expression") {
        visit(child, scope, varScope, node, childKey);
      }
    });
  }

  // Resolve calls, references and writes after all bindings (including TDZ bindings) are known.
  visit(ast, moduleScope, moduleScope);
  const reassigned = new Set<string>();
  for (const { target, scope } of writes) {
    forEachPatternBinding(target, ({ name }) => {
      if (moduleScope.bindings.has(name) && !isShadowed(name, scope)) reassigned.add(name);
    });
  }
  function fresh(base: string): string {
    let name = base;
    for (let i = 1; names.has(name); i++) name = `${base}$${i}`;
    names.add(name);
    return name;
  }
  return {
    calls,
    moduleScope,
    fresh,
    statementStarts,
    reassigned,
    references: references
      .filter(({ node, scope }) => !isShadowed(node.name, scope))
      .map(({ node, memberProp }): ReferenceRecord => ({
        start: node.start,
        name: node.name,
        memberProp,
      }))
      .sort((a, b) => a.start - b.start),
  };
}

export function importRef(
  rawNode: AstNode | null | undefined,
  scope: Scope,
  imports: ReadonlyMap<string, ImportBinding>,
): ImportRef | null {
  const node = unwrap(rawNode);
  if (node?.type === "Identifier" && !isShadowed(node.name, scope)) {
    const binding = imports.get(node.name);
    if (binding && binding.imported !== NAMESPACE) return { binding, name: binding.imported };
  }
  if (node?.type === "MemberExpression" && !node.computed && !node.optional) {
    const object = unwrap(node.object);
    if (!object || object.type !== "Identifier" || isShadowed(object.name, scope)) return null;
    const binding = imports.get(object.name);
    if (binding?.imported === NAMESPACE) return { binding, name: node.property.name };
  }
  return null;
}

function collectImports(staticImports: readonly any[]): Map<string, ImportBinding> {
  const imports = new Map<string, ImportBinding>();
  for (const stmt of staticImports) {
    for (const entry of stmt.entries) {
      if (entry.isType || entry.importName.kind === "Source") continue;
      const imported: string | typeof NAMESPACE =
        entry.importName.kind === "NamespaceObject"
          ? NAMESPACE
          : entry.importName.kind === "Default"
            ? "default"
            : entry.importName.name;
      imports.set(entry.localName.value, { source: stmt.moduleRequest.value, imported });
    }
  }
  return imports;
}

function extractLiteral(outer: AstNode | null | undefined): string | boolean | number | undefined {
  const node = unwrap(outer);
  if (!node) return undefined;
  if (node.type === "Literal" && !node.regex) return node.value;
  if (node.type === "UnaryExpression" && (node.operator === "-" || node.operator === "+")) {
    const arg = unwrap(node.argument);
    if (arg?.type === "Literal" && typeof arg.value === "number") {
      return node.operator === "-" ? -arg.value : arg.value;
    }
  }
  if (node.type === "TemplateLiteral" && node.expressions.length === 0) {
    return node.quasis[0].value.cooked;
  }
  return undefined;
}

function utilityConst(
  mod: ClassifiedModule,
  exported: string,
  compiler: LoadedCompiler,
  dialect: LusxDialect,
): ExprNode | null {
  const name = dialect.canonicalName(mod, exported, compiler);
  if (!name) return null;
  if (mod.kind === "lusx/s") return { $: "s_const", name };
  if (mod.kind === "lusx/c") return { $: "c_const", name };
  return null;
}

function collectRuntimeDeps(ast: AstNode): string[] {
  const deps: string[] = [];
  const seen = new Set<string>();
  const add = (source: string | undefined): void => {
    if (source && !seen.has(source)) {
      seen.add(source);
      deps.push(source);
    }
  };
  for (const stmt of ast.body) {
    if (stmt.type === "ImportDeclaration") {
      if (stmt.importKind === "type") continue;
      if (
        stmt.specifiers.length > 0 &&
        stmt.specifiers.every((s: any) => s.importKind === "type")
      ) {
        continue;
      }
      add(stmt.source?.value);
    } else if (stmt.type === "ExportAllDeclaration") {
      if (stmt.exportKind === "type") continue;
      add(stmt.source?.value);
    } else if (stmt.type === "ExportNamedDeclaration") {
      if (!stmt.source || stmt.exportKind === "type") continue;
      if (
        stmt.specifiers.length > 0 &&
        stmt.specifiers.every((s: any) => s.exportKind === "type")
      ) {
        continue;
      }
      add(stmt.source.value);
    }
  }
  return deps;
}

async function computePurePrefixEnd(
  ast: AstNode,
  imports: ReadonlyMap<string, ImportBinding>,
  resolveBinding: (binding: ImportBinding) => Promise<ResolvedBinding | null>,
  compiler: LoadedCompiler,
  dialect: LusxDialect,
  isCyclic: () => Promise<boolean>,
): Promise<number> {
  if (await isCyclic()) return -Infinity;
  const declared = new Set(imports.keys());
  const topScope: Scope = {
    parent: null,
    bindings: declared,
    moduleEvaluation: true,
    hoisted: false,
    earliestExec: null,
  };
  let end = -Infinity;

  async function isPureExpr(outer: AstNode | null | undefined): Promise<boolean> {
    const node = unwrap(outer);
    if (!node) return false;
    if (extractLiteral(node) !== undefined) return true;
    switch (node.type) {
      case "ArrowFunctionExpression":
      case "FunctionExpression":
        return true;
      case "UnaryExpression":
        return (
          (node.operator === "+" ||
            node.operator === "-" ||
            node.operator === "!" ||
            node.operator === "~" ||
            node.operator === "typeof" ||
            node.operator === "void") &&
          (await isPureExpr(node.argument))
        );
      case "Identifier":
        return declared.has(node.name);
      case "MemberExpression": {
        if (node.computed || node.optional) return false;
        const ref = importRef(node, topScope, imports);
        if (!ref) return false;
        const mod = (await resolveBinding(ref.binding))?.mod;
        return Boolean(
          mod && (mod.kind === "lusx/s" || mod.kind === "lusx/c" || mod.kind === "lusx/var"),
        );
      }
      case "CallExpression":
      case "NewExpression": {
        if (node.optional) return false;
        const ref = importRef(node.callee, topScope, imports);
        if (!ref) return false;
        const mod = (await resolveBinding(ref.binding))?.mod;
        if (!mod) return false;
        const name = dialect.canonicalName(mod, ref.name, compiler);
        const isToken = Boolean(
          dialect.tokenConstructor(mod.kind, name, node.type === "NewExpression"),
        );
        const isColorCall =
          node.type === "CallExpression" &&
          mod.kind === "lusx/c" &&
          (name === "hex" || name === "oklch" || name === "alpha" || name === "var");
        if (!isToken && !isColorCall) return false;
        for (const arg of node.arguments) {
          if (arg.type === "SpreadElement" || !(await isPureExpr(arg))) return false;
        }
        return true;
      }
      default:
        return false;
    }
  }

  for (const stmt of ast.body) {
    if (
      stmt.type === "ImportDeclaration" ||
      stmt.type === "FunctionDeclaration" ||
      stmt.type === "EmptyStatement" ||
      stmt.type === "ExportAllDeclaration" ||
      TYPE_ONLY.has(stmt.type) ||
      (stmt.type === "TSModuleDeclaration" && stmt.declare) ||
      stmt.directive ||
      (stmt.type === "ExpressionStatement" && typeof stmt.expression?.value === "string")
    ) {
      end = stmt.end;
      continue;
    }
    if (
      stmt.type === "ExportNamedDeclaration" &&
      (stmt.source || stmt.exportKind === "type" || !stmt.declaration)
    ) {
      end = stmt.end;
      continue;
    }
    const decl =
      stmt.type === "ExportNamedDeclaration" || stmt.type === "ExportDefaultDeclaration"
        ? stmt.declaration
        : stmt;
    if (
      decl?.type === "FunctionDeclaration" ||
      TYPE_ONLY.has(decl?.type) ||
      (decl?.type === "TSModuleDeclaration" && decl.declare)
    ) {
      end = stmt.end;
      continue;
    }
    if (decl?.type === "VariableDeclaration" && decl.kind === "const") {
      let ok = true;
      for (const d of decl.declarations) {
        if (d.id.type !== "Identifier" || !d.init || !(await isPureExpr(d.init))) {
          ok = false;
          break;
        }
        declared.add(d.id.name);
      }
      if (!ok) break;
      end = stmt.end;
      continue;
    }
    if (stmt.type === "ExportDefaultDeclaration" && (await isPureExpr(decl))) {
      end = stmt.end;
      continue;
    }
    // Any other statement can invoke a hoisted function before later consts initialize.
    break;
  }
  return end;
}

interface TopLevelConst {
  readonly expr: AstNode;
  readonly initEnd: number;
  readonly getter?: boolean;
}

interface ActiveSiteProjector {
  readonly start: number;
  readonly runtime: (node: AstNode) => ExprNode;
}

function createProjector({
  imports,
  consts,
  moduleScope,
  resolveBinding,
  lookupImported,
  compiler,
  host,
  dialect,
  getPurePrefixEnd,
  listHelpers,
}: {
  imports: ReadonlyMap<string, ImportBinding>;
  consts: ReadonlyMap<string | typeof DEFAULT_BINDING, TopLevelConst>;
  moduleScope: Scope;
  resolveBinding: (binding: ImportBinding) => Promise<ResolvedBinding | null>;
  lookupImported: (path: string, name: string, getter: boolean) => Promise<ExprNode | null>;
  compiler: LoadedCompiler;
  host: ClassifiedModule;
  dialect: LusxDialect;
  getPurePrefixEnd: () => Promise<number>;
  listHelpers: ProjectListArgs["helpers"];
}) {
  const values = new Map<TopLevelConst, ExprNode | null>();
  const active = new Set<TopLevelConst>();
  const matchesHost = (mod: ClassifiedModule | null | undefined): mod is ClassifiedModule =>
    mod?.root === host.root && mod.mode === host.mode;

  async function lookupLocal(
    name: string | typeof DEFAULT_BINDING,
    before: number,
    getter: boolean,
    site?: ActiveSiteProjector | null,
  ): Promise<ExprNode | null> {
    const decl = consts.get(name);
    if (!decl || Boolean(decl.getter) !== getter) return null;
    if (decl.initEnd > before) {
      return site && getter && dialect.rejectMutableArrayConsts
        ? {
            $: "unsupported",
            start: site.start,
            reason: `getter "${String(name)}" is used before initialization`,
          }
        : null;
    }
    // An array initializer is not immutable just because its binding is const.
    if (
      dialect.rejectMutableArrayConsts &&
      !getter &&
      unwrap(decl.expr)?.type === "ArrayExpression"
    ) {
      return null;
    }
    // Getter bodies execute at the use site; const initializers at their own position.
    const cacheable = !getter || before === Infinity;
    if (cacheable && values.has(decl)) return values.get(decl)!;
    if (active.has(decl)) return null;
    active.add(decl);
    try {
      const value = await project(decl.expr, moduleScope, null, getter ? before : undefined);
      if (dialect.rejectMutableArrayConsts && !getter && value?.$ === "lit_list") return null;
      if (cacheable) values.set(decl, value);
      return value;
    } finally {
      active.delete(decl);
    }
  }

  async function lookup(
    ref: ImportRef | null,
    resolved: ResolvedBinding | null,
    node: AstNode,
    scope: Scope,
    getter: boolean,
    before: number | undefined,
    site?: ActiveSiteProjector | null,
  ): Promise<ExprNode | null> {
    if (ref) {
      return resolved?.path && !resolved.mod && !resolved.external
        ? lookupImported(resolved.path, ref.name, getter)
        : null;
    }
    if (node.type !== "Identifier" || isShadowed(node.name, scope)) return null;
    const decl = consts.get(node.name);
    if (!decl || Boolean(decl.getter) !== getter) return null;
    const position =
      before ??
      (scope.hoisted
        ? await getPurePrefixEnd()
        : scope.moduleEvaluation
          ? node.start
          : (scope.earliestExec ?? -Infinity));
    return lookupLocal(
      node.name,
      position,
      getter,
      scope.moduleEvaluation && !scope.hoisted ? site : null,
    );
  }

  async function project(
    outer: AstNode,
    scope: Scope,
    site: ActiveSiteProjector | null,
    before?: number,
  ): Promise<ExprNode | null> {
    const node = unwrap(outer);
    if (!node) return site ? site.runtime(outer) : null;
    const literal = extractLiteral(node);
    if (typeof literal === "string") return { $: "lit_string", value: literal };
    if (typeof literal === "boolean") return { $: "lit_bool", value: literal };
    if (typeof literal === "number") {
      if (!Number.isFinite(literal)) {
        return site
          ? { $: "unsupported", start: site.start, reason: "expected a finite number" }
          : null;
      }
      return Number.isInteger(literal)
        ? { $: "lit_int", value: literal }
        : { $: "lit_float", value: literal };
    }

    const call = node.type === "CallExpression" && !node.optional;
    const init = node.type === "NewExpression";
    const subject = unwrap(call || init ? node.callee : node);
    const ref = importRef(subject, scope, imports);
    const resolved = ref ? await resolveBinding(ref.binding) : null;
    const mod = resolved?.mod;
    const projectChild = (child: AstNode) => project(child, scope, site, before);
    const unsupported = (reason: string): ExprNode | null =>
      site ? { $: "unsupported", start: site.start, reason } : null;

    const listVal = await dialect.projectList({
      node,
      call,
      init,
      ref,
      resolved,
      project: projectChild,
      unsupported,
      helpers: listHelpers,
    });
    if (listVal) return listVal;

    if (!call && !init) {
      const constant =
        (ref && matchesHost(mod) && utilityConst(mod, ref.name, compiler, dialect)) ||
        (await lookup(ref, resolved, node, scope, false, before));
      if (constant) return constant;
    } else {
      const args: AstNode[] = node.arguments;
      if (call && args.length === 0 && subject) {
        const value = await lookup(ref, resolved, subject, scope, true, before, site);
        if (value) return value;
      }
      if (ref && matchesHost(mod)) {
        const name = dialect.canonicalName(mod, ref.name, compiler);
        const token = dialect.tokenConstructor(mod.kind, name, init);
        if (token) {
          if (args.length !== 1 || args[0].type === "SpreadElement") {
            return unsupported(`invalid ${name} arguments`);
          }
          const value = await project(args[0], scope, null, before);
          return value?.$ === "lit_string"
            ? { $: token, name: value.value }
            : unsupported(`${name} requires a static string argument`);
        }
        if (call && name && (mod.kind === "lusx/s" || mod.kind === "lusx/c")) {
          if (args.some((arg) => arg.type === "SpreadElement")) {
            return unsupported(`spread arguments to ${mod.kind}.${name}`);
          }
          const projected: ExprNode[] = [];
          for (const arg of args) {
            const value = await projectChild(arg);
            if (!value) return null;
            projected.push(value);
          }
          return mod.kind === "lusx/s"
            ? { $: "s_call", name, args: projected }
            : { $: "c_call", name, args: projected };
        }
      }
    }
    return site ? site.runtime(outer) : null;
  }

  return { project, lookupLocal };
}

function getterExpression(body: AstNode | null | undefined): AstNode | null {
  if (!body) return null;
  if (body.type !== "BlockStatement") return body;
  const [ret] = body.body;
  return body.body.length === 1 && ret?.type === "ReturnStatement" ? ret.argument : null;
}

function scanTopLevelConsts(
  ast: AstNode,
  getReassigned: () => ReadonlySet<string>,
  arrowGetters: boolean,
): Map<string | typeof DEFAULT_BINDING, TopLevelConst> {
  let reassigned: ReadonlySet<string> | undefined;
  const consts = new Map<string | typeof DEFAULT_BINDING, TopLevelConst>();
  for (const stmt of ast.body) {
    const isDefault = stmt.type === "ExportDefaultDeclaration";
    const decl = isDefault || stmt.type === "ExportNamedDeclaration" ? stmt.declaration : stmt;
    if (!decl) continue;
    if (decl.type === "VariableDeclaration" && decl.kind === "const") {
      for (const d of decl.declarations) {
        if (d.id.type !== "Identifier" || !d.init) continue;
        const init = unwrap(d.init);
        if (
          arrowGetters &&
          init?.type === "ArrowFunctionExpression" &&
          !init.async &&
          init.params.length === 0
        ) {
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
      const getter: TopLevelConst = { expr, initEnd: -Infinity, getter: true };
      if (decl.id) consts.set(decl.id.name, getter);
      if (isDefault) consts.set(DEFAULT_BINDING, getter);
    } else if (isDefault) {
      const init = unwrap(decl);
      if (
        arrowGetters &&
        init?.type === "ArrowFunctionExpression" &&
        !init.async &&
        init.params.length === 0
      ) {
        const expr = getterExpression(init.body);
        if (expr) consts.set(DEFAULT_BINDING, { expr, initEnd: decl.end, getter: true });
      } else {
        consts.set(DEFAULT_BINDING, { expr: decl, initEnd: decl.end });
      }
    }
  }
  return consts;
}

function hasIifeHazard(node: AstNode): boolean {
  if (
    node.type === "AwaitExpression" ||
    node.type === "YieldExpression" ||
    node.type === "Super" ||
    (node.type === "Identifier" && node.name === "arguments")
  ) {
    return true;
  }
  let hazard = false;
  forEachChild(node, (child) => {
    if (!hazard) hazard = hasIifeHazard(child);
  });
  return hazard;
}

function emitSite(
  site: TrackedSite,
  runtimeExprs: readonly AstNode[],
  slice: (expr: AstNode) => string,
  fresh: (base: string) => string,
  rt: string | null,
  extra: string | null,
  hoisted: string[],
  dialect: LusxDialect,
): string {
  const plan = site.plan!;
  const { target, emission } = site;
  const { needsIife, staticSlots, evalSteps, inlineClasses, slotOrder } = plan;
  const statements = needsIife ? ([] as string[]) : null;
  const targetName = target ? (needsIife ? fresh("_t") : slice(target)) : null;
  if (target && needsIife && statements && targetName) {
    statements.push(`const ${targetName} = ${slice(target)};`);
  }

  function operand(op: DynOperand): string {
    switch (op.$) {
      case "expr":
        return slice(runtimeExprs[op.exprId]);
      case "color_alpha":
        return `${rt}.__fmt_color_alpha(${operand(op.color)}, ${operand(op.alpha)})`;
      case "color_oklch":
        return `${rt}.__fmt_oklch(${operand(op.l)}, ${operand(op.ch)}, ${operand(op.h)})`;
      case "string":
        return JSON.stringify(op.value);
      case "int":
      case "float":
        return Object.is(op.value, -0) ? "-0" : String(op.value);
    }
  }

  const dyns: string[] = [];
  const sortInline =
    emission !== "style" &&
    Boolean(rt) &&
    Boolean(dialect.shouldSortInlineSlots?.(site, evalSteps, slotOrder));
  const pairsBySlot = sortInline ? new Map<string, string>() : null;
  const formatParams = pairsBySlot && !needsIife ? ([] as string[]) : null;
  const formatArgs = formatParams ? ([] as string[]) : null;
  let deadCount = 0;
  let valCount = 0;

  for (const { evalExprIds, fmt, operands, survivingTargets } of evalSteps) {
    if (survivingTargets.length === 0) {
      if (needsIife && statements) {
        if (dialect.validateDeadEvalSteps) {
          const formatter = FORMATTER_MAP[fmt];
          if (!formatter) throw new Error("Unknown lusx runtime formatter");
          // Evaluate and validate overwritten utilities in source order; discard only the dead slot write.
          statements.push(`${rt}.${formatter}(${operands.map(operand).join(", ")});`);
        } else {
          for (const id of evalExprIds) {
            statements.push(`const ${fresh(`_e${deadCount++}`)} = ${slice(runtimeExprs[id])};`);
          }
        }
      }
      continue;
    }

    const formatter = FORMATTER_MAP[fmt];
    if (!formatter) throw new Error("Unknown lusx runtime formatter");
    const rawValue = `${rt}.${formatter}(${operands.map(operand).join(", ")})`;
    let value = rawValue;
    if (needsIife && statements) {
      // Evaluate and validate each surviving step in source order before later operands execute.
      const temp = fresh(`_v${valCount++}`);
      statements.push(`const ${temp} = ${rawValue};`);
      value = temp;
    }

    if (emission === "style") {
      if (survivingTargets.length === 1) {
        const { slotKey, cls, varName } = survivingTargets[0];
        dyns.push(
          `[${JSON.stringify(slotKey)}, ${JSON.stringify(cls)}, ${JSON.stringify(varName)}, ${value}]`,
        );
      } else {
        const specs = survivingTargets.map((t) => [t.slotKey, t.cls, t.varName]);
        dyns.push(`${rt}.__dm(${JSON.stringify(specs)}, ${value})`);
      }
    } else if (pairsBySlot) {
      let ref = value;
      if (!needsIife && formatParams && formatArgs) {
        ref = fresh(`_v${valCount++}`);
        formatParams.push(ref);
        formatArgs.push(rawValue);
      }
      for (const t of survivingTargets) {
        pairsBySlot.set(t.slotKey, `[${JSON.stringify(t.varName)}, ${ref}]`);
      }
    } else {
      const names =
        survivingTargets.length === 1
          ? survivingTargets[0].varName
          : survivingTargets.map((t) => t.varName);
      dyns.push(`[${JSON.stringify(names)}, ${value}]`);
    }
  }

  if (pairsBySlot?.size) {
    for (const key of slotOrder) {
      const pair = pairsBySlot.get(key);
      if (pair !== undefined) dyns.push(pair);
    }
  }

  let body: string;
  if (emission === "style") {
    const name = fresh(`$lusx_${hoisted.length}`);
    const slots: Record<string, string | null> = Object.create(null);
    if (dyns.length && slotOrder) for (const key of slotOrder) slots[key] = null;
    for (const [key, cls] of staticSlots) slots[key] = cls;
    const json = JSON.stringify(slots);
    if (dyns.length === 0) {
      hoisted.push(`const ${name} = /* @__PURE__ */ ${rt}.__c(${json});`);
      body = name;
    } else {
      hoisted.push(`const ${name} = ${json};`);
      body = `${rt}.__d(${name}, [${dyns.join(", ")}])`;
    }
  } else {
    const empty = inlineClasses.length === 0;
    const classes = empty ? '""' : JSON.stringify(inlineClasses.join(" "));
    body = dialect.emitInlineBody({
      site,
      targetName,
      empty,
      classes,
      dyns,
      rt,
      extra,
      needsIife,
    });
  }

  if (formatParams?.length && formatArgs) {
    body = `((${formatParams.join(", ")}) => ${body})(${formatArgs.join(", ")})`;
  }
  return needsIife && statements ? `(() => { ${statements.join(" ")} return ${body}; })()` : body;
}

function nestCallSites(sites: TrackedSite[]): TrackedSite[] {
  const roots: TrackedSite[] = [];
  const parents: TrackedSite[] = [];
  sites.sort((a, b) => a.node.start - b.node.start || b.node.end - a.node.end);
  for (const site of sites) {
    while (parents.length && parents[parents.length - 1].node.end <= site.node.start) parents.pop();
    (parents.length ? parents[parents.length - 1].children : roots).push(site);
    parents.push(site);
  }
  return roots;
}

export function recordMemberAccess(
  usedMemberProps: Map<string, Set<string> | null> | undefined,
  name: string,
  memberProp: string | null,
): void {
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

export function mergeMemberAccesses(
  target: Map<string, Set<string> | null> | undefined,
  source: ReadonlyMap<string, Set<string> | null> | undefined,
): void {
  if (!target || !source) return;
  for (const [name, props] of source) {
    if (props === null) target.set(name, null);
    else for (const prop of props) recordMemberAccess(target, name, prop);
  }
}

export function retainReferences(
  references: readonly ReferenceRecord[],
  start: number,
  end: number,
  used: Set<string>,
  usedMemberProps?: Map<string, Set<string> | null>,
): void {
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

function sliceExpression(
  code: string,
  expr: AstNode,
  edits: readonly SiteEdit[],
  references: readonly ReferenceRecord[],
  used: Set<string>,
  usedMemberProps: Map<string, Set<string> | null>,
): string {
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

function injectionPoint(ast: AstNode, code: string): number {
  const hashbangEnd = code.startsWith("#!") ? code.indexOf("\n") + 1 : 0;
  let prologueEnd = hashbangEnd || 0;
  let lastImportEnd = prologueEnd;
  let firstExecutable: number | undefined;
  let inPrologue = true;
  for (const stmt of ast.body) {
    if (
      inPrologue &&
      (stmt.directive ||
        (stmt.type === "ExpressionStatement" &&
          typeof stmt.expression.value === "string" &&
          /['"]/.test(code[stmt.start])))
    ) {
      prologueEnd = stmt.end;
      continue;
    }
    inPrologue = false;
    if (stmt.type === "ImportDeclaration") lastImportEnd = stmt.end;
    else firstExecutable ??= stmt.start;
  }
  return Math.max(prologueEnd, Math.min(lastImportEnd, firstExecutable ?? lastImportEnd));
}

export function renderCss(entries: Iterable<ModuleRuleEntry>): string {
  let compiler: LoadedCompiler | undefined;
  const rules: RuleMeta[] = [];
  for (const entry of entries) {
    compiler ??= entry.compiler;
    for (const list of entry.ruleLists) {
      for (const rule of list) rules.push(rule);
    }
  }
  return compiler ? compiler.planner.renderCss(rules) : "";
}

export function renderBundleCss(
  moduleRules: ReadonlyMap<string, ModuleRuleEntry>,
  bundle: Record<string, any>,
): string {
  const included = new Map<string, ModuleRuleEntry>();
  for (const chunk of Object.values(bundle)) {
    if (chunk.type !== "chunk") continue;
    for (const [id, mod] of Object.entries<any>(chunk.modules)) {
      const entry = moduleRules.get(id);
      if (entry && mod.renderedLength > 0) included.set(id, entry);
    }
  }
  return renderCss(included.values());
}

interface ParsedModuleInfo {
  readonly ast: AstNode;
  readonly imports: Map<string, ImportBinding>;
  readonly deps: readonly string[];
  readonly explicit: Map<
    string,
    {
      readonly source: string | undefined;
      readonly name: string | typeof NAMESPACE | typeof DEFAULT_BINDING;
    }
  >;
  readonly stars: Set<string>;
  readonly consts: () => Map<string | typeof DEFAULT_BINDING, TopLevelConst>;
}

export interface TransformOutput {
  readonly result: { readonly code: string; readonly map: any } | null;
  readonly rules: ModuleRuleEntry | null;
  readonly usedDependencies: Set<string>;
}

export function createLusxEngine({
  parseSync,
  createMagicString,
  dialect,
  options = {},
}: {
  parseSync: ParseSyncFn;
  createMagicString: (code: string) => MagicStringLike;
  dialect: LusxDialect;
  options?: EngineOptions;
}) {
  const languages = dialect.languages ?? DEFAULT_LANGUAGES;
  const resolutionCache = new Map<
    string,
    Map<string, Promise<{ readonly path: string | null; readonly external: boolean } | null>>
  >();
  const realPaths = new Map<string, Promise<string>>();
  const classifications = new Map<string, Promise<ClassifiedModule | null>>();
  const moduleCache = new Map<string, Promise<ParsedModuleInfo | null>>();

  const compilerConfig: CompilerConfigFn = (planner) => {
    const mode = options.darkMode;
    const darkMode =
      mode === "class"
        ? planner.darkClass()
        : typeof mode === "object" && mode?.selector
          ? planner.darkSelector(mode.selector)
          : planner.darkMedia();
    return { planner, darkMode };
  };

  function resetScanCaches(): void {
    resolutionCache.clear();
    realPaths.clear();
    classifications.clear();
    moduleCache.clear();
    dialect.resetCaches?.();
  }

  function watchChange(): void {
    dialect.watchChange?.();
    resetScanCaches();
  }

  function physicalPath(path: string): Promise<string> {
    return memo(realPaths, path, () => realpath(path).catch(() => resolvePath(path)));
  }

  const dialectHelpers: DialectHelpers = { isFile, readFile, physicalPath };

  function classifyModule(id: string): Promise<ClassifiedModule | null> {
    const path = stripQuery(id);
    return memo(classifications, path, () => dialect.classifyModule(path, dialectHelpers));
  }

  function resolveImportWithMeta(ctx: PluginContextLike, id: string, spec: string) {
    return memo(
      memo(resolutionCache, id, () => new Map()),
      spec,
      async () => {
        const res = await ctx.resolve(spec, id);
        if (!res) return null;
        if (!res.external && isAbsolute(res.id)) return { path: res.id, external: false };
        if (res.external && dialect.resolveExternal) {
          const resolved = await dialect.resolveExternal(id, spec, res.id, dialectHelpers);
          return { path: resolved, external: true };
        }
        return res.external ? { path: null, external: true } : null;
      },
    );
  }

  async function resolveImport(
    ctx: PluginContextLike,
    id: string,
    spec: string,
  ): Promise<string | null> {
    const res = await resolveImportWithMeta(ctx, id, spec);
    return res && !res.external ? res.path : null;
  }

  async function resolveBinding(
    ctx: PluginContextLike,
    id: string,
    { source }: { readonly source: string },
  ): Promise<ResolvedBinding | null> {
    const res = await resolveImportWithMeta(ctx, id, source);
    if (!res) return null;
    const mod = res.path && scriptPath(res.path, languages) ? await classifyModule(res.path) : null;
    if (res.external) return { path: mod ? res.path : null, mod, external: true };
    return res.path ? { path: res.path, mod, external: false } : null;
  }

  function parse(path: string, code: string): ParseResultLike {
    return parseSync(path, code, {
      sourceType: "module",
      preserveParens: false,
      lang: languages.get(extname(path)) ?? "js",
    });
  }

  function readModule(id: string): Promise<ParsedModuleInfo | null> {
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
      const explicit = new Map<
        string,
        {
          readonly source: string | undefined;
          readonly name: string | typeof NAMESPACE | typeof DEFAULT_BINDING;
        }
      >();
      const stars = new Set<string>();
      for (const stmt of staticExports) {
        for (const entry of stmt.entries) {
          if (entry.isType) continue;
          const source: string | undefined = entry.moduleRequest?.value;
          if (entry.importName.kind === "AllButDefault") {
            if (source) stars.add(source);
            continue;
          }
          if (entry.exportName.kind === "None") continue;
          const exported: string =
            entry.exportName.kind === "Default" ? "default" : entry.exportName.name;
          const name: string | typeof NAMESPACE | typeof DEFAULT_BINDING = source
            ? entry.importName.kind === "All"
              ? NAMESPACE
              : entry.importName.name
            : entry.localName.kind === "Name"
              ? entry.localName.name
              : DEFAULT_BINDING;
          explicit.set(exported, { source, name });
        }
      }
      const getReassigned = () => indexScopes(parsed.program, imports, false).reassigned;
      let consts: Map<string | typeof DEFAULT_BINDING, TopLevelConst> | undefined;
      return {
        ast: parsed.program,
        imports,
        deps,
        explicit,
        stars,
        consts: () =>
          (consts ??= scanTopLevelConsts(parsed.program, getReassigned, dialect.arrowGetters)),
      };
    });
  }

  async function canReach(
    ctx: PluginContextLike,
    startId: string,
    targetId: string,
    used?: Set<string>,
  ): Promise<boolean> {
    const targetPath = stripQuery(targetId.startsWith("\0") ? targetId.slice(1) : targetId);
    const targetPhys = targetId.startsWith("\0") ? targetId : await physicalPath(targetPath);
    const visited = new Set<string>();
    async function dfs(currentId: string): Promise<boolean> {
      const currentPath = stripQuery(currentId);
      const currentPhys = currentId.startsWith("\0") ? currentId : await physicalPath(currentPath);
      if (currentPhys === targetPhys) return true;
      if (visited.has(currentPhys)) return false;
      visited.add(currentPhys);
      const mod = scriptPath(currentId, languages) && (await classifyModule(currentId));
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
  async function resolveExport(
    ctx: PluginContextLike,
    id: string,
    name: string,
    used: Set<string>,
    activeStack = new Map<string, Set<string>>(),
    allowedNodeModules: Set<string> | null = null,
  ): Promise<
    | { readonly id: string; readonly name: string | typeof NAMESPACE | typeof DEFAULT_BINDING }
    | typeof AMBIGUOUS
    | null
  > {
    const active = memo(activeStack, id, () => new Set<string>());
    if (active.has(name)) return null;
    active.add(name);
    try {
      const path = stripQuery(id);
      const mod = scriptPath(id, languages) ? await classifyModule(id) : null;
      if (mod && dialect.isOpaqueBarrel?.(mod)) {
        // Read this package's export table, not the implementation behind it.
        const entry = await readModule(path);
        return entry ? (entry.explicit.has(name) ? { id: path, name } : null) : AMBIGUOUS;
      }
      if (id !== path) return AMBIGUOUS;
      if (
        !allowedNodeModules?.has(id) &&
        posix(await physicalPath(path)).includes("/node_modules/")
      ) {
        return AMBIGUOUS;
      }
      used.add(path);
      const module = await readModule(id);
      if (!module) return AMBIGUOUS;
      const entry = module.explicit.get(name);
      if (entry) {
        const imported =
          typeof entry.name === "string" ? module.imports.get(entry.name) : undefined;
        const source = entry.source ?? imported?.source;
        if (!source) return { id, name: entry.name };
        const res = await resolveImportWithMeta(ctx, id, source);
        const dep =
          res &&
          (!res.external
            ? res.path
            : res.path && (await classifyModule(res.path))
              ? res.path
              : null);
        if (!dep) return null;
        const importedName = entry.source ? entry.name : imported!.imported;
        return importedName === NAMESPACE
          ? { id: dep, name: NAMESPACE }
          : await resolveExport(
              ctx,
              dep,
              importedName as string,
              used,
              activeStack,
              allowedNodeModules,
            );
      }
      if (name === "default") return null;
      let found: {
        readonly id: string;
        readonly name: string | typeof NAMESPACE | typeof DEFAULT_BINDING;
      } | null = null;
      for (const source of module.stars) {
        const res = await resolveImportWithMeta(ctx, id, source);
        const dep =
          res &&
          (!res.external
            ? res.path
            : res.path && (await classifyModule(res.path))
              ? res.path
              : null);
        if (!dep) return AMBIGUOUS;
        const candidate = await resolveExport(
          ctx,
          dep,
          name,
          used,
          activeStack,
          allowedNodeModules,
        );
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

  function moduleProjector(
    ctx: PluginContextLike,
    ownerId: string,
    ownerAst: AstNode,
    ownerDeps: readonly string[],
    imports: ReadonlyMap<string, ImportBinding>,
    consts: ReadonlyMap<string | typeof DEFAULT_BINDING, TopLevelConst>,
    moduleScope: Scope,
    host: ClassifiedModule,
    compiler: LoadedCompiler,
    watch: (paths: Iterable<string>) => void,
    usedDependencies: Set<string>,
    findBinding: (binding: { readonly source: string }) => Promise<ResolvedBinding | null>,
  ) {
    const readers = new Map<string, Promise<ReturnType<typeof createProjector> | null>>();
    const exportsCache = new Map<
      string,
      Map<
        string,
        Promise<
          | {
              readonly id: string;
              readonly name: string | typeof NAMESPACE | typeof DEFAULT_BINDING;
            }
          | typeof AMBIGUOUS
          | null
        >
      >
    >();
    const reachCache = new Map<string, Map<string, Promise<boolean>>>();
    const purePrefixCache = new Map<string, Promise<number>>();
    const listHelpers = { ctx, resolveImport, resolveExport, watch };

    function checkCycle(fromId: string, targetId: string): Promise<boolean> {
      return memo(
        memo(reachCache, fromId, () => new Map()),
        targetId,
        () => canReach(ctx, fromId, targetId, usedDependencies),
      );
    }

    async function hasIncomingCycle(id: string, deps: readonly string[]): Promise<boolean> {
      for (const spec of deps) {
        const dep = await resolveImport(ctx, id, spec);
        if (!dep) continue;
        if (await checkCycle(dep, id)) return true;
      }
      return false;
    }

    function projector(
      id: string,
      ast: AstNode,
      deps: readonly string[],
      modImports: ReadonlyMap<string, ImportBinding>,
      modConsts: ReadonlyMap<string | typeof DEFAULT_BINDING, TopLevelConst>,
      modScope: Scope,
    ): ReturnType<typeof createProjector> {
      const bindResolver =
        id === ownerId ? findBinding : (binding: ImportBinding) => resolveBinding(ctx, id, binding);
      const getPurePrefixEnd = () =>
        memo(purePrefixCache, id, () =>
          computePurePrefixEnd(ast, modImports, bindResolver, compiler, dialect, () =>
            hasIncomingCycle(id, deps),
          ),
        );

      async function lookupImported(
        path: string,
        name: string,
        getter: boolean,
      ): Promise<ExprNode | null> {
        const binding = await memo(
          memo(exportsCache, path, () => new Map()),
          name,
          () => resolveExport(ctx, path, name, usedDependencies),
        );
        if (!binding || binding === AMBIGUOUS || binding.name === NAMESPACE || binding.id === id) {
          return null;
        }
        const mod = await classifyModule(binding.id);
        if (mod?.root === host.root && mod.mode === host.mode) {
          return getter || typeof binding.name !== "string"
            ? null
            : utilityConst(mod, binding.name, compiler, dialect);
        }
        if (mod) return null;
        const cyclic = await checkCycle(binding.id, id);
        const reader = await memo(readers, binding.id, async () => {
          const remote = await readModule(binding.id);
          return (
            remote &&
            projector(binding.id, remote.ast, remote.deps, remote.imports, remote.consts(), {
              parent: null,
              bindings: new Set(remote.imports.keys()),
              moduleEvaluation: true,
              hoisted: false,
              earliestExec: null,
            })
          );
        });
        // Across an ESM cycle, binding.id may not have evaluated its top-level consts yet.
        return reader
          ? reader.lookupLocal(binding.name, cyclic ? -Infinity : Infinity, getter)
          : null;
      }

      return createProjector({
        imports: modImports,
        consts: modConsts,
        moduleScope: modScope,
        host,
        compiler,
        dialect,
        lookupImported,
        resolveBinding: bindResolver,
        getPurePrefixEnd,
        listHelpers,
      });
    }
    return projector(ownerId, ownerAst, ownerDeps, imports, consts, moduleScope);
  }

  async function transform(
    ctx: PluginContextLike,
    code: string,
    moduleId: string,
  ): Promise<TransformOutput | null> {
    const virtual = moduleId?.startsWith("\0");
    const legacyVirtual =
      virtual && dialect.allowLegacyVirtualMjs && extname(stripQuery(moduleId)) === ".mjs";
    const filePath = scriptPath(legacyVirtual ? moduleId.slice(1) : moduleId, languages);
    if (!filePath) return null;
    if (isAbsolute(filePath) && dialect.shouldSkipFile) {
      if (await dialect.shouldSkipFile(filePath, { ...dialectHelpers, classifyModule }))
        return null;
    }

    const parsed = parse(filePath, code);
    const hasValueReExports = parsed.module.staticExports.some((s: any) =>
      s.entries.some((e: any) => e.moduleRequest && !e.isType),
    );
    if (
      parsed.errors.length > 0 ||
      (parsed.module.staticImports.length === 0 && !hasValueReExports)
    ) {
      return null;
    }
    const ast = parsed.program;
    const bindings = collectImports(parsed.module.staticImports);
    const indexed =
      bindings.size > 0
        ? indexScopes(ast, bindings)
        : {
            calls: [] as { node: AstNode; scope: Scope }[],
            moduleScope: null as Scope | null,
            fresh: null as ((base: string) => string) | null,
            statementStarts: new Set<number>(),
            reassigned: new Set<string>(),
            references: [] as ReferenceRecord[],
          };
    const { calls, moduleScope, fresh, statementStarts, reassigned, references } = indexed;
    const sites: TrackedSite[] = [];
    const groups = new Map<ClassifiedModule, TrackedSite[]>();
    const resolved = new Map<string, Promise<ResolvedBinding | null>>();
    const findBinding = (binding: { readonly source: string }) =>
      memo(resolved, binding.source, () => resolveBinding(ctx, moduleId, binding));

    for (const { node, scope } of calls) {
      const ref = importRef(node.callee, scope, bindings);
      if (!ref || !dialect.callSites.has(ref.name)) continue;
      const bound = await findBinding(ref.binding);
      const mod = bound?.mod;
      if (!mod && bound?.external && !legacyVirtual && dialect.onUnresolvedExternalCall) {
        dialect.onUnresolvedExternalCall(ctx, ref, node, options);
        continue;
      }
      const call = mod?.kind === "lusx" ? dialect.callSites.get(ref.name) : undefined;
      if (!call || !mod) continue;
      const site: TrackedSite = { ...call, id: sites.length, node, scope, host: mod, children: [] };
      sites.push(site);
      memo(groups, mod, () => []).push(site);
    }

    const baseRewriteHelpers = {
      ctx,
      moduleId,
      filePath,
      ast,
      code,
      references,
      resolved,
      findBinding,
      classifyModule,
      isFile,
      toPosixRelativeImport,
    };

    if (sites.length === 0) {
      if (legacyVirtual || !dialect.rewriteZeroSiteModule) return null;
      const ms = createMagicString(code);
      const changed = await dialect.rewriteZeroSiteModule({ ...baseRewriteHelpers, ms });
      if (!changed) return null;
      return {
        result: { code: ms.toString(), map: ms.generateMap({ source: filePath, hires: true }) },
        rules: null,
        usedDependencies: new Set(),
      };
    }

    const watched = new Set<string>();
    const usedDependencies = new Set<string>();
    const ownerDeps = collectRuntimeDeps(ast);
    const watch = (paths: Iterable<string>): void => {
      for (const path of paths) {
        if (watched.has(path)) continue;
        watched.add(path);
        ctx.addWatchFile?.(path);
      }
    };
    const localConsts = scanTopLevelConsts(ast, () => reassigned, dialect.arrowGetters);
    const runtimeExprs: AstNode[] = [];
    const ruleLists: (readonly RuleMeta[])[] = [];
    let ruleCompiler: LoadedCompiler | undefined;
    let hasPlans = false;

    for (const [host, rootSites] of groups) {
      const compiler = await dialect.loadCompiler(host, compilerConfig);
      watch(compiler.watched);
      const { planner, darkMode } = compiler;
      const { project } = moduleProjector(
        ctx,
        moduleId,
        ast,
        ownerDeps,
        bindings,
        localConsts,
        moduleScope!,
        host,
        compiler,
        watch,
        usedDependencies,
        findBinding,
      );
      const runtime = (node: AstNode): ExprNode => {
        const id = runtimeExprs.length;
        runtimeExprs.push(node);
        return { $: "runtime", exprId: id, hasIifeHazard: hasIifeHazard(node) };
      };
      const inputs: CallSiteInput[] = [];
      for (const site of rootSites) {
        const { node, scope, kind, arity, emission } = site;
        const { start, arguments: args } = node;
        const unsupported = (reason: string): ExprNode => ({ $: "unsupported", start, reason });
        const target: AstNode | null = emission === "targetInline" ? args[0] : null;
        let decls: ExprNode | null = null;
        if (
          node.optional ||
          args.length !== arity ||
          args.some((arg: AstNode) => arg.type === "SpreadElement")
        ) {
          decls = unsupported("unsupported argument list");
        } else if (dialect.prepareCallSite) {
          decls = await dialect.prepareCallSite(ctx, moduleId, site, {
            resolveImport,
            unsupported,
          });
        }
        site.target = target;
        decls ??= (await project(args[arity - 1], scope, { start, runtime }))!;
        inputs.push({
          siteId: site.id,
          kind,
          start,
          targetHasIifeHazard: Boolean(target) && hasIifeHazard(target!),
          decls,
        });
      }
      const plan = planner.planModule(inputs, darkMode);
      const policy = options.onUnsupported ?? dialect.defaultOnUnsupported;
      for (const diag of plan.diagnostics) {
        if (policy === "error") ctx.error(diag.message, diag.start);
        else ctx.warn(diag.message, diag.start);
      }
      for (const sitePlan of plan.sites) {
        const site = sites[sitePlan.siteId];
        site.plan = sitePlan;
        site.compiler = compiler;
        hasPlans = true;
      }
      if (plan.rules.length > 0) {
        ruleCompiler ??= compiler;
        ruleLists.push(plan.rules);
      }
    }
    watch(usedDependencies);
    if (!hasPlans) return { result: null, rules: null, usedDependencies };

    const ms = createMagicString(code);
    const imports = new Map<string, string>();
    const hoisted: string[] = [];
    const hostState = dialect.prepareHosts
      ? await dialect.prepareHosts(ctx, moduleId, filePath, groups.keys(), {
          classifyModule,
          isFile,
          toPosixRelativeImport,
        })
      : null;
    const helperImport = (spec: string, base: string) => memo(imports, spec, () => fresh!(base));
    const rewriteSite = (site: TrackedSite): SiteEdit[] => {
      const edits = site.children.flatMap(rewriteSite);
      const { plan, node } = site;
      if (!plan) return edits;
      let dynamic = false;
      for (const step of plan.evalSteps) {
        if (step.survivingTargets.length > 0) {
          dynamic = true;
          break;
        }
      }
      const hasEvalSteps = plan.evalSteps.length > 0;
      const { rt, extra } = dialect.resolveSiteHelpers(site, {
        dynamic,
        hasEvalSteps,
        filePath,
        hostState,
        helperImport,
        toPosixRelativeImport,
      });
      const { start, end } = node;
      const used = new Set<string>();
      const usedMemberProps = new Map<string, Set<string> | null>();
      let text = emitSite(
        site,
        runtimeExprs,
        (expr) => sliceExpression(code, expr, edits, references, used, usedMemberProps),
        fresh!,
        rt,
        extra,
        hoisted,
        dialect,
      );
      if (text.startsWith("(") && statementStarts.has(start)) text = ";" + text;
      return [{ start, end, text, used, usedMemberProps }];
    };

    const edits = nestCallSites(sites).flatMap(rewriteSite);
    for (const { start, end, text } of edits) ms.overwrite(start, end, text);
    if (dialect.rewriteModuleImports) {
      await dialect.rewriteModuleImports({ ...baseRewriteHelpers, ms, edits });
    }
    if (imports.size || hoisted.length) {
      const lines = Array.from(
        imports,
        ([spec, name]) => `import * as ${name} from ${JSON.stringify(spec)};`,
      );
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
