import {
  List$isNonEmpty,
  List$NonEmpty$first,
  List$NonEmpty$rest,
} from "./gleam.mjs";
import {
  Option$isSome,
  Option$Some$0,
} from "../gleam_stdlib/gleam/option.mjs";
import {
  Attr$isAttribute,
  Attr$Attribute$name,
  Attr$Attribute$value,
  Attr$isProperty,
  Attr$Property$name,
  Attr$Property$value,
} from "./lui/view.mjs";
import { Namespace$isSvg } from "./lui/internal/attribute.mjs";
import {
  valid_tag_name_js,
  valid_attribute_name_js,
  valid_style_name_js,
  url_attribute_js,
  is_blocked_url,
  ascii_lower,
} from "./lui_ffi.mjs";
import {
  HTML_NS,
  SVG_NS,
  XLINK_NS,
  MODAL_SENTINEL,
  tag_name,
  set_class,
  unwrapPropValue,
} from "./lui_dom_ffi.mjs";

export function first_child_or_end(node, end) {
  return node.firstChild ?? end;
}

export function next_sibling_or_end(node, end) {
  return node.nextSibling ?? end;
}

export function set_host_hydrating(state) {
  if (state) {
    state.hydrating = true;
  }
  return undefined;
}

function collectSelectOptions(root, out) {
  const kids = root && root.childNodes ? root.childNodes : null;
  if (!kids) return;
  for (let i = 0; i < kids.length; i++) {
    const child = kids[i];
    if (!child || child.nodeType !== 1) continue;
    const t = tag_name(child).toLowerCase();
    if (t === "option") {
      out.push(child);
    } else if (t === "optgroup") {
      collectSelectOptions(child, out);
    }
  }
}

function optionDefaultSelected(opt) {
  return "defaultSelected" in opt
    ? Boolean(opt.defaultSelected)
    : typeof opt.hasAttribute === "function" && opt.hasAttribute("selected");
}

function optionValue(opt) {
  if (opt.value !== undefined && opt.value !== "") {
    return String(opt.value);
  }
  if (typeof opt.hasAttribute === "function" && opt.hasAttribute("value")) {
    return String(opt.getAttribute("value") ?? "");
  }
  if (opt.value !== undefined) {
    return String(opt.value);
  }
  return String(opt.textContent ?? "");
}

function isOptionDisabled(opt) {
  const selfDisabled =
    Boolean(opt.disabled) ||
    (typeof opt.hasAttribute === "function" && opt.hasAttribute("disabled"));
  if (selfDisabled) return true;
  const parent = opt.parentNode;
  if (
    parent &&
    parent.nodeType === 1 &&
    tag_name(parent).toLowerCase() === "optgroup"
  ) {
    return (
      Boolean(parent.disabled) ||
      (typeof parent.hasAttribute === "function" &&
        parent.hasAttribute("disabled"))
    );
  }
  return false;
}

function findOwningSelect(optionNode) {
  let parent = optionNode ? optionNode.parentNode : null;
  if (parent && parent.nodeType === 1) {
    const pt = tag_name(parent).toLowerCase();
    if (pt === "select") return parent;
    if (pt === "optgroup") {
      const gp = parent.parentNode;
      if (gp && gp.nodeType === 1 && tag_name(gp).toLowerCase() === "select") {
        return gp;
      }
    }
  }
  return null;
}

