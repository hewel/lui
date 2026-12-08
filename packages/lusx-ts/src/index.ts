// Strict split re-exports so compiled consumers only retain `runtime` / `var`
// while `style` / `inlineProps` / `inlineAttrs` tree-shake cleanly to 0 bytes.

export {
  empty,
  merge,
  props,
  attrs,
  resolve,
  toClassString,
  activeSlotCount,
  slotClass,
  slotVar,
} from "./runtime.ts";

export { colorVar, lenVar } from "./var.ts";

export { style, inlineProps, inlineAttrs } from "./uncompiled.ts";
