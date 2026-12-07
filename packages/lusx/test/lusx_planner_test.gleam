import gleam/list
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import lusx/internal/catalog
import lusx/internal/planner.{
  type CallKind, type CallSiteInput, type ExprNode, type ModulePlan,
  CallSiteInput, Diagnostic, DynTarget, EvalStep, InlineAttrsCall, InlineCall,
  InlinePropsCall, LitFloat, LitInt, LitList, LitString, LusxCCall, LusxCConst,
  LusxColorVar, LusxLenVar, LusxSCall, LusxSConst, OpColorAlpha, OpColorOklch,
  OpExpr, OpFloat, OpInt, OpString, PartInlineCall, RuntimeExpr, StyleCall,
  UnsupportedExpr, Warn,
}

fn site(id: Int, kind: CallKind, decls: List(ExprNode)) -> CallSiteInput {
  CallSiteInput(id, kind, id * 10, False, LitList(decls))
}

fn plan(decls: List(ExprNode)) -> ModulePlan {
  planner.plan_module([site(1, StyleCall, decls)], planner.dark_media())
}

fn rule_keys(module: ModulePlan) -> List(String) {
  list.map(module.rules, fn(rule) { rule.canonical_key })
  |> list.sort(string.compare)
}

pub fn static_style_inline_and_part_inline_share_css_test() {
  let decls = [LusxSConst("flex"), LusxSCall("w_pct", [LitInt(50)])]
  let module =
    planner.plan_module(
      [
        site(1, StyleCall, decls),
        site(2, InlineCall, decls),
        site(3, PartInlineCall, decls),
      ],
      planner.dark_media(),
    )
  module.diagnostics |> should.equal([])
  module |> rule_keys |> should.equal(["|display|flex", "|width|50%"])
  let assert [style, inline, part] = module.sites
  let assert [#("display", Some("xyqma3hy")), #("w", Some(width_class))] =
    style.static_slots
  [style.kind, inline.kind, part.kind]
  |> should.equal([StyleCall, InlineCall, PartInlineCall])
  [style.site_id, inline.site_id, part.site_id] |> should.equal([1, 2, 3])
  list.each(module.sites, fn(site) {
    site.static_slots |> should.equal(style.static_slots)
    site.inline_classes |> should.equal(["xyqma3hy", width_class])
    site.eval_steps |> should.equal([])
    site.all_eval_expr_ids |> should.equal([])
    site.needs_iife |> should.be_false
  })
}

pub fn shorthand_overwrite_and_unset_only_emit_live_rules_test() {
  let module =
    plan([
      LusxSCall("p", [LitInt(6)]),
      LusxSCall("pt", [LitInt(0)]),
      LusxSConst("unset_pb"),
    ])
  let assert [site] = module.sites
  site.static_slots
  |> should.equal([
    #("pt", Some("x9g8au1y")),
    #("pr", Some("xldlnmlb")),
    #("pb", None),
    #("pl", Some("xrryoay4")),
  ])
  site.inline_classes |> should.equal(["x9g8au1y", "xldlnmlb", "xrryoay4"])
  module
  |> rule_keys
  |> should.equal([
    "|padding-left|1.5rem", "|padding-right|1.5rem", "|padding-top|0",
  ])
}

pub fn static_colors_and_catalog_condition_nesting_test() {
  let module =
    plan([
      LusxSCall("color", [
        LusxCCall("oklch", [LitFloat(0.5), LitFloat(0.2), LitInt(180)]),
      ]),
      LusxSCall("sm", [
        LitList([
          LusxSCall("hover", [
            LitList([
              LusxSCall("bg", [
                LusxCCall("alpha", [LusxCConst("blue_600"), LitInt(85)]),
              ]),
            ]),
          ]),
        ]),
      ]),
      LusxSCall("container", [
        LitString("card"),
        LitString("(width > 20rem)"),
        LitList([
          LusxSCall("media", [
            LitString("(orientation: landscape)"),
            LitList([
              LusxSCall("data", [
                LitString("size"),
                LitString("lg"),
                LitList([
                  LusxSCall("aria_expanded", [
                    LitList([
                      LusxSCall("aria", [
                        LitString("busy"),
                        LitString("true"),
                        LitList([
                          LusxSCall("bg", [
                            LusxCCall("var", [LusxColorVar("surface")]),
                          ]),
                          LusxSCall("border_color", [
                            LusxCCall("hex", [LitString("#123")]),
                          ]),
                        ]),
                      ]),
                    ]),
                  ]),
                ]),
              ]),
            ]),
          ]),
        ]),
      ]),
    ])
  module.diagnostics |> should.equal([])
  let prefix =
    "container:card:(width \\> 20rem)>media:(orientation: landscape)>data:size=lg>aria:expanded=true>aria:busy=true"
  module
  |> rule_keys
  |> should.equal([
    prefix <> "|background-color|var(--surface)",
    prefix <> "|border-color|#123",
    "sm>hover|background-color|color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
    "|color|oklch(0.5 0.2 180)",
  ])
  let css = planner.render_css(module.rules)
  css |> string.contains("@media (min-width: 40rem){") |> should.be_true
  css
  |> string.contains(
    "@media (orientation: landscape){@container card (width > 20rem){",
  )
  |> should.be_true
  css
  |> string.contains(
    "[aria-busy=\"true\"][aria-expanded=\"true\"][data-size=\"lg\"]{background-color:var(--surface)}",
  )
  |> should.be_true
}

pub fn dynamic_fraction_and_partial_color_alpha_test() {
  let module =
    plan([
      LusxSCall("w_frac", [RuntimeExpr(31, False), LitInt(2)]),
      LusxSCall("bg", [LusxCCall("alpha", [RuntimeExpr(17, False), LitInt(85)])]),
      LusxSCall("hover", [
        LitList([
          LusxSCall("bg", [
            LusxCCall("alpha", [LusxCConst("blue_600"), RuntimeExpr(9, False)]),
          ]),
          LusxSCall("color", [
            LusxCCall("alpha", [
              LusxCCall("alpha", [LusxCConst("blue_600"), LitInt(120)]),
              RuntimeExpr(4, False),
            ]),
          ]),
        ]),
      ]),
      LusxSCall("border_color", [
        LusxCCall("alpha", [RuntimeExpr(7, False), RuntimeExpr(3, False)]),
      ]),
    ])
  let assert [site] = module.sites
  let assert [
    EvalStep([31], catalog.FmtFrac, [OpExpr(31), OpInt(2)], [width]),
    EvalStep(
      [17],
      catalog.FmtColor,
      [OpColorAlpha(OpExpr(17), OpInt(85))],
      [base],
    ),
    EvalStep(
      [9],
      catalog.FmtColor,
      [OpColorAlpha(OpString("oklch(54.6% 0.245 262.881)"), OpExpr(9))],
      [hover],
    ),
    EvalStep(
      [4],
      catalog.FmtColor,
      [
        OpColorAlpha(
          OpString(
            "color-mix(in oklab, oklch(54.6% 0.245 262.881) 100%, transparent)",
          ),
          OpExpr(4),
        ),
      ],
      [nested],
    ),
    EvalStep(
      [7, 3],
      catalog.FmtColor,
      [OpColorAlpha(OpExpr(7), OpExpr(3))],
      [border],
    ),
  ] = site.eval_steps
  let assert DynTarget("w", _, "--x-gexw0q", False) = width
  let assert DynTarget("hover|bg", _, "--x-opx81e", False) = hover
  site.all_eval_expr_ids |> should.equal([31, 17, 9, 4, 7, 3])
  site.needs_iife |> should.be_false
  site.inline_classes
  |> should.equal([width.cls, base.cls, hover.cls, nested.cls, border.cls])
  module
  |> rule_keys
  |> should.equal([
    "hover|background-color|var(--x-opx81e)",
    "hover|color|var(" <> nested.var_name <> ")",
    "|background-color|var(" <> base.var_name <> ")",
    "|border-color|var(" <> border.var_name <> ")",
    "|width|var(--x-gexw0q)",
  ])
}

pub fn overwritten_steps_keep_evaluation_when_all_dynamic_targets_die_test() {
  let module =
    plan([
      LusxSCall("w_frac", [RuntimeExpr(9, False), RuntimeExpr(7, False)]),
      LusxSCall("w_px", [RuntimeExpr(5, False)]),
      LusxSConst("w_full"),
      LusxSCall("h_px", [RuntimeExpr(2, False)]),
      LusxSConst("unset_h"),
    ])
  let assert [site] = module.sites
  let assert [
    EvalStep([9, 7], catalog.FmtFrac, [OpExpr(9), OpExpr(7)], []),
    EvalStep([5], catalog.FmtPx, [OpExpr(5)], []),
    EvalStep([2], catalog.FmtPx, [OpExpr(2)], []),
  ] = site.eval_steps
  site.needs_iife |> should.be_true
  site.all_eval_expr_ids |> should.equal([9, 7, 5, 2])
  let assert [#("w", Some(w)), #("h", None)] = site.static_slots
  site.inline_classes |> should.equal([w])
  module |> rule_keys |> should.equal(["|width|100%"])
}

pub fn partially_overwritten_step_reuses_one_evaluation_for_its_live_targets_test() {
  let module =
    plan([
      LusxSCall("p", [RuntimeExpr(13, False)]),
      LusxSConst("unset_pb"),
      LusxSCall("pt", [LitInt(0)]),
    ])
  let assert [site] = module.sites
  let assert [EvalStep([13], catalog.FmtSpace, [OpExpr(13)], [right, left])] =
    site.eval_steps
  site.needs_iife |> should.be_false
  site.all_eval_expr_ids |> should.equal([13])
  [right.slot_key, left.slot_key] |> should.equal(["pr", "pl"])
  module
  |> rule_keys
  |> should.equal([
    "|padding-left|var(" <> left.var_name <> ")",
    "|padding-right|var(" <> right.var_name <> ")",
    "|padding-top|0",
  ])
}

pub fn dynamic_winners_reordered_by_first_slot_insertion_need_iife_test() {
  let module =
    plan([
      LusxSConst("w_full"),
      LusxSCall("opacity", [RuntimeExpr(18, False)]),
      LusxSCall("w_frac", [RuntimeExpr(2, False), LitInt(2)]),
    ])
  let assert [site] = module.sites
  let assert [EvalStep([18], _, _, [opacity]), EvalStep([2], _, _, [width])] =
    site.eval_steps
  [opacity.slot_key, width.slot_key] |> should.equal(["opacity", "w"])
  site.all_eval_expr_ids |> should.equal([18, 2])
  site.needs_iife |> should.be_true
  site.inline_classes |> should.equal([width.cls, opacity.cls])
  module
  |> rule_keys
  |> should.equal([
    "|opacity|var(" <> opacity.var_name <> ")",
    "|width|var(--x-gexw0q)",
  ])
}

pub fn var_setters_emit_direct_base_bindings_and_conditional_classes_test() {
  let module =
    planner.plan_module(
      [
        site(1, InlineCall, [
          LusxSCall("set_color", [
            LusxColorVar("surface"),
            LusxCConst("blue_600"),
          ]),
          LusxSCall("set_len_rem", [LusxLenVar("size"), LitInt(2)]),
          LusxSCall("set_color", [
            LusxColorVar("--surface"),
            RuntimeExpr(2, False),
          ]),
          LusxSCall("set_len_px", [LusxLenVar("size"), RuntimeExpr(8, False)]),
          LusxSCall("hover", [
            LitList([
              LusxSCall("set_len_raw", [
                LusxLenVar("--size"),
                RuntimeExpr(5, False),
              ]),
            ]),
          ]),
          LusxSCall("w_var", [LusxLenVar("size")]),
          LusxSCall("set_len_rem", [LusxLenVar("other"), LitInt(2)]),
        ]),
      ],
      planner.dark_media(),
    )
  let assert [site] = module.sites
  let assert [
    EvalStep(
      [2],
      catalog.FmtColor,
      [OpExpr(2)],
      [DynTarget("var:--surface", base_surface_cls, base_surface_var, False)],
    ),
    EvalStep(
      [8],
      catalog.FmtPx,
      [OpExpr(8)],
      [DynTarget("var:--size", base_size_cls, base_size_var, False)],
    ),
    EvalStep([5], catalog.FmtRaw, [OpExpr(5)], [conditional]),
  ] = site.eval_steps
  let assert DynTarget("hover|var:--size", cls, "--x-" <> _, False) =
    conditional
  let assert [#("w", Some(width)), #("var:--other", Some(other))] =
    site.static_slots
  site.slot_order
  |> should.equal([
    "var:--surface", "var:--size", "hover|var:--size", "w", "var:--other",
  ])
  site.inline_classes
  |> should.equal([base_surface_cls, base_size_cls, cls, width, other])
  site.needs_iife |> should.be_false
  module
  |> rule_keys
  |> should.equal([
    "hover|--size|var(" <> conditional.var_name <> ")",
    "|--other|2rem",
    "|--size|var(" <> base_size_var <> ")",
    "|--surface|var(" <> base_surface_var <> ")",
    "|width|var(--size)",
  ])
}

pub fn dynamic_exclusions_discard_entire_sites_test() {
  let excluded = ["border_w", "w_var", "h_var", "rounded_var"]
  let failing =
    list.index_map(excluded, fn(name, i) {
      site(i + 1, StyleCall, [
        LusxSConst("flex"),
        LusxSCall("opacity", [RuntimeExpr(11, False)]),
        LusxSCall(name, [RuntimeExpr(0, False)]),
      ])
    })
  let accepted = site(5, StyleCall, [LusxSCall("border_w", [LitInt(0)])])
  let module = planner.plan_module([accepted, ..failing], planner.dark_media())
  let assert [accepted] = module.sites
  accepted.site_id |> should.equal(5)
  module
  |> rule_keys
  |> should.equal([
    "|border-bottom-width|0", "|border-left-width|0", "|border-right-width|0",
    "|border-top-width|0",
  ])
  module.diagnostics
  |> list.map(fn(d) { #(d.start, d.severity, d.code) })
  |> should.equal([
    #(10, Warn, "LUSX_UNSUPPORTED_DYNAMIC"),
    #(20, Warn, "LUSX_UNSUPPORTED_DYNAMIC"),
    #(30, Warn, "LUSX_UNSUPPORTED_DYNAMIC"),
    #(40, Warn, "LUSX_UNSUPPORTED_DYNAMIC"),
  ])
  list.zip(module.diagnostics, excluded)
  |> list.each(fn(pair) {
    let #(diag, name) = pair
    diag.message |> string.contains("s." <> name) |> should.be_true
  })
}

pub fn iife_hazard_declines_runtime_or_target_movement_only_when_required_test() {
  let decl =
    LusxSCall("bg", [LusxCCall("alpha", [RuntimeExpr(4, True), LitInt(85)])])
  let target =
    CallSiteInput(
      2,
      InlineCall,
      20,
      True,
      LitList([
        LusxSConst("w_full"),
        LusxSCall("opacity", [RuntimeExpr(6, False)]),
        LusxSCall("w_px", [RuntimeExpr(8, False)]),
      ]),
    )
  let rejected =
    planner.plan_module(
      [
        site(1, StyleCall, [LusxSConst("flex"), decl, LusxSConst("unset_bg")]),
        target,
      ],
      planner.dark_media(),
    )
  rejected.sites |> should.equal([])
  rejected.rules |> should.equal([])
  rejected.diagnostics
  |> list.map(fn(d) { #(d.start, d.severity, d.code) })
  |> should.equal([
    #(10, Warn, "LUSX_IIFE_HAZARD"),
    #(20, Warn, "LUSX_IIFE_HAZARD"),
  ])

  let accepted =
    planner.plan_module(
      [
        CallSiteInput(3, PartInlineCall, 30, True, LitList([decl])),
      ],
      planner.dark_media(),
    )
  let assert [site] = accepted.sites
  accepted.diagnostics |> should.equal([])
  site.needs_iife |> should.be_false
  site.all_eval_expr_ids |> should.equal([4])
}

pub fn unsupported_expr_reports_its_offset_and_discards_preceding_rules_test() {
  let bad = UnsupportedExpr(83, "spread color argument")
  let module =
    plan([
      LusxSConst("flex"),
      LusxSCall("bg", [LusxCCall("alpha", [RuntimeExpr(1, False), bad])]),
    ])
  module.sites |> should.equal([])
  module.rules |> should.equal([])
  let assert [Diagnostic(83, Warn, "LUSX_UNSUPPORTED_EXPR", message)] =
    module.diagnostics
  message |> string.contains("spread color argument") |> should.be_true
}

pub fn condition_arguments_and_body_must_be_static_test() {
  let module =
    planner.plan_module(
      [
        site(1, StyleCall, [
          LusxSConst("flex"),
          LusxSCall("data", [
            RuntimeExpr(1, False),
            LitString("lg"),
            LitList([]),
          ]),
        ]),
        site(2, PartInlineCall, [
          LusxSConst("flex"),
          LusxSCall("hover", [RuntimeExpr(2, False)]),
        ]),
      ],
      planner.dark_media(),
    )
  module.sites |> should.equal([])
  module.rules |> should.equal([])
  let assert [
    Diagnostic(10, Warn, "LUSX_UNSUPPORTED_DYNAMIC", arg),
    Diagnostic(20, Warn, "LUSX_UNSUPPORTED_EXPR", body),
  ] = module.diagnostics
  arg |> string.contains("static condition arguments") |> should.be_true
  body |> string.contains("statically known declaration list") |> should.be_true
}

pub fn render_css_deduplicates_and_orders_cascade_independently_of_source_test() {
  let module =
    plan([
      LusxSCall("md", [
        LitList([
          LusxSCall("hover", [
            LitList([LusxSCall("bg", [LusxCConst("zinc_700")])]),
          ]),
        ]),
      ]),
      LusxSCall("before", [LitList([LusxSCall("content", [LitString("*")])])]),
      LusxSCall("dark", [LitList([LusxSCall("bg", [LusxCConst("zinc_950")])])]),
      LusxSCall("hover", [LitList([LusxSCall("bg", [LusxCConst("zinc_800")])])]),
      LusxSCall("bg", [LusxCConst("zinc_900")]),
      LusxSConst("overflow_hidden"),
      LusxSCall("set_color", [
        LusxColorVar("ui-surface"),
        LusxCConst("zinc_900"),
      ]),
    ])
  let expected =
    ".x795rhdn{--ui-surface:oklch(21% 0.006 285.885)}\n"
    <> ".xmyynim3{overflow:hidden}\n"
    <> ".xiy87iwj{background-color:oklch(21% 0.006 285.885)}\n"
    <> ".xi7ivfn7:hover{background-color:oklch(27.4% 0.006 286.033)}\n"
    <> ".x1y358t1::before{content:\"*\"}\n"
    <> "@media (prefers-color-scheme: dark){.xub595ux{background-color:oklch(14.1% 0.005 285.823)}}\n"
    <> "@media (min-width: 48rem){.xxgzrjyr:hover{background-color:oklch(37% 0.013 285.805)}}"
  planner.render_css(module.rules) |> should.equal(expected)
  list.append(list.reverse(module.rules), module.rules)
  |> planner.render_css
  |> should.equal(expected)
}

pub fn planner_dark_config_changes_css_without_changing_slot_class_test() {
  let source = [
    site(1, StyleCall, [
      LusxSCall("dark", [LitList([LusxSCall("bg", [LusxCConst("zinc_950")])])]),
    ]),
  ]
  let dark_class = planner.plan_module(source, planner.dark_class())
  let selector =
    planner.plan_module(source, planner.dark_selector("[data-theme=dark]"))
  planner.render_css(dark_class.rules)
  |> should.equal(
    ".dark .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
  )
  planner.render_css(selector.rules)
  |> should.equal(
    "[data-theme=dark] .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
  )
  dark_class.sites |> should.equal(selector.sites)
}

pub fn dynamic_hex_and_oklch_lower_without_rejecting_site_test() {
  let module =
    plan([
      LusxSCall("bg", [LusxCCall("hex", [RuntimeExpr(10, False)])]),
      LusxSCall("color", [
        LusxCCall("oklch", [
          RuntimeExpr(20, False),
          LitFloat(0.2),
          LitFloat(250.0),
        ]),
      ]),
      LusxSCall("border_color", [
        LusxCCall("alpha", [
          LusxCCall("oklch", [
            RuntimeExpr(30, False),
            LitFloat(0.1),
            LitInt(180),
          ]),
          LitInt(80),
        ]),
      ]),
    ])
  module.diagnostics |> should.equal([])
  let assert [site] = module.sites
  let assert [
    EvalStep([10], catalog.FmtColor, [OpExpr(10)], [bg_target]),
    EvalStep(
      [20],
      catalog.FmtColor,
      [OpColorOklch(OpExpr(20), OpFloat(0.2), OpFloat(250.0))],
      [color_target],
    ),
    EvalStep(
      [30],
      catalog.FmtColor,
      [
        OpColorAlpha(
          OpColorOklch(OpExpr(30), OpFloat(0.1), OpFloat(180.0)),
          OpInt(80),
        ),
      ],
      [border_target],
    ),
  ] = site.eval_steps
  site.all_eval_expr_ids |> should.equal([10, 20, 30])
  site.needs_iife |> should.be_false
  module
  |> rule_keys
  |> should.equal([
    "|background-color|var(" <> bg_target.var_name <> ")",
    "|border-color|var(" <> border_target.var_name <> ")",
    "|color|var(" <> color_target.var_name <> ")",
  ])
}

pub fn reordered_dynamic_slot_order_matches_inline_classes_across_call_kinds_test() {
  let decls = [
    LusxSCall("w_px", [RuntimeExpr(1, False)]),
    LusxSCall("h_px", [RuntimeExpr(2, False)]),
    LusxSCall("w_px", [RuntimeExpr(3, False)]),
  ]
  let module =
    planner.plan_module(
      [
        site(1, StyleCall, decls),
        site(2, InlinePropsCall, decls),
        site(3, InlineAttrsCall, decls),
      ],
      planner.dark_media(),
    )
  module.diagnostics |> should.equal([])
  let assert [style_plan, props_plan, attrs_plan] = module.sites
  [style_plan.kind, props_plan.kind, attrs_plan.kind]
  |> should.equal([StyleCall, InlinePropsCall, InlineAttrsCall])
  let assert [
    EvalStep([1], catalog.FmtPx, [OpExpr(1)], []),
    EvalStep([2], catalog.FmtPx, [OpExpr(2)], [h_target]),
    EvalStep([3], catalog.FmtPx, [OpExpr(3)], [w_target]),
  ] = style_plan.eval_steps
  list.each(module.sites, fn(p) {
    p.static_slots |> should.equal([])
    p.slot_order |> should.equal(["w", "h"])
    p.inline_classes |> should.equal([w_target.cls, h_target.cls])
    p.all_eval_expr_ids |> should.equal([1, 2, 3])
    p.needs_iife |> should.be_true
    p.eval_steps |> should.equal(style_plan.eval_steps)
  })

  // Dynamic slot before tombstone and static slot preserves first-insertion order
  let mixed =
    plan([
      LusxSCall("w_px", [RuntimeExpr(10, False)]),
      LusxSConst("unset_h"),
      LusxSConst("flex"),
    ])
  let assert [mixed_site] = mixed.sites
  let assert [EvalStep([10], catalog.FmtPx, [OpExpr(10)], [mixed_w])] =
    mixed_site.eval_steps
  mixed_site.slot_order |> should.equal(["w", "h", "display"])
  mixed_site.static_slots
  |> should.equal([#("h", None), #("display", Some("xyqma3hy"))])
  mixed_site.inline_classes |> should.equal([mixed_w.cls, "xyqma3hy"])
  mixed_site.needs_iife |> should.be_false
}

pub fn inline_props_and_attrs_diagnostics_use_camel_case_labels_test() {
  planner.call_kind_label(InlinePropsCall) |> should.equal("inlineProps")
  planner.call_kind_label(InlineAttrsCall) |> should.equal("inlineAttrs")
  let module =
    planner.plan_module(
      [
        site(1, InlinePropsCall, [UnsupportedExpr(11, "spread decls")]),
        site(2, InlineAttrsCall, [UnsupportedExpr(22, "mutable array")]),
      ],
      planner.dark_media(),
    )
  module.sites |> should.equal([])
  let assert [d1, d2] = module.diagnostics
  d1.message |> string.contains("inlineProps") |> should.be_true
  d2.message |> string.contains("inlineAttrs") |> should.be_true
}