function computeSelectEffectiveDefaults(selectNode) {
  const opts = [];
  if (selectNode.options && typeof selectNode.options.length === "number") {
    for (let i = 0; i < selectNode.options.length; i++) {
      opts.push(selectNode.options[i]);
    }
  } else {
    collectSelectOptions(selectNode, opts);
  }

  const isMultiple =
    Boolean(selectNode.multiple) ||
    (typeof selectNode.hasAttribute === "function" &&
      selectNode.hasAttribute("multiple"));

  let displaySize = isMultiple ? 4 : 1;
  if (
    typeof selectNode.size === "number" &&
    Number.isFinite(selectNode.size) &&
    selectNode.size > 0
  ) {
    displaySize = selectNode.size;
  } else if (
    typeof selectNode.getAttribute === "function" &&
    selectNode.hasAttribute("size")
  ) {
    const parsedSize = Number.parseInt(selectNode.getAttribute("size"), 10);
    if (Number.isFinite(parsedSize) && parsedSize > 0) {
      displaySize = parsedSize;
    }
  }

  const effectiveIndices = new Set();
  if (isMultiple) {
    for (let i = 0; i < opts.length; i++) {
      if (optionDefaultSelected(opts[i])) {
        effectiveIndices.add(i);
      }
    }
  } else {
    let lastDefault = -1;
    for (let i = 0; i < opts.length; i++) {
      if (optionDefaultSelected(opts[i])) {
        lastDefault = i;
      }
    }
    if (lastDefault !== -1) {
      effectiveIndices.add(lastDefault);
    } else if (displaySize <= 1) {
      for (let i = 0; i < opts.length; i++) {
        if (!isOptionDisabled(opts[i])) {
          effectiveIndices.add(i);
          break;
        }
      }
    }
  }

  let effectiveDefaultVal = "";
  for (let i = 0; i < opts.length; i++) {
    if (effectiveIndices.has(i)) {
      effectiveDefaultVal = optionValue(opts[i]);
      break;
    }
  }

  return { opts, isMultiple, effectiveIndices, effectiveDefaultVal };
}

function recordPrehydrateDirty(node, propName, value) {
  if (!node.__lui_prehydrate_dirty) {
    node.__lui_prehydrate_dirty = new Map();
  }
  node.__lui_prehydrate_dirty.set(propName, value);
}

export function host_capture_dirty_control(_state, node, tag) {
  if (!node || node.nodeType !== 1) return undefined;
  const len = tag.length;
  if (len !== 5 && len !== 6 && len !== 8) return undefined;
  const c0 = tag.charCodeAt(0) | 32;
  if (c0 !== 105 && c0 !== 116 && c0 !== 111 && c0 !== 115) return undefined;
  const lowerTag = tag.toLowerCase();

  if (lowerTag === "input") {
    const inputType = String(
      node.type ||
        (typeof node.getAttribute === "function"
          ? node.getAttribute("type")
          : "") ||
        "text",
    ).toLowerCase();
    if (inputType === "checkbox" || inputType === "radio") {
      const defChecked =
        "defaultChecked" in node
          ? Boolean(node.defaultChecked)
          : typeof node.hasAttribute === "function" &&
            node.hasAttribute("checked");
      const curChecked = Boolean(node.checked);
      if (curChecked !== defChecked) {
        recordPrehydrateDirty(node, "checked", curChecked);
      }
    } else {
      const defVal =
        "defaultValue" in node
          ? String(node.defaultValue ?? "")
          : String(
              (typeof node.getAttribute === "function"
                ? node.getAttribute("value")
                : "") ?? "",
            );
      const curVal = String(node.value ?? "");
      if (curVal !== defVal) {
        recordPrehydrateDirty(node, "value", curVal);
      }
    }
    return undefined;
  }

  if (lowerTag === "textarea") {
    const defVal =
      "defaultValue" in node
        ? String(node.defaultValue ?? "")
        : String(node.textContent ?? "");
    const curVal = String(node.value ?? "");
    if (curVal !== defVal) {
      recordPrehydrateDirty(node, "value", curVal);
    }
    return undefined;
  }

  if (lowerTag === "option") {
    let effDefSel = optionDefaultSelected(node);
    const owningSelect = findOwningSelect(node);
    if (owningSelect) {
      const { opts, effectiveIndices } =
        computeSelectEffectiveDefaults(owningSelect);
      const idx = opts.indexOf(node);
      if (idx !== -1) {
        effDefSel = effectiveIndices.has(idx);
      }
    }
    const curSel = Boolean(node.selected);
    if (curSel !== effDefSel) {
      recordPrehydrateDirty(node, "selected", curSel);
    }
    return undefined;
  }

  if (lowerTag === "select") {
    const { opts, isMultiple, effectiveIndices, effectiveDefaultVal } =
      computeSelectEffectiveDefaults(node);
    let anyOptionDirty = false;
    for (let i = 0; i < opts.length; i++) {
      const opt = opts[i];
      const effDefSel = effectiveIndices.has(i);
      const curSel = Boolean(opt.selected);
      if (curSel !== effDefSel) {
        anyOptionDirty = true;
        recordPrehydrateDirty(opt, "selected", curSel);
      }
    }
    const curVal = String(node.value ?? "");
    if (
      anyOptionDirty ||
      (!isMultiple && opts.length > 0 && curVal !== effectiveDefaultVal)
    ) {
      recordPrehydrateDirty(node, "value", curVal);
    }
  }

  return undefined;
}

