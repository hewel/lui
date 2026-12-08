import fs from "node:fs/promises";
import path from "node:path";

const BENCH_DIR = import.meta.dirname;
const REPO_ROOT = path.resolve(BENCH_DIR, "../..");
const LUSX_PKG_DIR = path.join(REPO_ROOT, "packages/lusx");

const BG_COLORS = [
  "slate-50", "slate-100", "slate-200", "slate-800", "slate-900",
  "gray-50", "gray-100", "gray-200", "gray-800", "gray-900",
  "zinc-50", "zinc-100", "zinc-200", "zinc-800", "zinc-900",
  "blue-50", "blue-100", "blue-500", "blue-600", "blue-700",
  "emerald-50", "emerald-100", "emerald-500", "emerald-600",
  "amber-50", "amber-100", "amber-500", "amber-600",
  "red-50", "red-100", "red-500", "red-600",
];

const TEXT_COLORS = [
  "slate-900", "slate-700", "slate-600", "zinc-900", "zinc-700",
  "gray-900", "gray-700", "white", "blue-600", "emerald-700", "amber-700", "red-700",
];

const BORDER_COLORS = [
  "slate-200", "slate-300", "zinc-200", "zinc-300", "zinc-700", "zinc-800",
  "gray-200", "gray-300", "blue-400", "blue-500", "emerald-500", "amber-500", "red-500",
];

const HOVER_BGS = [
  "slate-100", "slate-200", "zinc-100", "zinc-800", "gray-100",
  "blue-600", "blue-700", "emerald-600", "emerald-700", "amber-600", "red-600",
];

const DARK_BGS = [
  "slate-900", "slate-950", "zinc-900", "zinc-950", "gray-900", "gray-950",
];

const DARK_TEXTS = ["slate-100", "slate-200", "zinc-100", "zinc-200", "white"];
const FOCUS_BORDERS = ["blue-500", "emerald-500", "amber-500", "red-500"];
const PADS = [2, 3, 4, 5, 6, 8];
const MD_PADS = [4, 6, 8, 10];
const GAPS = [1, 2, 3, 4, 6];
const LG_GAPS = [4, 6, 8];
const RADII = [
  { tw: "rounded-sm", ts: "roundedSm", gleam: "rounded_sm" },
  { tw: "rounded-md", ts: "roundedMd", gleam: "rounded_md" },
  { tw: "rounded-lg", ts: "roundedLg", gleam: "rounded_lg" },
  { tw: "rounded-xl", ts: "roundedXl", gleam: "rounded_xl" },
  { tw: "rounded-2xl", ts: "rounded2xl", gleam: "rounded_2xl" },
];
const TEXT_SIZES = [
  { tw: "text-xs", ts: "textXs", gleam: "text_xs" },
  { tw: "text-sm", ts: "textSm", gleam: "text_sm" },
  { tw: "text-base", ts: "textBase", gleam: "text_base" },
  { tw: "text-lg", ts: "textLg", gleam: "text_lg" },
  { tw: "text-xl", ts: "textXl", gleam: "text_xl" },
];
const WEIGHTS = [
  { tw: "font-normal", ts: "fontNormal", gleam: "font_normal" },
  { tw: "font-medium", ts: "fontMedium", gleam: "font_medium" },
  { tw: "font-semibold", ts: "fontSemibold", gleam: "font_semibold" },
  { tw: "font-bold", ts: "fontBold", gleam: "font_bold" },
];
const SHADOWS = [
  { tw: "shadow-none", ts: "shadowNone", gleam: "shadow_none" },
  { tw: "shadow-sm", ts: "shadowSm", gleam: "shadow_sm" },
  { tw: "shadow-md", ts: "shadowMd", gleam: "shadow_md" },
  { tw: "shadow-lg", ts: "shadowLg", gleam: "shadow_lg" },
];
const LAYOUTS = [
  { tw: ["flex", "flex-col"], ts: ["s.flex", "s.flexCol"], gleam: ["s.flex", "s.flex_col"] },
  {
    tw: ["flex", "flex-row", "items-center", "justify-between"],
    ts: ["s.flex", "s.flexRow", "s.itemsCenter", "s.justifyBetween"],
    gleam: ["s.flex", "s.flex_row", "s.items_center", "s.justify_between"],
  },
  { tw: ["grid", "grid-cols-2"], ts: ["s.grid", "s.gridCols(2)"], gleam: ["s.grid", "s.grid_cols(2)"] },
  { tw: ["grid", "grid-cols-3"], ts: ["s.grid", "s.gridCols(3)"], gleam: ["s.grid", "s.grid_cols(3)"] },
];

