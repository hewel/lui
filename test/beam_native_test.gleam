@internal
pub type BeamOnlyTest

@target(erlang)
import gleam/dynamic/decode
@target(erlang)
import gleam/int
@target(erlang)
import gleam/json
@target(erlang)
import gleam/string
@target(erlang)
import gleeunit/should
@target(erlang)
import lui/codec.{type CodecDiagnostic, CodecDiagnostic, Decode, Encode}
@target(erlang)
import lui/component
@target(erlang)
import lui/html
@target(erlang)
import lui/html/server
@target(erlang)
import lui/internal/ffi
@target(erlang)
import lui/query
@target(erlang)
import lui/route
@target(erlang)
import lui/router
@target(erlang)
import lui/step
@target(erlang)
import lui/view

@target(erlang)
type EtsSnapshot

@target(erlang)
type PdictSnapshot

@target(erlang)
@external(erlang, "beam_test_ffi", "ets_tables")
fn ets_tables() -> EtsSnapshot

@target(erlang)
@external(erlang, "beam_test_ffi", "process_dict_keys")
fn process_dict_keys() -> PdictSnapshot

@target(erlang)
@external(erlang, "beam_test_ffi", "send_self")
fn send_self(msg: a) -> Nil

@target(erlang)
@external(erlang, "beam_test_ffi", "collect_messages")
fn collect_messages(count: Int) -> List(a)

@target(erlang)
@external(erlang, "beam_test_ffi", "spawn_two_and_await")
fn spawn_two_and_await(a: fn() -> r, b: fn() -> r) -> #(r, r)

@target(erlang)
@external(erlang, "beam_test_ffi", "run_in_spawned_process")
fn run_in_spawned_process(f: fn() -> r) -> r

@target(erlang)
@external(erlang, "beam_test_ffi", "throw_invalid_utf8")
fn throw_invalid_utf8() -> a

@target(erlang)
@external(erlang, "beam_test_ffi", "error_invalid_utf8_gleam_panic")
fn error_invalid_utf8_gleam_panic() -> a

@target(erlang)
@external(erlang, "beam_test_ffi", "exit_shutdown")
fn exit_shutdown() -> a

@target(erlang)
@external(erlang, "beam_test_ffi", "capture_exit")
fn capture_exit(f: fn() -> a) -> Result(String, String)

@target(erlang)
@external(erlang, "beam_test_ffi", "is_valid_utf8")
fn is_valid_utf8(s: String) -> Bool

// =============================================================================
// 1. LazyComponent Native BEAM States (Idle / Loaded / Failed)
// =============================================================================

