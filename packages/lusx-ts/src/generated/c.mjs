// Typed color palette and color constructors for `lusx-ts` (TypeScript).
// GENERATED FROM `packages/lusx/spec/tailwind-tokens.json` — DO NOT EDIT BY HAND.
import { colorVarName } from "../var.mjs";

function assertFiniteInt(n, name) {
  if (typeof n !== "number" || !Number.isInteger(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite integer, got ${String(n)}`);
  }
}

function assertFiniteNum(n, name) {
  if (typeof n !== "number" || !Number.isFinite(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite number, got ${String(n)}`);
  }
}

function fmtFloat(n) {
  const v = n === 0 ? 0 : n;
  return String(v).replace("e+", "e");
}

export function toCss(color) {
  return color.css;
}

export function hex(value) {
  return Object.freeze({ css: value });
}

export function oklch(l, ch, h) {
  assertFiniteNum(l, "oklch lightness");
  assertFiniteNum(ch, "oklch chroma");
  assertFiniteNum(h, "oklch hue");
  return Object.freeze({
    css: `oklch(${fmtFloat(l)} ${fmtFloat(ch)} ${fmtFloat(h)})`,
  });
}

export function alpha(color, pct) {
  assertFiniteInt(pct, "alpha");
  const clamped = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  return Object.freeze({
    css: `color-mix(in oklab, ${color.css} ${clamped}%, transparent)`,
  });
}

function _var(token) {
  return Object.freeze({ css: `var(${colorVarName(token)})` });
}

export { _var as var };

// Base Keywords
export const transparent = /* @__PURE__ */ Object.freeze({ css: "transparent" });
export const current = /* @__PURE__ */ Object.freeze({ css: "currentColor" });
export const white = /* @__PURE__ */ Object.freeze({ css: "#fff" });
export const black = /* @__PURE__ */ Object.freeze({ css: "#000" });

// Slate
export const slate50 = /* @__PURE__ */ Object.freeze({ css: "oklch(98.4% 0.003 247.858)" });
export const slate100 = /* @__PURE__ */ Object.freeze({ css: "oklch(96.8% 0.007 247.896)" });
export const slate200 = /* @__PURE__ */ Object.freeze({ css: "oklch(92.9% 0.013 255.508)" });
export const slate300 = /* @__PURE__ */ Object.freeze({ css: "oklch(86.9% 0.022 252.894)" });
export const slate400 = /* @__PURE__ */ Object.freeze({ css: "oklch(70.4% 0.04 256.788)" });
export const slate500 = /* @__PURE__ */ Object.freeze({ css: "oklch(55.4% 0.046 257.417)" });
export const slate600 = /* @__PURE__ */ Object.freeze({ css: "oklch(44.6% 0.043 257.281)" });
export const slate700 = /* @__PURE__ */ Object.freeze({ css: "oklch(37.2% 0.044 257.287)" });
export const slate800 = /* @__PURE__ */ Object.freeze({ css: "oklch(27.9% 0.041 260.031)" });
export const slate900 = /* @__PURE__ */ Object.freeze({ css: "oklch(20.8% 0.042 265.755)" });
export const slate950 = /* @__PURE__ */ Object.freeze({ css: "oklch(12.9% 0.042 264.695)" });

// Gray
export const gray50 = /* @__PURE__ */ Object.freeze({ css: "oklch(98.5% 0.002 247.839)" });
export const gray100 = /* @__PURE__ */ Object.freeze({ css: "oklch(96.7% 0.003 264.542)" });
export const gray200 = /* @__PURE__ */ Object.freeze({ css: "oklch(92.8% 0.006 264.531)" });
export const gray300 = /* @__PURE__ */ Object.freeze({ css: "oklch(87.2% 0.01 258.338)" });
export const gray400 = /* @__PURE__ */ Object.freeze({ css: "oklch(70.7% 0.022 261.325)" });
export const gray500 = /* @__PURE__ */ Object.freeze({ css: "oklch(55.1% 0.027 264.364)" });
export const gray600 = /* @__PURE__ */ Object.freeze({ css: "oklch(44.6% 0.03 256.802)" });
export const gray700 = /* @__PURE__ */ Object.freeze({ css: "oklch(37.3% 0.034 259.733)" });
export const gray800 = /* @__PURE__ */ Object.freeze({ css: "oklch(27.8% 0.033 256.848)" });
export const gray900 = /* @__PURE__ */ Object.freeze({ css: "oklch(21% 0.034 264.665)" });
export const gray950 = /* @__PURE__ */ Object.freeze({ css: "oklch(13% 0.028 261.692)" });

// Zinc
export const zinc50 = /* @__PURE__ */ Object.freeze({ css: "oklch(98.5% 0 none)" });
export const zinc100 = /* @__PURE__ */ Object.freeze({ css: "oklch(96.7% 0.001 286.375)" });
export const zinc200 = /* @__PURE__ */ Object.freeze({ css: "oklch(92% 0.004 286.32)" });
export const zinc300 = /* @__PURE__ */ Object.freeze({ css: "oklch(87.1% 0.006 286.286)" });
export const zinc400 = /* @__PURE__ */ Object.freeze({ css: "oklch(70.5% 0.015 286.067)" });
export const zinc500 = /* @__PURE__ */ Object.freeze({ css: "oklch(55.2% 0.016 285.938)" });
export const zinc600 = /* @__PURE__ */ Object.freeze({ css: "oklch(44.2% 0.017 285.786)" });
export const zinc700 = /* @__PURE__ */ Object.freeze({ css: "oklch(37% 0.013 285.805)" });
export const zinc800 = /* @__PURE__ */ Object.freeze({ css: "oklch(27.4% 0.006 286.033)" });
export const zinc900 = /* @__PURE__ */ Object.freeze({ css: "oklch(21% 0.006 285.885)" });
export const zinc950 = /* @__PURE__ */ Object.freeze({ css: "oklch(14.1% 0.005 285.823)" });

