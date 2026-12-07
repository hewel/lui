import gleam/float
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/internal/ffi

/// Four-state form field validation lifecycle ported from `@effect/ui`'s `Validation.ts`.
pub type FieldState(a, e) {
  /// Field has not yet been validated or its result is hidden by the active `ValidationMode`.
  NotValidated
  /// Async validation is in flight, optionally preserving the previous settled outcome.
  Validating(previous: Option(Result(a, e)))
  /// Field passed all validation rules and produced a typed value `a`.
  Valid(value: a)
  /// Field failed validation with one or more typed errors `e`.
  Invalid(errors: List(e))
}

/// Pure validator function turning raw input `a` into `Ok(b)` or `Error(List(e))`.
pub type Validator(a, b, e) =
  fn(a) -> Result(b, List(e))

/// Controls when field validation states become visible to the user.
pub type ValidationMode {
  OnChange
  OnBlur
  OnSubmit
}

/// Controls whether multi-rule validation stops at the first failure or collects all errors.
pub type ErrorMode {
  FirstError
  AllErrors
}

/// Pure interaction metadata for mode-masked display and server-side rejection handling.
pub type FieldMeta(e) {
  FieldMeta(edited: Bool, touched: Bool, submitted: Bool, rejected: List(e))
}

/// Single requirement entry produced by `checklist` for live password/rule indicators.
pub type CheckItem(e) {
  CheckItem(message: e, met: Bool)
}

// --- FieldState Execution & Inspection ---

/// Run a pure `Validator` against `value`, returning `Valid(b)` or `Invalid(errors)`.
pub fn validate_field(
  value: a,
  validator: Validator(a, b, e),
) -> FieldState(b, e) {
  case validator(value) {
    Ok(valid) -> Valid(valid)
    Error(errs) -> Invalid(errs)
  }
}

/// Convert a `Result(a, List(e))` into a `FieldState(a, e)`.
pub fn from_result(result: Result(a, List(e))) -> FieldState(a, e) {
  case result {
    Ok(v) -> Valid(v)
    Error(errs) -> Invalid(errs)
  }
}

/// Transition an existing `FieldState` into `Validating`, preserving the last settled value or first error.
pub fn begin_validating(state: FieldState(a, e)) -> FieldState(a, e) {
  case state {
    Valid(v) -> Validating(Some(Ok(v)))
    Invalid([first, ..]) -> Validating(Some(Error(first)))
    Invalid([]) -> Validating(None)
    Validating(prev) -> Validating(prev)
    NotValidated -> Validating(None)
  }
}

/// Resolve a field after an async check finishes.
pub fn resolve_validating(value: a, async_errors: List(e)) -> FieldState(a, e) {
  case async_errors {
    [] -> Valid(value)
    errs -> Invalid(errs)
  }
}

/// Return `True` if the field state is `Valid`.
pub fn is_valid(state: FieldState(a, e)) -> Bool {
  case state {
    Valid(_) -> True
    _ -> False
  }
}

/// Return `True` if the field state is `Invalid`.
pub fn is_invalid(state: FieldState(a, e)) -> Bool {
  case state {
    Invalid(_) -> True
    _ -> False
  }
}

/// Return `True` if the field state is `Validating`.
pub fn is_validating(state: FieldState(a, e)) -> Bool {
  case state {
    Validating(_) -> True
    _ -> False
  }
}

/// Return `True` if the field state is `NotValidated`.
pub fn is_not_validated(state: FieldState(a, e)) -> Bool {
  case state {
    NotValidated -> True
    _ -> False
  }
}

/// Return the list of validation errors (`[]` unless `Invalid`).
pub fn errors(state: FieldState(a, e)) -> List(e) {
  case state {
    Invalid(errs) -> errs
    _ -> []
  }
}

/// Return the validated value if the field is `Valid`.
pub fn value(state: FieldState(a, e)) -> Option(a) {
  case state {
    Valid(v) -> Some(v)
    _ -> None
  }
}

