@target(javascript)
import gleam/dict
@target(javascript)
import gleam/dynamic/decode
@target(javascript)
import gleam/int
@target(javascript)
import gleam/json
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import gleeunit/should
@target(javascript)
import lui/codec
@target(javascript)
import lui/component
@target(javascript)
import lui/feature
@target(javascript)
import lui/html
@target(javascript)
import lui/internal/ffi
@target(javascript)
import lui/query
@target(javascript)
import lui/renderer
@target(javascript)
import lui/route
@target(javascript)
import lui/router
@target(javascript)
import lui/step
@target(javascript)
import lui/testing/play
@target(javascript)
import lui/validation
@target(javascript)
import lui/virtualizer

@target(javascript)
fn client_with_clock(now: fn() -> Int) -> query.QueryClient {
  query.new_client_with_options(
    query.default_client_options() |> query.with_clock(now),
  )
}

// ============================================================================
// Shared test types
// ============================================================================

@target(javascript)
type CachedUser {
  CachedUser(id: Int, name: String)
}

@target(javascript)
type AppRoute {
  Home
  About
  UserDetail(id: Int)
  OrgRepoIssues(org: String, repo_id: Int)
  OrgSettings(org: String)
  SearchPage(
    term: Option(String),
    sort: String,
    page: Int,
    archived: Bool,
    tags: List(String),
  )
  DocsCatchAll(path: List(String))
  NotFound(raw: String)
}

@target(javascript)
type StackRoute {
  StackHome
  StackItems(filter: String)
  StackItem(id: Int)
}

@target(javascript)
type StackMsg {
  LocationChanged(router.Location(StackRoute))
}

@target(javascript)
type FeatureHostMsg {
  GotFeatureEvent(String)
}

@target(javascript)
type ScreenMsg {
  IncScreen
}

// ============================================================================
// 1. lui/query
// ============================================================================

@target(javascript)
pub fn query_deduplicated_inflight_and_cancellation_test() {
  let clock = ffi.new_ref(1000)
  let client = client_with_clock(fn() { ffi.get_ref(clock) })

  let fetch_count = ffi.new_ref(0)
  let cancel_count = ffi.new_ref(0)
  let pending_resolve: ffi.Ref(Option(fn(Result(String, String)) -> Nil)) =
    ffi.new_ref(None)

  let user_def =
    query.define(
      name: "user",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        ffi.set_ref(fetch_count, ffi.get_ref(fetch_count) + 1)
        ffi.set_ref(pending_resolve, Some(resolve))
        fn() { ffi.set_ref(cancel_count, ffi.get_ref(cancel_count) + 1) }
      },
    )
    |> query.with_stale_ms(5000)

  // Verify injective cache_key normalization rules
  query.cache_key(user_def, "") |> should.equal("q:user:")
  query.cache_key(user_def, "user") |> should.equal("q:user:user")
  query.cache_key(user_def, "user:42") |> should.equal("q:user:user%3A42")
  query.cache_key(user_def, "user/42") |> should.equal("q:user:user/42")
  query.cache_key(user_def, "42") |> should.equal("q:user:42")

  query.peek(client, user_def, "42") |> should.equal(query.Initial)

  // Start two concurrent fetches + a prefetch for the same key -> only 1 underlying fetch
  let events = ffi.vec_new()
  let _cancel_a =
    query.fetch(client, user_def, "42", fn(res) {
      case res {
        Ok(v) -> ffi.vec_push(events, "a:" <> v)
        Error(e) -> ffi.vec_push(events, "a-err:" <> e)
      }
    })
  let _cancel_b =
    query.fetch(client, user_def, "42", fn(res) {
      case res {
        Ok(v) -> ffi.vec_push(events, "b:" <> v)
        Error(e) -> ffi.vec_push(events, "b-err:" <> e)
      }
    })
  query.prefetch(client, user_def, "42")

  ffi.get_ref(fetch_count) |> should.equal(1)
  query.peek(client, user_def, "42") |> should.equal(query.Loading)
  query.is_waiting(query.peek(client, user_def, "42")) |> should.be_true

  // Resolving delivers to all deduplicated waiters in FIFO order
  let assert Some(resolve_1) = ffi.get_ref(pending_resolve)
  resolve_1(Ok("Ada"))

  ffi.vec_to_list(events) |> should.equal(["a:Ada", "b:Ada"])
  query.peek(client, user_def, "42")
  |> should.equal(query.Success(value: "Ada", waiting: False, updated_at: 1000))

  // Cancellation of deduplicated waiters: only cancels underlying fetch when last waiter detaches
  let c1_called = ffi.new_ref(False)
  let c2_called = ffi.new_ref(False)
  let cancel_1 =
    query.fetch(client, user_def, "99", fn(_) { ffi.set_ref(c1_called, True) })
  let cancel_2 =
    query.fetch(client, user_def, "99", fn(_) { ffi.set_ref(c2_called, True) })
  ffi.get_ref(fetch_count) |> should.equal(2)

  let assert Some(stale_resolve) = ffi.get_ref(pending_resolve)

  cancel_1()
  ffi.get_ref(cancel_count) |> should.equal(0)
  query.peek(client, user_def, "99") |> should.equal(query.Loading)

  cancel_2()
  ffi.get_ref(cancel_count) |> should.equal(1)
  query.peek(client, user_def, "99") |> should.equal(query.Initial)

  // Late resolution from cancelled run_id is ignored
  stale_resolve(Ok("Ghost"))
  ffi.get_ref(c1_called) |> should.be_false
  ffi.get_ref(c2_called) |> should.be_false
  query.peek(client, user_def, "99") |> should.equal(query.Initial)
}

