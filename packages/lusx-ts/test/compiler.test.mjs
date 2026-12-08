import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { catalog, fmt, fold, hash, planner } from "../dist/_compiler.js";
import * as c from "../dist/c.js";
import * as s from "../dist/s.js";
import { colorVar } from "../dist/var.js";

function site(siteId, kind, decls, targetHasIifeHazard = false) {
  return {
    siteId,
    kind,
    start: siteId * 10,
    targetHasIifeHazard,
    decls: { $: "lit_list", items: decls },
  };
}

function plan(decls) {
  return planner.planModule([site(1, "style", decls)], planner.darkMedia());
}

function ruleKeys(mod) {
  return mod.rules.map((r) => r.canonicalKey).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
}

describe("lusx TypeScript compiler core (hash, fmt, fold, catalog)", () => {
  test("golden UTF-16 hash vectors", () => {
    assert.equal(hash.hashClass("|display|flex"), "xyqma3hy");
    assert.equal(hash.hashClass("md>hover|background-color|#3f3f46"), "x0cih7lp");
    assert.equal(hash.hashClass('before|content|"★"'), "xd6zme72");
    assert.equal(hash.hashClass('|content|"日本語"'), "xksmr3kf");
    assert.equal(hash.hashClass('|content|"🚀"'), "xiylf73b");

    const attrMeta = fold.computeRuleMeta(
      [{ kind: "data", name: "label", value: 'a"b\\c' }],
      "content",
      "content",
      '"x"',
      planner.darkMedia(),
    );
    assert.equal(attrMeta.cls, "xjfdza83");
    assert.equal(attrMeta.css, '.xjfdza83[data-label="a\\"b\\\\c"]{content:"x"}');

    assert.equal(hash.hashVar("", "w"), "--x-gexw0q");
    assert.equal(hash.hashVar("hover", "bg"), "--x-opx81e");
    assert.equal(hash.hashVar("md>hover", "bg"), "--x-1xqndx");
  });

  test("canonical formatter parity", () => {
    assert.equal(fmt.fmtFloat(0.0), "0");
    assert.equal(fmt.fmtFloat(-0.0), "0");
    assert.equal(fmt.fmtFloat(50.0), "50");
    assert.equal(fmt.fmtFloat(-12.0), "-12");
    assert.equal(fmt.fmtFloat(42.5), "42.5");
    assert.equal(fmt.fmtFloat(1.0e-7), "1e-7");
    assert.equal(fmt.fmtFloat(1.0e21), "1e21");
    assert.equal(fmt.fmtFloat(1.5e21), "1.5e21");

    assert.equal(fmt.fmtRem(0.0), "0");
    assert.equal(fmt.fmtRem(-0.0), "0");
    assert.equal(fmt.fmtRem(2.0), "2rem");
    assert.equal(fmt.fmtRem(1.0e-7), "1e-7rem");

    assert.equal(fmt.fmtPct(0.0), "0%");
    assert.equal(fmt.fmtPct(-0.0), "0%");
    assert.equal(fmt.fmtPct(50.0), "50%");

    assert.equal(fmt.fmtFrac(1, 2), "50%");
    assert.equal(fmt.fmtFrac(1, 0), "0%");
    assert.equal(fmt.fmtFrac(1, -3), "0%");

    assert.equal(c.toCss(c.oklch(0.0, -0.0, 180.0)), "oklch(0 0 180)");
    assert.equal(c.toCss(c.oklch(0.7, 1.0e-7, 250.0)), "oklch(0.7 1e-7 250)");
    assert.equal(
      c.toCss(c.alpha(c.blue600, 85)),
      "color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
    );
    assert.equal(
      c.toCss(c.alpha(c.blue600, 150)),
      "color-mix(in oklab, oklch(54.6% 0.245 262.881) 100%, transparent)",
    );
    assert.equal(
      c.toCss(c.alpha(c.blue600, -5)),
      "color-mix(in oklab, oklch(54.6% 0.245 262.881) 0%, transparent)",
    );
  });

  test("fold shorthand, unset, and border_w zero vs non-zero", () => {
    const folded = fold.foldDecls(
      [s.flex, s.p(6), s.pt(0), s.unsetPb, s.textSm],
      planner.darkMedia(),
    );
    assert.deepEqual(folded.slots, [
      ["display", { kind: "static", cls: "xyqma3hy" }],
      ["pt", { kind: "static", cls: "x9g8au1y" }],
      ["pr", { kind: "static", cls: "xldlnmlb" }],
      ["pb", { kind: "tombstone" }],
      ["pl", { kind: "static", cls: "xrryoay4" }],
      ["font_size", { kind: "static", cls: "xa8y6cv6" }],
      ["line_height", { kind: "static", cls: "xiv4sf0o" }],
    ]);

    const bw0 = fold.foldDecls([s.borderW(0)], planner.darkMedia());
    assert.deepEqual(bw0.slots, [
      ["btw", { kind: "static", cls: hash.hashClass("|border-top-width|0") }],
      ["brw", { kind: "static", cls: hash.hashClass("|border-right-width|0") }],
      ["bbw", { kind: "static", cls: hash.hashClass("|border-bottom-width|0") }],
      ["blw", { kind: "static", cls: hash.hashClass("|border-left-width|0") }],
    ]);

    const bw2 = fold.foldDecls([s.borderW(2)], planner.darkMedia());
    assert.deepEqual(bw2.slots, [
      ["btw", { kind: "static", cls: hash.hashClass("|border-top-width|2px") }],
      ["brw", { kind: "static", cls: hash.hashClass("|border-right-width|2px") }],
      ["bbw", { kind: "static", cls: hash.hashClass("|border-bottom-width|2px") }],
      ["blw", { kind: "static", cls: hash.hashClass("|border-left-width|2px") }],
      ["border_style", { kind: "static", cls: hash.hashClass("|border-style|solid") }],
    ]);
  });

  test("fold cascade sort and dark modes", () => {
    const decls = [
      s.md([s.hover([s.bg(c.zinc700)])]),
      s.before([s.content("*")]),
      s.dark([s.bg(c.zinc950)]),
      s.hover([s.bg(c.zinc800)]),
      s.overflowHidden,
      s.bg(c.zinc900),
      s.setColor(colorVar("ui-surface"), c.zinc900),
    ];
    const res = fold.foldDecls(decls, planner.darkMedia());
    assert.equal(
      fold.renderStylesheet(res.rules.values()),
      [
        ".x795rhdn{--ui-surface:oklch(21% 0.006 285.885)}",
        ".xmyynim3{overflow:hidden}",
        ".xiy87iwj{background-color:oklch(21% 0.006 285.885)}",
        ".xi7ivfn7:hover{background-color:oklch(27.4% 0.006 286.033)}",
        '.x1y358t1::before{content:"*"}',
        "@media (prefers-color-scheme: dark){.xub595ux{background-color:oklch(14.1% 0.005 285.823)}}",
        "@media (min-width: 48rem){.xxgzrjyr:hover{background-color:oklch(37% 0.013 285.805)}}",
      ].join("\n"),
    );

    const darkClassMeta = fold.computeRuleMeta(
      [{ kind: "dark" }],
      "bg",
      "background-color",
      "oklch(14.1% 0.005 285.823)",
      planner.darkClass(),
    );
    assert.equal(darkClassMeta.css, ".dark .xub595ux{background-color:oklch(14.1% 0.005 285.823)}");

    const darkSelMeta = fold.computeRuleMeta(
      [{ kind: "dark" }],
      "bg",
      "background-color",
      "oklch(14.1% 0.005 285.823)",
      planner.darkSelector('[data-theme="dark"]'),
    );
    assert.equal(
      darkSelMeta.css,
      '[data-theme="dark"] .xub595ux{background-color:oklch(14.1% 0.005 285.823)}',
    );
  });

  test("catalog SSOT, evaluations, recipes, and dynamic exclusions", () => {
    assert.equal(catalog.CATALOG_VERSION, 1);
    assert.equal(catalog.SLOT_ORDER.length, 68);
    assert.equal(catalog.SLOT_INDEX.get("display"), 1);
    assert.equal(catalog.SLOT_INDEX.get("flex"), 5);
    assert.equal(catalog.SLOT_INDEX.get("pt"), 23);
    assert.equal(catalog.SLOT_INDEX.get("content"), 68);
    assert.equal(catalog.SLOT_INDEX.get("nonexistent_slot"), undefined);

    assert.equal(catalog.isShorthandSlot("flex"), true);
    assert.equal(catalog.isShorthandSlot("overflow"), true);
    assert.equal(catalog.isShorthandSlot("pt"), false);
    assert.equal(catalog.isShorthandSlot("display"), false);

    assert.equal(
      catalog.lookupDynamicExclusion("border_w"),
      "conditional_border_style_depends_on_zero_check",
    );
    assert.equal(catalog.lookupDynamicExclusion("w_var"), "len_var_token_must_be_static_const");
    assert.equal(catalog.lookupDynamicExclusion("h_var"), "len_var_token_must_be_static_const");
    assert.equal(
      catalog.lookupDynamicExclusion("rounded_var"),
      "len_var_token_must_be_static_const",
    );
    assert.equal(catalog.lookupDynamicExclusion("p"), undefined);

    assert.equal(catalog.evalCConst("blue_600"), "oklch(54.6% 0.245 262.881)");
    assert.deepEqual(
      catalog.evalCCall("alpha", [
        { $: "string", value: "oklch(54.6% 0.245 262.881)" },
        { $: "int", value: 85 },
      ]),
      {
        ok: true,
        value: "color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
      },
    );
    assert.deepEqual(
      catalog.evalCCall("oklch", [
        { $: "float", value: 0.5 },
        { $: "float", value: 0.2 },
        { $: "float", value: 180.0 },
      ]),
      { ok: true, value: "oklch(0.5 0.2 180)" },
    );

    assert.deepEqual(catalog.evalSConst("flex"), {
      $: "atom",
      slot: "display",
      prop: "display",
      value: "flex",
    });
    assert.deepEqual(catalog.evalSConst("unset_p"), {
      $: "unset",
      slots: ["pt", "pr", "pb", "pl"],
    });
    assert.deepEqual(
      catalog.evalStaticParam("w_frac", [
        { $: "int", value: 1 },
        { $: "int", value: 2 },
      ]),
      { ok: true, value: { $: "atom", slot: "w", prop: "width", value: "50%" } },
    );
    assert.deepEqual(catalog.evalStaticParam("border_w", [{ $: "int", value: 0 }]), {
      ok: true,
      value: {
        $: "many",
        items: [
          { $: "atom", slot: "btw", prop: "border-top-width", value: "0" },
          { $: "atom", slot: "brw", prop: "border-right-width", value: "0" },
          { $: "atom", slot: "bbw", prop: "border-bottom-width", value: "0" },
          { $: "atom", slot: "blw", prop: "border-left-width", value: "0" },
        ],
      },
    });
    assert.deepEqual(catalog.lookupDynamicRecipe("w_pct"), {
      name: "w_pct",
      params: ["Float"],
      fmt: "pct",
      targets: [{ slot: "w", prop: "width" }],
    });
    assert.equal(catalog.breakpointHeader("md"), "@media (min-width: 48rem)");
    assert.equal(catalog.lookupCondition("hover")?.selector, ":hover");
    assert.equal(catalog.lookupCondition("hover")?.tier, 304);
    assert.equal(catalog.lookupCondition("md")?.query, "(min-width: 48rem)");
    assert.equal(catalog.lookupCondition("md")?.tier, 520);
    assert.deepEqual(catalog.lookupCondition("aria_expanded")?.preset, ["expanded", "true"]);
    assert.deepEqual(catalog.lookupUnset("unset_border"), [
      "btw",
      "brw",
      "bbw",
      "blw",
      "border_style",
    ]);
  });

  test("condition key escaping prevents collisions", () => {
    const kEmbedded = fold.conditionKey([{ kind: "data", name: "state", value: "on>hover" }]);
    const kNested = fold.conditionKey([
      { kind: "data", name: "state", value: "on" },
      { kind: "hover" },
    ]);
    assert.notEqual(kEmbedded, kNested);
    assert.equal(kEmbedded, "data:state=on\\>hover");
    assert.equal(kNested, "data:state=on>hover");

    const kBsEmbedded = fold.conditionKey([
      { kind: "data", name: "k", value: "a\\" },
      { kind: "hover" },
    ]);
    const kBsPlain = fold.conditionKey([
      { kind: "data", name: "k", value: "a" },
      { kind: "hover" },
    ]);
    assert.notEqual(kBsEmbedded, kBsPlain);

    const c1 = [{ kind: "data", name: "a", value: "b|--s|c" }];
    const c2 = [{ kind: "data", name: "a|--s|b", value: "c" }];
    assert.notEqual(fold.makeSlotKey(c1, "var:--s"), fold.makeSlotKey(c2, "var:--s"));

    const m1 = fold.computeRuleMeta(c1, "var:--s", "--s", "#111", planner.darkMedia());
    const m2 = fold.computeRuleMeta(c2, "var:--s", "--s", "#222", planner.darkMedia());
    assert.notEqual(m1.slotKey, m2.slotKey);
    assert.notEqual(m1.canonicalKey, m2.canonicalKey);
    assert.notEqual(m1.css, m2.css);
  });

  test("retained V1 fold and hash parity", () => {
    const v1Decls = [
      { $: "atom", slot: "bg", prop: "background-color", value: "#18181b" },
      {
        $: "cond",
        cond: { kind: "hover" },
        decls: [{ $: "atom", slot: "bg", prop: "background-color", value: "#2563eb" }],
      },
      { $: "atom", slot: "line_height", prop: "line-height", value: "1.25rem" },
      {
        $: "cond",
        cond: { kind: "media", query: "(min-width: 640px)" },
        decls: [{ $: "atom", slot: "pt", prop: "padding-top", value: "1rem" }],
      },
    ];
    const res = fold.foldDecls(v1Decls, planner.darkMedia());
    const ptCls = hash.hashClass("media:(min-width: 640px)|padding-top|1rem");
    assert.deepEqual(res.slots, [
      ["bg", { kind: "static", cls: "xankn8wb" }],
      ["hover|bg", { kind: "static", cls: "x9bopd11" }],
      ["line_height", { kind: "static", cls: "xvtehmnp" }],
      ["media:(min-width: 640px)|pt", { kind: "static", cls: ptCls }],
    ]);
    assert.equal(
      fold.renderStylesheet(res.rules.values()),
      [
        ".xvtehmnp{line-height:1.25rem}",
        ".xankn8wb{background-color:#18181b}",
        ".x9bopd11:hover{background-color:#2563eb}",
        `@media (min-width: 640px){.${ptCls}{padding-top:1rem}}`,
      ].join("\n"),
    );
  });
});