export function host_reconcile_adopted_attrs(
  node,
  ns,
  className,
  attrsList,
  stylesList,
) {
  if (!node || node.nodeType !== 1) return undefined;
  const isSvg = Namespace$isSvg(ns);
  const tName = tag_name(node);

  // Preserve custom-element widget-owned attributes/styles on HTML custom elements.
  if (!isSvg && tName.indexOf("-") !== -1) {
    return undefined;
  }

  const desiredAttrs = new Set();
  if (className !== "") {
    desiredAttrs.add("class");
  }

  let curAttr = attrsList;
  while (List$isNonEmpty(curAttr)) {
    const a = List$NonEmpty$first(curAttr);
    if (Attr$isAttribute(a)) {
      const name = Attr$Attribute$name(a);
      const val = Attr$Attribute$value(a);
      if (name === "class") {
        if (val !== "") desiredAttrs.add("class");
      } else if (
        valid_attribute_name_js(isSvg, name) &&
        !(url_attribute_js(isSvg, name) && is_blocked_url(val))
      ) {
        desiredAttrs.add(isSvg ? name : ascii_lower(name));
      }
    } else if (Attr$isProperty(a)) {
      const propName = Attr$Property$name(a);
      const raw = unwrapPropValue(Attr$Property$value(a));
      if (propName === "value") {
        desiredAttrs.add("value");
      } else if (propName === "checked" && Boolean(raw)) {
        desiredAttrs.add("checked");
      } else if (propName === "selected" && Boolean(raw)) {
        desiredAttrs.add("selected");
      } else if (
        propName === "open" &&
        raw !== MODAL_SENTINEL &&
        Boolean(raw)
      ) {
        desiredAttrs.add("open");
      }
    }
    curAttr = List$NonEmpty$rest(curAttr);
  }

  const desiredStyles = new Set();
  let curStyle = stylesList;
  while (List$isNonEmpty(curStyle)) {
    const pair = List$NonEmpty$first(curStyle);
    const sName = pair[0];
    if (valid_style_name_js(sName)) {
      desiredStyles.add(sName.startsWith("--") ? sName : sName.toLowerCase());
    }
    curStyle = List$NonEmpty$rest(curStyle);
  }
  if (desiredStyles.size > 0) {
    desiredAttrs.add("style");
  }

  if (node.attributes) {
    const staleAttrs = [];
    for (let i = 0; i < node.attributes.length; i++) {
      const rawName = node.attributes[i].name;
      const checkName = isSvg ? rawName : ascii_lower(rawName);
      if (!desiredAttrs.has(checkName)) {
        staleAttrs.push(rawName);
      }
    }
    for (let i = 0; i < staleAttrs.length; i++) {
      const rawName = staleAttrs[i];
      if (
        rawName === "xlink:href" &&
        typeof node.removeAttributeNS === "function"
      ) {
        node.removeAttributeNS(XLINK_NS, "href");
      }
      node.removeAttribute(rawName);
    }
  }

  if (desiredStyles.size > 0 && node.style) {
    if (typeof node.style.length === "number" && node.style.length > 0) {
      const staleStyles = [];
      for (let i = 0; i < node.style.length; i++) {
        const prop = node.style[i];
        const key = prop.startsWith("--") ? prop : prop.toLowerCase();
        if (!desiredStyles.has(key)) {
          staleStyles.push(prop);
        }
      }
      for (let i = 0; i < staleStyles.length; i++) {
        node.style.removeProperty(staleStyles[i]);
      }
    } else if (
      typeof node.getAttribute === "function" &&
      node.hasAttribute("style")
    ) {
      const rawStyle = node.getAttribute("style") || "";
      const decls = rawStyle.split(";");
      for (let i = 0; i < decls.length; i++) {
        const colon = decls[i].indexOf(":");
        if (colon <= 0) continue;
        const prop = decls[i].slice(0, colon).trim();
        if (!prop) continue;
        const key = prop.startsWith("--") ? prop : prop.toLowerCase();
        if (
          !desiredStyles.has(key) &&
          typeof node.style.removeProperty === "function"
        ) {
          node.style.removeProperty(prop);
        }
      }
    }
  }

  return undefined;
}