@target(javascript)
pub fn query_cache_hit_and_stale_boundary_test() {
  let clock = ffi.new_ref(1000)
  let client = client_with_clock(fn() { ffi.get_ref(clock) })
  let fetch_count = ffi.new_ref(0)
  let cancel_count = ffi.new_ref(0)
  let pending: ffi.Ref(Option(fn(Result(String, String)) -> Nil)) =
    ffi.new_ref(None)

  let cached_def =
    query.define(
      name: "item",
      key_fn: fn(id: String) { id },
      fetch: fn(id, resolve) {
        let n = ffi.get_ref(fetch_count) + 1
        ffi.set_ref(fetch_count, n)
        ffi.set_ref(pending, Some(resolve))
        let _ = id
        fn() { ffi.set_ref(cancel_count, ffi.get_ref(cancel_count) + 1) }
      },
    )
    |> query.with_stale_ms(5000)

  // Initial fetch
  let got = ffi.vec_new()
  let _ =
    query.fetch(client, cached_def, "a", fn(res) {
      let assert Ok(v) = res
      ffi.vec_push(got, v)
    })
  let assert Some(resolve_1) = ffi.get_ref(pending)
  resolve_1(Ok("v1"))
  ffi.get_ref(fetch_count) |> should.equal(1)
  ffi.vec_to_list(got) |> should.equal(["v1"])

  // Within stale_ms (elapsed = 4999 < 5000) -> synchronous cache hit, no fetch
  ffi.set_ref(clock, 5999)
  let _ =
    query.fetch(client, cached_def, "a", fn(res) {
      let assert Ok(v) = res
      ffi.vec_push(got, v)
    })
  query.prefetch(client, cached_def, "a")
  ffi.get_ref(fetch_count) |> should.equal(1)
  ffi.vec_to_list(got) |> should.equal(["v1", "v1"])

  // Exact boundary (elapsed == 5000) -> stale, triggers new fetch
  ffi.set_ref(clock, 6000)
  let _ =
    query.fetch(client, cached_def, "a", fn(res) {
      let assert Ok(v) = res
      ffi.vec_push(got, v)
    })
  ffi.get_ref(fetch_count) |> should.equal(2)

  // Refetch cancels active in-flight fetch and starts a fresh run
  let _ =
    query.refetch(client, cached_def, "a", fn(res) {
      let assert Ok(v) = res
      ffi.vec_push(got, "refetched:" <> v)
    })
  ffi.get_ref(cancel_count) |> should.equal(1)
  ffi.get_ref(fetch_count) |> should.equal(3)
  let assert Some(resolve_3) = ffi.get_ref(pending)
  ffi.set_ref(clock, 6050)
  resolve_3(Ok("v2"))
  ffi.vec_to_list(got) |> should.equal(["v1", "v1", "refetched:v2"])

  // stale_ms == 0 is never fresh (negative stale_ms clamps to 0)
  let zero_stale_count = ffi.new_ref(0)
  let zero_def =
    query.define(
      name: "live",
      key_fn: fn(k: String) { k },
      fetch: fn(_k, resolve) {
        let n = ffi.get_ref(zero_stale_count) + 1
        ffi.set_ref(zero_stale_count, n)
        resolve(Ok(n))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(-100)

  let _ = query.fetch(client, zero_def, "k", fn(_) { Nil })
  let _ = query.fetch(client, zero_def, "k", fn(_) { Nil })
  ffi.get_ref(zero_stale_count) |> should.equal(2)
}

@target(javascript)
pub fn query_stale_while_revalidate_and_drop_previous_test() {
  let clock = ffi.new_ref(100)
  let client = client_with_clock(fn() { ffi.get_ref(clock) })
  let pending: ffi.Ref(Option(fn(Result(String, String)) -> Nil)) =
    ffi.new_ref(None)

  let swr_def =
    query.define(
      name: "profile",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        ffi.set_ref(pending, Some(resolve))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(1000)

  let seen = ffi.vec_new()
  let unsub =
    query.subscribe(client, swr_def, "1", fn(state) {
      ffi.vec_push(seen, state)
    })

  // Initial subscribe starts fetch -> Loading
  query.peek(client, swr_def, "1") |> should.equal(query.Loading)

  // First resolution -> Success(v1, waiting: False, updated_at: 100)
  let assert Some(r1) = ffi.get_ref(pending)
  r1(Ok("v1"))
  query.peek(client, swr_def, "1")
  |> should.equal(query.Success(value: "v1", waiting: False, updated_at: 100))

  // Advance past stale_ms and trigger background revalidation
  ffi.set_ref(clock, 1500)
  let _ = query.fetch(client, swr_def, "1", fn(_) { Nil })

  // Stale-while-revalidate: previous data stays visible with waiting: True
  let swr_state = query.peek(client, swr_def, "1")
  swr_state
  |> should.equal(query.Success(value: "v1", waiting: True, updated_at: 100))
  query.is_waiting(swr_state) |> should.be_true
  query.value(swr_state) |> should.equal(Some("v1"))

  // Background refresh resolves -> waiting: False with updated timestamp
  let assert Some(r2) = ffi.get_ref(pending)
  ffi.set_ref(clock, 1600)
  r2(Ok("v2"))
  query.peek(client, swr_def, "1")
  |> should.equal(query.Success(value: "v2", waiting: False, updated_at: 1600))

  // Revalidation failure keeps previous value
  ffi.set_ref(clock, 3000)
  let _ = query.fetch(client, swr_def, "1", fn(_) { Nil })
  let assert Some(r3) = ffi.get_ref(pending)
  r3(Error("timeout"))
  let failed = query.peek(client, swr_def, "1")
  failed
  |> should.equal(query.Failure(
    error: "timeout",
    waiting: False,
    previous: Some("v2"),
  ))
  query.value(failed) |> should.equal(Some("v2"))
  query.error(failed) |> should.equal(Some("timeout"))

  // Retrying from Failure sets waiting: True while retaining error and previous
  let _ = query.fetch(client, swr_def, "1", fn(_) { Nil })
  query.peek(client, swr_def, "1")
  |> should.equal(query.Failure(
    error: "timeout",
    waiting: True,
    previous: Some("v2"),
  ))

  unsub()
  // Verify subscriber observed the full SWR transition sequence
  ffi.vec_to_list(seen)
  |> should.equal([
    query.Loading,
    query.Success(value: "v1", waiting: False, updated_at: 100),
    query.Success(value: "v1", waiting: True, updated_at: 100),
    query.Success(value: "v2", waiting: False, updated_at: 1600),
    query.Success(value: "v2", waiting: True, updated_at: 1600),
    query.Failure(error: "timeout", waiting: False, previous: Some("v2")),
    query.Failure(error: "timeout", waiting: True, previous: Some("v2")),
  ])

  // drop_previous: True resets to Loading on revalidation and drops previous on Failure
  let drop_pending: ffi.Ref(Option(fn(Result(String, String)) -> Nil)) =
    ffi.new_ref(None)
  let drop_def =
    query.define(
      name: "secret_view",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        ffi.set_ref(drop_pending, Some(resolve))
        fn() { Nil }
      },
    )
    |> query.with_drop_previous(True)

  let _ = query.fetch(client, drop_def, "1", fn(_) { Nil })
  let assert Some(dr1) = ffi.get_ref(drop_pending)
  dr1(Ok("old"))
  query.peek(client, drop_def, "1")
  |> should.equal(query.Success(value: "old", waiting: False, updated_at: 3000))

  let _ = query.fetch(client, drop_def, "1", fn(_) { Nil })
  query.peek(client, drop_def, "1") |> should.equal(query.Loading)

  let assert Some(dr2) = ffi.get_ref(drop_pending)
  dr2(Error("denied"))
  query.peek(client, drop_def, "1")
  |> should.equal(query.Failure(error: "denied", waiting: False, previous: None))
}

@target(javascript)
pub fn query_invalidation_modes_and_mount_options_test() {
  let clock = ffi.new_ref(1000)
  let client = client_with_clock(fn() { ffi.get_ref(clock) })

  let user_fetches = ffi.new_ref(0)
  let user_cancels = ffi.new_ref(0)
  let user_pending: ffi.Ref(Option(fn(Result(String, String)) -> Nil)) =
    ffi.new_ref(None)

  let users_def =
    query.define(
      name: "users",
      key_fn: fn(id: String) { id },
      fetch: fn(id, resolve) {
        let n = ffi.get_ref(user_fetches) + 1
        ffi.set_ref(user_fetches, n)
        ffi.set_ref(user_pending, Some(resolve))
        let _ = id
        fn() { ffi.set_ref(user_cancels, ffi.get_ref(user_cancels) + 1) }
      },
    )
    |> query.with_stale_ms(60_000)
    |> query.with_tags(["auth", "directory"])

  let post_fetches = ffi.new_ref(0)
  let posts_def =
    query.define(
      name: "posts",
      key_fn: fn(slug: String) { slug },
      fetch: fn(slug, resolve) {
        let n = ffi.get_ref(post_fetches) + 1
        ffi.set_ref(post_fetches, n)
        resolve(Ok(slug <> "#" <> int.to_string(n)))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(60_000)
    |> query.with_tags(["content"])

  let settings_fetches = ffi.new_ref(0)
  let settings_def =
    query.define(
      name: "settings",
      key_fn: fn(id: String) { id },
      fetch: fn(id, resolve) {
        let n = ffi.get_ref(settings_fetches) + 1
        ffi.set_ref(settings_fetches, n)
        resolve(Ok(id <> "#" <> int.to_string(n)))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(60_000)

  // 1. Subscribed entry: invalidate_entry cancels in-flight and immediately refetches
  let sub_events = ffi.vec_new()
  let unsub =
    query.subscribe(client, users_def, "u1", fn(res) {
      ffi.vec_push(sub_events, res)
    })
  ffi.get_ref(user_fetches) |> should.equal(1)
  let assert Some(u_r1) = ffi.get_ref(user_pending)
  u_r1(Ok("Alice-1"))

  query.invalidate_entry(client, users_def, "u1")
  ffi.get_ref(user_fetches) |> should.equal(2)
  query.peek(client, users_def, "u1")
  |> should.equal(query.Success(
    value: "Alice-1",
    waiting: True,
    updated_at: 1000,
  ))

  // Invalidating while already refetching cancels the superseded fetch and starts a new one
  query.invalidate_key(client, query.cache_key(users_def, "u1"))
  ffi.get_ref(user_cancels) |> should.equal(1)
  ffi.get_ref(user_fetches) |> should.equal(3)
  let assert Some(u_r3) = ffi.get_ref(user_pending)
  ffi.set_ref(clock, 1200)
  u_r3(Ok("Alice-3"))
  query.peek(client, users_def, "u1")
  |> should.equal(query.Success(
    value: "Alice-3",
    waiting: False,
    updated_at: 1200,
  ))
  unsub()

  // 2. Unsubscribed fresh entries: invalidate_prefix / invalidate_tag / invalidate_query mark stale lazily
  let _ = query.fetch(client, posts_def, "a", fn(_) { Nil })
  let _ = query.fetch(client, posts_def, "b", fn(_) { Nil })
  let _ = query.fetch(client, settings_def, "theme", fn(_) { Nil })
  ffi.get_ref(post_fetches) |> should.equal(2)
  ffi.get_ref(settings_fetches) |> should.equal(1)

  // Invalidate only prefix "q:posts:a" -> posts:a refetches, posts:b & settings stay cached
  query.invalidate_prefix(client, "q:posts:a")
  let _ = query.fetch(client, posts_def, "a", fn(_) { Nil })
  let _ = query.fetch(client, posts_def, "b", fn(_) { Nil })
  let _ = query.fetch(client, settings_def, "theme", fn(_) { Nil })
  ffi.get_ref(post_fetches) |> should.equal(3)
  ffi.get_ref(settings_fetches) |> should.equal(1)

  // invalidate_tag("content") invalidates all posts entries
  query.invalidate_tag(client, "content")
  let _ = query.fetch(client, posts_def, "b", fn(_) { Nil })
  ffi.get_ref(post_fetches) |> should.equal(4)
  ffi.get_ref(settings_fetches) |> should.equal(1)

  // invalidate_query invalidates settings
  query.invalidate_query(client, settings_def)
  let _ = query.fetch(client, settings_def, "theme", fn(_) { Nil })
  ffi.get_ref(settings_fetches) |> should.equal(2)

  // invalidate_keys supports "tag:...", "prefix*", query_name, exact key, and bare tag
  query.invalidate_keys(client, ["tag:content", "q:settings:*", "auth"])
  let _ = query.fetch(client, posts_def, "a", fn(_) { Nil })
  let _ = query.fetch(client, settings_def, "theme", fn(_) { Nil })
  let _ = query.fetch(client, users_def, "u1", fn(_) { Nil })
  ffi.get_ref(post_fetches) |> should.equal(5)
  ffi.get_ref(settings_fetches) |> should.equal(3)
  ffi.get_ref(user_fetches) |> should.equal(4)

  // attach_to_mount_options composes query invalidation with existing on_invalidate hook
  let prev_keys = ffi.vec_new()
  let base_opts =
    renderer.default_mount_options()
    |> renderer.add_on_invalidate(fn(keys) {
      list.each(keys, fn(k) { ffi.vec_push(prev_keys, k) })
    })
  let wired_opts = query.attach_to_mount_options(base_opts, client)
  let assert Some(on_inv) = renderer.mount_on_invalidate(wired_opts)
  let theme_key = query.cache_key(settings_def, "theme")
  on_inv([theme_key])
  ffi.vec_to_list(prev_keys) |> should.equal([theme_key])
  let _ = query.fetch(client, settings_def, "theme", fn(_) { Nil })
  ffi.get_ref(settings_fetches) |> should.equal(4)
}

@target(javascript)
pub fn query_optimistic_updates_and_rollback_test() {
  let clock = ffi.new_ref(1000)
  let client = client_with_clock(fn() { ffi.get_ref(clock) })

  let todo_def =
    query.define(
      name: "todo",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        resolve(Ok("initial-server"))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(10_000)

  let _ = query.fetch(client, todo_def, "1", fn(_) { Nil })
  query.peek(client, todo_def, "1")
  |> should.equal(query.Success(
    value: "initial-server",
    waiting: False,
    updated_at: 1000,
  ))

  let updates = ffi.vec_new()
  let unsub =
    query.subscribe(client, todo_def, "1", fn(state) {
      ffi.vec_push(updates, state)
    })

  // set_data writes optimistically and notifies subscribers
  ffi.set_ref(clock, 1100)
  let snap1 = query.set_data(client, todo_def, "1", "optimistic-1")
  query.peek(client, todo_def, "1")
  |> should.equal(query.Success(
    value: "optimistic-1",
    waiting: False,
    updated_at: 1100,
  ))

  // update_data passes current Some(value) to updater
  ffi.set_ref(clock, 1200)
  let seen_prev = ffi.new_ref(None)
  let snap2 =
    query.update_data(client, todo_def, "1", fn(prev) {
      ffi.set_ref(seen_prev, prev)
      case prev {
        Some(v) -> v <> "+2"
        None -> "fallback"
      }
    })
  ffi.get_ref(seen_prev) |> should.equal(Some("optimistic-1"))
  query.peek(client, todo_def, "1")
  |> should.equal(query.Success(
    value: "optimistic-1+2",
    waiting: False,
    updated_at: 1200,
  ))

  // Rolling back snap2 restores optimistic-1; rolling back a second time is idempotent
  query.rollback(snap2)
  query.peek(client, todo_def, "1")
  |> should.equal(query.Success(
    value: "optimistic-1",
    waiting: False,
    updated_at: 1100,
  ))
  let count_after_first_rollback = ffi.vec_length(updates)
  query.rollback(snap2)
  ffi.vec_length(updates) |> should.equal(count_after_first_rollback)

  // Rolling back snap1 restores original server state & timestamp
  query.rollback(snap1)
  query.peek(client, todo_def, "1")
  |> should.equal(query.Success(
    value: "initial-server",
    waiting: False,
    updated_at: 1000,
  ))
  unsub()

  // update_data on an Initial key passes None, and rollback restores Initial
  let snap_new =
    query.update_data(client, todo_def, "unseen", fn(prev) {
      prev |> should.equal(None)
      "draft"
    })
  query.peek(client, todo_def, "unseen")
  |> should.equal(query.Success(
    value: "draft",
    waiting: False,
    updated_at: 1200,
  ))
  query.rollback(snap_new)
  query.peek(client, todo_def, "unseen") |> should.equal(query.Initial)

  // remove_data and clear
  query.size(client) |> should.equal(2)
  query.has_key(client, query.cache_key(todo_def, "1")) |> should.be_true
  query.remove_data(client, todo_def, "1")
  query.has_key(client, query.cache_key(todo_def, "1")) |> should.be_false
  query.clear(client)
  query.size(client) |> should.equal(0)
}

@target(javascript)
pub fn query_ssr_dehydrate_hydrate_and_redaction_test() {
  let server_clock = ffi.new_ref(2000)
  let server_client = client_with_clock(fn() { ffi.get_ref(server_clock) })

  let user_codec =
    codec.json(
      encode: fn(u: CachedUser) {
        json.string(int.to_string(u.id) <> "|" <> u.name)
      },
      decode: decode.then(decode.string, fn(s) {
        case string.split_once(s, "|") {
          Ok(#(id_str, name)) ->
            case int.parse(id_str) {
              Ok(id) -> decode.success(CachedUser(id: id, name: name))
              Error(_) -> decode.failure(CachedUser(0, ""), "valid user id")
            }
          Error(_) -> decode.failure(CachedUser(0, ""), "id|name")
        }
      }),
    )

  let user_fetches = ffi.new_ref(0)
  let user_def =
    query.define(
      name: "user",
      key_fn: fn(id: Int) { int.to_string(id) },
      fetch: fn(id, resolve) {
        ffi.set_ref(user_fetches, ffi.get_ref(user_fetches) + 1)
        resolve(Ok(CachedUser(id: id, name: "User" <> int.to_string(id))))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(30_000)

  let public_html_def =
    query.define(
      name: "banner",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        resolve(Ok("<script>alert(1)</script>"))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(30_000)

  let secret_def =
    query.define(
      name: "token",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        resolve(Ok("top-secret-jwt"))
        fn() { Nil }
      },
    )
    |> query.with_stale_ms(30_000)
    |> query.with_redacted(True)

  let loading_def =
    query.define(
      name: "pending",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, _resolve) { fn() { Nil } },
    )

  let failed_def =
    query.define(
      name: "broken",
      key_fn: fn(id: String) { id },
      fetch: fn(_id, resolve) {
        resolve(Error("500"))
        fn() { Nil }
      },
    )

  query.register_codec(server_client, user_def, user_codec)
  query.register_codec(server_client, public_html_def, codec.string())

  let _ = query.fetch(server_client, user_def, 7, fn(_) { Nil })
  let _ = query.fetch(server_client, public_html_def, "hero", fn(_) { Nil })
  let _ = query.fetch(server_client, secret_def, "session", fn(_) { Nil })
  let _ = query.fetch(server_client, loading_def, "slow", fn(_) { Nil })
  let _ = query.fetch(server_client, failed_def, "err", fn(_) { Nil })

  let dehydrated = query.dehydrate(server_client)
  // Redacted, loading, and failed keys must be omitted from dehydrated v2 JSON
  string.contains(dehydrated, "\"v\":2") |> should.be_true
  string.contains(dehydrated, "top-secret-jwt") |> should.be_false
  string.contains(dehydrated, "\"token\"") |> should.be_false
  string.contains(dehydrated, "\"pending\"") |> should.be_false
  string.contains(dehydrated, "\"broken\"") |> should.be_false
  string.contains(dehydrated, "[\"user\",\"7\"") |> should.be_true
  string.contains(dehydrated, "[\"banner\",\"hero\"") |> should.be_true

  // dehydrate_for_script escapes `<` to prevent script tag breakout
  let script_json = query.dehydrate_for_script(server_client)
  string.contains(script_json, "<script>") |> should.be_false
  string.contains(script_json, "\\u003cscript>") |> should.be_true

  // Hydrate into a fresh client before any QueryDef touches the entries
  let client_clock = ffi.new_ref(2500)
  let browser_client = client_with_clock(fn() { ffi.get_ref(client_clock) })
  query.register_codec(browser_client, user_def, user_codec)
  query.register_codec(browser_client, public_html_def, codec.string())

  query.hydrate(browser_client, dehydrated) |> should.equal(Ok(Nil))
  query.has_key(browser_client, query.cache_key(user_def, 7)) |> should.be_true
  query.has_key(browser_client, query.cache_key(public_html_def, "hero"))
  |> should.be_true
  query.has_key(browser_client, query.cache_key(secret_def, "session"))
  |> should.be_false
  query.size(browser_client) |> should.equal(2)

  // Lazy codec decode on first peek restores CachedUser losslessly
  query.peek(browser_client, user_def, 7)
  |> should.equal(query.Success(
    value: CachedUser(id: 7, name: "User7"),
    waiting: False,
    updated_at: 2000,
  ))

  // Fresh hydrated entry serves synchronously without calling def.fetch
  let before_fetch = ffi.get_ref(user_fetches)
  let hydrated_hit = ffi.new_ref(None)
  let _ =
    query.fetch(browser_client, user_def, 7, fn(res) {
      ffi.set_ref(hydrated_hit, Some(res))
    })
  ffi.get_ref(user_fetches) |> should.equal(before_fetch)
  ffi.get_ref(hydrated_hit)
  |> should.equal(Some(Ok(CachedUser(id: 7, name: "User7"))))

  query.peek(browser_client, public_html_def, "hero")
  |> should.equal(query.Success(
    value: "<script>alert(1)</script>",
    waiting: False,
    updated_at: 2000,
  ))

  // Malformed and legacy v1 payloads return Error
  query.hydrate(browser_client, "{}") |> should.be_error
  query.hydrate(browser_client, "not-json") |> should.be_error
  query.hydrate(browser_client, "[[\"only-one\"]]") |> should.be_error

  // Failed codec decode resets corrupted entry to Initial
  let bad_client = client_with_clock(fn() { 3000 })
  query.register_codec(bad_client, user_def, user_codec)
  query.hydrate(
    bad_client,
    "{\"v\":2,\"rows\":[[\"user\",\"99\",\"malformed-no-pipe\",2000]]}",
  )
  |> should.equal(Ok(Nil))
  query.peek(bad_client, user_def, 99) |> should.equal(query.Initial)
}

@target(javascript)
pub fn query_async_result_combinators_test() {
  query.is_initial(query.Initial) |> should.be_true
  query.is_loading(query.Loading) |> should.be_true
  query.is_waiting(query.Loading) |> should.be_true
  query.get_or_else(query.Initial, 42) |> should.equal(42)

  let ok_waiting = query.Success(value: 10, waiting: True, updated_at: 500)
  query.is_success(ok_waiting) |> should.be_true
  query.is_waiting(ok_waiting) |> should.be_true
  query.map(ok_waiting, fn(n) { n * 2 })
  |> should.equal(query.Success(value: 20, waiting: True, updated_at: 500))

  // flat_map propagates waiting flag from outer into inner Success/Failure
  query.flat_map(ok_waiting, fn(n) {
    query.Success(value: n + 5, waiting: False, updated_at: 600)
  })
  |> should.equal(query.Success(value: 15, waiting: True, updated_at: 600))

  let fail_with_prev =
    query.Failure(error: "err", waiting: False, previous: Some(10))
  query.is_failure(fail_with_prev) |> should.be_true
  query.map_error(fail_with_prev, string.uppercase)
  |> should.equal(query.Failure(
    error: "ERR",
    waiting: False,
    previous: Some(10),
  ))
  query.get_or_else(fail_with_prev, 0) |> should.equal(10)

  // all_results combines values in order, merges waiting and max updated_at
  query.all_results([])
  |> should.equal(query.Success(value: [], waiting: False, updated_at: 0))

  query.all_results([
    query.Success(value: "a", waiting: False, updated_at: 100),
    query.Success(value: "b", waiting: True, updated_at: 250),
  ])
  |> should.equal(query.Success(
    value: ["a", "b"],
    waiting: True,
    updated_at: 250,
  ))

  query.all_results([
    query.Success(value: "a", waiting: False, updated_at: 100),
    query.Loading,
    query.Initial,
  ])
  |> should.equal(query.Loading)

  query.all_results([
    query.Success(value: "a", waiting: False, updated_at: 100),
    query.Failure(error: "boom", waiting: False, previous: None),
    query.Loading,
  ])
  |> should.equal(query.Failure(error: "boom", waiting: False, previous: None))
}

// ============================================================================
// 2. lui/feature
// ============================================================================

@target(javascript)
pub fn feature_key_registry_and_merge_test() {
  let k1: feature.FeatureKey(String, Nil) = feature.define("Header")
  let k1_dup: feature.FeatureKey(String, Nil) = feature.define("Header")
  let k2: feature.FeatureKey(String, Nil) = feature.define("Footer")

  feature.name(k1) |> should.equal("Header")
  string.starts_with(feature.id(k1), "feature#") |> should.be_true
  string.ends_with(feature.id(k1), "/Header") |> should.be_true
  should.not_equal(feature.id(k1), feature.id(k1_dup))
  feature.name(k2) |> should.equal("Footer")
  string.starts_with(feature.id(k2), "feature#") |> should.be_true
  string.ends_with(feature.id(k2), "/Footer") |> should.be_true

  let make_label = fn(prefix: String) {
    component.new(
      name: prefix,
      init: fn(_props: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, label) {
        html.span([html.text(prefix <> ":" <> label)])
      },
    )
  }

  let empty_reg = feature.empty()
  feature.has(empty_reg, k1) |> should.be_false
  feature.has(feature.new(), k1) |> should.be_false

  let base =
    empty_reg
    |> feature.provide(k1, make_label("V1"))
    |> feature.provide(k2, make_label("FootV1"))

  let overlay =
    feature.empty()
    |> feature.provide(k1, make_label("V2"))

  let merged = feature.merge(base, overlay)
  feature.has(merged, k1) |> should.be_true
  feature.has(merged, k2) |> should.be_true

  // Verify overlay overrides k1 while base k2 remains intact
  let viewer =
    component.simple(
      name: "MergeViewer",
      init: fn() { step.stay(Nil) },
      update: fn(_m, _msg: Nil) { step.stay(Nil) },
      view: fn(_ctx, _m) {
        html.div([
          feature.render_from_registry(merged, k1, "h", "Top", None, fn() {
            html.text("missing-h")
          }),
          feature.render_from_registry(merged, k2, "f", "Bot", None, fn() {
            html.text("missing-f")
          }),
        ])
      },
    )

  let p = play.mount(viewer, Nil)
  play.text(p) |> should.equal("V2:TopFootV1:Bot")
  play.dispose(p)
}

@target(javascript)
pub fn feature_sync_provider_swap_and_events_test() {
  let action_key: feature.FeatureKey(String, String) =
    feature.define("ActionButton")
  let badge_key: feature.FeatureKey(String, Nil) = feature.define("Badge")

  let btn_v1 =
    component.new(
      name: "ActionButtonV1",
      init: fn(_label: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, label) {
        step.stay(Nil) |> step.emit("v1:" <> label)
      },
      view: fn(_ctx, _m, label) {
        html.button([html.text("V1[" <> label <> "]")])
        |> html.id("feat-btn")
        |> html.on_click(Nil)
      },
    )

  let btn_v2 =
    component.new(
      name: "ActionButtonV2",
      init: fn(_label: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, label) {
        step.stay(Nil) |> step.emit("v2:" <> label)
      },
      view: fn(_ctx, _m, label) {
        html.button([html.text("V2[" <> label <> "]")])
        |> html.id("feat-btn")
        |> html.on_click(Nil)
      },
    )

  let badge_impl =
    component.new(
      name: "BadgeImpl",
      init: fn(_p: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, txt) { html.span([html.text("BADGE:" <> txt)]) },
    )

  let consumer =
    component.logic(
      name: "FeatureConsumer",
      init: fn(_p: Nil) { step.stay([]) },
      update: fn(_ctx, log, msg: FeatureHostMsg) {
        let GotFeatureEvent(ev) = msg
        step.stay(list.append(log, [ev]))
      },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, log, _p) {
      html.div([
        feature.render(
          ctx,
          action_key,
          "act",
          "Save",
          fn(ev) { Some(GotFeatureEvent(ev)) },
          fn() { html.text("no-btn") },
        ),
        feature.render_plain(ctx, badge_key, "bdg", "Pro", fn() {
          html.text("no-badge")
        }),
        html.span([html.text("|" <> string.join(log, ","))])
          |> html.id("ev-log"),
      ])
    })

  let root =
    component.new(
      name: "ProviderHost",
      init: fn(_reg: feature.FeatureRegistry) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _reg) { step.stay(Nil) },
      view: fn(_ctx, _m, reg) {
        component.child_with(
          feature.provider(),
          reg,
          component.child_options("fp")
            |> component.with_slots([
              #("default", component.child_plain(consumer, "c", Nil)),
            ]),
        )
      },
    )

  let reg_v1 =
    feature.empty()
    |> feature.provide(action_key, btn_v1)
    |> feature.provide(badge_key, badge_impl)

  let reg_v2 =
    feature.empty()
    |> feature.provide(action_key, btn_v2)
    |> feature.provide(badge_key, badge_impl)

  let p1 = play.mount(root, reg_v1)
  play.text(p1) |> should.equal("V1[Save]BADGE:Pro|")

  let assert Ok(True) = play.click_by_id(p1, "feat-btn")
  play.text(p1) |> should.equal("V1[Save]BADGE:Pro|v1:Save")
  play.dispose(p1)

  // Mounting the exact same consumer with swapped registry reg_v2 injects V2
  let p2 = play.mount(root, reg_v2)
  play.text(p2) |> should.equal("V2[Save]BADGE:Pro|")

  let assert Ok(True) = play.click_by_id(p2, "feat-btn")
  play.text(p2) |> should.equal("V2[Save]BADGE:Pro|v2:Save")
  play.dispose(p2)

  // Live dynamic swap via with_dynamic_features when host props update
  let dyn_consumer =
    component.logic(
      name: "DynConsumer",
      init: fn(_label: String) { step.stay([]) },
      update: fn(_ctx, log, msg: FeatureHostMsg) {
        let GotFeatureEvent(ev) = msg
        step.stay(list.append(log, [ev]))
      },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, log, label) {
      html.div([
        feature.render(
          ctx,
          action_key,
          "act-" <> label,
          label,
          fn(ev) { Some(GotFeatureEvent(ev)) },
          fn() { html.text("no-btn") },
        ),
        html.span([html.text("|" <> string.join(log, ","))]),
      ])
    })

  let dyn_host =
    component.logic(
      name: "DynamicHost",
      init: fn(_p: #(Bool, String)) { step.stay(Nil) },
      update: fn(_ctx, _m, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.with_dynamic_features(fn(_m, props) {
      case props.0 {
        False -> reg_v1
        True -> reg_v2
      }
    })
    |> component.with_view(fn(_ctx, _m, props) {
      component.child_plain(dyn_consumer, "c", props.1)
    })

  let p3 = play.mount(dyn_host, #(False, "Save"))
  play.text(p3) |> should.equal("V1[Save]|")
  let assert Ok(True) = play.click_by_id(p3, "feat-btn")
  play.text(p3) |> should.equal("V1[Save]|v1:Save")

  play.set_props(p3, #(True, "Publish"))
  play.text(p3) |> should.equal("V2[Publish]|v1:Save")
  let assert Ok(True) = play.click_by_id(p3, "feat-btn")
  play.text(p3) |> should.equal("V2[Publish]|v1:Save,v2:Publish")
  play.dispose(p3)
}

@target(javascript)
pub fn feature_async_provider_loading_resolve_and_failure_test() {
  let async_ok_key: feature.FeatureKey(String, Nil) =
    feature.define("AsyncChart")
  let async_fail_key: feature.FeatureKey(String, Nil) =
    feature.define("BrokenPanel")

  let ok_resolver: ffi.Ref(
    Option(fn(component.Component(String, Nil, Nil, Nil)) -> Nil),
  ) = ffi.new_ref(None)
  let fail_rejecter: ffi.Ref(Option(fn(String) -> Nil)) = ffi.new_ref(None)

  let loaded_chart =
    component.new(
      name: "RealChart",
      init: fn(_p: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, title) { html.div([html.text("CHART:" <> title)]) },
    )

  let lazy_failing =
    component.lazy_load("BrokenPanel", fn(_on_ok, on_err) {
      ffi.set_ref(fail_rejecter, Some(on_err))
    })

  let registry =
    feature.empty()
    |> feature.provide_async(async_ok_key, fn(on_ok, _on_err) {
      ffi.set_ref(ok_resolver, Some(on_ok))
    })
    |> feature.provide_lazy(async_fail_key, lazy_failing)

  feature.has(registry, async_ok_key) |> should.be_true
  feature.has(registry, async_fail_key) |> should.be_true

  // Preloading starts the loader eagerly
  feature.preload(registry, async_fail_key)
  let assert Some(reject_panel) = ffi.get_ref(fail_rejecter)

  let consumer =
    component.logic(
      name: "AsyncConsumer",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, _m, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _m, _p) {
      html.div([
        feature.render_with(
          ctx,
          async_ok_key,
          "Revenue",
          component.child_options("chart")
            |> component.with_fallback(fn(err) {
              html.text("CHART_ERR:" <> err)
            })
            |> component.with_loading(fn() { html.text("CHART_LOADING") }),
        ),
        html.text("|"),
        feature.render_with(
          ctx,
          async_fail_key,
          "Alerts",
          component.child_options("panel")
            |> component.with_fallback(fn(err) {
              html.text("PANEL_ERR:" <> err)
            })
            |> component.with_loading(fn() { html.text("PANEL_LOADING") }),
        ),
      ])
    })

  let host =
    component.logic(
      name: "AsyncHost",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, _m, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.with_features(registry)
    |> component.with_view(fn(_ctx, _m, _p) {
      component.child_plain(consumer, "c", Nil)
    })

  let p = play.mount(host, Nil)
  // Both async features render their loading views while pending
  play.text(p) |> should.equal("CHART_LOADING|PANEL_LOADING")

  // Resolve the first async provider and reject the second
  let assert Some(resolve_chart) = ffi.get_ref(ok_resolver)
  resolve_chart(loaded_chart)
  reject_panel("chunk-404")
  play.flush(p)

  play.text(p) |> should.equal("CHART:Revenue|PANEL_ERR:chunk-404")
  play.dispose(p)
}

@target(javascript)
pub fn feature_missing_key_and_no_provider_fallback_test() {
  let present_key: feature.FeatureKey(String, Nil) = feature.define("Present")
  let missing_key: feature.FeatureKey(String, Nil) = feature.define("Missing")

  let present_comp =
    component.new(
      name: "PresentComp",
      init: fn(_p: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, label) { html.span([html.text("OK:" <> label)]) },
    )

  let partial_registry =
    feature.empty()
    |> feature.provide(present_key, present_comp)

  let consumer =
    component.logic(
      name: "FallbackConsumer",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, _m, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.reads_features
    |> component.with_view(fn(ctx, _m, _p) {
      html.div([
        feature.render_plain(ctx, present_key, "p", "Hi", fn() {
          html.text("FALLBACK_PRESENT")
        }),
        html.text("/"),
        feature.render_plain(ctx, missing_key, "m", "Hi", fn() {
          html.text("FALLBACK_MISSING")
        }),
      ])
    })

  // 1. Registry provided by ancestor, missing_key is absent -> present renders, missing falls back
  let with_partial =
    component.logic(
      name: "PartialHost",
      init: fn(_: Nil) { step.stay(Nil) },
      update: fn(_ctx, _m, _msg: Nil) { step.stay(Nil) },
    )
    |> feature.with_features(partial_registry)
    |> component.with_view(fn(_ctx, _m, _p) {
      component.child_plain(consumer, "c", Nil)
    })
  let p1 = play.mount(with_partial, Nil)
  play.text(p1) |> should.equal("OK:Hi/FALLBACK_MISSING")
  play.dispose(p1)

  // 2. No feature provider ancestor at all -> both render fallback
  let p2 = play.mount(consumer, Nil)
  play.text(p2) |> should.equal("FALLBACK_PRESENT/FALLBACK_MISSING")
  play.dispose(p2)

  // 3. Direct render_from_registry with missing key renders fallback
  let direct =
    component.simple(
      name: "DirectConsumer",
      init: fn() { step.stay(Nil) },
      update: fn(_m, _msg: Nil) { step.stay(Nil) },
      view: fn(_ctx, _m) {
        feature.render_from_registry(
          partial_registry,
          missing_key,
          "dm",
          "X",
          None,
          fn() { html.text("DIRECT_FALLBACK") },
        )
      },
    )
  let p3 = play.mount(direct, Nil)
  play.text(p3) |> should.equal("DIRECT_FALLBACK")
  play.dispose(p3)
}

@target(javascript)
pub fn feature_mount_options_provide_and_missing_fallback_test() {
  let widget_key: feature.FeatureKey(String, Nil) =
    feature.define("MountWidget")

  let widget_v1 =
    component.new(
      name: "WidgetV1",
      init: fn(_p: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, label) { html.span([html.text("M1:" <> label)]) },
    )

  let widget_v2 =
    component.new(
      name: "WidgetV2",
      init: fn(_p: String) { step.stay(Nil) },
      update: fn(_m, _msg: Nil, _p) { step.stay(Nil) },
      view: fn(_ctx, _m, label) { html.span([html.text("M2:" <> label)]) },
    )

  let host =
    component.simple(
      name: "MountFeatureHost",
      init: fn() { step.stay(Nil) },
      update: fn(_m, _msg: Nil) { step.stay(Nil) },
      view: fn(_ctx, _m) {
        feature.render_mounted_feature(
          widget_key,
          "mw",
          "Go",
          fn(_) { None },
          fn() { html.text("LOADING") },
          fn(err) { html.text("ERR:" <> err) },
        )
      },
    )

  // Provided via MountOptions (second provide_in_mount_options overrides first)
  let opts =
    renderer.default_mount_options()
    |> feature.provide_in_mount_options(widget_key, widget_v1)
    |> feature.provide_in_mount_options(widget_key, widget_v2)

  let p1 = play.mount_with(host, Nil, opts)
  play.text(p1) |> should.equal("M2:Go")
  play.dispose(p1)

  // Missing in MountOptions -> invokes error fallback with missing feature ID
  let p2 = play.mount_with(host, Nil, renderer.default_mount_options())
  play.text(p2)
  |> should.equal("ERR:Missing feature: " <> feature.id(widget_key))
  play.dispose(p2)
}

// ============================================================================
// 3. lui/route & lui/router
// ============================================================================

@target(javascript)
fn build_app_routes() -> route.Route(AppRoute) {
  let org_subroutes =
    route.one_of([
      route.seq_right(
        route.lit("repos"),
        route.seq_left(route.int_param("repo_id"), route.lit("issues")),
      )
        |> route.map(decode: fn(repo_id) { Ok(repo_id) }, encode: fn(res) {
          case res {
            Ok(repo_id) -> Some(repo_id)
            Error(_) -> None
          }
        }),
      route.map_exact(route.lit("settings"), Error(Nil)),
    ])

  let org_route =
    route.seq_right(
      route.lit("orgs"),
      route.seq(route.param("org"), org_subroutes),
    )
    |> route.map(
      decode: fn(pair) {
        let #(org, sub) = pair
        case sub {
          Ok(repo_id) -> OrgRepoIssues(org: org, repo_id: repo_id)
          Error(_) -> OrgSettings(org: org)
        }
      },
      encode: fn(rt) {
        case rt {
          OrgRepoIssues(org, repo_id) -> Some(#(org, Ok(repo_id)))
          OrgSettings(org) -> Some(#(org, Error(Nil)))
          _ -> None
        }
      },
    )

  let search_route =
    route.lit("search")
    |> route.with_query_only(route.query_string("q"))
    |> route.with_query(route.query_string_or("sort", "relevance"))
    |> route.with_query(route.query_int_or("page", 1))
    |> route.with_query(route.query_bool("archived"))
    |> route.with_query(route.query_list("tag"))
    |> route.map(
      decode: fn(nested) {
        let #(#(#(#(term, sort), page), archived), tags) = nested
        SearchPage(
          term: term,
          sort: sort,
          page: page,
          archived: archived,
          tags: tags,
        )
      },
      encode: fn(rt) {
        case rt {
          SearchPage(term, sort, page, archived, tags) ->
            Some(#(#(#(#(term, sort), page), archived), tags))
          _ -> None
        }
      },
    )

  route.one_of([
    route.map_exact(route.root(), Home),
    route.map_exact(route.lit("about"), About),
    route.slash_int(route.lit("users"), "id")
      |> route.map(decode: UserDetail, encode: fn(rt) {
        case rt {
          UserDetail(id) -> Some(id)
          _ -> None
        }
      }),
    org_route,
    search_route,
    route.slash_rest(route.lit("docs"))
      |> route.map(decode: DocsCatchAll, encode: fn(rt) {
        case rt {
          DocsCatchAll(segs) -> Some(segs)
          _ -> None
        }
      }),
  ])
}

@target(javascript)
pub fn route_bidirectional_root_literals_and_params_test() {
  // Root route
  let root_rt = route.root()
  route.parse_url(root_rt, "/") |> should.equal(Some(Nil))
  route.print_url(root_rt, Nil) |> should.equal(Ok("/"))
  route.parse_url(root_rt, "/extra") |> should.equal(None)

  // Multi-segment literal
  let docs_rt = route.lit("docs/getting-started")
  route.parse_url(docs_rt, "/docs/getting-started") |> should.equal(Some(Nil))
  route.print_url(docs_rt, Nil) |> should.equal(Ok("/docs/getting-started"))
  route.parse_url(docs_rt, "/docs/other") |> should.equal(None)

  // String param with percent-encoding round-trip
  let tag_rt = route.slash_param(route.lit("tags"), "slug")
  let assert Ok(printed_tag) = route.print_url(tag_rt, "hello world/v2")
  printed_tag |> should.equal("/tags/hello%20world%2Fv2")
  route.parse_url(tag_rt, printed_tag) |> should.equal(Some("hello world/v2"))

  // Int param accepts integers and rejects non-integers
  let user_rt = route.slash_int(route.lit("users"), "id")
  route.parse_url(user_rt, "/users/42") |> should.equal(Some(42))
  route.print_url(user_rt, 42) |> should.equal(Ok("/users/42"))
  route.parse_url(user_rt, "/users/-7") |> should.equal(Some(-7))
  route.parse_url(user_rt, "/users/abc") |> should.equal(None)
  route.parse_url(user_rt, "/users/42/extra") |> should.equal(None)

  // try_map enforces custom validation during decode
  let positive_id =
    route.slash_int(route.lit("orders"), "id")
    |> route.try_map(
      decode: fn(n) {
        case n > 0 {
          True -> Ok(n)
          False -> Error(Nil)
        }
      },
      encode: fn(n) { Some(n) },
    )
  route.parse_url(positive_id, "/orders/5") |> should.equal(Some(5))
  route.parse_url(positive_id, "/orders/0") |> should.equal(None)

  // rest_string captures and prints multi-segment tail
  let files_rt = route.seq_right(route.lit("files"), route.rest_string())
  route.parse_url(files_rt, "/files/a/b/c.txt")
  |> should.equal(Some("a/b/c.txt"))
  route.print_url(files_rt, "a/b/c.txt")
  |> should.equal(Ok("/files/a/b/c.txt"))
}

@target(javascript)
pub fn route_nested_routes_and_one_of_test() {
  let routes = build_app_routes()

  let cases = [
    #(Home, "/"),
    #(About, "/about"),
    #(UserDetail(99), "/users/99"),
    #(OrgRepoIssues("acme", 17), "/orgs/acme/repos/17/issues"),
    #(OrgSettings("acme"), "/orgs/acme/settings"),
    #(DocsCatchAll(["guide", "routing"]), "/docs/guide/routing"),
  ]

  list.each(cases, fn(pair) {
    let #(expected_route, expected_url) = pair
    route.print_url(routes, expected_route) |> should.equal(Ok(expected_url))
    router.link_href(routes, expected_route) |> should.equal(Ok(expected_url))
    route.parse_url(routes, expected_url) |> should.equal(Some(expected_route))
  })

  // Unmatched nested paths return None
  route.parse_url(routes, "/orgs/acme/unknown") |> should.equal(None)
  route.parse_url(routes, "/orgs/acme/repos/not-a-number/issues")
  |> should.equal(None)
  route.parse_url(routes, "/missing") |> should.equal(None)

  // print_path strips query parameters for path identity comparison
  let search =
    SearchPage(
      term: Some("gleam"),
      sort: "newest",
      page: 2,
      archived: True,
      tags: ["ui", "ssr"],
    )
  route.print_path(routes, search) |> should.equal(Ok("/search"))
}

@target(javascript)
pub fn route_search_params_roundtrip_and_invalid_search_test() {
  let routes = build_app_routes()

  // Default values are omitted when printing
  let default_search =
    SearchPage(
      term: None,
      sort: "relevance",
      page: 1,
      archived: False,
      tags: [],
    )
  route.print_url(routes, default_search) |> should.equal(Ok("/search"))
  route.parse_url(routes, "/search") |> should.equal(Some(default_search))

  // Non-default values and repeated list keys round-trip cleanly
  let full_search =
    SearchPage(
      term: Some("virtual list"),
      sort: "stars",
      page: 3,
      archived: True,
      tags: ["gleam", "lui"],
    )
  let assert Ok(printed) = route.print_url(routes, full_search)
  printed
  |> should.equal(
    "/search?q=virtual+list&sort=stars&page=3&archived=true&tag=gleam&tag=lui",
  )
  route.parse_url(routes, printed) |> should.equal(Some(full_search))

  // Invalid typed query params fall back to defaults and report keys in invalid_search
  let assert Some(resolved) =
    route.resolve(routes, "/search?page=abc&archived=maybe&q=ok")
  resolved.route
  |> should.equal(
    SearchPage(
      term: Some("ok"),
      sort: "relevance",
      page: 1,
      archived: False,
      tags: [],
    ),
  )
  resolved.invalid_search |> should.equal(["page", "archived"])
  resolved.not_found |> should.be_false

  // query_required_string fails the route match when missing
  let required_q =
    route.lit("oauth")
    |> route.with_query_only(route.query_required_string("code"))
  route.parse_url(required_q, "/oauth") |> should.equal(None)
  route.parse_url(required_q, "/oauth?code=xyz") |> should.equal(Some("xyz"))
  route.print_url(required_q, "xyz") |> should.equal(Ok("/oauth?code=xyz"))

  // query_int returns Some(Int) on valid, None + invalid_search on invalid
  let opt_int_rt =
    route.lit("feed") |> route.with_query_only(route.query_int("cursor"))
  route.parse_url(opt_int_rt, "/feed?cursor=42") |> should.equal(Some(Some(42)))
  let assert Some(bad_cursor) = route.resolve(opt_int_rt, "/feed?cursor=nope")
  bad_cursor.route |> should.equal(None)
  bad_cursor.invalid_search |> should.equal(["cursor"])

  // Custom with_search decoder/encoder
  let custom_rt =
    route.lit("filter")
    |> route.with_search(
      decode: fn(q) {
        case dict.get(q, "min") {
          Ok([raw, ..]) ->
            case int.parse(raw) {
              Ok(n) -> Ok(#(n, []))
              Error(_) -> Ok(#(0, ["min"]))
            }
          _ -> Ok(#(0, []))
        }
      },
      encode: fn(n) {
        case n > 0 {
          True -> [#("min", int.to_string(n))]
          False -> []
        }
      },
    )
  route.parse_url(custom_rt, "/filter?min=12") |> should.equal(Some(#(Nil, 12)))
  route.print_url(custom_rt, #(Nil, 12)) |> should.equal(Ok("/filter?min=12"))
}

@target(javascript)
pub fn route_404_errors_table_ranking_redirects_and_base_test() {
  // 1. Malformed percent-encoding rejected strictly
  let param_rt = route.slash_param(route.lit("p"), "name")
  route.resolve(param_rt, "/p/%ZZ") |> should.equal(None)

  // 2. Trailing slash sets redirected: True; as_catch_all sets not_found: True
  let with_404 =
    route.one_of([
      route.map_exact(route.lit("about"), About),
      route.rest_string()
        |> route.map(decode: NotFound, encode: fn(rt) {
          case rt {
            NotFound(raw) -> Some(raw)
            _ -> None
          }
        })
        |> route.as_catch_all,
    ])

  let assert Some(trailing_res) = route.resolve(with_404, "/about/")
  trailing_res.route |> should.equal(About)
  trailing_res.redirected |> should.be_true
  trailing_res.not_found |> should.be_false

  let assert Some(nf_res) = route.resolve(with_404, "/does/not/exist")
  nf_res.route |> should.equal(NotFound("does/not/exist"))
  nf_res.not_found |> should.be_true

  // 3. route.table ranks static > :param > * regardless of declaration order, plus redirects
  let tbl =
    route.table(
      [
        route.entry(
          "not_found",
          "/*",
          fn(params, _q) {
            Ok(#(NotFound(dict.get(params, "*") |> result_or("")), []))
          },
          fn(rt) {
            case rt {
              NotFound(raw) -> Some(#(dict.from_list([#("*", raw)]), []))
              _ -> None
            }
          },
        ),
        route.entry(
          "user",
          "/users/:id",
          fn(params, _q) {
            case dict.get(params, "id") {
              Ok(raw) ->
                case int.parse(raw) {
                  Ok(id) -> Ok(#(UserDetail(id), []))
                  Error(_) -> Error(Nil)
                }
              Error(_) -> Error(Nil)
            }
          },
          fn(rt) {
            case rt {
              UserDetail(id) ->
                Some(#(dict.from_list([#("id", int.to_string(id))]), []))
              _ -> None
            }
          },
        ),
        route.entry(
          "about",
          "/users/about",
          fn(_p, _q) { Ok(#(About, [])) },
          fn(rt) {
            case rt {
              About -> Some(#(dict.new(), []))
              _ -> None
            }
          },
        ),
      ],
      [
        route.redirect("/old-about", fn(_p, _q) { Some(About) }),
      ],
    )

  // Static "/users/about" wins over "/users/:id" and "/*"
  let assert Some(static_win) = route.resolve(tbl, "/users/about")
  static_win.route |> should.equal(About)
  static_win.not_found |> should.be_false

  let assert Some(param_win) = route.resolve(tbl, "/users/12")
  param_win.route |> should.equal(UserDetail(12))

  // Non-int falls through "/users/:id" to catch-all "/*" with not_found: True
  let assert Some(fallback_404) = route.resolve(tbl, "/users/nope")
  fallback_404.route |> should.equal(NotFound("users/nope"))
  fallback_404.not_found |> should.be_true

  // Redirect entry matches with redirected: True and does not interfere with print
  let assert Some(redir) = route.resolve(tbl, "/old-about")
  redir.route |> should.equal(About)
  redir.redirected |> should.be_true
  route.print_url(tbl, About) |> should.equal(Ok("/users/about"))

  // 4. Base path prefix and hash mode
  let prefixed = build_app_routes() |> route.set_base("/app/")
  route.base(prefixed) |> should.equal("/app")
  route.print_url(prefixed, UserDetail(5)) |> should.equal(Ok("/app/users/5"))
  route.parse_url(prefixed, "/app/users/5") |> should.equal(Some(UserDetail(5)))
  route.parse_url(prefixed, "/other/users/5") |> should.equal(None)

  let assert Some(bare_base) = route.resolve(prefixed, "/app")
  bare_base.route |> should.equal(Home)
  bare_base.redirected |> should.be_true

  let hashed = build_app_routes() |> route.set_base("#")
  route.print_url(hashed, About) |> should.equal(Ok("#/about"))
  route.parse_url(hashed, "#/about") |> should.equal(Some(About))
}

@target(javascript)
pub fn router_navigation_history_fallback_patch_search_and_blockers_test() {
  let routes = build_app_routes()
  let tr = router.new_test_router(routes, "/no-such-page", NotFound("404"))
  let r = tr.router

  // Unmatched initial URL falls back to fallback route
  router.test_current(tr).route |> should.equal(NotFound("404"))
  router.test_current(tr).action |> should.equal(router.NavInitial)

  let listener_log = ffi.vec_new()
  let unlisten =
    router.listen(r, fn(loc) { ffi.vec_push(listener_log, loc.url) })

  // Push, replace, back, forward, go
  router.push(r, Home) |> should.equal(Ok(router.Navigated))
  router.push(r, UserDetail(10)) |> should.equal(Ok(router.Navigated))
  router.replace(r, UserDetail(20)) |> should.equal(Ok(router.Navigated))

  router.test_history(tr) |> should.equal(["/no-such-page", "/", "/users/20"])
  router.test_index(tr) |> should.equal(2)
  router.current(r).route |> should.equal(UserDetail(20))

  router.back(r) |> should.equal(Ok(router.Navigated))
  router.current(r).route |> should.equal(Home)
  router.current(r).action |> should.equal(router.NavPop)
  router.test_index(tr) |> should.equal(1)

  router.forward(r) |> should.equal(Ok(router.Navigated))
  router.current(r).route |> should.equal(UserDetail(20))

  router.go(r, -2) |> should.equal(Ok(router.Navigated))
  router.current(r).route |> should.equal(NotFound("404"))
  router.test_index(tr) |> should.equal(0)

  // push_href with hash + patch_search preserves hash and validates path match
  router.push_href(r, "/search?q=gleam#results")
  |> should.equal(Ok(router.Navigated))
  router.current(r).hash |> should.equal("#results")

  let updated_search =
    SearchPage(
      term: Some("gleam"),
      sort: "stars",
      page: 2,
      archived: False,
      tags: [],
    )
  router.patch_search(r, updated_search, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchNavigated))
  router.current(r).route |> should.equal(updated_search)
  router.current(r).hash |> should.equal("#results")

  // patch_search returns PatchStale when path differs
  router.patch_search(r, About, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchStale))

  // Blockers intercept navigation (newest blocker notified), allow patch_search, and retry after unblock
  let attempts_1 = ffi.vec_new()
  let attempts_2 = ffi.vec_new()
  let unblock_1 =
    router.block(r, "form-dirty", fn(att) { ffi.vec_push(attempts_1, att) })
  let unblock_2 =
    router.block(r, "modal-open", fn(att) { ffi.vec_push(attempts_2, att) })

  router.is_blocked(r) |> should.be_true
  router.block_keys(r) |> should.equal(["modal-open", "form-dirty"])

  router.push(r, About) |> should.equal(Ok(router.Blocked))
  router.current(r).route |> should.equal(updated_search)
  ffi.vec_length(attempts_1) |> should.equal(0)
  let assert [blocked_attempt] = ffi.vec_to_list(attempts_2)
  blocked_attempt
  |> should.equal(router.AttemptNavigate("/about", router.PushEntry))

  // patch_search bypasses blockers
  let updated_search_2 = SearchPage(..updated_search, page: 3)
  router.patch_search(r, updated_search_2, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchNavigated))

  // Unblock both and retry the captured attempt
  unblock_2()
  unblock_1()
  router.is_blocked(r) |> should.be_false
  router.retry(r, blocked_attempt) |> should.equal(Ok(router.Navigated))
  router.current(r).route |> should.equal(About)

  // Simulate external pop to unknown URL -> falls back to fallback route
  router.test_pop_url(tr, "/totally-unknown")
  router.current(r).route |> should.equal(NotFound("404"))

  unlisten()
  { ffi.vec_length(listener_log) > 0 } |> should.be_true

  // Disposed router blocks further navigation
  router.dispose(r)
  router.push(r, Home) |> should.equal(Ok(router.Blocked))
  router.patch_search(r, Home, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchBlocked))

  // Static router never mutates history
  let static_r = router.static(routes, "/about", NotFound("404"))
  router.current(static_r).route |> should.equal(About)
  router.push(static_r, Home) |> should.equal(Ok(router.Blocked))
  router.patch_search(static_r, About, router.ReplaceEntry)
  |> should.equal(Ok(router.PatchBlocked))
}

@target(javascript)
fn build_stack_routes() -> route.Route(StackRoute) {
  route.one_of([
    route.map_exact(route.root(), StackHome),
    route.lit("items")
      |> route.with_query_only(route.query_string_or("filter", "all"))
      |> route.map(decode: StackItems, encode: fn(rt) {
        case rt {
          StackItems(f) -> Some(f)
          _ -> None
        }
      }),
    route.slash_int(route.lit("items"), "id")
      |> route.map(decode: StackItem, encode: fn(rt) {
        case rt {
          StackItem(id) -> Some(id)
          _ -> None
        }
      }),
  ])
}

@target(javascript)
pub fn route_stack_pure_navigation_test() {
  let routes = build_stack_routes()

  let s0 = router.stack_init(StackHome)
  router.stack_depth(s0) |> should.equal(1)
  let assert Some(top0) = router.stack_top(s0)
  top0 |> should.equal(router.StackEntry(id: 0, route: StackHome))
  router.stack_contains_id(s0, 0) |> should.be_true
  router.stack_contains_id(s0, 1) |> should.be_false

  // stack_pop never pops below depth 1
  router.stack_depth(router.stack_pop(s0)) |> should.equal(1)

  // stack_push increments ID monotonically
  let s1 = router.stack_push(s0, StackItems("all"))
  router.stack_depth(s1) |> should.equal(2)
  let assert Some(top1) = router.stack_top(s1)
  top1 |> should.equal(router.StackEntry(id: 1, route: StackItems("all")))

  // stack_replace on same path (query-only change) preserves entry ID
  let s2 = router.stack_replace(s1, routes, StackItems("active"))
  router.stack_depth(s2) |> should.equal(2)
  let assert Some(top2) = router.stack_top(s2)
  top2 |> should.equal(router.StackEntry(id: 1, route: StackItems("active")))

  // stack_replace on different path allocates a new ID
  let s3 = router.stack_replace(s2, routes, StackItem(7))
  router.stack_depth(s3) |> should.equal(2)
  let assert Some(top3) = router.stack_top(s3)
  top3 |> should.equal(router.StackEntry(id: 2, route: StackItem(7)))

  // stack_pop returns to previous entry
  let s4 = router.stack_pop(s3)
  router.stack_depth(s4) |> should.equal(1)
  router.stack_top(s4)
  |> should.equal(Some(router.StackEntry(id: 0, route: StackHome)))

  // stack_follow tracks a live memory router across push, replace, back, and truncate
  let r = router.memory(routes, "/", StackHome)
  let st0 = router.stack_init(router.current(r).route)

  let _ = router.push(r, StackItems("all"))
  let st1 = router.stack_follow(routes, st0, router.current(r))
  router.stack_depth(st1) |> should.equal(2)
  let assert Some(e_items) = router.stack_top(st1)
  e_items.id |> should.equal(1)

  // Query-only replace keeps the same stack entry ID
  let _ = router.replace(r, StackItems("archived"))
  let st2 = router.stack_follow(routes, st1, router.current(r))
  router.stack_depth(st2) |> should.equal(2)
  let assert Some(e_items_2) = router.stack_top(st2)
  e_items_2.id |> should.equal(1)
  e_items_2.route |> should.equal(StackItems("archived"))

  // Push detail screen -> depth 3
  let _ = router.push(r, StackItem(42))
  let st3 = router.stack_follow(routes, st2, router.current(r))
  router.stack_depth(st3) |> should.equal(3)
  router.stack_entries(st3)
  |> list.map(fn(e) { e.id })
  |> should.equal([0, 1, 2])

  // Back truncates popped upper entry (id 2 removed, id 1 back on top)
  let _ = router.back(r)
  let st4 = router.stack_follow(routes, st3, router.current(r))
  router.stack_depth(st4) |> should.equal(2)
  router.stack_contains_id(st4, 2) |> should.be_false
  let assert Some(e_back) = router.stack_top(st4)
  e_back.id |> should.equal(1)

  router.dispose(r)
}

@target(javascript)
pub fn route_stack_render_keep_alive_test() {
  let routes = build_stack_routes()
  let r = router.memory(routes, "/", StackHome)

  let counter_screen =
    component.new(
      name: "CounterScreen",
      init: fn(_title: String) { step.stay(0) },
      update: fn(count, msg: ScreenMsg, _title) {
        let IncScreen = msg
        step.stay(count + 1)
      },
      view: fn(_ctx, count, title) {
        html.div([
          html.span([html.text(title <> ":" <> int.to_string(count))])
            |> html.id("screen-label"),
          html.button([html.text("+")])
            |> html.id("screen-inc")
            |> html.on_click(IncScreen),
        ])
      },
    )

  let app =
    component.logic(
      name: "StackApp",
      init: fn(_p: Nil) {
        step.stay(router.stack_init(router.current(r).route))
      },
      update: fn(_ctx, stack, msg: StackMsg) {
        let LocationChanged(loc) = msg
        step.stay(router.stack_follow(routes, stack, loc))
      },
    )
    |> component.with_subscriptions(fn(_m, _p) {
      router.subscription(r, LocationChanged)
    })
    |> component.with_view(fn(_ctx, stack, _p) {
      router.render_stack(stack, fn(entry) {
        let title = case entry.route {
          StackHome -> "HOME"
          StackItems(f) -> "ITEMS(" <> f <> ")"
          StackItem(id) -> "ITEM(" <> int.to_string(id) <> ")"
        }
        component.child_plain(
          counter_screen,
          "s-" <> int.to_string(entry.id),
          title,
        )
      })
    })

  let p = play.mount(app, Nil)
  play.text(p) |> should.equal("HOME:0+")

  // Increment HOME screen local state to 2
  let assert Ok(True) = play.click_by_id(p, "screen-inc")
  let assert Ok(True) = play.click_by_id(p, "screen-inc")
  play.text(p) |> should.equal("HOME:2+")

  // Push ITEM(1) -> mounts fresh screen with count 0 while HOME stays parked
  router.push(r, StackItem(1)) |> should.equal(Ok(router.Navigated))
  play.flush(p)
  play.text(p) |> should.equal("ITEM(1):0+")

  let assert Ok(True) = play.click_by_id(p, "screen-inc")
  play.text(p) |> should.equal("ITEM(1):1+")

  // Back to HOME -> KeepAlive restores HOME with preserved count 2 and evicts ITEM(1)
  router.back(r) |> should.equal(Ok(router.Navigated))
  play.flush(p)
  play.text(p) |> should.equal("HOME:2+")

  // Pushing ITEM(1) again gets a new stack entry ID (fresh state at 0)
  router.push(r, StackItem(1)) |> should.equal(Ok(router.Navigated))
  play.flush(p)
  play.text(p) |> should.equal("ITEM(1):0+")

  play.dispose(p)
  router.dispose(r)
}

// ============================================================================
// 4. lui/validation
// ============================================================================

@target(javascript)
pub fn validation_field_validators_test() {
  // Core string & option & list rules
  validation.required("req")("   ") |> should.equal(Error(["req"]))
  validation.required("req")(" hi ") |> should.equal(Ok(" hi "))

  validation.required_option("missing")(None)
  |> should.equal(Error(["missing"]))
  validation.required_option("missing")(Some(7)) |> should.equal(Ok(7))

  validation.required_list("empty")([]) |> should.equal(Error(["empty"]))
  validation.required_list("empty")([1]) |> should.equal(Ok([1]))

  validation.min_length(3, "short")("ab") |> should.equal(Error(["short"]))
  validation.min_length(3, "short")("abc") |> should.equal(Ok("abc"))
  validation.max_length(3, "long")("abcd") |> should.equal(Error(["long"]))
  validation.max_length(3, "long")("abc") |> should.equal(Ok("abc"))

  validation.succeed()("any") |> should.equal(Ok("any"))
  validation.fail("nope")("any") |> should.equal(Error(["nope"]))
  validation.predicate(fn(n) { n % 2 == 0 }, "odd")(3)
  |> should.equal(Error(["odd"]))
  validation.predicate(fn(n) { n % 2 == 0 }, "odd")(4) |> should.equal(Ok(4))

  // Email validation
  let check_email = validation.email("bad-email")
  check_email("ada@example.com") |> should.equal(Ok("ada@example.com"))
  check_email("missing-at.com") |> should.equal(Error(["bad-email"]))
  check_email("a@b@c.com") |> should.equal(Error(["bad-email"]))
  check_email("a@b..com") |> should.equal(Error(["bad-email"]))
  check_email("a@.com") |> should.equal(Error(["bad-email"]))
  check_email("a@com.") |> should.equal(Error(["bad-email"]))
  check_email("a @example.com") |> should.equal(Error(["bad-email"]))

  // URL validation (with and without protocol requirement)
  let strict_url = validation.url(True, "bad-url")
  let loose_url = validation.url(False, "bad-url")
  strict_url("https://gleam.run/docs")
  |> should.equal(Ok("https://gleam.run/docs"))
  strict_url("http://localhost:3000")
  |> should.equal(Ok("http://localhost:3000"))
  strict_url("gleam.run") |> should.equal(Error(["bad-url"]))
  strict_url("https:///bad") |> should.equal(Error(["bad-url"]))
  loose_url("gleam.run") |> should.equal(Ok("gleam.run"))
  loose_url("not a url") |> should.equal(Error(["bad-url"]))
  loose_url(".leading.dot") |> should.equal(Error(["bad-url"]))

  // Substring, equality, enum, and collection rules
  validation.starts_with("pre_", "p")("pre_ok") |> should.equal(Ok("pre_ok"))
  validation.starts_with("pre_", "p")("nope") |> should.equal(Error(["p"]))
  validation.ends_with(".gleam", "e")("a.gleam") |> should.equal(Ok("a.gleam"))
  validation.ends_with(".gleam", "e")("a.js") |> should.equal(Error(["e"]))
  validation.includes("@", "i")("x@y") |> should.equal(Ok("x@y"))
  validation.includes("@", "i")("xy") |> should.equal(Error(["i"]))
  validation.equals("yes", "eq")("yes") |> should.equal(Ok("yes"))
  validation.equals("yes", "eq")("no") |> should.equal(Error(["eq"]))
  validation.one_of(["red", "blue"], "color")("blue")
  |> should.equal(Ok("blue"))
  validation.one_of(["red", "blue"], "color")("green")
  |> should.equal(Error(["color"]))
  validation.min_items(2, "few")([1]) |> should.equal(Error(["few"]))
  validation.max_items(2, "many")([1, 2, 3]) |> should.equal(Error(["many"]))

  // Numeric parsing & ranges + and_then + map + map_error + optional
  let age_validator =
    validation.parse_int("not-int")
    |> validation.and_then(validation.min_int(18, "too-young"))
    |> validation.and_then(validation.max_int(120, "too-old"))
    |> validation.map(fn(n) { n * 10 })
    |> validation.map_error(fn(e) { "age:" <> e })

  age_validator(" 25 ") |> should.equal(Ok(250))
  age_validator("abc") |> should.equal(Error(["age:not-int"]))
  age_validator("12") |> should.equal(Error(["age:too-young"]))
  age_validator("150") |> should.equal(Error(["age:too-old"]))

  validation.parse_float("bad-float")(" 3.5 ") |> should.equal(Ok(3.5))
  validation.parse_float("bad-float")("42") |> should.equal(Ok(42.0))
  validation.parse_float("bad-float")("nan")
  |> should.equal(Error(["bad-float"]))

  let opt_age = validation.optional(validation.parse_int("not-int"))
  opt_age("   ") |> should.equal(Ok(None))
  opt_age("42") |> should.equal(Ok(Some(42)))
  opt_age("xx") |> should.equal(Error(["not-int"]))
}

@target(javascript)
pub fn validation_combining_errors_and_modes_test() {
  let rules = [
    validation.min_length(6, "min-6"),
    validation.includes("!", "needs-bang"),
    validation.starts_with("A", "starts-A"),
  ]

  // all collects every failing error in order
  validation.all(rules)("bc")
  |> should.equal(Error(["min-6", "needs-bang", "starts-A"]))
  validation.all(rules)("Abcdef!") |> should.equal(Ok("Abcdef!"))

  // first_error stops at the first failing rule and threads transformed values
  validation.first_error(rules)("bc") |> should.equal(Error(["min-6"]))
  let threaded =
    validation.first_error([
      fn(s) { Ok(string.trim(s)) },
      validation.min_length(3, "short"),
      fn(s) { Ok(string.uppercase(s)) },
    ])
  threaded("  abc  ") |> should.equal(Ok("ABC"))
  threaded("  a  ") |> should.equal(Error(["short"]))

  // rules_with_mode dispatches between FirstError and AllErrors
  validation.rules_with_mode(validation.FirstError, rules)("bc")
  |> should.equal(Error(["min-6"]))
  validation.rules_with_mode(validation.AllErrors, rules)("bc")
  |> should.equal(Error(["min-6", "needs-bang", "starts-A"]))

  // combine2 precedence across Valid / Invalid / Validating / NotValidated
  validation.combine2(validation.Valid(2), validation.Valid(3), fn(a, b) {
    a + b
  })
  |> should.equal(validation.Valid(5))

  validation.combine2(
    validation.Invalid(["e1"]),
    validation.Invalid(["e2", "e3"]),
    fn(a, b) { #(a, b) },
  )
  |> should.equal(validation.Invalid(["e1", "e2", "e3"]))

  validation.combine2(
    validation.Invalid(["e1"]),
    validation.Validating(None),
    fn(a, b) { #(a, b) },
  )
  |> should.equal(validation.Invalid(["e1"]))

  validation.combine2(
    validation.NotValidated,
    validation.Invalid(["e2"]),
    fn(a, b) { #(a, b) },
  )
  |> should.equal(validation.Invalid(["e2"]))

  validation.combine2(
    validation.Validating(Some(Ok(1))),
    validation.Valid(2),
    fn(a, b) { a + b },
  )
  |> should.equal(validation.Validating(None))

  validation.combine2(
    validation.NotValidated,
    validation.Validating(None),
    fn(a, b) { #(a, b) },
  )
  |> should.equal(validation.Validating(None))

  validation.combine2(validation.Valid(1), validation.NotValidated, fn(a, b) {
    #(a, b)
  })
  |> should.equal(validation.NotValidated)

  // combine3 aggregates all three fields and combines errors across all invalid fields
  validation.combine3(
    validation.Valid("Ada"),
    validation.Valid(36),
    validation.Valid(True),
    fn(name, age, active) { #(name, age, active) },
  )
  |> should.equal(validation.Valid(#("Ada", 36, True)))

  validation.combine3(
    validation.Invalid(["name-err"]),
    validation.Valid(36),
    validation.Invalid(["active-err"]),
    fn(name, age, active) { #(name, age, active) },
  )
  |> should.equal(validation.Invalid(["name-err", "active-err"]))
}

@target(javascript)
pub fn validation_field_state_transitions_test() {
  // Start NotValidated
  let s0: validation.FieldState(String, String) = validation.NotValidated
  validation.is_not_validated(s0) |> should.be_true
  validation.is_validating(s0) |> should.be_false
  validation.is_valid(s0) |> should.be_false
  validation.is_invalid(s0) |> should.be_false
  validation.value(s0) |> should.equal(None)
  validation.errors(s0) |> should.equal([])
  validation.previous_result(s0) |> should.equal(None)

  // NotValidated -> Validating(None)
  let s1 = validation.begin_validating(s0)
  s1 |> should.equal(validation.Validating(None))
  validation.is_validating(s1) |> should.be_true

  // Validating(None) -> Valid("ada")
  let s2 = validation.resolve_validating("ada", [])
  s2 |> should.equal(validation.Valid("ada"))
  validation.is_valid(s2) |> should.be_true
  validation.value(s2) |> should.equal(Some("ada"))

  // Valid("ada") -> Validating(Some(Ok("ada"))) (and idempotent on repeated begin_validating)
  let s3 = validation.begin_validating(s2)
  s3 |> should.equal(validation.Validating(Some(Ok("ada"))))
  validation.previous_result(s3) |> should.equal(Some(Ok("ada")))
  validation.begin_validating(s3) |> should.equal(s3)

  // Validating -> Invalid(["taken", "reserved"])
  let s4 = validation.resolve_validating("ada", ["taken", "reserved"])
  s4 |> should.equal(validation.Invalid(["taken", "reserved"]))
  validation.is_invalid(s4) |> should.be_true
  validation.errors(s4) |> should.equal(["taken", "reserved"])

  // Invalid([e1, e2]) -> Validating(Some(Error(e1)))
  let s5 = validation.begin_validating(s4)
  s5 |> should.equal(validation.Validating(Some(Error("taken"))))
  validation.previous_result(s5) |> should.equal(Some(Error("taken")))

  // Invalid([]) -> Validating(None)
  validation.begin_validating(validation.Invalid([]))
  |> should.equal(validation.Validating(None))

  // validate_field and from_result
  validation.validate_field("ok", validation.required("req"))
  |> should.equal(validation.Valid("ok"))
  validation.validate_field("", validation.required("req"))
  |> should.equal(validation.Invalid(["req"]))
  validation.from_result(Ok(10)) |> should.equal(validation.Valid(10))
  validation.from_result(Error(["bad"]))
  |> should.equal(validation.Invalid(["bad"]))

  // map_state transforms Valid and Validating(Some(Ok(_)))
  validation.map_state(s3, string.uppercase)
  |> should.equal(validation.Validating(Some(Ok("ADA"))))
  validation.map_state(s5, string.uppercase)
  |> should.equal(validation.Validating(Some(Error("taken"))))

  // map_state_error transforms Invalid and Validating(Some(Error(_)))
  validation.map_state_error(s4, string.uppercase)
  |> should.equal(validation.Invalid(["TAKEN", "RESERVED"]))
  validation.map_state_error(s5, string.uppercase)
  |> should.equal(validation.Validating(Some(Error("TAKEN"))))

  // all_valid
  validation.all_valid([validation.Valid(1), validation.Valid(2)])
  |> should.be_true
  validation.all_valid([validation.Valid(1), validation.Validating(None)])
  |> should.be_false
}

@target(javascript)
pub fn validation_mode_masking_rejection_and_checklist_test() {
  let raw_err = validation.Invalid(["required"])
  let m0 = validation.initial_meta()
  let m_edited = validation.mark_edited(m0)
  let m_touched = validation.mark_touched(m0)
  let m_submitted = validation.mark_submitted(m0)

  // OnChange: hidden initially, shown once edited or submitted
  validation.should_show(validation.OnChange, m0) |> should.be_false
  validation.mask_field(raw_err, validation.OnChange, m0)
  |> should.equal(validation.NotValidated)
  validation.mask_field(raw_err, validation.OnChange, m_edited)
  |> should.equal(raw_err)
  validation.mask_field(raw_err, validation.OnChange, m_submitted)
  |> should.equal(raw_err)

  // OnBlur: hidden on edit alone, shown on touch or submit
  validation.mask_field(raw_err, validation.OnBlur, m_edited)
  |> should.equal(validation.NotValidated)
  validation.mask_field(raw_err, validation.OnBlur, m_touched)
  |> should.equal(raw_err)

  // OnSubmit: hidden on edit/touch, shown only on submit
  validation.mask_field(raw_err, validation.OnSubmit, m_touched)
  |> should.equal(validation.NotValidated)
  validation.mask_field(raw_err, validation.OnSubmit, m_submitted)
  |> should.equal(raw_err)

  // Server rejection overrides masking even when untouched/unsubmitted, cleared on edit or clear_rejected
  let m_rejected = validation.set_rejected(m0, ["email already exists"])
  validation.mask_field(
    validation.Valid("a@b.c"),
    validation.OnSubmit,
    m_rejected,
  )
  |> should.equal(validation.Invalid(["email already exists"]))

  let m_after_edit = validation.mark_edited(m_rejected)
  validation.mask_field(
    validation.Valid("a@b.c"),
    validation.OnChange,
    m_after_edit,
  )
  |> should.equal(validation.Valid("a@b.c"))

  let m_cleared = validation.clear_rejected(m_rejected)
  validation.mask_field(
    validation.Valid("a@b.c"),
    validation.OnSubmit,
    m_cleared,
  )
  |> should.equal(validation.NotValidated)

  // checklist & passes respect is_empty
  let pw_rules = [
    #(fn(s) { string.length(s) >= 8 }, "8+ chars"),
    #(fn(s) { string.contains(s, "!") }, "has !"),
  ]
  validation.checklist("", pw_rules, string.is_empty)
  |> should.equal([
    validation.CheckItem(message: "8+ chars", met: False),
    validation.CheckItem(message: "has !", met: False),
  ])
  validation.checklist("secret!!", pw_rules, string.is_empty)
  |> should.equal([
    validation.CheckItem(message: "8+ chars", met: True),
    validation.CheckItem(message: "has !", met: True),
  ])

  let pred_list = [
    fn(s) { string.length(s) >= 8 },
    fn(s) { string.contains(s, "!") },
  ]
  validation.passes("", pred_list, string.is_empty) |> should.be_false
  validation.passes("short!", pred_list, string.is_empty) |> should.be_false
  validation.passes("longenough!", pred_list, string.is_empty) |> should.be_true
}

// ============================================================================
// 5. lui/virtualizer
// ============================================================================

@target(javascript)
pub fn virtualizer_fixed_heights_and_grid_test() {
  let cfg =
    virtualizer.fixed(100, 40.0)
    |> virtualizer.with_overscan(0)

  virtualizer.row_count(cfg) |> should.equal(100)
  virtualizer.total_size(cfg) |> should.equal(4000.0)
  virtualizer.item_offset(cfg, 0) |> should.equal(0.0)
  virtualizer.item_offset(cfg, 10) |> should.equal(400.0)
  virtualizer.index_at_offset(cfg, 0.0) |> should.equal(0)
  virtualizer.index_at_offset(cfg, 415.0) |> should.equal(10)

  // Top of list (viewport 200 -> 5 items: 0..4)
  let top = virtualizer.visible_range(cfg, 0.0, 200.0)
  top.start_index |> should.equal(0)
  top.end_index |> should.equal(5)
  top.first_visible |> should.equal(0)
  top.last_visible |> should.equal(4)
  top.before_size |> should.equal(0.0)
  top.after_size |> should.equal(3800.0)
  top.at_start |> should.be_true
  top.at_end |> should.be_false
  list.length(top.items) |> should.equal(5)

  // Middle of list (scroll 400, viewport 200 -> items 10..14)
  let mid = virtualizer.visible_range(cfg, 400.0, 200.0)
  mid.start_index |> should.equal(10)
  mid.end_index |> should.equal(15)
  mid.before_size |> should.equal(400.0)
  mid.after_size |> should.equal(3400.0)
  mid.at_start |> should.be_false
  mid.at_end |> should.be_false
  let rendered_span =
    list.fold(mid.items, 0.0, fn(acc, item) { acc +. item.size })
  virtualizer.same(
    mid.before_size +. rendered_span +. mid.after_size,
    mid.total_size,
  )
  |> should.be_true

  // Bottom of list (scroll 3800, viewport 200 -> items 95..99)
  let bot = virtualizer.visible_range(cfg, 3800.0, 200.0)
  bot.start_index |> should.equal(95)
  bot.end_index |> should.equal(100)
  bot.at_start |> should.be_false
  bot.at_end |> should.be_true
  bot.after_size |> should.equal(0.0)

  // Padding + gap + multi-lane grid (10 items, 3 lanes -> 4 rows)
  let grid_cfg =
    virtualizer.grid(10, 50.0, 3, 10.0)
    |> virtualizer.with_padding(12.0, 18.0)
    |> virtualizer.with_overscan(0)

  virtualizer.row_count(grid_cfg) |> should.equal(4)
  // total = 12 + 4*50 + 3*10 + 18 = 260
  virtualizer.total_size(grid_cfg) |> should.equal(260.0)
  virtualizer.item_offset(grid_cfg, 0) |> should.equal(12.0)
  virtualizer.item_offset(grid_cfg, 3) |> should.equal(72.0)

  let g_range = virtualizer.visible_range(grid_cfg, 0.0, 100.0)
  // Row 0 [12..62] and Row 1 [72..122] overlap [0..100] -> indices 0..5
  g_range.start_index |> should.equal(0)
  g_range.end_index |> should.equal(6)
  let assert [i0, i1, i2, i3, ..] = g_range.items
  #(i0.index, i0.row, i0.lane, i0.start, i0.end)
  |> should.equal(#(0, 0, 0, 12.0, 62.0))
  #(i1.index, i1.row, i1.lane) |> should.equal(#(1, 0, 1))
  #(i2.index, i2.row, i2.lane) |> should.equal(#(2, 0, 2))
  #(i3.index, i3.row, i3.lane, i3.start, i3.end)
  |> should.equal(#(3, 1, 0, 72.0, 122.0))
}

@target(javascript)
pub fn virtualizer_variable_heights_and_average_estimate_test() {
  // 5 items, default estimate 50.0, custom measured heights for 0, 1, 3
  let cfg =
    virtualizer.variable(5, 50.0, dict.from_list([#(0, 30.0), #(1, 100.0)]))
    |> virtualizer.with_measured(3, 80.0)
    // Invalid measurements (negative index / non-positive size) are ignored
    |> virtualizer.with_measured(-1, 99.0)
    |> virtualizer.with_measured(2, 0.0)
    |> virtualizer.with_overscan(0)

  // Sizes: [30, 100, 50, 80, 50] -> total = 310
  virtualizer.item_size_at(cfg, 0) |> should.equal(30.0)
  virtualizer.item_size_at(cfg, 1) |> should.equal(100.0)
  virtualizer.item_size_at(cfg, 2) |> should.equal(50.0)
  virtualizer.item_size_at(cfg, 3) |> should.equal(80.0)
  virtualizer.total_size(cfg) |> should.equal(310.0)

  // Cumulative offsets: 0, 30, 130, 180, 260
  virtualizer.item_offset(cfg, 0) |> should.equal(0.0)
  virtualizer.item_offset(cfg, 1) |> should.equal(30.0)
  virtualizer.item_offset(cfg, 2) |> should.equal(130.0)
  virtualizer.item_offset(cfg, 3) |> should.equal(180.0)
  virtualizer.item_offset(cfg, 4) |> should.equal(260.0)

  virtualizer.index_at_offset(cfg, 29.0) |> should.equal(0)
  virtualizer.index_at_offset(cfg, 30.0) |> should.equal(1)
  virtualizer.index_at_offset(cfg, 150.0) |> should.equal(2)
  virtualizer.index_at_offset(cfg, 259.0) |> should.equal(3)
  virtualizer.index_at_offset(cfg, 260.0) |> should.equal(4)

  // Viewport [120..200] overlaps item 1 [30..130], item 2 [130..180], item 3 [180..260]
  let range = virtualizer.visible_range(cfg, 120.0, 80.0)
  range.start_index |> should.equal(1)
  range.end_index |> should.equal(4)
  range.before_size |> should.equal(30.0)
  range.after_size |> should.equal(50.0)
  list.map(range.items, fn(it) { #(it.index, it.start, it.size, it.end) })
  |> should.equal([
    #(1, 30.0, 100.0, 130.0),
    #(2, 130.0, 50.0, 180.0),
    #(3, 180.0, 80.0, 260.0),
  ])

  // use_average_estimate uses mean of measured sizes: (30 + 100 + 80) / 3 = 70.0
  let avg_cfg = cfg |> virtualizer.with_average_estimate(True)
  virtualizer.item_size_at(avg_cfg, 2) |> should.equal(70.0)
  // Sizes: [30, 100, 70, 80, 70] -> total = 350
  virtualizer.total_size(avg_cfg) |> should.equal(350.0)

  // clear_measured resets back to uniform estimate
  let cleared = virtualizer.clear_measured(cfg)
  virtualizer.total_size(cleared) |> should.equal(250.0)

  // Multi-lane variable heights: row height is max of items in that row
  let var_grid =
    virtualizer.variable(4, 40.0, dict.new())
    |> virtualizer.with_lanes(2)
    |> virtualizer.with_measured_many([#(0, 30.0), #(1, 90.0), #(2, 60.0)])
  // Row 0 = max(30, 90) = 90; Row 1 = max(60, 40) = 60 -> total = 150
  virtualizer.total_size(var_grid) |> should.equal(150.0)
  virtualizer.item_offset(var_grid, 2) |> should.equal(90.0)
}

@target(javascript)
pub fn virtualizer_overscan_and_stateful_plan_test() {
  // Pure overscan expansion and boundary clamping
  let base = virtualizer.fixed(20, 50.0)
  let r0 =
    base
    |> virtualizer.with_overscan(0)
    |> virtualizer.visible_range(250.0, 150.0)
  // Visible: rows 5, 6, 7 (offsets 250..400)
  r0.first_visible |> should.equal(5)
  r0.last_visible |> should.equal(7)
  r0.start_index |> should.equal(5)
  r0.end_index |> should.equal(8)

  let r2 =
    base
    |> virtualizer.with_overscan(2)
    |> virtualizer.visible_range(250.0, 150.0)
  r2.first_visible |> should.equal(5)
  r2.last_visible |> should.equal(7)
  r2.start_index |> should.equal(3)
  r2.end_index |> should.equal(10)
  r2.before_size |> should.equal(150.0)
  r2.after_size |> should.equal(500.0)

  // Clamps overscan cleanly at start and end edges
  let near_start =
    base
    |> virtualizer.with_overscan(5)
    |> virtualizer.visible_range(50.0, 100.0)
  near_start.start_index |> should.equal(0)

  let near_end =
    base
    |> virtualizer.with_overscan(5)
    |> virtualizer.visible_range(850.0, 150.0)
  near_end.end_index |> should.equal(20)

  // Stateful Model + Plan: directional lead, epoch guard, sticky/focused gaps, follow_end
  let m0 = virtualizer.init(1, 0.0, False)
  // Scroll down by 200 inside viewport 200 -> positive directional lead = 200
  let m1 = virtualizer.on_scroll(m0, 200.0, 200.0, 2000.0)
  m1.lead |> should.equal(200.0)
  let p_lead = virtualizer.plan(m1, 40, 50.0, 0)
  // Viewport [200..400] + lead +200 -> renders through offset 600 (indices 4..11)
  p_lead.first_visible |> should.equal(4)
  list.map(p_lead.items, fn(it) { it.index })
  |> should.equal([4, 5, 6, 7, 8, 9, 10, 11])

  // Epoch guard: measurements for stale epoch are ignored after reset_measurements
  let m_meas = virtualizer.on_measured(m1, m1.epoch, [#(0, 100.0)])
  dict.get(m_meas.sizes, 0) |> should.equal(Ok(100.0))
  let m_reset = virtualizer.reset_measurements(m_meas)
  m_reset.epoch |> should.equal(m1.epoch + 1)
  dict.size(m_reset.sizes) |> should.equal(0)
  let m_stale = virtualizer.on_measured(m_reset, m1.epoch, [#(0, 120.0)])
  dict.size(m_stale.sizes) |> should.equal(0)

  // Sticky header + far focused item create disjoint rendered blocks with gaps
  let m_blocks =
    virtualizer.init(1, 0.0, False)
    |> virtualizer.on_scroll(1000.0, 100.0, 2000.0)
    |> virtualizer.set_sticky([0, 10])
    |> virtualizer.set_focused(Some(35))
  // Scroll jump > viewport sets lead to 0.0; viewport is [1000..1100] -> items 20, 21
  // Latest sticky at or before 1000 is index 10 (offset 500)
  // Focused 35 keeps neighbors [34, 35, 36]
  let p_blocks = virtualizer.plan(m_blocks, 40, 50.0, 0)
  list.map(p_blocks.items, fn(it) { it.index })
  |> should.equal([10, 20, 21, 34, 35, 36])
  p_blocks.before_size |> should.equal(500.0)
  dict.get(p_blocks.gaps, 20) |> should.equal(Ok(450.0))
  dict.get(p_blocks.gaps, 34) |> should.equal(Ok(600.0))
  p_blocks.after_size |> should.equal(150.0)

  // follow_end: True keeps target_scroll pinned to bottom when at_end
  let m_tail =
    virtualizer.init(1, 0.0, True)
    |> virtualizer.on_scroll(0.0, 200.0, 200.0)
  let p_tail = virtualizer.plan(m_tail, 20, 50.0, 0)
  // total = 1000, vp = 200 -> target_scroll = 800
  p_tail.target_scroll |> should.equal(Some(800.0))
  p_tail.at_end |> should.be_true
}

@target(javascript)
pub fn virtualizer_scroll_to_index_alignments_test() {
  let cfg = virtualizer.fixed(20, 50.0)
  // total = 1000, viewport = 200, max scroll = 800

  // AlignStart / AlignCenter / AlignEnd on index 10 (start=500, end=550)
  virtualizer.scroll_to_index(cfg, 10, virtualizer.AlignStart, 0.0, 200.0)
  |> should.equal(500.0)
  virtualizer.scroll_to_index(cfg, 10, virtualizer.AlignCenter, 0.0, 200.0)
  |> should.equal(425.0)
  virtualizer.scroll_to_index(cfg, 10, virtualizer.AlignEnd, 0.0, 200.0)
  |> should.equal(350.0)

  // AlignNearest: already fully visible -> keep current scroll
  virtualizer.scroll_to_index(cfg, 10, virtualizer.AlignNearest, 450.0, 200.0)
  |> should.equal(450.0)
  // AlignNearest: item above viewport -> align start
  virtualizer.scroll_to_index(cfg, 5, virtualizer.AlignNearest, 450.0, 200.0)
  |> should.equal(250.0)
  // AlignNearest: item below viewport -> align end
  virtualizer.scroll_to_index(cfg, 15, virtualizer.AlignNearest, 450.0, 200.0)
  |> should.equal(600.0)

  // AlignNearest when item is taller than viewport -> aligns to item_start
  virtualizer.aligned_start(
    300.0,
    250.0,
    virtualizer.AlignNearest,
    100.0,
    150.0,
    1000.0,
  )
  |> should.equal(300.0)

  // Clamping out-of-range indices and scroll bounds [0, total - viewport]
  virtualizer.scroll_to_index(cfg, -10, virtualizer.AlignStart, 300.0, 200.0)
  |> should.equal(0.0)
  virtualizer.scroll_to_index(cfg, 999, virtualizer.AlignStart, 0.0, 200.0)
  |> should.equal(800.0)
  virtualizer.scroll_to_index(cfg, 0, virtualizer.AlignCenter, 0.0, 200.0)
  |> should.equal(0.0)

  // Variable heights scroll_to_index
  let var_cfg =
    virtualizer.variable(
      5,
      50.0,
      dict.from_list([#(0, 30.0), #(1, 120.0), #(2, 80.0)]),
    )
  // Offsets: 0, 30, 150, 230, 280; total = 330; viewport = 100 -> max = 230
  virtualizer.scroll_to_index(var_cfg, 2, virtualizer.AlignStart, 0.0, 100.0)
  |> should.equal(150.0)
  virtualizer.scroll_to_index(var_cfg, 2, virtualizer.AlignEnd, 0.0, 100.0)
  |> should.equal(130.0)

  // Stateful request_scroll emits target_scroll in plan, cleared by on_scroll
  let m =
    virtualizer.init(1, 0.0, False)
    |> virtualizer.on_scroll(0.0, 200.0, 1000.0)
    |> virtualizer.request_scroll(10, virtualizer.AlignCenter)
  let p = virtualizer.plan(m, 20, 50.0, 0)
  p.target_scroll |> should.equal(Some(425.0))
  p.first_visible |> should.equal(8)

  let m_after = virtualizer.on_scroll(m, 425.0, 200.0, 1000.0)
  m_after.pending_scroll |> should.equal(None)
}

@target(javascript)
pub fn virtualizer_empty_list_boundary_test() {
  let empty_fixed =
    virtualizer.fixed(0, 40.0)
    |> virtualizer.with_padding(10.0, 20.0)
  let neg_fixed = virtualizer.fixed(-5, 40.0)
  let empty_var = virtualizer.variable(0, 50.0, dict.from_list([#(0, 80.0)]))
  let empty_grid = virtualizer.grid(0, 40.0, 3, 8.0)

  virtualizer.row_count(empty_fixed) |> should.equal(0)
  virtualizer.row_count(neg_fixed) |> should.equal(0)
  virtualizer.row_count(empty_var) |> should.equal(0)
  virtualizer.row_count(empty_grid) |> should.equal(0)

  virtualizer.total_size(empty_fixed) |> should.equal(30.0)
  virtualizer.total_size(neg_fixed) |> should.equal(0.0)
  virtualizer.item_offset(empty_fixed, 0) |> should.equal(10.0)
  virtualizer.index_at_offset(empty_fixed, 15.0) |> should.equal(0)
  virtualizer.scroll_to_index(
    empty_fixed,
    0,
    virtualizer.AlignStart,
    0.0,
    200.0,
  )
  |> should.equal(0.0)

  let range = virtualizer.visible_range(empty_fixed, 0.0, 200.0)
  range.start_index |> should.equal(0)
  range.end_index |> should.equal(0)
  range.first_visible |> should.equal(0)
  range.last_visible |> should.equal(-1)
  range.total_size |> should.equal(30.0)
  range.before_size |> should.equal(10.0)
  range.after_size |> should.equal(20.0)
  range.items |> should.equal([])
  range.at_start |> should.be_true
  range.at_end |> should.be_true

  // Stateful plan on empty list (even with pending scroll / focused / sticky / follow_end)
  let m =
    virtualizer.init(2, 8.0, True)
    |> virtualizer.set_sticky([0])
    |> virtualizer.set_focused(Some(0))
    |> virtualizer.request_scroll(0, virtualizer.AlignStart)
  let p = virtualizer.plan(m, 0, 40.0, 3)
  p.count |> should.equal(0)
  p.total_size |> should.equal(0.0)
  p.before_size |> should.equal(0.0)
  p.after_size |> should.equal(0.0)
  p.gaps |> should.equal(dict.new())
  p.items |> should.equal([])
  p.first_visible |> should.equal(0)
  p.last_visible |> should.equal(-1)
  p.at_start |> should.be_true
  p.at_end |> should.be_true
  p.target_scroll |> should.equal(None)
}

// ============================================================================
// Helpers
// ============================================================================

@target(javascript)
fn result_or(res: Result(a, b), default: a) -> a {
  case res {
    Ok(v) -> v
    Error(_) -> default
  }
}

@internal
pub type JsOnlyTarget
