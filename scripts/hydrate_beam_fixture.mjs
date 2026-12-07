import assert from "node:assert/strict";
import fs from "node:fs";
import {
  install_fresh_document,
  query_in,
  dispatch_click,
  get_document_title,
  get_html_attr,
  get_body_attr,
} from "../test/dom_shim_ffi.mjs";
import { hydrate_fixture } from "../build/dev/javascript/lui/beam_ssr_fixture.mjs";
import {
  is_adopted,
  flush_sync,
  dispose,
} from "../build/dev/javascript/lui/lui.mjs";

const rawStdin = fs.readFileSync(0, "utf8");
const payload = JSON.parse(rawStdin);

assert.equal(typeof payload.html, "string");
assert.equal(typeof payload.stateJson, "string");
assert.equal(typeof payload.queryJson, "string");

// Verify head & shell markup produced on BEAM
assert.ok(payload.headHtml.includes("<title>Badge 99 | BeamE2E</title>"));
assert.ok(payload.headHtml.includes("content=\"beam&lt;/script&gt;\""));
assert.ok(payload.headHtml.includes("href=\"/beam.css\""));
assert.ok(payload.headHtml.includes("{\"count\":10}"));
assert.ok(payload.htmlAttrs.includes("lang=\"en\""));
assert.ok(payload.htmlAttrs.includes("class=\"beam-shell\""));
assert.ok(payload.bodyAttrs.includes("data-origin=\"beam\""));

function collectNodes(root, out = []) {
  out.push(root);
  for (const ch of root.childNodes || []) {
    collectNodes(ch, out);
  }
  return out;
}

function instrumentAdoptionRepairs(container) {
  const repairs = [];
  const nodes = collectNodes(container);

  for (const node of nodes) {
    if (node.nodeType === 1) {
      const origSetAttr = node.setAttribute.bind(node);
      node.setAttribute = (k, v) => {
        const prev = node.getAttribute(k);
        if (prev !== String(v)) {
          repairs.push(`setAttribute(${node.localName}, ${k}: ${prev} -> ${v})`);
        }
        return origSetAttr(k, v);
      };
      const origRemoveAttr = node.removeAttribute.bind(node);
      node.removeAttribute = (k) => {
        if (node.hasAttribute(k)) {
          repairs.push(`removeAttribute(${node.localName}, ${k})`);
        }
        return origRemoveAttr(k);
      };
      if (typeof node.replaceChild === "function") {
        const origReplace = node.replaceChild.bind(node);
        node.replaceChild = (next, old) => {
          repairs.push(`replaceChild(${node.localName}, ${old?.localName ?? old?.nodeType} -> ${next?.localName ?? next?.nodeType})`);
          return origReplace(next, old);
        };
      }
      const origRemove = node.removeChild.bind(node);
      node.removeChild = (old) => {
        repairs.push(`removeChild(${node.localName}, ${old?.localName ?? old?.nodeType})`);
        return origRemove(old);
      };
      const origInsert = node.insertBefore.bind(node);
      node.insertBefore = (next, ref) => {
        repairs.push(`insertBefore(${node.localName}, ${next?.localName ?? next?.nodeType})`);
        return origInsert(next, ref);
      };
      const origAppend = node.appendChild.bind(node);
      node.appendChild = (next) => {
        repairs.push(`appendChild(${node.localName}, ${next?.localName ?? next?.nodeType})`);
        return origAppend(next);
      };
      if (node.localName === "input" || node.localName === "textarea" || node.localName === "select") {
        const proto = Object.getPrototypeOf(node);
        const valueDesc = Object.getOwnPropertyDescriptor(proto, "value");
        if (valueDesc && valueDesc.get && valueDesc.set) {
          Object.defineProperty(node, "value", {
            configurable: true,
            get() {
              return valueDesc.get.call(this);
            },
            set(v) {
              const prev = valueDesc.get.call(this);
              const next = String(v);
              if (next !== prev) {
                repairs.push(`propChange(${node.localName}, value: ${prev} -> ${next})`);
              }
              return valueDesc.set.call(this, v);
            },
          });
        }
        const checkedDesc = Object.getOwnPropertyDescriptor(proto, "checked");
        if (checkedDesc && checkedDesc.get && checkedDesc.set) {
          Object.defineProperty(node, "checked", {
            configurable: true,
            get() {
              return checkedDesc.get.call(this);
            },
            set(v) {
              const prev = checkedDesc.get.call(this);
              const next = Boolean(v);
              if (next !== prev) {
                repairs.push(`propChange(${node.localName}, checked: ${prev} -> ${next})`);
              }
              return checkedDesc.set.call(this, v);
            },
          });
        }
      }
    } else if (node.nodeType === 3) {
      let cur = node._text;
      for (const prop of ["textContent", "data", "nodeValue"]) {
        Object.defineProperty(node, prop, {
          configurable: true,
          get() {
            return cur;
          },
          set(v) {
            const next = String(v);
            if (next !== cur) {
              repairs.push(`textChange(${prop}: ${JSON.stringify(cur)} -> ${JSON.stringify(next)})`);
            }
            cur = next;
            node._text = next;
          },
        });
      }
    }
  }

  function restore() {
    for (const node of nodes) {
      if (node.nodeType === 1) {
        delete node.setAttribute;
        delete node.removeAttribute;
        delete node.replaceChild;
        delete node.removeChild;
        delete node.insertBefore;
        delete node.appendChild;
        delete node.value;
        delete node.checked;
      } else if (node.nodeType === 3) {
        delete node.textContent;
        delete node.data;
        delete node.nodeValue;
      }
    }
  }

  return { repairs, restore };
}