const ADOPTION_SMALL_LIMIT = 8;
const NON_ASCII = /[^\x00-\x7f]/;
const SPECIAL_ADOPTED_ATTR = /^(?:class|style|xlink:href)$/i;
const SIMPLE_STYLE_TOKEN =
  /^(?:-?[_a-zA-Z][-_a-zA-Z0-9]*|-?\d+(?:\.\d+)?(?:[a-zA-Z]+|%)?)$/;
const SIMPLE_LONGHAND =
  /^(?:color|background-color|display|visibility|opacity|font-size|line-height|(?:(?:min|max)-)?(?:width|height)|(?:margin|padding)-(?:top|right|bottom|left))$/;
const SIMPLE_LONGHAND_VALUE =
  /^(?:auto|none|normal|hidden|visible|block|inline|inline-block|flex|grid|black|white|red|green|blue|-?(?:0|[1-9]\d{0,4})(?:\.\d{0,3}[1-9])?(?:px|em|rem|%))$/;
const SIMPLE_OPACITY = /^(?:0(?:\.\d{0,3}[1-9])?|1)$/;

function adoptedAttrKey(name, isSvg) {
  return isSvg ? name : name.toLowerCase();
}

function hasAdoptedAttr(attrs, end, key, isSvg) {
  for (
    let cur = attrs;
    cur !== end && List$isNonEmpty(cur);
    cur = List$NonEmpty$rest(cur)
  ) {
    const name = Attr$Attribute$name(List$NonEmpty$first(cur));
    if (adoptedAttrKey(name, isSvg) === key) return true;
  }
  return false;
}

function hasAdoptedStyle(styles, end, name) {
  for (
    let cur = styles;
    cur !== end && List$isNonEmpty(cur);
    cur = List$NonEmpty$rest(cur)
  ) {
    if (List$NonEmpty$first(cur)[0] === name) return true;
  }
  return false;
}

function wantsAdoptedAttr(name, isSvg, className, hasStyles, attrs, attrNames) {
  if (name === "class") return className !== "";
  if (name === "style") return hasStyles;
  return attrNames === null
    ? hasAdoptedAttr(attrs, null, name, isSvg)
    : attrNames.has(name);
}

function isSimpleAdoptedStyle(style, name, value) {
  if (!valid_style_name_js(name) || !SIMPLE_STYLE_TOKEN.test(value)) {
    return false;
  }
  if (name.startsWith("--")) return true;
  if (!SIMPLE_LONGHAND.test(name)) return false;
  if (style.getPropertyValue(name) === value) return true;
  const simpleValue =
    name === "opacity"
      ? SIMPLE_OPACITY.test(value)
      : !value.startsWith("-0") && SIMPLE_LONGHAND_VALUE.test(value);
  return simpleValue && globalThis.CSS?.supports(name, value) === true;
}

function asciiEqIgnoreCase(a, b) {
  const len = a.length;
  if (len !== b.length) return false;
  for (let i = 0; i < len; i++) {
    let ca = a.charCodeAt(i);
    let cb = b.charCodeAt(i);
    if (ca === cb) continue;
    if (ca >= 65 && ca <= 90) ca |= 32;
    if (cb >= 65 && cb <= 90) cb |= 32;
    if (ca !== cb) return false;
  }
  return true;
}

