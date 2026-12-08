// Pure TypeScript extraction planner. Runtime expressions are opaque adapter-owned handles.
import {
  type CArg,
  type ConditionSpec,
  type ParamArg,
  type VarSetterSpec,
  evalCCall,
  evalCConst,
  evalCondition,
  evalStaticConst,
  evalStaticParam,
  lookupCondition,
  lookupDynamicExclusion,
  lookupDynamicRecipe,
  lookupParamUtil,
  lookupUnset,
  lookupVarSetter,
} from "../generated/catalog.ts";
import { normalizeVarName } from "./fmt.ts";
import { computeRuleMeta, conditionKey, makeSlotKey, renderStylesheet } from "./fold.ts";
import { hashVar } from "./hash.ts";
import type {
  CallKind,
  CallSiteInput,
  Condition,
  DarkMode,
  Decl,
  Diagnostic,
  DynOperand,
  DynTarget,
  EvalStep,
  ExprNode,
  FmtKind,
  ModulePlan,
  ParamType,
  RuleMeta,
  SitePlan,
} from "./ir.ts";

export function callKindLabel(kind: CallKind): string {
  return kind;
}

export function darkMedia(): DarkMode {
  return { kind: "media" };
}

export function darkClass(): DarkMode {
  return { kind: "class" };
}

export function darkSelector(selector: string): DarkMode {
  return { kind: "selector", selector };
}

export function renderCss(rules: Iterable<RuleMeta>): string {
  return renderStylesheet(rules);
}

interface Placement {
  readonly conds: readonly Condition[];
  readonly slot: string;
  readonly prop: string;
}

type PendingSlot =
  | { readonly $: "static"; readonly place: Placement; readonly value: string }
  | { readonly $: "dynamic"; readonly place: Placement; readonly step: number }
  | { readonly $: "tombstone" };

interface Stage {
  readonly slots: Map<string, PendingSlot>;
  readonly steps: EvalStep[];
  hasHazard: boolean;
}

interface Inputs {
  readonly ids: number[];
  hasHazard: boolean;
}

type Result<T> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: Diagnostic };

type Value =
  | { readonly $: "fixed"; readonly arg: ParamArg }
  | { readonly $: "dynamic"; readonly operand: DynOperand };

function ok<T>(value: T): Result<T> {
  return { ok: true, value };
}

function err<T>(error: Diagnostic): Result<T> {
  return { ok: false, error };
}

function unsupported(start: number, reason: string): Diagnostic {
  return { start, severity: "warn", code: "LUSX_UNSUPPORTED_EXPR", message: reason };
}

function unsupportedDynamic(start: number, reason: string): Diagnostic {
  return { start, severity: "warn", code: "LUSX_UNSUPPORTED_DYNAMIC", message: reason };
}

function putDecl(stage: Stage, conds: readonly Condition[], decl: Decl): void {
  switch (decl.$) {
    case "atom": {
      const key = makeSlotKey(conds, decl.slot);
      stage.slots.set(key, {
        $: "static",
        place: { conds, slot: decl.slot, prop: decl.prop },
        value: decl.value,
      });
      break;
    }
    case "var": {
      const slot = `var:${decl.name}`;
      const key = makeSlotKey(conds, slot);
      stage.slots.set(key, {
        $: "static",
        place: { conds, slot, prop: decl.name },
        value: decl.value,
      });
      break;
    }
    case "many": {
      for (const item of decl.items) putDecl(stage, conds, item);
      break;
    }
    case "unset": {
      for (const slot of decl.slots) {
        stage.slots.set(makeSlotKey(conds, slot), { $: "tombstone" });
      }
      break;
    }
    case "cond": {
      const nextConds = conds.length === 0 ? [decl.cond] : [...conds, decl.cond];
      for (const item of decl.decls) putDecl(stage, nextConds, item);
      break;
    }
  }
}