// =============================================================================
// 1. Positive E2E: Real BEAM SSR HTML + v1 State + v2 Query -> JS Hydration
// =============================================================================
{
  const container = install_fresh_document(
    payload.htmlAttrs,
    payload.bodyAttrs,
    payload.headHtml,
    payload.html,
  );

  // Capture exact pre-hydration DOM nodes
  const preRootBtn = query_in(container, '[data-role="root-inc"]');
  const preRootLabel = query_in(container, '[data-role="root-label"]');
  const preFloatInput = query_in(container, '[data-role="float-input"]');
  const preFloatOne = query_in(container, '[data-role="float-input-one"]');
  const preFloatExp = query_in(container, '[data-role="float-input-exp"]');
  const preBadge = query_in(container, '[data-role="badge"]');
  const preCombBadge = query_in(container, '[data-role="comb-badge"]');
  const preDiscBtn = query_in(container, '[data-role="disclosure-btn"]');
  const preFeat = query_in(container, '[data-role="feature"]');
  const preRoute = query_in(container, '[data-role="route"]');
  const preQueryUser = query_in(container, '[data-role="query-user"]');
  const preFoSpan = query_in(container, '[data-role="fo-span"]');
  const preLoadingSpan = query_in(container, '[data-lazy="loading"]');
  const preSvg = query_in(container, "svg");
  const prePath = query_in(container, "path");

  assert.ok(preRootBtn && preRootLabel && preFloatInput && preFloatOne && preFloatExp && preBadge && preCombBadge && preDiscBtn && preFeat && preRoute && preQueryUser && preFoSpan && preLoadingSpan && preSvg && prePath);
  assert.equal(preRootBtn.textContent, "10");
  assert.equal(preRootLabel.getAttribute("data-quote-comb"), "q\"\u0301end");
  assert.equal(preFloatInput.value, "0.00000125");
  assert.equal(preFloatOne.value, "1");
  assert.equal(preFloatExp.value, "1e+21");
  assert.equal(preBadge.textContent, "badge:99");
  assert.equal(preCombBadge.textContent, "comb:777");
  assert.equal(preDiscBtn.getAttribute("aria-expanded"), "false");
  assert.equal(preFeat.textContent, "greet:beam");
  assert.equal(preRoute.textContent, "project:7:specs");
  assert.equal(preQueryUser.textContent, "User:Ada");
  assert.equal(preSvg.namespaceURI, "http://www.w3.org/2000/svg");
  assert.equal(prePath.namespaceURI, "http://www.w3.org/2000/svg");
  assert.equal(preFoSpan.namespaceURI, "http://www.w3.org/1999/xhtml");
  assert.equal(get_document_title(), "Badge 99 | BeamE2E");
  assert.equal(get_html_attr("lang"), "en");
  assert.equal(get_body_attr("data-origin"), "beam");

  const { repairs, restore } = instrumentAdoptionRepairs(container);
  const diagnostics = [];

  const [root, settleLazy] = hydrate_fixture(
    container,
    payload.stateJson,
    payload.queryJson,
    (msg) => diagnostics.push(msg),
  );
  restore();

  // Zero diagnostics AND zero semantic DOM repairs / replacements!
  assert.deepEqual(diagnostics, [], "Expected zero hydration/codec diagnostics");
  assert.deepEqual(repairs, [], "Expected zero DOM repairs/replacements during BEAM->JS adoption");

  // Exact DOM node identities preserved in-place
  assert.equal(query_in(container, '[data-role="root-inc"]'), preRootBtn);
  assert.equal(query_in(container, '[data-role="root-label"]'), preRootLabel);
  assert.equal(query_in(container, '[data-role="float-input"]'), preFloatInput);
  assert.equal(query_in(container, '[data-role="float-input-one"]'), preFloatOne);
  assert.equal(query_in(container, '[data-role="float-input-exp"]'), preFloatExp);
  assert.equal(query_in(container, '[data-role="badge"]'), preBadge);
  assert.equal(query_in(container, '[data-role="comb-badge"]'), preCombBadge);
  assert.equal(query_in(container, '[data-role="disclosure-btn"]'), preDiscBtn);
  assert.equal(query_in(container, '[data-role="feature"]'), preFeat);
  assert.equal(query_in(container, '[data-role="route"]'), preRoute);
  assert.equal(query_in(container, '[data-role="query-user"]'), preQueryUser);
  assert.equal(query_in(container, '[data-role="fo-span"]'), preFoSpan);
  assert.equal(query_in(container, '[data-lazy="loading"]'), preLoadingSpan);

  // Restored state survived (NOT overwritten with client initial 0 / 0 / 0)
  assert.equal(preRootBtn.textContent, "10");
  assert.equal(preRootLabel.getAttribute("data-quote-comb"), "q\"\u0301end");
  assert.equal(preFloatInput.value, "0.00000125");
  assert.equal(preFloatOne.value, "1");
  assert.equal(preFloatExp.value, "1e+21");
  assert.equal(preBadge.textContent, "badge:99");
  assert.equal(preCombBadge.textContent, "comb:777");
  assert.equal(preQueryUser.textContent, "User:Ada");

  // Idle deferred lazy child: is_adopted starts false
  assert.equal(is_adopted(root), false);

  // Interactive click on adopted root button: 10 -> 11, exact node survives
  dispatch_click(preRootBtn);
  flush_sync(root);
  assert.equal(query_in(container, '[data-role="root-inc"]'), preRootBtn);
  assert.equal(preRootBtn.textContent, "11");

  // Interactive click on adopted headless bound disclosure button: false -> true, exact node survives
  dispatch_click(preDiscBtn);
  flush_sync(root);
  assert.equal(query_in(container, '[data-role="disclosure-btn"]'), preDiscBtn);
  assert.equal(preDiscBtn.getAttribute("aria-expanded"), "true");

  // Settle deferred lazy component: is_adopted flips false -> true, chart renders
  settleLazy();
  assert.equal(is_adopted(root), true);
  const loadedSpan = query_in(container, '[data-lazy="loaded"]');
  assert.ok(loadedSpan);
  assert.equal(loadedSpan.textContent, "chart-ready");

  dispose(root);
}

