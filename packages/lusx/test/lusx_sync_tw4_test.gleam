import gleam/dict
import gleam/string
import gleeunit/should
import lusx_gen
import lusx_sync_tw4

@external(javascript, "./lusx_tool_ffi.mjs", "read_file")
fn read_file(path: String) -> Result(String, String)

pub fn pinned_upstream_tailwind_v4_sync_test() {
  let assert Ok(meta_src) =
    read_file("spec/upstream/tailwind-v4-theme.meta.json")
  let assert Ok(css_src) = read_file("spec/upstream/tailwind-v4-theme.css")
  let assert Ok(catalog_src) = read_file("spec/lusx-catalog.json")

  let assert Ok(meta) =
    lusx_sync_tw4.verify_upstream_snapshot(meta_src, css_src)
  meta.package |> should.equal("tailwindcss")
  meta.version |> should.equal("4.3.5")

  let assert Ok(vars) = lusx_sync_tw4.parse_theme_vars(css_src)
  dict.get(vars, "--color-zinc-900")
  |> should.equal(Ok("oklch(21% 0.006 285.885)"))
  dict.get(vars, "--color-blue-600")
  |> should.equal(Ok("oklch(54.6% 0.245 262.881)"))
  dict.get(vars, "--breakpoint-sm") |> should.equal(Ok("40rem"))
  dict.get(vars, "--radius-sm") |> should.equal(Ok("0.25rem"))
  dict.get(vars, "--text-sm--line-height")
  |> should.equal(Ok("calc(1.25 / 0.875)"))
  dict.get(vars, "--default-transition-timing-function")
  |> should.equal(Ok("cubic-bezier(0.4, 0, 0.2, 1)"))
  dict.get(vars, "--shadow-md")
  |> should.equal(Ok(
    "0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)",
  ))

  // Excluded variables MUST NOT be present
  dict.has_key(vars, "--text-shadow-sm") |> should.be_false
  // `@theme default inline reference` deprecated vars MUST NOT be present
  dict.has_key(vars, "--radius") |> should.be_false
  dict.has_key(vars, "--shadow") |> should.be_false

  let assert Ok(tokens_json) = lusx_sync_tw4.build_tailwind_v4_tokens_json(vars)
  string.contains(tokens_json, "\"preset\": \"tailwind-v4\"") |> should.be_true

  // Verify generated tailwind-tokens.json passes strict lusx_gen validation
  let assert Ok(tokens) = lusx_gen.parse_tokens(tokens_json)
  let assert Ok(catalog) = lusx_gen.parse_catalog(catalog_src)
  let assert Ok(_) = lusx_gen.validate_specs(tokens, catalog)
  Nil
}

pub fn dirty_css_exclusions_and_comments_test() {
  let dirty_css =
    "
    /* Top-level comment with fake --color-red-500: #f00; */
    .space-y-4 > :not(:last-child) { margin-top: 1rem; }
    .divide-y > :not(:last-child) { border-top-width: 1px; }
    .group:hover .x { --color-red-500: #ff0000; }
    .peer:checked ~ .x { --color-blue-500: #0000ff; }
    .ring { box-shadow: 0 0 0 3px blue; }

    @theme default inline reference {
      --color-red-500: #deadbeef;
      --radius: 99px;
    }

    @theme inline {
      --color-red-500: #badc0de;
    }

    @theme {
      /* multi-line
         comment */
      --color-red-500: oklch(63.7% 0.237 25.331);
      --un-bg: red;
      --text-shadow-sm: 0 1px 0 black;
      --shadow-sm:
        0 1px 3px 0 rgb(0 0 0 / 0.1),
        0 1px 2px -1px rgb(0 0 0 / 0.1);
      --color-quoted: \"  keep  spaces /* not comment */ \\\"quoted\\\"  \";
      --color-esc: foo\\;bar;
      --color-esc-space: foo\\ ;
      --color-trail: bar\\\\ ;
      @keyframes spin {
        to {
          --color-red-500: #000;
          transform: rotate(360deg);
        }
      }
    }
    "

  let assert Ok(vars) = lusx_sync_tw4.parse_theme_vars(dirty_css)
  dict.get(vars, "--color-red-500")
  |> should.equal(Ok("oklch(63.7% 0.237 25.331)"))
  dict.get(vars, "--shadow-sm")
  |> should.equal(Ok(
    "0 1px 3px 0 rgb(0 0 0 / 0.1), 0 1px 2px -1px rgb(0 0 0 / 0.1)",
  ))
  dict.get(vars, "--color-quoted")
  |> should.equal(Ok("\"  keep  spaces /* not comment */ \\\"quoted\\\"  \""))
  dict.get(vars, "--color-esc") |> should.equal(Ok("foo\\;bar"))
  dict.get(vars, "--color-esc-space") |> should.equal(Ok("foo\\ "))
  dict.get(vars, "--color-trail") |> should.equal(Ok("bar\\\\"))

  dict.has_key(vars, "--un-bg") |> should.be_false
  dict.has_key(vars, "--text-shadow-sm") |> should.be_false
  dict.has_key(vars, "--color-blue-500") |> should.be_false
  dict.has_key(vars, "--radius") |> should.be_false
}

pub fn malformed_css_and_digest_mismatch_fail_cleanly_test() {
  let assert Error(_) =
    lusx_sync_tw4.parse_theme_vars("@theme { --color-red-500: red;")
  let assert Error(_) = lusx_sync_tw4.parse_theme_vars("@theme { } }")
  let assert Error(_) =
    lusx_sync_tw4.parse_theme_vars("@theme { --color-red-500: calc(1 / 2; }")
  let assert Error(_) =
    lusx_sync_tw4.parse_theme_vars("@theme { /* unclosed comment }")
  let assert Error(_) =
    lusx_sync_tw4.parse_theme_vars("@theme { --color-red-500: \"unclosed; }")
  let assert Error(_) =
    lusx_sync_tw4.parse_theme_vars("@theme { broken_without_colon; }")

  let bad_meta =
    "{\"package\":\"tailwindcss\",\"version\":\"4.3.5\",\"source\":\"x\",\"license\":\"MIT\",\"sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\"}"
  let assert Error(_) =
    lusx_sync_tw4.verify_upstream_snapshot(bad_meta, "@theme {}")
  Nil
}
