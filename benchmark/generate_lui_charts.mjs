#!/usr/bin/env node
import fs from "node:fs";
import fsp from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const BENCH_DIR = import.meta.dirname;
const REPO_ROOT = path.resolve(BENCH_DIR, "..");
const DEFAULT_CHARTS_DIR = path.join(REPO_ROOT, "benchmark/results/charts");
const DEFAULT_HTML_OUT = path.join(REPO_ROOT, "benchmark/results/lui_vs_effect_react.html");

function resolveLatestInput(outName, fallbackName) {
  const outPath = path.join(REPO_ROOT, "benchmark/out", outName);
  if (fs.existsSync(outPath)) return outPath;
  return path.join(REPO_ROOT, "benchmark/results", fallbackName);
}

// Precision Swiss Technical Print palette (colorblind-safe triad: Terracotta / Cobalt / Slate)
const PALETTE = {
  bg: "#FAF9F5",
  panel: "#FFFFFF",
  panelSubtle: "#F4F2EC",
  border: "#E3DFD6",
  grid: "#ECE9E2",
  ink: "#15171A",
  inkSecondary: "#4B525E",
  inkMuted: "#6F7785",
  // Frameworks
  lui: "#D44827",
  luiVite: "#E87856",
  luiSoft: "#F3C3B6",
  effect: "#2457D6",
  effectBase: "#9CB8F5",
  effectSoft: "#C8DAFB",
  react: "#64748B",
  reactSoft: "#CBD5E1",
  // Semantic pills
  winBg: "#E7F5EF",
  winInk: "#0A5D46",
  warnBg: "#FDEEE9",
  warnInk: "#9E2E14",
  neutralBg: "#EEF0F4",
  neutralInk: "#3F4958",
};

const FONT_SANS = "'IBM Plex Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
const FONT_MONO = "'IBM Plex Mono', ui-monospace, SFMono-Regular, Menlo, monospace";

