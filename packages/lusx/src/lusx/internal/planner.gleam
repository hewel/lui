/// Pure extraction planner. Runtime expressions are opaque adapter-owned handles.
import gleam as prelude
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/result
import lusx/internal/catalog
import lusx/internal/fmt
import lusx/internal/fold
import lusx/internal/hash
import lusx/internal/ir

pub type CallKind {
  StyleCall
  InlineCall
  PartInlineCall
}

pub type ExprNode {
  LitString(value: String)
  LitInt(value: Int)
  LitFloat(value: Float)
  LitBool(value: Bool)
  LitList(items: List(ExprNode))
  LusxCConst(name: String)
  LusxCCall(name: String, args: List(ExprNode))
  LusxSConst(name: String)
  LusxSCall(name: String, args: List(ExprNode))
  LusxColorVar(name: String)
  LusxLenVar(name: String)
  RuntimeExpr(expr_id: Int, has_iife_hazard: Bool)
  UnsupportedExpr(start: Int, reason: String)
}

pub type CallSiteInput {
  CallSiteInput(
    site_id: Int,
    kind: CallKind,
    start: Int,
    target_has_iife_hazard: Bool,
    decls: ExprNode,
  )
}

pub type DynOperand {
  OpExpr(expr_id: Int)
  OpString(value: String)
  OpInt(value: Int)
  OpFloat(value: Float)
  OpColorAlpha(color: DynOperand, alpha: DynOperand)
  OpColorOklch(l: DynOperand, ch: DynOperand, h: DynOperand)
}

pub type DynTarget {
  DynTarget(slot_key: String, cls: String, var_name: String, direct: Bool)
}

pub type EvalStep {
  EvalStep(
    eval_expr_ids: List(Int),
    fmt: catalog.FmtKind,
    operands: List(DynOperand),
    surviving_targets: List(DynTarget),
  )
}

pub type SitePlan {
  SitePlan(
    site_id: Int,
    kind: CallKind,
    static_slots: List(#(String, Option(String))),
    eval_steps: List(EvalStep),
    needs_iife: Bool,
    all_eval_expr_ids: List(Int),
    inline_classes: List(String),
  )
}

pub type DiagSeverity {
  Warn
  Error
}

pub type Diagnostic {
  Diagnostic(start: Int, severity: DiagSeverity, code: String, message: String)
}

pub type ModulePlan {
  ModulePlan(
    sites: List(SitePlan),
    rules: List(ir.RuleMeta),
    diagnostics: List(Diagnostic),
  )
}

pub fn plan_module(
  sites: List(CallSiteInput),
  dark_mode: ir.DarkMode,
) -> ModulePlan {
  let #(planned, rules, diagnostics) =
    list.fold(sites, #([], dict.new(), []), fn(acc, site) {
      let #(plans, rules, diags) = acc
      case plan_site(site, dark_mode) {
        Ok(#(plan, site_rules)) -> {
          let rules =
            list.fold(site_rules, rules, fn(rules, rule) {
              dict.insert(rules, rule.canonical_key, rule)
            })
          #([plan, ..plans], rules, diags)
        }
        prelude.Error(diag) -> {
          let kind = case site.kind {
            StyleCall -> "style"
            InlineCall -> "inline"
            PartInlineCall -> "part_inline"
          }
          let message =
            "[lusx] Unable to statically extract "
            <> kind
            <> ": "
            <> diag.message
            <> "; runtime fallback will emit classes without CSS."
          #(plans, rules, [Diagnostic(..diag, message: message), ..diags])
        }
      }
    })
  ModulePlan(
    list.reverse(planned),
    dict.values(rules),
    list.reverse(diagnostics),
  )
}

pub fn render_css(rules: List(ir.RuleMeta)) -> String {
  fold.render_stylesheet(rules)
}

pub fn dark_media() -> ir.DarkMode {
  ir.DarkMedia
}

pub fn dark_class() -> ir.DarkMode {
  ir.DarkClass
}

pub fn dark_selector(s: String) -> ir.DarkMode {
  ir.DarkSelector(s)
}

type Placement {
  Placement(conds: List(ir.Condition), slot: ir.Slot, prop: String)
}

type PendingSlot {
  StaticSlot(place: Placement, value: String)
  DynamicSlot(place: Placement, step: Int)
  Tombstone
}

type Stage {
  Stage(
    slots: Dict(String, PendingSlot),
    slot_keys_rev: List(String),
    steps_rev: List(EvalStep),
    step_count: Int,
    has_hazard: Bool,
  )
}

