// Atomic CSS declarations, conditions, theme variable setters, and `unset*`
// tombstones for `lusx-ts` (TypeScript).
// GENERATED FROM `packages/lusx/spec/lusx-catalog.json` + `tailwind-tokens.json` — DO NOT EDIT BY HAND.
import { toList } from "../../../lusx/build/dev/javascript/lusx/gleam.mjs";
import * as $gs from "../../../lusx/build/dev/javascript/lusx/lusx/s.mjs";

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

export {
  block,
  inline_block as inlineBlock,
  inline,
  flex,
  inline_flex as inlineFlex,
  grid,
  inline_grid as inlineGrid,
  contents,
  hidden,
  box_border as boxBorder,
  box_content as boxContent,
  flex_row as flexRow,
  flex_row_reverse as flexRowReverse,
  flex_col as flexCol,
  flex_col_reverse as flexColReverse,
  flex_wrap as flexWrap,
  flex_nowrap as flexNowrap,
  flex_1 as flex1,
  flex_auto as flexAuto,
  flex_none as flexNone,
  grow,
  grow_0 as grow0,
  shrink,
  shrink_0 as shrink0,
  items_start as itemsStart,
  items_center as itemsCenter,
  items_end as itemsEnd,
  items_stretch as itemsStretch,
  items_baseline as itemsBaseline,
  self_auto as selfAuto,
  self_start as selfStart,
  self_center as selfCenter,
  self_end as selfEnd,
  self_stretch as selfStretch,
  justify_start as justifyStart,
  justify_center as justifyCenter,
  justify_end as justifyEnd,
  justify_between as justifyBetween,
  justify_around as justifyAround,
  justify_evenly as justifyEvenly,
  relative,
  absolute,
  fixed,
  sticky,
  m_auto as mAuto,
  mx_auto as mxAuto,
  ml_auto as mlAuto,
  mr_auto as mrAuto,
  w_full as wFull,
  w_screen as wScreen,
  w_auto as wAuto,
  w_fit as wFit,
  w_min as wMin,
  w_max as wMax,
  h_full as hFull,
  h_screen as hScreen,
  h_dvh as hDvh,
  h_auto as hAuto,
  h_fit as hFit,
  max_w_md as maxWMd,
  max_w_lg as maxWLg,
  max_w_xl as maxWXl,
  max_w_full as maxWFull,
  text_xs as textXs,
  text_sm as textSm,
  text_base as textBase,
  text_lg as textLg,
  text_xl as textXl,
  text_2xl as text2xl,
  text_3xl as text3xl,
  leading_none as leadingNone,
  leading_tight as leadingTight,
  leading_normal as leadingNormal,
  leading_relaxed as leadingRelaxed,
  font_normal as fontNormal,
  font_medium as fontMedium,
  font_semibold as fontSemibold,
  font_bold as fontBold,
  text_left as textLeft,
  text_center as textCenter,
  text_right as textRight,
  text_justify as textJustify,
  underline,
  no_underline as noUnderline,
  tracking_tight as trackingTight,
  tracking_normal as trackingNormal,
  tracking_wide as trackingWide,
  truncate,
  border,
  border_0 as border0,
  border_2 as border2,
  border_4 as border4,
  border_t as borderT,
  border_r as borderR,
  border_b as borderB,
  border_l as borderL,
  rounded_none as roundedNone,
  rounded_sm as roundedSm,
  rounded,
  rounded_md as roundedMd,
  rounded_lg as roundedLg,
  rounded_xl as roundedXl,
  rounded_2xl as rounded2xl,
  rounded_full as roundedFull,
  shadow_none as shadowNone,
  shadow_sm as shadowSm,
  shadow,
  shadow_md as shadowMd,
  shadow_lg as shadowLg,
  shadow_xl as shadowXl,
  overflow_hidden as overflowHidden,
  overflow_auto as overflowAuto,
  overflow_scroll as overflowScroll,
  overflow_visible as overflowVisible,
  overflow_x_auto as overflowXAuto,
  overflow_y_auto as overflowYAuto,
  cursor_pointer as cursorPointer,
  cursor_default as cursorDefault,
  cursor_not_allowed as cursorNotAllowed,
  select_none as selectNone,
  pointer_events_none as pointerEventsNone,
  pointer_events_auto as pointerEventsAuto,
  transition,
  transition_colors as transitionColors,
  unset_p as unsetP,
  unset_px as unsetPx,
  unset_py as unsetPy,
  unset_pt as unsetPt,
  unset_pr as unsetPr,
  unset_pb as unsetPb,
  unset_pl as unsetPl,
  unset_m as unsetM,
  unset_mx as unsetMx,
  unset_my as unsetMy,
  unset_mt as unsetMt,
  unset_mr as unsetMr,
  unset_mb as unsetMb,
  unset_ml as unsetMl,
  unset_w as unsetW,
  unset_h as unsetH,
  unset_bg as unsetBg,
  unset_color as unsetColor,
  unset_border as unsetBorder,
  unset_rounded as unsetRounded,
  unset_shadow as unsetShadow,
} from "../../../lusx/build/dev/javascript/lusx/lusx/s.mjs";

