import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
@target(erlang)
import gleam/float
@target(erlang)
import gleam/int
import gleam/json as json_value
import gleam/list as gleam_list
import gleam/option.{type Option, None, Some}
import gleam/result
import lui/internal/ffi

@target(javascript)
/// A bidirectional codec for JSON wire values.
pub opaque type Codec(a) {
  Codec(
    encode: fn(a) -> Result(json_value.Json, String),
    decode: fn(Dynamic) -> Result(a, String),
  )
}

@target(erlang)
/// A bidirectional codec for JSON wire values.
pub opaque type Codec(a) {
  Codec(
    encode: fn(a) -> Result(json_value.Json, String),
    decode: fn(Dynamic) -> Result(a, String),
    check_wire: Bool,
  )
}

pub type CodecPhase {
  Encode
  Decode
}

pub type CodecDiagnostic {
  CodecDiagnostic(target: String, phase: CodecPhase, message: String)
}

@target(javascript)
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

@target(javascript)
pub fn string() -> Codec(String) {
  Codec(encode: fn(value) { Ok(json_value.string(value)) }, decode: fn(raw) {
    result.replace_error(
      ffi.decode_json_string(ffi.unsafe_coerce(raw)),
      "wire shape mismatch",
    )
  })
}

@target(javascript)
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

@target(javascript)
pub fn bool() -> Codec(Bool) {
  Codec(encode: fn(value) { Ok(json_value.bool(value)) }, decode: fn(raw) {
    result.replace_error(
      ffi.decode_json_bool(ffi.unsafe_coerce(raw)),
      "wire shape mismatch",
    )
  })
}

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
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

@target(javascript)
pub fn from_json_string(codec: Codec(a), raw: String) -> Result(a, String) {
  use parsed <- result.try(result.replace_error(
    ffi.json_parse(raw),
    "invalid JSON",
  ))
  from_dynamic(codec, ffi.unsafe_coerce(parsed))
}

@target(erlang)
pub fn int() -> Codec(Int) {
  Codec(
    encode: fn(value) {
      case ffi.is_safe_int(value) {
        True -> Ok(json_value.int(value))
        False -> Error("expected safe integer")
      }
    },
    decode: fn(raw) {
      case decode.run(raw, decode.int) {
        Ok(value) ->
          case ffi.is_safe_int(value) {
            True -> Ok(value)
            False -> Error("expected safe integer")
          }
        Error(_) ->
          case decode.run(raw, decode.float) {
            Ok(value) -> {
              let truncated = float.truncate(value)
              case ffi.is_safe_int(truncated) {
                False -> Error("expected safe integer")
                True -> {
                  // Numeric comparison also equates both signs of zero on OTP 27+.
                  let round_trip = int.to_float(truncated)
                  case round_trip >=. value && round_trip <=. value {
                    True -> Ok(truncated)
                    False -> Error("expected safe integer")
                  }
                }
              }
            }
            Error(_) -> Error("expected safe integer")
          }
      }
    },
    check_wire: False,
  )
}

@target(erlang)
pub fn string() -> Codec(String) {
  Codec(
    encode: fn(value) { Ok(json_value.string(value)) },
    decode: fn(raw) {
      result.replace_error(
        decode.run(raw, decode.string),
        "wire shape mismatch",
      )
    },
    check_wire: False,
  )
}

@target(erlang)
pub fn float() -> Codec(Float) {
  Codec(
    encode: fn(value) {
      case value >=. 0.0 && value <=. 0.0 {
        True -> Ok(json_value.int(0))
        False -> Ok(json_value.float(value))
      }
    },
    decode: fn(raw) {
      case decode.run(raw, decode.float) {
        Ok(value) -> Ok(value)
        Error(_) -> {
          use value <- result.try(result.replace_error(
            decode.run(raw, decode.int),
            "expected finite number",
          ))
          result.replace_error(
            ffi.try_call1(int.to_float, value),
            "expected finite number",
          )
        }
      }
    },
    check_wire: False,
  )
}

@target(erlang)
pub fn bool() -> Codec(Bool) {
  Codec(
    encode: fn(value) { Ok(json_value.bool(value)) },
    decode: fn(raw) {
      result.replace_error(decode.run(raw, decode.bool), "wire shape mismatch")
    },
    check_wire: False,
  )
}

@target(erlang)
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
    check_wire: True,
  )
}

@target(erlang)
/// Encodes `None` as `[]` and `Some(value)` as `[value]`.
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
    check_wire: True,
  )
}

@target(erlang)
fn decode_array(raw: Dynamic) -> Result(List(Dynamic), String) {
  result.replace_error(
    decode.run(raw, decode.list(of: decode.dynamic)),
    "wire shape mismatch",
  )
}

@target(erlang)
pub fn json(
  encode encode: fn(a) -> json_value.Json,
  decode decoder: decode.Decoder(a),
) -> Codec(a) {
  Codec(
    encode: fn(value) {
      use encoded <- result.try(result.replace_error(
        ffi.try_call1(encode, value),
        "encoder failed",
      ))
      use rendered <- result.try(result.replace_error(
        ffi.try_call1(json_value.to_string, encoded),
        "wire shape mismatch",
      ))
      result.map(ffi.canonicalize_portable_json(rendered), ffi.unsafe_coerce)
    },
    decode: fn(raw) {
      case ffi.try_call(fn() { decode.run(raw, decoder) }) {
        Ok(Ok(value)) -> Ok(value)
        Ok(Error(_)) | Error(_) -> Error("decoder failed")
      }
    },
    check_wire: True,
  )
}

@target(erlang)
pub fn from_dynamic(codec: Codec(a), value: Dynamic) -> Result(a, String) {
  // Validate the entire decoded tree once, not once per nested codec.
  case codec.check_wire && !ffi.is_decoded_json_term(value) {
    True -> Error("wire shape mismatch")
    False -> codec.decode(value)
  }
}

@target(erlang)
pub fn from_json_string(codec: Codec(a), raw: String) -> Result(a, String) {
  use parsed <- result.try(result.replace_error(
    ffi.parse_wire(raw),
    "invalid JSON",
  ))
  from_dynamic(codec, parsed)
}
