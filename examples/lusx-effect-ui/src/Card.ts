import type { View } from "@effect/ui";
import type { Html } from "@effect/ui/html";
import { attrs as sx, inlineAttrs, style, type StyleInput } from "lusx-ts";
import * as c from "lusx-ts/c";
import * as s from "lusx-ts/s";
import { bgCard, borderColor, fgMuted, fgPrimary, radiusCard } from "./tokens";

export const baseCard = style([
  s.p(6),
  s.bg(c.var(bgCard)),
  s.border,
  s.borderColor(c.alpha(c.var(borderColor), 70)),
  s.roundedVar(radiusCard),
  s.shadowLg,
  s.transitionColors,
]);

export function cardView<Msg>(
  h: Html.Tags<Msg>,
  options: {
    readonly title: string;
    readonly subtitle: string;
    readonly override?: StyleInput;
    readonly body: ReadonlyArray<View.Input<Msg, never>>;
  },
) {
  return h.section
    .attrs(sx(baseCard, options.override))
    .children(
      h.div
        .attrs(inlineAttrs([s.mb(4)]))
        .children(
          h.h2
            .attrs(
              inlineAttrs([
                s.m(0),
                s.mb(1),
                s.textLg,
                s.fontBold,
                s.trackingTight,
                s.color(c.var(fgPrimary)),
              ]),
            )
            .children(options.title),
          h.p
            .attrs(
              inlineAttrs([
                s.m(0),
                s.textXs,
                s.leadingRelaxed,
                s.color(c.var(fgMuted)),
              ]),
            )
            .children(options.subtitle),
        ),
      ...options.body,
    );
}