export function gridCols(n) {
  assertFiniteInt(n, "gridCols");
  return $gs.grid_cols(n);
}

export function gridRows(n) {
  assertFiniteInt(n, "gridRows");
  return $gs.grid_rows(n);
}

export function colSpan(n) {
  assertFiniteInt(n, "colSpan");
  return $gs.col_span(n);
}

export function rowSpan(n) {
  assertFiniteInt(n, "rowSpan");
  return $gs.row_span(n);
}

export function inset(n) {
  assertFiniteInt(n, "inset");
  return $gs.inset(n);
}

export function insetX(n) {
  assertFiniteInt(n, "insetX");
  return $gs.inset_x(n);
}

export function insetY(n) {
  assertFiniteInt(n, "insetY");
  return $gs.inset_y(n);
}

export function top(n) {
  assertFiniteInt(n, "top");
  return $gs.top(n);
}

export function right(n) {
  assertFiniteInt(n, "right");
  return $gs.right(n);
}

export function bottom(n) {
  assertFiniteInt(n, "bottom");
  return $gs.bottom(n);
}

export function left(n) {
  assertFiniteInt(n, "left");
  return $gs.left(n);
}

export function topPx(n) {
  assertFiniteInt(n, "topPx");
  return $gs.top_px(n);
}

export function rightPx(n) {
  assertFiniteInt(n, "rightPx");
  return $gs.right_px(n);
}

export function bottomPx(n) {
  assertFiniteInt(n, "bottomPx");
  return $gs.bottom_px(n);
}

export function leftPx(n) {
  assertFiniteInt(n, "leftPx");
  return $gs.left_px(n);
}

export function z(n) {
  assertFiniteInt(n, "z");
  return $gs.z(n);
}

export function p(n) {
  assertFiniteInt(n, "p");
  return $gs.p(n);
}

export function px(n) {
  assertFiniteInt(n, "px");
  return $gs.px(n);
}

export function py(n) {
  assertFiniteInt(n, "py");
  return $gs.py(n);
}

export function pt(n) {
  assertFiniteInt(n, "pt");
  return $gs.pt(n);
}

export function pr(n) {
  assertFiniteInt(n, "pr");
  return $gs.pr(n);
}

export function pb(n) {
  assertFiniteInt(n, "pb");
  return $gs.pb(n);
}

export function pl(n) {
  assertFiniteInt(n, "pl");
  return $gs.pl(n);
}

export function pPx(n) {
  assertFiniteInt(n, "pPx");
  return $gs.p_px(n);
}

export function pxPx(n) {
  assertFiniteInt(n, "pxPx");
  return $gs.px_px(n);
}

export function pyPx(n) {
  assertFiniteInt(n, "pyPx");
  return $gs.py_px(n);
}

export function ptPx(n) {
  assertFiniteInt(n, "ptPx");
  return $gs.pt_px(n);
}

export function prPx(n) {
  assertFiniteInt(n, "prPx");
  return $gs.pr_px(n);
}

