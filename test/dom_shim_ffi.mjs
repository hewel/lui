// Lightweight DOM shim for running browser_host + hydrate tests under Node.js.

const VOID_TAGS = new Set([
  "area", "base", "br", "col", "embed", "hr", "img", "input",
  "link", "meta", "param", "source", "track", "wbr",
]);

const HTML_NS = "http://www.w3.org/1999/xhtml";
const SVG_NS = "http://www.w3.org/2000/svg";

function decodeEntities(str) {
  return str
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&amp;/g, "&");
}

function escapeText(str) {
  return String(str).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function escapeAttr(str) {
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/"/g, "&quot;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

class ShimEvent {
  constructor(type, init = {}) {
    this.type = type;
    this.bubbles = init.bubbles !== undefined ? Boolean(init.bubbles) : true;
    this.cancelable = init.cancelable !== undefined ? Boolean(init.cancelable) : true;
    this.defaultPrevented = false;
    this.propagationStopped = false;
    this.target = null;
    this.currentTarget = null;
    this.button = init.button ?? 0;
    this.buttons = init.buttons ?? 0;
    this.clientX = init.clientX ?? 0;
    this.clientY = init.clientY ?? 0;
    this.altKey = Boolean(init.altKey);
    this.ctrlKey = Boolean(init.ctrlKey);
    this.metaKey = Boolean(init.metaKey);
    this.shiftKey = Boolean(init.shiftKey);
    this.key = init.key ?? "";
    this.code = init.code ?? "";
    this.repeat = Boolean(init.repeat);
    this.isComposing = Boolean(init.isComposing);
    this.data = init.data ?? null;
    this.inputType = init.inputType ?? "";
    this.pointerId = init.pointerId ?? 0;
    this.pointerType = init.pointerType ?? "";
    this.detail = init.detail;
  }

  preventDefault() {
    if (this.cancelable) this.defaultPrevented = true;
  }

  stopPropagation() {
    this.propagationStopped = true;
  }
}

class ShimNode {
  constructor(nodeType) {
    this.nodeType = nodeType;
    this.parentNode = null;
    this.childNodes = [];
    this._listeners = new Map();
  }

  get firstChild() {
    return this.childNodes.length > 0 ? this.childNodes[0] : null;
  }

  get lastChild() {
    return this.childNodes.length > 0 ? this.childNodes[this.childNodes.length - 1] : null;
  }

  get nextSibling() {
    if (!this.parentNode) return null;
    const idx = this.parentNode.childNodes.indexOf(this);
    if (idx === -1 || idx + 1 >= this.parentNode.childNodes.length) return null;
    return this.parentNode.childNodes[idx + 1];
  }

  get previousSibling() {
    if (!this.parentNode) return null;
    const idx = this.parentNode.childNodes.indexOf(this);
    if (idx <= 0) return null;
    return this.parentNode.childNodes[idx - 1];
  }

  get children() {
    return this.childNodes.filter((n) => n.nodeType === 1);
  }

  contains(other) {
    let cur = other;
    while (cur) {
      if (cur === this) return true;
      cur = cur.parentNode;
    }
    return false;
  }

  appendChild(child) {
    return this.insertBefore(child, null);
  }

  insertBefore(child, refNode) {
    if (child.nodeType === 11) {
      const moved = child.childNodes.slice();
      for (const item of moved) {
        this.insertBefore(item, refNode);
      }
      return child;
    }
    if (child.parentNode) {
      child.parentNode.removeChild(child);
    }
    if (refNode === null || refNode === undefined) {
      this.childNodes.push(child);
    } else {
      const idx = this.childNodes.indexOf(refNode);
      if (idx === -1) this.childNodes.push(child);
      else this.childNodes.splice(idx, 0, child);
    }
    child.parentNode = this;
    return child;
  }

  removeChild(child) {
    const idx = this.childNodes.indexOf(child);
    if (idx !== -1) {
      this.childNodes.splice(idx, 1);
      child.parentNode = null;
    }
    return child;
  }

  remove() {
    if (this.parentNode) this.parentNode.removeChild(this);
  }

  addEventListener(type, fn, capture = false) {
    const key = `${type}:${Boolean(capture)}`;
    let list = this._listeners.get(key);
    if (!list) {
      list = [];
      this._listeners.set(key, list);
    }
    if (!list.includes(fn)) list.push(fn);
  }

  removeEventListener(type, fn, capture = false) {
    const key = `${type}:${Boolean(capture)}`;
    const list = this._listeners.get(key);
    if (!list) return;
    const idx = list.indexOf(fn);
    if (idx !== -1) list.splice(idx, 1);
  }

  dispatchEvent(ev) {
    ev.target = this;
    const path = [];
    let cur = this;
    while (cur) {
      path.push(cur);
      cur = cur.parentNode;
    }
    // Capture phase (top -> down, excluding target)
    for (let i = path.length - 1; i >= 1; i--) {
      if (ev.propagationStopped) break;
      const node = path[i];
      const list = node._listeners.get(`${ev.type}:true`);
      if (list) {
        ev.currentTarget = node;
        for (const fn of list.slice()) fn(ev);
      }
    }
    // Target phase
    if (!ev.propagationStopped) {
      ev.currentTarget = this;
      for (const cap of [true, false]) {
        const list = this._listeners.get(`${ev.type}:${cap}`);
        if (list) {
          for (const fn of list.slice()) fn(ev);
        }
      }
    }
    // Bubble phase
    if (ev.bubbles) {
      for (let i = 1; i < path.length; i++) {
        if (ev.propagationStopped) break;
        const node = path[i];
        const list = node._listeners.get(`${ev.type}:false`);
        if (list) {
          ev.currentTarget = node;
          for (const fn of list.slice()) fn(ev);
        }
      }
    }
    return !ev.defaultPrevented;
  }
}

class ShimText extends ShimNode {
  constructor(text) {
    super(3);
    this._text = String(text);
  }
  get nodeValue() { return this._text; }
  set nodeValue(v) { this._text = String(v); }
  get textContent() { return this._text; }
  set textContent(v) { this._text = String(v); }
  get outerHTML() { return escapeText(this._text); }
}

class ShimComment extends ShimNode {
  constructor(text) {
    super(8);
    this._text = String(text);
  }
  get nodeValue() { return this._text; }
  set nodeValue(v) { this._text = String(v); }
  get textContent() { return this._text; }
  set textContent(v) { this._text = String(v); }
  get outerHTML() { return `<!--${this._text}-->`; }
}

class ShimDocumentFragment extends ShimNode {
  constructor() {
    super(11);
  }
  get textContent() {
    return this.childNodes.map((c) => c.textContent).join("");
  }
  set textContent(v) {
    this.childNodes = [];
    if (v) this.appendChild(new ShimText(v));
  }
}

class ShimStyle {
  constructor(el) {
    this._el = el;
    this._map = new Map();
  }
  setProperty(name, value) {
    if (value === "" || value === null || value === undefined) {
      this._map.delete(name);
    } else {
      this._map.set(name, String(value));
    }
    this._syncAttr();
  }
  removeProperty(name) {
    this._map.delete(name);
    this._syncAttr();
  }
  getPropertyValue(name) {
    return this._map.get(name) ?? "";
  }
  _loadFromCssText(css) {
    this._map.clear();
    for (const part of String(css).split(";")) {
      const idx = part.indexOf(":");
      if (idx > 0) {
        const k = part.slice(0, idx).trim();
        const v = part.slice(idx + 1).trim();
        if (k) this._map.set(k, v);
      }
    }
  }
  _syncAttr() {
    if (this._map.size === 0) {
      this._el._attrs.delete("style");
    } else {
      const pairs = [];
      for (const [k, v] of this._map.entries()) pairs.push(`${k}:${v}`);
      this._el._attrs.set("style", pairs.join(";"));
    }
  }
}

class ShimClassList {
  constructor(el) {
    this._el = el;
  }
  _tokens() {
    const raw = this._el._attrs.get("class") || "";
    return raw.trim() ? raw.trim().split(/\s+/) : [];
  }
  _write(tokens) {
    if (tokens.length === 0) this._el._attrs.delete("class");
    else this._el._attrs.set("class", tokens.join(" "));
  }
  contains(cls) {
    return this._tokens().includes(cls);
  }
  add(...clss) {
    const tokens = this._tokens();
    for (const c of clss) {
      if (c && !tokens.includes(c)) tokens.push(c);
    }
    this._write(tokens);
  }
  remove(...clss) {
    const drop = new Set(clss);
    this._write(this._tokens().filter((t) => !drop.has(t)));
  }
}

class ShimElement extends ShimNode {
  constructor(tag, namespaceURI = HTML_NS) {
    super(1);
    this.namespaceURI = namespaceURI;
    this.localName = namespaceURI === SVG_NS ? tag : String(tag).toLowerCase();
    this.tagName = namespaceURI === SVG_NS ? tag : String(tag).toUpperCase();
    this._attrs = new Map();
    this.style = new ShimStyle(this);
    this.classList = new ShimClassList(this);
    this._value = undefined;
    this._checked = undefined;
    this._selected = undefined;
    this._open = undefined;
  }

  get id() { return this._attrs.get("id") || ""; }
  set id(v) { this.setAttribute("id", String(v)); }

  get href() { return this._attrs.get("href") || ""; }
  set href(v) { this.setAttribute("href", String(v)); }

  get formAction() { return this._attrs.get("formaction") || ""; }
  set formAction(v) { this.setAttribute("formaction", String(v)); }

  get className() { return this._attrs.get("class") || ""; }
  set className(v) {
    if (v === "" || v === null || v === undefined) this._attrs.delete("class");
    else this._attrs.set("class", String(v));
  }

  get options() {
    if (this.tagName !== "SELECT") return undefined;
    const out = [];
    const walk = (n) => {
      for (const c of n.childNodes) {
        if (c.nodeType !== 1) continue;
        if (c.tagName === "OPTION") out.push(c);
        else if (c.tagName === "OPTGROUP") walk(c);
      }
    };
    walk(this);
    return out;
  }

  get multiple() {
    return this._attrs.has("multiple");
  }

  get defaultSelected() {
    return this._attrs.has("selected");
  }

  get value() {
    if (this.tagName === "SELECT") {
      const opts = this.options;
      for (const opt of opts) {
        if (opt.selected) return opt.value;
      }
      return "";
    }
    if (this.tagName === "OPTION") {
      if (this._value !== undefined) return this._value;
      if (this._attrs.has("value")) return this._attrs.get("value");
      return this.textContent;
    }
    if (this._value !== undefined) return this._value;
    if (this.tagName === "TEXTAREA") return this.textContent;
    return this._attrs.get("value") || "";
  }
  set value(v) {
    const str = String(v);
    if (this.tagName === "SELECT") {
      const opts = this.options;
      let matched = false;
      for (const opt of opts) {
        if (!matched && opt.value === str) {
          opt._selected = true;
          matched = true;
        } else {
          opt._selected = false;
        }
      }
      this._value = str;
      return;
    }
    this._value = str;
  }

  get checked() {
    if (this._checked !== undefined) return this._checked;
    return this._attrs.has("checked");
  }
  set checked(v) { this._checked = Boolean(v); }

  get selected() {
    if (this._selected !== undefined) return this._selected;
    if (this.tagName === "OPTION") {
      let parent = this.parentNode;
      if (parent && parent.tagName === "OPTGROUP") parent = parent.parentNode;
      if (parent && parent.tagName === "SELECT" && !parent.multiple) {
        const sizeAttr = Number.parseInt(parent._attrs.get("size") || "1", 10);
        const displaySize = Number.isFinite(sizeAttr) && sizeAttr > 0 ? sizeAttr : 1;
        const opts = parent.options;
        const anyExplicit = opts.some((o) => o._selected === true);
        if (anyExplicit) return false;
        let lastDefault = -1;
        for (let i = 0; i < opts.length; i++) {
          if (opts[i]._attrs.has("selected")) lastDefault = i;
        }
        if (lastDefault !== -1) return opts[lastDefault] === this;
        if (displaySize <= 1) {
          const firstEnabled = opts.find((o) => !o._attrs.has("disabled"));
          return firstEnabled === this;
        }
        return false;
      }
    }
    return this._attrs.has("selected");
  }
  set selected(v) {
    const next = Boolean(v);
    if (this.tagName === "OPTION" && next) {
      let parent = this.parentNode;
      if (parent && parent.tagName === "OPTGROUP") parent = parent.parentNode;
      if (parent && parent.tagName === "SELECT" && !parent.multiple) {
        for (const opt of parent.options) opt._selected = false;
      }
    }
    this._selected = next;
  }

  get open() {
    if (this._open !== undefined) return this._open;
    return this._attrs.has("open");
  }
  set open(v) {
    this._open = Boolean(v);
    if (this._open) this._attrs.set("open", "");
    else this._attrs.delete("open");
  }

  get attributes() {
    const out = [];
    for (const [name, value] of this._attrs.entries()) {
      out.push({ name, value });
    }
    return out;
  }

  getAttribute(name) {
    return this._attrs.has(name) ? this._attrs.get(name) : null;
  }

  hasAttribute(name) {
    return this._attrs.has(name);
  }

  setAttribute(name, value) {
    const str = String(value);
    this._attrs.set(name, str);
    if (name === "style") this.style._loadFromCssText(str);
  }

  setAttributeNS(_ns, name, value) {
    this.setAttribute(name, value);
  }

  removeAttribute(name) {
    this._attrs.delete(name);
    if (name === "style") this.style._map.clear();
  }

  get textContent() {
    return this.childNodes.map((c) => c.textContent).join("");
  }

  set textContent(v) {
    for (const c of this.childNodes) c.parentNode = null;
    this.childNodes = [];
    const s = String(v);
    if (s !== "") this.appendChild(new ShimText(s));
  }

  get innerHTML() {
    return this.childNodes.map((c) => c.outerHTML).join("");
  }

  set innerHTML(html) {
    for (const c of this.childNodes) c.parentNode = null;
    this.childNodes = [];
    const parsed = parseHtmlFragment(String(html));
    for (const n of parsed) this.appendChild(n);
  }

  get outerHTML() {
    const tag = this.localName;
    let out = `<${tag}`;
    for (const [k, v] of this._attrs.entries()) {
      out += v === "" && (k === "disabled" || k === "checked" || k === "selected" || k === "hidden" || k === "open")
        ? ` ${k}`
        : ` ${k}="${escapeAttr(v)}"`;
    }
    out += ">";
    if (VOID_TAGS.has(tag)) return out;
    out += this.innerHTML;
    out += `</${tag}>`;
    return out;
  }

  querySelectorAll(selector) {
    const results = [];
    const match = compileSelector(selector);
    const walk = (node) => {
      for (const child of node.childNodes) {
        if (child.nodeType === 1) {
          if (match(child)) results.push(child);
          walk(child);
        }
      }
    };
    walk(this);
    return results;
  }

  querySelector(selector) {
    const all = this.querySelectorAll(selector);
    return all.length > 0 ? all[0] : null;
  }

  scrollIntoView() {
    if (Array.isArray(globalThis.__lui_scroll_log)) {
      const id = this.getAttribute("id");
      const name = this.getAttribute("name");
      if (id) globalThis.__lui_scroll_log.push(`id:${id}`);
      else if (name) globalThis.__lui_scroll_log.push(`name:${name}`);
      else globalThis.__lui_scroll_log.push(`tag:${this.localName}`);
    }
  }
}

function compileSelector(sel) {
  const s = sel.trim();
  if (s === "") {
    throw new SyntaxError("Empty selector");
  }
  if (s.startsWith("#")) {
    const id = s.slice(1);
    return (el) => el.getAttribute("id") === id;
  }
  if (s.startsWith(".")) {
    const cls = s.slice(1);
    return (el) => el.classList.contains(cls);
  }
  const attrMatch = s.match(/^\[([^=\]]+)(?:="([^"]*)")?\]$/);
  if (attrMatch) {
    const [, name, val] = attrMatch;
    if (val === undefined) return (el) => el.hasAttribute(name);
    return (el) => el.getAttribute(name) === val;
  }
  if (s.includes("[") || s.includes("]")) {
    throw new SyntaxError("Invalid selector: " + sel);
  }
  const lower = s.toLowerCase();
  return (el) => el.localName.toLowerCase() === lower;
}

function parseHtmlFragment(html) {
  const root = new ShimDocumentFragment();
  const stack = [root];
  let i = 0;
  const len = html.length;

  while (i < len) {
    const lt = html.indexOf("<", i);
    if (lt === -1) {
      const txt = decodeEntities(html.slice(i));
      if (txt) stack[stack.length - 1].appendChild(new ShimText(txt));
      break;
    }
    if (lt > i) {
      const txt = decodeEntities(html.slice(i, lt));
      if (txt) stack[stack.length - 1].appendChild(new ShimText(txt));
    }
    if (html.startsWith("<!--", lt)) {
      const end = html.indexOf("-->", lt + 4);
      const commentEnd = end === -1 ? len : end;
      stack[stack.length - 1].appendChild(new ShimComment(html.slice(lt + 4, commentEnd)));
      i = end === -1 ? len : end + 3;
      continue;
    }
    if (html[lt + 1] === "/") {
      const gt = html.indexOf(">", lt + 2);
      const closeTag = (gt === -1 ? html.slice(lt + 2) : html.slice(lt + 2, gt)).trim().toLowerCase();
      for (let k = stack.length - 1; k >= 1; k--) {
        if (stack[k].localName.toLowerCase() === closeTag) {
          stack.length = k;
          break;
        }
      }
      i = gt === -1 ? len : gt + 1;
      continue;
    }
    // Opening tag
    let pos = lt + 1;
    let tagEnd = pos;
    while (tagEnd < len && !/[\s/>]/.test(html[tagEnd])) tagEnd++;
    const rawTag = html.slice(pos, tagEnd);
    const parent = stack[stack.length - 1];
    const inSvg = rawTag === "svg" || (parent.namespaceURI === SVG_NS && parent.localName !== "foreignObject");
    const el = new ShimElement(rawTag, inSvg ? SVG_NS : HTML_NS);
    pos = tagEnd;

    let selfClosing = false;
    while (pos < len) {
      while (pos < len && /\s/.test(html[pos])) pos++;
      if (pos >= len) break;
      if (html[pos] === ">") {
        pos++;
        break;
      }
      if (html[pos] === "/" && html[pos + 1] === ">") {
        selfClosing = true;
        pos += 2;
        break;
      }
      // Attribute name
      let nameStart = pos;
      while (pos < len && !/[\s=/>]/.test(html[pos])) pos++;
      const attrName = html.slice(nameStart, pos);
      while (pos < len && /\s/.test(html[pos])) pos++;
      let attrVal = "";
      if (html[pos] === "=") {
        pos++;
        while (pos < len && /\s/.test(html[pos])) pos++;
        if (html[pos] === '"' || html[pos] === "'") {
          const q = html[pos++];
          const vStart = pos;
          while (pos < len && html[pos] !== q) pos++;
          attrVal = decodeEntities(html.slice(vStart, pos));
          if (html[pos] === q) pos++;
        } else {
          const vStart = pos;
          while (pos < len && !/[\s>]/.test(html[pos])) pos++;
          attrVal = decodeEntities(html.slice(vStart, pos));
        }
      }
      if (attrName) el.setAttribute(attrName, attrVal);
    }

    parent.appendChild(el);
    const lowerTag = rawTag.toLowerCase();
    if (lowerTag === "script" && !selfClosing) {
      const closeIdx = html.toLowerCase().indexOf("</script>", pos);
      if (closeIdx === -1) {
        el.appendChild(new ShimText(html.slice(pos)));
        i = len;
      } else {
        el.appendChild(new ShimText(html.slice(pos, closeIdx)));
        i = closeIdx + "</script>".length;
      }
      continue;
    }
    if (!selfClosing && !VOID_TAGS.has(lowerTag)) {
      stack.push(el);
    }
    i = pos;
  }

  return root.childNodes.slice();
}

class ShimDocument extends ShimNode {
  constructor() {
    super(9);
    this.documentElement = new ShimElement("html");
    this.head = new ShimElement("head");
    this.body = new ShimElement("body");
    this.documentElement.appendChild(this.head);
    this.documentElement.appendChild(this.body);
    this.appendChild(this.documentElement);
    this.title = "";
  }

  createElement(tag) { return new ShimElement(tag); }
  createElementNS(ns, tag) { return new ShimElement(tag, ns); }
  createTextNode(text) { return new ShimText(text); }
  createComment(text) { return new ShimComment(text); }
  createDocumentFragment() { return new ShimDocumentFragment(); }

  querySelector(selector) { return this.documentElement.querySelector(selector); }
  querySelectorAll(selector) { return this.documentElement.querySelectorAll(selector); }
  getElementById(id) { return this.documentElement.querySelector(`#${id}`); }
  getElementsByName(name) {
    const results = [];
    const walk = (node) => {
      for (const child of node.childNodes) {
        if (child.nodeType === 1) {
          if (child.getAttribute("name") === name) results.push(child);
          walk(child);
        }
      }
    };
    walk(this.documentElement);
    return results;
  }
}

// --- Test Harness Exports ---

export function install_fresh_document(htmlAttrs, bodyAttrs, headHtml, bodyHtml) {
  const doc = new ShimDocument();
  if (htmlAttrs) {
    const tmp = parseHtmlFragment(`<div ${htmlAttrs}></div>`)[0];
    if (tmp) {
      for (const a of tmp.attributes) doc.documentElement.setAttribute(a.name, a.value);
    }
  }
  if (bodyAttrs) {
    const tmp = parseHtmlFragment(`<div ${bodyAttrs}></div>`)[0];
    if (tmp) {
      for (const a of tmp.attributes) doc.body.setAttribute(a.name, a.value);
    }
  }
  if (headHtml) {
    doc.head.innerHTML = headHtml;
    const titleEl = doc.head.querySelector("title");
    if (titleEl) doc.title = titleEl.textContent;
  }
  const container = doc.createElement("div");
  container.setAttribute("id", "app");
  container.innerHTML = bodyHtml || "";
  doc.body.appendChild(container);

  globalThis.__lui_scroll_log = [];
  globalThis.document = doc;
  globalThis.window = {
    document: doc,
    location: { pathname: "/", search: "", hash: "" },
    history: {
      pushState(_s, _t, url) { this._url = url; },
      replaceState(_s, _t, url) { this._url = url; },
    },
    scrollTo(x, y) {
      globalThis.__lui_scroll_log.push(`top:${x},${y}`);
    },
    addEventListener() {},
    removeEventListener() {},
  };
  return container;
}

export function get_inner_html(node) {
  return node.innerHTML;
}

export function get_outer_html(node) {
  return node.outerHTML;
}

export function get_document_title() {
  return globalThis.document ? globalThis.document.title : "";
}

export function get_html_attr(name) {
  const v = globalThis.document?.documentElement?.getAttribute(name);
  return v === null || v === undefined ? "" : v;
}

export function get_body_attr(name) {
  const v = globalThis.document?.body?.getAttribute(name);
  return v === null || v === undefined ? "" : v;
}

export function get_head_html() {
  return globalThis.document?.head ? globalThis.document.head.innerHTML : "";
}

export function add_shell_html_class(cls) {
  globalThis.document?.documentElement?.classList.add(cls);
  return undefined;
}

export function query_in(container, selector) {
  return container.querySelector(selector);
}

export function same_dom_node(a, b) {
  return a === b;
}

export function dispatch_click(el) {
  const ev = new ShimEvent("click", { bubbles: true, cancelable: true, button: 0 });
  el.dispatchEvent(ev);
  return ev.defaultPrevented;
}

export function dispatch_ctrl_click(el) {
  const ev = new ShimEvent("click", { bubbles: true, cancelable: true, button: 0, ctrlKey: true });
  el.dispatchEvent(ev);
  return ev.defaultPrevented;
}

export function dispatch_input(el, value) {
  el.value = value;
  const ev = new ShimEvent("input", { bubbles: true, cancelable: true, data: value, inputType: "insertText" });
  el.dispatchEvent(ev);
  return ev.defaultPrevented;
}

export function get_prop_value(el) {
  return String(el.value ?? "");
}

export function get_prop_checked(el) {
  return Boolean(el.checked);
}

export function get_prop_selected(el) {
  return Boolean(el.selected);
}

export function set_option_selected(el, selected) {
  el.selected = Boolean(selected);
  return undefined;
}

export function get_prop_href(el) {
  return el.href === undefined || el.href === null ? "" : String(el.href);
}

export function upgrade_custom_element_around(
  tag,
  className,
  prependHtml,
  betweenHtml,
  appendHtml,
) {
  for (const el of document.querySelectorAll(tag)) {
    if (className) el.setAttribute("class", className);
    const first = el.firstChild;
    for (const child of parseHtmlFragment(prependHtml)) {
      el.insertBefore(child, first);
    }
    if (betweenHtml && el.childNodes.length >= 2) {
      const secondDeclared = el.childNodes[el.childNodes.length - 1];
      for (const child of parseHtmlFragment(betweenHtml)) {
        el.insertBefore(child, secondDeclared);
      }
    }
    for (const child of parseHtmlFragment(appendHtml)) {
      el.appendChild(child);
    }
  }
}

export function get_attr(el, name) {
  const v = el.getAttribute(name);
  return v === null || v === undefined ? "" : v;
}

export function has_attr(el, name) {
  return el.hasAttribute(name);
}

export function namespace_uri(el) {
  return el.namespaceURI;
}

export function define_custom_element(tag, lightDom) {
  // Simulate defining an element after parsing: existing instances upgrade in place.
  class Definition {
    connectedCallback(el) {
      for (const child of parseHtmlFragment(lightDom)) el.appendChild(child);
    }
  }
  window.customElements = { get: (name) => name === tag ? Definition : undefined };
  const definition = new Definition();
  for (const el of document.querySelectorAll(tag)) definition.connectedCallback(el);
}

export function dispatch_scroll(el) {
  el.dispatchEvent(new ShimEvent("scroll", { bubbles: false, cancelable: false }));
}

export function listener_count(el, type) {
  return (el._listeners.get(`${type}:false`)?.length ?? 0)
    + (el._listeners.get(`${type}:true`)?.length ?? 0);
}

// Opt-in history fixture. A traversal is requested synchronously, then the test
// advances one browser turn (including popstate) explicitly.
export function install_history() {
  return install_history_at("/");
}

export function install_history_at(initialUrl) {
  const target = new ShimNode(0);
  const entries = [{ state: null, url: initialUrl || "/" }];
  const pending = [];
  let index = 0;
  let failNextGo = false;
  const location = window.location;
  const syncLocation = () => {
    const { pathname, search, hash } = new URL(entries[index].url, "https://example.test");
    Object.assign(location, { pathname, search, hash });
  };
  syncLocation();
  window.addEventListener = target.addEventListener.bind(target);
  window.removeEventListener = target.removeEventListener.bind(target);
  window.history = {
    get state() { return entries[index].state; },
    pushState(state, _title, url) {
      entries.splice(++index, entries.length, { state, url });
      syncLocation();
    },
    replaceState(state, _title, url) {
      entries[index] = { state, url };
      syncLocation();
    },
    pushNativePop(url) {
      entries.splice(++index, entries.length, { state: null, url });
      syncLocation();
      const event = new ShimEvent("popstate", { bubbles: false });
      event.state = null;
      target.dispatchEvent(event);
    },
    go(delta) {
      if (failNextGo) {
        failNextGo = false;
        throw new Error("history.go failed");
      }
      pending.push(delta);
    },
    failNextGo() { failNextGo = true; },
    turn() {
      if (pending.length === 0) return false;
      const next = index + pending.shift();
      if (next < 0 || next >= entries.length) return false;
      index = next;
      syncLocation();
      const event = new ShimEvent("popstate", { bubbles: false });
      event.state = entries[index].state;
      target.dispatchEvent(event);
      return true;
    },
  };
}

export function history_push_native_pop(url) {
  window.history.pushNativePop(url);
}

export function scroll_log() {
  return Array.isArray(globalThis.__lui_scroll_log)
    ? globalThis.__lui_scroll_log.join("|")
    : "";
}

export function clear_scroll_log() {
  globalThis.__lui_scroll_log = [];
  return undefined;
}

export function document_click_listener_count() {
  return globalThis.document ? listener_count(globalThis.document, "click") : 0;
}

export function history_turn() {
  return window.history.turn();
}

export function fail_next_history_go() {
  window.history.failNextGo();
}

export function history_push_foreign(url) {
  window.history.pushState({ foreign: true }, "", url);
}

export function history_state_stamp() {
  const st = window.history.state;
  const meta = st && typeof st === "object" ? st.__lui_history : null;
  if (!meta) return "";
  return `${meta.lineage}|${meta.key}|${meta.index}`;
}

export function history_current_pathname() {
  return window.location.pathname;
}

export function throw_null_proto() {
  throw Object.create(null);
}

export function throw_error(message) {
  throw new Error(message);
}

export function dispatch_nonfinite_pointer(el) {
  el.getBoundingClientRect = () => ({ left: Number.POSITIVE_INFINITY, top: Number.NaN });
  const ev = new ShimEvent("pointerdown", {
    bubbles: true,
    cancelable: true,
    clientX: Number.NaN,
    clientY: Number.POSITIVE_INFINITY,
    button: 1e20,
    buttons: -Number.POSITIVE_INFINITY,
    pointerId: Number.NaN,
    pointerType: "mouse",
  });
  el.dispatchEvent(ev);
  return ev.defaultPrevented;
}

export function history_replace_max_safe_stamp(url) {
  window.history.replaceState(
    {
      __lui_history: {
        v: 1,
        lineage: "old-lineage",
        key: "max-entry",
        index: Number.MAX_SAFE_INTEGER,
      },
    },
    "",
    url,
  );
  return undefined;
}

export function fake_dom_shaped_host_node() {
  return {
    nodeType: 1,
    appendChild() {},
    insertBefore() {},
    removeChild() {},
  };
}

export function unpaired_surrogate() {
  return JSON.parse('"\\uD800"');
}

export function nan_float() {
  return Number.NaN;
}

export function neg_zero_float() {
  return -0.0;
}

class CustomEqualsBox {
  constructor(tag, allowEqual) {
    this.tag = tag;
    this.allowEqual = allowEqual;
  }
  equals(_other) {
    return this.allowEqual;
  }
}

export function make_custom_equals_box(tag, allowEqual) {
  return new CustomEqualsBox(tag, allowEqual);
}

class PrivateFieldBox {
  #secret;
  constructor(secret) {
    this.#secret = secret;
  }
  read() {
    return this.#secret;
  }
}

export function make_private_field_box(secret) {
  return new PrivateFieldBox(secret);
}
