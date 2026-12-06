import {
  List$Empty,
  List$NonEmpty,
  List$isNonEmpty,
  List$NonEmpty$first,
  List$NonEmpty$rest,
  Result$Ok,
  Result$Error,
} from "./gleam.mjs";
import {
  Option$Some,
  Option$None,
  Option$isSome,
  Option$isNone,
  Option$Some$0,
} from "../gleam_stdlib/gleam/option.mjs";
import {
  NodeType$ElementNode,
  NodeType$TextNode,
  NodeType$CommentNode,
  NodeType$OtherNode,
  EventDispatchResult$EventDispatchResult$handled,
  EventDispatchResult$EventDispatchResult$prevent_default,
  EventDispatchResult$EventDispatchResult$capture_pointer,
  HostEventRecord$HostEventRecord$event_names,
  HostEventRecord$HostEventRecord$dispatch,
  HostEventRecord$HostEventRecord$options_for,
} from "./lui/renderer.mjs";
import {
  PropValue$isStringProp,
  PropValue$StringProp$0,
  PropValue$isBoolProp,
  PropValue$BoolProp$0,
  PropValue$isIntProp,
  PropValue$IntProp$0,
  PropValue$isFloatProp,
  PropValue$FloatProp$0,
  PropValue$isModalProp,
  PropValue$isDynamicProp,
  PropValue$DynamicProp$0,
  Attr$isAttribute,
  Attr$Attribute$name,
  Attr$Attribute$value,
  Attr$isProperty,
  Attr$Property$name,
  Attr$Property$value,
  PreventDefault$isPreventAlways,
  PreventDefault$isPreventOnHandled,
  EventOptions$EventOptions$prevent_default,
  EventOptions$EventOptions$drag_data,
  EventOptions$EventOptions$effect_allowed,
  EventOptions$EventOptions$drop_accepts,
  EventOptions$EventOptions$drop_effect,
  EventPayload$EmptyPayload,
  EventPayload$PointerPayload,
  EventPayload$KeyPayload,
  EventPayload$InputPayload,
  EventPayload$CheckedPayload,
  EventPayload$ValuePayload,
  EventPayload$FocusPayload,
  EventPayload$ScrollPayload,
  EventPayload$SubmitPayload,
  EventPayload$TogglePayload,
  EventPayload$DragPayload,
  EventPayload$PastePayload,
  EventPayload$CustomPayload,
} from "./lui/view.mjs";
import {
  Direction$isLtr,
  ResolvedHead$ResolvedHead$title,
  ResolvedHead$ResolvedHead$lang,
  ResolvedHead$ResolvedHead$dir,
  ResolvedHead$ResolvedHead$metas,
  ResolvedHead$ResolvedHead$links,
  ResolvedHead$ResolvedHead$json_lds,
  ResolvedHead$ResolvedHead$html_classes,
  ResolvedHead$ResolvedHead$body_classes,
  ResolvedHead$ResolvedHead$html_data,
  ResolvedHead$ResolvedHead$body_data,
  MetaTag$MetaTag$identity,
  MetaTag$MetaTag$name,
  MetaTag$MetaTag$property,
  MetaTag$MetaTag$content,
  LinkTag$LinkTag$identity,
  LinkTag$LinkTag$rel,
  LinkTag$LinkTag$href,
  LinkTag$LinkTag$attrs,
  JsonLdTag$JsonLdTag$identity,
  JsonLdTag$JsonLdTag$json,
} from "./lui/head.mjs";
import {
  Namespace$Html,
  Namespace$Svg,
  Namespace$isSvg,
} from "./lui/internal/attribute.mjs";
import {
  ElementCreation$Created,
  ElementCreation$InvalidTag,
  live_event_names,
  live_event_options,
  dispatch_live_event,
} from "./lui/internal/kernel.mjs";
import {
  valid_tag_name_js,
  valid_attribute_name_js,
  valid_style_name_js,
  valid_data_attribute_js,
  url_attribute_js,
  is_blocked_url,
  ascii_lower,
  is_direct_event,
  is_controlled_prop,
  allow_head_link_attr,
} from "./lui_ffi.mjs";

const HTML_NS = "http://www.w3.org/1999/xhtml";
const SVG_NS = "http://www.w3.org/2000/svg";
const XLINK_NS = "http://www.w3.org/1999/xlink";
const MODAL_SENTINEL = /*#__PURE__*/ Symbol("lui.modal");

const EV_MODE_MAP = 0;
const EV_MODE_RECORD = 1;
const EV_MODE_LIVE = 2;

const POINTER_EVENTS = /*#__PURE__*/ new Set([
  "click",
  "dblclick",
  "auxclick",
  "contextmenu",
  "mousedown",
  "mouseup",
  "mousemove",
  "mouseenter",
  "mouseleave",
  "pointerdown",
  "pointermove",
  "pointerup",
  "pointercancel",
  "pointerenter",
  "pointerleave",
]);

const KEY_EVENTS = /*#__PURE__*/ new Set(["keydown", "keyup", "keypress"]);

const FOCUS_EVENTS = /*#__PURE__*/ new Set([
  "focus",
  "blur",
  "focusin",
  "focusout",
]);

const DRAG_EVENTS = /*#__PURE__*/ new Set([
  "dragstart",
  "drag",
  "dragenter",
  "dragover",
  "dragleave",
  "drop",
  "dragend",
]);

function arrayToList(arr) {
  let list = List$Empty();
  for (let i = arr.length - 1; i >= 0; i--) {
    list = List$NonEmpty(arr[i], list);
  }
  return list;
}

function listToArray(list) {
  const out = [];
  let cur = list;
  while (List$isNonEmpty(cur)) {
    out.push(List$NonEmpty$first(cur));
    cur = List$NonEmpty$rest(cur);
  }
  return out;
}

export function node_namespace(node) {
  return node && node.namespaceURI === SVG_NS
    ? Namespace$Svg()
    : Namespace$Html();
}

function unwrapPropValue(propValue) {
  if (PropValue$isStringProp(propValue)) return PropValue$StringProp$0(propValue);
  if (PropValue$isBoolProp(propValue)) return PropValue$BoolProp$0(propValue);
  if (PropValue$isIntProp(propValue)) return PropValue$IntProp$0(propValue);
  if (PropValue$isFloatProp(propValue)) return PropValue$FloatProp$0(propValue);
  if (PropValue$isModalProp(propValue)) return MODAL_SENTINEL;
  if (PropValue$isDynamicProp(propValue)) return PropValue$DynamicProp$0(propValue);
  return propValue;
}

function perfNow() {
  if (
    globalThis.performance &&
    typeof globalThis.performance.now === "function"
  ) {
    return globalThis.performance.now();
  }
  return Date.now();
}

function formatError(err) {
  try {
    if (err instanceof Error) {
      return err.message || String(err);
    }
    return String(err);
  } catch (_) {
    return "Unknown error";
  }
}

// =============================================================================
// Plain-data EventPayload extraction (never leaks raw DOM Event to components)
// =============================================================================