@target(erlang)
pub fn beam_lazy_idle_loaded_failed_test() {
  let inner =
    component.logic(
      name: "LoadedInner",
      init: fn(n: Int) { step.stay(n) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_view(fn(_, m, _) {
      html.span([html.text("loaded:" <> int.to_string(m))])
    })

  let idle_handle = component.lazy_load("IdleChunk", fn(_ok, _err) { Nil })
  let loaded_handle = component.lazy_loaded("LoadedChunk", inner)
  let failed_handle = component.lazy_failed("FailedChunk", "chunk 404")

  let root =
    component.simple(
      name: "LazyHost",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([
          component.lazy_child_plain(
            idle_handle,
            "i",
            Nil,
            fn() { html.span([html.text("idle-loading")]) },
            fn(e) { html.text("idle-err:" <> e) },
          ),
          component.lazy_child_plain(
            loaded_handle,
            "ok",
            77,
            fn() { html.span([html.text("never-loading")]) },
            fn(e) { html.text("never-err:" <> e) },
          ),
          component.lazy_child_plain(
            failed_handle,
            "f",
            Nil,
            fn() { html.span([html.text("never-loading")]) },
            fn(e) { html.span([html.text("failed:" <> e)]) },
          ),
        ])
      },
    )

  let res = server.render_to_html(root, Nil)
  res.html
  |> should.equal(
    "<div><span>idle-loading</span><span>loaded:77</span><span>failed:chunk 404</span></div>",
  )
  string.contains(res.state_json, "\"LazyHost[]/LoadedChunk[ok]\":77")
  |> should.be_true
  string.contains(res.state_json, "\"deferred\":[\"LazyHost[]/IdleChunk[i]\"]")
  |> should.be_true
}

// =============================================================================
// 2. Native Immutable QueryClient Snapshot, Seeding, Redaction, Ambiguity & Restore
// =============================================================================

@target(erlang)
pub fn beam_query_snapshot_seed_with_view_dehydrate_and_restore_test() {
  let user_q =
    query.define("user", fn(id: Int) { int.to_string(id) }, fn(_, _) {
      fn() { Nil }
    })
  let secret_q =
    query.define("secret", fn(k: String) { k }, fn(_, _) { fn() { Nil } })
    |> query.with_redacted(True)
  let ambig_a =
    query.define("dup", fn(k: String) { k }, fn(_, _) { fn() { Nil } })
  let ambig_b =
    query.define("dup", fn(k: String) { k }, fn(_, _) { fn() { Nil } })
  let nocodec_q =
    query.define("nocodec", fn(k: String) { k }, fn(_, _) { fn() { Nil } })

  let opts =
    query.default_client_options()
    |> query.with_codec_diagnostic(fn(d) { send_self(d) })
  let c0 = query.new_client_with_options(opts)

  // Reject negative and unsafe timestamps
  case query.seed(c0, user_q, 1, "bad", -1) {
    Error(_) -> Nil
    Ok(_) -> should.fail()
  }
  case query.seed(c0, user_q, 1, "bad", 9_007_199_254_740_992) {
    Error(_) -> Nil
    Ok(_) -> should.fail()
  }

  let c1 = c0 |> query.with_registered_codec(user_q, codec.string())
  let assert Ok(c2) = query.seed(c1, user_q, 1, "Alice</script>", 1000)
  let assert Ok(c3) = query.seed(c2, user_q, 2, "Bob", 2000)
  let assert Ok(c4) = query.seed(c3, secret_q, "tok", "s3cr3t", 3000)
  let assert Ok(c5) = query.seed(c4, ambig_a, "x", "v1", 4000)
  let c6 =
    c5
    |> query.with_registered_codec(ambig_a, codec.string())
    |> query.with_registered_codec(ambig_b, codec.string())
  let assert Ok(c7) = query.seed(c6, nocodec_q, "k", "plain", 5000)

  // Immutability: c0 is still empty, c2 still only has user 1!
  query.size(c0) |> should.equal(0)
  query.peek(c2, user_q, 1)
  |> should.equal(query.Success("Alice</script>", False, 1000))
  query.peek(c2, user_q, 2) |> should.equal(query.Initial)
  // Redacted data is readable locally!
  query.peek(c7, secret_q, "tok")
  |> should.equal(query.Success("s3cr3t", False, 3000))

  // Render via declarative query.with_view in SSR
  let user_bind =
    query.binding_from(fn(_, client) { client }, user_q, fn(_, _) { 1 })
  let user_card =
    component.logic(
      name: "UserCard",
      init: fn(_) { step.stay(Nil) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> query.with_view(user_bind, fn(_ctx, _m, _client, async_res) {
      case async_res {
        query.Success(name, _, _) -> html.div([html.text("Hello " <> name)])
        _ -> html.div([html.text("Loading")])
      }
    })
  server.render_to_html(user_card, c7).html
  |> should.equal("<div>Hello Alice&lt;/script&gt;</div>")

  // Dehydrate: preserves insertion order, embeds raw JSON, omits redacted & ambiguous, diagnoses missing codec
  let snap = query.dehydrate(c7)
  snap
  |> should.equal(
    "{\"v\":2,\"rows\":[[\"user\",\"1\",\"Alice</script>\",1000],[\"user\",\"2\",\"Bob\",2000]]}",
  )
  let diags: List(CodecDiagnostic) = collect_messages(1)
  diags |> should.equal([CodecDiagnostic("query[4]", Encode, "missing codec")])

  let script_snap = query.dehydrate_for_script(c7)
  string.contains(script_snap, "\\u003c/script>") |> should.be_true
  let script_diags: List(CodecDiagnostic) = collect_messages(1)
  script_diags
  |> should.equal([CodecDiagnostic("query[4]", Encode, "missing codec")])

  // Atomic bad-envelope failures on restore_snapshot
  query.restore_snapshot(c0, "not-json") |> should.equal(Error("invalid JSON"))
  query.restore_snapshot(c0, "{\"v\":1,\"rows\":[]}")
  |> should.equal(Error("invalid JSON"))
  // Duplicate (name, subkey) pair rejected atomically
  query.restore_snapshot(
    c0,
    "{\"v\":2,\"rows\":[[\"user\",\"1\",\"A\",1],[\"user\",\"1\",\"B\",2]]}",
  )
  |> should.equal(Error("invalid JSON"))

  // Late codec registration replays staged rows!
  let assert Ok(staged) = query.restore_snapshot(c0, snap)
  let staged_diags: List(CodecDiagnostic) = collect_messages(2)
  staged_diags
  |> should.equal([
    CodecDiagnostic("query[0]", Decode, "missing codec"),
    CodecDiagnostic("query[1]", Decode, "missing codec"),
  ])
  let replayed = staged |> query.with_registered_codec(user_q, codec.string())
  query.peek(replayed, user_q, 1)
  |> should.equal(query.Success("Alice</script>", False, 1000))
  query.peek(replayed, user_q, 2)
  |> should.equal(query.Success("Bob", False, 2000))

  // Bad domain value in one row is diagnosed and skipped without losing good rows
  let c_with_codec = c0 |> query.with_registered_codec(user_q, codec.string())
  let assert Ok(partial) =
    query.restore_snapshot(
      c_with_codec,
      "{\"v\":2,\"rows\":[[\"user\",\"1\",123,10],[\"user\",\"2\",\"Good\",20]]}",
    )
  query.peek(partial, user_q, 1) |> should.equal(query.Initial)
  query.peek(partial, user_q, 2)
  |> should.equal(query.Success("Good", False, 20))
  let decode_diags: List(CodecDiagnostic) = collect_messages(1)
  decode_diags
  |> should.equal([CodecDiagnostic("query[0]", Decode, "wire shape mismatch")])
}

// =============================================================================
// 3. Monotonic Diagnostic Ordinal Across Rolled-Back Subtrees & Portable Safe Ints
// =============================================================================

@target(erlang)
pub fn beam_diagnostic_ordinal_not_rolled_back_and_unsafe_int_rejected_test() {
  // Custom codec that emits an out-of-range BEAM integer > MAX_SAFE_INTEGER
  let unsafe_int_codec =
    codec.json(
      encode: fn(n: Int) { json.object([#("big", json.int(n))]) },
      decode: decode.field("big", decode.int, decode.success),
    )

  let ok_comp =
    component.logic(
      name: "OkComp",
      init: fn(v: Int) { step.stay(v) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.int())
    |> component.with_view(fn(_, m, _) {
      html.span([html.text(int.to_string(m))])
    })

  // Fails codec encode (ordinal 1) AND then fails render (rolls back subtree!)
  let failing_bad_codec =
    component.logic(
      name: "FailBadCodec",
      init: fn(_) { step.stay(9_007_199_254_740_992) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(unsafe_int_codec)
    |> component.with_view(fn(_, _, _) { view.element("1bad", []) })

  // Next sibling fails codec encode -> MUST receive ordinal 2 (not 1!)
  let throwing_codec =
    codec.json(
      encode: fn(_: Int) { panic as "private-secret" },
      decode: decode.int,
    )
  let trailing_bad_codec =
    component.logic(
      name: "TailBadCodec",
      init: fn(_) { step.stay(1) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(throwing_codec)
    |> component.with_view(fn(_, _, _) { html.span([html.text("tail")]) })

  let root =
    component.simple(
      name: "DiagRoot",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([
          component.child_plain(ok_comp, "a", 1),
          component.child_with(
            failing_bad_codec,
            Nil,
            component.child_options("b")
              |> component.with_fallback(fn(_) { html.text("fb") }),
          ),
          component.child_plain(trailing_bad_codec, "c", Nil),
        ])
      },
    )

  let opts =
    server.default_options()
    |> server.with_codec_diagnostic(fn(diag) { send_self(diag) })
  let res = server.render_to_html_with(root, Nil, opts)
  res.html |> should.equal("<div><span>1</span>fb<span>tail</span></div>")

  let diags: List(CodecDiagnostic) = collect_messages(2)
  diags
  |> should.equal([
    CodecDiagnostic("state[1]", Encode, "wire shape mismatch"),
    CodecDiagnostic("state[2]", Encode, "encoder failed"),
  ])
}

// =============================================================================
// 4. OTP Zero-Leak Isolation (No ETS / No Process Dict), Reentrancy & Cross-Process Send
// =============================================================================

@target(erlang)
pub fn beam_zero_ets_zero_pdict_reentrant_and_concurrent_isolation_test() {
  let ets_before = ets_tables()
  let pdict_before = process_dict_keys()

  let inner_leaf =
    component.logic(
      name: "Inner",
      init: fn(label: String) { step.stay(label) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.string())
    |> component.with_view(fn(_, m, _) { html.em([html.text(m)]) })

  // Nested render invoked INSIDE a component's view callback (reentrancy check!)
  let reentrant_root =
    component.logic(
      name: "Outer",
      init: fn(tag: String) { step.stay(tag) },
      update: fn(_, m, _) { step.stay(m) },
    )
    |> component.with_restore(True)
    |> component.with_state_codec(codec.string())
    |> component.with_view(fn(_, tag, _) {
      let nested = server.render_to_html(inner_leaf, "nested-" <> tag)
      html.div([html.text(tag <> "|" <> nested.html)])
    })

  // Repeated success + reentrant renders in one long-lived process
  let r1 = server.render_to_html(reentrant_root, "req1")
  let r2 = server.render_to_html(reentrant_root, "req2")
  r1.html |> should.equal("<div>req1|&lt;em&gt;nested-req1&lt;/em&gt;</div>")
  r2.html |> should.equal("<div>req2|&lt;em&gt;nested-req2&lt;/em&gt;</div>")

  // Cross-process snapshot send + concurrent renders
  let q = query.define("item", fn(k: String) { k }, fn(_, _) { fn() { Nil } })
  let base_client =
    query.new_client() |> query.with_registered_codec(q, codec.int())
  let assert Ok(client_a) = query.seed(base_client, q, "k", 111, 10)
  let assert Ok(client_b) = query.seed(base_client, q, "k", 222, 20)

  let routes = route.map_exact(route.root(), "root")
  let router_a = router.static(routes, "/?a=1", "fallback-a")
  let router_b = router.static(routes, "/missing", "fallback-b")

  let #(out_a, out_b) =
    spawn_two_and_await(
      fn() {
        let html_a = server.render_to_html(reentrant_root, "procA").html
        #(html_a, query.dehydrate(client_a), router.current(router_a).route)
      },
      fn() {
        let html_b = server.render_to_html(reentrant_root, "procB").html
        #(html_b, query.dehydrate(client_b), router.current(router_b).route)
      },
    )

  out_a.0 |> should.equal("<div>procA|&lt;em&gt;nested-procA&lt;/em&gt;</div>")
  out_a.1 |> should.equal("{\"v\":2,\"rows\":[[\"item\",\"k\",111,10]]}")
  out_a.2 |> should.equal("root")

  out_b.0 |> should.equal("<div>procB|&lt;em&gt;nested-procB&lt;/em&gt;</div>")
  out_b.1 |> should.equal("{\"v\":2,\"rows\":[[\"item\",\"k\",222,20]]}")
  out_b.2 |> should.equal("fallback-b")

  // Send immutable snapshot to another process and read it while rendering elsewhere
  let remote_peek =
    run_in_spawned_process(fn() { query.peek(client_a, q, "k") })
  remote_peek |> should.equal(query.Success(111, False, 10))
  // Base client remains completely empty
  query.peek(base_client, q, "k") |> should.equal(query.Initial)

  // Assert ZERO ETS tables created and ZERO process-dictionary keys touched!
  ets_tables() |> should.equal(ets_before)
  process_dict_keys() |> should.equal(pdict_before)
}

// =============================================================================
// 5. Astra Review Regression: try_call Non-UTF-8 Binary Sanitization & OTP Exit Passthrough
// =============================================================================

@target(erlang)
pub fn beam_try_call_invalid_utf8_and_exit_passthrough_test() {
  ffi.try_call(throw_invalid_utf8) |> should.equal(Error("thrown error"))
  ffi.try_call(error_invalid_utf8_gleam_panic)
  |> should.equal(Error("runtime error"))

  // OTP exit signals MUST NOT be swallowed by try_call
  capture_exit(fn() { ffi.try_call(exit_shutdown) })
  |> should.equal(Ok("shutdown"))

  // End-to-end SSR error boundaries produce valid UTF-8 fallback HTML when a child
  // throws raw non-UTF-8 bytes or panics with a non-UTF-8 gleam_error message.
  let bad_throw_child =
    component.simple(
      name: "BadThrow",
      init: fn() { throw_invalid_utf8() },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { html.text("never") },
    )
  let bad_panic_child =
    component.simple(
      name: "BadPanic",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) { error_invalid_utf8_gleam_panic() },
    )
  let host =
    component.simple(
      name: "Utf8Host",
      init: fn() { step.stay(Nil) },
      update: fn(m, _) { step.stay(m) },
      view: fn(_, _) {
        html.div([
          component.child_with(
            bad_throw_child,
            Nil,
            component.child_options("t")
              |> component.with_fallback(fn(err) {
                html.span([html.text("fb1:" <> err)])
              }),
          ),
          component.child_with(
            bad_panic_child,
            Nil,
            component.child_options("p")
              |> component.with_fallback(fn(err) {
                html.span([html.text("fb2:" <> err)])
              }),
          ),
        ])
      },
    )

  let res = server.render_to_html(host, Nil)
  res.html
  |> should.equal(
    "<div><span>fb1:thrown error</span><span>fb2:runtime error</span></div>",
  )
  is_valid_utf8(res.html) |> should.be_true
  is_valid_utf8(res.state_json) |> should.be_true
}

@target(erlang)
pub fn beam_codec_json_duplicate_key_unsafe_int_canonicalization_test() {
  // Shadowed unsafe integer followed by a safe override emits ONLY the canonical
  // last-member-wins bytes without disclosing the unsafe integer.
  let shadowed_unsafe_codec =
    codec.json(
      encode: fn(_: Nil) {
        json.object([
          #("a", json.int(9_007_199_254_740_992)),
          #("a", json.int(1)),
        ])
      },
      decode: decode.success(Nil),
    )
  let assert Ok(safe_bytes) = codec.to_json_string(shadowed_unsafe_codec, Nil)
  safe_bytes |> should.equal("{\"a\":1}")
  string.contains(safe_bytes, "9007199254740992") |> should.be_false

  // Trailing unsafe integer wins last-member-wins and MUST fail portable validation.
  let winning_unsafe_codec =
    codec.json(
      encode: fn(_: Nil) {
        json.object([
          #("a", json.int(1)),
          #("a", json.int(9_007_199_254_740_992)),
        ])
      },
      decode: decode.success(Nil),
    )
  codec.to_json_string(winning_unsafe_codec, Nil)
  |> should.equal(Error("wire shape mismatch"))
}