// =============================================================================
// 2. Negative Control: Mutated Tag, Text, and Controlled .value MUST Be Caught
// =============================================================================
{
  const brokenHtml = payload.html
    .replace('<span data-role="badge">badge:99</span>', '<b data-role="badge">badge:99</b>')
    .replace('<span data-role="route">project:7:specs</span>', '<span data-role="route">WRONG-ROUTE</span>')
    .replace('value="0.00000125"', 'value="1.25e-6"')
    .replace('value="1"', 'value="1.0"')
    .replace('value="1e+21"', 'value="1.0e21"');
  assert.notEqual(brokenHtml, payload.html, "Negative control mutation must modify HTML");

  const container = install_fresh_document(
    payload.htmlAttrs,
    payload.bodyAttrs,
    payload.headHtml,
    brokenHtml,
  );
  const { repairs, restore } = instrumentAdoptionRepairs(container);
  const diagnostics = [];

  const [root] = hydrate_fixture(
    container,
    payload.stateJson,
    payload.queryJson,
    (msg) => diagnostics.push(msg),
  );
  restore();

  const sawTagReplacement = repairs.some((r) => r.includes("replaceChild") || r.includes("insertBefore"));
  const sawTextRepair = repairs.some((r) => r.includes("WRONG-ROUTE"));
  const sawValueRepair = repairs.some((r) => r.includes("propChange(input, value: 1.25e-6 -> 0.00000125)"));
  const sawOneRepair = repairs.some((r) => r.includes("propChange(input, value: 1.0 -> 1)"));
  const sawExpRepair = repairs.some((r) => r.includes("propChange(input, value: 1.0e21 -> 1e+21)"));
  assert.ok(sawTagReplacement, `Negative control must detect tag replacement, got: ${JSON.stringify(repairs)}`);
  assert.ok(sawTextRepair, `Negative control must detect text repair, got: ${JSON.stringify(repairs)}`);
  assert.ok(sawValueRepair, `Negative control must detect 0.00000125 .value repair, got: ${JSON.stringify(repairs)}`);
  assert.ok(sawOneRepair, `Negative control must detect 1.0 -> 1 .value repair, got: ${JSON.stringify(repairs)}`);
  assert.ok(sawExpRepair, `Negative control must detect 1.0e21 -> 1e+21 .value repair, got: ${JSON.stringify(repairs)}`);

  dispose(root);
}

console.log("BEAM -> JS E2E hydration passed: zero repairs, node identities preserved, interactive state + headless + query v2 + lazy settlement + negative control verified.");