export function extract_event_payload(evType, ev, currentNode) {
  if (!ev) return EventPayload$EmptyPayload();
  const target = ev.target || currentNode;

  if (POINTER_EVENTS.has(evType)) {
    return EventPayload$PointerPayload(
      Number(ev.clientX || 0),
      Number(ev.clientY || 0),
      Number(ev.pageX || 0),
      Number(ev.pageY || 0),
      ev.button | 0,
      ev.buttons | 0,
      ev.pointerId != null ? ev.pointerId | 0 : 0,
      typeof ev.pointerType === "string" ? ev.pointerType : "mouse",
      ev.isPrimary !== undefined ? Boolean(ev.isPrimary) : true,
      Boolean(ev.altKey),
      Boolean(ev.ctrlKey),
      Boolean(ev.metaKey),
      Boolean(ev.shiftKey),
    );
  }

  if (KEY_EVENTS.has(evType)) {
    return EventPayload$KeyPayload(
      String(ev.key ?? ""),
      String(ev.code ?? ""),
      Boolean(ev.repeat),
      Boolean(ev.isComposing),
      Boolean(ev.altKey),
      Boolean(ev.ctrlKey),
      Boolean(ev.metaKey),
      Boolean(ev.shiftKey),
    );
  }

  if (evType === "input" || evType === "beforeinput") {
    const val = target && target.value != null ? String(target.value) : "";
    const data =
      ev.data != null ? Option$Some(String(ev.data)) : Option$None();
    const inputType = typeof ev.inputType === "string" ? ev.inputType : "";
    return EventPayload$InputPayload(
      val,
      data,
      inputType,
      Boolean(ev.isComposing),
    );
  }

  if (evType === "change") {
    if (
      target &&
      target.tagName === "INPUT" &&
      (target.type === "checkbox" || target.type === "radio")
    ) {
      return EventPayload$CheckedPayload(
        Boolean(target.checked),
        target.value != null ? String(target.value) : "",
      );
    }
    return EventPayload$ValuePayload(
      target && target.value != null ? String(target.value) : "",
    );
  }

  if (FOCUS_EVENTS.has(evType)) {
    const inside = Boolean(
      ev.relatedTarget &&
        currentNode &&
        typeof currentNode.contains === "function" &&
        currentNode.contains(ev.relatedTarget),
    );
    return EventPayload$FocusPayload(inside);
  }

  if (evType === "scroll" || evType === "scrollend") {
    const el =
      currentNode && typeof currentNode.scrollTop === "number"
        ? currentNode
        : typeof document !== "undefined" && document.documentElement
          ? document.documentElement
          : target || {};
    return EventPayload$ScrollPayload(
      Number(el.scrollTop || 0),
      Number(el.scrollLeft || 0),
      Number(el.scrollHeight || 0),
      Number(el.scrollWidth || 0),
      Number(el.clientHeight || 0),
      Number(el.clientWidth || 0),
    );
  }

  if (evType === "submit") {
    const submitter = ev.submitter || null;
    const subName =
      submitter && submitter.name
        ? Option$Some(String(submitter.name))
        : Option$None();
    const subVal =
      submitter &&
      submitter.value !== undefined &&
      (submitter.name ||
        (typeof submitter.hasAttribute === "function" &&
          submitter.hasAttribute("value")))
        ? Option$Some(String(submitter.value))
        : Option$None();
    const pairs = [];
    const form =
      currentNode && currentNode.tagName === "FORM"
        ? currentNode
        : target && target.tagName === "FORM"
          ? target
          : null;
    if (form && typeof FormData === "function") {
      try {
        const fd = new FormData(form);
        for (const [k, v] of fd.entries()) {
          if (typeof v === "string") {
            pairs.push([k, v]);
          }
        }
      } catch (_) {
        // Fallback ignored for non-form targets
      }
    }
    return EventPayload$SubmitPayload(subName, subVal, arrayToList(pairs));
  }

  if (evType === "toggle" || evType === "beforetoggle") {
    const hasNew = typeof ev.newState === "string";
    const newState = hasNew
      ? ev.newState
      : currentNode && currentNode.open
        ? "open"
        : "closed";
    const oldState = typeof ev.oldState === "string" ? ev.oldState : "";
    const isOpen = hasNew
      ? ev.newState === "open"
      : Boolean(currentNode && currentNode.open);
    return EventPayload$TogglePayload(isOpen, newState, oldState);
  }

  if (DRAG_EVENTS.has(evType)) {
    const dt = ev.dataTransfer || null;
    const rect =
      currentNode && typeof currentNode.getBoundingClientRect === "function"
        ? currentNode.getBoundingClientRect()
        : { left: 0, top: 0, width: 0, height: 0 };
    const cx = Number(ev.clientX || 0);
    const cy = Number(ev.clientY || 0);
    const typesArr = dt && dt.types ? Array.from(dt.types, String) : [];
    const dataPairs = [];
    if (evType === "drop" && dt) {
      for (let i = 0; i < typesArr.length; i++) {
        const t = typesArr[i];
        try {
          dataPairs.push([t, String(dt.getData(t) ?? "")]);
        } catch (_) {
          // Restricted drag MIME type
        }
      }
    }
    const dropped =
      evType === "drop" ||
      (evType === "dragend" &&
        dt != null &&
        typeof dt.dropEffect === "string" &&
        dt.dropEffect !== "none");
    return EventPayload$DragPayload(
      cx,
      cy,
      cx - Number(rect.left || 0),
      cy - Number(rect.top || 0),
      Number(rect.width || 0),
      Number(rect.height || 0),
      arrayToList(typesArr),
      arrayToList(dataPairs),
      dropped,
    );
  }

  if (evType === "paste") {
    const text =
      ev.clipboardData && typeof ev.clipboardData.getData === "function"
        ? String(ev.clipboardData.getData("text/plain") ?? "")
        : "";
    return EventPayload$PastePayload(text);
  }

  if (ev.detail !== undefined) {
    return EventPayload$CustomPayload(ev.detail);
  }

  return EventPayload$EmptyPayload();
}

// =============================================================================
// Direct Minimal DOM Operations
// =============================================================================

function createDomElement(isSvg, tag) {
  return isSvg
    ? document.createElementNS(SVG_NS, tag)
    : document.createElement(tag);
}

export function create_element(tag) {
  if (!valid_tag_name_js(false, tag)) {
    throw new Error("Invalid HTML tag name: " + tag);
  }
  return createDomElement(false, tag);
}

export function create_svg_element(tag) {
  if (!valid_tag_name_js(true, tag)) {
    throw new Error("Invalid SVG tag name: " + tag);
  }
  return createDomElement(true, tag);
}

export function host_create_checked(ns, tag) {
  const isSvg = Namespace$isSvg(ns);
  if (!valid_tag_name_js(isSvg, tag)) return ElementCreation$InvalidTag();
  return ElementCreation$Created(createDomElement(isSvg, tag));
}

export function create_text(text) {
  return document.createTextNode(text);
}

export function create_comment(text) {
  return document.createComment(text);
}

export function create_container() {
  return document.createDocumentFragment();
}

export function set_text(node, text) {
  if (node.nodeValue !== text) {
    node.nodeValue = text;
  }
  return undefined;
}

export function set_class(node, className) {
  if (typeof node.className === "string") {
    if (className === "") {
      if (node.className !== "") {
        node.className = "";
      }
      if (node.hasAttribute("class")) {
        node.removeAttribute("class");
      }
    } else if (node.className !== className) {
      node.className = className;
    }
  } else {
    if (className === "") {
      if (node.hasAttribute("class")) {
        node.removeAttribute("class");
      }
    } else {
      node.setAttribute("class", className);
    }
  }
  return undefined;
}

export function get_attr(node, name) {
  if (!node || typeof node.hasAttribute !== "function") return Option$None();
  if (!node.hasAttribute(name)) return Option$None();
  const val = node.getAttribute(name);
  return val === null || val === undefined
    ? Option$None()
    : Option$Some(String(val));
}

export function set_attr(node, name, value) {
  return host_write_runtime_attr(node, name, value, true);
}

export function host_write_runtime_attr(node, name, value, hadOld) {
  if (name === "class") return set_class(node, value);
  const isSvg = node?.namespaceURI === SVG_NS;
  if (!valid_attribute_name_js(isSvg, name)) return undefined;
  if (url_attribute_js(isSvg, name) && is_blocked_url(value)) {
    if (!hadOld) return undefined;
    if (
      name.toLowerCase() === "xlink:href" &&
      typeof node.removeAttributeNS === "function"
    ) {
      node.removeAttributeNS(XLINK_NS, "href");
    }
    if (node.hasAttribute(name)) {
      node.removeAttribute(name);
    }
    return undefined;
  }
  if (name === "xlink:href") {
    node.setAttributeNS(XLINK_NS, "xlink:href", value);
    return undefined;
  }
  node.setAttribute(name, value);
  return undefined;
}

export function remove_attr(node, name) {
  if (name === "class") {
    return set_class(node, "");
  }
  if (!valid_attribute_name_js(node?.namespaceURI === SVG_NS, name)) {
    return undefined;
  }
  if (
    name === "xlink:href" &&
    typeof node.removeAttributeNS === "function"
  ) {
    node.removeAttributeNS(XLINK_NS, "href");
  }
  node.removeAttribute(name);
  return undefined;
}

export function set_style(node, name, value) {
  if (!valid_style_name_js(name) || !node.style) {
    return undefined;
  }
  if (
    typeof node.style.setProperty === "function" &&
    (name.charCodeAt(0) === 45 ||
      name.indexOf("-") !== -1 ||
      name === name.toLowerCase())
  ) {
    node.style.setProperty(name, value);
  } else {
    node.style[name] = value;
  }
  return undefined;
}

export function remove_style(node, name) {
  if (!valid_style_name_js(name) || !node.style) {
    return undefined;
  }
  if (
    typeof node.style.removeProperty === "function" &&
    (name.charCodeAt(0) === 45 ||
      name.indexOf("-") !== -1 ||
      name === name.toLowerCase())
  ) {
    node.style.removeProperty(name);
  } else {
    node.style[name] = "";
  }
  return undefined;
}

export function set_prop(node, name, propValue) {
  const raw = unwrapPropValue(propValue);
  if (
    typeof raw === "string" &&
    url_attribute_js(node.namespaceURI === SVG_NS, name) &&
    is_blocked_url(raw)
  ) {
    clearBlockedUrlProp(node, name);
    return undefined;
  }
  if (name === "open" && raw === MODAL_SENTINEL) {
    if (
      node.tagName === "DIALOG" &&
      !node.open &&
      typeof node.showModal === "function"
    ) {
      try {
        node.showModal();
      } catch (_) {
        node.open = true;
      }
    } else {
      node.open = true;
    }
    return undefined;
  }
  if (name === "popoverOpen") {
    applyPopoverState(node, Boolean(raw));
    return undefined;
  }
  if (name === "value") {
    const str = String(raw ?? "");
    if (node.value !== str) {
      node.value = str;
    }
    return undefined;
  }
  if (name === "checked" || name === "selected") {
    const b = Boolean(raw);
    if (node[name] !== b) {
      node[name] = b;
    }
    return undefined;
  }
  node[name] = raw;
  return undefined;
}

export function remove_prop(node, name) {
  if (node.__lui_ctrl) {
    node.__lui_ctrl.delete(name);
  }
  if (node.__lui_prehydrate_dirty) {
    node.__lui_prehydrate_dirty.delete(name);
  }
  if (node.__lui_prehydrate_baseline) {
    node.__lui_prehydrate_baseline.delete(name);
  }
  if (name === "open") {
    if (
      node.tagName === "DIALOG" &&
      node.open &&
      typeof node.close === "function"
    ) {
      node.close();
    } else {
      node.open = false;
    }
    return undefined;
  }
  if (name === "popoverOpen") {
    applyPopoverState(node, false);
    return undefined;
  }
  if (name === "value") {
    node.value = "";
    return undefined;
  }
  if (name === "checked" || name === "selected") {
    node[name] = false;
    return undefined;
  }
  clearReflectedUrlAttr(node, name);
  try {
    delete node[name];
  } catch (_) {
    node[name] = undefined;
  }
  return undefined;
}