function esc(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function fmtMs(ms, digits = 1) {
  if (ms >= 100) return `${ms.toFixed(1)} ms`;
  return `${ms.toFixed(digits)} ms`;
}

function fmtKib(bytes, digits = 1) {
  return `${(bytes / 1024).toFixed(digits)} KiB`;
}

function fmtDeltaPct(val, base) {
  const pct = ((val - base) / base) * 100;
  return `${pct >= 0 ? "+" : ""}${pct.toFixed(1)}%`;
}

function fmtSpeedup(other, ours) {
  if (!ours || ours <= 0) return "-";
  const r = other / ours;
  return r >= 10 ? `${r.toFixed(0)}x` : `${r.toFixed(1)}x`;
}

function shortHash(hash) {
  return typeof hash === "string" ? hash.slice(0, 7) : "unknown";
}

function svgShell({ width, height, title, subtitle, footer, body, defs = "" }) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" role="img" aria-label="${esc(title)}">
  <defs>
    <style>
      .sans { font-family: ${FONT_SANS}; }
      .mono { font-family: ${FONT_MONO}; font-variant-numeric: tabular-nums; }
      .title { font-family: ${FONT_SANS}; font-size: 22px; font-weight: 700; fill: ${PALETTE.ink}; letter-spacing: -0.02em; }
      .subtitle { font-family: ${FONT_SANS}; font-size: 13px; font-weight: 400; fill: ${PALETTE.inkSecondary}; }
      .panel-title { font-family: ${FONT_SANS}; font-size: 15px; font-weight: 600; fill: ${PALETTE.ink}; letter-spacing: -0.01em; }
      .panel-sub { font-family: ${FONT_SANS}; font-size: 11.5px; font-weight: 400; fill: ${PALETTE.inkMuted}; }
      .axis-label { font-family: ${FONT_MONO}; font-size: 10.5px; fill: ${PALETTE.inkMuted}; }
      .row-label { font-family: ${FONT_SANS}; font-size: 12px; font-weight: 500; fill: ${PALETTE.ink}; }
      .row-sub { font-family: ${FONT_SANS}; font-size: 10.5px; fill: ${PALETTE.inkMuted}; }
      .val { font-family: ${FONT_MONO}; font-size: 10.5px; font-weight: 600; fill: ${PALETTE.ink}; }
      .val-muted { font-family: ${FONT_MONO}; font-size: 10px; font-weight: 500; fill: ${PALETTE.inkSecondary}; }
      .legend { font-family: ${FONT_SANS}; font-size: 11.5px; font-weight: 500; fill: ${PALETTE.inkSecondary}; }
      .footer { font-family: ${FONT_MONO}; font-size: 10px; fill: ${PALETTE.inkMuted}; }
    </style>
    <pattern id="hatch-effect-base" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <rect width="6" height="6" fill="${PALETTE.effectBase}"/>
      <line x1="0" y1="0" x2="0" y2="6" stroke="#FFFFFF" stroke-width="2" stroke-opacity="0.4"/>
    </pattern>
    ${defs}
  </defs>

  <rect width="${width}" height="${height}" rx="12" fill="${PALETTE.bg}"/>
  <rect x="0.5" y="0.5" width="${width - 1}" height="${height - 1}" rx="11.5" fill="none" stroke="${PALETTE.border}"/>

  <!-- Header -->
  <text x="36" y="46" class="title">${esc(title)}</text>
  <text x="36" y="68" class="subtitle">${esc(subtitle)}</text>
  <line x1="36" y1="84" x2="${width - 36}" y2="84" stroke="${PALETTE.border}" stroke-width="1"/>

  ${body}

  <!-- Footer -->
  <line x1="36" y1="${height - 38}" x2="${width - 36}" y2="${height - 38}" stroke="${PALETTE.border}" stroke-width="1"/>
  <text x="36" y="${height - 17}" class="footer">${esc(footer)}</text>
</svg>
`;
}

function pillBadge(x, y, text, tone = "win", anchor = "left") {
  const styles = {
    win: { bg: PALETTE.winBg, ink: PALETTE.winInk },
    warn: { bg: PALETTE.warnBg, ink: PALETTE.warnInk },
    neutral: { bg: PALETTE.neutralBg, ink: PALETTE.neutralInk },
  }[tone];
  const w = Math.max(46, Math.round(text.length * 6.3 + 14));
  const h = 19;
  const rx = anchor === "right" ? x - w : x;
  return `<g transform="translate(${rx}, ${y})">
    <rect width="${w}" height="${h}" rx="9.5" fill="${styles.bg}"/>
    <text x="${w / 2}" y="13" text-anchor="middle" font-family="${FONT_MONO}" font-size="10" font-weight="600" fill="${styles.ink}">${esc(text)}</text>
  </g>`;
}

function legendRow(x, y, items) {
  let curX = x;
  const parts = [];
  for (const item of items) {
    parts.push(`<rect x="${curX}" y="${y - 9}" width="11" height="11" rx="2.5" fill="${item.color}"/>`);
    parts.push(`<text x="${curX + 16}" y="${y}" class="legend">${esc(item.label)}</text>`);
    curX += 16 + item.label.length * 6.4 + 18;
  }
  return parts.join("\n  ");
}

function panelBox(x, y, w, h, title, subtitle) {
  return `<g>
    <rect x="${x}" y="${y}" width="${w}" height="${h}" rx="10" fill="${PALETTE.panel}" stroke="${PALETTE.border}" stroke-width="1"/>
    <text x="${x + 22}" y="${y + 28}" class="panel-title">${esc(title)}</text>
    ${subtitle ? `<text x="${x + 22}" y="${y + 46}" class="panel-sub">${esc(subtitle)}</text>` : ""}
  </g>`;
}

function frameworkOf(variant) {
  if (variant.startsWith("lui-")) return "lui";
  if (variant.startsWith("react-")) return "react";
  return "effect";
}

function frameworkColor(fw) {
  if (fw === "lui") return PALETTE.lui;
  if (fw === "effect") return PALETTE.effect;
  return PALETTE.react;
}

function prettyVariant(v) {
  if (v.startsWith("lui-")) return v;
  if (v.startsWith("react-")) return v;
  return `effect-${v}`;
}

function commonFooter(rows, bundle) {
  const luiCommit = shortHash(rows.meta.git?.lui);
  const effectCommit = shortHash(rows.meta.git?.effectUi);
  const dateStr = (rows.meta.timestamp ?? "").slice(0, 10);
  return `Snapshot ${dateStr} · lui@${luiCommit} · @effect/ui@${effectCommit} · effect@${bundle.environment.effect} · React ${rows.meta.react} · ${rows.meta.gleam} · Chromium ${rows.meta.chromium} · Node ${rows.meta.node}`;
}

// ---------------------------------------------------------------------------
// Chart 00: Executive 4-Quadrant Overview
// ---------------------------------------------------------------------------
function renderOverviewSvg({ rows, headless, bundle }) {
  const W = 1240;
  const H = 768;
  const parts = [];

  const gap = 20;
  const colW = (W - 72 - gap) / 2;
  const q1X = 36;
  const q2X = q1X + colW + gap;
  const row1Y = 102;
  const row1H = 300;
  const row2Y = row1Y + row1H + gap;
  const row2H = 294;

  // --- Quadrant 1: Rows Geomean across 4 architecture tiers ---
  parts.push(
    panelBox(
      q1X,
      row1Y,
      colW,
      row1H,
      "Rows Benchmark Geomean (9 DOM Ops)",
      "Median geometric mean across create, update, select, swap, remove, clear (ms, lower is better)",
    ),
  );
  parts.push(
    legendRow(q1X + 22, row1Y + 70, [
      { label: "lui (Gleam)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
      { label: "React 19.3.1", color: PALETTE.react },
    ]),
  );

  const tv = rows.timing.variants;
  const q1Groups = [
    {
      label: "Lazy / Memo",
      bars: [
        { fw: "lui", val: tv["lui-lazy"].geomeanMs },
        { fw: "effect", val: tv["lazy"].geomeanMs },
        { fw: "react", val: tv["react-memo"].geomeanMs },
      ],
      badge: `${fmtSpeedup(tv["react-memo"].geomeanMs, tv["lui-lazy"].geomeanMs)} vs React`,
      tone: "win",
    },
    {
      label: "Component",
      bars: [
        { fw: "lui", val: tv["lui-component"].geomeanMs },
        { fw: "effect", val: tv["component"].geomeanMs },
        { fw: "react", val: tv["react-component"].geomeanMs },
      ],
      badge: `${fmtSpeedup(tv["react-component"].geomeanMs, tv["lui-component"].geomeanMs)} vs React`,
      tone: "win",
    },
    {
      label: "Plain",
      bars: [
        { fw: "lui", val: tv["lui-plain"].geomeanMs },
        { fw: "effect", val: tv["plain"].geomeanMs },
        { fw: "react", val: tv["react-plain"].geomeanMs },
      ],
      badge: `${fmtSpeedup(tv["react-plain"].geomeanMs, tv["lui-plain"].geomeanMs)} vs React`,
      tone: "win",
    },
    {
      label: "Titled",
      bars: [
        { fw: "lui", val: tv["lui-titled"].geomeanMs },
        { fw: "effect", val: tv["titled"].geomeanMs },
      ],
      badge: fmtDeltaPct(tv["lui-titled"].geomeanMs, tv["titled"].geomeanMs),
      tone: "warn",
    },
  ];

  const q1PlotX = q1X + 108;
  const q1PlotY = row1Y + 88;
  const q1PlotW = colW - 236;
  const q1Max = 10;
  for (let i = 0; i <= 5; i++) {
    const v = i * 2;
    const gx = q1PlotX + (v / q1Max) * q1PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q1PlotY - 4}" x2="${gx}" y2="${q1PlotY + 178}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${q1PlotY + 194}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  q1Groups.forEach((g, gi) => {
    const gy = q1PlotY + gi * 46;
    const blockH = g.bars.length * 11 + (g.bars.length - 1) * 2;
    parts.push(
      `<text x="${q1PlotX - 10}" y="${gy + blockH / 2 + 4}" text-anchor="end" class="row-label">${esc(g.label)}</text>`,
    );
    g.bars.forEach((b, bi) => {
      const by = gy + bi * 13;
      const bw = Math.max(2, (b.val / q1Max) * q1PlotW);
      parts.push(`<rect x="${q1PlotX}" y="${by}" width="${bw}" height="10.5" rx="2.5" fill="${frameworkColor(b.fw)}"/>`);
      parts.push(
        `<text x="${q1PlotX + bw + 6}" y="${by + 9}" class="${b.fw === "lui" ? "val" : "val-muted"}">${b.val.toFixed(2)}</text>`,
      );
    });
    parts.push(pillBadge(q1X + colW - 22, gy + (blockH - 19) / 2, g.badge, g.tone, "right"));
  });

  // --- Quadrant 2: 10k-Row JS Heap Memory (MiB) ---
  parts.push(
    panelBox(
      q2X,
      row1Y,
      colW,
      row1H,
      "Memory Footprint at 10,000 Rows (JS Heap)",
      "Post-GC Chromium heap after mounting 10k rows across all 4 tiers (MiB, lower is better)",
    ),
  );
  parts.push(
    legendRow(q2X + 22, row1Y + 70, [
      { label: "lui (Gleam)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
      { label: "React 19.3.1", color: PALETTE.react },
    ]),
  );

  const m10 = rows.memory.variants;
  const q2Groups = [
    {
      label: "Plain",
      bars: [
        { fw: "lui", val: m10["lui-plain"]["10k"].median },
        { fw: "effect", val: m10["plain"]["10k"].median },
        { fw: "react", val: m10["react-plain"]["10k"].median },
      ],
      badge: `${fmtDeltaPct(m10["lui-plain"]["10k"].median, m10["react-plain"]["10k"].median)} vs React`,
    },
    {
      label: "Lazy / Memo",
      bars: [
        { fw: "lui", val: m10["lui-lazy"]["10k"].median },
        { fw: "effect", val: m10["lazy"]["10k"].median },
        { fw: "react", val: m10["react-memo"]["10k"].median },
      ],
      badge: `${fmtDeltaPct(m10["lui-lazy"]["10k"].median, m10["react-memo"]["10k"].median)} vs React`,
    },
    {
      label: "Component",
      bars: [
        { fw: "lui", val: m10["lui-component"]["10k"].median },
        { fw: "effect", val: m10["component"]["10k"].median },
        { fw: "react", val: m10["react-component"]["10k"].median },
      ],
      badge: `${fmtDeltaPct(m10["lui-component"]["10k"].median, m10["component"]["10k"].median)} vs Effect`,
    },
    {
      label: "Titled",
      bars: [
        { fw: "lui", val: m10["lui-titled"]["10k"].median },
        { fw: "effect", val: m10["titled"]["10k"].median },
      ],
      badge: `${fmtDeltaPct(m10["lui-titled"]["10k"].median, m10["titled"]["10k"].median)} vs Effect`,
    },
  ];

  const q2PlotX = q2X + 108;
  const q2PlotY = row1Y + 88;
  const q2PlotW = colW - 246;
  const q2Max = 25;
  for (let i = 0; i <= 5; i++) {
    const v = i * 5;
    const gx = q2PlotX + (v / q2Max) * q2PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q2PlotY - 4}" x2="${gx}" y2="${q2PlotY + 178}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${q2PlotY + 194}" text-anchor="middle" class="axis-label">${v} MiB</text>`);
  }

  q2Groups.forEach((g, gi) => {
    const gy = q2PlotY + gi * 46;
    const blockH = g.bars.length * 11 + (g.bars.length - 1) * 2;
    parts.push(
      `<text x="${q2PlotX - 10}" y="${gy + blockH / 2 + 4}" text-anchor="end" class="row-label">${esc(g.label)}</text>`,
    );
    g.bars.forEach((b, bi) => {
      const by = gy + bi * 13;
      const bw = Math.max(2, (b.val / q2Max) * q2PlotW);
      parts.push(`<rect x="${q2PlotX}" y="${by}" width="${bw}" height="10.5" rx="2.5" fill="${frameworkColor(b.fw)}"/>`);
      parts.push(
        `<text x="${q2PlotX + bw + 6}" y="${by + 9}" class="${b.fw === "lui" ? "val" : "val-muted"}">${b.val.toFixed(1)}</text>`,
      );
    });
    parts.push(pillBadge(q2X + colW - 22, gy + (blockH - 19) / 2, g.badge, "win", "right"));
  });

  // --- Quadrant 3: Headless Owner-Headless Pattern (1,000 rows, lui vs @effect/ui) ---
  parts.push(
    panelBox(
      q1X,
      row2Y,
      colW,
      row2H,
      "Headless Components — owner-headless (1,000 Rows)",
      "0/0 reactivity hops verified · lui outperforms @effect/ui on every single metric (ms, lower is better)",
    ),
  );
  parts.push(
    legendRow(q1X + 22, row2Y + 70, [
      { label: "lui (owner-headless)", color: PALETTE.lui },
      { label: "@effect/ui (owner-headless)", color: PALETTE.effect },
    ]),
  );

  const hLui = headless.summary["lui-owner-headless"].metrics;
  const hEff = headless.summary["owner-headless"].metrics;
  const q3Metrics = [
    { key: "toggle", label: "toggle" },
    { key: "touch", label: "touch" },
    { key: "open", label: "open" },
    { key: "reverse", label: "reverse" },
    { key: "mount", label: "mount" },
    { key: "hydrate", label: "hydrate" },
  ];

  const q3PlotX = q1X + 92;
  const q3PlotY = row2Y + 86;
  const q3PlotW = colW - 216;
  const q3Max = 14;
  for (let i = 0; i <= 7; i++) {
    const v = i * 2;
    const gx = q3PlotX + (v / q3Max) * q3PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q3PlotY - 4}" x2="${gx}" y2="${q3PlotY + 178}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${q3PlotY + 194}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  q3Metrics.forEach((m, mi) => {
    const ry = q3PlotY + mi * 30;
    const lv = hLui[m.key].median;
    const ev = hEff[m.key].median;
    parts.push(`<text x="${q3PlotX - 10}" y="${ry + 16}" text-anchor="end" class="row-label">${esc(m.label)}</text>`);
    const lw = Math.max(2, (lv / q3Max) * q3PlotW);
    const ew = Math.max(2, (ev / q3Max) * q3PlotW);
    parts.push(`<rect x="${q3PlotX}" y="${ry + 1}" width="${lw}" height="10" rx="2" fill="${PALETTE.lui}"/>`);
    parts.push(`<text x="${q3PlotX + lw + 6}" y="${ry + 9.5}" class="val">${lv.toFixed(1)} ms</text>`);
    parts.push(`<rect x="${q3PlotX}" y="${ry + 13}" width="${ew}" height="10" rx="2" fill="${PALETTE.effect}"/>`);
    parts.push(`<text x="${q3PlotX + ew + 6}" y="${ry + 21.5}" class="val-muted">${ev.toFixed(1)} ms</text>`);
    parts.push(pillBadge(q1X + colW - 22, ry + 3, `${fmtSpeedup(ev, lv)} faster`, "win", "right"));
  });

  // --- Quadrant 4: Production Bundle Size (Gzip, KiB) ---
  parts.push(
    panelBox(
      q2X,
      row2Y,
      colW,
      row2H,
      "Production Bundle Size (Gzip, Minified)",
      "App bundles (Rolldown/Vite ES) & 3-way rows benchmark app (esbuild IIFE, KiB, lower is better)",
    ),
  );
  parts.push(
    legendRow(q2X + 22, row2Y + 70, [
      { label: "lui (Rolldown / esbuild)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
      { label: "React 19.3.1", color: PALETTE.react },
    ]),
  );

  const q4Apps = [
    {
      label: "counter",
      bars: [
        { fw: "lui", val: bundle.apps.find((a) => a.name === "counter").luiRolldown.gzip / 1024 },
        { fw: "effect", val: bundle.apps.find((a) => a.name === "counter").effectUi.gzip / 1024 },
      ],
      badge: `-${bundle.apps.find((a) => a.name === "counter").rolldownVsEffectUi.gzipSavedPct.toFixed(1)}%`,
    },
    {
      label: "features",
      bars: [
        { fw: "lui", val: bundle.apps.find((a) => a.name === "features").luiRolldown.gzip / 1024 },
        { fw: "effect", val: bundle.apps.find((a) => a.name === "features").effectUi.gzip / 1024 },
      ],
      badge: `-${bundle.apps.find((a) => a.name === "features").rolldownVsEffectUi.gzipSavedPct.toFixed(1)}%`,
    },
    {
      label: "routing",
      bars: [
        { fw: "lui", val: bundle.apps.find((a) => a.name === "routing").luiRolldown.gzip / 1024 },
        { fw: "effect", val: bundle.apps.find((a) => a.name === "routing").effectUi.gzip / 1024 },
      ],
      badge: `-${bundle.apps.find((a) => a.name === "routing").rolldownVsEffectUi.gzipSavedPct.toFixed(1)}%`,
    },
    {
      label: "rows app",
      bars: [
        { fw: "lui", val: rows.meta.bundles.lui.gzipBytes / 1024 },
        { fw: "react", val: rows.meta.bundles.react.gzipBytes / 1024 },
        { fw: "effect", val: rows.meta.bundles.effect.gzipBytes / 1024 },
      ],
      badge: `${fmtDeltaPct(rows.meta.bundles.lui.gzipBytes, rows.meta.bundles.effect.gzipBytes)} vs Effect`,
    },
  ];

  const q4PlotX = q2X + 92;
  const q4PlotY = row2Y + 86;
  const q4PlotW = colW - 244;
  const q4Max = 200;
  for (let i = 0; i <= 4; i++) {
    const v = i * 50;
    const gx = q4PlotX + (v / q4Max) * q4PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q4PlotY - 4}" x2="${gx}" y2="${q4PlotY + 178}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${q4PlotY + 194}" text-anchor="middle" class="axis-label">${v} KiB</text>`);
  }

  let curY = q4PlotY;
  q4Apps.forEach((app) => {
    const blockH = app.bars.length * 12 + (app.bars.length - 1) * 2;
    parts.push(
      `<text x="${q4PlotX - 10}" y="${curY + blockH / 2 + 4}" text-anchor="end" class="row-label">${esc(app.label)}</text>`,
    );
    app.bars.forEach((b, bi) => {
      const by = curY + bi * 13.5;
      const bw = Math.max(2, (b.val / q4Max) * q4PlotW);
      parts.push(`<rect x="${q4PlotX}" y="${by}" width="${bw}" height="10.5" rx="2.5" fill="${frameworkColor(b.fw)}"/>`);
      parts.push(
        `<text x="${q4PlotX + bw + 6}" y="${by + 9}" class="${b.fw === "lui" ? "val" : "val-muted"}">${b.val.toFixed(1)} KiB</text>`,
      );
    });
    parts.push(
      pillBadge(
        q2X + colW - 22,
        app.bars.length === 3 ? curY - 1 : curY + (blockH - 19) / 2,
        app.badge,
        "win",
        "right",
      ),
    );
    curY += blockH + 16;
  });

  return svgShell({
    width: W,
    height: H,
    title: "lui vs @effect/ui vs React 19.3.1 — Benchmark Overview",
    subtitle:
      "Gleam fine-grained reactive UI runtime vs Effect UI v4 & React 19.3.1 across DOM rows, memory, headless architecture, and production bundles",
    footer: commonFooter(rows, bundle),
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 01: Rows Benchmark — All 11 Variants Geomean + 9-Operation Breakdown
// ---------------------------------------------------------------------------
function renderRowsTimingSvg({ rows, bundle }) {
  const W = 1240;
  const H = 848;
  const parts = [];

  const leftX = 36;
  const topY = 102;
  const fullW = W - 72;

  // --- Top Panel: All 11 Variants Ranked by Geomean ---
  const topH = 310;
  parts.push(
    panelBox(
      leftX,
      topY,
      fullW,
      topH,
      "Overall Geometric Mean — All 11 Variants (9 DOM Operations, 5 Rounds)",
      "Ranked fastest to slowest · lui-lazy leads every variant overall (2.01x faster than react-memo, 1.36x faster than effect-lazy)",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 70, [
      { label: "lui (Gleam)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
      { label: "React 19.3.1", color: PALETTE.react },
    ]),
  );

  const tv = rows.timing.variants;
  const ranked = Object.entries(tv)
    .map(([key, d]) => ({
      key,
      label: prettyVariant(key),
      fw: frameworkOf(key),
      geo: d.geomeanMs,
    }))
    .sort((a, b) => a.geo - b.geo);

  const topPlotX = leftX + 160;
  const topPlotY = topY + 84;
  const topPlotW = fullW - 350;
  const geoMax = 9;
  for (let i = 0; i <= 9; i++) {
    const gx = topPlotX + (i / geoMax) * topPlotW;
    parts.push(
      `<line x1="${gx}" y1="${topPlotY - 4}" x2="${gx}" y2="${topPlotY + ranked.length * 18.5 + 2}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${topPlotY + ranked.length * 18.5 + 16}" text-anchor="middle" class="axis-label">${i} ms</text>`);
  }

  const bestGeo = ranked[0].geo;
  ranked.forEach((item, idx) => {
    const ry = topPlotY + idx * 18.5;
    const bw = Math.max(2, (item.geo / geoMax) * topPlotW);
    parts.push(
      `<text x="${topPlotX - 10}" y="${ry + 11}" text-anchor="end" class="row-label" font-size="11.5">${esc(item.label)}</text>`,
    );
    parts.push(`<rect x="${topPlotX}" y="${ry + 1}" width="${bw}" height="12.5" rx="2.5" fill="${frameworkColor(item.fw)}"/>`);
    parts.push(
      `<text x="${topPlotX + bw + 7}" y="${ry + 11}" class="${item.fw === "lui" ? "val" : "val-muted"}">${item.geo.toFixed(2)} ms</text>`,
    );
    const ratio = item.geo / bestGeo;
    const relText = idx === 0 ? "1.00x (#1 fastest)" : `${ratio.toFixed(2)}x`;
    parts.push(
      pillBadge(
        leftX + fullW - 22,
        ry - 2,
        relText,
        idx === 0 ? "win" : item.fw === "lui" ? "neutral" : "neutral",
        "right",
      ),
    );
  });

  // --- Bottom Row: Left = Bulk Mount / Replace Ops, Right = Fine-Grained Updates ---
  const botY = topY + topH + 20;
  const botH = 364;
  const gap = 20;
  const botColW = (fullW - gap) / 2;
  const bLeftX = leftX;
  const bRightX = leftX + botColW + gap;

  const flagship = [
    { key: "lui-lazy", label: "lui-lazy", color: PALETTE.lui },
    { key: "lui-component", label: "lui-component", color: PALETTE.luiVite },
    { key: "component", label: "effect-component", color: PALETTE.effect },
    { key: "react-memo", label: "react-memo", color: PALETTE.react },
    { key: "react-component", label: "react-component", color: PALETTE.reactSoft },
  ];

  // Bottom Left: Bulk DOM Operations (create10k on own top track + 1k ops below)
  parts.push(
    panelBox(
      bLeftX,
      botY,
      botColW,
      botH,
      "Bulk DOM Operations (Median + Min–Max Whiskers)",
      "Separate scales: create10k (0–180 ms) above; replace1k / create1k / append1k (0–18 ms) below",
    ),
  );
  parts.push(
    legendRow(bLeftX + 22, botY + 68, [
      { label: "lui-lazy", color: PALETTE.lui },
      { label: "lui-comp", color: PALETTE.luiVite },
      { label: "effect-comp", color: PALETTE.effect },
      { label: "react-memo", color: PALETTE.react },
      { label: "react-comp", color: PALETTE.reactSoft },
    ]),
  );

  // Sub-panel A: create10k (0..180 ms)
  const blPlotX = bLeftX + 94;
  const blPlotW = botColW - 186;
  const c10Y = botY + 84;
  const c10Max = 180;
  for (let i = 0; i <= 3; i++) {
    const v = i * 60;
    const gx = blPlotX + (v / c10Max) * blPlotW;
    parts.push(`<line x1="${gx}" y1="${c10Y - 2}" x2="${gx}" y2="${c10Y + 56}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${c10Y + 70}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }
  parts.push(`<text x="${blPlotX - 10}" y="${c10Y + 31}" text-anchor="end" class="row-label">create10k</text>`);
  flagship.forEach((f, fi) => {
    const stat = tv[f.key].create10k;
    const by = c10Y + fi * 11;
    const bw = Math.max(2, (stat.median / c10Max) * blPlotW);
    const minX = blPlotX + (stat.min / c10Max) * blPlotW;
    const maxX = blPlotX + (Math.min(stat.max, c10Max) / c10Max) * blPlotW;
    parts.push(`<rect x="${blPlotX}" y="${by}" width="${bw}" height="8.5" rx="2" fill="${f.color}"/>`);
    parts.push(`<line x1="${minX}" y1="${by + 4.25}" x2="${maxX}" y2="${by + 4.25}" stroke="${PALETTE.ink}" stroke-width="1" stroke-opacity="0.55"/>`);
    parts.push(
      `<text x="${Math.max(blPlotX + bw, maxX) + 5}" y="${by + 7.5}" class="${fi === 0 ? "val" : "val-muted"}" font-size="9.5">${stat.median.toFixed(1)}</text>`,
    );
  });
  parts.push(
    pillBadge(
      bLeftX + botColW - 20,
      c10Y - 2,
      `${fmtSpeedup(tv["react-memo"].create10k.median, tv["lui-lazy"].create10k.median)} vs React`,
      "win",
      "right",
    ),
  );

  // Separator line
  const sepY = c10Y + 84;
  parts.push(`<line x1="${bLeftX + 22}" y1="${sepY}" x2="${bLeftX + botColW - 22}" y2="${sepY}" stroke="${PALETTE.border}" stroke-width="1"/>`);

  // Sub-panel B: replace1k, create1k, append1k (0..18 ms)
  const k1Y = sepY + 14;
  const k1Max = 18;
  const bulk1kOps = ["replace1k", "create1k", "append1k"];
  for (let i = 0; i <= 3; i++) {
    const v = i * 6;
    const gx = blPlotX + (v / k1Max) * blPlotW;
    parts.push(`<line x1="${gx}" y1="${k1Y - 2}" x2="${gx}" y2="${k1Y + 168}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${k1Y + 182}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }
  bulk1kOps.forEach((op, oi) => {
    const oy = k1Y + oi * 57;
    parts.push(`<text x="${blPlotX - 10}" y="${oy + 29}" text-anchor="end" class="row-label">${op}</text>`);
    flagship.forEach((f, fi) => {
      const stat = tv[f.key][op];
      const by = oy + fi * 10.2;
      const bw = Math.max(2, (stat.median / k1Max) * blPlotW);
      const minX = blPlotX + (stat.min / k1Max) * blPlotW;
      const maxX = blPlotX + (Math.min(stat.max, k1Max) / k1Max) * blPlotW;
      parts.push(`<rect x="${blPlotX}" y="${by}" width="${bw}" height="8" rx="2" fill="${f.color}"/>`);
      parts.push(`<line x1="${minX}" y1="${by + 4}" x2="${maxX}" y2="${by + 4}" stroke="${PALETTE.ink}" stroke-width="1" stroke-opacity="0.5"/>`);
      parts.push(
        `<text x="${Math.max(blPlotX + bw, maxX) + 5}" y="${by + 7}" class="${fi === 0 ? "val" : "val-muted"}" font-size="9.5">${stat.median.toFixed(1)}</text>`,
      );
    });
  });

  // Bottom Right: Fine-Grained Updates (swap, update10th, select, remove, clear1k)
  parts.push(
    panelBox(
      bRightX,
      botY,
      botColW,
      botH,
      "Fine-Grained Updates & Clear (Median + Min–Max)",
      "0–11 ms scale · lui-lazy swaps 2 rows in 0.3 ms (17x vs react-memo, 32x vs react-component)",
    ),
  );
  parts.push(
    legendRow(bRightX + 22, botY + 68, [
      { label: "lui-lazy", color: PALETTE.lui },
      { label: "lui-comp", color: PALETTE.luiVite },
      { label: "effect-comp", color: PALETTE.effect },
      { label: "react-memo", color: PALETTE.react },
      { label: "react-comp", color: PALETTE.reactSoft },
    ]),
  );

  const brPlotX = bRightX + 94;
  const brPlotY = botY + 84;
  const brPlotW = botColW - 196;
  const fgMax = 11;
  const fgOps = ["swap", "update10th", "select", "remove", "clear1k"];
  for (let i = 0; i <= 5; i++) {
    const v = i * 2;
    const gx = brPlotX + (v / fgMax) * brPlotW;
    parts.push(`<line x1="${gx}" y1="${brPlotY - 2}" x2="${gx}" y2="${brPlotY + 250}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${brPlotY + 264}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  fgOps.forEach((op, oi) => {
    const oy = brPlotY + oi * 51;
    parts.push(`<text x="${brPlotX - 10}" y="${oy + 25}" text-anchor="end" class="row-label">${op}</text>`);
    flagship.forEach((f, fi) => {
      const stat = tv[f.key][op];
      const by = oy + fi * 9.2;
      const bw = Math.max(2, (stat.median / fgMax) * brPlotW);
      const minX = brPlotX + (stat.min / fgMax) * brPlotW;
      const maxX = brPlotX + (Math.min(stat.max, fgMax) / fgMax) * brPlotW;
      parts.push(`<rect x="${brPlotX}" y="${by}" width="${bw}" height="7.5" rx="1.8" fill="${f.color}"/>`);
      parts.push(`<line x1="${minX}" y1="${by + 3.75}" x2="${maxX}" y2="${by + 3.75}" stroke="${PALETTE.ink}" stroke-width="0.9" stroke-opacity="0.5"/>`);
      if (fi === 0 || fi === 2 || fi === 3 || fi === 4) {
        parts.push(
          `<text x="${Math.max(brPlotX + bw, maxX) + 5}" y="${by + 6.5}" class="${fi === 0 ? "val" : "val-muted"}" font-size="9">${stat.median.toFixed(1)}</text>`,
        );
      }
    });
    if (op === "swap") {
      parts.push(
        pillBadge(
          bRightX + botColW - 20,
          oy - 2,
          `${fmtSpeedup(tv["react-memo"].swap.median, tv["lui-lazy"].swap.median)} vs memo`,
          "win",
          "right",
        ),
      );
    } else if (op === "select") {
      parts.push(
        pillBadge(
          bRightX + botColW - 20,
          oy - 2,
          `${fmtSpeedup(tv["react-component"].select.median, tv["lui-lazy"].select.median)} vs React`,
          "win",
          "right",
        ),
      );
    }
  });

  return svgShell({
    width: W,
    height: H,
    title: "Rows Benchmark — Geometric Mean & 9-Operation Breakdown",
    subtitle:
      "Playwright Chromium timing across 11 framework/architecture variants (median of 5 rounds, whiskers show min–max)",
    footer: commonFooter(rows, bundle),
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 02: JS Heap Memory Scaling & SSR Render / Hydration
// ---------------------------------------------------------------------------
function renderMemoryAndSsrSvg({ rows, bundle }) {
  const W = 1240;
  const H = 768;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 610;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 102;
  const totalH = 612;

  // --- Left Top: Lifecycle Heap Trajectory (ready -> 1k -> replace -> cycle -> 10k) ---
  const ltH = 350;
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      ltH,
      "JS Heap Trajectory Across Lifecycle Checkpoints",
      "Post-GC Chromium heap for stateful component variants (MiB, lower is better)",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 70, [
      { label: "lui-component", color: PALETTE.lui },
      { label: "lui-lazy", color: PALETTE.luiVite },
      { label: "effect-component", color: PALETTE.effect },
      { label: "react-component", color: PALETTE.react },
    ]),
  );

  const cps = rows.memory.checkpoints; // ["ready", "1k", "replace", "cycle", "10k"]
  const lpX = leftX + 66;
  const lpY = topY + 90;
  const lpW = leftW - 140;
  const lpH = 212;
  const memMax = 24;

  for (let i = 0; i <= 4; i++) {
    const v = i * 6;
    const gy = lpY + lpH - (v / memMax) * lpH;
    parts.push(`<line x1="${lpX}" y1="${gy}" x2="${lpX + lpW}" y2="${gy}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${lpX - 8}" y="${gy + 3.5}" text-anchor="end" class="axis-label">${v} MiB</text>`);
  }
  cps.forEach((cp, ci) => {
    const cx = lpX + (ci / (cps.length - 1)) * lpW;
    parts.push(`<line x1="${cx}" y1="${lpY}" x2="${cx}" y2="${lpY + lpH}" stroke="${PALETTE.grid}" stroke-width="1" stroke-dasharray="3 3"/>`);
    parts.push(`<text x="${cx}" y="${lpY + lpH + 18}" text-anchor="middle" class="axis-label">${cp}</text>`);
  });

  const lineSeries = [
    { key: "component", label: "effect-comp", color: PALETTE.effect, dash: false, labelDy: -7 },
    { key: "react-component", label: "react-comp", color: PALETTE.react, dash: true, labelDy: 10 },
    { key: "lui-component", label: "lui-comp", color: PALETTE.lui, dash: false, labelDy: -3 },
    { key: "lui-lazy", label: "lui-lazy", color: PALETTE.luiVite, dash: true, labelDy: 12 },
  ];

  for (const s of lineSeries) {
    const pts = cps.map((cp, ci) => {
      const val = rows.memory.variants[s.key][cp].median;
      const x = lpX + (ci / (cps.length - 1)) * lpW;
      const y = lpY + lpH - (val / memMax) * lpH;
      return { x, y, val };
    });
    const d = pts.map((p, i) => `${i === 0 ? "M" : "L"} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join(" ");
    parts.push(
      `<path d="${d}" fill="none" stroke="${s.color}" stroke-width="2.4" ${s.dash ? 'stroke-dasharray="5 3"' : ""} stroke-linejoin="round" stroke-linecap="round"/>`,
    );
    for (const p of pts) {
      parts.push(`<circle cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="3.6" fill="${PALETTE.panel}" stroke="${s.color}" stroke-width="2"/>`);
    }
    const last = pts[pts.length - 1];
    parts.push(
      `<text x="${last.x + 8}" y="${last.y + s.labelDy}" class="${s.key.startsWith("lui") ? "val" : "val-muted"}">${last.val.toFixed(1)} MiB</text>`,
    );
  }

  // --- Left Bottom: Per-Row Component Overhead at 10k Rows (Bytes / Row) ---
  const lbY = topY + ltH + 20;
  const lbH = totalH - ltH - 20;
  parts.push(
    panelBox(
      leftX,
      lbY,
      leftW,
      lbH,
      "Incremental Component Memory per Row at 10k",
      "Delta over plain baseline (bytes / row) · lui matches React while cutting @effect/ui overhead by 38.4%",
    ),
  );

  const perRow = rows.memory.perRowComponentBytesAt10k;
  const prRows = [
    { label: "lui-component", sub: "vs lui-plain", val: perRow.lui, color: PALETTE.lui, badge: `${fmtDeltaPct(perRow.lui, perRow.effect)} vs Effect`, tone: "win" },
    { label: "react-component", sub: "vs react-plain", val: perRow.reactComponent, color: PALETTE.react },
    { label: "react-memo", sub: "vs react-plain", val: perRow.reactMemo, color: PALETTE.reactSoft },
    { label: "effect-component", sub: "vs effect-plain", val: perRow.effect, color: PALETTE.effect },
  ];
  const prPlotX = leftX + 148;
  const prPlotY = lbY + 72;
  const prPlotW = leftW - 270;
  const prMax = 280;
  for (let i = 0; i <= 4; i++) {
    const v = i * 70;
    const gx = prPlotX + (v / prMax) * prPlotW;
    parts.push(`<line x1="${gx}" y1="${prPlotY - 4}" x2="${gx}" y2="${prPlotY + 136}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${prPlotY + 150}" text-anchor="middle" class="axis-label">${v} B</text>`);
  }
  prRows.forEach((r, ri) => {
    const ry = prPlotY + ri * 34;
    const bw = (r.val / prMax) * prPlotW;
    parts.push(`<text x="${prPlotX - 10}" y="${ry + 12}" text-anchor="end" class="row-label">${esc(r.label)}</text>`);
    parts.push(`<text x="${prPlotX - 10}" y="${ry + 24}" text-anchor="end" class="row-sub">${esc(r.sub)}</text>`);
    parts.push(`<rect x="${prPlotX}" y="${ry + 4}" width="${bw}" height="15" rx="3" fill="${r.color}"/>`);
    parts.push(`<text x="${prPlotX + bw + 7}" y="${ry + 15.5}" class="${ri === 0 ? "val" : "val-muted"}">${r.val} B/row</text>`);
    if (r.badge) {
      parts.push(pillBadge(leftX + leftW - 22, ry + 2, r.badge, r.tone, "right"));
    }
  });

  // --- Right Panel: SSR 1,000 Rows (render, warm hydrate, cold firstHydrate) ---
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      totalH,
      "Server-Side Rendering & Client Hydration (1,000 Rows)",
      "lui vs @effect/ui (4 tiers) · lui leads every SSR render & warm stateful hydrate",
    ),
  );
  parts.push(
    legendRow(rightX + 22, topY + 70, [
      { label: "lui (Gleam)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
    ]),
  );

  const ssrSections = [
    {
      title: "1. SSR HTML Render (ms)",
      key: "render",
      max: 8,
      ticks: [0, 2, 4, 6, 8],
      y: topY + 94,
    },
    {
      title: "2. Warm Client Hydrate (ms)",
      key: "hydrate",
      max: 14,
      ticks: [0, 4, 8, 12],
      y: topY + 264,
    },
    {
      title: "3. Cold First Hydrate — Unwarmed JIT (ms)",
      key: "firstHydrate",
      max: 36,
      ticks: [0, 10, 20, 30],
      y: topY + 434,
    },
  ];
  const ssrTiers = ["plain", "lazy", "component", "titled"];
  const srPlotX = rightX + 104;
  const srPlotW = rightW - 220;

  for (const sec of ssrSections) {
    parts.push(
      `<text x="${rightX + 22}" y="${sec.y}" font-family="${FONT_SANS}" font-size="12" font-weight="700" fill="${PALETTE.inkSecondary}">${esc(sec.title)}</text>`,
    );
    const py = sec.y + 12;
    const ph = 114;
    for (const v of sec.ticks) {
      const gx = srPlotX + (v / sec.max) * srPlotW;
      parts.push(`<line x1="${gx}" y1="${py - 2}" x2="${gx}" y2="${py + ph}" stroke="${v === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
      parts.push(`<text x="${gx}" y="${py + ph + 14}" text-anchor="middle" class="axis-label">${v} ms</text>`);
    }
    ssrTiers.forEach((tier, ti) => {
      const ry = py + ti * 28;
      const lv = rows.ssr.variants[`lui-${tier}`][sec.key].median;
      const ev = rows.ssr.variants[tier][sec.key].median;
      const lw = Math.max(2, (lv / sec.max) * srPlotW);
      const ew = Math.max(2, (ev / sec.max) * srPlotW);
      parts.push(`<text x="${srPlotX - 10}" y="${ry + 15}" text-anchor="end" class="row-label">${tier}</text>`);
      parts.push(`<rect x="${srPlotX}" y="${ry + 1}" width="${lw}" height="9.5" rx="2" fill="${PALETTE.lui}"/>`);
      parts.push(`<text x="${srPlotX + lw + 5}" y="${ry + 9}" class="val">${lv.toFixed(1)}</text>`);
      parts.push(`<rect x="${srPlotX}" y="${ry + 12.5}" width="${ew}" height="9.5" rx="2" fill="${PALETTE.effect}"/>`);
      parts.push(`<text x="${srPlotX + ew + 5}" y="${ry + 20.5}" class="val-muted">${ev.toFixed(1)}</text>`);
      const faster = lv < ev;
      const pillTxt = faster
        ? `${fmtSpeedup(ev, lv)} faster`
        : fmtDeltaPct(lv, ev);
      parts.push(pillBadge(rightX + rightW - 22, ry + 2.5, pillTxt, faster ? "win" : "warn", "right"));
    });
  }

  return svgShell({
    width: W,
    height: H,
    title: "Memory Footprint & Server-Side Rendering / Hydration",
    subtitle:
      "Chromium JS heap scaling from ready → 10k rows (including React 19.3.1) and 1,000-row SSR render & hydration (lui vs @effect/ui)",
    footer: commonFooter(rows, bundle),
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 03: Headless Component Architecture (1,000 Rows, 0/0 Hops)
// ---------------------------------------------------------------------------
function renderHeadlessSvg({ rows, headless, bundle }) {
  const W = 1240;
  const H = 788;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 612;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 102;
  const totalH = 632;

  // --- Left Panel: Headless & Owner Update Operations (lui vs @effect/ui) ---
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      totalH,
      "Headless & Owner State Updates (1,000 Rows)",
      "Median of 5 rounds × 21 repeats · lui is 1.8x–3.8x faster on every headless & owner mutation",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 70, [
      { label: "lui (Gleam)", color: PALETTE.lui },
      { label: "@effect/ui", color: PALETTE.effect },
    ]),
  );

  const updateRows = [
    { group: "owner-headless", op: "toggle", label: "owner-headless · toggle" },
    { group: "owner-headless", op: "touch", label: "owner-headless · touch" },
    { group: "owner-headless", op: "open", label: "owner-headless · open" },
    { group: "owner-headless", op: "reverse", label: "owner-headless · reverse" },
    { group: "owner-boundary", op: "toggle", label: "owner-boundary · toggle" },
    { group: "owner-boundary", op: "reverse", label: "owner-boundary · reverse" },
    { group: "headless", op: "toggle", label: "headless · toggle" },
    { group: "headless", op: "reverse", label: "headless · reverse" },
    { group: "owner-readers", op: "open", label: "owner-readers · open" },
    { group: "plain", op: "toggle", label: "plain · toggle" },
    { group: "plain", op: "reverse", label: "plain · reverse" },
  ];

  const lpX = leftX + 188;
  const lpY = topY + 88;
  const lpW = leftW - 314;
  const updMax = 4.5;
  for (let i = 0; i <= 4; i++) {
    const v = i;
    const gx = lpX + (v / updMax) * lpW;
    parts.push(`<line x1="${gx}" y1="${lpY - 4}" x2="${gx}" y2="${lpY + updateRows.length * 44}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${lpY + updateRows.length * 44 + 16}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  updateRows.forEach((item, idx) => {
    const ry = lpY + idx * 44;
    const lv = headless.summary[`lui-${item.group}`].metrics[item.op].median;
    const ev = headless.summary[item.group].metrics[item.op].median;
    const lw = Math.max(2, (lv / updMax) * lpW);
    const ew = Math.max(2, (ev / updMax) * lpW);

    parts.push(`<text x="${lpX - 10}" y="${ry + 18}" text-anchor="end" class="row-label" font-size="11.5">${esc(item.label)}</text>`);
    parts.push(`<rect x="${lpX}" y="${ry + 2}" width="${lw}" height="11.5" rx="2.5" fill="${PALETTE.lui}"/>`);
    parts.push(`<text x="${lpX + lw + 6}" y="${ry + 11.5}" class="val">${lv.toFixed(1)} ms</text>`);
    parts.push(`<rect x="${lpX}" y="${ry + 16}" width="${ew}" height="11.5" rx="2.5" fill="${PALETTE.effect}"/>`);
    parts.push(`<text x="${lpX + ew + 6}" y="${ry + 25.5}" class="val-muted">${ev.toFixed(1)} ms</text>`);

    const faster = lv < ev;
    const pillTxt = faster ? `${fmtSpeedup(ev, lv)} faster` : fmtDeltaPct(lv, ev);
    parts.push(pillBadge(leftX + leftW - 22, ry + 6, pillTxt, faster ? "win" : "neutral", "right"));
  });

  // Note strip at bottom of left panel
  parts.push(
    `<rect x="${leftX + 22}" y="${topY + totalH - 36}" width="${leftW - 44}" height="24" rx="6" fill="${PALETTE.panelSubtle}"/>`,
  );
  parts.push(
    `<text x="${leftX + 32}" y="${topY + totalH - 20.5}" class="row-sub">Wrapped tiers tie at 0.1–0.2 ms toggle &amp; 0.7–0.9 ms reverse · all 16 variants pass 0/0 hops.</text>`,
  );

  // --- Right Top: Hydrate Latency across all 8 architectures ---
  const rtH = 306;
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      rtH,
      "Hydrate Latency Across All 8 Architectures",
      "1,000 rows · lui cuts wrapped & owner hydration by up to 40.6% (ms, lower is better)",
    ),
  );

  const archs = [
    "plain",
    "normal",
    "headless",
    "wrapped",
    "owner-headless",
    "owner-wrapped",
    "owner-boundary",
    "owner-readers",
  ];
  const rPlotX = rightX + 126;
  const rPlotW = rightW - 244;

  const hyY = topY + 66;
  const hyMax = 20;
  for (let i = 0; i <= 4; i++) {
    const v = i * 5;
    const gx = rPlotX + (v / hyMax) * rPlotW;
    parts.push(`<line x1="${gx}" y1="${hyY - 2}" x2="${gx}" y2="${hyY + archs.length * 26.5}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${hyY + archs.length * 26.5 + 15}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  archs.forEach((arch, ai) => {
    const ry = hyY + ai * 26.5;
    const lv = headless.summary[`lui-${arch}`].metrics.hydrate.median;
    const ev = headless.summary[arch].metrics.hydrate.median;
    const lw = Math.max(2, (lv / hyMax) * rPlotW);
    const ew = Math.max(2, (ev / hyMax) * rPlotW);
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 14.5}" text-anchor="end" class="row-label" font-size="11">${esc(arch)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 1}" width="${lw}" height="9" rx="2" fill="${PALETTE.lui}"/>`);
    parts.push(`<text x="${rPlotX + lw + 5}" y="${ry + 8.5}" class="val" font-size="9.5">${lv.toFixed(1)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 11.5}" width="${ew}" height="9" rx="2" fill="${PALETTE.effect}"/>`);
    parts.push(`<text x="${rPlotX + ew + 5}" y="${ry + 19}" class="val-muted" font-size="9.5">${ev.toFixed(1)}</text>`);
    const pct = ((lv - ev) / ev) * 100;
    const tone = pct <= -5 ? "win" : pct >= 5 ? "warn" : "neutral";
    parts.push(pillBadge(rightX + rightW - 22, ry + 1.5, fmtDeltaPct(lv, ev), tone, "right"));
  });

  // --- Right Bottom: Mount Latency across all 8 architectures ---
  const rbY = topY + rtH + 20;
  const rbH = totalH - rtH - 20;
  parts.push(
    panelBox(
      rightX,
      rbY,
      rightW,
      rbH,
      "Initial Mount Latency Across All 8 Architectures",
      "1,000 rows · lui leads owner-boundary (-30%), owner-readers (-23%), owner-headless (-20%)",
    ),
  );

  const mtY = rbY + 66;
  const mtMax = 15;
  for (let i = 0; i <= 3; i++) {
    const v = i * 5;
    const gx = rPlotX + (v / mtMax) * rPlotW;
    parts.push(`<line x1="${gx}" y1="${mtY - 2}" x2="${gx}" y2="${mtY + archs.length * 26.5}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${mtY + archs.length * 26.5 + 15}" text-anchor="middle" class="axis-label">${v} ms</text>`);
  }

  archs.forEach((arch, ai) => {
    const ry = mtY + ai * 26.5;
    const lv = headless.summary[`lui-${arch}`].metrics.mount.median;
    const ev = headless.summary[arch].metrics.mount.median;
    const lw = Math.max(2, (lv / mtMax) * rPlotW);
    const ew = Math.max(2, (ev / mtMax) * rPlotW);
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 14.5}" text-anchor="end" class="row-label" font-size="11">${esc(arch)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 1}" width="${lw}" height="9" rx="2" fill="${PALETTE.lui}"/>`);
    parts.push(`<text x="${rPlotX + lw + 5}" y="${ry + 8.5}" class="val" font-size="9.5">${lv.toFixed(1)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 11.5}" width="${ew}" height="9" rx="2" fill="${PALETTE.effect}"/>`);
    parts.push(`<text x="${rPlotX + ew + 5}" y="${ry + 19}" class="val-muted" font-size="9.5">${ev.toFixed(1)}</text>`);
    const pct = ((lv - ev) / ev) * 100;
    const tone = pct <= -5 ? "win" : pct >= 5 ? "warn" : "neutral";
    parts.push(pillBadge(rightX + rightW - 22, ry + 1.5, fmtDeltaPct(lv, ev), tone, "right"));
  });

  return svgShell({
    width: W,
    height: H,
    title: "Headless Component Architecture — lui vs @effect/ui",
    subtitle:
      "1,000-row headless, wrapped, and owner-scoped reactive component benchmarks in Chromium (5 rounds × 21 repeats, 0/0 hops)",
    footer: commonFooter(rows, bundle),
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 04: Production Bundle Size (Gzip & Raw, ES Apps & Benchmark Apps)
// ---------------------------------------------------------------------------
function renderBundleSizeSvg({ rows, headless, bundle }) {
  const W = 1240;
  const H = 720;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 636;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 102;
  const totalH = 564;

  // --- Left Panel: Counter / Features / Routing (Vite & Rolldown ES Bundles) ---
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      totalH,
      "App Production Bundles — Gzip Size (ES Modules)",
      `Vite ${bundle.environment.vite} & Rolldown ${bundle.environment.rolldown} · @effect/ui bar splits effect@${bundle.environment.effect} baseline (hatched) + UI layer`,
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 70, [
      { label: "lui (Rolldown)", color: PALETTE.lui },
      { label: "lui (Vite)", color: PALETTE.luiVite },
      { label: "effect baseline", color: "url(#hatch-effect-base)" },
      { label: "@effect/ui added", color: PALETTE.effect },
    ]),
  );

  const lPlotX = leftX + 124;
  const lPlotY = topY + 94;
  const lPlotW = leftW - 266;
  const appMax = 140; // KiB
  for (let i = 0; i <= 7; i++) {
    const v = i * 20;
    const gx = lPlotX + (v / appMax) * lPlotW;
    parts.push(`<line x1="${gx}" y1="${lPlotY - 4}" x2="${gx}" y2="${lPlotY + 372}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${lPlotY + 388}" text-anchor="middle" class="axis-label">${v} KiB</text>`);
  }

  const baseGzipKib = bundle.effectBaselineGzip / 1024;
  bundle.apps.forEach((app, ai) => {
    const gy = lPlotY + 12 + ai * 124;
    if (ai > 0) {
      parts.push(`<line x1="${leftX + 22}" y1="${gy - 22}" x2="${leftX + leftW - 22}" y2="${gy - 22}" stroke="${PALETTE.grid}" stroke-width="1"/>`);
    }
    const titleLabel = {
      counter: "Counter App",
      features: "Features App",
      routing: "Routing App",
    }[app.name] ?? app.name;
    parts.push(
      `<text x="${leftX + 22}" y="${gy - 4}" font-family="${FONT_SANS}" font-size="12" font-weight="700" fill="${PALETTE.inkSecondary}">${esc(titleLabel)}</text>`,
    );

    const rdGz = app.luiRolldown.gzip / 1024;
    const rdRaw = app.luiRolldown.raw / 1024;
    const vtGz = app.lui.gzip / 1024;
    const vtRaw = app.lui.raw / 1024;
    const efGz = app.effectUi.gzip / 1024;
    const efRaw = app.effectUi.raw / 1024;
    const efAdd = app.effectUi.addedGzip / 1024;

    const bars = [
      { label: "lui (Rolldown)", gz: rdGz, raw: rdRaw, color: PALETTE.lui, badge: `-${app.rolldownVsEffectUi.gzipSavedPct.toFixed(1)}%` },
      { label: "lui (Vite)", gz: vtGz, raw: vtRaw, color: PALETTE.luiVite, badge: `-${app.delta.gzipSavedPct.toFixed(1)}%` },
      { label: "@effect/ui", gz: efGz, raw: efRaw, base: baseGzipKib, added: efAdd, color: PALETTE.effect },
    ];

    bars.forEach((b, bi) => {
      const ry = gy + 8 + bi * 29;
      parts.push(`<text x="${lPlotX - 10}" y="${ry + 14}" text-anchor="end" class="row-label" font-size="11.5">${esc(b.label)}</text>`);
      if (b.base !== undefined) {
        const bwBase = (b.base / appMax) * lPlotW;
        const bwAdd = (b.added / appMax) * lPlotW;
        parts.push(`<rect x="${lPlotX}" y="${ry + 1}" width="${bwBase}" height="18" rx="2.5" fill="url(#hatch-effect-base)"/>`);
        parts.push(`<rect x="${lPlotX + bwBase}" y="${ry + 1}" width="${bwAdd}" height="18" rx="2.5" fill="${PALETTE.effect}"/>`);
        parts.push(
          `<text x="${lPlotX + bwBase + bwAdd + 7}" y="${ry + 14}" class="val-muted">${b.gz.toFixed(1)} KiB <tspan fill="${PALETTE.inkMuted}" font-size="9.5">(${b.raw.toFixed(0)} raw)</tspan></text>`,
        );
      } else {
        const bw = (b.gz / appMax) * lPlotW;
        parts.push(`<rect x="${lPlotX}" y="${ry + 1}" width="${bw}" height="18" rx="2.5" fill="${b.color}"/>`);
        parts.push(
          `<text x="${lPlotX + bw + 7}" y="${ry + 14}" class="val">${b.gz.toFixed(1)} KiB <tspan fill="${PALETTE.inkMuted}" font-weight="400" font-size="9.5">(${b.raw.toFixed(0)} raw)</tspan></text>`,
        );
      }
      if (b.badge) {
        parts.push(pillBadge(leftX + leftW - 22, ry + 1, b.badge, "win", "right"));
      }
    });
  });

  // Footer note inside left panel
  parts.push(
    `<rect x="${leftX + 22}" y="${topY + totalH - 46}" width="${leftW - 44}" height="32" rx="6" fill="${PALETTE.panelSubtle}"/>`,
  );
  parts.push(
    `<text x="${leftX + 34}" y="${topY + totalH - 26}" class="row-sub">lui single-file dist (lui.min.js): ${(bundle.dist.minifiedSingleFile.gzip / 1024).toFixed(1)} KiB gzip (${(bundle.dist.minifiedSingleFile.raw / 1024).toFixed(1)} KiB raw) · effect baseline alone is ${baseGzipKib.toFixed(1)} KiB gzip.</text>`,
  );

  // --- Right Top: 3-Way Rows Benchmark App Bundle ---
  const rtH = 296;
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      rtH,
      "Rows Benchmark App — 3-Way Bundle Size",
      "esbuild minified IIFE (gzip level 9) · lui beats React (-15.6%) and @effect/ui (-66.7%)",
    ),
  );

  const rPlotX = rightX + 108;
  const rPlotW = rightW - 222;
  const rbMax = 200; // KiB gzip

  const rTopY = topY + 74;
  for (let i = 0; i <= 4; i++) {
    const v = i * 50;
    const gx = rPlotX + (v / rbMax) * rPlotW;
    parts.push(`<line x1="${gx}" y1="${rTopY - 4}" x2="${gx}" y2="${rTopY + 168}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${rTopY + 184}" text-anchor="middle" class="axis-label">${v} KiB</text>`);
  }

  const rowsBundles = [
    {
      label: "lui",
      sub: "Gleam runtime",
      gz: rows.meta.bundles.lui.gzipBytes / 1024,
      raw: rows.meta.bundles.lui.bytes / 1024,
      color: PALETTE.lui,
      badge: `${fmtDeltaPct(rows.meta.bundles.lui.gzipBytes, rows.meta.bundles.react.gzipBytes)} vs React`,
      tone: "win",
    },
    {
      label: "React 19.3.1",
      sub: "react + react-dom",
      gz: rows.meta.bundles.react.gzipBytes / 1024,
      raw: rows.meta.bundles.react.bytes / 1024,
      color: PALETTE.react,
      badge: `${fmtDeltaPct(rows.meta.bundles.react.gzipBytes, rows.meta.bundles.effect.gzipBytes)} vs Effect`,
      tone: "neutral",
    },
    {
      label: "@effect/ui",
      sub: "effect v4 + UI",
      gz: rows.meta.bundles.effect.gzipBytes / 1024,
      raw: rows.meta.bundles.effect.bytes / 1024,
      color: PALETTE.effect,
    },
  ];

  rowsBundles.forEach((b, bi) => {
    const ry = rTopY + 12 + bi * 52;
    const bw = (b.gz / rbMax) * rPlotW;
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 13}" text-anchor="end" class="row-label">${esc(b.label)}</text>`);
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 26}" text-anchor="end" class="row-sub">${esc(b.sub)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 4}" width="${bw}" height="20" rx="3" fill="${b.color}"/>`);
    parts.push(
      `<text x="${rPlotX + bw + 7}" y="${ry + 15}" class="${bi === 0 ? "val" : "val-muted"}">${b.gz.toFixed(1)} KiB gz</text>`,
    );
    parts.push(
      `<text x="${rPlotX + bw + 7}" y="${ry + 27}" class="row-sub">${b.raw.toFixed(0)} KiB raw</text>`,
    );
    if (b.badge) {
      parts.push(pillBadge(rightX + rightW - 22, ry + 5, b.badge, b.tone, "right"));
    }
  });

  // --- Right Bottom: Headless Benchmark App Bundle ---
  const rbY = topY + rtH + 20;
  const rbH = totalH - rtH - 20;
  parts.push(
    panelBox(
      rightX,
      rbY,
      rightW,
      rbH,
      "Headless Benchmark App — 2-Way Bundle Size",
      "All 8 headless/owner variants bundled via esbuild IIFE (gzip level 9)",
    ),
  );

  const hbY = rbY + 74;
  for (let i = 0; i <= 4; i++) {
    const v = i * 50;
    const gx = rPlotX + (v / rbMax) * rPlotW;
    parts.push(`<line x1="${gx}" y1="${hbY - 4}" x2="${gx}" y2="${hbY + 120}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`);
    parts.push(`<text x="${gx}" y="${hbY + 136}" text-anchor="middle" class="axis-label">${v} KiB</text>`);
  }

  const hlBundles = [
    {
      label: "lui",
      sub: "8 headless variants",
      gz: headless.bundles.lui.gzipBytes / 1024,
      raw: headless.bundles.lui.bytes / 1024,
      color: PALETTE.lui,
      badge: `${fmtDeltaPct(headless.bundles.lui.gzipBytes, headless.bundles["@effect/ui"].gzipBytes)} smaller`,
    },
    {
      label: "@effect/ui",
      sub: "8 headless variants",
      gz: headless.bundles["@effect/ui"].gzipBytes / 1024,
      raw: headless.bundles["@effect/ui"].bytes / 1024,
      color: PALETTE.effect,
    },
  ];

  hlBundles.forEach((b, bi) => {
    const ry = hbY + 12 + bi * 54;
    const bw = (b.gz / rbMax) * rPlotW;
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 13}" text-anchor="end" class="row-label">${esc(b.label)}</text>`);
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 26}" text-anchor="end" class="row-sub">${esc(b.sub)}</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 4}" width="${bw}" height="20" rx="3" fill="${b.color}"/>`);
    parts.push(
      `<text x="${rPlotX + bw + 7}" y="${ry + 15}" class="${bi === 0 ? "val" : "val-muted"}">${b.gz.toFixed(1)} KiB gz</text>`,
    );
    parts.push(
      `<text x="${rPlotX + bw + 7}" y="${ry + 27}" class="row-sub">${b.raw.toFixed(0)} KiB raw</text>`,
    );
    if (b.badge) {
      parts.push(pillBadge(rightX + rightW - 22, ry + 5, b.badge, "win", "right"));
    }
  });

  return svgShell({
    width: W,
    height: H,
    title: "Production Bundle Size — lui vs @effect/ui vs React 19.3.1",
    subtitle:
      "Minified gzip & raw footprints across Vite/Rolldown ES apps (counter, features, routing) and esbuild benchmark harnesses (1 KiB = 1,024 B)",
    footer: commonFooter(rows, bundle),
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Standalone Interactive HTML Report
// ---------------------------------------------------------------------------
function renderInteractiveHtml({ rows, headless, bundle }, svgs) {
  const payload = {
    meta: {
      timestamp: rows.meta.timestamp,
      luiCommit: shortHash(rows.meta.git?.lui),
      effectCommit: shortHash(rows.meta.git?.effectUi),
      gleam: rows.meta.gleam,
      react: rows.meta.react,
      effect: bundle.environment.effect,
      chromium: rows.meta.chromium,
      node: rows.meta.node,
      vite: bundle.environment.vite,
      rolldown: bundle.environment.rolldown,
    },
    rows: {
      timing: Object.fromEntries(
        Object.entries(rows.timing.variants).map(([k, v]) => [
          k,
          {
            geomeanMs: v.geomeanMs,
            ops: Object.fromEntries(rows.timing.ops.map((op) => [op, v[op].median])),
          },
        ]),
      ),
      memory10k: Object.fromEntries(
        Object.entries(rows.memory.variants).map(([k, v]) => [k, v["10k"].median]),
      ),
      bundles: rows.meta.bundles,
    },
    headless: {
      variants: Object.fromEntries(
        Object.entries(headless.summary).map(([k, v]) => [
          k,
          Object.fromEntries(Object.entries(v.metrics).map(([m, s]) => [m, s.median])),
        ]),
      ),
      bundles: headless.bundles,
    },
    bundle: {
      effectBaselineGzip: bundle.effectBaselineGzip,
      apps: bundle.apps,
      dist: bundle.dist,
    },
  };

  const safeJson = JSON.stringify(payload).replaceAll("</script>", "<\\/script>");

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>lui vs @effect/ui vs React 19.3.1 — Benchmark Report</title>
  <style>
    :root {
      --bg: ${PALETTE.bg};
      --surface: ${PALETTE.panel};
      --subtle: ${PALETTE.panelSubtle};
      --border: ${PALETTE.border};
      --ink: ${PALETTE.ink};
      --ink-2: ${PALETTE.inkSecondary};
      --ink-muted: ${PALETTE.inkMuted};
      --lui: ${PALETTE.lui};
      --effect: ${PALETTE.effect};
      --react: ${PALETTE.react};
      --win-bg: ${PALETTE.winBg};
      --win-ink: ${PALETTE.winInk};
      --warn-bg: ${PALETTE.warnBg};
      --warn-ink: ${PALETTE.warnInk};
      --font-sans: ${FONT_SANS};
      --font-mono: ${FONT_MONO};
    }
    * { box-sizing: border-box; }
    html { scroll-behavior: smooth; }
    body {
      margin: 0;
      background: var(--bg);
      color: var(--ink);
      font-family: var(--font-sans);
      line-height: 1.5;
      -webkit-font-smoothing: antialiased;
    }
    .wrap {
      max-width: 1280px;
      margin: 0 auto;
      padding: 40px 24px 80px;
    }
    header {
      border-bottom: 1px solid var(--border);
      padding-bottom: 24px;
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: flex-end;
      gap: 20px;
    }
    h1 {
      margin: 0;
      font-size: clamp(1.75rem, 3vw, 2.35rem);
      font-weight: 700;
      letter-spacing: -0.03em;
      line-height: 1.15;
    }
    .lead {
      margin: 8px 0 0;
      color: var(--ink-2);
      max-width: 70ch;
      font-size: 15px;
    }
    .meta-line {
      font-family: var(--font-mono);
      font-size: 12px;
      color: var(--ink-muted);
      display: flex;
      flex-wrap: wrap;
      gap: 8px 16px;
      margin-top: 12px;
    }
    .nav {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }
    .nav a {
      text-decoration: none;
      color: var(--ink-2);
      font-size: 13px;
      font-weight: 500;
      padding: 6px 12px;
      border: 1px solid var(--border);
      border-radius: 999px;
      background: var(--surface);
      transition: border-color 140ms ease, color 140ms ease;
    }
    .nav a:hover, .nav a:focus-visible {
      border-color: var(--ink);
      color: var(--ink);
      outline: none;
    }
    .nav a.sibling {
      border-style: dashed;
    }
    section {
      margin-top: 44px;
    }
    .sec-head {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: baseline;
      gap: 12px;
      margin-bottom: 16px;
    }
    h2 {
      margin: 0;
      font-size: 1.3rem;
      font-weight: 700;
      letter-spacing: -0.02em;
    }
    .sec-desc {
      margin: 4px 0 0;
      color: var(--ink-2);
      font-size: 13.5px;
      max-width: 72ch;
    }
    .chart-frame {
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 12px;
      overflow: hidden;
    }
    .chart-frame svg {
      display: block;
      width: 100%;
      height: auto;
    }
    .controls {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      align-items: center;
    }
    .seg {
      display: inline-flex;
      background: var(--subtle);
      border: 1px solid var(--border);
      border-radius: 999px;
      padding: 2px;
    }
    .seg button {
      appearance: none;
      border: 0;
      background: transparent;
      color: var(--ink-2);
      font-family: var(--font-sans);
      font-size: 12.5px;
      font-weight: 500;
      padding: 5px 12px;
      border-radius: 999px;
      cursor: pointer;
      transition: background 140ms ease, color 140ms ease;
    }
    .seg button[aria-pressed="true"] {
      background: var(--ink);
      color: #FFFFFF;
    }
    .seg button:focus-visible {
      outline: 2px solid var(--effect);
      outline-offset: 1px;
    }
    .table-wrap {
      margin-top: 16px;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 12px;
      overflow-x: auto;
    }
    table {
      width: 100%;
      border-collapse: collapse;
      font-size: 13px;
    }
    th, td {
      padding: 10px 14px;
      border-bottom: 1px solid var(--border);
      text-align: right;
      white-space: nowrap;
      font-variant-numeric: tabular-nums;
    }
    th:first-child, td:first-child {
      text-align: left;
      font-family: var(--font-sans);
    }
    td { font-family: var(--font-mono); font-size: 12.5px; }
    td:first-child { font-weight: 500; }
    th {
      font-family: var(--font-sans);
      font-size: 11.5px;
      font-weight: 600;
      color: var(--ink-muted);
      background: var(--subtle);
    }
    th.sortable { cursor: pointer; user-select: none; }
    th.sortable:hover { color: var(--ink); }
    tr:last-child td { border-bottom: 0; }
    .dot {
      display: inline-block;
      width: 8px;
      height: 8px;
      border-radius: 2px;
      margin-right: 8px;
      vertical-align: middle;
    }
    .win {
      display: inline-block;
      padding: 2px 8px;
      border-radius: 999px;
      background: var(--win-bg);
      color: var(--win-ink);
      font-weight: 600;
      font-size: 11.5px;
    }
    .warn {
      display: inline-block;
      padding: 2px 8px;
      border-radius: 999px;
      background: var(--warn-bg);
      color: var(--warn-ink);
      font-weight: 600;
      font-size: 11.5px;
    }
    .methods {
      margin-top: 48px;
      padding-top: 24px;
      border-top: 1px solid var(--border);
      color: var(--ink-2);
      font-size: 13.5px;
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
      gap: 20px;
    }
    .methods h3 {
      margin: 0 0 6px;
      font-size: 14px;
      color: var(--ink);
    }
    .methods p { margin: 0; }
    code {
      font-family: var(--font-mono);
      font-size: 0.9em;
      background: var(--subtle);
      padding: 1px 5px;
      border-radius: 4px;
    }
    @media (max-width: 720px) {
      .wrap { padding: 24px 14px 56px; }
    }
  </style>
</head>
<body>
  <div class="wrap">
    <header>
      <div>
        <h1>lui vs @effect/ui vs React 19.3.1</h1>
        <p class="lead">
          Runtime performance, JS heap footprint, SSR hydration, headless component architecture, and production bundle size comparing Gleam's <code>lui</code> against <code>@effect/ui</code> (Effect v4) and <code>React 19.3.1</code>.
        </p>
        <div class="meta-line">
          <span>lui <strong>${esc(payload.meta.luiCommit)}</strong></span>
          <span>@effect/ui <strong>${esc(payload.meta.effectCommit)}</strong> (effect@${esc(payload.meta.effect)})</span>
          <span>React <strong>${esc(payload.meta.react)}</strong></span>
          <span>${esc(payload.meta.gleam)} · Chromium ${esc(payload.meta.chromium)} · Node ${esc(payload.meta.node)}</span>
        </div>
      </div>
      <nav class="nav" aria-label="Benchmark sections">
        <a href="#overview">Overview</a>
        <a href="#rows">Rows Timing</a>
        <a href="#memory">Memory &amp; SSR</a>
        <a href="#headless">Headless</a>
        <a href="#bundles">Bundle Size</a>
        <a href="./lusx_vs_tailwind.html" class="sibling">lusx vs Tailwind →</a>
      </nav>
    </header>

    <section id="overview">
      <div class="chart-frame">${svgs.overview}</div>
    </section>

    <section id="rows">
      <div class="sec-head">
        <div>
          <h2>Rows Benchmark — 11 Variants × 9 DOM Operations</h2>
          <p class="sec-desc">Filter by framework or click any numeric column header to sort variants.</p>
        </div>
        <div class="controls">
          <div class="seg" role="group" aria-label="Framework filter">
            <button data-fw="all" aria-pressed="true">All (11)</button>
            <button data-fw="lui" aria-pressed="false">lui</button>
            <button data-fw="effect" aria-pressed="false">@effect/ui</button>
            <button data-fw="react" aria-pressed="false">React</button>
          </div>
        </div>
      </div>
      <div class="chart-frame">${svgs.rows}</div>
      <div class="table-wrap">
        <table id="rows-table">
          <thead>
            <tr>
              <th>Variant</th>
              <th class="sortable" data-sort="geomeanMs">Geomean ↓</th>
              <th class="sortable" data-sort="create1k">create1k</th>
              <th class="sortable" data-sort="replace1k">replace1k</th>
              <th class="sortable" data-sort="update10th">update10th</th>
              <th class="sortable" data-sort="select">select</th>
              <th class="sortable" data-sort="swap">swap</th>
              <th class="sortable" data-sort="remove">remove</th>
              <th class="sortable" data-sort="create10k">create10k</th>
              <th class="sortable" data-sort="append1k">append1k</th>
              <th class="sortable" data-sort="clear1k">clear1k</th>
              <th class="sortable" data-sort="mem10k">10k Heap</th>
            </tr>
          </thead>
          <tbody></tbody>
        </table>
      </div>
    </section>

    <section id="memory">
      <div class="sec-head">
        <div>
          <h2>Memory Scaling &amp; Server-Side Rendering</h2>
          <p class="sec-desc">Post-GC JS heap across lifecycle checkpoints (including per-row component overhead) and 1,000-row SSR render &amp; client hydration.</p>
        </div>
      </div>
      <div class="chart-frame">${svgs.memory}</div>
    </section>

    <section id="headless">
      <div class="sec-head">
        <div>
          <h2>Headless Component Architecture (1,000 Rows, 0/0 Hops)</h2>
          <p class="sec-desc">Side-by-side comparison across standard and owner-scoped headless patterns.</p>
        </div>
        <div class="controls">
          <div class="seg" role="group" aria-label="Architecture group">
            <button data-hl="owner" aria-pressed="true">Owner Patterns</button>
            <button data-hl="standard" aria-pressed="false">Standard Patterns</button>
          </div>
        </div>
      </div>
      <div class="chart-frame">${svgs.headless}</div>
      <div class="table-wrap">
        <table id="headless-table">
          <thead>
            <tr>
              <th>Architecture</th>
              <th>lui Mount</th>
              <th>Effect Mount</th>
              <th>lui Hydrate</th>
              <th>Effect Hydrate</th>
              <th>lui Toggle</th>
              <th>Effect Toggle</th>
              <th>lui Reverse</th>
              <th>Effect Reverse</th>
              <th>Delta (Toggle / Hydrate)</th>
            </tr>
          </thead>
          <tbody></tbody>
        </table>
      </div>
    </section>

    <section id="bundles">
      <div class="sec-head">
        <div>
          <h2>Production Bundle Size</h2>
          <p class="sec-desc">Switch between binary KiB (1,024 B) and SI kB (1,000 B) across Vite/Rolldown apps and benchmark harnesses.</p>
        </div>
        <div class="controls">
          <div class="seg" role="group" aria-label="Byte unit">
            <button data-unit="kib" aria-pressed="true">KiB (1024 B)</button>
            <button data-unit="kb" aria-pressed="false">kB (1000 B)</button>
          </div>
        </div>
      </div>
      <div class="chart-frame">${svgs.bundle}</div>
      <div class="table-wrap">
        <table id="bundle-table">
          <thead>
            <tr>
              <th>App / Target</th>
              <th>lui Rolldown (Gzip)</th>
              <th>lui Vite (Gzip)</th>
              <th>@effect/ui (Gzip)</th>
              <th>effect Baseline</th>
              <th>lui vs @effect/ui</th>
            </tr>
          </thead>
          <tbody></tbody>
        </table>
      </div>
    </section>

    <footer class="methods">
      <div>
        <h3>Rows &amp; Memory Harness</h3>
        <p>5 rotating rounds in Playwright Chromium ${esc(payload.meta.chromium)} with explicit GC between checkpoints. All three frameworks are bundled with production <code>esbuild</code> IIFE settings (<code>NODE_ENV=production</code>, gzip level 9).</p>
      </div>
      <div>
        <h3>Headless Zero-Hop Verification</h3>
        <p>Every variant runs 5 warmup + 21 measured repeats across 5 rounds on 1,000 rows while asserting <code>maxMountHops = 0</code> and <code>maxUpdateHops = 0</code>.</p>
      </div>
      <div>
        <h3>Production ES App Bundles</h3>
        <p><code>counter</code>, <code>features</code>, and <code>routing</code> apps are built with Vite ${esc(payload.meta.vite)} and Rolldown ${esc(payload.meta.rolldown)} (<code>target: es2023</code>, <code>conditions: ["production"]</code>) and verified runtime-functional before sizing.</p>
      </div>
    </footer>
  </div>

  <script id="bench-data" type="application/json">${safeJson}</script>
  <script>
    const data = JSON.parse(document.getElementById("bench-data").textContent);
    const FW_COLORS = { lui: "${PALETTE.lui}", effect: "${PALETTE.effect}", react: "${PALETTE.react}" };
    const fwOf = (v) => v.startsWith("lui-") ? "lui" : v.startsWith("react-") ? "react" : "effect";
    const labelOf = (v) => v.startsWith("lui-") || v.startsWith("react-") ? v : "effect-" + v;

    let fwFilter = "all";
    let sortKey = "geomeanMs";
    function renderRowsTable() {
      const entries = Object.entries(data.rows.timing)
        .map(([k, v]) => ({
          key: k,
          fw: fwOf(k),
          geomeanMs: v.geomeanMs,
          ...v.ops,
          mem10k: data.rows.memory10k[k],
        }))
        .filter((r) => fwFilter === "all" || r.fw === fwFilter)
        .sort((a, b) => a[sortKey] - b[sortKey]);

      const tbody = document.querySelector("#rows-table tbody");
      tbody.innerHTML = entries.map((r) =>
        "<tr>" +
          '<td><span class="dot" style="background:' + FW_COLORS[r.fw] + '"></span>' + labelOf(r.key) + "</td>" +
          "<td><strong>" + r.geomeanMs.toFixed(2) + " ms</strong></td>" +
          "<td>" + r.create1k.toFixed(1) + "</td>" +
          "<td>" + r.replace1k.toFixed(1) + "</td>" +
          "<td>" + r.update10th.toFixed(1) + "</td>" +
          "<td>" + r.select.toFixed(1) + "</td>" +
          "<td>" + r.swap.toFixed(1) + "</td>" +
          "<td>" + r.remove.toFixed(1) + "</td>" +
          "<td>" + r.create10k.toFixed(1) + "</td>" +
          "<td>" + r.append1k.toFixed(1) + "</td>" +
          "<td>" + r.clear1k.toFixed(1) + "</td>" +
          "<td>" + r.mem10k.toFixed(2) + " MiB</td>" +
        "</tr>"
      ).join("");
    }

    for (const btn of document.querySelectorAll("[data-fw]")) {
      btn.addEventListener("click", () => {
        fwFilter = btn.dataset.fw;
        for (const b of document.querySelectorAll("[data-fw]")) b.setAttribute("aria-pressed", String(b === btn));
        renderRowsTable();
      });
    }
    for (const th of document.querySelectorAll("#rows-table th.sortable")) {
      th.addEventListener("click", () => {
        sortKey = th.dataset.sort;
        for (const h of document.querySelectorAll("#rows-table th.sortable")) {
          h.textContent = h.textContent.replace(" ↓", "");
        }
        th.textContent += " ↓";
        renderRowsTable();
      });
    }

    let hlGroup = "owner";
    function renderHeadlessTable() {
      const names = hlGroup === "owner"
        ? ["owner-headless", "owner-wrapped", "owner-boundary", "owner-readers"]
        : ["plain", "normal", "headless", "wrapped"];
      const tbody = document.querySelector("#headless-table tbody");
      tbody.innerHTML = names.map((name) => {
        const l = data.headless.variants["lui-" + name];
        const e = data.headless.variants[name];
        const togRatio = e.toggle > 0 && l.toggle > 0 && l.toggle < e.toggle
          ? '<span class="win">' + (e.toggle / l.toggle).toFixed(1) + 'x toggle</span>'
          : (l.hydrate < e.hydrate
              ? '<span class="win">' + (((l.hydrate - e.hydrate) / e.hydrate) * 100).toFixed(1) + '% hydrate</span>'
              : '<span class="warn">' + (((l.hydrate - e.hydrate) / e.hydrate) * 100).toFixed(1) + '% hydrate</span>');
        return "<tr>" +
          "<td>" + name + "</td>" +
          "<td><strong>" + l.mount.toFixed(1) + " ms</strong></td>" +
          "<td>" + e.mount.toFixed(1) + " ms</td>" +
          "<td><strong>" + l.hydrate.toFixed(1) + " ms</strong></td>" +
          "<td>" + e.hydrate.toFixed(1) + " ms</td>" +
          "<td><strong>" + l.toggle.toFixed(1) + " ms</strong></td>" +
          "<td>" + e.toggle.toFixed(1) + " ms</td>" +
          "<td><strong>" + l.reverse.toFixed(1) + " ms</strong></td>" +
          "<td>" + e.reverse.toFixed(1) + " ms</td>" +
          "<td>" + togRatio + "</td>" +
        "</tr>";
      }).join("");
    }
    for (const btn of document.querySelectorAll("[data-hl]")) {
      btn.addEventListener("click", () => {
        hlGroup = btn.dataset.hl;
        for (const b of document.querySelectorAll("[data-hl]")) b.setAttribute("aria-pressed", String(b === btn));
        renderHeadlessTable();
      });
    }

    let unit = "kib";
    function fmtSize(bytes) {
      if (unit === "kib") return (bytes / 1024).toFixed(2) + " KiB";
      return (bytes / 1000).toFixed(2) + " kB";
    }
    function renderBundleTable() {
      const tbody = document.querySelector("#bundle-table tbody");
      const base = data.bundle.effectBaselineGzip;
      tbody.innerHTML = data.bundle.apps.map((a) =>
        "<tr>" +
          "<td>" + a.name + "</td>" +
          "<td><strong>" + fmtSize(a.luiRolldown.gzip) + "</strong></td>" +
          "<td>" + fmtSize(a.lui.gzip) + "</td>" +
          "<td>" + fmtSize(a.effectUi.gzip) + "</td>" +
          "<td>" + fmtSize(base) + "</td>" +
          '<td><span class="win">-' + a.rolldownVsEffectUi.gzipSavedPct.toFixed(1) + "%</span></td>" +
        "</tr>"
      ).join("");
    }
    for (const btn of document.querySelectorAll("[data-unit]")) {
      btn.addEventListener("click", () => {
        unit = btn.dataset.unit;
        for (const b of document.querySelectorAll("[data-unit]")) b.setAttribute("aria-pressed", String(b === btn));
        renderBundleTable();
      });
    }

    renderRowsTable();
    renderHeadlessTable();
    renderBundleTable();
  </script>
</body>
</html>
`;
}