/// Return the previous settled result if the field is `Validating`.
pub fn previous_result(state: FieldState(a, e)) -> Option(Result(a, e)) {
  case state {
    Validating(prev) -> prev
    _ -> None
  }
}

/// Return `True` if every `FieldState` in the list is `Valid`.
pub fn all_valid(states: List(FieldState(a, e))) -> Bool {
  list.all(states, is_valid)
}

/// Transform the valid value inside a `FieldState`.
pub fn map_state(state: FieldState(a, e), f: fn(a) -> b) -> FieldState(b, e) {
  case state {
    NotValidated -> NotValidated
    Validating(None) -> Validating(None)
    Validating(Some(Ok(v))) -> Validating(Some(Ok(f(v))))
    Validating(Some(Error(err))) -> Validating(Some(Error(err)))
    Valid(v) -> Valid(f(v))
    Invalid(errs) -> Invalid(errs)
  }
}

/// Transform error values inside a `FieldState`.
pub fn map_state_error(
  state: FieldState(a, e1),
  f: fn(e1) -> e2,
) -> FieldState(a, e2) {
  case state {
    NotValidated -> NotValidated
    Validating(None) -> Validating(None)
    Validating(Some(Ok(v))) -> Validating(Some(Ok(v)))
    Validating(Some(Error(err))) -> Validating(Some(Error(f(err))))
    Valid(v) -> Valid(v)
    Invalid(errs) -> Invalid(list.map(errs, f))
  }
}

/// Combine two `FieldState`s into a single `FieldState`, accumulating errors if either is `Invalid`.
pub fn combine2(
  first: FieldState(a, e),
  second: FieldState(b, e),
  combine: fn(a, b) -> c,
) -> FieldState(c, e) {
  case first, second {
    Valid(a), Valid(b) -> Valid(combine(a, b))
    Invalid(e1), Invalid(e2) -> Invalid(list.append(e1, e2))
    Invalid(e1), _ -> Invalid(e1)
    _, Invalid(e2) -> Invalid(e2)
    Validating(_), _ | _, Validating(_) -> Validating(None)
    NotValidated, _ | _, NotValidated -> NotValidated
  }
}

