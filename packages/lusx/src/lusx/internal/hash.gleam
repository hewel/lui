/// Dual 32-bit FNV-1a hashing over UTF-16 code units, matching V1 JS
/// `charCodeAt` + `Math.imul` + base36 output byte-for-byte.
import gleam/int
import gleam/list
import gleam/result
import gleam/string

const fnv_seed_1 = 0x811c9dc5

const fnv_seed_class_2 = 0x9e3779b9

const fnv_seed_var_2 = 0x050c5d1f

fn fnv1a_step(h: Int, unit: Int) -> Int {
  let x = int.bitwise_exclusive_or(h, unit)
  let lo = int.bitwise_and(x, 0xFFFF)
  let hi = int.bitwise_and(int.bitwise_shift_right(x, 16), 0xFFFF)
  let upper = int.bitwise_and(lo * 0x0100 + hi * 0x0193, 0xFFFF)
  let prod = lo * 0x0193 + int.bitwise_shift_left(upper, 16)
  let s32 = int.bitwise_and(prod, 0xFFFFFFFF)
  case s32 < 0 {
    True -> s32 + 4_294_967_296
    False -> s32
  }
}

pub fn fnv1a32(str: String, seed: Int) -> Int {
  let init = case int.bitwise_and(seed, 0xFFFFFFFF) {
    s if s < 0 -> s + 4_294_967_296
    s -> s
  }
  string.to_utf_codepoints(str)
  |> list.fold(init, fn(h, ucp) {
    let cp = string.utf_codepoint_to_int(ucp)
    case cp <= 0xFFFF {
      True -> fnv1a_step(h, cp)
      False -> {
        let u = cp - 0x10000
        let hi = 0xD800 + int.bitwise_shift_right(u, 10)
        let lo = 0xDC00 + int.bitwise_and(u, 0x3FF)
        h
        |> fnv1a_step(hi)
        |> fnv1a_step(lo)
      }
    }
  })
}

fn to_base36_lower(n: Int) -> String {
  int.to_base_string(n, 36)
  |> result.unwrap("0")
  |> string.lowercase
}

fn pad_left_zero(s: String, width: Int) -> String {
  let len = string.length(s)
  case len >= width {
    True -> s
    False -> string.repeat("0", width - len) <> s
  }
}

fn take_last(s: String, width: Int) -> String {
  let len = string.length(s)
  case len <= width {
    True -> s
    False -> string.drop_start(s, len - width)
  }
}

pub fn hash_class(canonical_key: String) -> String {
  let h1 = fnv1a32(canonical_key, fnv_seed_1)
  let h2 = fnv1a32(canonical_key, fnv_seed_class_2)
  let s1 =
    h1
    |> to_base36_lower
    |> pad_left_zero(4)
    |> take_last(4)
  let s2 =
    h2
    |> to_base36_lower
    |> pad_left_zero(3)
    |> take_last(3)
  "x" <> s1 <> s2
}

pub fn hash_var(cond_key: String, slot_id: String) -> String {
  let key = cond_key <> "|" <> slot_id
  let h1 = fnv1a32(key, fnv_seed_1)
  let h2 = fnv1a32(key, fnv_seed_var_2)
  let s1 =
    h1
    |> to_base36_lower
    |> take_last(4)
  let s2 =
    h2
    |> to_base36_lower
    |> take_last(2)
  "--x-" <> s1 <> s2
}
