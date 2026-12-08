// Typed CSS custom property tokens for `lusx` (zero Gleam dependencies).

function normalizeVarName(name) {
  return name.startsWith("--") ? name : `--${name}`;
}

export function colorVar(name) {
  return Object.freeze({ name: normalizeVarName(name) });
}

export function lenVar(name) {
  return Object.freeze({ name: normalizeVarName(name) });
}

export function colorVarName(token) {
  return normalizeVarName(token.name);
}

export function lenVarName(token) {
  return normalizeVarName(token.name);
}
