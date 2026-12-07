import { attrs, inlineAttrs, style } from "lusx";
import * as c from "lusx/c";
import * as s from "lusx/s";

const panelStyle = style([
  s.flex,
  s.flexCol,
  s.roundedLg,
  s.bg(c.slate900),
  s.color(c.white),
]);

export function renderLazyPanel(padPx: number) {
  return {
    panel: attrs(panelStyle),
    badge: inlineAttrs([s.inlineFlex, s.pPx(padPx), s.bg(c.amber500)]),
  };
}