function clearReflectedUrlAttr(node, name) {
  const isSvg = Boolean(node && node.namespaceURI === SVG_NS);
  if (!url_attribute_js(isSvg, name)) return;
  const lower = ascii_lower(name);
  if (lower === "xlink:href") {
    if (typeof node.removeAttributeNS === "function") {
      node.removeAttributeNS(XLINK_NS, "href");
    }
    if (typeof node.removeAttribute === "function") {
      node.removeAttribute("xlink:href");
      if (name !== "xlink:href") node.removeAttribute(name);
    }
    return;
  }
  if (typeof node.removeAttribute === "function") {
    node.removeAttribute(lower);
    if (name !== lower) node.removeAttribute(name);
  }
}

export function insert_before(parent, node, refOpt) {
  const ref = Option$isSome(refOpt) ? Option$Some$0(refOpt) : null;
  // Move path (node already has a parent): preserve focus / use moveBefore when available
  if (node.parentNode !== null) {
    if (
      node.isConnected &&
      node.parentNode === parent &&
      typeof parent.moveBefore === "function"
    ) {
      try {
        parent.moveBefore(node, ref);
        return undefined;
      } catch (_) {
        // Fallback to standard insertBefore
      }
    }
    const doc =
      parent.ownerDocument ||
      (typeof document !== "undefined" ? document : null);
    const active = doc ? doc.activeElement : null;
    const shouldRestoreFocus =
      active != null &&
      active !== doc.body &&
      active !== doc.documentElement &&
      typeof node.contains === "function" &&
      node.contains(active);
    parent.insertBefore(node, ref);
    if (
      shouldRestoreFocus &&
      doc.activeElement !== active &&
      typeof active.focus === "function"
    ) {
      try {
        active.focus({ preventScroll: true });
      } catch (_) {
        active.focus();
      }
    }
    return undefined;
  }
  parent.insertBefore(node, ref);
  return undefined;
}

export function append_child(parent, node) {
  parent.appendChild(node);
  return undefined;
}

export function remove_node(parent, node) {
  if (!node) return undefined;
  if (parent && node.parentNode !== parent) return undefined;
  if (
    node.tagName === "DIALOG" &&
    node.open &&
    typeof node.close === "function"
  ) {
    try {
      node.close();
    } catch (_) {
      // Ignore already closed
    }
  }
  host_clear_events(null, node);
  if (parent) {
    parent.removeChild(node);
  } else if (node.parentNode) {
    node.parentNode.removeChild(node);
  }
  return undefined;
}

export function clear_children(parent) {
  if (!parent) return undefined;
  parent.textContent = "";
  return undefined;
}

export function first_child(node) {
  if (node && node.firstChild) {
    return Option$Some(node.firstChild);
  }
  return Option$None();
}

export function next_sibling(node) {
  if (node && node.nextSibling) {
    return Option$Some(node.nextSibling);
  }
  return Option$None();
}

export function first_child_or_end(node, end) {
  return node.firstChild ?? end;
}

export function next_sibling_or_end(node, end) {
  return node.nextSibling ?? end;
}

export function parent_node(node) {
  if (node && node.parentNode) {
    return Option$Some(node.parentNode);
  }
  return Option$None();
}

export function node_type(node) {
  if (!node) return NodeType$OtherNode();
  const t = node.nodeType;
  if (t === 1) return NodeType$ElementNode();
  if (t === 3) return NodeType$TextNode();
  if (t === 8) return NodeType$CommentNode();
  return NodeType$OtherNode();
}

export function tag_name(node) {
  if (!node || node.nodeType !== 1) return "";
  if (typeof node.localName === "string" && node.localName.length > 0) {
    return node.localName;
  }
  return typeof node.tagName === "string" ? node.tagName.toLowerCase() : "";
}

export function text_content(node) {
  if (!node) return "";
  if (node.nodeType === 3 || node.nodeType === 8) {
    return node.nodeValue ?? "";
  }
  return node.textContent ?? "";
}

export function query_selector(selector) {
  if (typeof document === "undefined") return Option$None();
  const el = document.querySelector(selector);
  return el ? Option$Some(el) : Option$None();
}

export function get_element_by_id(id) {
  if (typeof document === "undefined") return Option$None();
  const el = document.getElementById(id);
  return el ? Option$Some(el) : Option$None();
}

export function get_document_body() {
  if (typeof document === "undefined" || !document.body) return Option$None();
  return Option$Some(document.body);
}

// =============================================================================
// Browser Hydration Adoption Helpers (Stale Attr/Style Cleanup & Dirty Controls)
// =============================================================================

function clearBlockedUrlProp(node, name) {
  remove_prop(node, name);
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
      } else if (propName === "open" && raw !== MODAL_SENTINEL && Boolean(raw)) {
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
const SIMPLE_STYLE_TOKEN = /^(?:-?[_a-zA-Z][-_a-zA-Z0-9]*|-?\d+(?:\.\d+)?(?:[a-zA-Z]+|%)?)$/;
// Only independent longhands with a simple specified-value representation.
const SIMPLE_LONGHAND = /^(?:color|background-color|display|visibility|opacity|font-size|line-height|(?:(?:min|max)-)?(?:width|height)|(?:margin|padding)-(?:top|right|bottom|left))$/;
const SIMPLE_LONGHAND_VALUE = /^(?:auto|none|normal|hidden|visible|block|inline|inline-block|flex|grid|black|white|red|green|blue|-?(?:0|[1-9]\d{0,4})(?:\.\d{0,3}[1-9])?(?:px|em|rem|%))$/;
const SIMPLE_OPACITY = /^(?:0(?:\.\d{0,3}[1-9])?|1)$/;

function adoptedAttrKey(name, isSvg) {
  // The preflight excludes HTML names where Unicode folding could differ
  // from the browser's ASCII folding.
  return isSvg ? name : name.toLowerCase();
}

function hasAdoptedAttr(attrs, end, key, isSvg) {
  for (let cur = attrs; cur !== end && List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
    const name = Attr$Attribute$name(List$NonEmpty$first(cur));
    if (adoptedAttrKey(name, isSvg) === key) return true;
  }
  return false;
}

function hasAdoptedStyle(styles, end, name) {
  for (let cur = styles; cur !== end && List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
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
  if (!valid_style_name_js(name) || !SIMPLE_STYLE_TOKEN.test(value)) return false;
  if (name.startsWith("--")) return true;
  if (!SIMPLE_LONGHAND.test(name)) return false;
  if (style.getPropertyValue(name) === value) return true;
  const simpleValue = name === "opacity"
    ? SIMPLE_OPACITY.test(value)
    : !value.startsWith("-0") && SIMPLE_LONGHAND_VALUE.test(value);
  return simpleValue && globalThis.CSS?.supports(name, value) === true;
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

  // Preflight both requested and existing declarations. Nothing below the
  // preflight may decline: the fallback must see the untouched SSR DOM.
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
      (url_attribute_js(isSvg, name) && is_blocked_url(Attr$Attribute$value(attr)))
    ) {
      return false;
    }
    if (attrCount === ADOPTION_SMALL_LIMIT) {
      attrNames = new Set();
      for (let seen = attrs; seen !== cur; seen = List$NonEmpty$rest(seen)) {
        attrNames.add(adoptedAttrKey(Attr$Attribute$name(List$NonEmpty$first(seen)), isSvg));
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

  const hasStyles = List$isNonEmpty(styles);
  const domAttrs = node.attributes;
  let firstStaleAttr = domAttrs.length;
  let hasInlineStyle = false;
  for (let i = 0; i < domAttrs.length; i++) {
    const attr = domAttrs[i];
    const name = attr.name;
    // Leave qualified-name collisions and namespace-aware removal (xlink,
    // xmlns, etc.) to the canonical path.
    if (attr.namespaceURI != null || adoptedAttrKey(name, isSvg) !== name) return false;
    if (name === "style") hasInlineStyle = true;
    if (i < firstStaleAttr && !wantsAdoptedAttr(name, isSvg, className, hasStyles, attrs, attrNames)) {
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
    for (let cur = styles; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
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
        !(styleNames === null ? hasAdoptedStyle(styles, null, name) : styleNames.has(name))
      ) {
        firstStaleStyle = i;
      }
    }
  }

  // Remove in the canonical order. NamedNodeMap is live and shifts after
  // removal; a host returning a snapshot instead just advances the index.
  for (let i = firstStaleAttr; i < domAttrs.length;) {
    const name = domAttrs[i].name;
    if (!wantsAdoptedAttr(name, isSvg, className, hasStyles, attrs, attrNames)) {
      const before = domAttrs.length;
      node.removeAttribute(name);
      if (domAttrs.length < before) continue;
    }
    i++;
  }
  if (hasStyles) {
    for (let i = firstStaleStyle; i < style.length;) {
      const name = style[i];
      if (!(styleNames === null ? hasAdoptedStyle(styles, null, name) : styleNames.has(name))) {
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
    for (let cur = styles; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
      const [name, value] = List$NonEmpty$first(cur);
      if (style.getPropertyValue(name) !== value) style.setProperty(name, value);
    }
  }
  return true;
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
  } else if (domTag !== tag && ascii_lower(domTag) !== ascii_lower(tag)) {
    return false;
  }
  if (Option$isSome(expectedId)) {
    const actual = existing.getAttribute("id");
    return actual !== null && actual === Option$Some$0(expectedId);
  }
  return true;
}

// =============================================================================
// Controlled Properties, Caret Preservation, and Top-Layer Commit
// =============================================================================

function applyPopoverState(node, shouldOpen) {
  try {
    const isOpen =
      typeof node.matches === "function"
        ? node.matches(":popover-open")
        : false;
    if (shouldOpen && !isOpen && typeof node.showPopover === "function") {
      node.showPopover();
    } else if (
      !shouldOpen &&
      isOpen &&
      typeof node.hidePopover === "function"
    ) {
      node.hidePopover();
    }
  } catch (_) {
    // Popover API unsupported or node disconnected
  }
}

function mapCaretPosition(prevVal, nextVal, prevPos) {
  if (prevPos == null) return nextVal.length;
  const oldLen = prevVal.length;
  const newLen = nextVal.length;
  let prefix = 0;
  const minLen = oldLen < newLen ? oldLen : newLen;
  while (
    prefix < minLen &&
    prevVal.charCodeAt(prefix) === nextVal.charCodeAt(prefix)
  ) {
    prefix++;
  }
  if (prevPos <= prefix) {
    return prevPos;
  }
  let suffix = 0;
  while (
    suffix < minLen - prefix &&
    prevVal.charCodeAt(oldLen - 1 - suffix) ===
      nextVal.charCodeAt(newLen - 1 - suffix)
  ) {
    suffix++;
  }
  const distFromEnd = oldLen - prevPos;
  if (distFromEnd <= suffix) {
    return Math.max(0, newLen - distFromEnd);
  }
  return Math.min(newLen, Math.max(prefix, newLen - suffix));
}

function writeControlledValue(node, nextVal) {
  const str = String(nextVal ?? "");
  const prevVal = String(node.value ?? "");
  if (prevVal === str) return;

  const doc =
    node.ownerDocument || (typeof document !== "undefined" ? document : null);
  const isFocused = doc && doc.activeElement === node;
  if (isFocused && typeof node.selectionStart === "number") {
    const start = node.selectionStart;
    const end = node.selectionEnd;
    const dir = node.selectionDirection || "none";
    node.value = str;
    try {
      const nextStart = mapCaretPosition(prevVal, str, start);
      const nextEnd =
        start === end ? nextStart : mapCaretPosition(prevVal, str, end);
      node.setSelectionRange(nextStart, nextEnd, dir);
    } catch (_) {
      // Some input types (email/number/date) do not support setSelectionRange
    }
  } else {
    node.value = str;
  }
}

function scheduleControlledRestore(state, node) {
  if (state.pendingRestore.has(node)) return;
  state.pendingRestore.add(node);
  if (state.restoreScheduled) return;
  state.restoreScheduled = true;
  const run = () => {
    state.restoreScheduled = false;
    if (state.disposed) {
      state.pendingRestore.clear();
      return;
    }
    // Wait one more microtask after runtime flush microtask
    queueMicro(() => {
      if (state.disposed) {
        state.pendingRestore.clear();
        return;
      }
      for (const target of state.pendingRestore) {
        if (
          !target.isConnected ||
          !target.__lui_ctrl ||
          target.__lui_ctrl_owner !== state ||
          target.__lui_composing
        ) {
          continue;
        }
        const ctrl = target.__lui_ctrl;
        if (ctrl.has("value")) {
          writeControlledValue(target, ctrl.get("value"));
        }
        if (ctrl.has("checked")) {
          const desired = Boolean(ctrl.get("checked"));
          if (target.checked !== desired) target.checked = desired;
        }
        if (ctrl.has("selected")) {
          const desired = Boolean(ctrl.get("selected"));
          if (target.selected !== desired) target.selected = desired;
        }
      }
      state.pendingRestore.clear();
    });
  };
  queueMicro(run);
}

const queueMicro =
  typeof globalThis.queueMicrotask === "function"
    ? (fn) => globalThis.queueMicrotask(fn)
    : (fn) => {
        Promise.resolve().then(fn);
      };

function ensureControlledListeners(state) {
  if (
    state.controlledAttached ||
    !state.container ||
    typeof state.container.addEventListener !== "function"
  ) {
    return;
  }
  state.controlledAttached = true;

  const onCompStart = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl && t.__lui_ctrl_owner === state) {
      t.__lui_composing = true;
    }
  };
  const onCompEnd = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl && t.__lui_ctrl_owner === state) {
      t.__lui_composing = false;
      if (t.__lui_ctrl.has("value")) {
        scheduleControlledRestore(state, t);
      }
    }
  };
  const onInputOrChange = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl && t.__lui_ctrl_owner === state && !t.__lui_composing) {
      if (t.__lui_prehydrate_dirty) {
        // Post-hydration user interaction yields back to standard controlled-input semantics.
        if (t.__lui_prehydrate_baseline) {
          for (const [k, baseline] of t.__lui_prehydrate_baseline.entries()) {
            t.__lui_ctrl.set(k, baseline);
          }
          t.__lui_prehydrate_baseline.clear();
        }
        t.__lui_prehydrate_dirty.clear();
      }
      scheduleControlledRestore(state, t);
    }
  };

  state.container.addEventListener("compositionstart", onCompStart, true);
  state.container.addEventListener("compositionend", onCompEnd, true);
  state.container.addEventListener("input", onInputOrChange, false);
  state.container.addEventListener("change", onInputOrChange, false);

  state.controlledCleanup = () => {
    state.container.removeEventListener("compositionstart", onCompStart, true);
    state.container.removeEventListener("compositionend", onCompEnd, true);
    state.container.removeEventListener("input", onInputOrChange, false);
    state.container.removeEventListener("change", onInputOrChange, false);
  };
}