function collectInput(inputs: Inputs, node: ExprNode): Result<Inputs> {
  switch (node.$) {
    case "runtime":
      inputs.ids.push(node.exprId);
      if (node.hasIifeHazard) inputs.hasHazard = true;
      return ok(inputs);
    case "unsupported":
      return err(unsupported(node.start, node.reason));
    case "c_call":
    case "s_call": {
      for (const arg of node.args) {
        const res = collectInput(inputs, arg);
        if (!res.ok) return res;
      }
      return ok(inputs);
    }
    case "lit_list": {
      for (const item of node.items) {
        const res = collectInput(inputs, item);
        if (!res.ok) return res;
      }
      return ok(inputs);
    }
    default:
      return ok(inputs);
  }
}

function addStep(
  stage: Stage,
  conds: readonly Condition[],
  inputs: Inputs,
  fmt: FmtKind,
  operands: readonly DynOperand[],
  targets: readonly { readonly slot: string; readonly prop: string }[],
): void {
  const index = stage.steps.length;
  for (const target of targets) {
    const key = makeSlotKey(conds, target.slot);
    stage.slots.set(key, {
      $: "dynamic",
      place: { conds, slot: target.slot, prop: target.prop },
      step: index,
    });
  }
  stage.steps.push({
    evalExprIds: inputs.ids,
    fmt,
    operands,
    survivingTargets: [],
  });
  if (inputs.hasHazard) stage.hasHazard = true;
}

function toOperand(value: Value): DynOperand {
  if (value.$ === "dynamic") return value.operand;
  switch (value.arg.$) {
    case "int":
      return { $: "int", value: value.arg.value };
    case "float":
      return { $: "float", value: value.arg.value };
    case "string":
    case "var_name":
      return { $: "string", value: value.arg.value };
  }
}

function evalColor(name: string, args: readonly CArg[], start: number): Result<Value> {
  const res = evalCCall(name, args);
  return res.ok
    ? ok({ $: "fixed", arg: { $: "string", value: res.value } })
    : err(unsupported(start, res.error));
}

function lowerArg(node: ExprNode, param: ParamType, invalid: Diagnostic): Result<Value> {
  if (node.$ === "runtime") {
    return ok({ $: "dynamic", operand: { $: "expr", exprId: node.exprId } });
  }
  switch (param) {
    case "Int":
      return node.$ === "lit_int"
        ? ok({ $: "fixed", arg: { $: "int", value: node.value } })
        : err(invalid);
    case "Float":
      return node.$ === "lit_float" || node.$ === "lit_int"
        ? ok({ $: "fixed", arg: { $: "float", value: node.value } })
        : err(invalid);
    case "String":
      return node.$ === "lit_string"
        ? ok({ $: "fixed", arg: { $: "string", value: node.value } })
        : err(invalid);
    case "LenVar":
      return node.$ === "len_var"
        ? ok({ $: "fixed", arg: { $: "var_name", value: node.name } })
        : err(invalid);
    case "Color":
      if (node.$ === "c_const") {
        const css = evalCConst(node.name);
        return css !== undefined
          ? ok({ $: "fixed", arg: { $: "string", value: css } })
          : err(unsupported(invalid.start, `unknown color c.${node.name}`));
      }
      if (node.$ === "c_call") {
        return lowerColor(node.name, node.args, invalid.start);
      }
      return err(invalid);
  }
}

function lowerArgs(
  params: readonly ParamType[],
  args: readonly ExprNode[],
  invalid: Diagnostic,
): Result<Value[]> {
  if (params.length !== args.length) return err(invalid);
  const out: Value[] = [];
  for (let i = 0; i < params.length; i++) {
    const res = lowerArg(args[i], params[i], invalid);
    if (!res.ok) return res;
    out.push(res.value);
  }
  return ok(out);
}

