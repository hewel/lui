import gleam/dict
import gleam/option.{None, Some}
import gleam/string
import gleeunit/should
import lusx/c
import lusx/internal/catalog
import lusx/internal/fmt
import lusx/internal/fold
import lusx/internal/hash
import lusx/internal/ir
import lusx/s
import lusx/var
import lusx_gen

// Verify `s.Decl` constants remain valid Gleam `pub const` expressions downstream.
const const_flex: s.Decl = s.flex

const const_text_sm: s.Decl = s.text_sm

const const_unset_pb: s.Decl = s.unset_pb

pub fn golden_utf16_hash_vectors_test() {
  hash.hash_class("|display|flex") |> should.equal("xyqma3hy")
  hash.hash_class("md>hover|background-color|#3f3f46")
  |> should.equal("x0cih7lp")
  hash.hash_class("before|content|\"★\"") |> should.equal("xd6zme72")
  hash.hash_class("|content|\"日本語\"") |> should.equal("xksmr3kf")
  hash.hash_class("|content|\"🚀\"") |> should.equal("xiylf73b")

  let attr_meta =
    fold.compute_rule_meta(
      [ir.Data("label", "a\"b\\c")],
      ir.Content,
      "content",
      "\"x\"",
      ir.DarkMedia,
    )
  attr_meta.cls |> should.equal("xjfdza83")
  attr_meta.css
  |> should.equal(".xjfdza83[data-label=\"a\\\"b\\\\c\"]{content:\"x\"}")

  hash.hash_var("", "w") |> should.equal("--x-gexw0q")
  hash.hash_var("hover", "bg") |> should.equal("--x-opx81e")
  hash.hash_var("md>hover", "bg") |> should.equal("--x-1xqndx")
}

pub fn canonical_fmt_parity_test() {
  fmt.fmt_float(0.0) |> should.equal("0")
  fmt.fmt_float(-0.0) |> should.equal("0")
  fmt.fmt_float(50.0) |> should.equal("50")
  fmt.fmt_float(-12.0) |> should.equal("-12")
  fmt.fmt_float(42.5) |> should.equal("42.5")
  fmt.fmt_float(1.0e-7) |> should.equal("1e-7")
  fmt.fmt_float(1.0e21) |> should.equal("1e21")
  fmt.fmt_float(1.5e21) |> should.equal("1.5e21")

  fmt.fmt_rem(0.0) |> should.equal("0")
  fmt.fmt_rem(-0.0) |> should.equal("0")
  fmt.fmt_rem(2.0) |> should.equal("2rem")
  fmt.fmt_rem(1.0e-7) |> should.equal("1e-7rem")

  fmt.fmt_pct(0.0) |> should.equal("0%")
  fmt.fmt_pct(-0.0) |> should.equal("0%")
  fmt.fmt_pct(50.0) |> should.equal("50%")

  fmt.fmt_frac(1, 2) |> should.equal("50%")
  fmt.fmt_frac(1, 0) |> should.equal("0%")
  fmt.fmt_frac(1, -3) |> should.equal("0%")

  c.to_css(c.oklch(0.0, -0.0, 180.0)) |> should.equal("oklch(0 0 180)")
  c.to_css(c.oklch(0.7, 1.0e-7, 250.0))
  |> should.equal("oklch(0.7 1e-7 250)")
  c.to_css(c.alpha(c.blue_600, 85))
  |> should.equal(
    "color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
  )
  c.to_css(c.alpha(c.blue_600, 150))
  |> should.equal(
    "color-mix(in oklab, oklch(54.6% 0.245 262.881) 100%, transparent)",
  )
  c.to_css(c.alpha(c.blue_600, -5))
  |> should.equal(
    "color-mix(in oklab, oklch(54.6% 0.245 262.881) 0%, transparent)",
  )
}