// =============================================================================
// Delegated Event Engine & Host Controller (Nested-Root Isolated)
// =============================================================================

function applyDragDropOptions(evType, domEvent, opts) {
  if (!opts || !domEvent || !domEvent.dataTransfer) return;
  const dt = domEvent.dataTransfer;
  if (evType === "dragstart") {
    let cur = EventOptions$EventOptions$drag_data(opts);
    while (List$isNonEmpty(cur)) {
      const pair = List$NonEmpty$first(cur);
      try {
        dt.setData(pair[0], pair[1]);
      } catch (_) {
        // Ignore invalid drag type
      }
      cur = List$NonEmpty$rest(cur);
    }
    const effectAllowed = EventOptions$EventOptions$effect_allowed(opts);
    if (effectAllowed) {
      dt.effectAllowed = effectAllowed;
    }
  } else if (
    evType === "dragover" ||
    evType === "dragenter" ||
    evType === "drop"
  ) {
    let cur = EventOptions$EventOptions$drop_accepts(opts);
    if (List$isNonEmpty(cur)) {
      const types = dt.types ? Array.from(dt.types) : [];
      let accepted = false;
      while (List$isNonEmpty(cur)) {
        const want = List$NonEmpty$first(cur);
        if (want === "*" || types.includes(want)) {
          accepted = true;
          break;
        }
        cur = List$NonEmpty$rest(cur);
      }
      if (accepted) {
        domEvent.preventDefault();
        const dropEffect = EventOptions$EventOptions$drop_effect(opts);
        if (dropEffect) {
          dt.dropEffect = dropEffect;
        }
      }
    }
  }
}

function applyDispatchOutcome(node, evType, domEvent, res) {
  const handled = Boolean(EventDispatchResult$EventDispatchResult$handled(res));
  const preventDefault =
    EventDispatchResult$EventDispatchResult$prevent_default(res);
  const capturePointer = Boolean(
    EventDispatchResult$EventDispatchResult$capture_pointer(res),
  );
  if (
    PreventDefault$isPreventAlways(preventDefault) ||
    (handled && PreventDefault$isPreventOnHandled(preventDefault)) ||
    (evType === "submit" && handled)
  ) {
    domEvent.preventDefault();
  }
  if (
    handled &&
    capturePointer &&
    domEvent.pointerId != null &&
    typeof node.setPointerCapture === "function"
  ) {
    try {
      node.setPointerCapture(domEvent.pointerId);
    } catch (_) {
      // Ignore if pointer already released
    }
  }
  return handled;
}

function invokeNodeHandler(state, node, evType, domEvent) {
  if (node.__lui_ev_owner !== state) return false;
  const evStore = node.__lui_ev;
  if (!evStore) return false;

  const mode = node.__lui_ev_mode;
  let opts;
  let dispatch;
  if (mode === EV_MODE_MAP) {
    const entry = evStore[evType];
    if (!entry) return false;
    opts = entry.options;
    dispatch = entry.handler;
  } else if (mode === EV_MODE_RECORD || mode === EV_MODE_LIVE) {
    const options = mode === EV_MODE_LIVE
      ? live_event_options(evStore, evType)
      : HostEventRecord$HostEventRecord$options_for(evStore)(evType);
    if (!Option$isSome(options)) return false;
    opts = Option$Some$0(options);
  } else {
    return false;
  }

  if (
    opts &&
    PreventDefault$isPreventAlways(
      EventOptions$EventOptions$prevent_default(opts),
    )
  ) {
    domEvent.preventDefault();
  }
  applyDragDropOptions(evType, domEvent, opts);

  const payload = extract_event_payload(evType, domEvent, node);
  const result = mode === EV_MODE_LIVE
    ? dispatch_live_event(evStore, evType, payload)
    : mode === EV_MODE_RECORD
      ? HostEventRecord$HostEventRecord$dispatch(evStore)(evType, payload)
      : dispatch(payload);
  return applyDispatchOutcome(node, evType, domEvent, result);
}

function dispatchDelegatedEvent(state, evType, domEvent) {
  if (state.disposed) return;
  const root = state.container;
  let target = domEvent.target;
  if (target && target.nodeType !== 1) {
    target = target.parentNode;
  }

  // Shadow DOM fallback only when target is a shadow host; avoids array allocation on hot path
  if (
    target &&
    target.shadowRoot &&
    typeof domEvent.composedPath === "function"
  ) {
    const path = domEvent.composedPath();
    for (let i = 0; i < path.length; i++) {
      const node = path[i];
      if (node && node.__lui_ev && node.__lui_ev_owner === state) {
        if (invokeNodeHandler(state, node, evType, domEvent)) {
          return;
        }
      }
      if (node === root) break;
    }
    return;
  }

  // Zero-allocation walk from target up to container, ignoring nodes owned by nested roots.
  let cur = target;
  while (cur) {
    if (cur.__lui_ev && cur.__lui_ev_owner === state) {
      if (invokeNodeHandler(state, cur, evType, domEvent)) {
        return;
      }
    }
    if (cur === root) break;
    cur = cur.parentNode;
  }
}

