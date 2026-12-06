import { Ok, Error as GleamError, NonEmpty, toList } from "./gleam.mjs";
import { Some, None } from "../gleam_stdlib/gleam/option.mjs";
import {
  ElementNode,
  TextNode,
  CommentNode,
  OtherNode,
} from "./lui/renderer.mjs";
import {
  StringProp,
  BoolProp,
  IntProp,
  FloatProp,
  ModalProp,
  ErasedProp,
  PreventOnHandled,
  PreventAlways,
  EmptyPayload,
  PointerPayload,
  KeyPayload,
  InputPayload,
  CheckedPayload,
  ValuePayload,
  FocusPayload,
  ScrollPayload,
  SubmitPayload,
  TogglePayload,
  DragPayload,
  PastePayload,
  CustomPayload,
} from "./lui/view.mjs";
import { Ltr } from "./lui/head.mjs";
import { is_blocked_url, escape_json_for_script } from "./lui_ffi.mjs";

const NONE = /*#__PURE__*/ new None();
const ELEMENT_NODE = /*#__PURE__*/ new ElementNode();
const TEXT_NODE = /*#__PURE__*/ new TextNode();
const COMMENT_NODE = /*#__PURE__*/ new CommentNode();
const OTHER_NODE = /*#__PURE__*/ new OtherNode();
const EMPTY_PAYLOAD = /*#__PURE__*/ new EmptyPayload();

const SVG_NS = "http://www.w3.org/2000/svg";
const XLINK_NS = "http://www.w3.org/1999/xlink";
const MODAL_SENTINEL = /*#__PURE__*/ Symbol("lui.modal");

const BLOCKED_URL_ATTRS = /*#__PURE__*/ new Set([
  "href",
  "src",
  "action",
  "formaction",
  "xlink:href",
  "data",
  "to",
  "from",
  "by",
  "values",
]);

const CONTROLLED_PROPS = /*#__PURE__*/ new Set([
  "value",
  "checked",
  "selected",
  "open",
  "popoverOpen",
]);

// Non-bubbling / element-local events attached directly on the target element
// and cleaned up automatically when the element or handler is removed.
const NON_BUBBLING_EVENTS = /*#__PURE__*/ new Set([
  "focus",
  "blur",
  "scroll",
  "load",
  "error",
  "mouseenter",
  "mouseleave",
  "pointerenter",
  "pointerleave",
  "toggle",
  "close",
  "cancel",
]);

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

function listToArray(list) {
  const out = [];
  let cur = list;
  while (cur instanceof NonEmpty) {
    out.push(cur.head);
    cur = cur.tail;
  }
  return out;
}

function isBlockedUrlAttr(name) {
  return BLOCKED_URL_ATTRS.has(name.toLowerCase());
}

function unwrapPropValue(propValue) {
  if (propValue instanceof StringProp) return propValue[0];
  if (propValue instanceof BoolProp) return propValue[0];
  if (propValue instanceof IntProp) return propValue[0];
  if (propValue instanceof FloatProp) return propValue[0];
  if (propValue instanceof ModalProp) return MODAL_SENTINEL;
  if (propValue instanceof ErasedProp) return propValue[0];
  return propValue;
}

function perfNow() {
  if (globalThis.performance && typeof globalThis.performance.now === "function") {
    return globalThis.performance.now();
  }
  return Date.now();
}

// =============================================================================
// Plain-data EventPayload extraction (never leaks raw DOM Event to components)
// =============================================================================