export function pbPx(n) {
  assertFiniteInt(n, "pbPx");
  return $gs.pb_px(n);
}

export function plPx(n) {
  assertFiniteInt(n, "plPx");
  return $gs.pl_px(n);
}

export function pRem(n) {
  assertFiniteNum(n, "pRem");
  return $gs.p_rem(n);
}

export function pRaw(raw) {
  return $gs.p_raw(raw);
}

export function m(n) {
  assertFiniteInt(n, "m");
  return $gs.m(n);
}

export function mx(n) {
  assertFiniteInt(n, "mx");
  return $gs.mx(n);
}

export function my(n) {
  assertFiniteInt(n, "my");
  return $gs.my(n);
}

export function mt(n) {
  assertFiniteInt(n, "mt");
  return $gs.mt(n);
}

export function mr(n) {
  assertFiniteInt(n, "mr");
  return $gs.mr(n);
}

export function mb(n) {
  assertFiniteInt(n, "mb");
  return $gs.mb(n);
}

export function ml(n) {
  assertFiniteInt(n, "ml");
  return $gs.ml(n);
}

export function mPx(n) {
  assertFiniteInt(n, "mPx");
  return $gs.m_px(n);
}

export function mtPx(n) {
  assertFiniteInt(n, "mtPx");
  return $gs.mt_px(n);
}

export function mrPx(n) {
  assertFiniteInt(n, "mrPx");
  return $gs.mr_px(n);
}

export function mbPx(n) {
  assertFiniteInt(n, "mbPx");
  return $gs.mb_px(n);
}

export function mlPx(n) {
  assertFiniteInt(n, "mlPx");
  return $gs.ml_px(n);
}

export function gap(n) {
  assertFiniteInt(n, "gap");
  return $gs.gap(n);
}

export function gapX(n) {
  assertFiniteInt(n, "gapX");
  return $gs.gap_x(n);
}

export function gapY(n) {
  assertFiniteInt(n, "gapY");
  return $gs.gap_y(n);
}

export function gapPx(n) {
  assertFiniteInt(n, "gapPx");
  return $gs.gap_px(n);
}

export function w(n) {
  assertFiniteInt(n, "w");
  return $gs.w(n);
}

export function h(n) {
  assertFiniteInt(n, "h");
  return $gs.h(n);
}

export function size(n) {
  assertFiniteInt(n, "size");
  return $gs.size(n);
}

export function wPx(n) {
  assertFiniteInt(n, "wPx");
  return $gs.w_px(n);
}

export function hPx(n) {
  assertFiniteInt(n, "hPx");
  return $gs.h_px(n);
}

export function wRem(n) {
  assertFiniteNum(n, "wRem");
  return $gs.w_rem(n);
}

export function hRem(n) {
  assertFiniteNum(n, "hRem");
  return $gs.h_rem(n);
}

export function wPct(n) {
  assertFiniteNum(n, "wPct");
  return $gs.w_pct(n);
}

export function hPct(n) {
  assertFiniteNum(n, "hPct");
  return $gs.h_pct(n);
}

export function wFrac(num, den) {
  assertFiniteInt(num, "wFrac");
  assertFiniteInt(den, "wFrac");
  return $gs.w_frac(num, den);
}

export function hFrac(num, den) {
  assertFiniteInt(num, "hFrac");
  assertFiniteInt(den, "hFrac");
  return $gs.h_frac(num, den);
}

export function wRaw(raw) {
  return $gs.w_raw(raw);
}

export function hRaw(raw) {
  return $gs.h_raw(raw);
}

export function wVar(token) {
  return $gs.w_var(token);
}

export function hVar(token) {
  return $gs.h_var(token);
}

export function minW(n) {
  assertFiniteInt(n, "minW");
  return $gs.min_w(n);
}

export function minH(n) {
  assertFiniteInt(n, "minH");
  return $gs.min_h(n);
}

export function maxW(n) {
  assertFiniteInt(n, "maxW");
  return $gs.max_w(n);
}

export function maxH(n) {
  assertFiniteInt(n, "maxH");
  return $gs.max_h(n);
}