function ensureDelegated(state, evType) {
  if (state.listening.has(evType)) return;
  if (
    !state.container ||
    typeof state.container.addEventListener !== "function"
  ) {
    return;
  }
  state.listening.add(evType);

  let listener;
  if (evType === "pointermove") {
    listener = (domEvent) => {
      if (state.disposed) return;
      if (typeof globalThis.requestAnimationFrame !== "function") {
        dispatchDelegatedEvent(state, evType, domEvent);
        return;
      }
      if (state.pointerMoveRaf === null) {
        dispatchDelegatedEvent(state, evType, domEvent);
        state.pointerMoveRaf = globalThis.requestAnimationFrame(() => {
          state.pointerMoveRaf = null;
          const queued = state.queuedPointerMove;
          state.queuedPointerMove = null;
          if (queued && !state.disposed) {
            dispatchDelegatedEvent(state, evType, queued);
          }
        });
      } else {
        state.queuedPointerMove = domEvent;
      }
    };
  } else {
    listener = (domEvent) => {
      dispatchDelegatedEvent(state, evType, domEvent);
    };
  }

  state.delegatedListeners.set(evType, listener);
  state.container.addEventListener(evType, listener, true);
}

function attachDirectListener(state, node, evType) {
  let map = node.__lui_direct;
  if (map && node.__lui_direct_owner && node.__lui_direct_owner !== state) {
    clearDirectListenersOnNode(node.__lui_direct_owner, node);
    map = null;
  }
  if (!map) {
    map = new Map();
    node.__lui_direct = map;
    node.__lui_direct_owner = state;
  }
  if (map.has(evType)) return;
  const listener = (domEvent) => {
    if (state && state.disposed) return;
    if (node.__lui_ev_owner !== state) return;
    invokeNodeHandler(state, node, evType, domEvent);
  };
  map.set(evType, listener);
  // Native options are fixed; dispatch reads the current Gleam options.
  node.addEventListener(evType, listener, false);
  if (state) {
    state.directNodes.add(node);
  }
}

function detachDirectListener(state, node, evType) {
  const map = node.__lui_direct;
  if (!map) return;
  if (state && node.__lui_direct_owner && node.__lui_direct_owner !== state) {
    return;
  }
  const listener = map.get(evType);
  if (listener) {
    node.removeEventListener(evType, listener, false);
    map.delete(evType);
    if (map.size === 0) {
      const owner = node.__lui_direct_owner || state || null;
      node.__lui_direct = null;
      node.__lui_direct_owner = null;
      if (owner) owner.directNodes.delete(node);
    }
  }
}

function clearDirectListenersOnNode(state, node) {
  if (!node) return;
  const map = node.__lui_direct;
  if (map) {
    if (state && node.__lui_direct_owner && node.__lui_direct_owner !== state) {
      return;
    }
    const owner = node.__lui_direct_owner || state || null;
    for (const [evType, listener] of map.entries()) {
      node.removeEventListener(evType, listener, false);
    }
    map.clear();
    node.__lui_direct = null;
    node.__lui_direct_owner = null;
    if (owner) owner.directNodes.delete(node);
  }
}

// =============================================================================
// Document Head Manager (refcounted shell baseline + data-eui reconciliation)
// =============================================================================

let activeHostCount = 0;
let headRetainHook = undefined;
let headReleaseHook = undefined;
let headMountCount = 0;
let headBaseline = null;
const managedHtmlClasses = /*#__PURE__*/ new Set();
const managedBodyClasses = /*#__PURE__*/ new Set();
const managedHtmlData = /*#__PURE__*/ new Map();
const managedBodyData = /*#__PURE__*/ new Map();

export function enable_dom_head() {
  if (headRetainHook === undefined) {
    headRetainHook = retainHeadBaseline;
    headReleaseHook = releaseHeadBaseline;
    if (activeHostCount > 0 && headMountCount === 0) {
      retainHeadBaseline();
      headMountCount = activeHostCount;
    }
  }
  return apply_document_head;
}

function retainHeadBaseline() {
  if (typeof document === "undefined") return;
  if (headMountCount === 0) {
    const htmlEl = document.documentElement;
    headBaseline = {
      title: document.title,
      lang: htmlEl ? htmlEl.getAttribute("lang") : null,
      dir: htmlEl ? htmlEl.getAttribute("dir") : null,
    };
  }
  headMountCount += 1;
}

function releaseHeadBaseline() {
  if (typeof document === "undefined" || headMountCount === 0) return;
  headMountCount -= 1;
  if (headMountCount === 0 && headBaseline) {
    document.title = headBaseline.title;
    const htmlEl = document.documentElement;
    if (htmlEl) {
      if (headBaseline.lang === null) htmlEl.removeAttribute("lang");
      else htmlEl.setAttribute("lang", headBaseline.lang);
      if (headBaseline.dir === null) htmlEl.removeAttribute("dir");
      else htmlEl.setAttribute("dir", headBaseline.dir);
      for (const cls of managedHtmlClasses) {
        htmlEl.classList.remove(cls);
      }
      for (const [k, prev] of managedHtmlData.entries()) {
        if (prev === null) htmlEl.removeAttribute(k);
        else htmlEl.setAttribute(k, prev);
      }
    }
    const bodyEl = document.body;
    if (bodyEl) {
      for (const cls of managedBodyClasses) {
        bodyEl.classList.remove(cls);
      }
      for (const [k, prev] of managedBodyData.entries()) {
        if (prev === null) bodyEl.removeAttribute(k);
        else bodyEl.setAttribute(k, prev);
      }
    }
    managedHtmlClasses.clear();
    managedBodyClasses.clear();
    managedHtmlData.clear();
    managedBodyData.clear();
    if (document.head) {
      const owned = document.head.querySelectorAll("[data-eui]");
      for (let i = 0; i < owned.length; i++) {
        owned[i].remove();
      }
    }
    headBaseline = null;
  }
}

