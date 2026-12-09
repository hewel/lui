import { UiSchema } from "@effect/ui";
import { Html } from "@effect/ui/html";
import { Schema } from "effect";
import { style } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { accentBrand, bgSubtle, borderColor, fgPrimary } from "./tokens";

const DisclosureMessage = UiSchema.TaggedEnum({
  Toggle: {},
});

const toggleMessage = DisclosureMessage.Toggle();

export const disclosureTriggerStyle = style([
  s.flex,
  s.itemsCenter,
  s.justifyBetween,
  s.gap(3),
  s.wFull,
  s.px(4),
  s.py(3),
  s.roundedLg,
  s.border,
  s.borderColor(c.alpha(c.var(borderColor), 70)),
  s.bg(c.var(bgSubtle)),
  s.color(c.var(fgPrimary)),
  s.textXs,
  s.fontMedium,
  s.cursorPointer,
  s.selectNone,
  s.transitionColors,
  s.ariaExpanded([s.borderColor(c.var(accentBrand))]),
  s.data("state", "open", [s.bg(c.alpha(c.var(accentBrand), 14))]),
]);

/**
 * Headless @effect/ui component exposing `trigger` and `panel` parts.
 * Markup and lusx-ts styling stay owned by the caller via `.pipe()` + `.attrs()`.
 */
export const Disclosure = Html.component({
  name: "Disclosure",
  model: Schema.Boolean,
  message: DisclosureMessage,
}).make({
  init: () => false,
  update: ($) => !$.model,
  parts: (p, open) => {
    const state = open ? "open" : "closed";
    return {
      open,
      trigger: p.part("button", (b) =>
        b
          .attrs({
            type: "button",
            "aria-expanded": `${open}`,
            "aria-controls": p.id("panel"),
            "data-state": state,
          })
          .on("click", toggleMessage),
      ),
      panel: p.part("div", (b) =>
        b
          .id(p.id("panel"))
          .attr("hidden", open ? undefined : "")
          .attr("data-state", state),
      ),
    };
  },
});