function colorToTs(twColor) {
  if (twColor === "white" || twColor === "black") return `c.${twColor}`;
  const [name, shade] = twColor.split("-");
  return `c.${name}${shade}`;
}

function colorToGleam(twColor) {
  if (twColor === "white" || twColor === "black") return `c.${twColor}`;
  return `c.${twColor.replace("-", "_")}`;
}

export function componentSpec(i) {
  // Deterministic coprime strides so scales 10 / 100 / 500 produce realistic
  // design-system coverage and overlap without artificial explosion.
  const bg = BG_COLORS[(i * 7 + 3) % BG_COLORS.length];
  const text = TEXT_COLORS[(i * 5 + 1) % TEXT_COLORS.length];
  const border = BORDER_COLORS[(i * 3 + 2) % BORDER_COLORS.length];
  const hoverBg = HOVER_BGS[(i * 11 + 4) % HOVER_BGS.length];
  const darkBg = DARK_BGS[(i * 5) % DARK_BGS.length];
  const darkText = DARK_TEXTS[(i * 3) % DARK_TEXTS.length];
  const focusBorder = FOCUS_BORDERS[i % FOCUS_BORDERS.length];
  const pad = PADS[(i * 5) % PADS.length];
  const mdPad = MD_PADS[(i * 3) % MD_PADS.length];
  const gap = GAPS[(i * 3 + 1) % GAPS.length];
  const lgGap = LG_GAPS[i % LG_GAPS.length];
  const radius = RADII[i % RADII.length];
  const textSize = TEXT_SIZES[(i * 2) % TEXT_SIZES.length];
  const weight = WEIGHTS[(i * 3) % WEIGHTS.length];
  const shadow = SHADOWS[(i * 3 + 1) % SHADOWS.length];
  const layout = LAYOUTS[i % LAYOUTS.length];
  const borderWidth = i % 3 === 0
    ? { tw: "border-2", ts: "s.border2", gleam: "s.border_2" }
    : { tw: "border", ts: "s.border", gleam: "s.border" };

  return {
    index: i,
    bg,
    text,
    border,
    hoverBg,
    darkBg,
    darkText,
    focusBorder,
    pad,
    mdPad,
    gap,
    lgGap,
    radius,
    textSize,
    weight,
    shadow,
    layout,
    borderWidth,
  };
}

function cardTwClasses(spec) {
  return [
    ...spec.layout.tw,
    "relative",
    "overflow-hidden",
    `gap-${spec.gap}`,
    `p-${spec.pad}`,
    `md:p-${spec.mdPad}`,
    `lg:gap-${spec.lgGap}`,
    spec.radius.tw,
    spec.borderWidth.tw,
    `border-${spec.border}`,
    `bg-${spec.bg}`,
    `text-${spec.text}`,
    spec.textSize.tw,
    spec.weight.tw,
    spec.shadow.tw,
    "select-none",
    "transition-colors",
    `hover:bg-${spec.hoverBg}`,
    `focus-visible:border-${spec.focusBorder}`,
    `data-[state=open]:border-${spec.focusBorder}`,
    `aria-[expanded=true]:bg-${spec.hoverBg}`,
    `dark:bg-${spec.darkBg}`,
    `dark:text-${spec.darkText}`,
  ].join(" ");
}

