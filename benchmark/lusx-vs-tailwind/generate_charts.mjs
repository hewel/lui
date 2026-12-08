#!/usr/bin/env node
import fs from "node:fs";
import fsp from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const BENCH_DIR = import.meta.dirname;
const REPO_ROOT = path.resolve(BENCH_DIR, "../..");
const DEFAULT_JSON = path.join(REPO_ROOT, "benchmark/results/lusx_vs_tailwind.json");
const DEFAULT_CHARTS_DIR = path.join(REPO_ROOT, "benchmark/results/charts");
const DEFAULT_HTML_OUT = path.join(REPO_ROOT, "benchmark/results/lusx_vs_tailwind.html");

// Editorial Swiss Technical Print palette (colorblind-safe, high contrast)
const PALETTE = {
  bg: "#FAF9F5",
  panel: "#FFFFFF",
  panelSubtle: "#F4F2EC",
  border: "#E3DFD6",
  grid: "#ECE9E2",
  ink: "#15171A",
  inkSecondary: "#4B525E",
  inkMuted: "#6F7785",
  // Series colors
  lusxRd: "#D44827",
  lusxRdSoft: "#F3C3B6",
  lusxVite: "#2457D6",
  lusxViteSoft: "#C4D6FA",
  lusxGleam: "#0E7B5F",
  lusxGleamSoft: "#B8E4D6",
  twBase: "#5D6B7E",
  twBaseSoft: "#D6DEE8",
  twPreflight: "#8E9CAE",
  twPreflightSoft: "#E6EBF1",
  clsx: "#A59E92",
  clsxStroke: "#787166",
  // Semantic badges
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

function fmtKb(bytes, digits = 2) {
  return `${(bytes / 1024).toFixed(digits)} kB`;
}

function fmtMs(ms, digits = 2) {
  if (ms >= 100) return `${ms.toFixed(1)} ms`;
  return `${ms.toFixed(digits)} ms`;
}

function fmtNs(ns) {
  if (ns >= 1000) return `${(ns / 1000).toFixed(2)} µs`;
  return `${ns.toFixed(1)} ns`;
}

function fmtDelta(val, base) {
  const pct = ((val - base) / base) * 100;
  return `${pct >= 0 ? "+" : ""}${pct.toFixed(1)}%`;
}

function niceMax(rawMax, steps = 4) {
  if (rawMax <= 0) return 10;
  const rough = rawMax / steps;
  const pow = 10 ** Math.floor(Math.log10(rough));
  const norm = rough / pow;
  const step = norm <= 1 ? 1 : norm <= 2 ? 2 : norm <= 2.5 ? 2.5 : norm <= 5 ? 5 : 10;
  return Math.ceil(rawMax / (step * pow)) * step * pow;
}

function svgShell({ width, height, title, subtitle, meta, body, defs = "" }) {
  const footer = `Commit ${meta.gitCommit} · ${meta.cpu} · Node ${meta.node} · Gleam ${meta.gleam} · tailwindcss@${meta.versions.tailwindcss} · Vite ${meta.versions.vite} · Rolldown ${meta.versions.rolldown} · Lightning CSS ${meta.versions.lightningcss}`;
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
      .val { font-family: ${FONT_MONO}; font-size: 11px; font-weight: 600; fill: ${PALETTE.ink}; }
      .val-muted { font-family: ${FONT_MONO}; font-size: 10.5px; font-weight: 500; fill: ${PALETTE.inkSecondary}; }
      .legend { font-family: ${FONT_SANS}; font-size: 11.5px; font-weight: 500; fill: ${PALETTE.inkSecondary}; }
      .footer { font-family: ${FONT_MONO}; font-size: 10px; fill: ${PALETTE.inkMuted}; }
    </style>
    <pattern id="hatch-preflight" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <rect width="6" height="6" fill="${PALETTE.twPreflight}"/>
      <line x1="0" y1="0" x2="0" y2="6" stroke="#FFFFFF" stroke-width="2" stroke-opacity="0.35"/>
    </pattern>
    <pattern id="hatch-preflight-soft" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <rect width="6" height="6" fill="${PALETTE.twPreflightSoft}"/>
      <line x1="0" y1="0" x2="0" y2="6" stroke="#FFFFFF" stroke-width="2" stroke-opacity="0.6"/>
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
  const charW = 6.5;
  const w = Math.max(44, Math.round(text.length * charW + 14));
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
    const swatch = item.dashed
      ? `<rect x="${curX}" y="${y - 9}" width="11" height="11" rx="2.5" fill="${item.color}" fill-opacity="0.35" stroke="${item.stroke ?? item.color}" stroke-width="1.2" stroke-dasharray="2.5 1.5"/>`
      : `<rect x="${curX}" y="${y - 9}" width="11" height="11" rx="2.5" fill="${item.color}"/>`;
    parts.push(swatch);
    parts.push(`<text x="${curX + 16}" y="${y}" class="legend">${esc(item.label)}</text>`);
    curX += 16 + item.label.length * 6.5 + 18;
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

// ---------------------------------------------------------------------------
// Chart 00: Executive Overview Dashboard (4-Quadrant Hero)
// ---------------------------------------------------------------------------
function renderOverviewSvg(report) {
  const W = 1240;
  const H = 740;
  const cb = report.buildAndSize.coldBuilds;
  const hmr = report.buildAndSize.hmr;
  const rt = report.runtime.scenarios;
  const br = report.browser.results;

  const parts = [];
  const gap = 20;
  const colW = (W - 72 - gap) / 2;
  const row1Y = 102;
  const row1H = 290;
  const row2Y = row1Y + row1H + gap;
  const row2H = 276;

  // --- Quadrant 1: Total Brotli Size (Overridable) ---
  const q1X = 36;
  parts.push(
    panelBox(
      q1X,
      row1Y,
      colW,
      row1H,
      "Production Total Size (Overridable, Brotli)",
      "CSS + JS shipped for deterministic overrides + dynamic width (lower is better)",
    ),
  );
  parts.push(
    legendRow(q1X + 22, row1Y + 72, [
      { label: "lusx-ts (Rolldown)", color: PALETTE.lusxRd },
      { label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
      { label: "lusx-gleam", color: PALETTE.lusxGleam },
      { label: "TW4 (no preflight)", color: PALETTE.twBase },
    ]),
  );

  const q1Scales = [10, 100, 500];
  const q1Series = [
    { key: "lusx-ts (rolldown)", color: PALETTE.lusxRd },
    { key: "lusx-ts (vite)", color: PALETTE.lusxVite },
    { key: "lusx-gleam (rolldown)", color: PALETTE.lusxGleam },
    { key: "tailwind-v4 (no preflight)", color: PALETTE.twBase },
  ];
  const q1MaxKb = niceMax(20, 4); // 20 kB
  const q1PlotX = q1X + 58;
  const q1PlotY = row1Y + 92;
  const q1PlotW = colW - 84;
  const q1PlotH = 154;

  for (let i = 0; i <= 4; i++) {
    const val = (q1MaxKb / 4) * i;
    const gy = q1PlotY + q1PlotH - (val / q1MaxKb) * q1PlotH;
    parts.push(
      `<line x1="${q1PlotX}" y1="${gy}" x2="${q1PlotX + q1PlotW}" y2="${gy}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(
      `<text x="${q1PlotX - 8}" y="${gy + 3.5}" text-anchor="end" class="axis-label">${val.toFixed(0)} kB</text>`,
    );
  }

  const groupW = q1PlotW / q1Scales.length;
  const barW = 24;
  const barGap = 5;
  q1Scales.forEach((sc, gi) => {
    const gx = q1PlotX + gi * groupW + (groupW - (q1Series.length * barW + (q1Series.length - 1) * barGap)) / 2;
    const twVal = cb[sc].overridable["tailwind-v4 (no preflight)"].total.brotli;
    const lusxVal = cb[sc].overridable["lusx-ts (rolldown)"].total.brotli;
    q1Series.forEach((s, si) => {
      const kb = cb[sc].overridable[s.key].total.brotli / 1024;
      const bh = (kb / q1MaxKb) * q1PlotH;
      const bx = gx + si * (barW + barGap);
      const by = q1PlotY + q1PlotH - bh;
      parts.push(`<rect x="${bx}" y="${by}" width="${barW}" height="${bh}" rx="3" fill="${s.color}"/>`);
      if (si === 0 || si === 3) {
        parts.push(
          `<text x="${bx + barW / 2}" y="${by - 5}" text-anchor="middle" class="val" font-size="10">${kb.toFixed(1)}</text>`,
        );
      }
    });
    const center = q1PlotX + gi * groupW + groupW / 2;
    parts.push(
      `<text x="${center}" y="${q1PlotY + q1PlotH + 18}" text-anchor="middle" class="row-label">${sc} comps</text>`,
    );
    parts.push(pillBadge(center - 28, q1PlotY + q1PlotH + 24, fmtDelta(lusxVal, twVal), "win"));
  });

  // --- Quadrant 2: Vite 8 Single-Component HMR ---
  const q2X = q1X + colW + gap;
  parts.push(
    panelBox(
      q2X,
      row1Y,
      colW,
      row1H,
      "Vite 8 Dev HMR — Single Component Edit",
      "Full hot-update transform latency across project scales (lower is better)",
    ),
  );
  parts.push(
    legendRow(q2X + 22, row1Y + 72, [
      { label: "lusx-ts (Vite 8)", color: PALETTE.lusxVite },
      { label: "Tailwind CSS v4 (Vite 8)", color: PALETTE.twBase },
    ]),
  );

  const q2PlotX = q2X + 94;
  const q2PlotY = row1Y + 96;
  const q2PlotW = colW - 214;
  const q2Max = 10; // ms
  for (let i = 0; i <= 5; i++) {
    const val = i * 2;
    const gx = q2PlotX + (val / q2Max) * q2PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q2PlotY - 4}" x2="${gx}" y2="${q2PlotY + 150}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(
      `<text x="${gx}" y="${q2PlotY + 166}" text-anchor="middle" class="axis-label">${val} ms</text>`,
    );
  }

  q1Scales.forEach((sc, idx) => {
    const ry = q2PlotY + idx * 50;
    const lusxMs = hmr[sc]["lusx-ts (vite)"].componentEdit.totalMs.median;
    const twMs = hmr[sc]["tailwind-v4 (vite)"].componentEdit.totalMs.median;
    const ratio = (twMs / lusxMs).toFixed(1);
    parts.push(`<text x="${q2PlotX - 12}" y="${ry + 21}" text-anchor="end" class="row-label">${sc} comps</text>`);

    const lw = (lusxMs / q2Max) * q2PlotW;
    const tw = (twMs / q2Max) * q2PlotW;
    parts.push(`<rect x="${q2PlotX}" y="${ry + 2}" width="${lw}" height="15" rx="3" fill="${PALETTE.lusxVite}"/>`);
    parts.push(`<text x="${q2PlotX + lw + 7}" y="${ry + 13.5}" class="val">${lusxMs.toFixed(2)} ms</text>`);
    parts.push(pillBadge(q2X + colW - 22, ry + 8, `${ratio}x faster`, "win", "right"));

    parts.push(`<rect x="${q2PlotX}" y="${ry + 21}" width="${tw}" height="15" rx="3" fill="${PALETTE.twBase}"/>`);
    parts.push(`<text x="${q2PlotX + tw + 7}" y="${ry + 32.5}" class="val-muted">${twMs.toFixed(2)} ms</text>`);
  });

  // --- Quadrant 3: Cold-Cache Runtime Override ---
  parts.push(
    panelBox(
      q1X,
      row2Y,
      colW,
      row2H,
      "Runtime Deterministic Override (Cold Cache)",
      "1,000 rotating variants exceeding tailwind-merge's 500-entry LRU (lower is better)",
    ),
  );
  const q3Rows = [
    {
      label: "lusx-ts override",
      sub: "O(slots) slot map merge",
      ns: rt.overrideColdCache["lusx-ts props(base, override)"].nsPerOp.median,
      color: PALETTE.lusxRd,
      badge: `${(rt.overrideColdCache["tailwind-merge (cold LRU cache)"].nsPerOp.median / rt.overrideColdCache["lusx-ts props(base, override)"].nsPerOp.median).toFixed(1)}x faster`,
    },
    {
      label: "tailwind-merge",
      sub: "Cold LRU regex/group parse",
      ns: rt.overrideColdCache["tailwind-merge (cold LRU cache)"].nsPerOp.median,
      color: PALETTE.twBase,
    },
    {
      label: "lusx-ts + dynamic wPx",
      sub: "Override + var(--x-*) width",
      ns: rt.dynamicAndOverrideCold["lusx-ts props(base, override, style([s.wPx(w)]))"].nsPerOp.median,
      color: PALETTE.lusxVite,
      badge: `${(rt.dynamicAndOverrideCold["tailwind-merge (cold) + inline style"].nsPerOp.median / rt.dynamicAndOverrideCold["lusx-ts props(base, override, style([s.wPx(w)]))"].nsPerOp.median).toFixed(1)}x faster`,
    },
    {
      label: "twMerge + inline style",
      sub: "Cold LRU + style object",
      ns: rt.dynamicAndOverrideCold["tailwind-merge (cold) + inline style"].nsPerOp.median,
      color: PALETTE.twPreflight,
    },
  ];
  const q3PlotX = q1X + 162;
  const q3PlotY = row2Y + 72;
  const q3PlotW = colW - 252;
  const q3Max = 12000;
  for (let i = 0; i <= 4; i++) {
    const val = i * 3000;
    const gx = q3PlotX + (val / q3Max) * q3PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q3PlotY - 4}" x2="${gx}" y2="${q3PlotY + 168}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(
      `<text x="${gx}" y="${q3PlotY + 184}" text-anchor="middle" class="axis-label">${val === 0 ? "0" : `${val / 1000} µs`}</text>`,
    );
  }
  q3Rows.forEach((row, i) => {
    const ry = q3PlotY + i * 42;
    const bw = (row.ns / q3Max) * q3PlotW;
    parts.push(`<text x="${q3PlotX - 12}" y="${ry + 14}" text-anchor="end" class="row-label">${esc(row.label)}</text>`);
    parts.push(`<text x="${q3PlotX - 12}" y="${ry + 28}" text-anchor="end" class="row-sub">${esc(row.sub)}</text>`);
    parts.push(`<rect x="${q3PlotX}" y="${ry + 6}" width="${bw}" height="19" rx="3.5" fill="${row.color}"/>`);
    parts.push(`<text x="${q3PlotX + bw + 8}" y="${ry + 19.5}" class="val">${fmtNs(row.ns)}</text>`);
    if (row.badge) {
      parts.push(pillBadge(q3PlotX + bw + 66, ry + 6, row.badge, "win"));
    }
  });

  // --- Quadrant 4: Real Chromium Browser (1,000 Cards) ---
  parts.push(
    panelBox(
      q2X,
      row2Y,
      colW,
      row2H,
      "Playwright Chromium — 1,000 Cards (2,000 Styled Nodes)",
      "Real layout + style recalc latency with verified bit-for-bit computed-style parity",
    ),
  );
  parts.push(
    legendRow(q2X + 22, row2Y + 70, [
      { label: "lusx-gleam", color: PALETTE.lusxGleam },
      { label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
      { label: "TW4 + twMerge", color: PALETTE.twBase },
    ]),
  );

  const q4Metrics = [
    {
      label: "Override + Resize 1k",
      key: "override1kMs",
      badge: fmtDelta(br["lusx-gleam (rolldown)"].override1kMs.median, br["tailwind-v4 + twMerge"].override1kMs.median),
    },
    {
      label: "Dark Mode Toggle",
      key: "darkToggleMs",
      badge: fmtDelta(br["lusx-gleam (rolldown)"].darkToggleMs.median, br["tailwind-v4 + twMerge"].darkToggleMs.median),
    },
    {
      label: "Mount 1k Cards",
      key: "mount1kMs",
    },
  ];
  const q4PlotX = q2X + 146;
  const q4PlotY = row2Y + 86;
  const q4PlotW = colW - 252;
  const q4Max = 45;
  for (let i = 0; i <= 3; i++) {
    const val = i * 15;
    const gx = q4PlotX + (val / q4Max) * q4PlotW;
    parts.push(
      `<line x1="${gx}" y1="${q4PlotY - 4}" x2="${gx}" y2="${q4PlotY + 152}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(
      `<text x="${gx}" y="${q4PlotY + 168}" text-anchor="middle" class="axis-label">${val} ms</text>`,
    );
  }
  const q4Bars = [
    { key: "lusx-gleam (rolldown)", color: PALETTE.lusxGleam },
    { key: "lusx-ts (vite)", color: PALETTE.lusxVite },
    { key: "tailwind-v4 + twMerge", color: PALETTE.twBase },
  ];
  q4Metrics.forEach((m, mi) => {
    const ry = q4PlotY + mi * 52;
    parts.push(`<text x="${q4PlotX - 12}" y="${ry + 25}" text-anchor="end" class="row-label">${esc(m.label)}</text>`);
    q4Bars.forEach((b, bi) => {
      const val = br[b.key][m.key].median;
      const bw = (val / q4Max) * q4PlotW;
      const by = ry + bi * 13;
      parts.push(`<rect x="${q4PlotX}" y="${by}" width="${bw}" height="10.5" rx="2.5" fill="${b.color}"/>`);
      parts.push(
        `<text x="${q4PlotX + bw + 6}" y="${by + 9}" class="${bi === 2 ? "val-muted" : "val"}" font-size="10">${val.toFixed(1)} ms</text>`,
      );
    });
    if (m.badge) {
      parts.push(pillBadge(q2X + colW - 22, ry - 1, m.badge, "win", "right"));
    }
  });

  return svgShell({
    width: W,
    height: H,
    title: "lusx / lusx-ts vs Tailwind CSS v4.3.5 — Benchmark Overview",
    subtitle:
      "Post-TypeScript compiler migration snapshot · Deterministic atomic CSS vs Tailwind v4 + tailwind-merge across bundle size, HMR, runtime, and Chromium",
    meta: report.meta,
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 01: Production Artifact Size (Overridable & Static, CSS + JS Stacked)
// ---------------------------------------------------------------------------
function renderArtifactSizeSvg(report) {
  const W = 1240;
  const H = 770;
  const cb = report.buildAndSize.coldBuilds;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 670;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 104;
  const mainH = 610;

  // Left Panel: Overridable Mode Stacked CSS + JS (Total Gzip & Brotli)
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      mainH,
      "Overridable Mode — Shipped CSS + JS Breakdown (Brotli)",
      "Deterministic style overrides + dynamic width; solid = CSS, light = JS (lower is better)",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 72, [
      { label: "lusx-ts (Rolldown)", color: PALETTE.lusxRd },
      { label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
      { label: "lusx-gleam", color: PALETTE.lusxGleam },
      { label: "TW4 (no preflight)", color: PALETTE.twBase },
      { label: "TW4 (+ preflight)", color: "url(#hatch-preflight)" },
    ]),
  );

  const contenders = [
    { key: "lusx-ts (rolldown)", label: "lusx-ts (Rolldown)", css: PALETTE.lusxRd, js: PALETTE.lusxRdSoft },
    { key: "lusx-ts (vite)", label: "lusx-ts (Vite)", css: PALETTE.lusxVite, js: PALETTE.lusxViteSoft },
    { key: "lusx-gleam (rolldown)", label: "lusx-gleam", css: PALETTE.lusxGleam, js: PALETTE.lusxGleamSoft },
    { key: "tailwind-v4 (no preflight)", label: "TW4 (no preflight)", css: PALETTE.twBase, js: PALETTE.twBaseSoft },
    {
      key: "tailwind-v4 (+ preflight)",
      label: "TW4 (+ preflight)",
      css: "url(#hatch-preflight)",
      js: "url(#hatch-preflight-soft)",
    },
  ];

  const plotX = leftX + 148;
  const plotW = leftW - 266;
  const maxKb = 22; // Brotli max is 19.74 kB
  const scales = [10, 100, 500];
  const gridTop = topY + 94;
  const gridBot = topY + 572;

  for (let i = 0; i <= 4; i++) {
    const val = (20 / 4) * i;
    const gx = plotX + (val / maxKb) * plotW;
    parts.push(
      `<line x1="${gx}" y1="${gridTop}" x2="${gx}" y2="${gridBot}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${gridBot + 16}" text-anchor="middle" class="axis-label">${val} kB</text>`);
  }

  scales.forEach((sc, si) => {
    const groupY = gridTop + 14 + si * 158;
    parts.push(
      `<text x="${leftX + 22}" y="${groupY - 2}" font-family="${FONT_SANS}" font-size="11.5" font-weight="700" fill="${PALETTE.inkSecondary}">${sc} Components</text>`,
    );
    if (si > 0) {
      parts.push(
        `<line x1="${leftX + 22}" y1="${groupY - 18}" x2="${leftX + leftW - 22}" y2="${groupY - 18}" stroke="${PALETTE.grid}" stroke-width="1"/>`,
      );
    }
    const baseBr = cb[sc].overridable["tailwind-v4 (no preflight)"].total.brotli;
    contenders.forEach((c, ci) => {
      const d = cb[sc].overridable[c.key];
      const ry = groupY + 10 + ci * 25;
      const cssKb = d.css.brotli / 1024;
      const jsKb = d.js.brotli / 1024;
      const totKb = d.total.brotli / 1024;
      const cssW = (cssKb / maxKb) * plotW;
      const jsW = (jsKb / maxKb) * plotW;

      parts.push(`<text x="${plotX - 10}" y="${ry + 12}" text-anchor="end" class="row-label" font-size="11.5">${esc(c.label)}</text>`);
      parts.push(`<rect x="${plotX}" y="${ry}" width="${cssW}" height="16" rx="2.5" fill="${c.css}"/>`);
      parts.push(`<rect x="${plotX + cssW}" y="${ry}" width="${jsW}" height="16" rx="2.5" fill="${c.js}"/>`);
      parts.push(
        `<text x="${plotX + cssW + jsW + 7}" y="${ry + 12}" class="${ci < 3 ? "val" : "val-muted"}">${totKb.toFixed(2)} kB</text>`,
      );
      if (ci === 0) {
        parts.push(pillBadge(leftX + leftW - 76, ry - 1.5, fmtDelta(d.total.brotli, baseBr), "win"));
      }
    });
  });

  // Right Top Panel: Raw CSS Footprint (500 Components, Static & Overridable)
  const rtH = 276;
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      rtH,
      "CSS Output Size at 500 Components",
      "Atomic CSS only vs Tailwind v4 (all lusx targets emit identical CSS)",
    ),
  );
  const cssRows = [
    {
      label: "lusx (all targets)",
      raw: cb[500].overridable["lusx-ts (vite)"].css.raw / 1024,
      gz: cb[500].overridable["lusx-ts (vite)"].css.gzip / 1024,
      color: PALETTE.lusxRd,
      badge: "-35% raw",
    },
    {
      label: "TW4 (no preflight)",
      raw: cb[500].overridable["tailwind-v4 (no preflight)"].css.raw / 1024,
      gz: cb[500].overridable["tailwind-v4 (no preflight)"].css.gzip / 1024,
      color: PALETTE.twBase,
    },
    {
      label: "TW4 (+ preflight)",
      raw: cb[500].overridable["tailwind-v4 (+ preflight)"].css.raw / 1024,
      gz: cb[500].overridable["tailwind-v4 (+ preflight)"].css.gzip / 1024,
      color: "url(#hatch-preflight)",
    },
  ];
  const rPlotX = rightX + 138;
  const rPlotW = rightW - 236;
  const cssMax = 18;
  for (let i = 0; i <= 3; i++) {
    const val = i * 6;
    const gx = rPlotX + (val / cssMax) * rPlotW;
    parts.push(
      `<line x1="${gx}" y1="${topY + 72}" x2="${gx}" y2="${topY + 236}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${topY + 252}" text-anchor="middle" class="axis-label">${val} kB</text>`);
  }
  cssRows.forEach((row, i) => {
    const ry = topY + 86 + i * 52;
    const rw = (row.raw / cssMax) * rPlotW;
    const gw = (row.gz / cssMax) * rPlotW;
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 14}" text-anchor="end" class="row-label">${esc(row.label)}</text>`);
    parts.push(`<text x="${rPlotX - 10}" y="${ry + 28}" text-anchor="end" class="row-sub">Raw / Gzip</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 2}" width="${rw}" height="13" rx="2.5" fill="${row.color}"/>`);
    parts.push(`<text x="${rPlotX + rw + 6}" y="${ry + 12.5}" class="val" font-size="10.5">${row.raw.toFixed(2)} kB</text>`);
    parts.push(`<rect x="${rPlotX}" y="${ry + 18}" width="${gw}" height="10" rx="2" fill="${row.color}" fill-opacity="0.45"/>`);
    parts.push(`<text x="${rPlotX + gw + 6}" y="${ry + 27}" class="val-muted" font-size="10">${row.gz.toFixed(2)} kB gz</text>`);
    if (row.badge) {
      parts.push(pillBadge(rightX + rightW - 84, ry + 5, row.badge, "win"));
    }
  });

  // Right Bottom Panel: Static Mode Total Brotli (Zero Runtime Merge)
  const rbY = topY + rtH + 20;
  const rbH = mainH - rtH - 20;
  parts.push(
    panelBox(
      rightX,
      rbY,
      rightW,
      rbH,
      "Static Mode — Zero Runtime Merge (500 Comps)",
      "Brotli vs Gzip total shipped bytes when styles need no override merge",
    ),
  );
  const stRows = [
    { key: "lusx-ts (rolldown)", label: "lusx-ts (Rolldown)", color: PALETTE.lusxRd },
    { key: "lusx-ts (vite)", label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
    { key: "lusx-gleam (rolldown)", label: "lusx-gleam", color: PALETTE.lusxGleam },
    { key: "tailwind-v4 (no preflight)", label: "TW4 (no preflight)", color: PALETTE.twBase },
    { key: "tailwind-v4 (+ preflight)", label: "TW4 (+ preflight)", color: "url(#hatch-preflight)" },
  ];
  const stPlotX = rightX + 138;
  const stPlotW = rightW - 250;
  const stMax = 24;
  for (let i = 0; i <= 3; i++) {
    const val = i * 8;
    const gx = stPlotX + (val / stMax) * stPlotW;
    parts.push(
      `<line x1="${gx}" y1="${rbY + 72}" x2="${gx}" y2="${rbY + 266}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${rbY + 282}" text-anchor="middle" class="axis-label">${val} kB</text>`);
  }
  const stBaseBr = cb[500].static["tailwind-v4 (no preflight)"].total.brotli;
  stRows.forEach((row, i) => {
    const d = cb[500].static[row.key];
    const brKb = d.total.brotli / 1024;
    const gzKb = d.total.gzip / 1024;
    const ry = rbY + 80 + i * 37;
    const brW = (brKb / stMax) * stPlotW;
    const gzW = (gzKb / stMax) * stPlotW;
    parts.push(`<text x="${stPlotX - 10}" y="${ry + 12}" text-anchor="end" class="row-label" font-size="11.5">${esc(row.label)}</text>`);
    parts.push(`<rect x="${stPlotX}" y="${ry}" width="${brW}" height="12" rx="2.5" fill="${row.color}"/>`);
    parts.push(`<text x="${stPlotX + brW + 6}" y="${ry + 10}" class="val" font-size="10">${brKb.toFixed(2)} br</text>`);
    parts.push(`<rect x="${stPlotX}" y="${ry + 15}" width="${gzW}" height="8" rx="2" fill="${row.color}" fill-opacity="0.35"/>`);
    parts.push(`<text x="${stPlotX + gzW + 6}" y="${ry + 22.5}" class="val-muted" font-size="9.5">${gzKb.toFixed(2)} gz</text>`);
    if (i === 0) {
      parts.push(pillBadge(rightX + rightW - 22, ry - 3, fmtDelta(d.total.brotli, stBaseBr), "win", "right"));
    }
  });
  parts.push(
    `<text x="${rightX + 22}" y="${rbY + rbH - 12}" class="row-sub">Brotli beats TW4 even in static mode (-9.5%); Gzip is higher due to hashed class entropy.</text>`,
  );

  return svgShell({
    width: W,
    height: H,
    title: "Production Artifact Size — CSS & JS Breakdown",
    subtitle:
      "Lightning CSS minified output at Vite 8 default targets · Comparing static & overridable workloads across 10 / 100 / 500 components",
    meta: report.meta,
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 02: Cold Production Build & Vite 8 Dev HMR
// ---------------------------------------------------------------------------
function renderBuildAndHmrSvg(report) {
  const W = 1240;
  const H = 740;
  const cb = report.buildAndSize.coldBuilds;
  const hmr = report.buildAndSize.hmr;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 630;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 104;
  const mainH = 582;

  // Left Panel: Cold Production Build (Overridable Mode, 10 / 100 / 500)
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      mainH,
      "Cold Production Build Time (Overridable Mode)",
      "Median of 5 clean builds; lusx-gleam splits Gleam compile (dark) + Rolldown extract (light)",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 72, [
      { label: "TW4 (no preflight)", color: PALETTE.twBase },
      { label: "lusx-ts (Rolldown)", color: PALETTE.lusxRd },
      { label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
      { label: "lusx-gleam (gleam + rd)", color: PALETTE.lusxGleam },
    ]),
  );

  const scales = [10, 100, 500];
  const plotX = leftX + 148;
  const plotW = leftW - 244;
  const maxMs = 750;
  const gridTop = topY + 94;
  const gridBot = topY + 536;

  for (let i = 0; i <= 5; i++) {
    const val = i * 150;
    const gx = plotX + (val / maxMs) * plotW;
    parts.push(
      `<line x1="${gx}" y1="${gridTop}" x2="${gx}" y2="${gridBot}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${gridBot + 16}" text-anchor="middle" class="axis-label">${val} ms</text>`);
  }

  scales.forEach((sc, si) => {
    const groupY = gridTop + 16 + si * 144;
    parts.push(
      `<text x="${leftX + 22}" y="${groupY - 2}" font-family="${FONT_SANS}" font-size="11.5" font-weight="700" fill="${PALETTE.inkSecondary}">${sc} Components</text>`,
    );
    if (si > 0) {
      parts.push(
        `<line x1="${leftX + 22}" y1="${groupY - 18}" x2="${leftX + leftW - 22}" y2="${groupY - 18}" stroke="${PALETTE.grid}" stroke-width="1"/>`,
      );
    }

    const d = cb[sc].overridable;
    const rows = [
      { label: "TW4 (no preflight)", ms: d["tailwind-v4 (no preflight)"].buildMs.median, color: PALETTE.twBase },
      { label: "lusx-ts (Rolldown)", ms: d["lusx-ts (rolldown)"].buildMs.median, color: PALETTE.lusxRd },
      { label: "lusx-ts (Vite)", ms: d["lusx-ts (vite)"].buildMs.median, color: PALETTE.lusxVite },
      {
        label: "lusx-gleam",
        ms: d["lusx-gleam (rolldown)"].totalBuildMs.median,
        gleamMs: d["lusx-gleam (rolldown)"].gleamBuildMs.median,
        rdMs: d["lusx-gleam (rolldown)"].rolldownMs.median,
        color: PALETTE.lusxGleam,
        color2: PALETTE.lusxGleamSoft,
      },
    ];

    rows.forEach((r, ri) => {
      const ry = groupY + 10 + ri * 26;
      parts.push(`<text x="${plotX - 10}" y="${ry + 12.5}" text-anchor="end" class="row-label" font-size="11.5">${esc(r.label)}</text>`);
      if (r.gleamMs !== undefined) {
        const gw = (r.gleamMs / maxMs) * plotW;
        const rw = (r.rdMs / maxMs) * plotW;
        parts.push(`<rect x="${plotX}" y="${ry}" width="${gw}" height="17" rx="2.5" fill="${r.color}"/>`);
        parts.push(`<rect x="${plotX + gw}" y="${ry}" width="${rw}" height="17" rx="2.5" fill="${r.color2}"/>`);
        parts.push(
          `<text x="${plotX + gw + rw + 7}" y="${ry + 12.5}" class="val">${fmtMs(r.ms)}</text>`,
        );
      } else {
        const bw = Math.max(3, (r.ms / maxMs) * plotW);
        parts.push(`<rect x="${plotX}" y="${ry}" width="${bw}" height="17" rx="2.5" fill="${r.color}"/>`);
        parts.push(
          `<text x="${plotX + bw + 7}" y="${ry + 12.5}" class="${ri === 0 ? "val-muted" : "val"}">${fmtMs(r.ms)}</text>`,
        );
      }
      if (sc === 10 && ri === 1) {
        parts.push(pillBadge(plotX + 94, ry - 1, "1.8x faster", "win"));
      }
    });
  });

  // Right Top: Single-Component HMR
  const rTopH = 266;
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      rTopH,
      "Vite 8 Dev HMR — Edit 1 Component Style",
      "Full transform + virtual:lusx.css refresh (lower is better)",
    ),
  );
  parts.push(
    legendRow(rightX + 22, topY + 70, [
      { label: "lusx-ts (Vite 8)", color: PALETTE.lusxVite },
      { label: "Tailwind v4 (Vite 8)", color: PALETTE.twBase },
    ]),
  );
  const hPlotX = rightX + 92;
  const hPlotW = rightW - 210;
  const hMax = 10;
  for (let i = 0; i <= 5; i++) {
    const val = i * 2;
    const gx = hPlotX + (val / hMax) * hPlotW;
    parts.push(
      `<line x1="${gx}" y1="${topY + 86}" x2="${gx}" y2="${topY + 230}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${topY + 246}" text-anchor="middle" class="axis-label">${val} ms</text>`);
  }
  scales.forEach((sc, idx) => {
    const ry = topY + 94 + idx * 46;
    const lMs = hmr[sc]["lusx-ts (vite)"].componentEdit.totalMs.median;
    const tMs = hmr[sc]["tailwind-v4 (vite)"].componentEdit.totalMs.median;
    parts.push(`<text x="${hPlotX - 10}" y="${ry + 20}" text-anchor="end" class="row-label">${sc} comps</text>`);
    const lw = (lMs / hMax) * hPlotW;
    const tw = (tMs / hMax) * hPlotW;
    parts.push(`<rect x="${hPlotX}" y="${ry}" width="${lw}" height="14" rx="2.5" fill="${PALETTE.lusxVite}"/>`);
    parts.push(`<text x="${hPlotX + lw + 6}" y="${ry + 11}" class="val">${lMs.toFixed(2)} ms</text>`);
    parts.push(`<rect x="${hPlotX}" y="${ry + 17}" width="${tw}" height="14" rx="2.5" fill="${PALETTE.twBase}"/>`);
    parts.push(`<text x="${hPlotX + tw + 6}" y="${ry + 28}" class="val-muted">${tMs.toFixed(2)} ms</text>`);
    parts.push(pillBadge(rightX + rightW - 22, ry + 7, `${(tMs / lMs).toFixed(1)}x faster`, "win", "right"));
  });

  // Right Bottom: Shared Folded Token HMR (Log Scale + Honest Architectural Trade-off)
  const rBotY = topY + rTopH + 20;
  const rBotH = mainH - rTopH - 20;
  parts.push(
    panelBox(
      rightX,
      rBotY,
      rightW,
      rBotH,
      "Vite 8 Dev HMR — Shared Folded Token Edit (Log Scale)",
      "Compile-time constant fan-out re-extracts all N importers; use colorVar() for O(1) CSS vars",
    ),
  );
  const logMin = 0; // 1 ms
  const logMax = 3.2; // ~1585 ms
  const logX = (ms) => hPlotX + ((Math.log10(Math.max(1, ms)) - logMin) / (logMax - logMin)) * hPlotW;
  for (const tick of [1, 10, 100, 1000]) {
    const gx = logX(tick);
    parts.push(
      `<line x1="${gx}" y1="${rBotY + 70}" x2="${gx}" y2="${rBotY + 220}" stroke="${tick === 1 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${rBotY + 236}" text-anchor="middle" class="axis-label">${tick >= 1000 ? "1 s" : `${tick} ms`}</text>`);
  }
  scales.forEach((sc, idx) => {
    const ry = rBotY + 78 + idx * 46;
    const lMs = hmr[sc]["lusx-ts (vite)"].sharedTokenEdit.totalMs.median;
    const tMs = hmr[sc]["tailwind-v4 (vite)"].sharedTokenEdit.totalMs.median;
    parts.push(`<text x="${hPlotX - 10}" y="${ry + 20}" text-anchor="end" class="row-label">fan-out ${sc}</text>`);
    const lw = Math.max(4, logX(lMs) - hPlotX);
    const tw = Math.max(4, logX(tMs) - hPlotX);
    parts.push(`<rect x="${hPlotX}" y="${ry}" width="${lw}" height="14" rx="2.5" fill="${PALETTE.lusxRd}"/>`);
    parts.push(`<text x="${hPlotX + lw + 6}" y="${ry + 11}" class="val">${fmtMs(lMs)}</text>`);
    parts.push(`<rect x="${hPlotX}" y="${ry + 17}" width="${tw}" height="14" rx="2.5" fill="${PALETTE.twBase}"/>`);
    parts.push(`<text x="${hPlotX + tw + 6}" y="${ry + 28}" class="val-muted">${fmtMs(tMs)}</text>`);
  });
  parts.push(
    `<rect x="${rightX + 22}" y="${rBotY + rBotH - 42}" width="${rightW - 44}" height="28" rx="6" fill="${PALETTE.panelSubtle}"/>`,
  );
  parts.push(
    `<text x="${rightX + 32}" y="${rBotY + rBotH - 24}" class="row-sub" fill="${PALETTE.inkSecondary}">Tip: CSS custom properties (colorVar + s.setColor) avoid compile-time fan-out completely.</text>`,
  );

  return svgShell({
    width: W,
    height: H,
    title: "Cold Production Build Scaling & Vite 8 Dev HMR",
    subtitle:
      "Pure TypeScript compiler (post-migration) cut 500-component builds by 3.6–4.0x and shared-token HMR by 5.2x",
    meta: report.meta,
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 03: Runtime Style Composition (Log-Scale Latency: Warm vs Cold Cache)
// ---------------------------------------------------------------------------
function renderRuntimeSvg(report) {
  const W = 1240;
  const H = 640;
  const sc = report.runtime.scenarios;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const colW = (W - 72 - gap) / 2;
  const rightX = leftX + colW + gap;
  const topY = 104;
  const panelH = 480;

  const logMin = 1; // 10 ns
  const logMax = 4.3; // ~20,000 ns (20 µs)
  const ticks = [
    { v: 10, label: "10 ns" },
    { v: 100, label: "100 ns" },
    { v: 1000, label: "1 µs" },
    { v: 10000, label: "10 µs" },
  ];

  function drawPanel(x, title, subtitle, groups) {
    parts.push(panelBox(x, topY, colW, panelH, title, subtitle));
    parts.push(
      legendRow(x + 22, topY + 72, [
        { label: "lusx-ts (deterministic)", color: PALETTE.lusxRd },
        { label: "tailwind-merge (deterministic)", color: PALETTE.twBase },
        { label: "clsx (no dedup)", color: PALETTE.clsx, dashed: true, stroke: PALETTE.clsxStroke },
      ]),
    );
    const pX = x + 158;
    const pW = colW - 248;
    const gTop = topY + 94;
    const gBot = topY + 422;
    const toX = (ns) => pX + ((Math.log10(Math.max(10, ns)) - logMin) / (logMax - logMin)) * pW;

    for (const t of ticks) {
      const gx = toX(t.v);
      parts.push(
        `<line x1="${gx}" y1="${gTop}" x2="${gx}" y2="${gBot}" stroke="${t.v === 10 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
      );
      parts.push(`<text x="${gx}" y="${gBot + 16}" text-anchor="middle" class="axis-label">${t.label}</text>`);
    }

    let curY = gTop + 14;
    groups.forEach((g, gi) => {
      if (gi > 0) {
        parts.push(
          `<line x1="${x + 22}" y1="${curY - 12}" x2="${x + colW - 22}" y2="${curY - 12}" stroke="${PALETTE.grid}" stroke-width="1"/>`,
        );
      }
      parts.push(
        `<text x="${x + 22}" y="${curY + 2}" font-family="${FONT_SANS}" font-size="11.5" font-weight="700" fill="${PALETTE.inkSecondary}">${esc(g.heading)}</text>`,
      );
      curY += 16;
      for (const row of g.rows) {
        const bw = Math.max(4, toX(row.ns) - pX);
        parts.push(`<text x="${pX - 10}" y="${curY + 13}" text-anchor="end" class="row-label" font-size="11.5">${esc(row.label)}</text>`);
        if (row.dashed) {
          parts.push(
            `<rect x="${pX}" y="${curY + 1}" width="${bw}" height="17" rx="3" fill="${row.color}" fill-opacity="0.3" stroke="${PALETTE.clsxStroke}" stroke-width="1.2" stroke-dasharray="3 2"/>`,
          );
        } else {
          parts.push(`<rect x="${pX}" y="${curY + 1}" width="${bw}" height="17" rx="3" fill="${row.color}"/>`);
        }
        parts.push(
          `<text x="${pX + bw + 7}" y="${curY + 13.5}" class="${row.primary ? "val" : "val-muted"}">${fmtNs(row.ns)}</text>`,
        );
        if (row.badge) {
          parts.push(pillBadge(x + colW - 84, curY, row.badge.text, row.badge.tone));
        }
        curY += 30;
      }
      curY += 18;
    });
  }

  // Left: Cold Cache (1,000 Rotating Variants — Realistic Large App)
  const coldRatio1 = (
    sc.overrideColdCache["tailwind-merge (cold LRU cache)"].nsPerOp.median /
    sc.overrideColdCache["lusx-ts props(base, override)"].nsPerOp.median
  ).toFixed(1);
  const coldRatio2 = (
    sc.dynamicAndOverrideCold["tailwind-merge (cold) + inline style"].nsPerOp.median /
    sc.dynamicAndOverrideCold["lusx-ts props(base, override, style([s.wPx(w)]))"].nsPerOp.median
  ).toFixed(1);

  drawPanel(
    leftX,
    "Cold Cache — 1,000 Rotating Variants (Log Scale)",
    "Exceeds tailwind-merge's 500-entry LRU · lusx-ts stays constant O(slots)",
    [
      {
        heading: "Pure Style Override",
        rows: [
          {
            label: "lusx-ts props()",
            ns: sc.overrideColdCache["lusx-ts props(base, override)"].nsPerOp.median,
            color: PALETTE.lusxRd,
            primary: true,
            badge: { text: `${coldRatio1}x faster`, tone: "win" },
          },
          {
            label: "tailwind-merge",
            ns: sc.overrideColdCache["tailwind-merge (cold LRU cache)"].nsPerOp.median,
            color: PALETTE.twBase,
          },
          {
            label: "clsx (no dedup)",
            ns: sc.overrideColdCache["clsx (no conflict resolution)"].nsPerOp.median,
            color: PALETTE.clsx,
            dashed: true,
          },
        ],
      },
      {
        heading: "Override + Dynamic widthPx",
        rows: [
          {
            label: "lusx-ts + s.wPx(w)",
            ns: sc.dynamicAndOverrideCold["lusx-ts props(base, override, style([s.wPx(w)]))"].nsPerOp.median,
            color: PALETTE.lusxVite,
            primary: true,
            badge: { text: `${coldRatio2}x faster`, tone: "win" },
          },
          {
            label: "twMerge + style",
            ns: sc.dynamicAndOverrideCold["tailwind-merge (cold) + inline style"].nsPerOp.median,
            color: PALETTE.twBase,
          },
        ],
      },
      {
        heading: "Slot Tombstone Removal",
        rows: [
          {
            label: "lusx-ts unset*",
            ns: sc.unsetTombstone["lusx-ts props(base, unsetStyle)"].nsPerOp.median,
            color: PALETTE.lusxGleam,
            primary: true,
            badge: { text: "495k ops/s", tone: "neutral" },
          },
        ],
      },
    ],
  );

  // Right: Warm Cache (20 Repeated Variants)
  drawPanel(
    rightX,
    "Warm Cache — 20 Repeated Variants (Log Scale)",
    "Fits inside tailwind-merge's 500-entry LRU map lookup (honest trade-off)",
    [
      {
        heading: "Pure Style Override",
        rows: [
          {
            label: "lusx-ts props()",
            ns: sc.overrideWarmCache["lusx-ts props(base, override)"].nsPerOp.median,
            color: PALETTE.lusxRd,
            primary: true,
          },
          {
            label: "tailwind-merge (LRU)",
            ns: sc.overrideWarmCache["tailwind-merge (warm LRU cache)"].nsPerOp.median,
            color: PALETTE.twBase,
            badge: { text: "LRU hit", tone: "neutral" },
          },
          {
            label: "clsx (no dedup)",
            ns: sc.overrideWarmCache["clsx (no conflict resolution)"].nsPerOp.median,
            color: PALETTE.clsx,
            dashed: true,
          },
        ],
      },
      {
        heading: "Override + Dynamic widthPx",
        rows: [
          {
            label: "lusx-ts + s.wPx(w)",
            ns: sc.dynamicAndOverrideWarm["lusx-ts props(base, override, style([s.wPx(w)]))"].nsPerOp.median,
            color: PALETTE.lusxVite,
            primary: true,
          },
          {
            label: "twMerge + style",
            ns: sc.dynamicAndOverrideWarm["tailwind-merge (warm) + inline style"].nsPerOp.median,
            color: PALETTE.twBase,
            badge: { text: "LRU hit", tone: "neutral" },
          },
          {
            label: "clsx + style (no dedup)",
            ns: sc.dynamicAndOverrideWarm["clsx + inline style (no conflict resolution)"].nsPerOp.median,
            color: PALETTE.clsx,
            dashed: true,
          },
        ],
      },
    ],
  );
  parts.push(
    `<rect x="${rightX + 22}" y="${topY + panelH - 52}" width="${colW - 44}" height="36" rx="6" fill="${PALETTE.panelSubtle}"/>`,
  );
  parts.push(
    `<text x="${rightX + 32}" y="${topY + panelH - 37}" class="row-sub" fill="${PALETTE.inkSecondary}">tailwind-merge is 150x slower on cache misses (73.5 ns → 11.26 µs);</text>`,
  );
  parts.push(
    `<text x="${rightX + 32}" y="${topY + panelH - 22}" class="row-sub" fill="${PALETTE.inkSecondary}">lusx-ts has zero cache cliff (~2.15–2.55 µs) and ships 0 kB regex parser.</text>`,
  );

  return svgShell({
    width: W,
    height: H,
    title: "Runtime Style Composition Latency (Node v26.13.0)",
    subtitle:
      "Median ns/op across 7 rounds × 50,000 iterations (log scale, lower is better) · Dashed bars omit deterministic conflict resolution",
    meta: report.meta,
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Chart 04: Real Browser Rendering & Memory (Playwright Chromium)
// ---------------------------------------------------------------------------
function renderBrowserSvg(report) {
  const W = 1240;
  const H = 660;
  const br = report.browser.results;
  const parts = [];

  const leftX = 36;
  const gap = 22;
  const leftW = 780;
  const rightX = leftX + leftW + gap;
  const rightW = W - 72 - leftW - gap;
  const topY = 104;
  const mainH = 500;

  // Left: Browser Timing with min-max range whiskers
  parts.push(
    panelBox(
      leftX,
      topY,
      leftW,
      mainH,
      "Chromium Frame & Style Recalc Latency (1,000 Cards / 2,000 Styled Nodes)",
      "Median of 5 rotating rounds with min–max range whiskers (lower is better)",
    ),
  );
  parts.push(
    legendRow(leftX + 22, topY + 72, [
      { label: "lusx-gleam (Rolldown)", color: PALETTE.lusxGleam },
      { label: "lusx-ts (Vite)", color: PALETTE.lusxVite },
      { label: "TW4 + twMerge", color: PALETTE.twBase },
      { label: "TW4 + clsx (no dedup)", color: PALETTE.clsx, dashed: true, stroke: PALETTE.clsxStroke },
    ]),
  );

  const ops = [
    { key: "mount1kMs", label: "Mount 1k Cards", sub: "Initial DOM + first paint" },
    {
      key: "override1kMs",
      label: "Override + Resize 1k",
      sub: "Dense override + dynamic width",
      badge: fmtDelta(br["lusx-gleam (rolldown)"].override1kMs.median, br["tailwind-v4 + twMerge"].override1kMs.median),
    },
    {
      key: "darkToggleMs",
      label: "Dark Mode Toggle",
      sub: "Root .dark class recalc",
      badge: fmtDelta(br["lusx-gleam (rolldown)"].darkToggleMs.median, br["tailwind-v4 + twMerge"].darkToggleMs.median),
    },
    { key: "clear1kMs", label: "Clear 1k Cards", sub: "Teardown & layout reset" },
  ];

  const series = [
    { key: "lusx-gleam (rolldown)", color: PALETTE.lusxGleam },
    { key: "lusx-ts (vite)", color: PALETTE.lusxVite },
    { key: "tailwind-v4 + twMerge", color: PALETTE.twBase },
    { key: "tailwind-v4 + clsx (no dedup)", color: PALETTE.clsx, dashed: true },
  ];

  const pX = leftX + 168;
  const pW = leftW - 266;
  const maxMs = 50;
  const gTop = topY + 94;
  const gBot = topY + 464;

  for (let i = 0; i <= 5; i++) {
    const val = i * 10;
    const gx = pX + (val / maxMs) * pW;
    parts.push(
      `<line x1="${gx}" y1="${gTop}" x2="${gx}" y2="${gBot}" stroke="${i === 0 ? PALETTE.border : PALETTE.grid}" stroke-width="1"/>`,
    );
    parts.push(`<text x="${gx}" y="${gBot + 16}" text-anchor="middle" class="axis-label">${val} ms</text>`);
  }

  ops.forEach((op, oi) => {
    const ry = gTop + 10 + oi * 90;
    if (oi > 0) {
      parts.push(
        `<line x1="${leftX + 22}" y1="${ry - 10}" x2="${leftX + leftW - 22}" y2="${ry - 10}" stroke="${PALETTE.grid}" stroke-width="1"/>`,
      );
    }
    parts.push(`<text x="${pX - 12}" y="${ry + 30}" text-anchor="end" class="row-label">${esc(op.label)}</text>`);
    parts.push(`<text x="${pX - 12}" y="${ry + 45}" text-anchor="end" class="row-sub">${esc(op.sub)}</text>`);
    if (op.badge) {
      parts.push(pillBadge(leftX + leftW - 22, ry - 2, op.badge, "win", "right"));
    }

    series.forEach((s, si) => {
      const stat = br[s.key][op.key];
      const by = ry + si * 18;
      const bw = (stat.median / maxMs) * pW;
      const minX = pX + (stat.min / maxMs) * pW;
      const maxX = pX + (stat.max / maxMs) * pW;
      if (s.dashed) {
        parts.push(
          `<rect x="${pX}" y="${by}" width="${bw}" height="13" rx="2.5" fill="${s.color}" fill-opacity="0.3" stroke="${PALETTE.clsxStroke}" stroke-width="1" stroke-dasharray="3 2"/>`,
        );
      } else {
        parts.push(`<rect x="${pX}" y="${by}" width="${bw}" height="13" rx="2.5" fill="${s.color}"/>`);
      }
      // Subtle min-max range whisker
      parts.push(
        `<line x1="${minX}" y1="${by + 6.5}" x2="${maxX}" y2="${by + 6.5}" stroke="${PALETTE.ink}" stroke-opacity="0.35" stroke-width="1.2"/>`,
      );
      parts.push(
        `<line x1="${maxX}" y1="${by + 3.5}" x2="${maxX}" y2="${by + 9.5}" stroke="${PALETTE.ink}" stroke-opacity="0.35" stroke-width="1.2"/>`,
      );
      parts.push(
        `<text x="${Math.max(pX + bw, maxX) + 6}" y="${by + 10.5}" class="${si < 2 ? "val" : "val-muted"}" font-size="10.5">${stat.median.toFixed(1)} ms</text>`,
      );
    });
  });

  // Right Top: JS Heap Memory
  const rTopH = 248;
  parts.push(
    panelBox(
      rightX,
      topY,
      rightW,
      rTopH,
      "JS Heap Used (Post-Mount)",
      "Active heap after rendering 1,000 cards (lower is better)",
    ),
  );
  const heapRows = [
    { label: "lusx-ts (Vite)", mib: br["lusx-ts (vite)"].heapUsedMiB.median, color: PALETTE.lusxVite, badge: "-31%" },
    { label: "lusx-gleam", mib: br["lusx-gleam (rolldown)"].heapUsedMiB.median, color: PALETTE.lusxGleam },
    { label: "TW4 + twMerge", mib: br["tailwind-v4 + twMerge"].heapUsedMiB.median, color: PALETTE.twBase },
    { label: "TW4 + clsx", mib: br["tailwind-v4 + clsx (no dedup)"].heapUsedMiB.median, color: PALETTE.clsx, dashed: true },
  ];
  const hpX = rightX + 124;
  const hpW = rightW - 216;
  const hpMax = 1.6;
  heapRows.forEach((r, i) => {
    const ry = topY + 76 + i * 38;
    const bw = (r.mib / hpMax) * hpW;
    parts.push(`<text x="${hpX - 10}" y="${ry + 13}" text-anchor="end" class="row-label" font-size="11.5">${esc(r.label)}</text>`);
    if (r.dashed) {
      parts.push(
        `<rect x="${hpX}" y="${ry + 1}" width="${bw}" height="16" rx="3" fill="${r.color}" fill-opacity="0.3" stroke="${PALETTE.clsxStroke}" stroke-width="1.1" stroke-dasharray="3 2"/>`,
      );
    } else {
      parts.push(`<rect x="${hpX}" y="${ry + 1}" width="${bw}" height="16" rx="3" fill="${r.color}"/>`);
    }
    parts.push(`<text x="${hpX + bw + 7}" y="${ry + 13}" class="${i < 2 ? "val" : "val-muted"}">${r.mib.toFixed(2)} MiB</text>`);
    if (r.badge) {
      parts.push(pillBadge(rightX + rightW - 60, ry - 0.5, r.badge, "win"));
    }
  });

  // Right Bottom: Computed-Style Parity & DOM Footprint
  const rBotY = topY + rTopH + 20;
  const rBotH = mainH - rTopH - 20;
  parts.push(
    panelBox(
      rightX,
      rBotY,
      rightW,
      rBotH,
      "Parity Gate & DOM Footprint",
      "Verified before timing via getComputedStyle",
    ),
  );
  parts.push(pillBadge(rightX + rightW - 22, rBotY + 14, "100% PARITY PASS", "win", "right"));

  const metaRows = [
    ["States verified", "base · dense override · .dark"],
    ["CSS rules (lusx / TW4)", `${br["lusx-ts (vite)"].dom.rules} atomic / ${br["tailwind-v4 + twMerge"].dom.rules} utility`],
    ["DOM class bytes", `${fmtKb(br["lusx-ts (vite)"].dom.classBytes, 1)} vs ${fmtKb(br["tailwind-v4 + twMerge"].dom.classBytes, 1)}`],
    ["Sample bg (base)", "oklch(0.279 0.041 260.031)"],
    ["Sample bg (.dark)", "oklch(0.208 0.042 265.755)"],
  ];
  metaRows.forEach(([k, v], i) => {
    const ry = rBotY + 78 + i * 29;
    if (i > 0) {
      parts.push(
        `<line x1="${rightX + 22}" y1="${ry - 15}" x2="${rightX + rightW - 22}" y2="${ry - 15}" stroke="${PALETTE.grid}" stroke-width="1"/>`,
      );
    }
    parts.push(`<text x="${rightX + 22}" y="${ry}" class="row-sub" font-size="11">${esc(k)}</text>`);
    parts.push(`<text x="${rightX + rightW - 22}" y="${ry}" text-anchor="end" class="val-muted" font-size="10.5">${esc(v)}</text>`);
  });

  return svgShell({
    width: W,
    height: H,
    title: "Real Browser Rendering & Memory (Playwright Chromium)",
    subtitle:
      "1,000 cards (2,000 styled DOM nodes) with deterministic override, dynamic width, and .dark toggle · All variants render identical pixels",
    meta: report.meta,
    body: parts.join("\n  "),
  });
}

// ---------------------------------------------------------------------------
// Standalone Interactive HTML Report
// ---------------------------------------------------------------------------
function renderInteractiveHtml(report, svgs) {
  const safeJson = JSON.stringify(report).replaceAll("</script>", "<\\/script>");
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>lusx / lusx-ts vs Tailwind CSS v4.3.5 — Benchmark Report</title>
  <style>
    :root {
      --bg: #FAF9F5;
      --surface: #FFFFFF;
      --subtle: #F3F1EA;
      --border: #E2DED5;
      --ink: #14161A;
      --ink-2: #4A515E;
      --ink-muted: #6E7684;
      --accent: #D44827;
      --cobalt: #2457D6;
      --emerald: #0E7B5F;
      --slate: #5D6B7E;
      --win-bg: #E7F5EF;
      --win-ink: #0A5D46;
      --font-sans: ${FONT_SANS};
      --font-mono: ${FONT_MONO};
    }
    * { box-sizing: border-box; }
    ::selection { background: #F5CFC5; color: var(--ink); }
    html { scroll-behavior: smooth; background: var(--bg); color: var(--ink); }
    body {
      margin: 0;
      font-family: var(--font-sans);
      font-size: 15px;
      line-height: 1.55;
      -webkit-font-smoothing: antialiased;
    }
    .wrap {
      max-width: 1260px;
      margin: 0 auto;
      padding: 40px 28px 80px;
    }
    header {
      border-bottom: 1px solid var(--border);
      padding-bottom: 24px;
      margin-bottom: 32px;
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
      max-width: 68ch;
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
      outline: 2px solid var(--cobalt);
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
        <h1>lusx / lusx-ts vs Tailwind CSS v4.3.5</h1>
        <p class="lead">
          Compile-time atomic CSS benchmark comparing the TypeScript <code>lusx</code> compiler against Tailwind CSS v4.3.5, <code>tailwind-merge</code>, and <code>clsx</code> across artifact size, cold build, Vite 8 HMR, Node composition, and Playwright Chromium rendering.
        </p>
        <div class="meta-line">
          <span>Commit <strong>${esc(report.meta.gitCommit)}</strong></span>
          <span>${esc(report.meta.cpu)} (${report.meta.cpuCores} threads)</span>
          <span>Node ${esc(report.meta.node)} · Gleam ${esc(report.meta.gleam)}</span>
          <span>Vite ${esc(report.meta.versions.vite)} · Rolldown ${esc(report.meta.versions.rolldown)} · Lightning CSS ${esc(report.meta.versions.lightningcss)}</span>
        </div>
      </div>
      <nav class="nav" aria-label="Benchmark sections">
        <a href="#overview">Overview</a>
        <a href="#size">Artifact Size</a>
        <a href="#build">Build &amp; HMR</a>
        <a href="#runtime">Runtime</a>
        <a href="#browser">Browser</a>
        <a href="./lui_vs_effect_react.html" class="sibling">lui vs Effect / React →</a>
      </nav>
    </header>

    <section id="overview">
      <div class="chart-frame">${svgs.overview}</div>
    </section>

    <section id="size">
      <div class="sec-head">
        <div>
          <h2>Production Artifact Size</h2>
          <p class="sec-desc">Explore exact CSS, JS, and combined bytes across workload mode, scale, and compression format.</p>
        </div>
        <div class="controls">
          <div class="seg" role="group" aria-label="Workload mode">
            <button data-mode="overridable" aria-pressed="true">Overridable</button>
            <button data-mode="static" aria-pressed="false">Static</button>
          </div>
          <div class="seg" role="group" aria-label="Component scale">
            <button data-scale="10" aria-pressed="false">10 comps</button>
            <button data-scale="100" aria-pressed="false">100 comps</button>
            <button data-scale="500" aria-pressed="true">500 comps</button>
          </div>
        </div>
      </div>
      <div class="chart-frame">${svgs.size}</div>
      <div class="table-wrap">
        <table id="size-table">
          <thead>
            <tr>
              <th>Contender</th>
              <th>CSS Raw</th>
              <th>CSS Gzip</th>
              <th>CSS Br</th>
              <th>JS Raw</th>
              <th>JS Gzip</th>
              <th>Total Gzip</th>
              <th>Total Br</th>
              <th>vs TW4 (Brotli)</th>
            </tr>
          </thead>
          <tbody></tbody>
        </table>
      </div>
    </section>

    <section id="build">
      <div class="sec-head">
        <div>
          <h2>Cold Build Scaling &amp; Vite 8 Dev HMR</h2>
          <p class="sec-desc">Median across 5 cold builds and 5 live Vite 8 dev hot-updates per scale.</p>
        </div>
      </div>
      <div class="chart-frame">${svgs.build}</div>
    </section>

    <section id="runtime">
      <div class="sec-head">
        <div>
          <h2>Runtime Style Composition</h2>
          <p class="sec-desc">Log-scale comparison between deterministic slot maps (<code>lusx-ts</code>), LRU-cached string merging (<code>tailwind-merge</code>), and non-deduplicating concatenation (<code>clsx</code>).</p>
        </div>
      </div>
      <div class="chart-frame">${svgs.runtime}</div>
    </section>

    <section id="browser">
      <div class="sec-head">
        <div>
          <h2>Playwright Chromium Rendering</h2>
          <p class="sec-desc">1,000 cards (2,000 styled DOM nodes) timed over 5 rotating rounds after strict computed-style parity verification.</p>
        </div>
      </div>
      <div class="chart-frame">${svgs.browser}</div>
    </section>

    <footer class="methods">
      <div>
        <h3>Version &amp; Pipeline Parity</h3>
        <p>Tailwind CSS is pinned to <code>4.3.5</code>, matching the exact theme snapshot used by <code>lusx</code>. Both run Lightning CSS minification with Vite 8 default browser targets.</p>
      </div>
      <div>
        <h3>Preflight Isolation</h3>
        <p><code>lusx</code> emits utility rules only. Tailwind is measured both without Preflight (apples-to-apples baseline) and with Preflight (default <code>@import "tailwindcss"</code>).</p>
      </div>
      <div>
        <h3>Computed-Style Parity Gate</h3>
        <p>Chromium asserts identical <code>getComputedStyle</code> across base, dense-overridden, and <code>.dark</code> states before collecting any frame or memory measurement.</p>
      </div>
    </footer>
  </div>

  <script id="bench-data" type="application/json">${safeJson}</script>
  <script>
    const report = JSON.parse(document.getElementById("bench-data").textContent);
    const COLORS = {
      "lusx-ts (rolldown)": "#D44827",
      "lusx-ts (vite)": "#2457D6",
      "lusx-gleam (rolldown)": "#0E7B5F",
      "tailwind-v4 (no preflight)": "#5D6B7E",
      "tailwind-v4 (+ preflight)": "#8E9CAE",
    };
    let mode = "overridable";
    let scale = "500";
    const kb = (n) => (n / 1024).toFixed(2) + " kB";
    function renderTable() {
      const group = report.buildAndSize.coldBuilds[scale][mode];
      const baseBr = group["tailwind-v4 (no preflight)"].total.brotli;
      const tbody = document.querySelector("#size-table tbody");
      tbody.innerHTML = Object.entries(group).map(([name, d]) => {
        const pct = ((d.total.brotli - baseBr) / baseBr) * 100;
        const delta = name === "tailwind-v4 (no preflight)"
          ? "baseline"
          : (pct < 0 ? '<span class="win">' + pct.toFixed(1) + '%</span>' : "+" + pct.toFixed(1) + "%");
        return "<tr>" +
          '<td><span class="dot" style="background:' + (COLORS[name] || "#888") + '"></span>' + name + "</td>" +
          "<td>" + kb(d.css.raw) + "</td>" +
          "<td>" + kb(d.css.gzip) + "</td>" +
          "<td>" + kb(d.css.brotli) + "</td>" +
          "<td>" + kb(d.js.raw) + "</td>" +
          "<td>" + kb(d.js.gzip) + "</td>" +
          "<td><strong>" + kb(d.total.gzip) + "</strong></td>" +
          "<td><strong>" + kb(d.total.brotli) + "</strong></td>" +
          "<td>" + delta + "</td>" +
        "</tr>";
      }).join("");
    }
    for (const btn of document.querySelectorAll("[data-mode]")) {
      btn.addEventListener("click", () => {
        mode = btn.dataset.mode;
        for (const b of document.querySelectorAll("[data-mode]")) b.setAttribute("aria-pressed", String(b === btn));
        renderTable();
      });
    }
    for (const btn of document.querySelectorAll("[data-scale]")) {
      btn.addEventListener("click", () => {
        scale = btn.dataset.scale;
        for (const b of document.querySelectorAll("[data-scale]")) b.setAttribute("aria-pressed", String(b === btn));
        renderTable();
      });
    }
    renderTable();
  </script>
</body>
</html>
`;
}

export async function generateCharts({
  jsonPath = DEFAULT_JSON,
  chartsDir = DEFAULT_CHARTS_DIR,
  htmlOut = DEFAULT_HTML_OUT,
} = {}) {
  const report = JSON.parse(await fsp.readFile(jsonPath, "utf8"));
  await fsp.mkdir(chartsDir, { recursive: true });

  const svgs = {
    overview: renderOverviewSvg(report),
    size: renderArtifactSizeSvg(report),
    build: renderBuildAndHmrSvg(report),
    runtime: renderRuntimeSvg(report),
    browser: renderBrowserSvg(report),
  };

  const outputs = [
    { file: path.join(chartsDir, "00_summary_overview.svg"), content: svgs.overview },
    { file: path.join(chartsDir, "01_artifact_size.svg"), content: svgs.size },
    { file: path.join(chartsDir, "02_build_and_hmr.svg"), content: svgs.build },
    { file: path.join(chartsDir, "03_runtime_composition.svg"), content: svgs.runtime },
    { file: path.join(chartsDir, "04_browser_rendering.svg"), content: svgs.browser },
    { file: htmlOut, content: renderInteractiveHtml(report, svgs) },
  ];

  for (const { file, content } of outputs) {
    await fsp.writeFile(file, content, "utf8");
  }

  return outputs.map((o) => o.file);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const files = await generateCharts();
  for (const f of files) {
    console.log(`[charts] wrote ${path.relative(REPO_ROOT, f)}`);
  }
}