function applyDocumentHeadImpl(head, adoptExistingSsrClasses) {
  if (typeof document === "undefined" || !head) return undefined;
  if (headBaseline === null) {
    const htmlEl = document.documentElement;
    headBaseline = {
      title: document.title,
      lang: htmlEl ? htmlEl.getAttribute("lang") : null,
      dir: htmlEl ? htmlEl.getAttribute("dir") : null,
    };
  }

  // Title
  const titleOpt = ResolvedHead$ResolvedHead$title(head);
  if (Option$isSome(titleOpt)) {
    const nextTitle = Option$Some$0(titleOpt);
    if (document.title !== nextTitle) {
      document.title = nextTitle;
    }
  } else if (headBaseline && document.title !== headBaseline.title) {
    document.title = headBaseline.title;
  }

  // html lang, dir, classes & data-*
  const htmlEl = document.documentElement;
  if (htmlEl) {
    const langOpt = ResolvedHead$ResolvedHead$lang(head);
    if (Option$isSome(langOpt)) {
      htmlEl.setAttribute("lang", Option$Some$0(langOpt));
    } else if (headBaseline) {
      if (headBaseline.lang === null) htmlEl.removeAttribute("lang");
      else htmlEl.setAttribute("lang", headBaseline.lang);
    }

    const dirOpt = ResolvedHead$ResolvedHead$dir(head);
    if (Option$isSome(dirOpt)) {
      htmlEl.setAttribute(
        "dir",
        Direction$isLtr(Option$Some$0(dirOpt)) ? "ltr" : "rtl",
      );
    } else if (headBaseline) {
      if (headBaseline.dir === null) htmlEl.removeAttribute("dir");
      else htmlEl.setAttribute("dir", headBaseline.dir);
    }

    // html classes: only mark classes as managed when lui added them (or adopted
    // from initial SSR head on a hydrating host), preserving pre-existing shell classes.
    const nextHtmlClasses = new Set(
      listToArray(ResolvedHead$ResolvedHead$html_classes(head)),
    );
    for (const cls of managedHtmlClasses) {
      if (!nextHtmlClasses.has(cls)) {
        htmlEl.classList.remove(cls);
        managedHtmlClasses.delete(cls);
      }
    }
    for (const cls of nextHtmlClasses) {
      if (!cls) continue;
      if (!htmlEl.classList.contains(cls)) {
        htmlEl.classList.add(cls);
        managedHtmlClasses.add(cls);
      } else if (adoptExistingSsrClasses) {
        managedHtmlClasses.add(cls);
      }
    }

    // html data-*
    const rawHtmlData = listToArray(ResolvedHead$ResolvedHead$html_data(head));
    const nextHtmlData = new Map();
    for (let i = 0; i < rawHtmlData.length; i++) {
      const [k, v] = rawHtmlData[i];
      if (!valid_data_attribute_js(k)) continue;
      nextHtmlData.set(ascii_lower(k), v);
    }
    for (const [k, prev] of managedHtmlData.entries()) {
      if (!nextHtmlData.has(k)) {
        if (prev === null) htmlEl.removeAttribute(k);
        else htmlEl.setAttribute(k, prev);
        managedHtmlData.delete(k);
      }
    }
    for (const [k, v] of nextHtmlData.entries()) {
      if (!managedHtmlData.has(k)) {
        managedHtmlData.set(k, htmlEl.getAttribute(k));
      }
      htmlEl.setAttribute(k, v);
    }
  }

  // body classes & data-*
  const bodyEl = document.body;
  if (bodyEl) {
    const nextBodyClasses = new Set(
      listToArray(ResolvedHead$ResolvedHead$body_classes(head)),
    );
    for (const cls of managedBodyClasses) {
      if (!nextBodyClasses.has(cls)) {
        bodyEl.classList.remove(cls);
        managedBodyClasses.delete(cls);
      }
    }
    for (const cls of nextBodyClasses) {
      if (!cls) continue;
      if (!bodyEl.classList.contains(cls)) {
        bodyEl.classList.add(cls);
        managedBodyClasses.add(cls);
      } else if (adoptExistingSsrClasses) {
        managedBodyClasses.add(cls);
      }
    }

    const rawBodyData = listToArray(ResolvedHead$ResolvedHead$body_data(head));
    const nextBodyData = new Map();
    for (let i = 0; i < rawBodyData.length; i++) {
      const [k, v] = rawBodyData[i];
      if (!valid_data_attribute_js(k)) continue;
      nextBodyData.set(ascii_lower(k), v);
    }
    for (const [k, prev] of managedBodyData.entries()) {
      if (!nextBodyData.has(k)) {
        if (prev === null) bodyEl.removeAttribute(k);
        else bodyEl.setAttribute(k, prev);
        managedBodyData.delete(k);
      }
    }
    for (const [k, v] of nextBodyData.entries()) {
      if (!managedBodyData.has(k)) {
        managedBodyData.set(k, bodyEl.getAttribute(k));
      }
      bodyEl.setAttribute(k, v);
    }
  }

  // Reconcile managed <meta>, <link>, <script type="application/ld+json"> in document.head
  const headEl = document.head;
  if (!headEl) return undefined;

  const existingById = new Map();
  const owned = headEl.querySelectorAll("[data-eui]");
  for (let i = 0; i < owned.length; i++) {
    const el = owned[i];
    existingById.set(el.getAttribute("data-eui"), el);
  }
  const seenIds = new Set();

  // Metas
  const metas = listToArray(ResolvedHead$ResolvedHead$metas(head));
  for (let i = 0; i < metas.length; i++) {
    const m = metas[i];
    const mIdentity = MetaTag$MetaTag$identity(m);
    const mName = MetaTag$MetaTag$name(m);
    const mProperty = MetaTag$MetaTag$property(m);
    const mContent = MetaTag$MetaTag$content(m);
    seenIds.add(mIdentity);
    let el = existingById.get(mIdentity);
    if (!el || el.tagName !== "META") {
      if (el) el.remove();
      el = document.createElement("meta");
      el.setAttribute("data-eui", mIdentity);
      headEl.appendChild(el);
    }
    if (Option$isSome(mName)) el.setAttribute("name", Option$Some$0(mName));
    else el.removeAttribute("name");
    if (Option$isSome(mProperty))
      el.setAttribute("property", Option$Some$0(mProperty));
    else el.removeAttribute("property");
    el.setAttribute("content", mContent);
  }

  // Links
  const links = listToArray(ResolvedHead$ResolvedHead$links(head));
  for (let i = 0; i < links.length; i++) {
    const l = links[i];
    const lHref = LinkTag$LinkTag$href(l);
    if (is_blocked_url(lHref)) continue;
    const lIdentity = LinkTag$LinkTag$identity(l);
    const lRel = LinkTag$LinkTag$rel(l);
    seenIds.add(lIdentity);
    let el = existingById.get(lIdentity);
    if (!el || el.tagName !== "LINK") {
      if (el) el.remove();
      el = document.createElement("link");
      el.setAttribute("data-eui", lIdentity);
      headEl.appendChild(el);
    }
    el.setAttribute("rel", lRel);
    el.setAttribute("href", lHref);
    const attrs = listToArray(LinkTag$LinkTag$attrs(l));
    const nextAttrNames = new Set(["rel", "href", "data-eui"]);
    for (let j = 0; j < attrs.length; j++) {
      const [k, v] = attrs[j];
      if (!allow_head_link_attr(k, v)) continue;
      nextAttrNames.add(ascii_lower(k));
      el.setAttribute(k, v);
    }
    if (el.attributes) {
      const existingNames = [];
      for (let j = 0; j < el.attributes.length; j++) {
        const attrName = el.attributes[j].name;
        if (!nextAttrNames.has(ascii_lower(attrName))) {
          existingNames.push(attrName);
        }
      }
      for (let j = 0; j < existingNames.length; j++) {
        el.removeAttribute(existingNames[j]);
      }
    }
  }

  // JSON-LD scripts
  const jsonLds = listToArray(ResolvedHead$ResolvedHead$json_lds(head));
  for (let i = 0; i < jsonLds.length; i++) {
    const j = jsonLds[i];
    const jIdentity = JsonLdTag$JsonLdTag$identity(j);
    const jJson = JsonLdTag$JsonLdTag$json(j);
    seenIds.add(jIdentity);
    let el = existingById.get(jIdentity);
    if (!el || el.tagName !== "SCRIPT") {
      if (el) el.remove();
      el = document.createElement("script");
      el.setAttribute("type", "application/ld+json");
      el.setAttribute("data-eui", jIdentity);
      headEl.appendChild(el);
    }
    if (el.textContent !== jJson) {
      el.textContent = jJson;
    }
  }

  // Remove stale managed tags
  for (const [id, el] of existingById.entries()) {
    if (!seenIds.has(id)) {
      el.remove();
    }
  }

  return undefined;
}

export function apply_document_head(head) {
  return applyDocumentHeadImpl(head, false);
}

export function apply_document_head_for_host(state, head) {
  const adoptSsr = Boolean(state && state.hydrating && !state.headApplied);
  if (state) {
    state.headApplied = true;
  }
  return applyDocumentHeadImpl(head, adoptSsr);
}

// =============================================================================
// BrowserHost State Lifecycle API (called from lui/html/browser_host.gleam)
// =============================================================================

export function create_host_state(container) {
  activeHostCount += 1;
  if (headRetainHook !== undefined) headRetainHook();
  return {
    container,
    hydrating: false,
    headApplied: false,
    listening: new Set(),
    delegatedListeners: new Map(),
    directNodes: new Set(),
    openDialogs: new Set(),
    pendingTopLayer: new Map(),
    pendingRestore: new Set(),
    restoreScheduled: false,
    controlledAttached: false,
    controlledCleanup: null,
    pointerMoveRaf: null,
    queuedPointerMove: null,
    disposed: false,
  };
}

export function set_host_hydrating(state) {
  if (state) {
    state.hydrating = true;
  }
  return undefined;
}

export function host_set_prop(state, node, name, propValue) {
  const raw = unwrapPropValue(propValue);
  if (
    typeof raw === "string" &&
    url_attribute_js(node.namespaceURI === SVG_NS, name) &&
    is_blocked_url(raw)
  ) {
    clearBlockedUrlProp(node, name);
    return undefined;
  }

  if (is_controlled_prop(name)) {
    ensureControlledListeners(state);
    if (!node.__lui_ctrl) {
      node.__lui_ctrl = new Map();
    }
    node.__lui_ctrl_owner = state;

    if (
      node.__lui_prehydrate_dirty &&
      node.__lui_prehydrate_dirty.has(name)
    ) {
      if (!node.__lui_prehydrate_baseline) {
        node.__lui_prehydrate_baseline = new Map();
      }
      if (!node.__lui_prehydrate_baseline.has(name)) {
        // First hydration write: record SSR baseline and preserve user's dirty edit.
        node.__lui_prehydrate_baseline.set(name, raw);
        const dirtyVal = node.__lui_prehydrate_dirty.get(name);
        node.__lui_ctrl.set(name, dirtyVal);
        return undefined;
      }
      const baseline = node.__lui_prehydrate_baseline.get(name);
      if (Object.is(raw, baseline)) {
        return undefined;
      }
      // Explicit subsequent model update: yield to the model and clear dirty preservation.
      node.__lui_prehydrate_dirty.delete(name);
      node.__lui_prehydrate_baseline.delete(name);
    }

    node.__lui_ctrl.set(name, raw);

    if (name === "value") {
      if (!node.__lui_composing) {
        writeControlledValue(node, raw);
      }
      return undefined;
    }
    if (name === "checked" || name === "selected") {
      const b = Boolean(raw);
      if (node[name] !== b) node[name] = b;
      return undefined;
    }
    if (name === "open") {
      if (node.tagName === "DIALOG") {
        if (raw === MODAL_SENTINEL) {
          state.pendingTopLayer.set(node, {
            kind: "dialog",
            modal: true,
            open: true,
          });
          state.openDialogs.add(node);
        } else if (Boolean(raw)) {
          state.pendingTopLayer.set(node, {
            kind: "dialog",
            modal: false,
            open: true,
          });
          state.openDialogs.add(node);
        } else {
          state.pendingTopLayer.delete(node);
          state.openDialogs.delete(node);
          if (node.open && typeof node.close === "function") {
            node.close();
          } else {
            node.open = false;
          }
        }
      } else {
        const b = Boolean(raw);
        if (node.open !== b) node.open = b;
      }
      return undefined;
    }
    if (name === "popoverOpen") {
      state.pendingTopLayer.set(node, {
        kind: "popover",
        open: Boolean(raw),
      });
      return undefined;
    }
  }

  node[name] = raw;
  return undefined;
}

export function host_remove_prop(state, node, name) {
  if (name === "open") {
    state.pendingTopLayer.delete(node);
    state.openDialogs.delete(node);
  } else if (name === "popoverOpen") {
    state.pendingTopLayer.delete(node);
  }
  return remove_prop(node, name);
}