function cardTsDecls(spec) {
  return [
    ...spec.layout.ts,
    "s.relative",
    "s.overflowHidden",
    `s.gap(${spec.gap})`,
    `s.p(${spec.pad})`,
    `s.md([s.p(${spec.mdPad})])`,
    `s.lg([s.gap(${spec.lgGap})])`,
    `s.${spec.radius.ts}`,
    spec.borderWidth.ts,
    `s.borderColor(${colorToTs(spec.border)})`,
    `s.bg(${colorToTs(spec.bg)})`,
    `s.color(${colorToTs(spec.text)})`,
    `s.${spec.textSize.ts}`,
    `s.${spec.weight.ts}`,
    `s.${spec.shadow.ts}`,
    "s.selectNone",
    "s.transitionColors",
    `s.hover([s.bg(${colorToTs(spec.hoverBg)})])`,
    `s.focusVisible([s.borderColor(${colorToTs(spec.focusBorder)})])`,
    `s.data("state", "open", [s.borderColor(${colorToTs(spec.focusBorder)})])`,
    `s.aria("expanded", "true", [s.bg(${colorToTs(spec.hoverBg)})])`,
    `s.dark([s.bg(${colorToTs(spec.darkBg)}), s.color(${colorToTs(spec.darkText)})])`,
  ].join(", ");
}

function cardGleamDecls(spec) {
  return [
    ...spec.layout.gleam,
    "s.relative",
    "s.overflow_hidden",
    `s.gap(${spec.gap})`,
    `s.p(${spec.pad})`,
    `s.md([s.p(${spec.mdPad})])`,
    `s.lg([s.gap(${spec.lgGap})])`,
    `s.${spec.radius.gleam}`,
    spec.borderWidth.gleam,
    `s.border_color(${colorToGleam(spec.border)})`,
    `s.bg(${colorToGleam(spec.bg)})`,
    `s.color(${colorToGleam(spec.text)})`,
    `s.${spec.textSize.gleam}`,
    `s.${spec.weight.gleam}`,
    `s.${spec.shadow.gleam}`,
    "s.select_none",
    "s.transition_colors",
    `s.hover([s.bg(${colorToGleam(spec.hoverBg)})])`,
    `s.focus_visible([s.border_color(${colorToGleam(spec.focusBorder)})])`,
    `s.data("state", "open", [s.border_color(${colorToGleam(spec.focusBorder)})])`,
    `s.aria("expanded", "true", [s.bg(${colorToGleam(spec.hoverBg)})])`,
    `s.dark([s.bg(${colorToGleam(spec.darkBg)}), s.color(${colorToGleam(spec.darkText)})])`,
  ].join(", ");
}

