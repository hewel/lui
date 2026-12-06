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
}

type SegmentPattern {
  StaticSeg(String)
  ParamSeg(String)
  RestSeg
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
  let literal_segs = split_clean_segments(path)
  let ranks = list.map(literal_segs, fn(_) { 0 })
  Route(
    base: "",
    ranks: ranks,
    is_catch_all: False,
    match_prefix: fn(segments, _search) {
      case consume_literals(literal_segs, segments) {
        Some(rest) -> Some(#(Nil, rest, [], False, False))
        None -> None
      }
    },
    encode_parts: fn(_) { Some(#(literal_segs, [])) },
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
        [seg, ..rest] if seg != "" -> Some(#(seg, rest, [], False, False))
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
        [seg, ..rest] ->
          case int.parse(seg) {
            Ok(n) -> Some(#(n, rest, [], False, False))
            Error(Nil) -> None
          }
        [] -> None
      }
    },
    encode_parts: fn(n) { Some(#([int.to_string(n)], [])) },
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
      let clean = list.filter(segments, fn(s) { s != "" })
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
        Some(#(a, rem1, inv1, redir1, nf1)) ->
          case second.match_prefix(rem1, search) {
            None -> None
            Some(#(b, rem2, inv2, redir2, nf2)) ->
              Some(#(
                #(a, b),
                rem2,
                list.append(inv1, inv2),
                redir1 || redir2,
                nf1 || nf2,
              ))
          }
      }
    },
    encode_parts: fn(pair) {
      case first.encode_parts(pair.0), second.encode_parts(pair.1) {
        Some(#(s1, q1)), Some(#(s2, q2)) ->
          Some(#(list.append(s1, s2), list.append(q1, q2)))
        None, _ | Some(_), None -> None
      }
    },
  )
}

/// Sequence a `Route(Nil)` prefix with a `Route(a)`, keeping the right value.
pub fn seq_right(prefix: Route(Nil), next: Route(a)) -> Route(a) {
  seq(prefix, next)
  |> map(decode: fn(pair) { pair.1 }, encode: fn(v) { Some(#(Nil, v)) })
}

/// Sequence a `Route(a)` with a `Route(Nil)` suffix, keeping the left value.
pub fn seq_left(first: Route(a), suffix: Route(Nil)) -> Route(a) {
  seq(first, suffix)
  |> map(decode: fn(pair) { pair.0 }, encode: fn(v) { Some(#(v, Nil)) })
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
        Some(#(v, rem, inv, redir, nf)) ->
          Some(#(decode(v), rem, inv, redir, nf))
      }
    },
    encode_parts: fn(b) {
      case encode(b) {
        None -> None
        Some(a) -> route.encode_parts(a)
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
        Some(#(v, rem, inv, redir, nf)) ->
          case decode(v) {
            Ok(b) -> Some(#(b, rem, inv, redir, nf))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(b) {
      case encode(b) {
        None -> None
        Some(a) -> route.encode_parts(a)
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
      Some(#(v, rem, inv, redir, _nf)) -> Some(#(v, rem, inv, redir, True))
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
        Some(#(v, [], inv, redir, nf)) -> Some(#(v, [], inv, redir, nf))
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
pub fn query_param_key(qp: QueryParam(q)) -> String {
  qp.key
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
    encode: fn(opt) {
      case opt {
        Some(v) -> [#(key, v)]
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
          case int.parse(first) {
            Ok(n) -> Ok(#(Some(n), []))
            Error(Nil) -> Ok(#(None, [key]))
          }
        Ok([]) | Error(Nil) -> Ok(#(None, []))
      }
    },
    encode: fn(opt) {
      case opt {
        Some(n) -> [#(key, int.to_string(n))]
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
          case int.parse(first) {
            Ok(n) -> Ok(#(n, []))
            Error(Nil) -> Ok(#(default, [key]))
          }
        Ok([]) | Error(Nil) -> Ok(#(default, []))
      }
    },
    encode: fn(n) {
      case n == default {
        True -> []
        False -> [#(key, int.to_string(n))]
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
    encode: fn(values) { list.map(values, fn(v) { #(key, v) }) },
  )
}

/// Attach a typed search `QueryParam(q)` to a route, producing `Route(#(a, q))`.
pub fn with_query(route: Route(a), qp: QueryParam(q)) -> Route(#(a, q)) {
  Route(
    base: route.base,
    ranks: route.ranks,
    is_catch_all: route.is_catch_all,
    match_prefix: fn(segments, search) {
      case route.match_prefix(segments, search) {
        None -> None
        Some(#(a, rem, inv1, redir, nf)) ->
          case qp.decode(search) {
            Ok(#(q, inv2)) ->
              Some(#(#(a, q), rem, list.append(inv1, inv2), redir, nf))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(pair) {
      case route.encode_parts(pair.0) {
        None -> None
        Some(#(segs, existing_q)) ->
          Some(#(segs, list.append(existing_q, qp.encode(pair.1))))
      }
    },
  )
}

/// Attach a search `QueryParam(q)` to a `Route(Nil)`, yielding `Route(q)` directly.
pub fn with_query_only(route: Route(Nil), qp: QueryParam(q)) -> Route(q) {
  with_query(route, qp)
  |> map(decode: fn(pair) { pair.1 }, encode: fn(q) { Some(#(Nil, q)) })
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
        Some(#(a, rem, inv1, redir, nf)) ->
          case decode(search) {
            Ok(#(q, inv2)) ->
              Some(#(#(a, q), rem, list.append(inv1, inv2), redir, nf))
            Error(Nil) -> None
          }
      }
    },
    encode_parts: fn(pair) {
      case route.encode_parts(pair.0) {
        None -> None
        Some(#(segs, existing_q)) ->
          Some(#(segs, list.append(existing_q, encode(pair.1))))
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
    list.index_map(entries, fn(e, idx) {
      let segs = parse_pattern(e.pattern)
      let ranks = pattern_ranks(segs)
      let is_catch_all = segs == [RestSeg]
      CompiledRoute(
        order: idx,
        ranks: ranks,
        segments: segs,
        is_catch_all: is_catch_all,
        decode: e.decode,
        encode: e.encode,
      )
    })
  let offset = list.length(entries)
  let compiled_redirects =
    list.index_map(redirects, fn(r, idx) {
      let segs = parse_pattern(r.pattern)
      CompiledRedirect(
        order: offset + idx,
        ranks: pattern_ranks(segs),
        segments: segs,
        target: r.target,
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

/// Print a typed route as a URL, falling back to the base URL for display only.
pub fn print_url(route: Route(a), value: a) -> String {
  case try_print_url(route, value) {
    Ok(url) -> url
    Error(NoMatchingEncoder) -> format_with_base(route.base, [], [])
  }
}

/// Print a full URL, including the base and query, if a branch encodes `value`.
pub fn try_print_url(route: Route(a), value: a) -> Result(String, PrintError) {
  case route.encode_parts(value) {
    None -> Error(NoMatchingEncoder)
    Some(#(segments, query_pairs)) ->
      Ok(format_with_base(route.base, segments, query_pairs))
  }
}

/// Alias of `print_url`, matching `DESIGN.md`'s `route.print`.
pub fn print(route: Route(a), value: a) -> String {
  print_url(route, value)
}

/// Alias of `print_url` for building anchor `href` attributes.
pub fn href(route: Route(a), value: a) -> String {
  print_url(route, value)
}

/// Print only the normalized path, falling back to `"/"` for display only.
pub fn print_path(route: Route(a), value: a) -> String {
  case try_print_path(route, value) {
    Ok(path) -> path
    Error(NoMatchingEncoder) -> "/"
  }
}

/// Print the normalized path, excluding the base and query, if a branch encodes `value`.
pub fn try_print_path(route: Route(a), value: a) -> Result(String, PrintError) {
  case route.encode_parts(value) {
    None -> Error(NoMatchingEncoder)
    Some(#(segments, _)) -> Ok(format_segments_path(segments))
  }
}

// --- Low-Level URL & Query String Utilities ---

/// Decompose a URL string into pathname, search string, hash, decoded segments, and query dict.
pub fn split_url(raw_url: String) -> UrlParts {
  let stripped = strip_origin(raw_url)
  let #(before_hash, hash) = case string.split_once(stripped, on: "#") {
    Ok(#(before, h)) -> #(before, "#" <> h)
    Error(Nil) -> #(stripped, "")
  }
  let #(raw_path, raw_search) = case string.split_once(before_hash, on: "?") {
    Ok(#(p, q)) -> #(p, q)
    Error(Nil) -> #(before_hash, "")
  }
  let pathname = case raw_path {
    "" -> "/"
    p ->
      case string.starts_with(p, "/") {
        True -> p
        False -> "/" <> p
      }
  }
  let trailing_slash = pathname != "/" && string.ends_with(pathname, "/")
  let segments =
    pathname
    |> string.split(on: "/")
    |> list.filter(fn(s) { s != "" })
    |> list.map(decode_path_segment_lossy)
  let query = parse_query_string(raw_search)
  UrlParts(
    pathname: pathname,
    search: case raw_search {
      "" -> ""
      q -> "?" <> q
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
      |> list.fold(dict.new(), fn(acc, part) {
        case part {
          "" -> acc
          _ -> {
            let #(raw_k, raw_v) = case string.split_once(part, on: "=") {
              Ok(#(k, v)) -> #(k, v)
              Error(Nil) -> #(part, "")
            }
            let key = decode_query_component(raw_k)
            let val = decode_query_component(raw_v)
            dict.upsert(in: acc, update: key, with: fn(existing) {
              case existing {
                None -> [val]
                Some(prev) -> list.append(prev, [val])
              }
            })
          }
        }
      })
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
          encode_query_component(pair.0)
          <> "="
          <> encode_query_component(pair.1)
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
    Ok(#(before, h)) -> #(before, "#" <> h)
    Error(Nil) -> #(stripped, "")
  }
  let #(raw_path, raw_search) = case string.split_once(before_hash, on: "?") {
    Ok(#(p, q)) -> #(p, q)
    Error(Nil) -> #(before_hash, "")
  }
  let pathname = case raw_path {
    "" -> "/"
    p ->
      case string.starts_with(p, "/") {
        True -> p
        False -> "/" <> p
      }
  }
  let trailing_slash = pathname != "/" && string.ends_with(pathname, "/")
  let raw_segments =
    pathname
    |> string.split(on: "/")
    |> list.filter(fn(s) { s != "" })
  case decode_segments_strict(raw_segments, []) {
    Error(Nil) -> Error(Nil)
    Ok(segments) ->
      Ok(UrlParts(
        pathname: pathname,
        search: case raw_search {
          "" -> ""
          q -> "?" <> q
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
  acc: List(String),
) -> Result(List(String), Nil) {
  case raw {
    [] -> Ok(list.reverse(acc))
    [seg, ..rest] ->
      case ffi.decode_uri_component(seg) {
        Ok(decoded) -> decode_segments_strict(rest, [decoded, ..acc])
        Error(_) -> Error(Nil)
      }
  }
}

fn decode_path_segment_lossy(seg: String) -> String {
  case ffi.decode_uri_component(seg) {
    Ok(decoded) -> decoded
    Error(_) -> seg
  }
}

fn decode_query_component(raw: String) -> String {
  let spaced = string.replace(in: raw, each: "+", with: " ")
  case ffi.decode_uri_component(spaced) {
    Ok(decoded) -> decoded
    Error(_) -> spaced
  }
}

fn encode_query_component(raw: String) -> String {
  string.replace(in: ffi.encode_uri_component(raw), each: "%20", with: "+")
}

fn split_clean_segments(raw: String) -> List(String) {
  raw
  |> string.split(on: "/")
  |> list.filter(fn(s) { s != "" })
}

fn consume_literals(
  expected: List(String),
  actual: List(String),
) -> Option(List(String)) {
  case expected, actual {
    [], rest -> Some(rest)
    [e, ..er], [a, ..ar] if e == a -> consume_literals(er, ar)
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
  let slash_idx = find_char_index(after_scheme, "/")
  let query_idx = find_char_index(after_scheme, "?")
  let hash_idx = find_char_index(after_scheme, "#")
  let best = min_option_int(slash_idx, min_option_int(query_idx, hash_idx))
  case best {
    None -> "/"
    Some(idx) -> string.drop_start(from: after_scheme, up_to: idx)
  }
}

fn find_char_index(haystack: String, needle: String) -> Option(Int) {
  case string.split_once(haystack, on: needle) {
    Ok(#(before, _)) -> Some(string.length(before))
    Error(Nil) -> None
  }
}

fn min_option_int(a: Option(Int), b: Option(Int)) -> Option(Int) {
  case a, b {
    None, x -> x
    x, None -> x
    Some(x), Some(y) -> Some(int.min(x, y))
  }
}

fn strip_trailing_slashes(s: String) -> String {
  case s != "/" && string.ends_with(s, "/") {
    True -> strip_trailing_slashes(string.drop_end(from: s, up_to: 1))
    False -> s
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
            f ->
              case string.starts_with(f, "/") {
                True -> Some(#(f, False))
                False -> Some(#("/" <> f, False))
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
        Ok(#(before, h)) -> #(before, "#" <> h)
        Error(Nil) -> #(stripped, "")
      }
      let #(raw_path, search) = case string.split_once(before_hash, on: "?") {
        Ok(#(p, q)) -> #(p, "?" <> q)
        Error(Nil) -> #(before_hash, "")
      }
      case raw_path == prefix {
        True -> Some(#("/" <> search <> hash, True))
        False ->
          case string.starts_with(raw_path, prefix <> "/") {
            True -> {
              let sub =
                string.drop_start(from: raw_path, up_to: string.length(prefix))
              Some(#(sub <> search <> hash, False))
            }
            False -> None
          }
      }
    }
  }
}

fn format_segments_path(segments: List(String)) -> String {
  case segments {
    [] -> "/"
    _ ->
      "/"
      <> {
        segments
        |> list.map(ffi.encode_uri_component)
        |> string.join(with: "/")
      }
  }
}

fn format_with_base(
  base_path: String,
  segments: List(String),
  query_pairs: List(#(String, String)),
) -> String {
  let path = format_segments_path(segments)
  let query = print_query_string(query_pairs)
  case base_path {
    "" -> path <> query
    "#" -> "#" <> path <> query
    prefix ->
      case segments {
        [] -> prefix <> "/" <> query
        _ -> prefix <> path <> query
      }
  }
}

fn parse_pattern(pattern: String) -> List(SegmentPattern) {
  pattern
  |> split_clean_segments
  |> list.map(fn(seg) {
    case seg {
      "*" -> RestSeg
      _ ->
        case string.starts_with(seg, ":") {
          True -> ParamSeg(string.drop_start(from: seg, up_to: 1))
          False -> StaticSeg(seg)
        }
    }
  })
}

fn pattern_ranks(segments: List(SegmentPattern)) -> List(Int) {
  list.map(segments, fn(seg) {
    case seg {
      StaticSeg(_) -> 0
      ParamSeg(_) -> 1
      RestSeg -> 2
    }
  })
}

fn compare_compiled_items(
  a: CompiledTableItem(a),
  b: CompiledTableItem(a),
) -> Order {
  let #(ranks_a, order_a) = case a {
    CompiledRoute(ranks: r, order: o, ..) -> #(r, o)
    CompiledRedirect(ranks: r, order: o, ..) -> #(r, o)
  }
  let #(ranks_b, order_b) = case b {
    CompiledRoute(ranks: r, order: o, ..) -> #(r, o)
    CompiledRedirect(ranks: r, order: o, ..) -> #(r, o)
  }
  case compare_rank_lists(ranks_a, ranks_b) {
    order.Eq -> int.compare(order_a, with: order_b)
    order.Lt -> order.Lt
    order.Gt -> order.Gt
  }
}

fn compare_rank_lists(a: List(Int), b: List(Int)) -> Order {
  case a, b {
    [], [] -> order.Eq
    [], [_, ..] -> order.Lt
    [_, ..], [] -> order.Gt
    [ha, ..ta], [hb, ..tb] ->
      case int.compare(ha, with: hb) {
        order.Eq -> compare_rank_lists(ta, tb)
        order.Lt -> order.Lt
        order.Gt -> order.Gt
      }
  }
}

fn match_pattern(
  pattern: List(SegmentPattern),
  segments: List(String),
  acc: Dict(String, String),
) -> Option(Dict(String, String)) {
  case pattern, segments {
    [], [] -> Some(acc)
    [RestSeg], rest_segs ->
      Some(dict.insert(
        into: acc,
        for: "*",
        insert: string.join(rest_segs, with: "/"),
      ))
    [StaticSeg(expected), ..pr], [actual, ..sr] if expected == actual ->
      match_pattern(pr, sr, acc)
    [ParamSeg(name), ..pr], [actual, ..sr] if actual != "" ->
      match_pattern(pr, sr, dict.insert(into: acc, for: name, insert: actual))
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
        CompiledRoute(segments: pat, is_catch_all: nf, decode: decode, ..) ->
          case match_pattern(pat, segments, dict.new()) {
            None -> match_table_items(tail, segments, search)
            Some(params) ->
              case decode(params, search) {
                Ok(#(route_val, inv)) -> Some(#(route_val, [], inv, False, nf))
                Error(Nil) -> match_table_items(tail, segments, search)
              }
          }
        CompiledRedirect(segments: pat, target: target, ..) ->
          case match_pattern(pat, segments, dict.new()) {
            None -> match_table_items(tail, segments, search)
            Some(params) ->
              case target(params, search) {
                Some(route_val) -> Some(#(route_val, [], [], True, False))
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
        CompiledRoute(segments: pat, encode: encode, ..) ->
          case encode(value) {
            None -> encode_table_items(tail, value)
            Some(#(params, query_pairs)) ->
              case fill_pattern(pat, params, []) {
                Some(segs) -> Some(#(segs, query_pairs))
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
  acc: List(String),
) -> Option(List(String)) {
  case pattern {
    [] -> Some(list.reverse(acc))
    [StaticSeg(s), ..rest] -> fill_pattern(rest, params, [s, ..acc])
    [ParamSeg(name), ..rest] ->
      case dict.get(params, name) {
        Ok("") | Error(Nil) -> None
        Ok(val) -> fill_pattern(rest, params, [val, ..acc])
      }
    [RestSeg, ..] -> {
      let tail_segs = case dict.get(params, "*") {
        Ok(raw) -> split_clean_segments(raw)
        Error(Nil) -> []
      }
      Some(list.append(list.reverse(acc), tail_segs))
    }
  }
}