export function host_set_event(state, node, evType, options, handler) {
  let evStore = node.__lui_ev;
  if (
    !evStore ||
    node.__lui_ev_mode !== EV_MODE_MAP ||
    node.__lui_ev_owner !== state
  ) {
    clearDirectListenersOnNode(null, node);
    evStore = Object.create(null);
    node.__lui_ev = evStore;
    node.__lui_ev_mode = EV_MODE_MAP;
    node.__lui_ev_owner = state;
  }
  evStore[evType] = { options, handler };
  if (is_direct_event(evType)) {
    attachDirectListener(state, node, evType);
  } else if (!state.listening.has(evType)) {
    ensureDelegated(state, evType);
  }
  return undefined;
}

export function host_remove_event(state, node, evType) {
  if (node.__lui_ev_owner === state) {
    const evStore = node.__lui_ev;
    if (evStore && node.__lui_ev_mode === EV_MODE_MAP) {
      delete evStore[evType];
    }
  }
  if (is_direct_event(evType)) {
    detachDirectListener(state, node, evType);
  }
  return undefined;
}

export function host_clear_events(state, node) {
  if (!node) return undefined;
  if (node.__lui_ev_owner === state || state === null) {
    node.__lui_ev = null;
    node.__lui_ev_mode = EV_MODE_MAP;
    node.__lui_ev_owner = null;
  }
  clearDirectListenersOnNode(state, node);
  return undefined;
}

export function host_set_event_record(state, node, optRecord, _isFirst) {
  if (Option$isNone(optRecord)) return host_clear_events(state, node);
  const rec = Option$Some$0(optRecord);
  const prevOwner = node.__lui_ev_owner;
  if (prevOwner && prevOwner !== state) clearDirectListenersOnNode(prevOwner, node);
  node.__lui_ev = rec;
  node.__lui_ev_mode = EV_MODE_RECORD;
  node.__lui_ev_owner = state;

  reconcileEventListeners(
    state,
    node,
    HostEventRecord$HostEventRecord$event_names(rec),
  );
  return undefined;
}

export function host_bind_live_events(state, node, binding, namesChanged) {
  const prevOwner = node.__lui_ev_owner;
  if (
    !namesChanged &&
    prevOwner === state &&
    node.__lui_ev_mode === EV_MODE_LIVE
  ) {
    node.__lui_ev = binding;
    return undefined;
  }
  if (prevOwner && prevOwner !== state) clearDirectListenersOnNode(prevOwner, node);
  node.__lui_ev = binding;
  node.__lui_ev_mode = EV_MODE_LIVE;
  node.__lui_ev_owner = state;
  reconcileEventListeners(state, node, live_event_names(binding));
  return undefined;
}

function reconcileEventListeners(state, node, names) {
  let cur = names;
  let directNeeded = null;
  while (List$isNonEmpty(cur)) {
    const evType = List$NonEmpty$first(cur);
    if (is_direct_event(evType)) {
      if (directNeeded === null) directNeeded = new Set();
      directNeeded.add(evType);
      attachDirectListener(state, node, evType);
    } else if (!state.listening.has(evType)) {
      ensureDelegated(state, evType);
    }
    cur = List$NonEmpty$rest(cur);
  }

  // Clean up any previously attached direct listener no longer present in event_names
  const existingDirect = node.__lui_direct;
  if (existingDirect) {
    for (const evType of existingDirect.keys()) {
      if (directNeeded === null || !directNeeded.has(evType)) {
        detachDirectListener(state, node, evType);
      }
    }
  }
}

export function host_remove_node(state, parent, node) {
  if (!node) return undefined;
  if (parent && node.parentNode !== parent) return undefined;
  // O(1) direct per-node cleanup (subtree direct listeners & open dialogs are released via kernel.release_node)
  if (state.openDialogs.has(node)) {
    if (node.open && typeof node.close === "function") {
      try {
        node.close();
      } catch (_) {
        // Ignore already closed
      }
    }
    state.openDialogs.delete(node);
    state.pendingTopLayer.delete(node);
  }
  host_clear_events(state, node);
  if (state.pendingRestore.size > 0) {
    state.pendingRestore.delete(node);
  }
  if (parent) {
    parent.removeChild(node);
  } else if (node.parentNode) {
    node.parentNode.removeChild(node);
  }
  return undefined;
}

export function host_clear_children(state, parent) {
  if (!parent) return undefined;
  if (parent === state.container) {
    if (state.openDialogs.size > 0) {
      for (const dlg of state.openDialogs) {
        if (dlg.open && typeof dlg.close === "function") {
          try {
            dlg.close();
          } catch (_) {
            // Ignore
          }
        }
      }
      state.openDialogs.clear();
      state.pendingTopLayer.clear();
    }
    if (state.directNodes.size > 0) {
      for (const dn of state.directNodes) {
        host_clear_events(state, dn);
      }
      state.directNodes.clear();
    }
    state.pendingRestore.clear();
  }
  parent.textContent = "";
  return undefined;
}

export function host_commit(state) {
  if (state.pendingTopLayer.size === 0) return undefined;
  const scrollX = typeof window !== "undefined" ? window.scrollX || 0 : 0;
  const scrollY = typeof window !== "undefined" ? window.scrollY || 0 : 0;

  const entries = Array.from(state.pendingTopLayer.entries());
  state.pendingTopLayer.clear();
  if (entries.length > 1) {
    entries.sort(([a], [b]) => {
      if (a === b) return 0;
      if (typeof a.compareDocumentPosition === "function") {
        const pos = a.compareDocumentPosition(b);
        return pos & 4 ? -1 : pos & 2 ? 1 : 0;
      }
      return 0;
    });
  }

  for (let i = 0; i < entries.length; i++) {
    const [node, op] = entries[i];
    if (!node.isConnected) continue;
    if (op.kind === "dialog") {
      if (op.modal) {
        if (
          node.open &&
          typeof node.matches === "function" &&
          !node.matches(":modal")
        ) {
          if (typeof node.close === "function") node.close();
        }
        if (!node.open && typeof node.showModal === "function") {
          try {
            node.showModal();
          } catch (_) {
            node.open = true;
          }
        }
      } else if (op.open) {
        if (
          node.open &&
          typeof node.matches === "function" &&
          node.matches(":modal")
        ) {
          if (typeof node.close === "function") node.close();
        }
        if (!node.open) {
          if (typeof node.show === "function") {
            try {
              node.show();
            } catch (_) {
              node.open = true;
            }
          } else {
            node.open = true;
          }
        }
      }
    } else if (op.kind === "popover") {
      applyPopoverState(node, op.open);
    }
  }

  if (
    typeof window !== "undefined" &&
    typeof window.scrollTo === "function" &&
    (window.scrollX !== scrollX || window.scrollY !== scrollY)
  ) {
    window.scrollTo(scrollX, scrollY);
  }
  return undefined;
}

export function host_dispose(state) {
  if (state.disposed) return undefined;
  state.disposed = true;

  if (state.pointerMoveRaf !== null) {
    if (typeof globalThis.cancelAnimationFrame === "function") {
      globalThis.cancelAnimationFrame(state.pointerMoveRaf);
    }
    state.pointerMoveRaf = null;
    state.queuedPointerMove = null;
  }

  if (
    state.container &&
    typeof state.container.removeEventListener === "function"
  ) {
    for (const [evType, listener] of state.delegatedListeners.entries()) {
      state.container.removeEventListener(evType, listener, true);
    }
  }
  state.delegatedListeners.clear();
  state.listening.clear();

  for (const node of state.directNodes) {
    host_clear_events(state, node);
  }
  state.directNodes.clear();

  for (const dlg of state.openDialogs) {
    if (dlg.open && typeof dlg.close === "function") {
      try {
        dlg.close();
      } catch (_) {
        // Ignore
      }
    }
  }
  state.openDialogs.clear();
  state.pendingTopLayer.clear();
  state.pendingRestore.clear();

  if (state.controlledCleanup) {
    state.controlledCleanup();
    state.controlledCleanup = null;
  }

  activeHostCount = activeHostCount > 0 ? activeHostCount - 1 : 0;
  if (headReleaseHook !== undefined) headReleaseHook();
  return undefined;
}

// =============================================================================
// Browser History & Global Event Subscription Helpers
// =============================================================================

export function on_document_event(eventName, callback) {
  if (
    typeof document === "undefined" ||
    typeof document.addEventListener !== "function"
  ) {
    return () => undefined;
  }
  const listener = (ev) => {
    callback(extract_event_payload(eventName, ev, document));
  };
  document.addEventListener(eventName, listener, false);
  return () => {
    document.removeEventListener(eventName, listener, false);
    return undefined;
  };
}

export function on_window_event(eventName, callback) {
  if (
    typeof window === "undefined" ||
    typeof window.addEventListener !== "function"
  ) {
    return () => undefined;
  }
  const listener = (ev) => {
    callback(extract_event_payload(eventName, ev, window));
  };
  window.addEventListener(eventName, listener, false);
  return () => {
    window.removeEventListener(eventName, listener, false);
    return undefined;
  };
}

export function on_animation_frame(callback) {
  let active = true;
  let handle = null;
  const useRaf = typeof globalThis.requestAnimationFrame === "function";

  function tick(ts) {
    if (!active) return;
    callback(ts);
    if (!active) return;
    if (useRaf) {
      handle = globalThis.requestAnimationFrame(tick);
    } else {
      handle = globalThis.setTimeout(() => tick(perfNow()), 16);
    }
  }

  if (useRaf) {
    handle = globalThis.requestAnimationFrame(tick);
  } else {
    handle = globalThis.setTimeout(() => tick(perfNow()), 16);
  }

  return () => {
    active = false;
    if (handle !== null) {
      if (useRaf && typeof globalThis.cancelAnimationFrame === "function") {
        globalThis.cancelAnimationFrame(handle);
      } else {
        globalThis.clearTimeout(handle);
      }
      handle = null;
    }
    return undefined;
  };
}