pub fn fold_shorthand_unset_and_border_w_test() {
  let decls = [
    s.to_ir(const_flex),
    s.to_ir(s.p(6)),
    s.to_ir(s.pt(0)),
    s.to_ir(const_unset_pb),
    s.to_ir(const_text_sm),
  ]
  let folded = fold.fold_decls(decls, ir.DarkMedia)
  folded.slots
  |> should.equal([
    #("display", fold.StaticSlot("xyqma3hy")),
    #("pt", fold.StaticSlot("x9g8au1y")),
    #("pr", fold.StaticSlot("xldlnmlb")),
    #("pb", fold.TombstoneSlot),
    #("pl", fold.StaticSlot("xrryoay4")),
    #("font_size", fold.StaticSlot("xa8y6cv6")),
    #("line_height", fold.StaticSlot("xiv4sf0o")),
  ])

  let bw0 = fold.fold_decls([s.to_ir(s.border_w(0))], ir.DarkMedia)
  bw0.slots
  |> should.equal([
    #("btw", fold.StaticSlot(hash.hash_class("|border-top-width|0"))),
    #("brw", fold.StaticSlot(hash.hash_class("|border-right-width|0"))),
    #("bbw", fold.StaticSlot(hash.hash_class("|border-bottom-width|0"))),
    #("blw", fold.StaticSlot(hash.hash_class("|border-left-width|0"))),
  ])

  let bw2 = fold.fold_decls([s.to_ir(s.border_w(2))], ir.DarkMedia)
  bw2.slots
  |> should.equal([
    #("btw", fold.StaticSlot(hash.hash_class("|border-top-width|2px"))),
    #("brw", fold.StaticSlot(hash.hash_class("|border-right-width|2px"))),
    #("bbw", fold.StaticSlot(hash.hash_class("|border-bottom-width|2px"))),
    #("blw", fold.StaticSlot(hash.hash_class("|border-left-width|2px"))),
    #("border_style", fold.StaticSlot(hash.hash_class("|border-style|solid"))),
  ])
}

pub fn fold_cascade_sort_and_dark_modes_test() {
  let decls = [
    s.to_ir(s.md([s.hover([s.bg(c.zinc_700)])])),
    s.to_ir(s.before([s.content("*")])),
    s.to_ir(s.dark([s.bg(c.zinc_950)])),
    s.to_ir(s.hover([s.bg(c.zinc_800)])),
    s.to_ir(s.overflow_hidden),
    s.to_ir(s.bg(c.zinc_900)),
    s.to_ir(s.set_color(var.color_var("ui-surface"), c.zinc_900)),
  ]
  let res = fold.fold_decls(decls, ir.DarkMedia)
  let css = fold.render_stylesheet(dict.values(res.rules))
  css
  |> should.equal(
    ".x795rhdn{--ui-surface:oklch(21% 0.006 285.885)}\n"
    <> ".xmyynim3{overflow:hidden}\n"
    <> ".xiy87iwj{background-color:oklch(21% 0.006 285.885)}\n"
    <> ".xi7ivfn7:hover{background-color:oklch(27.4% 0.006 286.033)}\n"
    <> ".x1y358t1::before{content:\"*\"}\n"
    <> "@media (prefers-color-scheme: dark){.xub595ux{background-color:oklch(14.1% 0.005 285.823)}}\n"
    <> "@media (min-width: 48rem){.xxgzrjyr:hover{background-color:oklch(37% 0.013 285.805)}}",
  )

  let dark_class_meta =
    fold.compute_rule_meta(
      [ir.Dark],
      ir.Bg,
      "background-color",
      "oklch(14.1% 0.005 285.823)",
      ir.DarkClass,
    )
  dark_class_meta.css
  |> should.equal(
    ".dark .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
  )

  let dark_sel_meta =
    fold.compute_rule_meta(
      [ir.Dark],
      ir.Bg,
      "background-color",
      "oklch(14.1% 0.005 285.823)",
      ir.DarkSelector("[data-theme=\"dark\"]"),
    )
  dark_sel_meta.css
  |> should.equal(
    "[data-theme=\"dark\"] .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
  )
}

