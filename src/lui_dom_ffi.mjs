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
  live_event_names,
  live_event_options,
  live_event_needs_payload,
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
  register_browser_node,
  is_browser_node,
  formatError,
  perf_now,
} from "./lui_ffi.mjs";

export const HTML_NS = "http://www.w3.org/1999/xhtml";
export const SVG_NS = "http://www.w3.org/2000/svg";
export const XLINK_NS = "http://www.w3.org/1999/xlink";
export const MODAL_SENTINEL = /*#__PURE__*/ Symbol("lui.modal");

function safeFloat(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function safeInt32(value) {
  const n = Number(value);
  return Number.isFinite(n) && n >= -2147483648 && n <= 2147483647 ? n | 0 : 0;
}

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

export function unwrapPropValue(propValue) {
  if (PropValue$isStringProp(propValue)) return PropValue$StringProp$0(propValue);
  if (PropValue$isBoolProp(propValue)) return PropValue$BoolProp$0(propValue);
  if (PropValue$isIntProp(propValue)) return PropValue$IntProp$0(propValue);
  if (PropValue$isFloatProp(propValue)) return PropValue$FloatProp$0(propValue);
  if (PropValue$isModalProp(propValue)) return MODAL_SENTINEL;
  if (PropValue$isDynamicProp(propValue)) return PropValue$DynamicProp$0(propValue);
  return propValue;
}

// =============================================================================
// Plain-data EventPayload extraction (never leaks raw DOM Event to components)
// =============================================================================

export function extract_event_payload(evType, ev, currentNode) {
  if (!ev) return EventPayload$EmptyPayload();
  const target = ev.target || currentNode;

  if (POINTER_EVENTS.has(evType)) {
    return EventPayload$PointerPayload(
      safeFloat(ev.clientX || 0),
      safeFloat(ev.clientY || 0),
      safeFloat(ev.pageX || 0),
      safeFloat(ev.pageY || 0),
      safeInt32(ev.button),
      safeInt32(ev.buttons),
      ev.pointerId != null ? safeInt32(ev.pointerId) : 0,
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
      safeFloat(el.scrollTop || 0),
      safeFloat(el.scrollLeft || 0),
      safeFloat(el.scrollHeight || 0),
      safeFloat(el.scrollWidth || 0),
      safeFloat(el.clientHeight || 0),
      safeFloat(el.clientWidth || 0),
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
    const cx = safeFloat(ev.clientX || 0);
    const cy = safeFloat(ev.clientY || 0);
    const rectLeft = safeFloat(rect.left || 0);
    const rectTop = safeFloat(rect.top || 0);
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
      safeFloat(cx - rectLeft),
      safeFloat(cy - rectTop),
      safeFloat(rect.width || 0),
      safeFloat(rect.height || 0),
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

export function host_create_checked_or(ns, tag, invalidSentinel) {
  const isSvg = Namespace$isSvg(ns);
  if (!valid_tag_name_js(isSvg, tag)) return invalidSentinel;
  return createDomElement(isSvg, tag);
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

export function host_insert_before_raw(parent, node, ref, endSentinel) {
  const targetRef = ref === endSentinel ? null : ref;
  // Move path (node already has a parent): preserve focus / use moveBefore when available
  if (node.parentNode !== null) {
    if (
      node.parentNode === parent &&
      typeof parent.moveBefore === "function" &&
      parent.isConnected
    ) {
      try {
        parent.moveBefore(node, targetRef);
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
    parent.insertBefore(node, targetRef);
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
  parent.insertBefore(node, targetRef);
  return undefined;
}

export function insert_before(parent, node, refOpt) {
  const ref = Option$isSome(refOpt) ? Option$Some$0(refOpt) : null;
  return host_insert_before_raw(parent, node, ref, null);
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
  try {
    const el = document.querySelector(selector);
    return el ? Option$Some(el) : Option$None();
  } catch (_) {
    return Option$None();
  }
}

export function try_query_selector(selector) {
  if (typeof document === "undefined") {
    return Result$Error("Document is unavailable");
  }
  try {
    const el = document.querySelector(selector);
    return Result$Ok(el ? Option$Some(el) : Option$None());
  } catch (err) {
    return Result$Error("Invalid CSS selector: " + formatError(err));
  }
}

export function browser_to_host_node(node) {
  return register_browser_node(node);
}

export function try_to_dom_node(node) {
  if (!is_browser_node(node)) {
    return Result$Error("HostNode did not originate from BrowserHost");
  }
  return Result$Ok(node);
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

function clearBlockedUrlProp(node, name) {
  remove_prop(node, name);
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
  const pending = (state.pendingRestore ??= new Set());
  if (pending.has(node)) return;
  pending.add(node);
  if (state.restoreScheduled) return;
  state.restoreScheduled = true;
  const run = () => {
    state.restoreScheduled = false;
    if (state.disposed) {
      pending.clear();
      return;
    }
    // Wait one more microtask after runtime flush microtask
    queueMicro(() => {
      if (state.disposed) {
        pending.clear();
        return;
      }
      for (const target of pending) {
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
      pending.clear();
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

function applyDispatchOptions(evType, domEvent, opts) {
  if (
    opts &&
    PreventDefault$isPreventAlways(
      EventOptions$EventOptions$prevent_default(opts),
    )
  ) {
    domEvent.preventDefault();
  }
  applyDragDropOptions(evType, domEvent, opts);
}

function invokeLiveNodeHandler(_state, node, evType, domEvent) {
  const evStore = node.__lui_ev;
  const options = live_event_options(evStore, evType);
  if (!Option$isSome(options)) return false;
  applyDispatchOptions(evType, domEvent, Option$Some$0(options));
  const payload = live_event_needs_payload(evStore, evType)
    ? extract_event_payload(evType, domEvent, node)
    : EventPayload$EmptyPayload();
  const result = dispatch_live_event(evStore, evType, payload);
  return applyDispatchOutcome(node, evType, domEvent, result);
}

function invokeRecordNodeHandler(_state, node, evType, domEvent) {
  const evStore = node.__lui_ev;
  const options = HostEventRecord$HostEventRecord$options_for(evStore)(evType);
  if (!Option$isSome(options)) return false;
  applyDispatchOptions(evType, domEvent, Option$Some$0(options));
  const payload = extract_event_payload(evType, domEvent, node);
  const result = HostEventRecord$HostEventRecord$dispatch(evStore)(evType, payload);
  return applyDispatchOutcome(node, evType, domEvent, result);
}

function invokeMapNodeHandler(_state, node, evType, domEvent) {
  const evStore = node.__lui_ev;
  const entry = evStore[evType];
  if (!entry) return false;
  const { options, handler } = entry;
  applyDispatchOptions(evType, domEvent, options);
  const result = handler(extract_event_payload(evType, domEvent, node));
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
      if (node && node.__lui_ev_owner === state && node.__lui_ev_invoke) {
        if (node.__lui_ev_invoke(state, node, evType, domEvent)) {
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
    if (cur.__lui_ev_owner === state && cur.__lui_ev_invoke) {
      if (cur.__lui_ev_invoke(state, cur, evType, domEvent)) {
        return;
      }
    }
    if (cur === root) break;
    cur = cur.parentNode;
  }
}

function ensureDelegated(state, evType) {
  if (state.delegatedListeners.has(evType)) return;
  if (
    !state.container ||
    typeof state.container.addEventListener !== "function"
  ) {
    return;
  }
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
    if (node.__lui_ev_owner === state && node.__lui_ev_invoke) {
      node.__lui_ev_invoke(state, node, evType, domEvent);
    }
  };
  map.set(evType, listener);
  // Native options are fixed; dispatch reads the current Gleam options.
  node.addEventListener(evType, listener, false);
  if (state) {
    (state.directNodes ??= new Set()).add(node);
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
      if (owner && owner.directNodes !== null) owner.directNodes.delete(node);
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
    if (owner && owner.directNodes !== null) owner.directNodes.delete(node);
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

function captureHeadBaseline() {
  const htmlEl = document.documentElement;
  return {
    title: document.title,
    lang: htmlEl ? htmlEl.getAttribute("lang") : null,
    dir: htmlEl ? htmlEl.getAttribute("dir") : null,
  };
}

function retainHeadBaseline() {
  if (typeof document === "undefined") return;
  if (headMountCount === 0) headBaseline = captureHeadBaseline();
  headMountCount += 1;
}

function restoreElementClassesAndData(el, managedClasses, managedData) {
  if (!el) return;
  for (const cls of managedClasses) {
    el.classList.remove(cls);
  }
  for (const [k, prev] of managedData) {
    if (prev === null) el.removeAttribute(k);
    else el.setAttribute(k, prev);
  }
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
    }
    restoreElementClassesAndData(htmlEl, managedHtmlClasses, managedHtmlData);
    restoreElementClassesAndData(document.body, managedBodyClasses, managedBodyData);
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

function reconcileElementClassesAndData(
  el,
  classesList,
  dataList,
  managedClasses,
  managedData,
  adoptExistingSsrClasses,
) {
  // Preserve pre-existing shell classes unless adopted on initial hydration.
  const nextClasses = new Set();
  for (let cur = classesList; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
    nextClasses.add(List$NonEmpty$first(cur));
  }
  for (const cls of managedClasses) {
    if (!nextClasses.has(cls)) {
      el.classList.remove(cls);
      managedClasses.delete(cls);
    }
  }
  for (const cls of nextClasses) {
    if (!cls) continue;
    if (!el.classList.contains(cls)) {
      el.classList.add(cls);
      managedClasses.add(cls);
    } else if (adoptExistingSsrClasses) {
      managedClasses.add(cls);
    }
  }

  const nextData = new Map();
  for (let cur = dataList; List$isNonEmpty(cur); cur = List$NonEmpty$rest(cur)) {
    const [k, v] = List$NonEmpty$first(cur);
    if (valid_data_attribute_js(k)) nextData.set(ascii_lower(k), v);
  }
  for (const [k, prev] of managedData) {
    if (!nextData.has(k)) {
      if (prev === null) el.removeAttribute(k);
      else el.setAttribute(k, prev);
      managedData.delete(k);
    }
  }
  for (const [k, v] of nextData) {
    if (!managedData.has(k)) managedData.set(k, el.getAttribute(k));
    el.setAttribute(k, v);
  }
}

function applyDocumentHeadImpl(head, adoptExistingSsrClasses) {
  if (typeof document === "undefined" || !head) return undefined;
  if (headBaseline === null) headBaseline = captureHeadBaseline();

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

    reconcileElementClassesAndData(
      htmlEl,
      ResolvedHead$ResolvedHead$html_classes(head),
      ResolvedHead$ResolvedHead$html_data(head),
      managedHtmlClasses,
      managedHtmlData,
      adoptExistingSsrClasses,
    );
  }

  // body classes & data-*
  const bodyEl = document.body;
  if (bodyEl) {
    reconcileElementClassesAndData(
      bodyEl,
      ResolvedHead$ResolvedHead$body_classes(head),
      ResolvedHead$ResolvedHead$body_data(head),
      managedBodyClasses,
      managedBodyData,
      adoptExistingSsrClasses,
    );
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
    delegatedListeners: new Map(),
    directNodes: null,
    openDialogs: null,
    pendingTopLayer: null,
    pendingRestore: null,
    restoreScheduled: false,
    controlledAttached: false,
    controlledCleanup: null,
    pointerMoveRaf: null,
    queuedPointerMove: null,
    disposed: false,
  };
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
        if (raw) {
          (state.pendingTopLayer ??= new Map()).set(node, {
            kind: "dialog",
            modal: raw === MODAL_SENTINEL,
            open: true,
          });
          (state.openDialogs ??= new Set()).add(node);
        } else {
          if (state.pendingTopLayer !== null) state.pendingTopLayer.delete(node);
          if (state.openDialogs !== null) state.openDialogs.delete(node);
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
      (state.pendingTopLayer ??= new Map()).set(node, {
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
  if (name === "open" || name === "popoverOpen") {
    if (state.pendingTopLayer !== null) state.pendingTopLayer.delete(node);
    if (name === "open" && state.openDialogs !== null) {
      state.openDialogs.delete(node);
    }
  }
  return remove_prop(node, name);
}

export function host_set_event(state, node, evType, options, handler) {
  let evStore = node.__lui_ev;
  if (
    !evStore ||
    node.__lui_ev_invoke !== invokeMapNodeHandler ||
    node.__lui_ev_owner !== state
  ) {
    clearDirectListenersOnNode(null, node);
    evStore = Object.create(null);
    node.__lui_ev = evStore;
    node.__lui_ev_invoke = invokeMapNodeHandler;
    node.__lui_ev_owner = state;
  }
  evStore[evType] = { options, handler };
  if (is_direct_event(evType)) {
    attachDirectListener(state, node, evType);
  } else if (!state.delegatedListeners.has(evType)) {
    ensureDelegated(state, evType);
  }
  return undefined;
}

export function host_remove_event(state, node, evType) {
  if (node.__lui_ev_owner === state) {
    const evStore = node.__lui_ev;
    if (evStore && node.__lui_ev_invoke === invokeMapNodeHandler) {
      delete evStore[evType];
      if (is_direct_event(evType)) {
        detachDirectListener(state, node, evType);
      }
    }
  }
  return undefined;
}

export function host_clear_events(state, node) {
  if (!node) return undefined;
  if (node.__lui_ev_owner === state || state === null) {
    node.__lui_ev = null;
    node.__lui_ev_invoke = null;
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
  node.__lui_ev_invoke = invokeRecordNodeHandler;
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
    node.__lui_ev_invoke === invokeLiveNodeHandler
  ) {
    node.__lui_ev = binding;
    return undefined;
  }
  if (prevOwner && prevOwner !== state) clearDirectListenersOnNode(prevOwner, node);
  node.__lui_ev = binding;
  node.__lui_ev_invoke = invokeLiveNodeHandler;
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
    } else if (!state.delegatedListeners.has(evType)) {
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
  if (state.openDialogs !== null && state.openDialogs.has(node)) {
    if (node.open && typeof node.close === "function") {
      try {
        node.close();
      } catch (_) {
        // Ignore already closed
      }
    }
    state.openDialogs.delete(node);
  }
  if (state.pendingTopLayer !== null) state.pendingTopLayer.delete(node);
  host_clear_events(state, node);
  if (state.pendingRestore !== null) state.pendingRestore.delete(node);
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
    if (state.openDialogs !== null && state.openDialogs.size > 0) {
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
    }
    if (state.pendingTopLayer !== null) state.pendingTopLayer.clear();
    if (state.directNodes !== null) {
      for (const dn of state.directNodes) {
        host_clear_events(state, dn);
      }
      state.directNodes.clear();
    }
    if (state.pendingRestore !== null) state.pendingRestore.clear();
  }
  parent.textContent = "";
  return undefined;
}

export function host_commit(state) {
  const pending = state.pendingTopLayer;
  if (pending === null || pending.size === 0) return undefined;
  const scrollX = typeof window !== "undefined" ? window.scrollX || 0 : 0;
  const scrollY = typeof window !== "undefined" ? window.scrollY || 0 : 0;

  const entries = Array.from(pending.entries());
  pending.clear();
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

  if (state.directNodes !== null) {
    for (const node of state.directNodes) {
      host_clear_events(state, node);
    }
    state.directNodes.clear();
  }

  if (state.openDialogs !== null) {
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
  }
  if (state.pendingTopLayer !== null) state.pendingTopLayer.clear();
  if (state.pendingRestore !== null) state.pendingRestore.clear();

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
      handle = globalThis.setTimeout(() => tick(perf_now()), 16);
    }
  }

  if (useRaf) {
    handle = globalThis.requestAnimationFrame(tick);
  } else {
    handle = globalThis.setTimeout(() => tick(perf_now()), 16);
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
    !Number.isSafeInteger(meta.index) ||
    meta.index < 0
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
    const canContinue =
      existingStamp !== null &&
      existingStamp[2] < Number.MAX_SAFE_INTEGER &&
      Number.isSafeInteger(existingStamp[2] + 1);
    const lineage = canContinue
      ? existingStamp[0]
      : makeHistoryToken("lin");
    const nextIndex = canContinue ? existingStamp[2] + 1 : 0;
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

function findAnchorFromEvent(ev) {
  const path =
    typeof ev.composedPath === "function" ? ev.composedPath() : null;
  if (Array.isArray(path) && path.length > 0) {
    for (let i = 0; i < path.length; i++) {
      const node = path[i];
      if (
        node &&
        node.nodeType === 1 &&
        typeof node.tagName === "string" &&
        node.tagName.toUpperCase() === "A" &&
        typeof node.getAttribute === "function" &&
        node.getAttribute("href") !== null
      ) {
        return node;
      }
    }
    return null;
  }
  let cur = ev.target;
  while (cur && cur.nodeType !== 9) {
    if (
      cur.nodeType === 1 &&
      typeof cur.tagName === "string" &&
      cur.tagName.toUpperCase() === "A" &&
      typeof cur.getAttribute === "function" &&
      cur.getAttribute("href") !== null
    ) {
      return cur;
    }
    cur = cur.parentNode;
  }
  return null;
}

function resolveSameDocumentHashHref(rawHref) {
  if (typeof rawHref !== "string" || !rawHref.includes("#")) return null;
  if (is_blocked_url(rawHref)) return null;
  if (typeof window === "undefined" || !window.location) return null;
  const loc = window.location;
  const currentUrl = currentFullHistoryUrl();
  const hasRealOrigin =
    typeof loc.href === "string" &&
    loc.href.length > 0 &&
    typeof loc.origin === "string" &&
    loc.origin !== "null" &&
    loc.origin.length > 0;
  const currentAbsolute = hasRealOrigin
    ? loc.href
    : "https://lui.invalid" + currentUrl;
  const baseHref =
    hasRealOrigin &&
    typeof document !== "undefined" &&
    typeof document.baseURI === "string" &&
    document.baseURI.length > 0
      ? document.baseURI
      : currentAbsolute;
  let currentParsed;
  let targetParsed;
  try {
    currentParsed = new URL(currentAbsolute);
    targetParsed = new URL(rawHref, baseHref);
  } catch (_) {
    return null;
  }
  if (
    targetParsed.origin !== currentParsed.origin ||
    targetParsed.pathname !== currentParsed.pathname ||
    targetParsed.search !== currentParsed.search
  ) {
    return null;
  }
  const urlHash = targetParsed.hash;
  const targetHash =
    urlHash.length > 0 ? urlHash : rawHref.endsWith("#") ? "#" : "";
  if (targetHash.length === 0) return null;
  const resolvedHref = targetParsed.pathname + targetParsed.search + urlHash;
  return [resolvedHref, targetHash];
}

export function listen_same_document_hash_clicks(onHashClick) {
  if (
    typeof document === "undefined" ||
    typeof document.addEventListener !== "function" ||
    typeof document.removeEventListener !== "function"
  ) {
    return () => undefined;
  }
  let active = true;
  const listener = (ev) => {
    if (!active || !ev || ev.defaultPrevented) return;
    if (typeof ev.button === "number" && ev.button !== 0) return;
    if (ev.metaKey || ev.ctrlKey || ev.shiftKey || ev.altKey) return;
    const anchor = findAnchorFromEvent(ev);
    if (!anchor) return;
    if (
      typeof anchor.hasAttribute === "function" &&
      anchor.hasAttribute("download")
    ) {
      return;
    }
    const targetAttr = anchor.getAttribute("target");
    if (
      typeof targetAttr === "string" &&
      targetAttr.length > 0 &&
      targetAttr.toLowerCase() !== "_self"
    ) {
      return;
    }
    const rawHref = anchor.getAttribute("href");
    const resolved = resolveSameDocumentHashHref(rawHref);
    if (resolved === null) return;
    let handled = false;
    try {
      handled = Boolean(onHashClick(resolved[0], resolved[1]));
    } catch (_) {
      handled = false;
    }
    if (handled && typeof ev.preventDefault === "function") {
      ev.preventDefault();
    }
  };
  document.addEventListener("click", listener, false);
  return () => {
    if (!active) return undefined;
    active = false;
    document.removeEventListener("click", listener, false);
    return undefined;
  };
}

export function scroll_to_top() {
  if (typeof window !== "undefined" && typeof window.scrollTo === "function") {
    try {
      window.scrollTo(0, 0);
      return true;
    } catch (_) {
      return false;
    }
  }
  return false;
}

function findNamedAnchor(name) {
  if (typeof document === "undefined" || typeof document.getElementsByName !== "function") {
    return null;
  }
  const named = document.getElementsByName(name);
  if (!named || named.length === 0) return null;
  for (let i = 0; i < named.length; i++) {
    const el = named[i];
    if (
      el &&
      el.nodeType === 1 &&
      typeof el.tagName === "string" &&
      el.tagName.toUpperCase() === "A"
    ) {
      return el;
    }
  }
  return null;
}

function findHashTarget(fragment) {
  if (typeof document === "undefined") return null;
  let decoded = fragment;
  try {
    decoded = decodeURIComponent(fragment);
  } catch (_) {
    decoded = fragment;
  }
  if (typeof document.getElementById === "function") {
    const byDecoded = document.getElementById(decoded);
    if (byDecoded) return byDecoded;
    if (decoded !== fragment) {
      const byRaw = document.getElementById(fragment);
      if (byRaw) return byRaw;
    }
  }
  const namedDecoded = findNamedAnchor(decoded);
  if (namedDecoded) return namedDecoded;
  if (decoded !== fragment) {
    return findNamedAnchor(fragment);
  }
  return null;
}

export function scroll_to_hash(hash) {
  if (typeof hash !== "string" || hash.length === 0) return false;
  const fragment = hash.startsWith("#") ? hash.slice(1) : hash;
  if (fragment.length === 0) {
    return scroll_to_top();
  }
  const target = findHashTarget(fragment);
  if (target && typeof target.scrollIntoView === "function") {
    try {
      target.scrollIntoView();
      return true;
    } catch (_) {
      return false;
    }
  }
  if (fragment.toLowerCase() === "top") {
    return scroll_to_top();
  }
  return false;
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