fn put_slot(stage: Stage, key: String, value: PendingSlot) -> Stage {
  let keys = case dict.has_key(stage.slots, key) {
    True -> stage.slot_keys_rev
    False -> [key, ..stage.slot_keys_rev]
  }
  Stage(
    ..stage,
    slots: dict.insert(stage.slots, key, value),
    slot_keys_rev: keys,
  )
}

fn put_decl(stage: Stage, conds: List(ir.Condition), decl: ir.Decl) -> Stage {
  case decl {
    ir.Atom(slot, prop, value) ->
      put_slot(
        stage,
        fold.make_slot_key(conds, slot),
        StaticSlot(Placement(conds, slot, prop), value),
      )
    ir.VarSet(name, value) ->
      put_decl(stage, conds, ir.Atom(ir.VarSlot(name), name, value))
    ir.Many(items) ->
      list.fold(items, stage, fn(stage, item) { put_decl(stage, conds, item) })
    ir.Unset(slots) ->
      list.fold(slots, stage, fn(stage, slot) {
        put_slot(stage, fold.make_slot_key(conds, slot), Tombstone)
      })
    ir.Cond(cond, items) ->
      put_decl(stage, list.append(conds, [cond]), ir.Many(items))
  }
}

type Inputs {
  Inputs(ids_rev: List(Int), has_hazard: Bool)
}

fn collect_input(inputs: Inputs, node: ExprNode) -> Result(Inputs, Diagnostic) {
  case node {
    RuntimeExpr(id, hazard) ->
      Ok(Inputs([id, ..inputs.ids_rev], inputs.has_hazard || hazard))
    UnsupportedExpr(start, reason) -> prelude.Error(unsupported(start, reason))
    LusxCCall(_, args) | LusxSCall(_, args) | LitList(args) ->
      list.try_fold(args, inputs, collect_input)
    _ -> Ok(inputs)
  }
}

fn add_step(
  stage: Stage,
  conds: List(ir.Condition),
  inputs: Inputs,
  fmt: catalog.FmtKind,
  operands: List(DynOperand),
  targets: List(catalog.DynTargetSpec),
) -> Stage {
  let index = stage.step_count
  let stage =
    list.fold(targets, stage, fn(stage, target) {
      let key = fold.make_slot_key(conds, target.slot)
      put_slot(
        stage,
        key,
        DynamicSlot(Placement(conds, target.slot, target.prop), index),
      )
    })
  let step = EvalStep(list.reverse(inputs.ids_rev), fmt, operands, [])
  Stage(
    ..stage,
    steps_rev: [step, ..stage.steps_rev],
    step_count: index + 1,
    has_hazard: stage.has_hazard || inputs.has_hazard,
  )
}

fn unsupported(start: Int, reason: String) -> Diagnostic {
  Diagnostic(start, Warn, "LUSX_UNSUPPORTED_EXPR", reason)
}

fn unsupported_dynamic(start: Int, reason: String) -> Diagnostic {
  Diagnostic(start, Warn, "LUSX_UNSUPPORTED_DYNAMIC", reason)
}

type Value {
  Fixed(arg: catalog.ParamArg)
  Dynamic(operand: DynOperand)
}

fn operand(value: Value) -> DynOperand {
  case value {
    Fixed(catalog.ArgInt(n)) -> OpInt(n)
    Fixed(catalog.ArgFloat(n)) -> OpFloat(n)
    Fixed(catalog.ArgString(s)) | Fixed(catalog.ArgVarName(s)) -> OpString(s)
    Dynamic(op) -> op
  }
}

fn lower_arg(
  node: ExprNode,
  param: catalog.ParamType,
  invalid: Diagnostic,
) -> Result(Value, Diagnostic) {
  case param, node {
    _, RuntimeExpr(id, _) -> Ok(Dynamic(OpExpr(id)))
    catalog.ParamInt, LitInt(n) -> Ok(Fixed(catalog.ArgInt(n)))
    catalog.ParamFloat, LitFloat(n) -> Ok(Fixed(catalog.ArgFloat(n)))
    // The adapter sees JS numbers, so integral floats can arrive as LitInt.
    catalog.ParamFloat, LitInt(n) ->
      Ok(Fixed(catalog.ArgFloat(int.to_float(n))))
    catalog.ParamString, LitString(s) -> Ok(Fixed(catalog.ArgString(s)))
    catalog.ParamLenVar, LusxLenVar(name) -> Ok(Fixed(catalog.ArgVarName(name)))
    catalog.ParamColor, LusxCConst(name) ->
      case catalog.eval_c_const(name) {
        Some(css) -> Ok(Fixed(catalog.ArgString(css)))
        None ->
          prelude.Error(unsupported(invalid.start, "unknown color c." <> name))
      }
    catalog.ParamColor, LusxCCall(name, args) ->
      lower_color(name, args, invalid.start)
    _, _ -> prelude.Error(invalid)
  }
}

