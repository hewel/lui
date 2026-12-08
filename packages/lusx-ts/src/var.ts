// Typed CSS custom property tokens for `lusx-ts` (zero Gleam dependencies).

export interface ColorVarValue {
  readonly name: string;
}

export interface LenVarValue {
  readonly name: string;
}

function normalizeVarName(name: string): string {
  return name.startsWith("--") ? name : `--${name}`;
}

export function colorVar(name: string): ColorVarValue {
  return Object.freeze({ name: normalizeVarName(name) });
}

export function lenVar(name: string): LenVarValue {
  return Object.freeze({ name: normalizeVarName(name) });
}

export function colorVarName(token: ColorVarValue): string {
  return normalizeVarName(token.name);
}

export function lenVarName(token: LenVarValue): string {
  return normalizeVarName(token.name);
}