function lowerColor(name: string, args: readonly ExprNode[], start: number): Result<Value> {
  const invalid = unsupported(start, `invalid c.${name} arguments`);
  if (name === "alpha" && args.length === 2) {
    const baseRes = lowerArg(args[0], "Color", invalid);
    if (!baseRes.ok) return baseRes;
    const pctRes = lowerArg(args[1], "Int", invalid);
    if (!pctRes.ok) return pctRes;
    if (
      baseRes.value.$ === "fixed" &&
      baseRes.value.arg.$ === "string" &&
      pctRes.value.$ === "fixed" &&
      pctRes.value.arg.$ === "int"
    ) {
      return evalColor(
        name,
        [
          { $: "string", value: baseRes.value.arg.value },
          { $: "int", value: pctRes.value.arg.value },
        ],
        start,
      );
    }
    return ok({
      $: "dynamic",
      operand: {
        $: "color_alpha",
        color: toOperand(baseRes.value),
        alpha: toOperand(pctRes.value),
      },
    });
  }

  if (name === "hex" && args.length === 1) {
    const a0 = args[0];
    if (a0.$ === "lit_string") return evalColor(name, [{ $: "string", value: a0.value }], start);
    if (a0.$ === "runtime") return ok({ $: "dynamic", operand: { $: "expr", exprId: a0.exprId } });
    return err(invalid);
  }

  if (name === "var" && args.length === 1) {
    const a0 = args[0];
    if (a0.$ === "color_var") return evalColor(name, [{ $: "string", value: a0.name }], start);
    if (a0.$ === "runtime") {
      return err(unsupportedDynamic(start, `c.${name} requires a static argument`));
    }
    return err(invalid);
  }

  if (name === "oklch") {
    const res = lowerArgs(["Float", "Float", "Float"], args, invalid);
    if (!res.ok) return res;
    const [l, ch, h] = res.value;
    if (
      l.$ === "fixed" &&
      l.arg.$ === "float" &&
      ch.$ === "fixed" &&
      ch.arg.$ === "float" &&
      h.$ === "fixed" &&
      h.arg.$ === "float"
    ) {
      return evalColor(
        name,
        [
          { $: "float", value: l.arg.value },
          { $: "float", value: ch.arg.value },
          { $: "float", value: h.arg.value },
        ],
        start,
      );
    }
    return ok({
      $: "dynamic",
      operand: {
        $: "color_oklch",
        l: toOperand(l),
        ch: toOperand(ch),
        h: toOperand(h),
      },
    });
  }

  return err(invalid);
}

function putStaticParam(
  stage: Stage,
  conds: readonly Condition[],
  name: string,
  values: readonly Value[],
  invalid: Diagnostic,
): Result<Stage> {
  const args: ParamArg[] = [];
  for (const v of values) {
    if (v.$ !== "fixed") return err(invalid);
    args.push(v.arg);
  }
  const evaluated = evalStaticParam(name, args);
  if (!evaluated.ok) return err(unsupported(invalid.start, evaluated.error));
  putDecl(stage, conds, evaluated.value);
  return ok(stage);
}

function walkVarSetter(
  stage: Stage,
  conds: readonly Condition[],
  setter: VarSetterSpec,
  args: readonly ExprNode[],
  inputs: Inputs,
  invalid: Diagnostic,
): Result<Stage> {
  const param: ParamType =
    setter.fmt === "color"
      ? "Color"
      : setter.fmt === "px"
        ? "Int"
        : setter.fmt === "rem"
          ? "Float"
          : "String";

  if (args.length === 2) {
    const [a0, a1] = args;
    if (
      (setter.varKind === "ColorVar" && a0.$ === "color_var") ||
      (setter.varKind === "LenVar" && a0.$ === "len_var")
    ) {
      const valRes = lowerArg(a1, param, invalid);
      if (!valRes.ok) return valRes;
      if (valRes.value.$ === "fixed") {
        return putStaticParam(
          stage,
          conds,
          setter.name,
          [{ $: "fixed", arg: { $: "var_name", value: a0.name } }, valRes.value],
          invalid,
        );
      }
      const normalized = normalizeVarName(a0.name);
      addStep(
        stage,
        conds,
        inputs,
        setter.fmt,
        [valRes.value.operand],
        [{ slot: `var:${normalized}`, prop: normalized }],
      );
      return ok(stage);
    }
    if (a0.$ === "runtime") {
      return err(
        unsupportedDynamic(invalid.start, `s.${setter.name} requires a static variable token`),
      );
    }
  }
  return err(invalid);
}