fn lower_args(
  params: List(catalog.ParamType),
  args: List(ExprNode),
  invalid: Diagnostic,
  acc: List(Value),
) -> Result(List(Value), Diagnostic) {
  case params, args {
    [], [] -> Ok(list.reverse(acc))
    [param, ..params], [arg, ..args] -> {
      use value <- result.try(lower_arg(arg, param, invalid))
      lower_args(params, args, invalid, [value, ..acc])
    }
    _, _ -> prelude.Error(invalid)
  }
}

fn eval_color(
  name: String,
  args: List(catalog.CArg),
  start: Int,
) -> Result(Value, Diagnostic) {
  catalog.eval_c_call(name, args)
  |> result.map(fn(css) { Fixed(catalog.ArgString(css)) })
  |> result.map_error(fn(reason) { unsupported(start, reason) })
}

fn lower_color(
  name: String,
  args: List(ExprNode),
  start: Int,
) -> Result(Value, Diagnostic) {
  let invalid = unsupported(start, "invalid c." <> name <> " arguments")
  case name, args {
    "alpha", [base, pct] -> {
      use base <- result.try(lower_arg(base, catalog.ParamColor, invalid))
      use pct <- result.try(lower_arg(pct, catalog.ParamInt, invalid))
      case base, pct {
        Fixed(catalog.ArgString(css)), Fixed(catalog.ArgInt(n)) ->
          eval_color(name, [catalog.CArgString(css), catalog.CArgInt(n)], start)
        _, _ -> Ok(Dynamic(OpColorAlpha(operand(base), operand(pct))))
      }
    }
    "hex", [LitString(value)] | "var", [LusxColorVar(value)] ->
      eval_color(name, [catalog.CArgString(value)], start)
    "hex", [RuntimeExpr(id, _)] -> Ok(Dynamic(OpExpr(id)))
    "oklch", _ -> {
      use values <- result.try(
        lower_args(
          [catalog.ParamFloat, catalog.ParamFloat, catalog.ParamFloat],
          args,
          invalid,
          [],
        ),
      )
      case values {
        [
          Fixed(catalog.ArgFloat(l)),
          Fixed(catalog.ArgFloat(ch)),
          Fixed(catalog.ArgFloat(h)),
        ] ->
          eval_color(
            name,
            [catalog.CArgFloat(l), catalog.CArgFloat(ch), catalog.CArgFloat(h)],
            start,
          )
        [l, ch, h] ->
          Ok(Dynamic(OpColorOklch(operand(l), operand(ch), operand(h))))
        _ -> prelude.Error(invalid)
      }
    }
    "var", [RuntimeExpr(_, _)] ->
      prelude.Error(unsupported_dynamic(
        start,
        "c." <> name <> " requires a static argument",
      ))
    _, _ -> prelude.Error(invalid)
  }
}

fn put_static_param(
  stage: Stage,
  conds: List(ir.Condition),
  name: String,
  values: List(Value),
  invalid: Diagnostic,
) -> Result(Stage, Diagnostic) {
  use args <- result.try(
    list.try_map(values, fn(value) {
      case value {
        Fixed(arg) -> Ok(arg)
        Dynamic(_) -> prelude.Error(invalid)
      }
    }),
  )
  catalog.eval_static_param(name, args)
  |> result.map(fn(decl) { put_decl(stage, conds, decl) })
  |> result.map_error(fn(reason) { unsupported(invalid.start, reason) })
}

fn walk_utility(
  stage: Stage,
  conds: List(ir.Condition),
  name: String,
  args: List(ExprNode),
  start: Int,
) -> Result(Stage, Diagnostic) {
  use inputs <- result.try(list.try_fold(args, Inputs([], False), collect_input))
  let invalid = unsupported(start, "invalid s." <> name <> " arguments")
  case catalog.lookup_var_setter(name) {
    Some(setter) -> walk_var_setter(stage, conds, setter, args, inputs, invalid)
    None ->
      case inputs.ids_rev {
        [] ->
          case catalog.lookup_param_util(name) {
            Some(spec) -> {
              use values <- result.try(
                lower_args(spec.params, args, invalid, []),
              )
              put_static_param(stage, conds, name, values, invalid)
            }
            None ->
              prelude.Error(unsupported(start, "unknown utility s." <> name))
          }
        _ ->
          case catalog.lookup_dynamic_exclusion(name) {
            Some(reason) ->
              prelude.Error(unsupported_dynamic(
                start,
                "s."
                  <> name
                  <> " does not support dynamic arguments ("
                  <> reason
                  <> ")",
              ))
            None ->
              case catalog.lookup_dynamic_recipe(name) {
                Some(recipe) -> {
                  use values <- result.try(
                    lower_args(recipe.params, args, invalid, []),
                  )
                  Ok(add_step(
                    stage,
                    conds,
                    inputs,
                    recipe.fmt,
                    list.map(values, operand),
                    recipe.targets,
                  ))
                }
                None ->
                  prelude.Error(unsupported_dynamic(
                    start,
                    "s." <> name <> " does not support dynamic arguments",
                  ))
              }
          }
      }
  }
}