pub fn catalog_eval_and_recipes_test() {
  catalog.catalog_version |> should.equal(1)
  catalog.eval_c_const("blue_600")
  |> should.equal(Some("oklch(54.6% 0.245 262.881)"))
  catalog.eval_c_call("alpha", [
    catalog.CArgString("oklch(54.6% 0.245 262.881)"),
    catalog.CArgInt(85),
  ])
  |> should.equal(Ok(
    "color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
  ))
  catalog.eval_c_call("oklch", [
    catalog.CArgFloat(0.5),
    catalog.CArgFloat(0.2),
    catalog.CArgFloat(180.0),
  ])
  |> should.equal(Ok("oklch(0.5 0.2 180)"))
  catalog.eval_s_const("flex")
  |> should.equal(Some(ir.Atom(ir.Display, "display", "flex")))
  catalog.eval_s_const("unset_p")
  |> should.equal(Some(ir.Unset([ir.Pt, ir.Pr, ir.Pb, ir.Pl])))
  catalog.eval_static_param("w_frac", [catalog.ArgInt(1), catalog.ArgInt(2)])
  |> should.equal(Ok(ir.Atom(ir.W, "width", "50%")))
  catalog.eval_static_param("border_w", [catalog.ArgInt(0)])
  |> should.equal(
    Ok(
      ir.Many([
        ir.Atom(ir.Btw, "border-top-width", "0"),
        ir.Atom(ir.Brw, "border-right-width", "0"),
        ir.Atom(ir.Bbw, "border-bottom-width", "0"),
        ir.Atom(ir.Blw, "border-left-width", "0"),
      ]),
    ),
  )
  catalog.lookup_dynamic_exclusion("border_w")
  |> should.equal(Some("conditional_border_style_depends_on_zero_check"))
  catalog.lookup_dynamic_recipe("w_pct")
  |> should.equal(
    Some(
      catalog.DynamicRecipe("w_pct", [catalog.ParamFloat], catalog.FmtPct, [
        catalog.DynTargetSpec(ir.W, "width"),
      ]),
    ),
  )
  catalog.breakpoint_header("md")
  |> should.equal(Some("@media (min-width: 48rem)"))
}

pub fn condition_key_escaping_prevents_collision_test() {
  let k_embedded = fold.condition_key([ir.Data("state", "on>hover")])
  let k_nested = fold.condition_key([ir.Data("state", "on"), ir.Hover])
  { k_embedded != k_nested } |> should.be_true
  k_embedded |> should.equal("data:state=on\\>hover")
  k_nested |> should.equal("data:state=on>hover")

  let k_bs_embedded = fold.condition_key([ir.Data("k", "a\\"), ir.Hover])
  let k_bs_plain = fold.condition_key([ir.Data("k", "a"), ir.Hover])
  { k_bs_embedded != k_bs_plain } |> should.be_true

  // `=` and `|` escaping in data/aria/media/container keys prevents VarSlot collisions
  let c1 = [ir.Data("a", "b|--s|c")]
  let c2 = [ir.Data("a|--s|b", "c")]
  let s1 = fold.make_slot_key(c1, ir.VarSlot("--s"))
  let s2 = fold.make_slot_key(c2, ir.VarSlot("--s"))
  { s1 != s2 } |> should.be_true

  let m1 =
    fold.compute_rule_meta(c1, ir.VarSlot("--s"), "--s", "#111", ir.DarkMedia)
  let m2 =
    fold.compute_rule_meta(c2, ir.VarSlot("--s"), "--s", "#222", ir.DarkMedia)
  { m1.slot_key != m2.slot_key } |> should.be_true
  { m1.canonical_key != m2.canonical_key } |> should.be_true

  let both =
    fold.fold_decls(
      [
        ir.Cond(ir.Data("a", "b|--s|c"), [ir.VarSet("--s", "#111")]),
        ir.Cond(ir.Data("a|--s|b", "c"), [ir.VarSet("--s", "#222")]),
      ],
      ir.DarkMedia,
    )
  let sheet = fold.render_stylesheet(dict.values(both.rules))
  { dict.size(both.rules) == 2 } |> should.be_true
  { sheet != "" } |> should.be_true
  { m1.css != m2.css }
  |> should.be_true
}