function walkUtility(
  stage: Stage,
  conds: readonly Condition[],
  name: string,
  args: readonly ExprNode[],
  start: number,
): Result<Stage> {
  const inputs: Inputs = { ids: [], hasHazard: false };
  for (const arg of args) {
    const res = collectInput(inputs, arg);
    if (!res.ok) return res;
  }
  const invalid = unsupported(start, `invalid s.${name} arguments`);
  const setter = lookupVarSetter(name);
  if (setter) {
    return walkVarSetter(stage, conds, setter, args, inputs, invalid);
  }
  if (inputs.ids.length === 0) {
    const spec = lookupParamUtil(name);
    if (!spec) return err(unsupported(start, `unknown utility s.${name}`));
    const lowered = lowerArgs(spec.params, args, invalid);
    if (!lowered.ok) return lowered;
    return putStaticParam(stage, conds, name, lowered.value, invalid);
  }
  const exclusion = lookupDynamicExclusion(name);
  if (exclusion !== undefined) {
    return err(
      unsupportedDynamic(start, `s.${name} does not support dynamic arguments (${exclusion})`),
    );
  }
  const recipe = lookupDynamicRecipe(name);
  if (!recipe) {
    return err(unsupportedDynamic(start, `s.${name} does not support dynamic arguments`));
  }
  const lowered = lowerArgs(recipe.params, args, invalid);
  if (!lowered.ok) return lowered;
  addStep(stage, conds, inputs, recipe.fmt, lowered.value.map(toOperand), recipe.targets);
  return ok(stage);
}

function walkCondition(
  stage: Stage,
  conds: readonly Condition[],
  spec: ConditionSpec,
  args: readonly ExprNode[],
  start: number,
): Result<Stage> {
  const context = `s.${spec.name}`;
  const params = args.slice(0, spec.arity);
  const body = args.slice(spec.arity);
  if (body.length === 1 && body[0].$ === "lit_list") {
    const paramStrings: string[] = [];
    for (const arg of params) {
      if (arg.$ === "lit_string") {
        paramStrings.push(arg.value);
      } else if (arg.$ === "unsupported") {
        return err(unsupported(arg.start, arg.reason));
      } else if (arg.$ === "runtime") {
        return err(unsupportedDynamic(start, `${context} requires static condition arguments`));
      } else {
        return err(unsupported(start, `${context} requires static string condition arguments`));
      }
    }
    const evaluated = evalCondition(spec.name, paramStrings, []);
    if (!evaluated.ok) return err(unsupported(start, evaluated.error));
    const nextConds = conds.length === 0 ? [evaluated.value] : [...conds, evaluated.value];
    return walkList(stage, body[0].items, nextConds, start);
  }
  if (body.length >= 1 && body[0].$ === "unsupported") {
    return err(unsupported(body[0].start, body[0].reason));
  }
  return err(unsupported(start, `${context} requires a statically known declaration list`));
}

function walkList(
  stage: Stage,
  items: readonly ExprNode[],
  conds: readonly Condition[],
  start: number,
): Result<Stage> {
  for (const node of items) {
    switch (node.$) {
      case "s_const": {
        const decl = evalStaticConst(node.name);
        if (decl) {
          putDecl(stage, conds, decl);
          break;
        }
        const slots = lookupUnset(node.name);
        if (slots) {
          putDecl(stage, conds, { $: "unset", slots });
          break;
        }
        return err(unsupported(start, `unknown declaration s.${node.name}`));
      }
      case "s_call": {
        const condSpec = lookupCondition(node.name);
        const res = condSpec
          ? walkCondition(stage, conds, condSpec, node.args, start)
          : walkUtility(stage, conds, node.name, node.args, start);
        if (!res.ok) return res;
        break;
      }
      case "unsupported":
        return err(unsupported(node.start, node.reason));
      default:
        return err(unsupported(start, "declaration is not a recognized lusx/s utility"));
    }
  }
  return ok(stage);
}

