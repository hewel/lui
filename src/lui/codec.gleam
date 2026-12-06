import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/json as json_value
import gleam/list as gleam_list
import gleam/option.{type Option, None, Some}
import gleam/result
import lui/internal/ffi

/// A bidirectional codec for JSON wire values.
pub opaque type Codec(a) {
  Codec(
    encode: fn(a) -> Result(json_value.Json, String),
    decode: fn(Dynamic) -> Result(a, String),
  )
}

pub type CodecPhase {
  Encode
  Decode
}

pub type CodecDiagnostic {
  CodecDiagnostic(target: String, phase: CodecPhase, message: String)
}

pub fn int() -> Codec(Int) {
  Codec(
    encode: fn(value) {
      case ffi.is_safe_int(value) {
        True -> Ok(json_value.int(value))
        False -> Error("expected safe integer")
      }
    },
    decode: fn(raw) {
      result.replace_error(
        ffi.decode_json_int(ffi.unsafe_coerce(raw)),
        "expected safe integer",
      )
    },
  )
}

pub fn string() -> Codec(String) {
  Codec(encode: fn(value) { Ok(json_value.string(value)) }, decode: fn(raw) {
    result.replace_error(
      ffi.decode_json_string(ffi.unsafe_coerce(raw)),
      "wire shape mismatch",
    )
  })
}

pub fn float() -> Codec(Float) {
  Codec(
    encode: fn(value) {
      case ffi.is_finite_float(value) {
        True -> Ok(json_value.float(value))
        False -> Error("expected finite number")
      }
    },
    decode: fn(raw) {
      result.replace_error(
        ffi.decode_json_float(ffi.unsafe_coerce(raw)),
        "expected finite number",
      )
    },
  )
}

pub fn bool() -> Codec(Bool) {
  Codec(encode: fn(value) { Ok(json_value.bool(value)) }, decode: fn(raw) {
    result.replace_error(
      ffi.decode_json_bool(ffi.unsafe_coerce(raw)),
      "wire shape mismatch",
    )
  })
}

pub fn list(item: Codec(a)) -> Codec(List(a)) {
  Codec(
    encode: fn(items) {
      result.map(
        gleam_list.try_map(items, item.encode),
        json_value.preprocessed_array,
      )
    },
    decode: fn(raw) {
      use items <- result.try(decode_array(raw))
      gleam_list.try_map(items, item.decode)
    },
  )
}

/// Encodes `None` as `[]` and `Some(value)` as `[value]`, even when the inner
/// codec can produce `null` or an empty array.
pub fn option(inner: Codec(a)) -> Codec(Option(a)) {
  Codec(
    encode: fn(value) {
      case value {
        None -> Ok(json_value.preprocessed_array([]))
        Some(value) ->
          result.map(inner.encode(value), fn(encoded) {
            json_value.preprocessed_array([encoded])
          })
      }
    },
    decode: fn(raw) {
      use items <- result.try(decode_array(raw))
      case items {
        [] -> Ok(None)
        [value] -> result.map(inner.decode(value), Some)
        [_, _, ..] -> Error("wire shape mismatch")
      }
    },
  )
}

fn decode_array(raw: Dynamic) -> Result(List(Dynamic), String) {
  // The standard decoder also accepts native Gleam lists, which are not wire values.
  case
    ffi.try_call(fn() {
      case ffi.is_json_wire(raw) {
        False -> Error("wire shape mismatch")
        True ->
          result.replace_error(
            decode.run(raw, decode.list(of: decode.dynamic)),
            "wire shape mismatch",
          )
      }
    })
  {
    Ok(decoded) -> decoded
    Error(_) -> Error("wire shape mismatch")
  }
}

pub fn json(
  encode encode: fn(a) -> json_value.Json,
  decode decoder: decode.Decoder(a),
) -> Codec(a) {
  Codec(
    encode: fn(value) {
      use encoded <- result.try(result.replace_error(
        ffi.try_call(fn() { encode(value) }),
        "encoder failed",
      ))
      case ffi.try_call1(ffi.is_json_wire, ffi.unsafe_coerce(encoded)) {
        Ok(True) -> Ok(encoded)
        Ok(False) | Error(_) -> Error("wire shape mismatch")
      }
    },
    decode: fn(raw) {
      case ffi.try_call1(ffi.is_json_wire, raw) {
        Ok(False) | Error(_) -> Error("wire shape mismatch")
        Ok(True) ->
          case ffi.try_call(fn() { decode.run(raw, decoder) }) {
            Ok(Ok(value)) -> Ok(value)
            Ok(Error(_)) | Error(_) -> Error("decoder failed")
          }
      }
    },
  )
}

pub fn to_json(codec: Codec(a), value: a) -> Result(json_value.Json, String) {
  codec.encode(value)
}

pub fn from_dynamic(codec: Codec(a), value: Dynamic) -> Result(a, String) {
  codec.decode(value)
}

pub fn to_json_string(codec: Codec(a), value: a) -> Result(String, String) {
  use encoded <- result.try(to_json(codec, value))
  result.replace_error(
    ffi.try_call(fn() { json_value.to_string(encoded) }),
    "encoder failed",
  )
}

pub fn from_json_string(codec: Codec(a), raw: String) -> Result(a, String) {
  use parsed <- result.try(result.replace_error(
    ffi.json_parse(raw),
    "invalid JSON",
  ))
  from_dynamic(codec, ffi.unsafe_coerce(parsed))
}
