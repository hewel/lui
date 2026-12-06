import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order.{type Order}
import gleam/string
import lui/internal/ffi

/// Result of resolving a URL against a `Route(a)`, preserving redirect, catch-all,
/// and invalid search parameter diagnostics (ported from `@effect/ui`'s `Route.ts`).
pub type Resolved(a) {
  Resolved(
    route: a,
    redirected: Bool,
    not_found: Bool,
    invalid_search: List(String),
  )
}

/// Decomposed URL components produced by `split_url`.
pub type UrlParts {
  UrlParts(
    pathname: String,
    search: String,
    hash: String,
    segments: List(String),
    query: Dict(String, List(String)),
    trailing_slash: Bool,
  )
}

/// Bidirectional search query parameter codec attached to routes via `with_query`.
pub opaque type QueryParam(q) {
  QueryParam(
    key: String,
    decode: fn(Dict(String, List(String))) -> Result(#(q, List(String)), Nil),
    encode: fn(q) -> List(#(String, String)),
  )
}

/// Pattern-table route entry (used with `table` and `entry`).
pub type RouteEntry(a) {
  RouteEntry(
    name: String,
    pattern: String,
    decode: fn(Dict(String, String), Dict(String, List(String))) ->
      Result(#(a, List(String)), Nil),
    encode: fn(a) -> Option(#(Dict(String, String), List(#(String, String)))),
  )
}

/// Pattern-table redirect entry (used with `table` and `redirect`).
pub type RedirectEntry(a) {
  RedirectEntry(
    pattern: String,
    target: fn(Dict(String, String), Dict(String, List(String))) -> Option(a),
  )
}

/// Bidirectional typed route matcher and URL printer.
pub opaque type Route(a) {
  Route(
    base: String,
    ranks: List(Int),
    is_catch_all: Bool,
    match_prefix: fn(List(String), Dict(String, List(String))) ->
      Option(#(a, List(String), List(String), Bool, Bool)),
    encode_parts: fn(a) -> Option(#(List(String), List(#(String, String)))),
  )
}

pub type PrintError {
  NoMatchingEncoder
  InvalidUriEncoding
}

type SegmentPattern {
  StaticSegment(String)
  ParameterSegment(String)
  RestSegment
}

type CompiledTableItem(a) {
  CompiledRoute(
    order: Int,
    ranks: List(Int),
    segments: List(SegmentPattern),
    is_catch_all: Bool,
    decode: fn(Dict(String, String), Dict(String, List(String))) ->
      Result(#(a, List(String)), Nil),
    encode: fn(a) -> Option(#(Dict(String, String), List(#(String, String)))),
  )
  CompiledRedirect(
    order: Int,
    ranks: List(Int),
    segments: List(SegmentPattern),
    target: fn(Dict(String, String), Dict(String, List(String))) -> Option(a),
  )
}

// --- Bidirectional Route Combinators ---

/// Match and print the root path `"/"`.
pub fn root() -> Route(Nil) {
  Route(
    base: "",
    ranks: [],
    is_catch_all: False,
    match_prefix: fn(segments, _search) {
      case segments {
        [] -> Some(#(Nil, [], [], False, False))
        _ -> None
      }
    },
    encode_parts: fn(_) { Some(#([], [])) },
  )
}

/// Match and print one or more literal path segments (e.g. `lit("users")` or `lit("api/v1")`).
pub fn lit(path: String) -> Route(Nil) {
  let literal_segments = split_clean_segments(path)
  let ranks = list.map(literal_segments, fn(_) { 0 })
  Route(
    base: "",
    ranks: ranks,
    is_catch_all: False,
    match_prefix: fn(segments, _search) {
      case consume_literals(literal_segments, segments) {
        Some(rest) -> Some(#(Nil, rest, [], False, False))
        None -> None
      }
    },
    encode_parts: fn(_) { Some(#(literal_segments, [])) },
  )
}

/// Match and print a single non-empty string path segment (`:name`).
pub fn param(_name: String) -> Route(String) {
  Route(
    base: "",
    ranks: [1],
    is_catch_all: False,
    match_prefix: fn(segments, _search) {
      case segments {
        [segment, ..rest] if segment != "" ->
          Some(#(segment, rest, [], False, False))
        _ -> None
      }
    },
    encode_parts: fn(value) {
      case value == "" {
        True -> None
        False -> Some(#([value], []))
      }
    },
  )
}

/// Match and print a single base-10 integer path segment (`:id`).
pub fn int_param(_name: String) -> Route(Int) {
  Route(
    base: "",
    ranks: [1],
    is_catch_all: False,
    match_prefix: fn(segments, _search) {
      case segments {
        [segment, ..rest] ->
          case parse_safe_int(segment) {
            Ok(number) -> Some(#(number, rest, [], False, False))
            Error(Nil) -> None
          }
        [] -> None
      }
    },
    encode_parts: fn(number) { Some(#([int.to_string(number)], [])) },
  )
}

/// Match and print all remaining path segments (`*`) as a `List(String)`.
pub fn rest() -> Route(List(String)) {
  Route(
    base: "",
    ranks: [2],
    is_catch_all: True,
    match_prefix: fn(segments, _search) {
      Some(#(segments, [], [], False, False))
    },
    encode_parts: fn(segments) {
      let clean = list.filter(segments, fn(segment) { segment != "" })
      Some(#(clean, []))
    },
  )
}

/// Match and print all remaining path segments joined by `"/"`.
pub fn rest_string() -> Route(String) {
  Route(
    base: "",
    ranks: [2],
    is_catch_all: True,
    match_prefix: fn(segments, _search) {
      Some(#(string.join(segments, with: "/"), [], [], False, False))
    },
    encode_parts: fn(raw) { Some(#(split_clean_segments(raw), [])) },
  )
}

/// Sequence two route codecs into a tuple route `Route(#(a, b))`.
pub fn seq(first: Route(a), second: Route(b)) -> Route(#(a, b)) {
  Route(
    base: first.base,
    ranks: list.append(first.ranks, second.ranks),
    is_catch_all: first.ranks == [] && second.is_catch_all,
    match_prefix: fn(segments, search) {
      case first.match_prefix(segments, search) {
        None -> None
        Some(#(
          first_value,
          remaining,
          first_invalid,
          first_redirected,
          first_not_found,
        )) ->
          case second.match_prefix(remaining, search) {
            None -> None
            Some(#(
              second_value,
              remaining,
              second_invalid,
              second_redirected,
              second_not_found,
            )) ->
              Some(#(
                #(first_value, second_value),
                remaining,
                list.append(first_invalid, second_invalid),
                first_redirected || second_redirected,
                first_not_found || second_not_found,
              ))
          }
      }
    },
    encode_parts: fn(pair) {
      case first.encode_parts(pair.0), second.encode_parts(pair.1) {
        Some(#(first_path, first_search)), Some(#(second_path, second_search))
        ->
          Some(#(
            list.append(first_path, second_path),
            list.append(first_search, second_search),
          ))
        None, _ | Some(_), None -> None
      }
    },
  )
}

/// Sequence a `Route(Nil)` prefix with a `Route(a)`, keeping the right value.
pub fn seq_right(prefix: Route(Nil), next: Route(a)) -> Route(a) {
  seq(prefix, next)
  |> map(decode: fn(pair) { pair.1 }, encode: fn(value) { Some(#(Nil, value)) })
}

/// Sequence a `Route(a)` with a `Route(Nil)` suffix, keeping the left value.
pub fn seq_left(first: Route(a), suffix: Route(Nil)) -> Route(a) {
  seq(first, suffix)
  |> map(decode: fn(pair) { pair.0 }, encode: fn(value) { Some(#(value, Nil)) })
}

/// Append a literal segment suffix onto an existing route without changing its value type.
pub fn slash_lit(route: Route(a), segment: String) -> Route(a) {
  seq_left(route, lit(segment))
}

/// Append a string path parameter onto a `Route(Nil)` prefix.
pub fn slash_param(prefix: Route(Nil), name: String) -> Route(String) {
  seq_right(prefix, param(name))
}

/// Append an integer path parameter onto a `Route(Nil)` prefix.
pub fn slash_int(prefix: Route(Nil), name: String) -> Route(Int) {
  seq_right(prefix, int_param(name))
}

/// Append a wildcard `rest()` segment list onto a `Route(Nil)` prefix.
pub fn slash_rest(prefix: Route(Nil)) -> Route(List(String)) {
  seq_right(prefix, rest())
}

/// Transform a `Route(a)` into a `Route(b)` using a bidirectional `decode` / `encode` pair.
/// Returning `None` from `encode` allows `one_of` to try subsequent alternatives.
pub fn map(
  route: Route(a),
  decode decode: fn(a) -> b,
  encode encode: fn(b) -> Option(a),
) -> Route(b) {
  Route(
    base: route.base,
    ranks: route.ranks,
    is_catch_all: route.is_catch_all,
    match_prefix: fn(segments, search) {
      case route.match_prefix(segments, search) {
        None -> None
        Some(#(value, remaining, invalid, redirected, not_found)) ->
          Some(#(decode(value), remaining, invalid, redirected, not_found))
      }
    },
    encode_parts: fn(mapped) {
      case encode(mapped) {
        None -> None
        Some(value) -> route.encode_parts(value)
      }
    },
  )
}

/// Fallibly transform a `Route(a)` into a `Route(b)` (e.g. decoding custom slug or enum types).
pub fn try_map(
  route: Route(a),
  decode decode: fn(a) -> Result(b, Nil),
  encode encode: fn(b) -> Option(a),
) -> Route(b) {
  Route(
    base: route.base,
    ranks: route.ranks,
    is_catch_all: route.is_catch_all,
    match_prefix: fn(segments, search) {
      case route.match_prefix(segments, search) {
        None -> None
        Some(#(value, remaining, invalid, redirected, not_found)) ->
          case decode(value) {
            Ok(mapped) ->
              Some(#(mapped, remaining, invalid, redirected, not_found))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(mapped) {
      case encode(mapped) {
        None -> None
        Some(value) -> route.encode_parts(value)
      }
    },
  )
}

/// Map a unit route (`Route(Nil)`) onto a constant route variant `value`.
pub fn map_exact(route: Route(Nil), value: b) -> Route(b) {
  map(route, decode: fn(_) { value }, encode: fn(candidate) {
    case candidate == value {
      True -> Some(Nil)
      False -> None
    }
  })
}

/// Mark a route as a catch-all (`not_found: True` in `Resolved`).
pub fn as_catch_all(route: Route(a)) -> Route(a) {
  Route(..route, is_catch_all: True, match_prefix: fn(segments, search) {
    case route.match_prefix(segments, search) {
      None -> None
      Some(#(value, remaining, invalid, redirected, _)) ->
        Some(#(value, remaining, invalid, redirected, True))
    }
  })
}

/// Combine multiple candidate routes into a single union `Route(a)`.
///
/// Matching tries candidates in order and accepts the first candidate that consumes
/// all path segments. Printing tries candidates in order and uses the first that encodes.
pub fn one_of(routes: List(Route(a))) -> Route(a) {
  let inherited_base = case routes {
    [first, ..] -> first.base
    [] -> ""
  }
  Route(
    base: inherited_base,
    ranks: [],
    is_catch_all: False,
    match_prefix: fn(segments, search) {
      match_first_complete(routes, segments, search)
    },
    encode_parts: fn(value) { encode_first(routes, value) },
  )
}

fn match_first_complete(
  routes: List(Route(a)),
  segments: List(String),
  search: Dict(String, List(String)),
) -> Option(#(a, List(String), List(String), Bool, Bool)) {
  case routes {
    [] -> None
    [head, ..tail] ->
      case head.match_prefix(segments, search) {
        Some(#(value, [], invalid, redirected, not_found)) ->
          Some(#(value, [], invalid, redirected, not_found))
        None | Some(#(_, [_, ..], _, _, _)) ->
          match_first_complete(tail, segments, search)
      }
  }
}

fn encode_first(
  routes: List(Route(a)),
  value: a,
) -> Option(#(List(String), List(#(String, String)))) {
  case routes {
    [] -> None
    [head, ..tail] ->
      case head.encode_parts(value) {
        Some(parts) -> Some(parts)
        None -> encode_first(tail, value)
      }
  }
}

// --- Search Query Parameter Combinators ---

/// Return the query parameter name associated with a `QueryParam`.
pub fn query_param_key(parameter: QueryParam(q)) -> String {
  parameter.key
}

/// Optional string search parameter (`?key=value`).
pub fn query_string(key: String) -> QueryParam(Option(String)) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) -> Ok(#(Some(first), []))
        Ok([]) | Error(Nil) -> Ok(#(None, []))
      }
    },
    encode: fn(optional) {
      case optional {
        Some(value) -> [#(key, value)]
        None -> []
      }
    },
  )
}

/// String search parameter with a default (omitted from printed URLs when equal to `default`).
pub fn query_string_or(key: String, default: String) -> QueryParam(String) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) -> Ok(#(first, []))
        Ok([]) | Error(Nil) -> Ok(#(default, []))
      }
    },
    encode: fn(value) {
      case value == default {
        True -> []
        False -> [#(key, value)]
      }
    },
  )
}

/// Required string search parameter (fails route match if missing).
pub fn query_required_string(key: String) -> QueryParam(String) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) -> Ok(#(first, []))
        Ok([]) | Error(Nil) -> Error(Nil)
      }
    },
    encode: fn(value) { [#(key, value)] },
  )
}

/// Optional base-10 integer search parameter (invalid values yield `None` and record `key` in `invalid_search`).
pub fn query_int(key: String) -> QueryParam(Option(Int)) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) ->
          case parse_safe_int(first) {
            Ok(number) -> Ok(#(Some(number), []))
            Error(Nil) -> Ok(#(None, [key]))
          }
        Ok([]) | Error(Nil) -> Ok(#(None, []))
      }
    },
    encode: fn(optional) {
      case optional {
        Some(number) -> [#(key, int.to_string(number))]
        None -> []
      }
    },
  )
}

/// Integer search parameter with default (omitted when equal to `default`; invalid values default and record `key`).
pub fn query_int_or(key: String, default: Int) -> QueryParam(Int) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) ->
          case parse_safe_int(first) {
            Ok(number) -> Ok(#(number, []))
            Error(Nil) -> Ok(#(default, [key]))
          }
        Ok([]) | Error(Nil) -> Ok(#(default, []))
      }
    },
    encode: fn(number) {
      case number == default {
        True -> []
        False -> [#(key, int.to_string(number))]
      }
    },
  )
}

/// Boolean search flag (`true`/`1`/empty -> `True`; `false`/`0`/absent -> `False`).
pub fn query_bool(key: String) -> QueryParam(Bool) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok([first, ..]) ->
          case string.lowercase(first) {
            "true" | "1" | "" -> Ok(#(True, []))
            "false" | "0" -> Ok(#(False, []))
            _ -> Ok(#(False, [key]))
          }
        Ok([]) | Error(Nil) -> Ok(#(False, []))
      }
    },
    encode: fn(flag) {
      case flag {
        True -> [#(key, "true")]
        False -> []
      }
    },
  )
}

/// Repeated string search parameter (`?tag=a&tag=b`).
pub fn query_list(key: String) -> QueryParam(List(String)) {
  QueryParam(
    key: key,
    decode: fn(search) {
      case dict.get(search, key) {
        Ok(values) -> Ok(#(values, []))
        Error(Nil) -> Ok(#([], []))
      }
    },
    encode: fn(values) { list.map(values, fn(value) { #(key, value) }) },
  )
}

/// Attach a typed search `QueryParam(q)` to a route, producing `Route(#(a, q))`.
pub fn with_query(route: Route(a), parameter: QueryParam(q)) -> Route(#(a, q)) {
  Route(
    base: route.base,
    ranks: route.ranks,
    is_catch_all: route.is_catch_all,
    match_prefix: fn(segments, search) {
      case route.match_prefix(segments, search) {
        None -> None
        Some(#(value, remaining, invalid, redirected, not_found)) ->
          case parameter.decode(search) {
            Ok(#(query, invalid_query)) ->
              Some(#(
                #(value, query),
                remaining,
                list.append(invalid, invalid_query),
                redirected,
                not_found,
              ))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(pair) {
      case route.encode_parts(pair.0) {
        None -> None
        Some(#(segments, existing_query)) ->
          Some(#(
            segments,
            list.append(existing_query, parameter.encode(pair.1)),
          ))
      }
    },
  )
}

/// Attach a search `QueryParam(q)` to a `Route(Nil)`, yielding `Route(q)` directly.
pub fn with_query_only(
  route: Route(Nil),
  parameter: QueryParam(q),
) -> Route(q) {
  with_query(route, parameter)
  |> map(decode: fn(pair) { pair.1 }, encode: fn(query) { Some(#(Nil, query)) })
}

/// Attach custom multi-parameter search decode/encode functions to a route.
pub fn with_search(
  route: Route(a),
  decode decode: fn(Dict(String, List(String))) ->
    Result(#(q, List(String)), Nil),
  encode encode: fn(q) -> List(#(String, String)),
) -> Route(#(a, q)) {
  Route(
    base: route.base,
    ranks: route.ranks,
    is_catch_all: route.is_catch_all,
    match_prefix: fn(segments, search) {
      case route.match_prefix(segments, search) {
        None -> None
        Some(#(value, remaining, invalid, redirected, not_found)) ->
          case decode(search) {
            Ok(#(query, invalid_query)) ->
              Some(#(
                #(value, query),
                remaining,
                list.append(invalid, invalid_query),
                redirected,
                not_found,
              ))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(pair) {
      case route.encode_parts(pair.0) {
        None -> None
        Some(#(segments, existing_query)) ->
          Some(#(segments, list.append(existing_query, encode(pair.1))))
      }
    },
  )
}

// --- Pattern Table & Redirects (Ranked Specificity, ported from `Route.union`) ---

/// Define a pattern-based route table entry (e.g. `"/users/:id"`, `"/files/*"`).
pub fn entry(
  name: String,
  pattern: String,
  decode: fn(Dict(String, String), Dict(String, List(String))) ->
    Result(#(a, List(String)), Nil),
  encode: fn(a) -> Option(#(Dict(String, String), List(#(String, String)))),
) -> RouteEntry(a) {
  RouteEntry(name: name, pattern: pattern, decode: decode, encode: encode)
}

/// Define a pattern-based redirect entry ranked alongside normal routes.
pub fn redirect(
  pattern: String,
  target: fn(Dict(String, String), Dict(String, List(String))) -> Option(a),
) -> RedirectEntry(a) {
  RedirectEntry(pattern: pattern, target: target)
}

/// Build a ranked `Route(a)` from pattern entries and redirects.
///
/// Specificity order matches `@effect/ui`'s `Route.ts`: per-segment `Static (0) < Param (1) < Rest (2)`,
/// tie-broken by declaration order.
pub fn table(
  entries: List(RouteEntry(a)),
  redirects: List(RedirectEntry(a)),
) -> Route(a) {
  let compiled_routes =
    list.index_map(entries, fn(entry, index) {
      let segments = parse_pattern(entry.pattern)
      let ranks = pattern_ranks(segments)
      let is_catch_all = segments == [RestSegment]
      CompiledRoute(
        order: index,
        ranks: ranks,
        segments: segments,
        is_catch_all: is_catch_all,
        decode: entry.decode,
        encode: entry.encode,
      )
    })
  let offset = list.length(entries)
  let compiled_redirects =
    list.index_map(redirects, fn(redirect, index) {
      let segments = parse_pattern(redirect.pattern)
      CompiledRedirect(
        order: offset + index,
        ranks: pattern_ranks(segments),
        segments: segments,
        target: redirect.target,
      )
    })
  let ranked =
    list.append(compiled_routes, compiled_redirects)
    |> list.sort(by: compare_compiled_items)

  Route(
    base: "",
    ranks: [],
    is_catch_all: False,
    match_prefix: fn(segments, search) {
      match_table_items(ranked, segments, search)
    },
    encode_parts: fn(value) { encode_table_items(compiled_routes, value) },
  )
}

// --- Base Path Configuration ---

/// Return a copy of `route` mounted under `base_path` (e.g. `"/app"` or `"#"` for hash routing).
pub fn set_base(route: Route(a), base_path: String) -> Route(a) {
  Route(..route, base: normalize_base(base_path))
}

/// Return the normalized base path of `route` (`""`, `"#"`, or `"/prefix"`).
pub fn base(route: Route(a)) -> String {
  route.base
}

/// Normalize a route base string (`""`/`"/"`/`"./"` -> `""`, `"#..."` -> `"#"`, else `"/prefix"`).
pub fn normalize_base(raw: String) -> String {
  let trimmed = string.trim(raw)
  case trimmed {
    "" | "/" | "./" -> ""
    _ ->
      case string.starts_with(trimmed, "#") {
        True -> "#"
        False -> {
          let without_origin = strip_origin(trimmed)
          let no_trailing = strip_trailing_slashes(without_origin)
          case no_trailing {
            "" | "/" -> ""
            other ->
              case string.starts_with(other, "/") {
                True -> other
                False -> "/" <> other
              }
          }
        }
      }
  }
}

// --- Parsing, Resolving & Printing ---

/// Resolve a URL or path against `route`, returning detailed `Resolved(a)` metadata.
pub fn resolve(route: Route(a), raw_url: String) -> Option(Resolved(a)) {
  case extract_for_base(raw_url, route.base) {
    None -> None
    Some(#(relative_url, base_redirected)) -> {
      case split_url_strict(relative_url) {
        Error(Nil) -> None
        Ok(parts) ->
          case route.match_prefix(parts.segments, parts.query) {
            Some(#(value, [], invalid_search, redirected, not_found)) ->
              Some(Resolved(
                route: value,
                redirected: redirected
                  || parts.trailing_slash
                  || base_redirected,
                not_found: not_found,
                invalid_search: invalid_search,
              ))
            None | Some(#(_, [_, ..], _, _, _)) -> None
          }
      }
    }
  }
}

/// Parse a URL string into a typed route value `Option(a)`.
pub fn parse_url(route: Route(a), raw_url: String) -> Option(a) {
  case resolve(route, raw_url) {
    Some(resolved) -> Some(resolved.route)
    None -> None
  }
}

/// Alias of `parse_url`, matching `DESIGN.md`'s `route.parse`.
pub fn parse(route: Route(a), raw_url: String) -> Option(a) {
  parse_url(route, raw_url)
}

/// Print a full URL, including the base and query, if a branch encodes `value`.
pub fn print_url(route: Route(a), value: a) -> Result(String, PrintError) {
  case route.encode_parts(value) {
    None -> Error(NoMatchingEncoder)
    Some(#(segments, query_pairs)) ->
      format_with_base(route.base, segments, query_pairs)
  }
}

/// Print the normalized path, excluding the base and query, if a branch encodes `value`.
pub fn print_path(route: Route(a), value: a) -> Result(String, PrintError) {
  case route.encode_parts(value) {
    None -> Error(NoMatchingEncoder)
    Some(#(segments, _)) -> format_segments_path(segments)
  }
}

// --- Low-Level URL & Query String Utilities ---

/// Decompose a URL string into pathname, search string, hash, decoded segments, and query dict.
pub fn split_url(raw_url: String) -> UrlParts {
  let stripped = strip_origin(raw_url)
  let #(before_hash, hash) = case string.split_once(stripped, on: "#") {
    Ok(#(before, fragment)) -> #(before, "#" <> fragment)
    Error(Nil) -> #(stripped, "")
  }
  let #(raw_path, raw_search) = case string.split_once(before_hash, on: "?") {
    Ok(#(path, query)) -> #(path, query)
    Error(Nil) -> #(before_hash, "")
  }
  let pathname = case raw_path {
    "" -> "/"
    path ->
      case string.starts_with(path, "/") {
        True -> path
        False -> "/" <> path
      }
  }
  let trailing_slash = pathname != "/" && string.ends_with(pathname, "/")
  let segments =
    pathname
    |> string.split(on: "/")
    |> list.filter(fn(segment) { segment != "" })
    |> list.map(decode_path_segment_lossy)
  let query = parse_query_string(raw_search)
  UrlParts(
    pathname: pathname,
    search: case raw_search {
      "" -> ""
      query -> "?" <> query
    },
    hash: hash,
    segments: segments,
    query: query,
    trailing_slash: trailing_slash,
  )
}

/// Parse a URL query string (with or without leading `"?"`) into a multi-value `Dict`.
pub fn parse_query_string(raw: String) -> Dict(String, List(String)) {
  let cleaned = case string.starts_with(raw, "?") {
    True -> string.drop_start(from: raw, up_to: 1)
    False -> raw
  }
  case cleaned {
    "" -> dict.new()
    _ ->
      cleaned
      |> string.split(on: "&")
      |> list.fold(dict.new(), fn(query, part) {
        case part {
          "" -> query
          _ -> {
            let #(raw_key, raw_value) = case string.split_once(part, on: "=") {
              Ok(#(key, value)) -> #(key, value)
              Error(Nil) -> #(part, "")
            }
            let key = decode_query_component(raw_key)
            let value = decode_query_component(raw_value)
            dict.upsert(in: query, update: key, with: fn(existing) {
              case existing {
                None -> [value]
                Some(previous) -> list.append(previous, [value])
              }
            })
          }
        }
      })
  }
}

/// Format `#(key, value)` pairs into a query string (`""` if empty, else `"?k=v&..."`),
/// returning `Error(InvalidUriEncoding)` if any key or value contains an unpaired UTF-16 surrogate.
pub fn try_print_query_string(
  pairs: List(#(String, String)),
) -> Result(String, PrintError) {
  case pairs {
    [] -> Ok("")
    _ ->
      case encode_query_pairs(pairs, []) {
        Ok(encoded) -> Ok("?" <> string.join(encoded, with: "&"))
        Error(err) -> Error(err)
      }
  }
}

/// Format `#(key, value)` pairs into a query string (`""` if empty, else `"?k=v&..."`).
pub fn print_query_string(pairs: List(#(String, String))) -> String {
  case pairs {
    [] -> ""
    _ -> {
      let encoded =
        pairs
        |> list.map(fn(pair) {
          encode_query_component_lossy(pair.0)
          <> "="
          <> encode_query_component_lossy(pair.1)
        })
        |> string.join(with: "&")
      "?" <> encoded
    }
  }
}

// --- Internal Helpers ---

fn split_url_strict(raw_url: String) -> Result(UrlParts, Nil) {
  let stripped = strip_origin(raw_url)
  let #(before_hash, hash) = case string.split_once(stripped, on: "#") {
    Ok(#(before, fragment)) -> #(before, "#" <> fragment)
    Error(Nil) -> #(stripped, "")
  }
  let #(raw_path, raw_search) = case string.split_once(before_hash, on: "?") {
    Ok(#(path, query)) -> #(path, query)
    Error(Nil) -> #(before_hash, "")
  }
  let pathname = case raw_path {
    "" -> "/"
    path ->
      case string.starts_with(path, "/") {
        True -> path
        False -> "/" <> path
      }
  }
  let trailing_slash = pathname != "/" && string.ends_with(pathname, "/")
  let raw_segments =
    pathname
    |> string.split(on: "/")
    |> list.filter(fn(segment) { segment != "" })
  case decode_segments_strict(raw_segments, []) {
    Error(Nil) -> Error(Nil)
    Ok(segments) ->
      Ok(UrlParts(
        pathname: pathname,
        search: case raw_search {
          "" -> ""
          query -> "?" <> query
        },
        hash: hash,
        segments: segments,
        query: parse_query_string(raw_search),
        trailing_slash: trailing_slash,
      ))
  }
}

fn decode_segments_strict(
  raw: List(String),
  decoded_segments: List(String),
) -> Result(List(String), Nil) {
  case raw {
    [] -> Ok(list.reverse(decoded_segments))
    [segment, ..rest] ->
      case ffi.decode_uri_component(segment) {
        Ok(decoded) ->
          decode_segments_strict(rest, [decoded, ..decoded_segments])
        Error(_) -> Error(Nil)
      }
  }
}

fn decode_path_segment_lossy(segment: String) -> String {
  case ffi.decode_uri_component(segment) {
    Ok(decoded) -> decoded
    Error(_) -> segment
  }
}

fn decode_query_component(raw: String) -> String {
  let spaced = string.replace(in: raw, each: "+", with: " ")
  case ffi.decode_uri_component(spaced) {
    Ok(decoded) -> decoded
    Error(_) -> spaced
  }
}

fn parse_safe_int(raw: String) -> Result(Int, Nil) {
  case int.parse(raw) {
    Ok(n) ->
      case ffi.is_safe_int(n) {
        True -> Ok(n)
        False -> Error(Nil)
      }
    Error(Nil) -> Error(Nil)
  }
}

fn encode_query_component(raw: String) -> Result(String, PrintError) {
  case ffi.try_encode_uri_component(raw) {
    Ok(encoded) -> Ok(string.replace(in: encoded, each: "%20", with: "+"))
    Error(_) -> Error(InvalidUriEncoding)
  }
}

fn encode_query_component_lossy(raw: String) -> String {
  case encode_query_component(raw) {
    Ok(encoded) -> encoded
    Error(_) -> raw
  }
}

fn encode_query_pairs(
  pairs: List(#(String, String)),
  acc: List(String),
) -> Result(List(String), PrintError) {
  case pairs {
    [] -> Ok(list.reverse(acc))
    [#(k, v), ..rest] ->
      case encode_query_component(k), encode_query_component(v) {
        Ok(ek), Ok(ev) -> encode_query_pairs(rest, [ek <> "=" <> ev, ..acc])
        _, _ -> Error(InvalidUriEncoding)
      }
  }
}

fn encode_segments_strict(
  segments: List(String),
  acc: List(String),
) -> Result(List(String), PrintError) {
  case segments {
    [] -> Ok(list.reverse(acc))
    [segment, ..rest] ->
      case ffi.try_encode_uri_component(segment) {
        Ok(encoded) -> encode_segments_strict(rest, [encoded, ..acc])
        Error(_) -> Error(InvalidUriEncoding)
      }
  }
}

fn split_clean_segments(raw: String) -> List(String) {
  raw
  |> string.split(on: "/")
  |> list.filter(fn(segment) { segment != "" })
}

fn consume_literals(
  expected: List(String),
  actual: List(String),
) -> Option(List(String)) {
  case expected, actual {
    [], rest -> Some(rest)
    [expected_segment, ..expected_rest], [actual_segment, ..actual_rest]
      if expected_segment == actual_segment
    -> consume_literals(expected_rest, actual_rest)
    _, _ -> None
  }
}

fn strip_origin(raw: String) -> String {
  case string.split_once(raw, on: "://") {
    Error(Nil) -> raw
    Ok(#(scheme, rest)) ->
      case
        string.contains(does: scheme, contain: "/")
        || string.contains(does: scheme, contain: "?")
        || string.contains(does: scheme, contain: "#")
      {
        True -> raw
        False -> drop_authority(rest)
      }
  }
}

fn drop_authority(after_scheme: String) -> String {
  let slash_index = find_char_index(after_scheme, "/")
  let query_index = find_char_index(after_scheme, "?")
  let hash_index = find_char_index(after_scheme, "#")
  let best =
    min_option_int(slash_index, min_option_int(query_index, hash_index))
  case best {
    None -> "/"
    Some(index) -> string.drop_start(from: after_scheme, up_to: index)
  }
}

fn find_char_index(haystack: String, needle: String) -> Option(Int) {
  case string.split_once(haystack, on: needle) {
    Ok(#(before, _)) -> Some(string.length(before))
    Error(Nil) -> None
  }
}

fn min_option_int(first: Option(Int), second: Option(Int)) -> Option(Int) {
  case first, second {
    None, value | value, None -> value
    Some(first), Some(second) -> Some(int.min(first, second))
  }
}

fn strip_trailing_slashes(path: String) -> String {
  case path != "/" && string.ends_with(path, "/") {
    True -> strip_trailing_slashes(string.drop_end(from: path, up_to: 1))
    False -> path
  }
}

fn extract_for_base(
  raw_url: String,
  base_path: String,
) -> Option(#(String, Bool)) {
  let stripped = strip_origin(raw_url)
  case base_path {
    "" -> Some(#(stripped, False))
    "#" ->
      case string.split_once(stripped, on: "#") {
        Ok(#(_, fragment)) ->
          case fragment {
            "" -> Some(#("/", False))
            fragment ->
              case string.starts_with(fragment, "/") {
                True -> Some(#(fragment, False))
                False -> Some(#("/" <> fragment, False))
              }
          }
        Error(Nil) ->
          case stripped == "" || stripped == "/" {
            True -> Some(#("/", False))
            False -> None
          }
      }
    prefix -> {
      let #(before_hash, hash) = case string.split_once(stripped, on: "#") {
        Ok(#(before, fragment)) -> #(before, "#" <> fragment)
        Error(Nil) -> #(stripped, "")
      }
      let #(raw_path, search) = case string.split_once(before_hash, on: "?") {
        Ok(#(path, query)) -> #(path, "?" <> query)
        Error(Nil) -> #(before_hash, "")
      }
      case raw_path == prefix {
        True -> Some(#("/" <> search <> hash, True))
        False ->
          case string.starts_with(raw_path, prefix <> "/") {
            True -> {
              let suffix =
                string.drop_start(from: raw_path, up_to: string.length(prefix))
              Some(#(suffix <> search <> hash, False))
            }
            False -> None
          }
      }
    }
  }
}

fn format_segments_path(segments: List(String)) -> Result(String, PrintError) {
  case segments {
    [] -> Ok("/")
    _ ->
      case encode_segments_strict(segments, []) {
        Ok(encoded) -> Ok("/" <> string.join(encoded, with: "/"))
        Error(err) -> Error(err)
      }
  }
}

fn format_with_base(
  base_path: String,
  segments: List(String),
  query_pairs: List(#(String, String)),
) -> Result(String, PrintError) {
  case format_segments_path(segments), try_print_query_string(query_pairs) {
    Ok(path), Ok(query) ->
      case base_path {
        "" -> Ok(path <> query)
        "#" -> Ok("#" <> path <> query)
        prefix ->
          case segments {
            [] -> Ok(prefix <> "/" <> query)
            _ -> Ok(prefix <> path <> query)
          }
      }
    Error(err), _ -> Error(err)
    _, Error(err) -> Error(err)
  }
}

fn parse_pattern(pattern: String) -> List(SegmentPattern) {
  pattern
  |> split_clean_segments
  |> list.map(fn(segment) {
    case segment {
      "*" -> RestSegment
      _ ->
        case string.starts_with(segment, ":") {
          True -> ParameterSegment(string.drop_start(from: segment, up_to: 1))
          False -> StaticSegment(segment)
        }
    }
  })
}

fn pattern_ranks(segments: List(SegmentPattern)) -> List(Int) {
  list.map(segments, fn(segment) {
    case segment {
      StaticSegment(_) -> 0
      ParameterSegment(_) -> 1
      RestSegment -> 2
    }
  })
}

fn compare_compiled_items(
  first: CompiledTableItem(a),
  second: CompiledTableItem(a),
) -> Order {
  let #(first_ranks, first_order) = case first {
    CompiledRoute(ranks:, order:, ..) | CompiledRedirect(ranks:, order:, ..) -> #(
      ranks,
      order,
    )
  }
  let #(second_ranks, second_order) = case second {
    CompiledRoute(ranks:, order:, ..) | CompiledRedirect(ranks:, order:, ..) -> #(
      ranks,
      order,
    )
  }
  case compare_rank_lists(first_ranks, second_ranks) {
    order.Eq -> int.compare(first_order, with: second_order)
    order.Lt -> order.Lt
    order.Gt -> order.Gt
  }
}

fn compare_rank_lists(first: List(Int), second: List(Int)) -> Order {
  case first, second {
    [], [] -> order.Eq
    [], [_, ..] -> order.Lt
    [_, ..], [] -> order.Gt
    [first_rank, ..first_rest], [second_rank, ..second_rest] ->
      case int.compare(first_rank, with: second_rank) {
        order.Eq -> compare_rank_lists(first_rest, second_rest)
        order.Lt -> order.Lt
        order.Gt -> order.Gt
      }
  }
}

fn match_pattern(
  pattern: List(SegmentPattern),
  segments: List(String),
  params: Dict(String, String),
) -> Option(Dict(String, String)) {
  case pattern, segments {
    [], [] -> Some(params)
    [RestSegment], rest ->
      Some(dict.insert(
        into: params,
        for: "*",
        insert: string.join(rest, with: "/"),
      ))
    [StaticSegment(expected), ..remaining_pattern],
      [actual, ..remaining_segments]
      if expected == actual
    -> match_pattern(remaining_pattern, remaining_segments, params)
    [ParameterSegment(name), ..remaining_pattern],
      [actual, ..remaining_segments]
      if actual != ""
    ->
      match_pattern(
        remaining_pattern,
        remaining_segments,
        dict.insert(into: params, for: name, insert: actual),
      )
    _, _ -> None
  }
}

fn match_table_items(
  items: List(CompiledTableItem(a)),
  segments: List(String),
  search: Dict(String, List(String)),
) -> Option(#(a, List(String), List(String), Bool, Bool)) {
  case items {
    [] -> None
    [head, ..tail] ->
      case head {
        CompiledRoute(segments: pattern, is_catch_all: not_found, decode:, ..) ->
          case match_pattern(pattern, segments, dict.new()) {
            None -> match_table_items(tail, segments, search)
            Some(params) ->
              case decode(params, search) {
                Ok(#(value, invalid)) ->
                  Some(#(value, [], invalid, False, not_found))
                Error(Nil) -> match_table_items(tail, segments, search)
              }
          }
        CompiledRedirect(segments: pattern, target:, ..) ->
          case match_pattern(pattern, segments, dict.new()) {
            None -> match_table_items(tail, segments, search)
            Some(params) ->
              case target(params, search) {
                Some(value) -> Some(#(value, [], [], True, False))
                None -> match_table_items(tail, segments, search)
              }
          }
      }
  }
}

fn encode_table_items(
  items: List(CompiledTableItem(a)),
  value: a,
) -> Option(#(List(String), List(#(String, String)))) {
  case items {
    [] -> None
    [head, ..tail] ->
      case head {
        CompiledRoute(segments: pattern, encode:, ..) ->
          case encode(value) {
            None -> encode_table_items(tail, value)
            Some(#(params, query_pairs)) ->
              case fill_pattern(pattern, params, []) {
                Some(segments) -> Some(#(segments, query_pairs))
                None -> encode_table_items(tail, value)
              }
          }
        CompiledRedirect(..) -> encode_table_items(tail, value)
      }
  }
}

fn fill_pattern(
  pattern: List(SegmentPattern),
  params: Dict(String, String),
  reversed_segments: List(String),
) -> Option(List(String)) {
  case pattern {
    [] -> Some(list.reverse(reversed_segments))
    [StaticSegment(segment), ..rest] ->
      fill_pattern(rest, params, [segment, ..reversed_segments])
    [ParameterSegment(name), ..rest] ->
      case dict.get(params, name) {
        Ok("") | Error(Nil) -> None
        Ok(value) -> fill_pattern(rest, params, [value, ..reversed_segments])
      }
    [RestSegment, ..] -> {
      let tail_segments = case dict.get(params, "*") {
        Ok(raw) -> split_clean_segments(raw)
        Error(Nil) -> []
      }
      Some(list.append(list.reverse(reversed_segments), tail_segments))
    }
  }
}