fn walk_var_setter(
  stage: Stage,
  conds: List(ir.Condition),
  setter: catalog.VarSetterSpec,
  args: List(ExprNode),
  inputs: Inputs,
  invalid: Diagnostic,
) -> Result(Stage, Diagnostic) {
  let param = case setter.fmt {
    catalog.FmtColor -> catalog.ParamColor
    catalog.FmtPx -> catalog.ParamInt
    catalog.FmtRem -> catalog.ParamFloat
    _ -> catalog.ParamString
  }
  case setter.var_kind, args {
    "ColorVar", [LusxColorVar(name), value]
    | "LenVar", [LusxLenVar(name), value]
    -> {
      use value <- result.try(lower_arg(value, param, invalid))
      case value {
        Fixed(_) ->
          put_static_param(
            stage,
            conds,
            setter.name,
            [Fixed(catalog.ArgVarName(name)), value],
            invalid,
          )
        Dynamic(op) -> {
          let name = fmt.normalize_var_name(name)
          let target = catalog.DynTargetSpec(ir.VarSlot(name), name)
          Ok(add_step(stage, conds, inputs, setter.fmt, [op], [target]))
        }
      }
    }
    _, [RuntimeExpr(_, _), _] ->
      prelude.Error(unsupported_dynamic(
        invalid.start,
        "s." <> setter.name <> " requires a static variable token",
      ))
    _, _ -> prelude.Error(invalid)
  }
}

fn walk_condition(
  stage: Stage,
  conds: List(ir.Condition),
  spec: catalog.ConditionSpec,
  args: List(ExprNode),
  start: Int,
) -> Result(Stage, Diagnostic) {
  let context = "s." <> spec.name
  let #(params, body) = list.split(args, spec.arity)
  case body {
    [LitList(body)] -> {
      use params <- result.try(
        list.try_map(params, fn(arg) {
          case arg {
            LitString(value) -> Ok(value)
            UnsupportedExpr(start, reason) ->
              prelude.Error(unsupported(start, reason))
            RuntimeExpr(_, _) ->
              prelude.Error(unsupported_dynamic(
                start,
                context <> " requires static condition arguments",
              ))
            _ ->
              prelude.Error(unsupported(
                start,
                context <> " requires static string condition arguments",
              ))
          }
        }),
      )
      case catalog.eval_condition(spec.name, params, []) {
        Ok(ir.Cond(cond, _)) ->
          walk_list(stage, body, list.append(conds, [cond]), start)
        prelude.Error(reason) -> prelude.Error(unsupported(start, reason))
        Ok(_) ->
          prelude.Error(unsupported(
            start,
            "invalid " <> context <> " condition",
          ))
      }
    }
    [UnsupportedExpr(start, reason), ..] ->
      prelude.Error(unsupported(start, reason))
    _ ->
      prelude.Error(unsupported(
        start,
        context <> " requires a statically known declaration list",
      ))
  }
}

fn walk_list(
  stage: Stage,
  items: List(ExprNode),
  conds: List(ir.Condition),
  start: Int,
) -> Result(Stage, Diagnostic) {
  list.try_fold(items, stage, fn(stage, node) {
    case node {
      LusxSConst(name) ->
        case catalog.eval_static_const(name) {
          Some(decl) -> Ok(put_decl(stage, conds, decl))
          None ->
            case catalog.lookup_unset_slots(name) {
              Some(slots) -> Ok(put_decl(stage, conds, ir.Unset(slots)))
              None ->
                prelude.Error(unsupported(
                  start,
                  "unknown declaration s." <> name,
                ))
            }
        }
      LusxSCall(name, args) ->
        case catalog.lookup_condition(name) {
          Some(spec) -> walk_condition(stage, conds, spec, args, start)
          None -> walk_utility(stage, conds, name, args, start)
        }
      UnsupportedExpr(start, reason) ->
        prelude.Error(unsupported(start, reason))
      _ ->
        prelude.Error(unsupported(
          start,
          "declaration is not a recognized lusx/s utility",
        ))
    }
  })
}