export function extract_event_payload(evType, ev, currentNode) {
  if (!ev) return EMPTY_PAYLOAD;
  const target = ev.target || currentNode;

  if (POINTER_EVENTS.has(evType)) {
    return new PointerPayload(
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
    return new KeyPayload(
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
    const data = ev.data != null ? new Some(String(ev.data)) : NONE;
    const inputType = typeof ev.inputType === "string" ? ev.inputType : "";
    return new InputPayload(val, data, inputType, Boolean(ev.isComposing));
  }

  if (evType === "change") {
    if (
      target &&
      target.tagName === "INPUT" &&
      (target.type === "checkbox" || target.type === "radio")
    ) {
      return new CheckedPayload(
        Boolean(target.checked),
        target.value != null ? String(target.value) : "",
      );
    }
    return new ValuePayload(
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
    return new FocusPayload(inside);
  }

  if (evType === "scroll" || evType === "scrollend") {
    const el =
      currentNode && typeof currentNode.scrollTop === "number"
        ? currentNode
        : typeof document !== "undefined" && document.documentElement
          ? document.documentElement
          : target || {};
    return new ScrollPayload(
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
      submitter && submitter.name ? new Some(String(submitter.name)) : NONE;
    const subVal =
      submitter &&
      submitter.value !== undefined &&
      (submitter.name ||
        (typeof submitter.hasAttribute === "function" &&
          submitter.hasAttribute("value")))
        ? new Some(String(submitter.value))
        : NONE;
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
    return new SubmitPayload(subName, subVal, toList(pairs));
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
    return new TogglePayload(isOpen, newState, oldState);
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
    return new DragPayload(
      cx,
      cy,
      cx - Number(rect.left || 0),
      cy - Number(rect.top || 0),
      Number(rect.width || 0),
      Number(rect.height || 0),
      toList(typesArr),
      toList(dataPairs),
      dropped,
    );
  }

  if (evType === "paste") {
    const text =
      ev.clipboardData && typeof ev.clipboardData.getData === "function"
        ? String(ev.clipboardData.getData("text/plain") ?? "")
        : "";
    return new PastePayload(text);
  }

  if (ev.detail !== undefined) {
    return new CustomPayload(ev.detail);
  }

  return EMPTY_PAYLOAD;
}

// =============================================================================
// Direct Minimal DOM Operations
// =============================================================================

export function create_element(tag) {
  return document.createElement(tag);
}

export function create_svg_element(tag) {
  return document.createElementNS(SVG_NS, tag);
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

export function set_attr(node, name, value) {
  if (name === "class") {
    return set_class(node, value);
  }
  if (isBlockedUrlAttr(name) && is_blocked_url(value)) {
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
  node.removeAttribute(name);
  return undefined;
}

export function set_style(node, name, value) {
  if (name.charCodeAt(0) === 45 || name.indexOf("-") !== -1) {
    node.style.setProperty(name, value);
  } else {
    node.style[name] = value;
  }
  return undefined;
}

export function remove_style(node, name) {
  if (name.charCodeAt(0) === 45 || name.indexOf("-") !== -1) {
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
    isBlockedUrlAttr(name) &&
    is_blocked_url(raw)
  ) {
    return undefined;
  }
  if (name === "open" && raw === MODAL_SENTINEL) {
    if (node.tagName === "DIALOG" && !node.open && typeof node.showModal === "function") {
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
  if (name === "open") {
    if (node.tagName === "DIALOG" && node.open && typeof node.close === "function") {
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
  try {
    delete node[name];
  } catch (_) {
    node[name] = undefined;
  }
  return undefined;
}

export function insert_before(parent, node, refOpt) {
  const ref = refOpt instanceof Some ? refOpt[0] : null;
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
    const doc = parent.ownerDocument || (typeof document !== "undefined" ? document : null);
    const active = doc ? doc.activeElement : null;
    const shouldRestoreFocus =
      active != null &&
      active !== doc.body &&
      active !== doc.documentElement &&
      typeof node.contains === "function" &&
      node.contains(active);
    parent.insertBefore(node, ref);
    if (shouldRestoreFocus && doc.activeElement !== active && typeof active.focus === "function") {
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
  if (node.tagName === "DIALOG" && node.open && typeof node.close === "function") {
    try {
      node.close();
    } catch (_) {
      // Ignore already closed
    }
  }
  clearDirectListenersOnNode(null, node);
  node.__lui_ev = null;
  if (parent && node.parentNode === parent) {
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
    return new Some(node.firstChild);
  }
  return NONE;
}

export function next_sibling(node) {
  if (node && node.nextSibling) {
    return new Some(node.nextSibling);
  }
  return NONE;
}

export function parent_node(node) {
  if (node && node.parentNode) {
    return new Some(node.parentNode);
  }
  return NONE;
}

export function node_type(node) {
  if (!node) return OTHER_NODE;
  const t = node.nodeType;
  if (t === 1) return ELEMENT_NODE;
  if (t === 3) return TEXT_NODE;
  if (t === 8) return COMMENT_NODE;
  return OTHER_NODE;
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
  if (typeof document === "undefined") return NONE;
  const el = document.querySelector(selector);
  return el ? new Some(el) : NONE;
}

export function get_element_by_id(id) {
  if (typeof document === "undefined") return NONE;
  const el = document.getElementById(id);
  return el ? new Some(el) : NONE;
}

export function get_document_body() {
  if (typeof document === "undefined" || !document.body) return NONE;
  return new Some(document.body);
}

// =============================================================================
// Controlled Properties, Caret Preservation, and Top-Layer Commit
// =============================================================================

function applyPopoverState(node, shouldOpen) {
  try {
    const isOpen =
      typeof node.matches === "function" ? node.matches(":popover-open") : false;
    if (shouldOpen && !isOpen && typeof node.showPopover === "function") {
      node.showPopover();
    } else if (!shouldOpen && isOpen && typeof node.hidePopover === "function") {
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
  // Longest common prefix
  let prefix = 0;
  const minLen = oldLen < newLen ? oldLen : newLen;
  while (prefix < minLen && prevVal.charCodeAt(prefix) === nextVal.charCodeAt(prefix)) {
    prefix++;
  }
  if (prevPos <= prefix) {
    return prevPos;
  }
  // Longest common suffix
  let suffix = 0;
  while (
    suffix < minLen - prefix &&
    prevVal.charCodeAt(oldLen - 1 - suffix) === nextVal.charCodeAt(newLen - 1 - suffix)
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

  const doc = node.ownerDocument || (typeof document !== "undefined" ? document : null);
  const isFocused = doc && doc.activeElement === node;
  if (isFocused && typeof node.selectionStart === "number") {
    const start = node.selectionStart;
    const end = node.selectionEnd;
    const dir = node.selectionDirection || "none";
    node.value = str;
    try {
      const nextStart = mapCaretPosition(prevVal, str, start);
      const nextEnd = start === end ? nextStart : mapCaretPosition(prevVal, str, end);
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
        if (!target.isConnected || !target.__lui_ctrl || target.__lui_composing) {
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
  if (state.controlledAttached || !state.container || typeof state.container.addEventListener !== "function") {
    return;
  }
  state.controlledAttached = true;

  const onCompStart = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl) {
      t.__lui_composing = true;
    }
  };
  const onCompEnd = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl) {
      t.__lui_composing = false;
      if (t.__lui_ctrl.has("value")) {
        scheduleControlledRestore(state, t);
      }
    }
  };
  const onInputOrChange = (ev) => {
    const t = ev.target;
    if (t && t.__lui_ctrl && !t.__lui_composing) {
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
// Delegated Event Engine & Host Controller
// =============================================================================

function applyDragDropOptions(evType, domEvent, opts) {
  if (!opts || !domEvent || !domEvent.dataTransfer) return;
  const dt = domEvent.dataTransfer;
  if (evType === "dragstart") {
    let cur = opts.drag_data;
    while (cur instanceof NonEmpty) {
      const pair = cur.head;
      try {
        dt.setData(pair[0], pair[1]);
      } catch (_) {
        // Ignore invalid drag type
      }
      cur = cur.tail;
    }
    if (opts.effect_allowed) {
      dt.effectAllowed = opts.effect_allowed;
    }
  } else if (evType === "dragover" || evType === "dragenter" || evType === "drop") {
    let cur = opts.drop_accepts;
    if (cur instanceof NonEmpty) {
      const types = dt.types ? Array.from(dt.types) : [];
      let accepted = false;
      while (cur instanceof NonEmpty) {
        const want = cur.head;
        if (want === "*" || types.includes(want)) {
          accepted = true;
          break;
        }
        cur = cur.tail;
      }
      if (accepted) {
        domEvent.preventDefault();
        if (opts.drop_effect) {
          dt.dropEffect = opts.drop_effect;
        }
      }
    }
  }
}

function invokeNodeHandler(node, evType, domEvent) {
  const evStore = node.__lui_ev;
  if (!evStore) return false;

  // Fast path A: HostEventRecord (from host.set_event_record)
  if (typeof evStore.dispatch === "function") {
    const optOpts = evStore.options_for(evType);
    if (optOpts instanceof None) {
      return false;
    }
    const opts = optOpts[0];
    if (opts.prevent_default instanceof PreventAlways) {
      domEvent.preventDefault();
    }
    applyDragDropOptions(evType, domEvent, opts);

    const payload =
      typeof evStore._isStatic === "function" && evStore._isStatic(evType)
        ? EMPTY_PAYLOAD
        : extract_event_payload(evType, domEvent, node);
    const res = evStore.dispatch(evType, payload);
    if (
      res.prevent_default instanceof PreventAlways ||
      (res.handled && res.prevent_default instanceof PreventOnHandled) ||
      (evType === "submit" && res.handled)
    ) {
      domEvent.preventDefault();
    }
    if (
      res.handled &&
      res.capture_pointer &&
      domEvent.pointerId != null &&
      typeof node.setPointerCapture === "function"
    ) {
      try {
        node.setPointerCapture(domEvent.pointerId);
      } catch (_) {
        // Ignore if pointer already released
      }
    }
    return Boolean(res.handled);
  }

  // Path B: Map-based per-event entries (from host.set_event)
  const entry = evStore[evType];
  if (!entry) return false;

  const opts = entry.options;
  if (opts && opts.prevent_default instanceof PreventAlways) {
    domEvent.preventDefault();
  }
  applyDragDropOptions(evType, domEvent, opts);

  const payload = extract_event_payload(evType, domEvent, node);
  const res = entry.handler(payload);
  if (
    res.prevent_default instanceof PreventAlways ||
    (res.handled && res.prevent_default instanceof PreventOnHandled) ||
    (evType === "submit" && res.handled)
  ) {
    domEvent.preventDefault();
  }
  if (
    res.handled &&
    res.capture_pointer &&
    domEvent.pointerId != null &&
    typeof node.setPointerCapture === "function"
  ) {
    try {
      node.setPointerCapture(domEvent.pointerId);
    } catch (_) {
      // Ignore if pointer already released
    }
  }
  return Boolean(res.handled);
}

function dispatchDelegatedEvent(state, evType, domEvent) {
  if (state.disposed) return;
  const root = state.container;
  let target = domEvent.target;
  if (target && target.nodeType !== 1) {
    target = target.parentNode;
  }

  // Shadow DOM fallback only when target is a shadow host; avoids array allocation on hot path
  if (target && target.shadowRoot && typeof domEvent.composedPath === "function") {
    const path = domEvent.composedPath();
    for (let i = 0; i < path.length; i++) {
      const node = path[i];
      if (node && node.__lui_ev) {
        if (invokeNodeHandler(node, evType, domEvent)) {
          return;
        }
      }
      if (node === root) break;
    }
    return;
  }

  // Zero-allocation walk from target up to container
  let cur = target;
  while (cur) {
    if (cur.__lui_ev) {
      if (invokeNodeHandler(cur, evType, domEvent)) {
        return;
      }
    }
    if (cur === root) break;
    cur = cur.parentNode;
  }
}

function ensureDelegated(state, evType) {
  if (state.listening.has(evType)) return;
  if (!state.container || typeof state.container.addEventListener !== "function") {
    return;
  }
  state.listening.add(evType);

  let listener;
  if (evType === "pointermove") {
    // Leading + trailing rAF coalescing for high-frequency pointermove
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
  // Capture phase on container ensures even non-bubbling synthetic events and
  // nested third-party elements dispatch cleanly in target-to-container order.
  state.container.addEventListener(evType, listener, true);
}

function attachDirectListener(state, node, evType) {
  let map = node.__lui_direct;
  if (!map) {
    map = new Map();
    node.__lui_direct = map;
  }
  if (map.has(evType)) return;
  const listener = (domEvent) => {
    if (state && state.disposed) return;
    invokeNodeHandler(node, evType, domEvent);
  };
  map.set(evType, listener);
  node.addEventListener(evType, listener, false);
  if (state) {
    state.directNodes.add(node);
  }
}

function detachDirectListener(state, node, evType) {
  const map = node.__lui_direct;
  if (!map) return;
  const listener = map.get(evType);
  if (listener) {
    node.removeEventListener(evType, listener, false);
    map.delete(evType);
    if (map.size === 0) {
      node.__lui_direct = null;
      if (state) state.directNodes.delete(node);
    }
  }
}

function clearDirectListenersOnNode(state, node) {
  if (!node) return;
  const map = node.__lui_direct;
  if (map) {
    for (const [evType, listener] of map.entries()) {
      node.removeEventListener(evType, listener, false);
    }
    map.clear();
    node.__lui_direct = null;
    if (state) state.directNodes.delete(node);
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

export function apply_document_head(head) {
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
  if (head.title instanceof Some) {
    if (document.title !== head.title[0]) {
      document.title = head.title[0];
    }
  } else if (headBaseline && document.title !== headBaseline.title) {
    document.title = headBaseline.title;
  }

  // html lang & dir
  const htmlEl = document.documentElement;
  if (htmlEl) {
    if (head.lang instanceof Some) {
      htmlEl.setAttribute("lang", head.lang[0]);
    } else if (headBaseline) {
      if (headBaseline.lang === null) htmlEl.removeAttribute("lang");
      else htmlEl.setAttribute("lang", headBaseline.lang);
    }

    if (head.dir instanceof Some) {
      htmlEl.setAttribute("dir", head.dir[0] instanceof Ltr ? "ltr" : "rtl");
    } else if (headBaseline) {
      if (headBaseline.dir === null) htmlEl.removeAttribute("dir");
      else htmlEl.setAttribute("dir", headBaseline.dir);
    }

    // html classes
    const nextHtmlClasses = new Set(listToArray(head.html_classes));
    for (const cls of managedHtmlClasses) {
      if (!nextHtmlClasses.has(cls)) {
        htmlEl.classList.remove(cls);
        managedHtmlClasses.delete(cls);
      }
    }
    for (const cls of nextHtmlClasses) {
      if (!htmlEl.classList.contains(cls)) {
        htmlEl.classList.add(cls);
      }
      managedHtmlClasses.add(cls);
    }

    // html data-*
    const nextHtmlData = new Map(listToArray(head.html_data));
    for (const [k, prev] of managedHtmlData.entries()) {
      if (!nextHtmlData.has(k)) {
        if (prev === null) htmlEl.removeAttribute(k);
        else htmlEl.setAttribute(k, prev);
        managedHtmlData.delete(k);
      }
    }
    for (const [k, v] of nextHtmlData.entries()) {
      if (k === "data-eui" || !k.startsWith("data-")) continue;
      if (!managedHtmlData.has(k)) {
        managedHtmlData.set(k, htmlEl.getAttribute(k));
      }
      htmlEl.setAttribute(k, v);
    }
  }

  // body classes & data-*
  const bodyEl = document.body;
  if (bodyEl) {
    const nextBodyClasses = new Set(listToArray(head.body_classes));
    for (const cls of managedBodyClasses) {
      if (!nextBodyClasses.has(cls)) {
        bodyEl.classList.remove(cls);
        managedBodyClasses.delete(cls);
      }
    }
    for (const cls of nextBodyClasses) {
      if (!bodyEl.classList.contains(cls)) {
        bodyEl.classList.add(cls);
      }
      managedBodyClasses.add(cls);
    }

    const nextBodyData = new Map(listToArray(head.body_data));
    for (const [k, prev] of managedBodyData.entries()) {
      if (!nextBodyData.has(k)) {
        if (prev === null) bodyEl.removeAttribute(k);
        else bodyEl.setAttribute(k, prev);
        managedBodyData.delete(k);
      }
    }
    for (const [k, v] of nextBodyData.entries()) {
      if (k === "data-eui" || !k.startsWith("data-")) continue;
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
  const metas = listToArray(head.metas);
  for (let i = 0; i < metas.length; i++) {
    const m = metas[i];
    seenIds.add(m.identity);
    let el = existingById.get(m.identity);
    if (!el || el.tagName !== "META") {
      if (el) el.remove();
      el = document.createElement("meta");
      el.setAttribute("data-eui", m.identity);
      headEl.appendChild(el);
    }
    if (m.name instanceof Some) el.setAttribute("name", m.name[0]);
    else el.removeAttribute("name");
    if (m.property instanceof Some) el.setAttribute("property", m.property[0]);
    else el.removeAttribute("property");
    el.setAttribute("content", m.content);
  }

  // Links
  const links = listToArray(head.links);
  for (let i = 0; i < links.length; i++) {
    const l = links[i];
    if (is_blocked_url(l.href)) continue;
    seenIds.add(l.identity);
    let el = existingById.get(l.identity);
    if (!el || el.tagName !== "LINK") {
      if (el) el.remove();
      el = document.createElement("link");
      el.setAttribute("data-eui", l.identity);
      headEl.appendChild(el);
    }
    el.setAttribute("rel", l.rel);
    el.setAttribute("href", l.href);
    const attrs = listToArray(l.attrs);
    const nextAttrNames = new Set(["rel", "href", "data-eui"]);
    for (let j = 0; j < attrs.length; j++) {
      const [k, v] = attrs[j];
      if (k === "data-eui") continue;
      if (isBlockedUrlAttr(k) && is_blocked_url(v)) continue;
      nextAttrNames.add(k);
      el.setAttribute(k, v);
    }
    if (el.attributes) {
      const existingNames = [];
      for (let j = 0; j < el.attributes.length; j++) {
        const attrName = el.attributes[j].name;
        if (!nextAttrNames.has(attrName)) {
          existingNames.push(attrName);
        }
      }
      for (let j = 0; j < existingNames.length; j++) {
        el.removeAttribute(existingNames[j]);
      }
    }
  }

  // JSON-LD scripts
  const jsonLds = listToArray(head.json_lds);
  for (let i = 0; i < jsonLds.length; i++) {
    const j = jsonLds[i];
    seenIds.add(j.identity);
    let el = existingById.get(j.identity);
    if (!el || el.tagName !== "SCRIPT") {
      if (el) el.remove();
      el = document.createElement("script");
      el.setAttribute("type", "application/ld+json");
      el.setAttribute("data-eui", j.identity);
      headEl.appendChild(el);
    }
    if (el.textContent !== j.json) {
      el.textContent = j.json;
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

// =============================================================================
// BrowserHost State Lifecycle API (called from lui/html/browser_host.gleam)
// =============================================================================

export function create_host_state(container) {
  activeHostCount += 1;
  if (headRetainHook !== undefined) headRetainHook();
  return {
    container,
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

export function host_set_prop(state, node, name, propValue) {
  const raw = unwrapPropValue(propValue);
  if (
    typeof raw === "string" &&
    isBlockedUrlAttr(name) &&
    is_blocked_url(raw)
  ) {
    return undefined;
  }

  if (CONTROLLED_PROPS.has(name)) {
    ensureControlledListeners(state);
    if (!node.__lui_ctrl) {
      node.__lui_ctrl = new Map();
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
          state.pendingTopLayer.set(node, { kind: "dialog", modal: true, open: true });
          state.openDialogs.add(node);
        } else if (Boolean(raw)) {
          state.pendingTopLayer.set(node, { kind: "dialog", modal: false, open: true });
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
      state.pendingTopLayer.set(node, { kind: "popover", open: Boolean(raw) });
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
  if (!evStore || typeof evStore.dispatch === "function") {
    evStore = Object.create(null);
    node.__lui_ev = evStore;
  }
  evStore[evType] = { options, handler };
  if (NON_BUBBLING_EVENTS.has(evType)) {
    attachDirectListener(state, node, evType);
  } else {
    ensureDelegated(state, evType);
  }
  return undefined;
}

export function host_remove_event(state, node, evType) {
  const evStore = node.__lui_ev;
  if (evStore && typeof evStore.dispatch !== "function") {
    delete evStore[evType];
  }
  if (NON_BUBBLING_EVENTS.has(evType)) {
    detachDirectListener(state, node, evType);
  }
  return undefined;
}

export function host_clear_events(state, node) {
  if (!node) return undefined;
  node.__lui_ev = null;
  clearDirectListenersOnNode(state, node);
  return undefined;
}

export function host_set_event_record(state, node, optRecord, _isFirst) {
  if (optRecord instanceof None) {
    node.__lui_ev = null;
    clearDirectListenersOnNode(state, node);
    return undefined;
  }
  const rec = optRecord[0];
  node.__lui_ev = rec;

  let cur = rec.event_names;
  let directNeeded = null;
  while (cur instanceof NonEmpty) {
    const evType = cur.head;
    if (NON_BUBBLING_EVENTS.has(evType)) {
      if (directNeeded === null) directNeeded = new Set();
      directNeeded.add(evType);
      attachDirectListener(state, node, evType);
    } else if (!state.listening.has(evType)) {
      ensureDelegated(state, evType);
    }
    cur = cur.tail;
  }

  // Clean up any previously attached direct listener that is no longer in event_names
  const existingDirect = node.__lui_direct;
  if (existingDirect) {
    for (const evType of Array.from(existingDirect.keys())) {
      if (directNeeded === null || !directNeeded.has(evType)) {
        detachDirectListener(state, node, evType);
      }
    }
  }
  return undefined;
}

export function host_remove_node(state, parent, node) {
  if (!node) return undefined;
  if (state.openDialogs.size > 0) {
    for (const dlg of Array.from(state.openDialogs)) {
      if (dlg === node || (typeof node.contains === "function" && node.contains(dlg))) {
        if (dlg.open && typeof dlg.close === "function") {
          try {
            dlg.close();
          } catch (_) {
            // Ignore
          }
        }
        state.openDialogs.delete(dlg);
        state.pendingTopLayer.delete(dlg);
      }
    }
  }
  if (state.directNodes.size > 0) {
    if (node.__lui_direct) {
      clearDirectListenersOnNode(state, node);
    }
    for (const dn of Array.from(state.directNodes)) {
      if (dn === node || (typeof node.contains === "function" && node.contains(dn))) {
        clearDirectListenersOnNode(state, dn);
        dn.__lui_ev = null;
      }
    }
  }
  node.__lui_ev = null;
  if (parent && node.parentNode === parent) {
    parent.removeChild(node);
  } else if (node.parentNode) {
    node.parentNode.removeChild(node);
  }
  return undefined;
}

export function host_clear_children(state, parent) {
  if (!parent) return undefined;
  if (state.openDialogs.size > 0) {
    for (const dlg of Array.from(state.openDialogs)) {
      if (typeof parent.contains === "function" && parent.contains(dlg)) {
        if (dlg.open && typeof dlg.close === "function") {
          try {
            dlg.close();
          } catch (_) {
            // Ignore
          }
        }
        state.openDialogs.delete(dlg);
        state.pendingTopLayer.delete(dlg);
      }
    }
  }
  if (state.directNodes.size > 0) {
    for (const dn of Array.from(state.directNodes)) {
      if (typeof parent.contains === "function" && parent.contains(dn)) {
        clearDirectListenersOnNode(state, dn);
        dn.__lui_ev = null;
      }
    }
  }
  parent.textContent = "";
  return undefined;
}

export function host_commit(state) {
  if (state.pendingTopLayer.size === 0) return undefined;
  const scrollX = typeof window !== "undefined" ? window.scrollX || 0 : 0;
  const scrollY = typeof window !== "undefined" ? window.scrollY || 0 : 0;

  // Sort pending top-layer ops in DOM document order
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
        if (node.open && typeof node.matches === "function" && !node.matches(":modal")) {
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

  if (state.container && typeof state.container.removeEventListener === "function") {
    for (const [evType, listener] of state.delegatedListeners.entries()) {
      state.container.removeEventListener(evType, listener, true);
    }
  }
  state.delegatedListeners.clear();
  state.listening.clear();

  for (const node of Array.from(state.directNodes)) {
    clearDirectListenersOnNode(state, node);
    node.__lui_ev = null;
  }
  state.directNodes.clear();

  for (const dlg of Array.from(state.openDialogs)) {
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
  if (typeof document === "undefined" || typeof document.addEventListener !== "function") {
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
  if (typeof window === "undefined" || typeof window.addEventListener !== "function") {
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

export function get_pathname() {
  if (typeof window === "undefined" || !window.location) return "/";
  return String(window.location.pathname || "/");
}

export function get_search() {
  if (typeof window === "undefined" || !window.location) return "";
  return String(window.location.search || "");
}

export function push_state(url) {
  if (typeof window !== "undefined" && window.history && typeof window.history.pushState === "function") {
    window.history.pushState(null, "", url);
  }
  return undefined;
}

export function replace_state(url) {
  if (typeof window !== "undefined" && window.history && typeof window.history.replaceState === "function") {
    window.history.replaceState(null, "", url);
  }
  return undefined;
}

export function on_popstate(callback) {
  if (typeof window === "undefined" || typeof window.addEventListener !== "function") {
    return () => undefined;
  }
  const listener = () => {
    const loc = window.location;
    const url = loc ? String(loc.pathname || "/") + String(loc.search || "") : "/";
    callback(url);
  };
  window.addEventListener("popstate", listener, false);
  return () => {
    window.removeEventListener("popstate", listener, false);
    return undefined;
  };
}

export function set_title(title) {
  if (typeof document !== "undefined") {
    document.title = title;
  }
  return undefined;
}

// =============================================================================
// Fast Pure HTML Escaping & SSR State JSON Serialization (DOM-free / Node-safe)
// =============================================================================

const HTML_TEXT_ESCAPE_RE = /[&<>]/;
const HTML_ATTR_ESCAPE_RE = /[&"<>]/;

export function escape_html_text(str) {
  if (!HTML_TEXT_ESCAPE_RE.test(str)) return str;
  let out = "";
  let last = 0;
  for (let i = 0; i < str.length; i++) {
    const c = str.charCodeAt(i);
    let rep = null;
    if (c === 38) rep = "&amp;";
    else if (c === 60) rep = "&lt;";
    else if (c === 62) rep = "&gt;";
    if (rep !== null) {
      if (last !== i) out += str.slice(last, i);
      out += rep;
      last = i + 1;
    }
  }
  return last === 0 ? str : out + str.slice(last);
}

export function escape_html_attr(str) {
  if (!HTML_ATTR_ESCAPE_RE.test(str)) return str;
  let out = "";
  let last = 0;
  for (let i = 0; i < str.length; i++) {
    const c = str.charCodeAt(i);
    let rep = null;
    if (c === 38) rep = "&amp;";
    else if (c === 34) rep = "&quot;";
    else if (c === 60) rep = "&lt;";
    else if (c === 62) rep = "&gt;";
    if (rep !== null) {
      if (last !== i) out += str.slice(last, i);
      out += rep;
      last = i + 1;
    }
  }
  return last === 0 ? str : out + str.slice(last);
}

export function encode_ssr_state(rootKey, isStatic, statesMap, deferredVec) {
  const statesObj = Object.create(null);
  if (statesMap && statesMap.size > 0) {
    for (const [k, v] of statesMap.entries()) {
      statesObj[k] = v;
    }
  }
  const payload = {
    v: 1,
    rootKey: String(rootKey ?? ""),
    static: Boolean(isStatic),
    states: statesObj,
    deferred: Array.isArray(deferredVec) ? deferredVec : [],
  };
  return escape_json_for_script(JSON.stringify(payload));
}

export function decode_ssr_state(rawJson) {
  if (!rawJson || rawJson.trim() === "") {
    return new Ok(["", false, new Map(), new Set()]);
  }
  try {
    const parsed = JSON.parse(rawJson);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return new GleamError("Invalid SSR state JSON: expected object");
    }
    const rootKey = typeof parsed.rootKey === "string" ? parsed.rootKey : "";
    const isStatic = Boolean(parsed.static);
    const states = new Map();
    if (parsed.states && typeof parsed.states === "object" && !Array.isArray(parsed.states)) {
      const keys = Object.keys(parsed.states);
      for (let i = 0; i < keys.length; i++) {
        const k = keys[i];
        states.set(k, parsed.states[k]);
      }
    }
    const deferred = new Set();
    if (Array.isArray(parsed.deferred)) {
      for (let i = 0; i < parsed.deferred.length; i++) {
        if (typeof parsed.deferred[i] === "string") {
          deferred.add(parsed.deferred[i]);
        }
      }
    }
    return new Ok([rootKey, isStatic, states, deferred]);
  } catch (err) {
    return new GleamError(err instanceof Error ? err.message : String(err));
  }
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
