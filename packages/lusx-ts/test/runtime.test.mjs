import assert from "node:assert/strict";
import { describe, test } from "node:test";
import * as c from "../dist/c.js";
import {
  activeSlotCount,
  attrs,
  colorVar,
  empty,
  inlineAttrs,
  inlineProps,
  lenVar,
  merge,
  props,
  resolve,
  slotClass,
  slotVar,
  style,
  toClassString,
} from "../dist/index.js";
import * as rt from "../dist/runtime.js";
import * as s from "../dist/s.js";
import * as v from "../dist/var.js";
import { snakeToCamel, validateSpecsForTs } from "../scripts/gen.mjs";

describe("lusx JS runtime and uncompiled fallback", () => {
  test("uncompiled style produces deterministic atomic classes matching Gleam lusx hashes", async () => {
    const decls = [
      s.flex,
      s.flexCol,
      s.p(4),
      s.bg(c.blue500),
      s.hover([s.bg(c.blue600)]),
    ];
    const first = style(decls);
    const second = style(decls);

    const classes = toClassString(first);
    assert.ok(classes.length > 0);
    assert.equal(classes, toClassString(second));
    assert.equal(activeSlotCount(first), 8);

    // Direct cross-check against Gleam's compiled uncompiled runtime.
    const gleamMod = await import("../../lusx/build/dev/javascript/lusx/gleam.mjs");
    const gleamLusx = await import("../../lusx/build/dev/javascript/lusx/lusx.mjs");
    const gleamS = await import("../../lusx/build/dev/javascript/lusx/lusx/s.mjs");
    const gleamC = await import("../../lusx/build/dev/javascript/lusx/lusx/c.mjs");

    const gleamStyle = gleamLusx.style(
      gleamMod.toList([
        gleamS.flex,
        gleamS.flex_col,
        gleamS.p(4),
        gleamS.bg(gleamC.blue_500),
        gleamS.hover(gleamMod.toList([gleamS.bg(gleamC.blue_600)])),
      ]),
    );
    const gleamClasses = gleamLusx.to_class_string(gleamMod.toList([gleamStyle]));
    assert.equal(classes, gleamClasses);

    for (const slot of ["display", "flex_dir", "pt", "pr", "pb", "pl", "bg", "hover|bg"]) {
      const jsCls = slotClass(first, slot);
      const glCls = gleamLusx.slot_class(gleamMod.toList([gleamStyle]), slot);
      assert.ok(jsCls.length > 0, `expected non-empty class for slot ${slot}`);
      assert.equal(jsCls, glCls, `slot ${slot} hash mismatch with Gleam`);
    }

    // Frozen Gleam golden hash vectors (UTF-16, Tailwind v4 colors, conditions, escaping).
    assert.equal(slotClass(style([s.flex]), "display"), "xyqma3hy");
    assert.equal(
      slotClass(style([s.md([s.hover([s.bg(c.zinc700)])])]), "md>hover|bg"),
      "xxgzrjyr",
    );
    assert.equal(slotClass(style([s.textSm]), "line_height"), "xiv4sf0o");
    assert.equal(
      slotClass(style([s.dark([s.bg(c.zinc950)])]), "dark|bg"),
      "xub595ux",
    );
    assert.equal(
      slotClass(style([s.before([s.content("★")])]), "before|content"),
      "xd6zme72",
    );
    assert.equal(slotClass(style([s.content("日本語")]), "content"), "xksmr3kf");
    assert.equal(slotClass(style([s.content("🚀")]), "content"), "xiylf73b");
    assert.equal(
      slotClass(
        style([s.data("label", 'a"b\\c', [s.content("x")])]),
        'data:label=a"b\\c|content',
      ),
      "xjfdza83",
    );
    assert.equal(
      slotClass(style([s.bg(c.alpha(c.blue600, 85))]), "bg"),
      "xde5agpe",
    );
  });

  test("merge preserves null tombstones and handles variadic, nested arrays, and empty falsy inputs", () => {
    const base = style([s.flex, s.p(4), s.bg(c.blue500)]);
    const unsetBg = style([s.unsetBg]);
    const unsetP = style([s.unsetP]);

    // Tombstones remain explicitly `null` in merged Style slot tables.
    const mergedUnsetBg = merge(unsetBg);
    assert.equal(mergedUnsetBg.s.bg, null);

    const mergedUnsetP = merge(unsetP);
    for (const slot of ["pt", "pr", "pb", "pl"]) {
      assert.equal(mergedUnsetP.s[slot], null);
    }

    // Propagates tombstone through merge + nested arrays + false/null/undefined.
    const clearedBgProps = props(base, [false, null, undefined, merge(unsetBg)]);
    assert.equal(slotClass([base, [false, null, undefined, merge(unsetBg)]], "bg"), "");
    assert.equal(
      clearedBgProps.className,
      toClassString(style([s.flex, s.p(4)])),
    );

    const clearedAllP = merge(base, [false, [null, undefined, merge(unsetP)]]);
    assert.equal(activeSlotCount(clearedAllP), 2);
    for (const slot of ["pt", "pr", "pb", "pl"]) {
      assert.equal(slotClass(clearedAllP, slot), "");
    }
    assert.equal(slotClass(clearedAllP, "display"), slotClass(base, "display"));
    assert.equal(slotClass(clearedAllP, "bg"), slotClass(base, "bg"));

    // Last-writer-wins longhand override preserves sibling slots and first-inserted order.
    const ptOverride = style([s.pt(0)]);
    const overridden = merge(base, ptOverride);
    assert.equal(activeSlotCount(overridden), 6);
    assert.equal(slotClass(overridden, "pt"), slotClass(ptOverride, "pt"));
    assert.notEqual(slotClass(overridden, "pt"), slotClass(base, "pt"));
    assert.equal(slotClass(overridden, "pr"), slotClass(base, "pr"));
    assert.equal(slotClass(overridden, "pb"), slotClass(base, "pb"));
    assert.equal(slotClass(overridden, "pl"), slotClass(base, "pl"));
    assert.deepEqual(Object.keys(overridden.s), Object.keys(base.s));

    // Invalid inputs such as `0` or strings must throw TypeError (not treated as empty).
    assert.throws(() => merge(0), TypeError);
    assert.throws(() => props(0), TypeError);
    assert.throws(() => attrs("flex"), TypeError);
  });

  test("props omits absent className and style, never emits all/undefined, and does not mutate source style", () => {
    for (const emptyCall of [
      props(),
      props(empty),
      props(false, null, undefined),
      props([false, [null, undefined]]),
      props(style([s.unsetBg])),
    ]) {
      assert.deepEqual(emptyCall, {});
      assert.equal(Object.keys(emptyCall).length, 0);
      assert.equal("className" in emptyCall, false);
      assert.equal("style" in emptyCall, false);
      assert.equal("all" in emptyCall, false);
    }

    const staticStyle = style([s.flex, s.p(2)]);
    const staticProps = props(staticStyle);
    assert.equal(typeof staticProps.className, "string");
    assert.ok(staticProps.className.length > 0);
    assert.equal("style" in staticProps, false);
    assert.equal("all" in staticProps, false);
    assert.deepEqual(Object.keys(staticProps), ["className"]);

    // Dynamic single-style fast path: emits plain-prototype style object and never mutates source.
    const dynSingle = rt.__d(
      { display: "xyqma3hy" },
      [
        ["w", "x-w", "--x-a", "16px"],
        ["bg", "x-bg", "--x-b", "red"],
      ],
    );
    Object.freeze(dynSingle.s);
    const snapshot = JSON.stringify(dynSingle.s);

    const dynProps = props(dynSingle);
    assert.equal(dynProps.className, "xyqma3hy x-w x-bg");
    assert.equal(Object.getPrototypeOf(dynProps.style), Object.prototype);
    assert.deepEqual(dynProps.style, { "--x-a": "16px", "--x-b": "red" });
    assert.equal("all" in dynProps, false);
    assert.equal("all" in dynProps.style, false);

    // Mutating returned props/style does not affect the source Style.
    dynProps.className = "mutated";
    dynProps.style["--x-a"] = "999px";
    assert.equal(JSON.stringify(dynSingle.s), snapshot);
    assert.deepEqual(props(dynSingle).style, { "--x-a": "16px", "--x-b": "red" });

    // Dynamic slot with empty class omits `className` and retains `style`.
    const varOnly = rt.__d({}, [["w", "", "--x-only", "10px"]]);
    const varOnlyProps = props(varOnly);
    assert.equal("className" in varOnlyProps, false);
    assert.deepEqual(varOnlyProps, { style: { "--x-only": "10px" } });
  });

  test("attrs emits class and semicolon-delimited CSS string style and omits absent keys", () => {
    assert.deepEqual(attrs(), {});
    assert.deepEqual(attrs(empty, false, null, undefined), {});
    assert.equal("class" in attrs(empty), false);
    assert.equal("style" in attrs(empty), false);

    const staticAttrs = attrs(style([s.flex]));
    assert.deepEqual(staticAttrs, { class: "xyqma3hy" });
    assert.equal("style" in staticAttrs, false);
    assert.equal("className" in staticAttrs, false);

    const dyn = rt.__d({}, [
      ["w", "x-w", "--x-a", "16px"],
      ["bg", "x-bg", "--x-b", "red"],
    ]);
    assert.deepEqual(attrs(dyn), {
      class: "x-w x-bg",
      style: "--x-a:16px;--x-b:red",
    });

    const varOnly = rt.__d({}, [["w", "", "--x-a", "16px"]]);
    const varOnlyAttrs = attrs(varOnly);
    assert.equal("class" in varOnlyAttrs, false);
    assert.deepEqual(varOnlyAttrs, { style: "--x-a:16px" });
  });

  test("inlineProps and inlineAttrs runtime fallbacks match props(style(...)) and attrs(style(...))", () => {
    const cases = [
      [],
      [s.flex, s.flexCol, s.p(4), s.bg(c.blue500), s.hover([s.bg(c.blue600)])],
      [s.p(4), s.unsetPt],
      Object.freeze([s.textSm, s.roundedLg]),
    ];

    for (const decls of cases) {
      assert.deepEqual(inlineProps(decls), props(style(decls)));
      assert.deepEqual(inlineAttrs(decls), attrs(style(decls)));
    }

    // Internal compiled helpers __inlineProps / __inlineAttrs.
    assert.deepEqual(rt.__inlineProps("", []), {});
    assert.deepEqual(rt.__inlineAttrs("", []), {});
    assert.deepEqual(
      rt.__inlineProps("a b", [
        ["--x-a", "16px"],
        [["--x-pl", "--x-pr"], "1rem"],
      ]),
      {
        className: "a b",
        style: { "--x-a": "16px", "--x-pl": "1rem", "--x-pr": "1rem" },
      },
    );
    assert.deepEqual(
      rt.__inlineAttrs("a b", [
        ["--x-a", "16px"],
        [["--x-pl", "--x-pr"], "1rem"],
      ]),
      {
        class: "a b",
        style: "--x-a:16px;--x-pl:1rem;--x-pr:1rem",
      },
    );
  });

  test("resolve returns { className, vars } and inspection helpers agree", () => {
    assert.deepEqual(resolve(), { className: "", vars: [] });
    assert.deepEqual(resolve(empty, false, null, undefined), {
      className: "",
      vars: [],
    });

    const dyn = rt.__d(
      { display: "xyqma3hy", bg: null },
      [
        ["w", "x-w", "--x-a", "16px"],
        ["color", "x-c", "--x-b", "red"],
      ],
    );
    assert.deepEqual(resolve(dyn), {
      className: "xyqma3hy x-w x-c",
      vars: [
        ["--x-a", "16px"],
        ["--x-b", "red"],
      ],
    });
    assert.equal(toClassString(dyn), "xyqma3hy x-w x-c");
    assert.equal(activeSlotCount(dyn), 3);
    assert.equal(slotClass(dyn, "w"), "x-w");
    assert.equal(slotVar(dyn, "w"), "--x-a=16px");
    assert.equal(slotVar(dyn, "display"), "");
    assert.equal(slotClass(dyn, "bg"), "");
  });

  test("var tokens and color constructors normalize and format CSS accurately", () => {
    const brandBare = colorVar("brand");
    const brandPrefixed = colorVar("--brand");
    assert.deepEqual(brandBare, { name: "--brand" });
    assert.deepEqual(brandPrefixed, { name: "--brand" });
    assert.ok(Object.isFrozen(brandBare));
    assert.equal(v.colorVarName(brandBare), "--brand");
    assert.equal(v.colorVar("accent").name, "--accent");

    const gapBare = lenVar("gap");
    const gapPrefixed = lenVar("--gap");
    assert.deepEqual(gapBare, { name: "--gap" });
    assert.deepEqual(gapPrefixed, { name: "--gap" });
    assert.ok(Object.isFrozen(gapBare));
    assert.equal(v.lenVarName(gapBare), "--gap");

    const brandColor = c.var(brandBare);
    assert.deepEqual(brandColor, { css: "var(--brand)" });
    assert.ok(Object.isFrozen(brandColor));
    assert.equal(c.toCss(brandColor), "var(--brand)");

    const hexColor = c.hex("#3b82f6");
    assert.deepEqual(hexColor, { css: "#3b82f6" });
    assert.equal(c.toCss(hexColor), "#3b82f6");

    assert.equal(c.toCss(c.oklch(0.7, -0.0, 250)), "oklch(0.7 0 250)");
    assert.equal(c.toCss(c.oklch(1e-7, 0, 0)), "oklch(1e-7 0 0)");

    assert.equal(
      c.toCss(c.alpha(c.blue500, 50)),
      `color-mix(in oklab, ${c.toCss(c.blue500)} 50%, transparent)`,
    );
    assert.equal(
      c.toCss(c.alpha(c.white, -10)),
      "color-mix(in oklab, #fff 0%, transparent)",
    );
    assert.equal(
      c.toCss(c.alpha(c.black, 150)),
      "color-mix(in oklab, #000 100%, transparent)",
    );

    assert.throws(() => c.oklch(Number.NaN, 0, 0), RangeError);
    assert.throws(() => c.oklch(0.5, Number.POSITIVE_INFINITY, 0), RangeError);
    assert.throws(() => c.alpha(c.blue500, 50.5), RangeError);
    assert.throws(() => c.alpha(c.blue500, Number.NaN), RangeError);
  });

  test("finite/integer domain guards throw RangeError across formatters and s.* utilities", () => {
    // Valid spacing edge cases.
    assert.equal(rt.__fmt_space(0), "0");
    assert.equal(rt.__fmt_space(1), "0.25rem");
    assert.equal(rt.__fmt_space(2), "0.5rem");
    assert.equal(rt.__fmt_space(3), "0.75rem");
    assert.equal(rt.__fmt_space(4), "1rem");
    assert.equal(rt.__fmt_space(-3), "-0.75rem");

    // Invalid spacing must throw RangeError (never silently fall into ".75rem").
    for (const bad of [1.5, -0.5, Number.NaN, Number.POSITIVE_INFINITY, Number.NEGATIVE_INFINITY]) {
      assert.throws(() => rt.__fmt_space(bad), RangeError, `__fmt_space(${bad}) should throw RangeError`);
      assert.throws(() => s.p(bad), RangeError, `s.p(${bad}) should throw RangeError`);
    }

    // Other integer formatters & utilities.
    assert.throws(() => rt.__fmt_px(1.5), RangeError);
    assert.throws(() => rt.__fmt_px(Number.NaN), RangeError);
    assert.throws(() => rt.__fmt_int(1.2), RangeError);
    assert.throws(() => rt.__fmt_ms(Number.POSITIVE_INFINITY), RangeError);
    assert.throws(() => rt.__fmt_opacity(25.5), RangeError);
    assert.throws(() => rt.__fmt_grid(2.5), RangeError);
    assert.throws(() => rt.__fmt_span(Number.NaN), RangeError);
    assert.throws(() => rt.__fmt_frac(1.5, 2), RangeError);
    assert.throws(() => rt.__fmt_frac(1, 2.5), RangeError);
    assert.throws(() => rt.__fmt_color_alpha(c.blue500, 12.5), RangeError);

    assert.throws(() => s.wPx(1.5), RangeError);
    assert.throws(() => s.opacity(12.5), RangeError);
    assert.throws(() => s.duration(Number.NaN), RangeError);
    assert.throws(() => s.wFrac(1.5, 2), RangeError);

    // Finite float formatters & utilities reject NaN / Infinity while allowing finite decimals.
    assert.equal(rt.__fmt_rem(1.5), "1.5rem");
    assert.equal(rt.__fmt_pct(33.5), "33.5%");
    assert.throws(() => rt.__fmt_rem(Number.NaN), RangeError);
    assert.throws(() => rt.__fmt_rem(Number.POSITIVE_INFINITY), RangeError);
    assert.throws(() => rt.__fmt_pct(Number.NEGATIVE_INFINITY), RangeError);
    assert.throws(() => rt.__fmt_oklch(Number.NaN, 0.1, 200), RangeError);
    assert.throws(() => s.wRem(Number.POSITIVE_INFINITY), RangeError);
    assert.throws(() => s.wPct(Number.NaN), RangeError);
  });

  test("dynamic -> static override clears dynamic --x-* vars cleanly in merge, props, attrs, and resolve", () => {
    const dyn = rt.__d({}, [
      ["bg", "xdyn-bg", "--x-bg", rt.__fmt_color(c.blue500)],
      ["w", "xdyn-w", "--x-w", rt.__fmt_px(120)],
    ]);
    const staticBg = style([s.bg(c.emerald500)]);
    const expectedBgCls = slotClass(staticBg, "bg");

    // Partial override: bg becomes static (var cleared), w remains dynamic.
    const mergedPartial = merge(dyn, staticBg);
    assert.equal(slotClass(mergedPartial, "bg"), expectedBgCls);
    assert.equal(slotVar(mergedPartial, "bg"), "");
    assert.equal(slotClass(mergedPartial, "w"), "xdyn-w");
    assert.equal(slotVar(mergedPartial, "w"), "--x-w=120px");

    const partialProps = props(dyn, staticBg);
    assert.equal(partialProps.className, `${expectedBgCls} xdyn-w`);
    assert.deepEqual(partialProps.style, { "--x-w": "120px" });
    assert.equal("--x-bg" in partialProps.style, false);

    const partialAttrs = attrs(dyn, staticBg);
    assert.deepEqual(partialAttrs, {
      class: `${expectedBgCls} xdyn-w`,
      style: "--x-w:120px",
    });

    assert.deepEqual(resolve(dyn, staticBg), {
      className: `${expectedBgCls} xdyn-w`,
      vars: [["--x-w", "120px"]],
    });

    // Full override: all dynamic slots replaced by static -> `style` key omitted completely.
    const staticBoth = style([s.bg(c.emerald500), s.wFull]);
    const fullProps = props(dyn, staticBoth);
    assert.equal("style" in fullProps, false);
    assert.equal(
      fullProps.className,
      `${slotClass(staticBoth, "bg")} ${slotClass(staticBoth, "w")}`,
    );
    const fullAttrs = attrs(dyn, staticBoth);
    assert.equal("style" in fullAttrs, false);
    assert.equal(fullAttrs.class, fullProps.className);

    // Tombstone override of dynamic slots clears both classes and vars.
    const unsetBoth = style([s.unsetBg, s.unsetW]);
    assert.deepEqual(props(dyn, unsetBoth), {});
    assert.deepEqual(attrs(dyn, unsetBoth), {});
    assert.deepEqual(resolve(dyn, unsetBoth), { className: "", vars: [] });

    // Multi-slot dynamic (__dm) partially overridden by a static longhand clears only that slot's var.
    const dynPad = rt.__d({}, [
      rt.__dm(
        [
          ["pt", "xdyn-pt", "--x-pt"],
          ["pr", "xdyn-pr", "--x-pr"],
          ["pb", "xdyn-pb", "--x-pb"],
          ["pl", "xdyn-pl", "--x-pl"],
        ],
        rt.__fmt_space(4),
      ),
    ]);
    const staticPt = style([s.pt(2)]);
    const padProps = props(dynPad, staticPt);
    assert.deepEqual(padProps.style, {
      "--x-pr": "1rem",
      "--x-pb": "1rem",
      "--x-pl": "1rem",
    });
    assert.equal("--x-pt" in padProps.style, false);
    assert.equal(
      attrs(dynPad, staticPt).style,
      "--x-pr:1rem;--x-pb:1rem;--x-pl:1rem",
    );
  });

  test("gen.mjs snakeToCamel conversion and TS identifier validation", () => {
    assert.equal(snakeToCamel("flex_col"), "flexCol");
    assert.equal(snakeToCamel("text_2xl"), "text2xl");
    assert.equal(snakeToCamel("blue_500"), "blue500");
    assert.equal(snakeToCamel("aria_expanded"), "ariaExpanded");

    const baseTokens = {
      colors: {
        keywords: { white: "#fff" },
        palettes: { blue: { 500: "#00f" } },
      },
    };
    const baseCatalog = {
      static_consts: [{ name: "flex_col" }],
      param_utils: [],
      var_setters: [],
      unsets: [],
      conditions: [],
    };
    assert.doesNotThrow(() => validateSpecsForTs(baseTokens, baseCatalog));

    assert.throws(
      () =>
        validateSpecsForTs(baseTokens, {
          ...baseCatalog,
          static_consts: [{ name: "static" }],
        }),
      /Reserved JS keyword/,
    );
    assert.throws(
      () =>
        validateSpecsForTs(baseTokens, {
          ...baseCatalog,
          static_consts: [{ name: "flex_col" }, { name: "flex__col" }],
        }),
      /Duplicate JS export name/,
    );
    assert.throws(
      () =>
        validateSpecsForTs(
          { colors: { keywords: { var: "#000" }, palettes: {} } },
          baseCatalog,
        ),
      /Duplicate JS export name/,
    );
  });
});
