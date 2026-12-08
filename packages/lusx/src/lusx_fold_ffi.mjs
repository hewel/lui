// ../lusx-ts/src/generated/meta.ts
const SLOT_INDEX = /* @__PURE__ */ new Map([
	["display", 1],
	["box_sizing", 2],
	["flex_dir", 3],
	["flex_wrap", 4],
	["flex", 5],
	["flex_grow", 6],
	["flex_shrink", 7],
	["items", 8],
	["self", 9],
	["justify", 10],
	["grid_cols", 11],
	["grid_rows", 12],
	["col_span", 13],
	["row_span", 14],
	["row_gap", 15],
	["col_gap", 16],
	["pos", 17],
	["top", 18],
	["right", 19],
	["bottom", 20],
	["left", 21],
	["z", 22],
	["pt", 23],
	["pr", 24],
	["pb", 25],
	["pl", 26],
	["mt", 27],
	["mr", 28],
	["mb", 29],
	["ml", 30],
	["w", 31],
	["h", 32],
	["min_w", 33],
	["min_h", 34],
	["max_w", 35],
	["max_h", 36],
	["color", 37],
	["font_size", 38],
	["line_height", 39],
	["font_weight", 40],
	["text_align", 41],
	["text_decor", 42],
	["tracking", 43],
	["text_overflow", 44],
	["white_space", 45],
	["bg", 46],
	["btw", 47],
	["brw", 48],
	["bbw", 49],
	["blw", 50],
	["border_style", 51],
	["border_color", 52],
	["rtl", 53],
	["rtr", 54],
	["rbr", 55],
	["rbl", 56],
	["shadow", 57],
	["opacity", 58],
	["overflow", 59],
	["overflow_x", 60],
	["overflow_y", 61],
	["cursor", 62],
	["user_select", 63],
	["pointer_events", 64],
	["trans_prop", 65],
	["trans_ease", 66],
	["trans_dur", 67],
	["content", 68]
]);
const SHORTHAND_SLOTS = /* @__PURE__ */ new Set(["flex", "overflow"]);
const PSEUDO_CLASS_META = /* @__PURE__ */ new Map([
	["link", [":link", 1]],
	["visited", [":visited", 2]],
	["hover", [":hover", 4]],
	["focus", [":focus", 5]],
	["focus_visible", [":focus-visible", 6]],
	["focus_within", [":focus-within", 3]],
	["active", [":active", 7]],
	["disabled", [":disabled", 8]],
	["checked", [":checked", 9]]
]);
const PSEUDO_ELEM_META = /* @__PURE__ */ new Map([
	["before", ["::before", 1]],
	["after", ["::after", 2]],
	["placeholder", ["::placeholder", 3]]
]);
const BREAKPOINT_META = /* @__PURE__ */ new Map([
	["sm", [
		"sm",
		510,
		"(min-width: 40rem)"
	]],
	["md", [
		"md",
		520,
		"(min-width: 48rem)"
	]],
	["lg", [
		"lg",
		530,
		"(min-width: 64rem)"
	]],
	["xl", [
		"xl",
		540,
		"(min-width: 80rem)"
	]],
	["xl2", [
		"xl2",
		550,
		"(min-width: 96rem)"
	]]
]);
function slotOrderIndex(slotId) {
	if (slotId.startsWith("var:")) return 9999;
	return SLOT_INDEX.get(slotId) ?? 9999;
}
function isShorthandSlot(slotId) {
	return SHORTHAND_SLOTS.has(slotId);
}
// ../lusx-ts/src/compiler/hash.ts
const FNV_PRIME = 16777619;
const FNV_SEED_1 = 0x811c9dc5;
const FNV_SEED_CLASS_2 = 0x9e3779b9;
const MAX_CACHE_SIZE = 5e4;
const classCache = /* @__PURE__ */ new Map();
function fnv1a32(input, seed) {
	let h = seed >>> 0;
	for (let i = 0; i < input.length; i++) h = Math.imul(h ^ input.charCodeAt(i), FNV_PRIME) >>> 0;
	return h;
}
function hashClass(canonicalKey) {
	const cached = classCache.get(canonicalKey);
	if (cached !== void 0) return cached;
	const cls = `x${fnv1a32(canonicalKey, FNV_SEED_1).toString(36).padStart(4, "0").slice(-4)}${fnv1a32(canonicalKey, FNV_SEED_CLASS_2).toString(36).padStart(3, "0").slice(-3)}`;
	if (classCache.size >= MAX_CACHE_SIZE) classCache.clear();
	classCache.set(canonicalKey, cls);
	return cls;
}
// ../lusx-ts/src/compiler/fold.ts
const MAX_RULE_CACHE_SIZE = 5e4;
const ruleMetaCache = /* @__PURE__ */ new Map();
function cmpCodeUnit(a, b) {
	return a < b ? -1 : a > b ? 1 : 0;
}
function escapeCondSegment(s) {
	let backslashes = 0;
	let out = "";
	let chunkStart = 0;
	let dirty = false;
	for (let i = 0; i < s.length; i++) {
		const ch = s.charCodeAt(i);
		if (ch === 92) {
			if (!dirty) {
				out = s.slice(0, i);
				dirty = true;
			} else if (backslashes === 0 && chunkStart < i) out += s.slice(chunkStart, i);
			backslashes++;
			chunkStart = i + 1;
		} else if (ch === 62 || ch === 124) {
			if (!dirty) {
				out = s.slice(0, i);
				dirty = true;
			} else if (chunkStart < i) out += s.slice(chunkStart, i);
			if (backslashes > 0) {
				out += "\\".repeat(backslashes * 2);
				backslashes = 0;
			}
			out += ch === 62 ? "\\>" : "\\|";
			chunkStart = i + 1;
		} else if (backslashes > 0) {
			out += "\\".repeat(backslashes);
			backslashes = 0;
			chunkStart = i;
		}
	}
	if (!dirty) return s;
	if (chunkStart < s.length) out += s.slice(chunkStart);
	if (backslashes > 0) out += "\\".repeat(backslashes * 2);
	return out;
}
function conditionSegment(c) {
	switch (c.kind) {
		case "media": return `media:${escapeCondSegment(c.query)}`;
		case "container": return `container:${escapeCondSegment(c.name)}:${escapeCondSegment(c.query)}`;
		case "data": return `data:${escapeCondSegment(c.name)}=${escapeCondSegment(c.value)}`;
		case "aria": return `aria:${escapeCondSegment(c.name)}=${escapeCondSegment(c.value)}`;
		default: return c.kind;
	}
}
function conditionKey(conds) {
	if (conds.length === 0) return "";
	if (conds.length === 1) return conditionSegment(conds[0]);
	let out = conditionSegment(conds[0]);
	for (let i = 1; i < conds.length; i++) out += `>${conditionSegment(conds[i])}`;
	return out;
}
function makeSlotKey(conds, slotId) {
	const ck = conditionKey(conds);
	return ck === "" ? slotId : `${ck}|${slotId}`;
}
function escapeAttrValue(value) {
	return value.replaceAll("\\", "\\\\").replaceAll("\"", "\\\"");
}
function darkModeCacheKey(darkMode) {
	switch (darkMode.kind) {
		case "media": return "m";
		case "class": return "c";
		case "selector": return `s:${darkMode.selector}`;
	}
}
function computeRuleMeta(conds, slotId, prop, value, darkMode) {
	const ck = conditionKey(conds);
	const cacheKey = `${darkModeCacheKey(darkMode)}\0${ck}\0${slotId}\0${prop}\0${value}`;
	const cached = ruleMetaCache.get(cacheKey);
	if (cached !== void 0) return cached;
	const canonicalKey = `${ck}|${prop}|${value}`;
	const cls = hashClass(canonicalKey);
	const slotKey = ck === "" ? slotId : `${ck}|${slotId}`;
	const slotOrder = slotOrderIndex(slotId);
	let outerTier = prop.startsWith("--") ? 0 : isShorthandSlot(slotId) ? 100 : 200;
	let subTier = 0;
	let css;
	if (conds.length === 0) css = `.${cls}{${prop}:${value}}`;
	else {
		const atRules = [];
		const ancestorPrefixes = [];
		const attrSelectors = [];
		const pseudoClasses = [];
		const pseudoElements = [];
		for (const cond of conds) {
			const pc = PSEUDO_CLASS_META.get(cond.kind);
			if (pc !== void 0) {
				const [sel, subId] = pc;
				const t = 300 + subId;
				if (outerTier < 300) outerTier = t;
				else if (outerTier < 500) {
					if (t > outerTier) outerTier = t;
				} else if (t > subTier) subTier = t;
				pseudoClasses.push([sel, subId]);
				continue;
			}
			if (cond.kind === "data" || cond.kind === "aria") {
				const attrName = `${cond.kind}-${cond.name}`;
				const sel = cond.value === "" ? `[${attrName}]` : `[${attrName}="${escapeAttrValue(cond.value)}"]`;
				if (outerTier < 350) outerTier = 350;
				else if (outerTier >= 500 && 350 > subTier) subTier = 350;
				attrSelectors.push(sel);
				continue;
			}
			const pe = PSEUDO_ELEM_META.get(cond.kind);
			if (pe !== void 0) {
				const [sel, subId] = pe;
				const t = 400 + subId;
				if (outerTier < 400) outerTier = t;
				else if (outerTier >= 500 && t > subTier) subTier = t;
				pseudoElements.push(sel);
				continue;
			}
			if (cond.kind === "dark") {
				if (darkMode.kind === "media") {
					if (outerTier < 505) {
						if (outerTier >= 300 && outerTier > subTier) subTier = outerTier;
						outerTier = 505;
					}
					atRules.push({
						header: "@media (prefers-color-scheme: dark)",
						tier: 505
					});
				} else {
					const prefix = darkMode.kind === "class" ? ".dark " : `${darkMode.selector} `;
					if (outerTier < 370) outerTier = 370;
					else if (outerTier >= 500 && 370 > subTier) subTier = 370;
					ancestorPrefixes.push(prefix);
				}
				continue;
			}
			if (cond.kind === "media") {
				if (outerTier < 600) {
					if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
					outerTier = 600;
				}
				atRules.push({
					header: `@media ${cond.query}`,
					tier: 600
				});
				continue;
			}
			if (cond.kind === "container") {
				const header = cond.name === "" ? `@container ${cond.query}` : `@container ${cond.name} ${cond.query}`;
				if (outerTier < 620) {
					if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
					outerTier = 620;
				}
				atRules.push({
					header,
					tier: 620
				});
				continue;
			}
			const bp = BREAKPOINT_META.get(cond.kind);
			if (bp !== void 0) {
				const [, tier, query] = bp;
				if (outerTier < tier) {
					if (outerTier >= 300 && outerTier < 500 && outerTier > subTier) subTier = outerTier;
					outerTier = tier;
				}
				atRules.push({
					header: `@media ${query}`,
					tier
				});
			}
		}
		if (pseudoClasses.length > 1) pseudoClasses.sort((a, b) => a[1] - b[1]);
		if (attrSelectors.length > 1) attrSelectors.sort(cmpCodeUnit);
		if (atRules.length > 1) atRules.sort((a, b) => a.tier - b.tier || cmpCodeUnit(a.header, b.header));
		const sortedPseudoClasses = pseudoClasses.map((p) => p[0]).join("");
		const sortedAttrs = attrSelectors.join("");
		const pseudoElems = pseudoElements.join("");
		css = `${`${ancestorPrefixes.join("")}.${cls}${sortedAttrs}${sortedPseudoClasses}${pseudoElems}`}{${prop}:${value}}`;
		for (let i = atRules.length - 1; i >= 0; i--) css = `${atRules[i].header}{${css}}`;
	}
	const meta = {
		canonicalKey,
		cls,
		slotKey,
		outerTier,
		subTier,
		slotOrder,
		css
	};
	if (ruleMetaCache.size >= MAX_RULE_CACHE_SIZE) ruleMetaCache.clear();
	ruleMetaCache.set(cacheKey, meta);
	return meta;
}
function walkDecl(slotMap, rules, decl, conds, darkMode) {
	switch (decl.$) {
		case "atom": {
			const meta = computeRuleMeta(conds, decl.slot, decl.prop, decl.value, darkMode);
			slotMap.set(meta.slotKey, {
				kind: "static",
				cls: meta.cls
			});
			rules.set(meta.canonicalKey, meta);
			break;
		}
		case "many":
			for (const item of decl.items) walkDecl(slotMap, rules, item, conds, darkMode);
			break;
		case "unset":
			for (const slot of decl.slots) slotMap.set(makeSlotKey(conds, slot), { kind: "tombstone" });
			break;
		case "cond": {
			const nextConds = conds.length === 0 ? [decl.cond] : [...conds, decl.cond];
			for (const child of decl.decls) walkDecl(slotMap, rules, child, nextConds, darkMode);
			break;
		}
		case "var": {
			const meta = computeRuleMeta(conds, `var:${decl.name}`, decl.name, decl.value, darkMode);
			slotMap.set(meta.slotKey, {
				kind: "static",
				cls: meta.cls
			});
			rules.set(meta.canonicalKey, meta);
			break;
		}
	}
}
function foldDeclsToSlotsObject(decls, darkMode = { kind: "media" }) {
	const slotMap = /* @__PURE__ */ new Map();
	const rules = /* @__PURE__ */ new Map();
	for (const decl of decls) walkDecl(slotMap, rules, decl, [], darkMode);
	const out = Object.create(null);
	for (const [key, slot] of slotMap) out[key] = slot.kind === "static" ? slot.cls : null;
	return out;
}
// ../lusx-ts/src/gleam-uncompiled.ts
function gleamListToArray(list) {
	const out = [];
	let cur = list;
	while (cur && cur.head !== void 0) {
		out.push(cur.head);
		cur = cur.tail;
	}
	return out;
}
function toCondition(kind, a, b) {
	switch (kind) {
		case "media": return {
			kind: "media",
			query: a
		};
		case "container": return {
			kind: "container",
			name: a,
			query: b
		};
		case "data": return {
			kind: "data",
			name: a,
			value: b
		};
		case "aria": return {
			kind: "aria",
			name: a,
			value: b
		};
		default: return { kind };
	}
}
function toDecl(raw) {
	if ("slot" in raw) return {
		$: "atom",
		slot: raw.slot,
		prop: raw.prop,
		value: raw.value
	};
	if ("items" in raw) return {
		$: "many",
		items: gleamListToArray(raw.items).map(toDecl)
	};
	if ("slots" in raw) return {
		$: "unset",
		slots: gleamListToArray(raw.slots)
	};
	if ("kind" in raw) return {
		$: "cond",
		cond: toCondition(raw.kind, raw.a, raw.b),
		decls: gleamListToArray(raw.decls).map(toDecl)
	};
	return {
		$: "var",
		name: raw.name,
		value: raw.value
	};
}
function compile_style(decls) {
	return { s: foldDeclsToSlotsObject(gleamListToArray(decls).map(toDecl)) };
}
export { compile_style };