// Blue
export const blue50 = /* @__PURE__ */ Object.freeze({ css: "oklch(97% 0.014 254.604)" });
export const blue100 = /* @__PURE__ */ Object.freeze({ css: "oklch(93.2% 0.032 255.585)" });
export const blue200 = /* @__PURE__ */ Object.freeze({ css: "oklch(88.2% 0.059 254.128)" });
export const blue300 = /* @__PURE__ */ Object.freeze({ css: "oklch(80.9% 0.105 251.813)" });
export const blue400 = /* @__PURE__ */ Object.freeze({ css: "oklch(70.7% 0.165 254.624)" });
export const blue500 = /* @__PURE__ */ Object.freeze({ css: "oklch(62.3% 0.214 259.815)" });
export const blue600 = /* @__PURE__ */ Object.freeze({ css: "oklch(54.6% 0.245 262.881)" });
export const blue700 = /* @__PURE__ */ Object.freeze({ css: "oklch(48.8% 0.243 264.376)" });
export const blue800 = /* @__PURE__ */ Object.freeze({ css: "oklch(42.4% 0.199 265.638)" });
export const blue900 = /* @__PURE__ */ Object.freeze({ css: "oklch(37.9% 0.146 265.522)" });
export const blue950 = /* @__PURE__ */ Object.freeze({ css: "oklch(28.2% 0.091 267.935)" });

// Emerald
export const emerald50 = /* @__PURE__ */ Object.freeze({ css: "oklch(97.9% 0.021 166.113)" });
export const emerald100 = /* @__PURE__ */ Object.freeze({ css: "oklch(95% 0.052 163.051)" });
export const emerald200 = /* @__PURE__ */ Object.freeze({ css: "oklch(90.5% 0.093 164.15)" });
export const emerald300 = /* @__PURE__ */ Object.freeze({ css: "oklch(84.5% 0.143 164.978)" });
export const emerald400 = /* @__PURE__ */ Object.freeze({ css: "oklch(76.5% 0.177 163.223)" });
export const emerald500 = /* @__PURE__ */ Object.freeze({ css: "oklch(69.6% 0.17 162.48)" });
export const emerald600 = /* @__PURE__ */ Object.freeze({ css: "oklch(59.6% 0.145 163.225)" });
export const emerald700 = /* @__PURE__ */ Object.freeze({ css: "oklch(50.8% 0.118 165.612)" });
export const emerald800 = /* @__PURE__ */ Object.freeze({ css: "oklch(43.2% 0.095 166.913)" });
export const emerald900 = /* @__PURE__ */ Object.freeze({ css: "oklch(37.8% 0.077 168.94)" });
export const emerald950 = /* @__PURE__ */ Object.freeze({ css: "oklch(26.2% 0.051 172.552)" });

// Amber
export const amber50 = /* @__PURE__ */ Object.freeze({ css: "oklch(98.7% 0.022 95.277)" });
export const amber100 = /* @__PURE__ */ Object.freeze({ css: "oklch(96.2% 0.059 95.617)" });
export const amber200 = /* @__PURE__ */ Object.freeze({ css: "oklch(92.4% 0.12 95.746)" });
export const amber300 = /* @__PURE__ */ Object.freeze({ css: "oklch(87.9% 0.169 91.605)" });
export const amber400 = /* @__PURE__ */ Object.freeze({ css: "oklch(82.8% 0.189 84.429)" });
export const amber500 = /* @__PURE__ */ Object.freeze({ css: "oklch(76.9% 0.188 70.08)" });
export const amber600 = /* @__PURE__ */ Object.freeze({ css: "oklch(66.6% 0.179 58.318)" });
export const amber700 = /* @__PURE__ */ Object.freeze({ css: "oklch(55.5% 0.163 48.998)" });
export const amber800 = /* @__PURE__ */ Object.freeze({ css: "oklch(47.3% 0.137 46.201)" });
export const amber900 = /* @__PURE__ */ Object.freeze({ css: "oklch(41.4% 0.112 45.904)" });
export const amber950 = /* @__PURE__ */ Object.freeze({ css: "oklch(27.9% 0.077 45.635)" });

// Red
export const red50 = /* @__PURE__ */ Object.freeze({ css: "oklch(97.1% 0.013 17.38)" });
export const red100 = /* @__PURE__ */ Object.freeze({ css: "oklch(93.6% 0.032 17.717)" });
export const red200 = /* @__PURE__ */ Object.freeze({ css: "oklch(88.5% 0.062 18.334)" });
export const red300 = /* @__PURE__ */ Object.freeze({ css: "oklch(80.8% 0.114 19.571)" });
export const red400 = /* @__PURE__ */ Object.freeze({ css: "oklch(70.4% 0.191 22.216)" });
export const red500 = /* @__PURE__ */ Object.freeze({ css: "oklch(63.7% 0.237 25.331)" });
export const red600 = /* @__PURE__ */ Object.freeze({ css: "oklch(57.7% 0.245 27.325)" });
export const red700 = /* @__PURE__ */ Object.freeze({ css: "oklch(50.5% 0.213 27.518)" });
export const red800 = /* @__PURE__ */ Object.freeze({ css: "oklch(44.4% 0.177 26.899)" });
export const red900 = /* @__PURE__ */ Object.freeze({ css: "oklch(39.6% 0.141 25.723)" });
export const red950 = /* @__PURE__ */ Object.freeze({ css: "oklch(25.8% 0.092 26.042)" });