/// Combine three `FieldState`s into a single `FieldState`, accumulating all errors in order.
pub fn combine3(
  first: FieldState(a, e),
  second: FieldState(b, e),
  third: FieldState(c, e),
  combine: fn(a, b, c) -> d,
) -> FieldState(d, e) {
  combine2(combine2(first, second, fn(a, b) { #(a, b) }), third, fn(pair, c) {
    combine(pair.0, pair.1, c)
  })
}

// --- Pure Validator Combinators ---

/// Succeed unconditionally with the input value.
pub fn succeed() -> Validator(a, a, e) {
  fn(input) { Ok(input) }
}

/// Fail unconditionally with a single error message.
pub fn fail(message: e) -> Validator(a, b, e) {
  fn(_) { Error([message]) }
}

/// Require a non-blank string (`string.trim(s) != ""`), preserving the original string on success.
pub fn required(message: e) -> Validator(String, String, e) {
  fn(input) {
    case string.is_empty(string.trim(input)) {
      True -> Error([message])
      False -> Ok(input)
    }
  }
}

/// Require an `Option(a)` to be `Some(value)`.
pub fn required_option(message: e) -> Validator(Option(a), a, e) {
  fn(input) {
    case input {
      Some(v) -> Ok(v)
      None -> Error([message])
    }
  }
}

/// Require a non-empty list.
pub fn required_list(message: e) -> Validator(List(a), List(a), e) {
  fn(input) {
    case input {
      [] -> Error([message])
      _ -> Ok(input)
    }
  }
}

/// Require a string to have at least `min` graphemes.
pub fn min_length(min: Int, message: e) -> Validator(String, String, e) {
  fn(input) {
    case string.length(input) >= min {
      True -> Ok(input)
      False -> Error([message])
    }
  }
}

/// Require a string to have at most `max` graphemes.
pub fn max_length(max: Int, message: e) -> Validator(String, String, e) {
  fn(input) {
    case string.length(input) <= max {
      True -> Ok(input)
      False -> Error([message])
    }
  }
}

/// Require an arbitrary boolean predicate to hold for the value.
pub fn predicate(check: fn(a) -> Bool, message: e) -> Validator(a, a, e) {
  fn(input) {
    case check(input) {
      True -> Ok(input)
      False -> Error([message])
    }
  }
}

/// Compose two validators sequentially, stopping if `first` fails.
pub fn and_then(
  first: Validator(a, b, e),
  next: Validator(b, c, e),
) -> Validator(a, c, e) {
  fn(input) {
    case first(input) {
      Ok(intermediate) -> next(intermediate)
      Error(errs) -> Error(errs)
    }
  }
}

/// Run every validator in `validators` against the input and collect all errors in order.
pub fn all(validators: List(Validator(a, a, e))) -> Validator(a, a, e) {
  fn(input) {
    let collected =
      list.fold(validators, [], fn(acc, validator) {
        case validator(input) {
          Ok(_) -> acc
          Error(errs) -> list.append(acc, errs)
        }
      })
    case collected {
      [] -> Ok(input)
      errs -> Error(errs)
    }
  }
}

/// Run validators in order, stopping at the first failure (matches `FirstError` mode).
pub fn first_error(validators: List(Validator(a, a, e))) -> Validator(a, a, e) {
  fn(input) { run_first_error(validators, input) }
}

fn run_first_error(
  validators: List(Validator(a, a, e)),
  input: a,
) -> Result(a, List(e)) {
  case validators {
    [] -> Ok(input)
    [head, ..tail] ->
      case head(input) {
        Ok(next_val) -> run_first_error(tail, next_val)
        Error(errs) -> Error(errs)
      }
  }
}

/// Run a list of validators according to the given `ErrorMode`.
pub fn rules_with_mode(
  mode: ErrorMode,
  validators: List(Validator(a, a, e)),
) -> Validator(a, a, e) {
  case mode {
    FirstError -> first_error(validators)
    AllErrors -> all(validators)
  }
}

/// Transform the output value of a `Validator`.
pub fn map(validator: Validator(a, b, e), f: fn(b) -> c) -> Validator(a, c, e) {
  fn(input) {
    case validator(input) {
      Ok(v) -> Ok(f(v))
      Error(errs) -> Error(errs)
    }
  }
}

/// Transform the error values produced by a `Validator`.
pub fn map_error(
  validator: Validator(a, b, e1),
  f: fn(e1) -> e2,
) -> Validator(a, b, e2) {
  fn(input) {
    case validator(input) {
      Ok(v) -> Ok(v)
      Error(errs) -> Error(list.map(errs, f))
    }
  }
}

/// Validate an optional string field: blank strings succeed as `Ok(None)`,
/// non-blank strings must satisfy `validator` and succeed as `Ok(Some(value))`.
pub fn optional(
  validator: Validator(String, a, e),
) -> Validator(String, Option(a), e) {
  fn(input) {
    case string.is_empty(string.trim(input)) {
      True -> Ok(None)
      False ->
        case validator(input) {
          Ok(v) -> Ok(Some(v))
          Error(errs) -> Error(errs)
        }
    }
  }
}

// --- Built-in Rule Combinators (ported from `Validation.Rule`) ---

/// Validate a basic email address (`local@domain.tld` with no whitespace).
pub fn email(message: e) -> Validator(String, String, e) {
  predicate(is_valid_email, message)
}

fn is_valid_email(value: String) -> Bool {
  case contains_whitespace(value) {
    True -> False
    False ->
      case string.split_once(value, on: "@") {
        Error(Nil) -> False
        Ok(#(local, domain)) ->
          !string.is_empty(local)
          && !string.is_empty(domain)
          && !string.contains(does: domain, contain: "@")
          && string.contains(does: domain, contain: ".")
          && !string.starts_with(domain, ".")
          && !string.ends_with(domain, ".")
          && !string.contains(does: domain, contain: "..")
      }
  }
}

/// Validate an HTTP(S) or host URL string.
pub fn url(require_protocol: Bool, message: e) -> Validator(String, String, e) {
  predicate(fn(input) { is_valid_url(input, require_protocol) }, message)
}

fn is_valid_url(value: String, require_protocol: Bool) -> Bool {
  case string.is_empty(value) || contains_whitespace(value) {
    True -> False
    False -> {
      let lower = string.lowercase(value)
      let has_http =
        string.starts_with(lower, "http://")
        || string.starts_with(lower, "https://")
      case has_http {
        True -> {
          let rest = case string.starts_with(lower, "https://") {
            True -> string.drop_start(from: value, up_to: 8)
            False -> string.drop_start(from: value, up_to: 7)
          }
          !string.is_empty(rest) && !string.starts_with(rest, "/")
        }
        False ->
          case require_protocol {
            True -> False
            False ->
              string.contains(does: value, contain: ".")
              && !string.starts_with(value, ".")
              && !string.ends_with(value, ".")
          }
      }
    }
  }
}

/// Require a string to start with `prefix`.
pub fn starts_with(prefix: String, message: e) -> Validator(String, String, e) {
  predicate(fn(s) { string.starts_with(s, prefix) }, message)
}

/// Require a string to end with `suffix`.
pub fn ends_with(suffix: String, message: e) -> Validator(String, String, e) {
  predicate(fn(s) { string.ends_with(s, suffix) }, message)
}

/// Require a string to contain `substring`.
pub fn includes(substring: String, message: e) -> Validator(String, String, e) {
  predicate(fn(s) { string.contains(does: s, contain: substring) }, message)
}

/// Require the input value to equal `expected`.
pub fn equals(expected: a, message: e) -> Validator(a, a, e) {
  predicate(fn(value) { value == expected }, message)
}

/// Require the input value to be a member of `allowed`.
pub fn one_of(allowed: List(a), message: e) -> Validator(a, a, e) {
  predicate(fn(value) { list.contains(allowed, any: value) }, message)
}

/// Require a list to have at least `min` items.
pub fn min_items(min: Int, message: e) -> Validator(List(a), List(a), e) {
  predicate(fn(xs) { list.length(xs) >= min }, message)
}

/// Require a list to have at most `max` items.
pub fn max_items(max: Int, message: e) -> Validator(List(a), List(a), e) {
  predicate(fn(xs) { list.length(xs) <= max }, message)
}

/// Parse a string as a safe base-10 integer (rejecting integers outside JS safe range).
pub fn parse_int(message: e) -> Validator(String, Int, e) {
  fn(input) {
    case int.parse(string.trim(input)) {
      Ok(n) ->
        case ffi.is_safe_int(n) {
          True -> Ok(n)
          False -> Error([message])
        }
      Error(Nil) -> Error([message])
    }
  }
}

@target(javascript)
/// Parse a string as a finite floating-point number (accepting integer literals as well).
pub fn parse_float(message: e) -> Validator(String, Float, e) {
  fn(input) {
    let trimmed = string.trim(input)
    case float.parse(trimmed) {
      Ok(f) ->
        case ffi.is_finite_float(f) {
          True -> Ok(f)
          False -> Error([message])
        }
      Error(Nil) ->
        case int.parse(trimmed) {
          Ok(n) -> {
            let f = int.to_float(n)
            case ffi.is_finite_float(f) {
              True -> Ok(f)
              False -> Error([message])
            }
          }
          Error(Nil) -> Error([message])
        }
    }
  }
}

@target(erlang)
/// Parse a string as a finite floating-point number (accepting integer literals as well).
pub fn parse_float(message: e) -> Validator(String, Float, e) {
  fn(input) {
    let trimmed = string.trim(input)
    case float.parse(trimmed) {
      Ok(value) -> Ok(value)
      Error(Nil) ->
        case int.parse(trimmed) {
          Ok(value) ->
            case ffi.try_call1(int.to_float, value) {
              Ok(converted) -> Ok(converted)
              Error(_) -> Error([message])
            }
          Error(Nil) -> Error([message])
        }
    }
  }
}

/// Require an integer to be `>= min`.
pub fn min_int(min: Int, message: e) -> Validator(Int, Int, e) {
  predicate(fn(n) { n >= min }, message)
}

/// Require an integer to be `<= max`.
pub fn max_int(max: Int, message: e) -> Validator(Int, Int, e) {
  predicate(fn(n) { n <= max }, message)
}

// --- Mode Masking, Server Rejection & Checklists ---

/// Construct clean interaction metadata for a fresh field.
pub fn initial_meta() -> FieldMeta(e) {
  FieldMeta(edited: False, touched: False, submitted: False, rejected: [])
}

/// Record a user edit on a field (marks `edited = True` and clears prior server `rejected` errors).
pub fn mark_edited(meta: FieldMeta(e)) -> FieldMeta(e) {
  FieldMeta(..meta, edited: True, rejected: [])
}

/// Record a blur event on a field (`touched = True`).
pub fn mark_touched(meta: FieldMeta(e)) -> FieldMeta(e) {
  FieldMeta(..meta, touched: True)
}

/// Record form submission (`submitted = True`).
pub fn mark_submitted(meta: FieldMeta(e)) -> FieldMeta(e) {
  FieldMeta(..meta, submitted: True)
}

/// Attach server-side rejection errors to a field (always displayed regardless of `ValidationMode`).
pub fn set_rejected(meta: FieldMeta(e), errors: List(e)) -> FieldMeta(e) {
  FieldMeta(..meta, rejected: errors)
}

/// Clear server-side rejection errors on a field.
pub fn clear_rejected(meta: FieldMeta(e)) -> FieldMeta(e) {
  FieldMeta(..meta, rejected: [])
}

/// Return `True` if validation feedback should be displayed according to `mode` and `meta`.
pub fn should_show(mode: ValidationMode, meta: FieldMeta(e)) -> Bool {
  case meta.submitted {
    True -> True
    False ->
      case mode {
        OnChange -> meta.edited
        OnBlur -> meta.touched
        OnSubmit -> False
      }
  }
}

/// Apply display masking to a computed `FieldState`.
///
/// Server-side `meta.rejected` errors are always surfaced immediately, matching
/// `@effect/ui`'s invariant that rejected errors bypass visibility masking until edited.
pub fn mask_field(
  state: FieldState(a, e),
  mode: ValidationMode,
  meta: FieldMeta(e),
) -> FieldState(a, e) {
  case meta.rejected {
    [_, ..] -> Invalid(meta.rejected)
    [] ->
      case should_show(mode, meta) {
        True -> state
        False -> NotValidated
      }
  }
}

/// Evaluate a list of `#(predicate, message)` rules as a live checklist.
/// Empty inputs mark all checklist items as `met: False` while still displaying every message.
pub fn checklist(
  value: a,
  rules: List(#(fn(a) -> Bool, e)),
  is_empty: fn(a) -> Bool,
) -> List(CheckItem(e)) {
  let empty = is_empty(value)
  list.map(rules, fn(entry) {
    let #(check, message) = entry
    CheckItem(message: message, met: !empty && check(value))
  })
}

/// Return `True` when `value` is non-empty and satisfies every predicate (ignores mode/rejected).
pub fn passes(
  value: a,
  rules: List(fn(a) -> Bool),
  is_empty: fn(a) -> Bool,
) -> Bool {
  case is_empty(value) {
    True -> False
    False -> list.all(rules, fn(check) { check(value) })
  }
}

fn contains_whitespace(value: String) -> Bool {
  string.contains(does: value, contain: " ")
  || string.contains(does: value, contain: "\t")
  || string.contains(does: value, contain: "\n")
  || string.contains(does: value, contain: "\r")
}