// Legacy history exports preserved unchanged for unowned `src/lui/html/subscription.gleam`
export function get_pathname() {
  if (typeof window === "undefined" || !window.location) return "/";
  return String(window.location.pathname || "/");
}

export function get_search() {
  if (typeof window === "undefined" || !window.location) return "";
  return String(window.location.search || "");
}

export function push_state(url) {
  if (
    typeof window !== "undefined" &&
    window.history &&
    typeof window.history.pushState === "function"
  ) {
    window.history.pushState(null, "", url);
  }
  return undefined;
}

export function replace_state(url) {
  if (
    typeof window !== "undefined" &&
    window.history &&
    typeof window.history.replaceState === "function"
  ) {
    window.history.replaceState(null, "", url);
  }
  return undefined;
}

export function on_popstate(callback) {
  if (
    typeof window === "undefined" ||
    typeof window.addEventListener !== "function"
  ) {
    return () => undefined;
  }
  const listener = () => {
    const loc = window.location;
    const url = loc
      ? String(loc.pathname || "/") + String(loc.search || "")
      : "/";
    callback(url);
  };
  window.addEventListener("popstate", listener, false);
  return () => {
    window.removeEventListener("popstate", listener, false);
    return undefined;
  };
}

// --- Native Versioned Browser History API (Seam 2 for lui/router) ---

const LUI_HISTORY_KEY = "__lui_history";
const LUI_HISTORY_VERSION = 1;
let historySeqCounter = 0;

function makeHistoryToken(prefix) {
  historySeqCounter += 1;
  if (
    typeof globalThis.crypto !== "undefined" &&
    typeof globalThis.crypto.randomUUID === "function"
  ) {
    return prefix + "_" + globalThis.crypto.randomUUID();
  }
  const rand = Math.random().toString(36).slice(2, 10);
  return (
    prefix +
    "_" +
    Date.now().toString(36) +
    "_" +
    historySeqCounter.toString(36) +
    "_" +
    rand
  );
}

function currentFullHistoryUrl() {
  const loc = window.location;
  const pathname =
    typeof loc.pathname === "string" && loc.pathname.length > 0
      ? loc.pathname
      : "/";
  const search = typeof loc.search === "string" ? loc.search : "";
  const hash = typeof loc.hash === "string" ? loc.hash : "";
  return pathname + search + hash;
}

function readHistoryStamp(rawState) {
  if (
    rawState === null ||
    rawState === undefined ||
    typeof rawState !== "object" ||
    Array.isArray(rawState)
  ) {
    return null;
  }
  const meta = rawState[LUI_HISTORY_KEY];
  if (
    !meta ||
    typeof meta !== "object" ||
    Array.isArray(meta) ||
    meta.v !== LUI_HISTORY_VERSION ||
    typeof meta.lineage !== "string" ||
    meta.lineage.length === 0 ||
    typeof meta.key !== "string" ||
    meta.key.length === 0 ||
    typeof meta.index !== "number" ||
    !Number.isSafeInteger(meta.index)
  ) {
    return null;
  }
  return [meta.lineage, meta.key, meta.index];
}

function isAugmentablePlainState(rawState) {
  if (rawState === null || rawState === undefined) return true;
  if (typeof rawState !== "object" || Array.isArray(rawState)) return false;
  const proto = Object.getPrototypeOf(rawState);
  return proto === Object.prototype || proto === null;
}

function buildStampedState(existingState, lineage, key, index) {
  const meta = {
    v: LUI_HISTORY_VERSION,
    lineage,
    key,
    index,
  };
  if (existingState === null || existingState === undefined) {
    return { [LUI_HISTORY_KEY]: meta };
  }
  if (!isAugmentablePlainState(existingState)) {
    return null;
  }
  return Object.assign({}, existingState, { [LUI_HISTORY_KEY]: meta });
}

export function history_open() {
  if (
    typeof window === "undefined" ||
    !window.location ||
    !window.history ||
    typeof window.history.replaceState !== "function"
  ) {
    return Result$Error("Browser history API unavailable");
  }
  try {
    const existingState = window.history.state;
    const existingStamp = readHistoryStamp(existingState);
    if (existingStamp !== null) {
      return Result$Ok([currentFullHistoryUrl(), existingStamp]);
    }
    const lineage = makeHistoryToken("lin");
    const key = makeHistoryToken("ent");
    const index = 0;
    const nextState = buildStampedState(existingState, lineage, key, index);
    if (nextState === null) {
      return Result$Error(
        "Cannot augment non-plain foreign history.state without clobbering it",
      );
    }
    const url = currentFullHistoryUrl();
    window.history.replaceState(nextState, "", url);
    return Result$Ok([currentFullHistoryUrl(), [lineage, key, index]]);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function history_current() {
  if (
    typeof window === "undefined" ||
    !window.location ||
    !window.history
  ) {
    return Result$Error("Browser history API unavailable");
  }
  try {
    const stamp = readHistoryStamp(window.history.state);
    return Result$Ok([
      currentFullHistoryUrl(),
      stamp === null ? Option$None() : Option$Some(stamp),
    ]);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function history_push(url) {
  if (
    typeof window === "undefined" ||
    !window.location ||
    !window.history ||
    typeof window.history.pushState !== "function"
  ) {
    return Result$Error("Browser history.pushState API unavailable");
  }
  try {
    // Current native history entry is the sole authority: an unstamped/foreign
    // predecessor always starts a fresh lineage so index deltas never cross gaps.
    const existingStamp = readHistoryStamp(window.history.state);
    const lineage =
      existingStamp !== null ? existingStamp[0] : makeHistoryToken("lin");
    const nextIndex = existingStamp !== null ? existingStamp[2] + 1 : 0;
    const newKey = makeHistoryToken("ent");
    const nextState = {
      [LUI_HISTORY_KEY]: {
        v: LUI_HISTORY_VERSION,
        lineage,
        key: newKey,
        index: nextIndex,
      },
    };
    window.history.pushState(nextState, "", url);
    return Result$Ok([currentFullHistoryUrl(), [lineage, newKey, nextIndex]]);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function history_replace(url) {
  if (
    typeof window === "undefined" ||
    !window.location ||
    !window.history ||
    typeof window.history.replaceState !== "function"
  ) {
    return Result$Error("Browser history.replaceState API unavailable");
  }
  try {
    const existingState = window.history.state;
    const existingStamp = readHistoryStamp(existingState);
    // Taking ownership of an unstamped entry always mints a brand-new lineage
    // and entry key rather than inheriting any previously active entry identity.
    const lineage =
      existingStamp !== null ? existingStamp[0] : makeHistoryToken("lin");
    const key =
      existingStamp !== null ? existingStamp[1] : makeHistoryToken("ent");
    const index = existingStamp !== null ? existingStamp[2] : 0;
    const nextState = buildStampedState(existingState, lineage, key, index);
    if (nextState === null) {
      return Result$Error(
        "Cannot replace non-plain foreign history.state without clobbering it",
      );
    }
    window.history.replaceState(nextState, "", url);
    return Result$Ok([currentFullHistoryUrl(), [lineage, key, index]]);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function history_go(delta) {
  if (typeof delta !== "number" || !Number.isSafeInteger(delta) || delta === 0) {
    return Result$Error("History delta must be a non-zero safe integer");
  }
  if (
    typeof window === "undefined" ||
    !window.history ||
    typeof window.history.go !== "function"
  ) {
    return Result$Error("Browser history.go API unavailable");
  }
  try {
    window.history.go(delta);
    return Result$Ok(undefined);
  } catch (err) {
    return Result$Error(formatError(err));
  }
}

export function history_listen(onPop) {
  if (
    typeof window === "undefined" ||
    !window.location ||
    !window.history ||
    typeof window.addEventListener !== "function" ||
    typeof window.removeEventListener !== "function"
  ) {
    return Result$Error("Browser popstate API unavailable");
  }
  let active = true;
  const listener = (ev) => {
    if (!active) return;
    const rawState =
      ev && "state" in ev && ev.state !== undefined
        ? ev.state
        : window.history.state;
    const stamp = readHistoryStamp(rawState);
    onPop([
      currentFullHistoryUrl(),
      stamp === null ? Option$None() : Option$Some(stamp),
    ]);
  };
  window.addEventListener("popstate", listener, false);
  return Result$Ok(() => {
    if (!active) return undefined;
    active = false;
    window.removeEventListener("popstate", listener, false);
    return undefined;
  });
}

export function set_title(title) {
  if (typeof document !== "undefined") {
    document.title = title;
  }
  return undefined;
}

// CamelCase aliases matching direct DOM FFI specification
export {
  create_element as createElement,
  create_svg_element as createSvgElement,
  create_text as createTextNode,
  create_comment as createComment,
  create_container as createContainer,
  set_text as setText,
  set_class as setClassName,
  set_attr as setAttr,
  remove_attr as removeAttr,
  set_style as setStyle,
  remove_style as removeStyle,
  set_prop as setProp,
  remove_prop as removeProp,
  insert_before as insertBefore,
  append_child as appendChild,
  remove_node as removeNode,
  clear_children as clearChildren,
  first_child as firstChild,
  next_sibling as nextSibling,
  parent_node as parentNode,
  node_type as nodeType,
  tag_name as tagName,
  text_content as textContent,
  query_selector as querySelector,
  get_element_by_id as getElementById,
  get_document_body as getDocumentBody,
  apply_document_head as applyDocumentHead,
};