export async function generateTailwindFixture(dir, { count, mode = "static", preflight = false, darkClass = false }) {
  const srcDir = path.join(dir, "src");
  const compDir = path.join(srcDir, "components");
  await fs.mkdir(compDir, { recursive: true });
  await fs.symlink(path.join(BENCH_DIR, "node_modules"), path.join(dir, "node_modules"), "dir");

  const darkRule = darkClass ? `@custom-variant dark (&:where(.dark, .dark *));\n` : "";
  const cssContent = preflight
    ? `@import "tailwindcss" source("./src");\n${darkRule}`
    : `@layer theme, base, components, utilities;\n@import "tailwindcss/theme.css" layer(theme);\n@import "tailwindcss/utilities.css" layer(utilities) source("./src");\n${darkRule}`;

  await fs.writeFile(path.join(dir, "package.json"), '{"type":"module","sideEffects":false}\n');
  await fs.writeFile(
    path.join(dir, "index.html"),
    '<!doctype html><html><head><title>TW4 Bench</title></head><body><div id="app"></div><script type="module" src="/src/main.ts"></script></body></html>\n',
  );
  await fs.writeFile(path.join(dir, "style.css"), cssContent);
  const tokenLines = [
    'export const BRAND_BG = "bg-blue-600";',
    'export const BRAND_HOVER_BG = "hover:bg-blue-700";',
  ];
  if (mode === "overridable") {
    tokenLines.push('export const COMPACT_OVERRIDE = "px-2 py-1 pt-0 rounded-md";');
  }
  await fs.writeFile(path.join(srcDir, "tokens.ts"), tokenLines.join("\n") + "\n");

  const imports = [];
  const exportsList = [];
  for (let i = 0; i < count; i++) {
    const spec = componentSpec(i);
    const cardCls = cardTwClasses(spec);
    const file = path.join(compDir, `Comp${i}.ts`);
    if (mode === "static") {
      await fs.writeFile(
        file,
        `import { BRAND_BG, BRAND_HOVER_BG } from "../tokens.ts";
export function renderComp${i}() {
  return {
    card: { className: ${JSON.stringify(cardCls)} },
    badge: { className: \`inline-flex items-center px-3 py-1 rounded-full text-xs font-semibold text-white cursor-pointer \${BRAND_BG} \${BRAND_HOVER_BG}\` },
  };
}
if (import.meta.hot) import.meta.hot.accept();
`,
      );
    } else {
      await fs.writeFile(
        file,
        `import { twMerge } from "tailwind-merge";
import { BRAND_BG, BRAND_HOVER_BG, COMPACT_OVERRIDE } from "../tokens.ts";
const CARD_BASE = ${JSON.stringify(cardCls)};
const BADGE_BASE = \`inline-flex items-center px-3 py-1 rounded-full text-xs font-semibold text-white cursor-pointer \${BRAND_BG} \${BRAND_HOVER_BG}\`;
export function renderComp${i}(dense: boolean, widthPx: number, override?: string) {
  return {
    card: {
      className: twMerge(CARD_BASE, dense && COMPACT_OVERRIDE, override),
      style: { width: \`\${widthPx}px\` },
    },
    badge: { className: BADGE_BASE },
  };
}
if (import.meta.hot) import.meta.hot.accept();
`,
      );
    }
    imports.push(`import { renderComp${i} } from "./components/Comp${i}.ts";`);
    exportsList.push(`renderComp${i}`);
  }

  const callArgs = mode === "static" ? "" : "i % 2 === 0, 120 + (i % 40)";
  await fs.writeFile(
    path.join(srcDir, "main.ts"),
    `import "../style.css";
${imports.join("\n")}
const fns = [${exportsList.join(", ")}];
export function runAll() {
  return fns.map((fn, i) => (fn as any)(${callArgs}));
}
(globalThis as any).__benchApp = { runAll, count: fns.length };
`,
  );
  return {
    dir,
    entry: path.join(srcDir, "main.ts"),
    tokensFile: path.join(srcDir, "tokens.ts"),
    firstComponentFile: path.join(compDir, "Comp0.ts"),
  };
}

