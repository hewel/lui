import { colorVar, lenVar, style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";

// Gleam / lui-website semantic CSS custom property tokens
export const bgPage = colorVar("--ex-bg");
export const bgCard = colorVar("--ex-card");
export const bgSubtle = colorVar("--ex-subtle");
export const bgChip = colorVar("--ex-chip");
export const fgPrimary = colorVar("--ex-fg");
export const fgMuted = colorVar("--ex-muted");
export const borderColor = colorVar("--ex-border");
export const accentBrand = colorVar("--ex-accent");
export const accentInk = colorVar("--ex-accent-ink");
export const accentHover = colorVar("--ex-accent-hover");
export const radiusCard = lenVar("--ex-radius");

/** Underwater Blue + Faff Pink dark theme (from lui-website). */
export const darkTheme = style([
  s.setColor(bgPage, c.hex("#292d3e")),
  s.setColor(bgCard, c.hex("#31364a")),
  s.setColor(bgSubtle, c.hex("#1f2332")),
  s.setColor(bgChip, c.hex("#141824")),
  s.setColor(fgPrimary, c.hex("#f4f2ff")),
  s.setColor(fgMuted, c.hex("#cbd0ea")),
  s.setColor(borderColor, c.hex("#4a516c")),
  s.setColor(accentBrand, c.hex("#ffaff3")),
  s.setColor(accentInk, c.hex("#151515")),
  s.setColor(accentHover, c.hex("#ffddfa")),
  s.setLenPx(radiusCard, 24),
]);

/** Aged Yellow + Aubergine light theme (from lui-website). */
export const lightTheme = style([
  s.setColor(bgPage, c.hex("#fffbe8")),
  s.setColor(bgCard, c.hex("#fefefc")),
  s.setColor(bgSubtle, c.hex("#f4ebd0")),
  s.setColor(bgChip, c.hex("#fffbe8")),
  s.setColor(fgPrimary, c.hex("#151515")),
  s.setColor(fgMuted, c.hex("#584355")),
  s.setColor(borderColor, c.hex("#d8ceb8")),
  s.setColor(accentBrand, c.hex("#584355")),
  s.setColor(accentInk, c.hex("#fefefc")),
  s.setColor(accentHover, c.hex("#6d5369")),
  s.setLenPx(radiusCard, 24),
]);
