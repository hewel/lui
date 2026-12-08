// Canonical CSS value formatters shared across the compiler, uncompiled
// fallback, and compiled browser runtime.

export function assertFiniteInt(n: number, name: string): void {
  if (typeof n !== "number" || !Number.isInteger(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite integer, got ${String(n)}`);
  }
}

export function assertFiniteNum(n: number, name: string): void {
  if (typeof n !== "number" || !Number.isFinite(n)) {
    throw new RangeError(`[lusx] ${name} requires a finite number, got ${String(n)}`);
  }
}

export function normalizeVarName(name: string): string {
  return name.startsWith("--") ? name : `--${name}`;
}

export function fmtFloat(n: number): string {
  assertFiniteNum(n, "float");
  const v = n === 0 ? 0 : n;
  return String(v).replace("e+", "e");
}

export function fmtSpace(n: number): string {
  assertFiniteInt(n, "spacing");
  if (n === 0) return "0";
  const sign = n < 0 ? "-" : "";
  const abs = n < 0 ? -n : n;
  const whole = Math.trunc(abs / 4);
  const rem = abs % 4;
  const suffix = rem === 0 ? "rem" : rem === 1 ? ".25rem" : rem === 2 ? ".5rem" : ".75rem";
  return `${sign}${whole}${suffix}`;
}

export function fmtPx(n: number): string {
  assertFiniteInt(n, "px");
  return n === 0 ? "0" : `${n}px`;
}

export function fmtRem(n: number): string {
  assertFiniteNum(n, "rem");
  return n === 0 ? "0" : `${fmtFloat(n)}rem`;
}

export function fmtPct(n: number): string {
  assertFiniteNum(n, "percentage");
  return `${fmtFloat(n)}%`;
}

export function fmtFrac(num: number, den: number): string {
  assertFiniteInt(num, "fraction numerator");
  assertFiniteInt(den, "fraction denominator");
  if (den <= 0) return "0%";
  return `${fmtFloat((num * 100) / den)}%`;
}

export function fmtOklch(l: number, ch: number, h: number): string {
  assertFiniteNum(l, "oklch lightness");
  assertFiniteNum(ch, "oklch chroma");
  assertFiniteNum(h, "oklch hue");
  return `oklch(${fmtFloat(l)} ${fmtFloat(ch)} ${fmtFloat(h)})`;
}

export function fmtRaw(s: unknown): string {
  return typeof s === "string" ? s : String(s);
}

export function fmtInt(n: number): string {
  assertFiniteInt(n, "integer");
  return String(n);
}

export function fmtMs(n: number): string {
  assertFiniteInt(n, "ms");
  return `${n}ms`;
}

export function fmtColor(color: { readonly css?: string } | string): string {
  if (typeof color === "string") return color;
  if (typeof color === "object" && color !== null && typeof color.css === "string") {
    return color.css;
  }
  return Object.prototype.toString.call(color);
}

export function fmtColorAlpha(color: { readonly css?: string } | string, pct: number): string {
  assertFiniteInt(pct, "alpha");
  const css = fmtColor(color);
  const clamped = pct < 0 ? 0 : pct > 100 ? 100 : pct;
  return `color-mix(in oklab, ${css} ${clamped}%, transparent)`;
}

export function fmtOpacity(n: number): string {
  assertFiniteInt(n, "opacity");
  const c = n < 0 ? 0 : n > 100 ? 100 : n;
  if (c === 0) return "0";
  if (c === 100) return "1";
  if (c < 10) return `0.0${c}`;
  return c % 10 === 0 ? `0.${c / 10}` : `0.${c}`;
}

export function fmtGrid(n: number): string {
  assertFiniteInt(n, "grid");
  return `repeat(${n}, minmax(0, 1fr))`;
}

export function fmtSpan(n: number): string {
  assertFiniteInt(n, "span");
  return `span ${n} / span ${n}`;
}

export function fmtContent(text: string): string {
  return `"${text}"`;
}