pub fn retained_v1_fold_and_hash_parity_test() {
  // Retained V1 literal values verify core fold/hash/CSS emission remains
  // byte-identical to the frozen Step 1/V1 engine even after Step 4 v4 migration.
  let v1_decls = [
    ir.Atom(ir.Bg, "background-color", "#18181b"),
    ir.Cond(ir.Hover, [ir.Atom(ir.Bg, "background-color", "#2563eb")]),
    ir.Atom(ir.LineHeight, "line-height", "1.25rem"),
    ir.Cond(ir.Media("(min-width: 640px)"), [
      ir.Atom(ir.Pt, "padding-top", "1rem"),
    ]),
  ]
  let res = fold.fold_decls(v1_decls, ir.DarkMedia)
  let pt_cls = hash.hash_class("media:(min-width: 640px)|padding-top|1rem")
  res.slots
  |> should.equal([
    #("bg", fold.StaticSlot("xankn8wb")),
    #("hover|bg", fold.StaticSlot("x9bopd11")),
    #("line_height", fold.StaticSlot("xvtehmnp")),
    #("media:(min-width: 640px)|pt", fold.StaticSlot(pt_cls)),
  ])
  fold.render_stylesheet(dict.values(res.rules))
  |> should.equal(
    ".xvtehmnp{line-height:1.25rem}\n"
    <> ".xankn8wb{background-color:#18181b}\n"
    <> ".x9bopd11:hover{background-color:#2563eb}\n"
    <> "@media (min-width: 640px){."
    <> pt_cls
    <> "{padding-top:1rem}}",
  )
}

pub fn lusx_gen_js_identifier_conversion_and_validation_test() {
  lusx_gen.snake_to_camel("flex_col") |> should.equal("flexCol")
  lusx_gen.snake_to_camel("text_2xl") |> should.equal("text2xl")
  lusx_gen.snake_to_camel("blue_500") |> should.equal("blue500")
  lusx_gen.snake_to_camel("aria_expanded") |> should.equal("ariaExpanded")

  let base_tokens =
    lusx_gen.TokensSpec(
      schema_version: 1,
      preset: "test",
      colors: lusx_gen.ColorsSpec(
        keywords: dict.from_list([#("white", "#fff")]),
        palettes: dict.from_list([#("blue", dict.from_list([#("500", "#00f")]))]),
      ),
      breakpoints: dict.new(),
      radius: dict.new(),
      shadows: dict.new(),
      text_sizes: dict.new(),
      leading: dict.new(),
      font_weights: dict.new(),
      tracking: dict.new(),
      max_widths: dict.new(),
      transitions: lusx_gen.TransitionsToken("ease", "150ms", "all", "color"),
    )
  let base_catalog =
    lusx_gen.CatalogSpec(
      schema_version: 1,
      catalog_version: 1,
      slot_order: [lusx_gen.SlotEntry("display", False)],
      static_consts: [
        lusx_gen.StaticConstRaw(
          "flex_col",
          Some([lusx_gen.AtomSpec("display", "display", "flex")]),
          None,
          None,
          None,
        ),
      ],
      param_utils: [],
      var_setters: [],
      unsets: [],
      conditions: [],
    )

  lusx_gen.validate_specs(base_tokens, base_catalog) |> should.be_ok

  // Reserved JS keyword in lusx/s must fail validation
  let reserved_catalog =
    lusx_gen.CatalogSpec(..base_catalog, static_consts: [
      lusx_gen.StaticConstRaw(
        "static",
        Some([lusx_gen.AtomSpec("display", "display", "static")]),
        None,
        None,
        None,
      ),
    ])
  let assert Error(reserved_err) =
    lusx_gen.validate_specs(base_tokens, reserved_catalog)
  reserved_err |> string.contains("Reserved JS keyword") |> should.be_true

  // Duplicate camelCase collision in lusx/s must fail validation
  let colliding_catalog =
    lusx_gen.CatalogSpec(..base_catalog, static_consts: [
      lusx_gen.StaticConstRaw(
        "flex_col",
        Some([lusx_gen.AtomSpec("display", "display", "flex")]),
        None,
        None,
        None,
      ),
      lusx_gen.StaticConstRaw(
        "flex__col",
        Some([lusx_gen.AtomSpec("display", "display", "flex")]),
        None,
        None,
        None,
      ),
    ])
  let assert Error(dup_err) =
    lusx_gen.validate_specs(base_tokens, colliding_catalog)
  dup_err |> string.contains("Duplicate JS export name") |> should.be_true

  // Color keyword colliding with hand-written c.var must fail validation
  let colliding_tokens =
    lusx_gen.TokensSpec(
      ..base_tokens,
      colors: lusx_gen.ColorsSpec(
        keywords: dict.from_list([#("var", "#000")]),
        palettes: dict.new(),
      ),
    )
  let assert Error(c_dup_err) =
    lusx_gen.validate_specs(colliding_tokens, base_catalog)
  c_dup_err |> string.contains("Duplicate JS export name") |> should.be_true
}
