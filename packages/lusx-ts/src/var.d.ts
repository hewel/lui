import type { ColorVar, LenVar } from "./types.d.ts";

export type { ColorVar, LenVar } from "./types.d.ts";

/** Create a typed color CSS custom property token (auto-prefixed with `--`). */
export declare function colorVar(name: string): ColorVar;

/** Create a typed length CSS custom property token (auto-prefixed with `--`). */
export declare function lenVar(name: string): LenVar;

/** Return the normalized CSS custom property name (including leading `--`). */
export declare function colorVarName(token: ColorVar): string;

/** Return the normalized CSS custom property name (including leading `--`). */
export declare function lenVarName(token: LenVar): string;