export function maxWPx(n) {
  assertFiniteInt(n, "maxWPx");
  return $gs.max_w_px(n);
}

export function color(val) {
  return $gs.color(val);
}

export function textPx(n) {
  assertFiniteInt(n, "textPx");
  return $gs.text_px(n);
}

export function bg(val) {
  return $gs.bg(val);
}

export function borderColor(val) {
  return $gs.border_color(val);
}

export function borderW(px) {
  assertFiniteInt(px, "borderW");
  return $gs.border_w(px);
}

export function roundedPx(n) {
  assertFiniteInt(n, "roundedPx");
  return $gs.rounded_px(n);
}

export function roundedVar(token) {
  return $gs.rounded_var(token);
}

export function roundedTlPx(n) {
  assertFiniteInt(n, "roundedTlPx");
  return $gs.rounded_tl_px(n);
}

export function roundedTrPx(n) {
  assertFiniteInt(n, "roundedTrPx");
  return $gs.rounded_tr_px(n);
}

export function roundedBrPx(n) {
  assertFiniteInt(n, "roundedBrPx");
  return $gs.rounded_br_px(n);
}

export function roundedBlPx(n) {
  assertFiniteInt(n, "roundedBlPx");
  return $gs.rounded_bl_px(n);
}

export function opacity(n) {
  assertFiniteInt(n, "opacity");
  return $gs.opacity(n);
}

export function duration(ms) {
  assertFiniteInt(ms, "duration");
  return $gs.duration(ms);
}

export function content(text) {
  return $gs.content(text);
}

export function setColor(token, val) {
  return $gs.set_color(token, val);
}

export function setLenPx(token, px) {
  assertFiniteInt(px, "setLenPx");
  return $gs.set_len_px(token, px);
}

export function setLenRem(token, rem) {
  assertFiniteNum(rem, "setLenRem");
  return $gs.set_len_rem(token, rem);
}

export function setLenRaw(token, raw) {
  return $gs.set_len_raw(token, raw);
}

export function hover(decls) {
  return $gs.hover(toList(Array.from(decls)));
}

export function focus(decls) {
  return $gs.focus(toList(Array.from(decls)));
}

export function focusVisible(decls) {
  return $gs.focus_visible(toList(Array.from(decls)));
}

export function focusWithin(decls) {
  return $gs.focus_within(toList(Array.from(decls)));
}

export function active(decls) {
  return $gs.active(toList(Array.from(decls)));
}

export function disabled(decls) {
  return $gs.disabled(toList(Array.from(decls)));
}

export function checked(decls) {
  return $gs.checked(toList(Array.from(decls)));
}

export function before(decls) {
  return $gs.before(toList(Array.from(decls)));
}

export function after(decls) {
  return $gs.after(toList(Array.from(decls)));
}

export function placeholder(decls) {
  return $gs.placeholder(toList(Array.from(decls)));
}

export function dark(decls) {
  return $gs.dark(toList(Array.from(decls)));
}

export function sm(decls) {
  return $gs.sm(toList(Array.from(decls)));
}

export function md(decls) {
  return $gs.md(toList(Array.from(decls)));
}

export function lg(decls) {
  return $gs.lg(toList(Array.from(decls)));
}

export function xl(decls) {
  return $gs.xl(toList(Array.from(decls)));
}

export function xl2(decls) {
  return $gs.xl2(toList(Array.from(decls)));
}

export function media(query, decls) {
  return $gs.media(query, toList(Array.from(decls)));
}

export function container(name, query, decls) {
  return $gs.container(name, query, toList(Array.from(decls)));
}

export function data(name, value, decls) {
  return $gs.data(name, value, toList(Array.from(decls)));
}

export function aria(name, value, decls) {
  return $gs.aria(name, value, toList(Array.from(decls)));
}

export function ariaExpanded(decls) {
  return $gs.aria_expanded(toList(Array.from(decls)));
}

export function ariaSelected(decls) {
  return $gs.aria_selected(toList(Array.from(decls)));
}

export function ariaDisabled(decls) {
  return $gs.aria_disabled(toList(Array.from(decls)));
}
