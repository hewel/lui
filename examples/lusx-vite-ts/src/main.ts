import "virtual:lusx.css";
import { attrs, inlineProps, props, resolve, style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { accentVar, brand } from "./tokens";

export const headerProps = inlineProps([
  s.flex,
  s.itemsCenter,
  s.justifyBetween,
]);

export function renderCard(pad: number) {
  const cardStyle = style([s.p(pad), s.color(c.var(accentVar)), s.bg(brand)]);
  return {
    header: headerProps,
    cardProps: props(cardStyle),
    cardAttrs: attrs(cardStyle),
    resolved: resolve(cardStyle),
  };
}

export async function loadLazyPanel(padPx = 12) {
  const mod = await import("./LazyPanel");
  return mod.renderLazyPanel(padPx);
}

export interface LusxExampleApi {
  readonly headerProps: typeof headerProps;
  readonly renderCard: typeof renderCard;
  readonly loadLazyPanel: typeof loadLazyPanel;
}

(globalThis as { __lusxExample?: LusxExampleApi }).__lusxExample = {
  headerProps,
  renderCard,
  loadLazyPanel,
};

if (typeof document !== "undefined") {
  const root = document.getElementById("app");
  if (root) {
    const { header, resolved } = renderCard(4);

    const headerEl = document.createElement("header");
    if (header.className) headerEl.className = header.className;
    headerEl.textContent = "lusx + Vite 8 + TypeScript";

    const cardEl = document.createElement("section");
    if (resolved.className) cardEl.className = resolved.className;
    for (const [varName, value] of resolved.vars) {
      cardEl.style.setProperty(varName, value);
    }
    cardEl.textContent = "Dynamic multi-slot card";

    root.replaceChildren(headerEl, cardEl);
  }
}
