import type { ReactNode } from "react";
import { inlineProps, props, style, type StyleInput } from "lusx-ts";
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

export interface CardProps {
  readonly title: string;
  readonly subtitle: string;
  readonly override?: StyleInput;
  readonly children: ReactNode;
}

export function Card({ title, subtitle, override, children }: CardProps) {
  return (
    <section {...props(baseCard, override)}>
      <div {...inlineProps([s.mb(4)])}>
        <h2
          {...inlineProps([
            s.m(0),
            s.mb(1),
            s.textLg,
            s.fontBold,
            s.trackingTight,
            s.color(c.var(fgPrimary)),
          ])}
        >
          {title}
        </h2>
        <p
          {...inlineProps([
            s.m(0),
            s.textXs,
            s.leadingRelaxed,
            s.color(c.var(fgMuted)),
          ])}
        >
          {subtitle}
        </p>
      </div>
      {children}
    </section>
  );
}
