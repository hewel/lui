import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { Error as GleamError, Ok, toList } from "./gleam.mjs";

export function read_file(path) {
  try {
    return new Ok(readFileSync(path, "utf8"));
  } catch (err) {
    return new GleamError(String(err?.message ?? err));
  }
}

export function write_file(path, content) {
  try {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content, "utf8");
    return new Ok(undefined);
  } catch (err) {
    return new GleamError(String(err?.message ?? err));
  }
}

export function file_exists(path) {
  return existsSync(path);
}

export function cli_args() {
  return toList(process.argv.slice(2));
}

export function exit_code(code) {
  process.exitCode = code;
}

export function format_gleam(source) {
  try {
    const out = execFileSync("gleam", ["format", "--stdin"], {
      input: source,
      encoding: "utf8",
    });
    return new Ok(out);
  } catch (err) {
    return new GleamError(String(err?.stderr ?? err?.message ?? err));
  }
}

export function print_err(msg) {
  console.error(msg);
}

export function sha256_hex(content) {
  return createHash("sha256").update(content, "utf8").digest("hex");
}