export async function generateLusxTsFixture(dir, { count, mode = "static" }) {
  const srcDir = path.join(dir, "src");
  const compDir = path.join(srcDir, "components");
  await fs.mkdir(compDir, { recursive: true });
  await fs.symlink(path.join(BENCH_DIR, "node_modules"), path.join(dir, "node_modules"), "dir");

  await fs.writeFile(path.join(dir, "package.json"), '{"type":"module","sideEffects":false}\n');
  await fs.writeFile(
    path.join(dir, "index.html"),
    '<!doctype html><html><head><title>Lusx TS Bench</title></head><body><div id="app"></div><script type="module" src="/src/main.ts"></script></body></html>\n',
  );
  await fs.writeFile(
    path.join(srcDir, "tokens.ts"),
    [
      'import * as c from "lusx-ts/c";',
      "export const BRAND = c.blue600;",
      "export const BRAND_HOVER = c.blue700;",
    ].join("\n") + "\n",
  );

  if (mode === "overridable") {
    await fs.writeFile(
      path.join(srcDir, "shared.ts"),
      `import { style } from "lusx-ts";
import * as s from "lusx-ts/s";
export const COMPACT_OVERRIDE = style([s.px(2), s.py(1), s.pt(0), s.roundedMd]);
`,
    );
  }

  const imports = [];
  const exportsList = [];
  for (let i = 0; i < count; i++) {
    const spec = componentSpec(i);
    const decls = cardTsDecls(spec);
    const file = path.join(compDir, `Comp${i}.ts`);
    if (mode === "static") {
      await fs.writeFile(
        file,
        `import { inlineProps } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { BRAND, BRAND_HOVER } from "../tokens.ts";
export function renderComp${i}() {
  return {
    card: inlineProps([${decls}]),
    badge: inlineProps([s.inlineFlex, s.itemsCenter, s.px(3), s.py(1), s.roundedFull, s.textXs, s.fontSemibold, s.color(c.white), s.cursorPointer, s.bg(BRAND), s.hover([s.bg(BRAND_HOVER)])]),
  };
}
if (import.meta.hot) import.meta.hot.accept();
`,
      );
    } else {
      await fs.writeFile(
        file,
        `import { inlineProps, props, style, type Style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { COMPACT_OVERRIDE } from "../shared.ts";
import { BRAND, BRAND_HOVER } from "../tokens.ts";
const CARD_BASE = style([${decls}]);
export function renderComp${i}(dense: boolean, widthPx: number, override?: Style) {
  return {
    card: props(CARD_BASE, dense && COMPACT_OVERRIDE, style([s.wPx(widthPx)]), override),
    badge: inlineProps([s.inlineFlex, s.itemsCenter, s.px(3), s.py(1), s.roundedFull, s.textXs, s.fontSemibold, s.color(c.white), s.cursorPointer, s.bg(BRAND), s.hover([s.bg(BRAND_HOVER)])]),
  };
}
if (import.meta.hot) import.meta.hot.accept();
`,
      );
    }
    imports.push(`import { renderComp${i} } from "./components/Comp${i}.ts";`);
    exportsList.push(`renderComp${i}`);
  }

  const callArgs = mode === "static" ? "" : "i % 2 === 0, 120 + (i % 40)";
  const mainBody = `${imports.join("\n")}
const fns = [${exportsList.join(", ")}];
export function runAll() {
  return fns.map((fn, i) => (fn as any)(${callArgs}));
}
(globalThis as any).__benchApp = { runAll, count: fns.length };
`;
  await fs.writeFile(path.join(srcDir, "main.ts"), `import "virtual:lusx.css";\n${mainBody}`);
  await fs.writeFile(path.join(srcDir, "main.rolldown.ts"), mainBody);
  return {
    dir,
    entry: path.join(srcDir, "main.ts"),
    rolldownEntry: path.join(srcDir, "main.rolldown.ts"),
    tokensFile: path.join(srcDir, "tokens.ts"),
    firstComponentFile: path.join(compDir, "Comp0.ts"),
  };
}