function planSite(
  site: CallSiteInput,
  mode: DarkMode,
): Result<{ readonly plan: SitePlan; readonly rules: readonly RuleMeta[] }> {
  const stage: Stage = {
    slots: new Map(),
    steps: [],
    hasHazard: false,
  };

  if (site.decls.$ === "lit_list") {
    const res = walkList(stage, site.decls.items, [], site.start);
    if (!res.ok) return res;
  } else if (site.decls.$ === "unsupported") {
    return err(unsupported(site.decls.start, site.decls.reason));
  } else {
    return err(unsupported(site.start, "declarations are not a statically known list"));
  }

  // A slot keeps its first insertion position (native JS Map order),
  // and only its last writer emits CSS.
  const slotOrder: string[] = [];
  const staticSlots: [string, string | null][] = [];
  const inlineClasses: string[] = [];
  const targetsByStep = new Map<number, DynTarget[]>();
  const rules: RuleMeta[] = [];
  let nextStep = 0;
  let reordered = false;

  for (const [key, slot] of stage.slots) {
    slotOrder.push(key);
    switch (slot.$) {
      case "tombstone":
        staticSlots.push([key, null]);
        break;
      case "static": {
        const rule = computeRuleMeta(
          slot.place.conds,
          slot.place.slot,
          slot.place.prop,
          slot.value,
          mode,
        );
        staticSlots.push([key, rule.cls]);
        inlineClasses.push(rule.cls);
        rules.push(rule);
        break;
      }
      case "dynamic": {
        const varName = hashVar(conditionKey(slot.place.conds), slot.place.slot);
        const rule = computeRuleMeta(
          slot.place.conds,
          slot.place.slot,
          slot.place.prop,
          `var(${varName})`,
          mode,
        );
        const target: DynTarget = { slotKey: key, cls: rule.cls, varName, direct: false };
        if (rule.cls !== "") inlineClasses.push(rule.cls);
        rules.push(rule);
        const existing = targetsByStep.get(slot.step);
        if (existing) {
          existing.push(target);
        } else {
          targetsByStep.set(slot.step, [target]);
          if (slot.step !== nextStep) reordered = true;
          nextStep++;
        }
        break;
      }
    }
  }

  const needsIife = reordered || nextStep !== stage.steps.length;
  const hasHazard = site.targetHasIifeHazard || stage.hasHazard;
  if (needsIife && hasHazard) {
    return err({
      start: site.start,
      severity: "warn",
      code: "LUSX_IIFE_HAZARD",
      message:
        "preserving evaluation order would move await, yield, arguments, or super into an IIFE",
    });
  }

  const evalSteps: EvalStep[] = stage.steps.map((step, index) => ({
    evalExprIds: step.evalExprIds,
    fmt: step.fmt,
    operands: step.operands,
    survivingTargets: targetsByStep.get(index) ?? [],
  }));

  const allEvalExprIds: number[] = [];
  for (const step of evalSteps) {
    for (const id of step.evalExprIds) allEvalExprIds.push(id);
  }

  return ok({
    plan: {
      siteId: site.siteId,
      kind: site.kind,
      staticSlots,
      evalSteps,
      needsIife,
      allEvalExprIds,
      inlineClasses,
      slotOrder,
    },
    rules,
  });
}

export function planModule(sites: readonly CallSiteInput[], darkMode: DarkMode): ModulePlan {
  const planned: SitePlan[] = [];
  const rules = new Map<string, RuleMeta>();
  const diagnostics: Diagnostic[] = [];

  for (const site of sites) {
    const res = planSite(site, darkMode);
    if (res.ok) {
      planned.push(res.value.plan);
      for (const rule of res.value.rules) {
        rules.set(rule.canonicalKey, rule);
      }
    } else {
      const diag = res.error;
      diagnostics.push({
        start: diag.start,
        severity: diag.severity,
        code: diag.code,
        message: `[lusx] Unable to statically extract ${callKindLabel(site.kind)}: ${diag.message}; runtime fallback will emit classes without CSS.`,
      });
    }
  }

  return {
    sites: planned,
    rules: [...rules.values()],
    diagnostics,
  };
}