function tryApplyAdoptedChecked(node, isSvg, className, attrs, styles) {
  const hasAttrs = List$isNonEmpty(attrs);
  const hasStyles = List$isNonEmpty(styles);
  const domAttrs = node.attributes;

  // Fast path: no VNode attrs/styles (most ordinary HTML elements: tr/td/a/div/li).
  if (!hasAttrs && !hasStyles) {
    const domLen = domAttrs.length;
    if (className === "") {
      if (domLen === 0) return true;
    } else if (domLen === 1) {
      const a0 = domAttrs[0];
      if (a0.namespaceURI == null && a0.name === "class") {
        if (a0.value !== className) set_class(node, className);
        return true;
      }
    } else if (domLen === 0) {
      set_class(node, className);
      return true;
    }
  }

  let attrNames = null;
  let attrCount = 0;
  for (let cur = attrs; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
    const attr = List$NonEmpty$first(cur);
    if (!Attr$isAttribute(attr)) return false;
    const name = Attr$Attribute$name(attr);
    const key = adoptedAttrKey(name, isSvg);
    if (
      SPECIAL_ADOPTED_ATTR.test(name) ||
      (key !== name && NON_ASCII.test(name)) ||
      !valid_attribute_name_js(isSvg, name) ||
      (url_attribute_js(isSvg, name) &&
        is_blocked_url(Attr$Attribute$value(attr)))
    ) {
      return false;
    }
    if (attrCount === ADOPTION_SMALL_LIMIT) {
      attrNames = new Set();
      for (let seen = attrs; seen !== cur; seen = List$NonEmpty$rest(seen)) {
        attrNames.add(
          adoptedAttrKey(Attr$Attribute$name(List$NonEmpty$first(seen)), isSvg),
        );
      }
    }
    if (attrNames === null) {
      if (hasAdoptedAttr(attrs, cur, key, isSvg)) return false;
    } else {
      if (attrNames.has(key)) return false;
      attrNames.add(key);
    }
    attrCount++;
  }

  let firstStaleAttr = domAttrs.length;
  let hasInlineStyle = false;
  for (let i = 0; i < domAttrs.length; i++) {
    const attr = domAttrs[i];
    const name = attr.name;
    if (attr.namespaceURI != null || adoptedAttrKey(name, isSvg) !== name) {
      return false;
    }
    if (name === "style") hasInlineStyle = true;
    if (
      i < firstStaleAttr &&
      !wantsAdoptedAttr(name, isSvg, className, hasStyles, attrs, attrNames)
    ) {
      firstStaleAttr = i;
    }
  }

  let style;
  let styleNames = null;
  let firstStaleStyle = 0;
  if (hasStyles || hasInlineStyle) {
    style = node.style;
    if (
      !style ||
      typeof style.length !== "number" ||
      typeof style.getPropertyPriority !== "function" ||
      (hasInlineStyle && style.length === 0 && node.getAttribute("style") !== "")
    ) {
      return false;
    }
    let styleCount = 0;
    for (
      let cur = styles;
      List$isNonEmpty(cur);
      cur = List$NonEmpty$rest(cur)
    ) {
      const [name, value] = List$NonEmpty$first(cur);
      if (!isSimpleAdoptedStyle(style, name, value)) return false;
      if (styleCount === ADOPTION_SMALL_LIMIT) {
        styleNames = new Set();
        for (let seen = styles; seen !== cur; seen = List$NonEmpty$rest(seen)) {
          styleNames.add(List$NonEmpty$first(seen)[0]);
        }
      }
      if (styleNames === null) {
        if (hasAdoptedStyle(styles, cur, name)) return false;
      } else {
        if (styleNames.has(name)) return false;
        styleNames.add(name);
      }
      styleCount++;
    }
    firstStaleStyle = style.length;
    for (let i = 0; i < style.length; i++) {
      const name = style[i];
      if (style.getPropertyPriority(name) !== "") return false;
      if (
        i < firstStaleStyle &&
        !(styleNames === null
          ? hasAdoptedStyle(styles, null, name)
          : styleNames.has(name))
      ) {
        firstStaleStyle = i;
      }
    }
  }

  for (let i = firstStaleAttr; i < domAttrs.length; ) {
    const name = domAttrs[i].name;
    if (
      !wantsAdoptedAttr(name, isSvg, className, hasStyles, attrs, attrNames)
    ) {
      const before = domAttrs.length;
      node.removeAttribute(name);
      if (domAttrs.length < before) continue;
    }
    i++;
  }
  if (hasStyles) {
    for (let i = firstStaleStyle; i < style.length; ) {
      const name = style[i];
      if (
        !(styleNames === null
          ? hasAdoptedStyle(styles, null, name)
          : styleNames.has(name))
      ) {
        const before = style.length;
        style.removeProperty(name);
        if (style.length < before) continue;
      }
      i++;
    }
  }
  if (className !== "" && node.getAttribute("class") !== className) {
    set_class(node, className);
  }
  for (let cur = attrs; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
    const attr = List$NonEmpty$first(cur);
    const name = Attr$Attribute$name(attr);
    const value = Attr$Attribute$value(attr);
    if (node.getAttribute(name) !== value) node.setAttribute(name, value);
  }
  if (hasStyles) {
    for (
      let cur = styles;
      List$isNonEmpty(cur);
      cur = List$NonEmpty$rest(cur)
    ) {
      const [name, value] = List$NonEmpty$first(cur);
      if (style.getPropertyValue(name) !== value) {
        style.setProperty(name, value);
      }
    }
  }
  return true;
}

