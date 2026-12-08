// Dual 32-bit FNV-1a hashing over UTF-16 code units (exact parity with the V1/V4 spec).

const FNV_PRIME = 0x01000193;
const FNV_SEED_1 = 0x811c9dc5;
const FNV_SEED_CLASS_2 = 0x9e3779b9;
const FNV_SEED_VAR_2 = 0x050c5d1f;

const MAX_CACHE_SIZE = 50_000;
const classCache = new Map<string, string>();
const varCache = new Map<string, string>();

export function fnv1a32(input: string, seed: number): number {
  let h = seed >>> 0;
  for (let i = 0; i < input.length; i++) {
    h = Math.imul(h ^ input.charCodeAt(i), FNV_PRIME) >>> 0;
  }
  return h;
}

export function hashClass(canonicalKey: string): string {
  const cached = classCache.get(canonicalKey);
  if (cached !== undefined) return cached;
  const h1 = fnv1a32(canonicalKey, FNV_SEED_1).toString(36).padStart(4, "0").slice(-4);
  const h2 = fnv1a32(canonicalKey, FNV_SEED_CLASS_2).toString(36).padStart(3, "0").slice(-3);
  const cls = `x${h1}${h2}`;
  if (classCache.size >= MAX_CACHE_SIZE) classCache.clear();
  classCache.set(canonicalKey, cls);
  return cls;
}

export function hashVar(condKey: string, slotId: string): string {
  const raw = `${condKey}|${slotId}`;
  const cached = varCache.get(raw);
  if (cached !== undefined) return cached;
  const h1 = fnv1a32(raw, FNV_SEED_1).toString(36).slice(-4);
  const h2 = fnv1a32(raw, FNV_SEED_VAR_2).toString(36).slice(-2);
  const name = `--x-${h1}${h2}`;
  if (varCache.size >= MAX_CACHE_SIZE) varCache.clear();
  varCache.set(raw, name);
  return name;
}