type SlotOutput {
  SlotOutput(
    static_slots_rev: List(#(String, Option(String))),
    static_classes_rev: List(String),
    targets_rev: Dict(Int, List(DynTarget)),
    step_order_rev: List(Int),
    next_step: Int,
    reordered: Bool,
    rules: List(ir.RuleMeta),
  )
}

fn resolve_slot(
  out: SlotOutput,
  key: String,
  slot: PendingSlot,
  mode: ir.DarkMode,
) -> SlotOutput {
  case slot {
    Tombstone ->
      SlotOutput(..out, static_slots_rev: [#(key, None), ..out.static_slots_rev])
    StaticSlot(Placement(conds, slot, prop), value) -> {
      let rule = fold.compute_rule_meta(conds, slot, prop, value, mode)
      SlotOutput(
        ..out,
        static_slots_rev: [#(key, Some(rule.cls)), ..out.static_slots_rev],
        static_classes_rev: [rule.cls, ..out.static_classes_rev],
        rules: [rule, ..out.rules],
      )
    }
    DynamicSlot(Placement(conds, slot, prop), step) -> {
      let var_name =
        hash.hash_var(fold.condition_key(conds), ir.slot_to_id(slot))
      let rule =
        fold.compute_rule_meta(
          conds,
          slot,
          prop,
          "var(" <> var_name <> ")",
          mode,
        )
      let target = DynTarget(key, rule.cls, var_name, False)
      let rules = [rule, ..out.rules]
      case dict.get(out.targets_rev, step) {
        Ok(targets) ->
          SlotOutput(
            ..out,
            targets_rev: dict.insert(out.targets_rev, step, [target, ..targets]),
            rules: rules,
          )
        prelude.Error(_) ->
          SlotOutput(
            ..out,
            targets_rev: dict.insert(out.targets_rev, step, [target]),
            step_order_rev: [step, ..out.step_order_rev],
            next_step: out.next_step + 1,
            reordered: out.reordered || step != out.next_step,
            rules: rules,
          )
      }
    }
  }
}

fn plan_site(
  site: CallSiteInput,
  mode: ir.DarkMode,
) -> Result(#(SitePlan, List(ir.RuleMeta)), Diagnostic) {
  let init = Stage(dict.new(), [], [], 0, False)
  use stage <- result.try(case site.decls {
    LitList(items) -> walk_list(init, items, [], site.start)
    UnsupportedExpr(start, reason) -> prelude.Error(unsupported(start, reason))
    _ ->
      prelude.Error(unsupported(
        site.start,
        "declarations are not a statically known list",
      ))
  })

  // A slot keeps its first insertion position but only its last writer emits CSS.
  let out =
    list.fold(
      list.reverse(stage.slot_keys_rev),
      SlotOutput([], [], dict.new(), [], 0, False, []),
      fn(out, key) {
        let assert Ok(slot) = dict.get(stage.slots, key)
        resolve_slot(out, key, slot, mode)
      },
    )
  let needs_iife = out.reordered || out.next_step != stage.step_count
  let has_hazard = site.target_has_iife_hazard || stage.has_hazard
  case needs_iife && has_hazard {
    True ->
      prelude.Error(Diagnostic(
        site.start,
        Warn,
        "LUSX_IIFE_HAZARD",
        "preserving evaluation order would move await, yield, arguments, or super into an IIFE",
      ))
    False -> {
      let targets =
        dict.map_values(out.targets_rev, fn(_, targets) {
          list.reverse(targets)
        })
      let steps =
        list.index_map(list.reverse(stage.steps_rev), fn(step, index) {
          EvalStep(
            ..step,
            surviving_targets: result.unwrap(dict.get(targets, index), []),
          )
        })
      let inline_classes =
        list.fold(
          list.reverse(out.step_order_rev),
          out.static_classes_rev,
          fn(classes, index) {
            let assert Ok(targets) = dict.get(targets, index)
            list.fold(targets, classes, fn(classes, target) {
              case target.cls {
                "" -> classes
                cls -> [cls, ..classes]
              }
            })
          },
        )
      let plan =
        SitePlan(
          site.site_id,
          site.kind,
          list.reverse(out.static_slots_rev),
          steps,
          needs_iife,
          list.flat_map(steps, fn(step) { step.eval_expr_ids }),
          list.reverse(inline_classes),
        )
      Ok(#(plan, out.rules))
    }
  }
}