export function host_try_apply_adopted(node, ns, className, attrs, styles) {
  const isSvg = Namespace$isSvg(ns);
  if (
    !node ||
    node.nodeType !== 1 ||
    node.namespaceURI !== (isSvg ? SVG_NS : HTML_NS) ||
    (!isSvg && node.tagName.includes("-"))
  ) {
    return false;
  }
  return tryApplyAdoptedChecked(node, isSvg, className, attrs, styles);
}

// Coalesced single-FFI adoption fast path for standard non-foreign HTML/SVG elements:
// validates tag, skips & removes leading comment nodes, matches element, captures dirty
// form control state, applies attrs/class/styles in one pass, and advances `cursorRef`.
// Returns the adopted DOM node on success, or `cursorParent` sentinel on any miss/decline
// (with zero writes to the element and `cursorRef` still pointing at it).
export function host_adopt_next_element(
  state,
  cursorRef,
  cursorParent,
  elNs,
  tag,
  className,
  attrs,
  styles,
) {
  const isSvg = Namespace$isSvg(elNs);
  if ((!isSvg && tag.includes("-")) || !valid_tag_name_js(isSvg, tag)) {
    return cursorParent;
  }
  let cur = cursorRef.value;
  while (cur !== cursorParent && cur && cur.nodeType === 8) {
    const next = cur.nextSibling ?? cursorParent;
    cursorRef.value = next;
    if (cur.parentNode === cursorParent) cursorParent.removeChild(cur);
    cur = next;
  }
  if (cur === cursorParent || !cur || cur.nodeType !== 1) return cursorParent;
  if (cur.namespaceURI !== (isSvg ? SVG_NS : HTML_NS)) return cursorParent;
  const domTag = cur.tagName || "";
  if (isSvg ? domTag !== tag : !asciiEqIgnoreCase(domTag, tag)) {
    return cursorParent;
  }
  host_capture_dirty_control(state, cur, tag);
  if (!tryApplyAdoptedChecked(cur, isSvg, className, attrs, styles)) {
    return cursorParent;
  }
  cursorRef.value = cur.nextSibling ?? cursorParent;
  return cur;
}

export function host_adopt_single_text(parentDom, content) {
  const first = parentDom.firstChild;
  if (first !== null && first.nodeType === 3 && first.nextSibling === null) {
    if (first.nodeValue !== content) first.nodeValue = content;
    return first;
  }
  return parentDom;
}

export function host_is_svg_element(node) {
  return node != null && node.namespaceURI === SVG_NS;
}

export function host_matches_element(existing, elNs, tag, expectedId) {
  if (!existing || existing.nodeType !== 1) return false;
  const wantSvg = Namespace$isSvg(elNs);
  if ((existing.namespaceURI === SVG_NS) !== wantSvg) return false;
  const domTag = existing.tagName || "";
  if (wantSvg) {
    if (domTag !== tag) return false;
  } else if (domTag !== tag && !asciiEqIgnoreCase(domTag, tag)) {
    return false;
  }
  if (Option$isSome(expectedId)) {
    const actual = existing.getAttribute("id");
    return actual !== null && actual === Option$Some$0(expectedId);
  }
  return true;
}