export async function generateLusxGleamFixture(dir, { count, mode = "static" }) {
  const srcDir = path.join(dir, "src");
  const compDir = path.join(srcDir, "bench_app");
  await fs.mkdir(compDir, { recursive: true });

  const relLui = path.relative(dir, REPO_ROOT).replaceAll("\\", "/");
  const relLusx = path.relative(dir, LUSX_PKG_DIR).replaceAll("\\", "/");
  await fs.writeFile(
    path.join(dir, "gleam.toml"),
    `name = "lusx_bench_app"
version = "0.1.0"
target = "javascript"

[dependencies]
gleam_stdlib = ">= 0.51.0 and < 2.0.0"
lui = { path = "${relLui}" }
lusx = { path = "${relLusx}" }
`,
  );

  // Derive manifest.toml from examples/lusx/manifest.toml so `gleam build` stays 100% offline.
  const manifestTemplate = await fs.readFile(path.join(REPO_ROOT, "examples/lusx/manifest.toml"), "utf8");
  const manifest = manifestTemplate
    .replaceAll('path = "../../packages/lusx"', `path = "${relLusx}"`)
    .replaceAll('path = "../.."', `path = "${relLui}"`);
  await fs.writeFile(path.join(dir, "manifest.toml"), manifest);

  await fs.writeFile(
    path.join(compDir, "tokens.gleam"),
    `import lusx/c

pub const brand = c.blue_600

pub const brand_hover = c.blue_700
`,
  );

  if (mode === "overridable") {
    await fs.writeFile(
      path.join(compDir, "shared.gleam"),
      `import lusx
import lusx/s

pub fn compact_override() -> lusx.Style {
  lusx.style([s.px(2), s.py(1), s.pt(0), s.rounded_md])
}
`,
    );
  }

  const imports = [];
  const calls = [];
  for (let i = 0; i < count; i++) {
    const spec = componentSpec(i);
    const decls = cardGleamDecls(spec);
    const file = path.join(compDir, `comp_${i}.gleam`);
    if (mode === "static") {
      await fs.writeFile(
        file,
        `import lui/html
import lui/view
import lusx
import lusx/c
import lusx/s
import bench_app/tokens

pub fn render() -> view.Node(msg) {
  let badge =
    html.span([html.text("Tag")])
    |> lusx.inline([s.inline_flex, s.items_center, s.px(3), s.py(1), s.rounded_full, s.text_xs, s.font_semibold, s.color(c.white), s.cursor_pointer, s.bg(tokens.brand), s.hover([s.bg(tokens.brand_hover)])])
  html.div([badge])
  |> lusx.inline([${decls}])
}
`,
      );
      calls.push(`comp_${i}.render()`);
    } else {
      await fs.writeFile(
        file,
        `import gleam/option.{type Option}
import lui/html
import lui/view
import lusx
import lusx/c
import lusx/s
import bench_app/shared
import bench_app/tokens

fn card_base() -> lusx.Style {
  lusx.style([${decls}])
}

pub fn render(
  dense: Bool,
  width_px: Int,
  override: Option(lusx.Style),
) -> view.Node(msg) {
  let badge =
    html.span([html.text("Tag")])
    |> lusx.inline([s.inline_flex, s.items_center, s.px(3), s.py(1), s.rounded_full, s.text_xs, s.font_semibold, s.color(c.white), s.cursor_pointer, s.bg(tokens.brand), s.hover([s.bg(tokens.brand_hover)])])
  html.div([badge])
  |> lusx.apply([
    card_base(),
    lusx.when(dense, shared.compact_override()),
    lusx.style([s.w_px(width_px)]),
    lusx.opt(override),
  ])
}
`,
      );
      const denseArg = i % 2 === 0 ? "True" : "False";
      const widthArg = 120 + (i % 40);
      calls.push(`comp_${i}.render(${denseArg}, ${widthArg}, option.None)`);
    }
    imports.push(`import bench_app/comp_${i}`);
  }

  await fs.writeFile(
    path.join(srcDir, "lusx_bench_app.gleam"),
    `${mode === "overridable" ? "import gleam/option\n" : ""}import lui/html
import lui/view
${imports.join("\n")}

pub fn run_all() -> view.Node(msg) {
  html.div([
    ${calls.join(",\n    ")}
  ])
}
`,
  );

  const entryMjs = path.join(dir, "entry.mjs");
  await fs.writeFile(
    entryMjs,
    `import { run_all } from "./build/dev/javascript/lusx_bench_app/lusx_bench_app.mjs";
export { run_all };
globalThis.__benchApp = { run_all };
`,
  );

  return {
    dir,
    entry: entryMjs,
    tokensFile: path.join(compDir, "tokens.gleam"),
    firstComponentFile: path.join(compDir, "comp_0.gleam"),
  };
}