export async function generateLuiCharts({
  rowsPath = resolveLatestInput("rows.json", "v020_rows.json"),
  headlessPath = resolveLatestInput("headless.json", "v020_headless.json"),
  bundlePath = resolveLatestInput("bundle_size.json", "v020_bundle_size.json"),
  chartsDir = DEFAULT_CHARTS_DIR,
  htmlOut = DEFAULT_HTML_OUT,
} = {}) {
  const [rows, headless, bundle] = await Promise.all([
    fsp.readFile(rowsPath, "utf8").then(JSON.parse),
    fsp.readFile(headlessPath, "utf8").then(JSON.parse),
    fsp.readFile(bundlePath, "utf8").then(JSON.parse),
  ]);

  await fsp.mkdir(chartsDir, { recursive: true });
  await fsp.mkdir(path.dirname(htmlOut), { recursive: true });

  const data = { rows, headless, bundle };
  const svgs = {
    overview: renderOverviewSvg(data),
    rows: renderRowsTimingSvg(data),
    memory: renderMemoryAndSsrSvg(data),
    headless: renderHeadlessSvg(data),
    bundle: renderBundleSizeSvg(data),
  };

  const outputs = [
    { file: path.join(chartsDir, "lui_00_summary_overview.svg"), content: svgs.overview },
    { file: path.join(chartsDir, "lui_01_rows_timing.svg"), content: svgs.rows },
    { file: path.join(chartsDir, "lui_02_memory_and_ssr.svg"), content: svgs.memory },
    { file: path.join(chartsDir, "lui_03_headless.svg"), content: svgs.headless },
    { file: path.join(chartsDir, "lui_04_bundle_size.svg"), content: svgs.bundle },
    { file: htmlOut, content: renderInteractiveHtml(data, svgs) },
  ];

  for (const { file, content } of outputs) {
    await fsp.writeFile(file, content, "utf8");
  }

  return outputs.map((o) => o.file);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const { values } = parseArgs({
    options: {
      rows: { type: "string" },
      headless: { type: "string" },
      bundle: { type: "string" },
      "charts-dir": { type: "string" },
      "html-out": { type: "string" },
    },
  });
  const files = await generateLuiCharts({
    rowsPath: values.rows || undefined,
    headlessPath: values.headless || undefined,
    bundlePath: values.bundle || undefined,
    chartsDir: values["charts-dir"] || undefined,
    htmlOut: values["html-out"] || undefined,
  });
  for (const f of files) {
    console.log(`[lui-charts] wrote ${path.relative(REPO_ROOT, f)}`);
  }
}