describe("lusx TypeScript planner", () => {
  test("static style, inline, and part_inline share CSS", () => {
    const decls = [
      { $: "s_const", name: "flex" },
      { $: "s_call", name: "w_pct", args: [{ $: "lit_int", value: 50 }] },
    ];
    const mod = planner.planModule(
      [site(1, "style", decls), site(2, "inline", decls), site(3, "part_inline", decls)],
      planner.darkMedia(),
    );
    assert.deepEqual(mod.diagnostics, []);
    assert.deepEqual(ruleKeys(mod), ["|display|flex", "|width|50%"]);
    const [stylePlan, inlinePlan, partPlan] = mod.sites;
    const widthCls = stylePlan.staticSlots[1][1];
    assert.equal(stylePlan.staticSlots[0][0], "display");
    assert.equal(stylePlan.staticSlots[0][1], "xyqma3hy");
    assert.deepEqual(
      [stylePlan.kind, inlinePlan.kind, partPlan.kind],
      ["style", "inline", "part_inline"],
    );
    for (const st of mod.sites) {
      assert.deepEqual(st.staticSlots, stylePlan.staticSlots);
      assert.deepEqual(st.inlineClasses, ["xyqma3hy", widthCls]);
      assert.deepEqual(st.evalSteps, []);
      assert.deepEqual(st.allEvalExprIds, []);
      assert.equal(st.needsIife, false);
    }
  });

  test("shorthand overwrite and unset only emit live rules", () => {
    const mod = plan([
      { $: "s_call", name: "p", args: [{ $: "lit_int", value: 6 }] },
      { $: "s_call", name: "pt", args: [{ $: "lit_int", value: 0 }] },
      { $: "s_const", name: "unset_pb" },
    ]);
    const [st] = mod.sites;
    assert.deepEqual(st.staticSlots, [
      ["pt", "x9g8au1y"],
      ["pr", "xldlnmlb"],
      ["pb", null],
      ["pl", "xrryoay4"],
    ]);
    assert.deepEqual(st.inlineClasses, ["x9g8au1y", "xldlnmlb", "xrryoay4"]);
    assert.deepEqual(ruleKeys(mod), [
      "|padding-left|1.5rem",
      "|padding-right|1.5rem",
      "|padding-top|0",
    ]);
  });

  test("static colors and deep condition nesting", () => {
    const mod = plan([
      {
        $: "s_call",
        name: "color",
        args: [
          {
            $: "c_call",
            name: "oklch",
            args: [
              { $: "lit_float", value: 0.5 },
              { $: "lit_float", value: 0.2 },
              { $: "lit_int", value: 180 },
            ],
          },
        ],
      },
      {
        $: "s_call",
        name: "sm",
        args: [
          {
            $: "lit_list",
            items: [
              {
                $: "s_call",
                name: "hover",
                args: [
                  {
                    $: "lit_list",
                    items: [
                      {
                        $: "s_call",
                        name: "bg",
                        args: [
                          {
                            $: "c_call",
                            name: "alpha",
                            args: [
                              { $: "c_const", name: "blue_600" },
                              { $: "lit_int", value: 85 },
                            ],
                          },
                        ],
                      },
                    ],
                  },
                ],
              },
            ],
          },
        ],
      },
      {
        $: "s_call",
        name: "container",
        args: [
          { $: "lit_string", value: "card" },
          { $: "lit_string", value: "(width > 20rem)" },
          {
            $: "lit_list",
            items: [
              {
                $: "s_call",
                name: "media",
                args: [
                  { $: "lit_string", value: "(orientation: landscape)" },
                  {
                    $: "lit_list",
                    items: [
                      {
                        $: "s_call",
                        name: "data",
                        args: [
                          { $: "lit_string", value: "size" },
                          { $: "lit_string", value: "lg" },
                          {
                            $: "lit_list",
                            items: [
                              {
                                $: "s_call",
                                name: "aria_expanded",
                                args: [
                                  {
                                    $: "lit_list",
                                    items: [
                                      {
                                        $: "s_call",
                                        name: "aria",
                                        args: [
                                          { $: "lit_string", value: "busy" },
                                          { $: "lit_string", value: "true" },
                                          {
                                            $: "lit_list",
                                            items: [
                                              {
                                                $: "s_call",
                                                name: "bg",
                                                args: [
                                                  {
                                                    $: "c_call",
                                                    name: "var",
                                                    args: [{ $: "color_var", name: "surface" }],
                                                  },
                                                ],
                                              },
                                              {
                                                $: "s_call",
                                                name: "border_color",
                                                args: [
                                                  {
                                                    $: "c_call",
                                                    name: "hex",
                                                    args: [{ $: "lit_string", value: "#123" }],
                                                  },
                                                ],
                                              },
                                            ],
                                          },
                                        ],
                                      },
                                    ],
                                  },
                                ],
                              },
                            ],
                          },
                        ],
                      },
                    ],
                  },
                ],
              },
            ],
          },
        ],
      },
    ]);
    assert.deepEqual(mod.diagnostics, []);
    const prefix =
      "container:card:(width \\> 20rem)>media:(orientation: landscape)>data:size=lg>aria:expanded=true>aria:busy=true";
    assert.deepEqual(ruleKeys(mod), [
      `${prefix}|background-color|var(--surface)`,
      `${prefix}|border-color|#123`,
      "sm>hover|background-color|color-mix(in oklab, oklch(54.6% 0.245 262.881) 85%, transparent)",
      "|color|oklch(0.5 0.2 180)",
    ]);
    const css = planner.renderCss(mod.rules);
    assert.ok(css.includes("@media (min-width: 40rem){"));
    assert.ok(css.includes("@media (orientation: landscape){@container card (width > 20rem){"));
    assert.ok(
      css.includes(
        '[aria-busy="true"][aria-expanded="true"][data-size="lg"]{background-color:var(--surface)}',
      ),
    );
  });

  test("dynamic fraction and partial color alpha", () => {
    const mod = plan([
      {
        $: "s_call",
        name: "w_frac",
        args: [
          { $: "runtime", exprId: 31, hasIifeHazard: false },
          { $: "lit_int", value: 2 },
        ],
      },
      {
        $: "s_call",
        name: "bg",
        args: [
          {
            $: "c_call",
            name: "alpha",
            args: [
              { $: "runtime", exprId: 17, hasIifeHazard: false },
              { $: "lit_int", value: 85 },
            ],
          },
        ],
      },
      {
        $: "s_call",
        name: "hover",
        args: [
          {
            $: "lit_list",
            items: [
              {
                $: "s_call",
                name: "bg",
                args: [
                  {
                    $: "c_call",
                    name: "alpha",
                    args: [
                      { $: "c_const", name: "blue_600" },
                      { $: "runtime", exprId: 9, hasIifeHazard: false },
                    ],
                  },
                ],
              },
              {
                $: "s_call",
                name: "color",
                args: [
                  {
                    $: "c_call",
                    name: "alpha",
                    args: [
                      {
                        $: "c_call",
                        name: "alpha",
                        args: [
                          { $: "c_const", name: "blue_600" },
                          { $: "lit_int", value: 120 },
                        ],
                      },
                      { $: "runtime", exprId: 4, hasIifeHazard: false },
                    ],
                  },
                ],
              },
            ],
          },
        ],
      },
      {
        $: "s_call",
        name: "border_color",
        args: [
          {
            $: "c_call",
            name: "alpha",
            args: [
              { $: "runtime", exprId: 7, hasIifeHazard: false },
              { $: "runtime", exprId: 3, hasIifeHazard: false },
            ],
          },
        ],
      },
    ]);
    const [st] = mod.sites;
    assert.equal(st.evalSteps.length, 5);
    assert.equal(st.evalSteps[0].survivingTargets[0].varName, "--x-gexw0q");
    assert.equal(st.evalSteps[2].survivingTargets[0].varName, "--x-opx81e");
    assert.deepEqual(st.allEvalExprIds, [31, 17, 9, 4, 7, 3]);
    assert.equal(st.needsIife, false);
  });

  test("overwritten steps preserve evaluation and partially overwritten steps reuse evaluation", () => {
    const dead = plan([
      {
        $: "s_call",
        name: "w_frac",
        args: [
          { $: "runtime", exprId: 9, hasIifeHazard: false },
          { $: "runtime", exprId: 7, hasIifeHazard: false },
        ],
      },
      { $: "s_call", name: "w_px", args: [{ $: "runtime", exprId: 5, hasIifeHazard: false }] },
      { $: "s_const", name: "w_full" },
      { $: "s_call", name: "h_px", args: [{ $: "runtime", exprId: 2, hasIifeHazard: false }] },
      { $: "s_const", name: "unset_h" },
    ]);
    const [deadSite] = dead.sites;
    assert.equal(deadSite.needsIife, true);
    assert.deepEqual(deadSite.allEvalExprIds, [9, 7, 5, 2]);
    assert.deepEqual(
      deadSite.evalSteps.map((st) => st.survivingTargets.length),
      [0, 0, 0],
    );
    assert.deepEqual(ruleKeys(dead), ["|width|100%"]);

    const partial = plan([
      { $: "s_call", name: "p", args: [{ $: "runtime", exprId: 13, hasIifeHazard: false }] },
      { $: "s_const", name: "unset_pb" },
      { $: "s_call", name: "pt", args: [{ $: "lit_int", value: 0 }] },
    ]);
    const [partialSite] = partial.sites;
    assert.equal(partialSite.needsIife, false);
    assert.deepEqual(
      partialSite.evalSteps[0].survivingTargets.map((t) => t.slotKey),
      ["pr", "pl"],
    );
  });

  test("reordered dynamic winners require IIFE and reject IIFE hazards", () => {
    const reordered = plan([
      { $: "s_const", name: "w_full" },
      { $: "s_call", name: "opacity", args: [{ $: "runtime", exprId: 18, hasIifeHazard: false }] },
      {
        $: "s_call",
        name: "w_frac",
        args: [
          { $: "runtime", exprId: 2, hasIifeHazard: false },
          { $: "lit_int", value: 2 },
        ],
      },
    ]);
    const [rSite] = reordered.sites;
    assert.equal(rSite.needsIife, true);
    assert.deepEqual(rSite.allEvalExprIds, [18, 2]);

    const decl = {
      $: "s_call",
      name: "bg",
      args: [
        {
          $: "c_call",
          name: "alpha",
          args: [
            { $: "runtime", exprId: 4, hasIifeHazard: true },
            { $: "lit_int", value: 85 },
          ],
        },
      ],
    };
    const rejected = planner.planModule(
      [
        site(1, "style", [
          { $: "s_const", name: "flex" },
          decl,
          { $: "s_const", name: "unset_bg" },
        ]),
        site(
          2,
          "inline",
          [
            { $: "s_const", name: "w_full" },
            {
              $: "s_call",
              name: "opacity",
              args: [{ $: "runtime", exprId: 6, hasIifeHazard: false }],
            },
            {
              $: "s_call",
              name: "w_px",
              args: [{ $: "runtime", exprId: 8, hasIifeHazard: false }],
            },
          ],
          true,
        ),
      ],
      planner.darkMedia(),
    );
    assert.deepEqual(rejected.sites, []);
    assert.deepEqual(rejected.rules, []);
    assert.deepEqual(
      rejected.diagnostics.map((d) => [d.start, d.code]),
      [
        [10, "LUSX_IIFE_HAZARD"],
        [20, "LUSX_IIFE_HAZARD"],
      ],
    );

    const accepted = planner.planModule(
      [site(3, "part_inline", [decl], true)],
      planner.darkMedia(),
    );
    assert.equal(accepted.diagnostics.length, 0);
    assert.equal(accepted.sites[0].needsIife, false);
  });

  test("dynamic exclusions, unsupported exprs, and condition validation discard entire sites", () => {
    const excluded = ["border_w", "w_var", "h_var", "rounded_var"];
    const failing = excluded.map((name, i) =>
      site(i + 1, "style", [
        { $: "s_const", name: "flex" },
        {
          $: "s_call",
          name: "opacity",
          args: [{ $: "runtime", exprId: 11, hasIifeHazard: false }],
        },
        { $: "s_call", name, args: [{ $: "runtime", exprId: 0, hasIifeHazard: false }] },
      ]),
    );
    const accepted = site(5, "style", [
      { $: "s_call", name: "border_w", args: [{ $: "lit_int", value: 0 }] },
    ]);
    const mod = planner.planModule([accepted, ...failing], planner.darkMedia());
    assert.equal(mod.sites.length, 1);
    assert.equal(mod.sites[0].siteId, 5);
    assert.deepEqual(
      mod.diagnostics.map((d) => [d.start, d.code]),
      [
        [10, "LUSX_UNSUPPORTED_DYNAMIC"],
        [20, "LUSX_UNSUPPORTED_DYNAMIC"],
        [30, "LUSX_UNSUPPORTED_DYNAMIC"],
        [40, "LUSX_UNSUPPORTED_DYNAMIC"],
      ],
    );

    const badExpr = plan([
      { $: "s_const", name: "flex" },
      {
        $: "s_call",
        name: "bg",
        args: [
          {
            $: "c_call",
            name: "alpha",
            args: [
              { $: "runtime", exprId: 1, hasIifeHazard: false },
              { $: "unsupported", start: 83, reason: "spread color argument" },
            ],
          },
        ],
      },
    ]);
    assert.deepEqual(badExpr.sites, []);
    assert.deepEqual(badExpr.rules, []);
    assert.equal(badExpr.diagnostics[0].start, 83);
    assert.equal(badExpr.diagnostics[0].code, "LUSX_UNSUPPORTED_EXPR");
    assert.ok(badExpr.diagnostics[0].message.includes("spread color argument"));

    const condErr = planner.planModule(
      [
        site(1, "inlineProps", [{ $: "unsupported", start: 11, reason: "spread decls" }]),
        site(2, "inlineAttrs", [{ $: "unsupported", start: 22, reason: "mutable array" }]),
      ],
      planner.darkMedia(),
    );
    assert.ok(condErr.diagnostics[0].message.includes("inlineProps"));
    assert.ok(condErr.diagnostics[1].message.includes("inlineAttrs"));
  });

  test("dynamic hex/oklch lowering and dark config independence", () => {
    const dyn = plan([
      {
        $: "s_call",
        name: "bg",
        args: [
          { $: "c_call", name: "hex", args: [{ $: "runtime", exprId: 10, hasIifeHazard: false }] },
        ],
      },
      {
        $: "s_call",
        name: "color",
        args: [
          {
            $: "c_call",
            name: "oklch",
            args: [
              { $: "runtime", exprId: 20, hasIifeHazard: false },
              { $: "lit_float", value: 0.2 },
              { $: "lit_float", value: 250.0 },
            ],
          },
        ],
      },
    ]);
    assert.deepEqual(dyn.diagnostics, []);
    assert.deepEqual(dyn.sites[0].allEvalExprIds, [10, 20]);

    const darkSrc = [
      site(1, "style", [
        {
          $: "s_call",
          name: "dark",
          args: [
            {
              $: "lit_list",
              items: [{ $: "s_call", name: "bg", args: [{ $: "c_const", name: "zinc_950" }] }],
            },
          ],
        },
      ]),
    ];
    const dc = planner.planModule(darkSrc, planner.darkClass());
    const ds = planner.planModule(darkSrc, planner.darkSelector("[data-theme=dark]"));
    assert.equal(
      planner.renderCss(dc.rules),
      ".dark .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
    );
    assert.equal(
      planner.renderCss(ds.rules),
      "[data-theme=dark] .xub595ux{background-color:oklch(14.1% 0.005 285.823)}",
    );
    assert.deepEqual(dc.sites, ds.sites);
  });
});
