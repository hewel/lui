@target(javascript)
import gleam/int
@target(javascript)
import gleam/list
@target(javascript)
import gleam/option.{type Option, None, Some}
@target(javascript)
import gleam/string
@target(javascript)
import lui/component.{type Component, type LazyComponent}
@target(javascript)
import lui/head
@target(javascript)
import lui/html
@target(javascript)
import lui/html/browser_host
@target(javascript)
import lui/query.{
  type QueryClient, type QueryDef, Failure, Initial, Loading, Success,
}
@target(javascript)
import lui/route.{type Route}
@target(javascript)
import lui/router.{
  type Location, type NavigationError, type PatchOutcome, type Router, PushEntry,
}
@target(javascript)
import lui/step
@target(javascript)
import lui/view.{type Node}

@target(javascript)
type TimerHandle

@target(javascript)
@external(javascript, "./bench_ffi.mjs", "schedule_microtask")
fn schedule_microtask(task: fn() -> Nil) -> Nil

@target(javascript)
@external(javascript, "./bench_ffi.mjs", "set_timeout")
fn set_timeout(delay_ms: Int, callback: fn() -> Nil) -> TimerHandle

@target(javascript)
@external(javascript, "./bench_ffi.mjs", "clear_timeout")
fn clear_timeout(timer: TimerHandle) -> Nil

// =============================================================================
// Typed Routes (ported faithfully from @effect/ui examples/routing/src/routes.ts)
// =============================================================================

@target(javascript)
pub type AppRoute {
  Home
  Nested
  People(search_text: String)
  Person(person_id: Int)
  FilesIndex
  Files(path: List(String))
  NotFound(path: String)
}

@target(javascript)
pub fn app_route() -> Route(AppRoute) {
  route.one_of([
    route.root() |> route.map_exact(Home),
    route.lit("nested/route/is/very/nested") |> route.map_exact(Nested),
    {
      use candidate <- route.map(
        route.lit("people")
          |> route.with_query_only(route.query_string_or("searchText", "")),
        fn(search_text) { People(search_text: search_text) },
      )
      case candidate {
        People(search_text) -> Some(search_text)
        Home | Nested | Person(_) | FilesIndex | Files(_) | NotFound(_) -> None
      }
    },
    {
      use candidate <- route.map(
        route.lit("people") |> route.slash_int("personId"),
        fn(person_id) { Person(person_id: person_id) },
      )
      case candidate {
        Person(person_id) -> Some(person_id)
        Home | Nested | People(_) | FilesIndex | Files(_) | NotFound(_) -> None
      }
    },
    route.lit("files") |> route.map_exact(FilesIndex),
    {
      use candidate <- route.try_map(
        route.lit("files") |> route.slash_rest(),
        fn(segments) {
          case segments {
            [] -> Error(Nil)
            _ -> Ok(Files(path: segments))
          }
        },
      )
      case candidate {
        Files(path) -> Some(path)
        Home | Nested | People(_) | Person(_) | FilesIndex | NotFound(_) -> None
      }
    },
    {
      use candidate <- route.map(
        route.rest_string() |> route.as_catch_all(),
        fn(path) { NotFound(path: "/" <> path) },
      )
      case candidate {
        NotFound(path) ->
          Some(case string.starts_with(path, "/") {
            True -> string.drop_start(path, 1)
            False -> path
          })
        Home | Nested | People(_) | Person(_) | FilesIndex | Files(_) -> None
      }
    },
  ])
}

// =============================================================================
// Domain Models (FileTree, Person, SearchHistory, SearchPeople Query)
// =============================================================================

@target(javascript)
pub type FileTreeEntry {
  File(name: String, size_in_bytes: Int)
  Directory(name: String, entries: List(FileTreeEntry))
}

@target(javascript)
fn file_tree() -> List(FileTreeEntry) {
  [
    Directory(name: "documents", entries: [
      File(name: "resume.pdf", size_in_bytes: 48_230),
      Directory(name: "taxes", entries: [
        File(name: "2024.pdf", size_in_bytes: 182_400),
        File(name: "2025.pdf", size_in_bytes: 196_812),
      ]),
    ]),
    Directory(name: "photos", entries: [
      Directory(name: "vacation", entries: [
        File(name: "beach.jpg", size_in_bytes: 2_348_100),
        File(name: "sunset.jpg", size_in_bytes: 1_982_450),
      ]),
    ]),
    File(name: "notes.txt", size_in_bytes: 1204),
  ]
}

@target(javascript)
fn entry_name(entry: FileTreeEntry) -> String {
  case entry {
    File(name: name, ..) -> name
    Directory(name: name, ..) -> name
  }
}

@target(javascript)
fn find_entry(
  path: List(String),
  entries: List(FileTreeEntry),
) -> Option(FileTreeEntry) {
  case path {
    [] -> None
    [head, ..tail] ->
      case list.find(entries, fn(entry) { entry_name(entry) == head }) {
        Error(Nil) -> None
        Ok(found) ->
          case tail {
            [] -> Some(found)
            rest ->
              case found {
                File(..) -> None
                Directory(entries: kids, ..) -> find_entry(rest, kids)
              }
          }
      }
  }
}

@target(javascript)
fn format_tenths(numerator: Int, divisor: Int) -> String {
  let tenths = { numerator * 10 + divisor / 2 } / divisor
  int.to_string(tenths / 10) <> "." <> int.to_string(tenths % 10)
}

@target(javascript)
fn format_file_size(size_in_bytes: Int) -> String {
  let kb = 1024
  let mb = 1024 * 1024
  case size_in_bytes >= mb, size_in_bytes >= kb {
    True, _ -> format_tenths(size_in_bytes, mb) <> " MB"
    False, True -> format_tenths(size_in_bytes, kb) <> " KB"
    False, False -> int.to_string(size_in_bytes) <> " B"
  }
}

@target(javascript)
pub type PersonRecord {
  PersonRecord(id: Int, name: String, role: String)
}

@target(javascript)
fn all_people() -> List(PersonRecord) {
  [
    PersonRecord(id: 1, name: "Alice Johnson", role: "Designer"),
    PersonRecord(id: 2, name: "Bob Smith", role: "Developer"),
    PersonRecord(id: 3, name: "Carol Davis", role: "Manager"),
    PersonRecord(id: 4, name: "David Wilson", role: "Developer"),
    PersonRecord(id: 5, name: "Eva Brown", role: "Designer"),
  ]
}

@target(javascript)
fn search_people(search_text: String) -> List(PersonRecord) {
  let needle = string.lowercase(search_text)
  list.filter(all_people(), fn(person) {
    string.contains(string.lowercase(person.name), needle)
    || string.contains(string.lowercase(person.role), needle)
  })
}

@target(javascript)
fn find_person(id: Int) -> Option(PersonRecord) {
  list.find(all_people(), fn(person) { person.id == id })
  |> option.from_result
}

@target(javascript)
fn add_search_to_history(
  history: List(String),
  search_text: String,
) -> List(String) {
  case search_text {
    "" -> history
    term ->
      [term, ..list.filter(history, fn(item) { item != term })]
      |> list.take(5)
  }
}

@target(javascript)
fn search_people_query() -> QueryDef(String, List(PersonRecord), String) {
  query.define(
    name: "people/SearchPeople",
    key_fn: fn(search_text) { search_text },
    fetch: fn(search_text, done) {
      let timer =
        set_timeout(300, fn() { done(Ok(search_people(search_text))) })
      fn() { clear_timeout(timer) }
    },
  )
  |> query.with_stale_ms(86_400_000)
}

// =============================================================================
// Pages & Components
// =============================================================================

@target(javascript)
fn home_page() -> Node(msg) {
  html.div([
    html.h1([html.text("Welcome Home")])
      |> html.class("text-4xl font-bold text-gray-800 mb-6"),
    html.p([
      html.text(
        "This is a routing example built with lui. Navigate using the links above to see different routes in action.",
      ),
    ])
      |> html.class("text-lg text-gray-600 mb-4"),
  ])
}

@target(javascript)
fn nested_page() -> Node(msg) {
  html.div([
    html.h1([html.text("Very Nested Route!")])
      |> html.class("text-4xl font-bold text-gray-800 mb-6"),
    html.p([
      html.text(
        "You found the deeply nested route at /nested/route/is/very/nested",
      ),
    ])
      |> html.class("text-lg text-gray-600"),
  ])
}

@target(javascript)
fn not_found_page(
  routes: Route(AppRoute),
  path: String,
  on_nav: fn(AppRoute) -> msg,
) -> Node(msg) {
  html.div([
    html.h1([html.text("404 - Page Not Found")])
      |> html.class("text-4xl font-bold text-red-600 mb-6"),
    html.p([html.text("The path \"" <> path <> "\" was not found.")])
      |> html.class("text-lg text-gray-600 mb-4"),
    html.a([html.text("← Go Home")])
      |> router.link(routes, Home, on_nav)
      |> html.class("text-blue-500 hover:underline"),
  ])
}

@target(javascript)
fn entry_count_label(count: Int) -> String {
  case count {
    1 -> "1 item"
    n -> int.to_string(n) <> " items"
  }
}

@target(javascript)
fn entry_list(
  routes: Route(AppRoute),
  parent_path: List(String),
  entries: List(FileTreeEntry),
  on_nav: fn(AppRoute) -> msg,
) -> Node(msg) {
  html.ul(
    list.map(entries, fn(entry) {
      let name = entry_name(entry)
      let target = Files(path: list.append(parent_path, [name]))
      let meta = case entry {
        File(size_in_bytes: size, ..) -> format_file_size(size)
        Directory(entries: kids, ..) -> entry_count_label(list.length(kids))
      }
      html.li([
        html.a([html.text(name)])
          |> router.link(routes, target, on_nav)
          |> html.class("text-blue-500 hover:underline"),
        html.span([html.text(meta)])
          |> html.class("text-sm text-gray-500"),
      ])
      |> html.key(name)
      |> html.class("flex items-center justify-between px-4 py-3")
    }),
  )
  |> html.class("divide-y divide-gray-200 border border-gray-200 rounded-lg")
}

@target(javascript)
fn files_index_page(
  routes: Route(AppRoute),
  on_nav: fn(AppRoute) -> msg,
) -> Node(msg) {
  html.div([
    html.h1([html.text("Files")])
      |> html.class("text-4xl font-bold text-gray-800 mb-6"),
    html.p([
      html.text(
        "Every path under /files parses into a single route that captures the remaining segments with a trailing *.",
      ),
    ])
      |> html.class("text-lg text-gray-600 mb-6"),
    entry_list(routes, [], file_tree(), on_nav),
  ])
}

@target(javascript)
fn files_page(
  routes: Route(AppRoute),
  path: List(String),
  on_nav: fn(AppRoute) -> msg,
) -> Node(msg) {
  let total = list.length(path)
  let crumbs =
    list.index_map(path, fn(segment, index) {
      let crumb_path = list.take(path, index + 1)
      let label_node = case index == total - 1 {
        True ->
          html.span([html.text(segment)])
          |> html.class("font-medium text-gray-800")
        False ->
          html.a([html.text(segment)])
          |> router.link(routes, Files(path: crumb_path), on_nav)
          |> html.class("text-blue-500 hover:underline")
      }
      html.span([
        html.span([html.text("/")]) |> html.class("text-gray-400"),
        label_node,
      ])
      |> html.key(string.join(crumb_path, with: "/"))
      |> html.class("flex items-center gap-2")
    })

  let content = case find_entry(path, file_tree()) {
    None ->
      html.div([
        html.h2([html.text("Nothing Here")])
          |> html.class("text-4xl font-bold text-red-600 mb-6"),
        html.p([
          html.text(
            "No file or directory at \""
            <> string.join(path, with: "/")
            <> "\".",
          ),
        ])
          |> html.class("text-lg text-gray-600 mb-4"),
        html.a([html.text("← Back to Files")])
          |> router.link(routes, FilesIndex, on_nav)
          |> html.class("text-blue-500 hover:underline"),
      ])
    Some(File(name: name, size_in_bytes: size)) ->
      html.div([
        html.h2([html.text(name)])
          |> html.class("text-2xl font-bold text-gray-800 mb-2"),
        html.p([html.text(format_file_size(size))])
          |> html.class("text-gray-600"),
      ])
      |> html.class("bg-gray-50 border border-gray-200 rounded-lg p-6")
    Some(Directory(entries: kids, ..)) -> entry_list(routes, path, kids, on_nav)
  }

  html.div([
    html.nav([
      html.a([html.text("Files")])
        |> router.link(routes, FilesIndex, on_nav)
        |> html.class("text-blue-500 hover:underline"),
      ..crumbs
    ])
      |> html.aria("label", "Breadcrumb")
      |> html.class("flex flex-wrap items-center gap-2 mb-6 text-sm"),
    content,
  ])
}

@target(javascript)
fn person_detail(label: String, value: String) -> Node(msg) {
  html.div([
    html.h2([html.text(label)])
      |> html.class("text-sm font-medium text-gray-500 uppercase tracking-wide"),
    html.p([html.text(value)]) |> html.class("text-lg text-gray-900 mt-1"),
  ])
}

@target(javascript)
fn person_page(
  routes: Route(AppRoute),
  person_id: Int,
  on_nav: fn(AppRoute) -> msg,
) -> Node(msg) {
  case find_person(person_id) {
    None ->
      html.div([
        html.h2([html.text("Person Not Found")])
          |> html.class("text-4xl font-bold text-red-600 mb-6"),
        html.p([
          html.text("No person found with ID: " <> int.to_string(person_id)),
        ])
          |> html.class("text-lg text-gray-600 mb-4"),
        html.a([html.text("← Back to People")])
          |> router.link(routes, People(search_text: ""), on_nav)
          |> html.class("text-blue-500 hover:underline"),
      ])
    Some(person) ->
      html.div([
        html.a([html.text("← Back to People")])
          |> router.link(routes, People(search_text: ""), on_nav)
          |> html.class("text-blue-500 hover:underline mb-4 inline-block"),
        html.article([
          html.h2([html.text(person.name)])
            |> html.class("text-4xl font-bold text-gray-800 mb-6"),
          html.div([
            html.div([
              person_detail("ID", int.to_string(person.id)),
              person_detail("Role", person.role),
            ])
            |> html.class("grid grid-cols-2 gap-4"),
          ])
            |> html.class("bg-gray-50 border border-gray-200 rounded-lg p-6"),
        ]),
      ])
  }
}

// =============================================================================
// PeoplePage (Lazy-Loaded Component with query.with_view + patch_search_command)
// =============================================================================

@target(javascript)
pub type PeoplePageProps {
  PeoplePageProps(
    routes: Route(AppRoute),
    router: Router(AppRoute),
    client: QueryClient,
    search_text: String,
    search_input: String,
    search_history: List(String),
  )
}

@target(javascript)
pub type PeoplePageMessage {
  ChangedSearchInput(String)
  SubmittedSearch
  SearchPatched(Result(PatchOutcome, NavigationError))
  NavigateFromPeople(AppRoute)
}

@target(javascript)
pub type PeoplePageEvent {
  SearchInputChanged(String)
}

@target(javascript)
fn people_status_text(
  search_text: String,
  found: List(PersonRecord),
) -> String {
  case search_text {
    "" -> "Click on any person to view their details:"
    term -> {
      let count = list.length(found)
      let noun = case count {
        1 -> "result"
        _ -> "results"
      }
      int.to_string(count) <> " " <> noun <> " for “" <> term <> "”"
    }
  }
}

@target(javascript)
fn render_people_list(
  routes: Route(AppRoute),
  people: List(PersonRecord),
) -> Node(PeoplePageMessage) {
  html.ul(
    list.map(people, fn(person) {
      html.li([
        html.a([
          html.div([
            html.h2([html.text(person.name)])
              |> html.class("text-xl font-semibold text-gray-800"),
            html.p([html.text(person.role)])
              |> html.class("text-gray-600"),
          ])
          |> html.class("flex justify-between items-center"),
        ])
        |> router.link(routes, Person(person_id: person.id), NavigateFromPeople)
        |> html.class("block p-4"),
      ])
      |> html.key(int.to_string(person.id))
      |> html.class("border border-gray-200 rounded-lg hover:bg-gray-50")
    }),
  )
  |> html.class("space-y-3")
}

@target(javascript)
pub fn people_page() -> Component(
  PeoplePageProps,
  Nil,
  PeoplePageMessage,
  PeoplePageEvent,
) {
  let people_query = search_people_query()
  let people_binding =
    query.binding_from(
      fn(_model, props: PeoplePageProps) { props.client },
      people_query,
      fn(_model, props: PeoplePageProps) { props.search_text },
    )

  let logic =
    component.logic(
      name: "PeoplePage",
      init: fn(_props: PeoplePageProps) { step.stay(Nil) },
      update: fn(ctx, model, message) {
        let props = component.update_props(ctx)
        case message {
          ChangedSearchInput(value) ->
            step.stay(model) |> step.emit(SearchInputChanged(value))
          SubmittedSearch ->
            step.stay(model)
            |> step.run(router.patch_search_command(
              props.router,
              People(search_text: props.search_input),
              PushEntry,
              SearchPatched,
            ))
          SearchPatched(_outcome) -> step.stay(model)
          NavigateFromPeople(target) ->
            step.stay(model)
            |> step.run(router.push_noop(props.router, target))
        }
      },
    )

  use _ctx, _model, props, people_result <- query.with_view(
    logic,
    people_binding,
  )

  let #(status, list_node) = case people_result {
    Initial | Loading -> #("Searching…", html.empty())
    Success(value: people, waiting: waiting, ..) -> {
      let base = people_status_text(props.search_text, people)
      let summary = case waiting {
        True -> base <> " (updating…)"
        False -> base
      }
      #(summary, render_people_list(props.routes, people))
    }
    Failure(error: error, previous: previous, ..) -> {
      let fallback_list = case previous {
        Some(people) -> render_people_list(props.routes, people)
        None -> html.empty()
      }
      #("Couldn't load people: " <> error, fallback_list)
    }
  }

  let history_node = case props.search_history {
    [] -> html.empty()
    terms ->
      html.div([
        html.span([html.text("Recent searches:")])
          |> html.class("font-medium"),
        ..list.map(terms, fn(term) {
          html.span([html.text(term)])
          |> html.key(term)
          |> html.class("px-2 py-1 bg-gray-200 rounded font-mono text-gray-800")
        })
      ])
      |> html.class("mb-6 text-sm text-gray-600 flex flex-wrap gap-2")
  }

  html.div([
    html.h1([html.text("People")])
      |> html.class("text-4xl font-bold text-gray-800 mb-6"),
    html.search([
      html.form([])
      |> html.class("flex gap-2")
      |> html.on_submit(SubmittedSearch)
      |> html.children([
        html.div([
          html.label([html.text("Search people")])
            |> html.for_("people-search")
            |> html.class("sr-only"),
          html.input()
            |> html.id("people-search")
            |> html.type_("search")
            |> html.placeholder("Search by name or role...")
            |> html.attr("autocomplete", "off")
            |> html.value(props.search_input)
            |> html.on_input(ChangedSearchInput)
            |> html.class(
              "w-full px-4 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500",
            ),
        ])
          |> html.class("flex-1"),
        html.button([html.text("Search")])
          |> html.type_("submit")
          |> html.class(
            "px-4 py-2 bg-blue-500 text-white rounded-lg hover:bg-blue-600 transition cursor-pointer",
          ),
      ]),
    ])
      |> html.class("mb-6"),
    history_node,
    html.p([html.text(status)])
      |> html.key("status")
      |> html.aria("live", "polite")
      |> html.class("text-lg text-gray-600 mb-6"),
    list_node,
  ])
}

// =============================================================================
// Root App Shell (Nav + Head.Title + Router.subscription + Route Dispatch)
// =============================================================================

@target(javascript)
pub type AppProps {
  AppProps(
    routes: Route(AppRoute),
    router: Router(AppRoute),
    client: QueryClient,
    people_page: LazyComponent(
      PeoplePageProps,
      Nil,
      PeoplePageMessage,
      PeoplePageEvent,
    ),
  )
}

@target(javascript)
pub type AppModel {
  AppModel(route: AppRoute, search_input: String, search_history: List(String))
}

@target(javascript)
pub type AppMessage {
  Navigate(AppRoute)
  ChangedRoute(Location(AppRoute))
  AppSearchInputChanged(String)
}

@target(javascript)
fn route_title(current_route: AppRoute) -> String {
  case current_route {
    Home -> "Routing"
    Nested -> "Nested | Routing"
    People(_) -> "People | Routing"
    Person(id) -> "Person " <> int.to_string(id) <> " | Routing"
    FilesIndex -> "Files | Routing"
    Files(segments) -> {
      let leaf =
        list.last(segments)
        |> option.from_result
        |> option.unwrap("")
      leaf <> " | Files | Routing"
    }
    NotFound(_) -> "NotFound | Routing"
  }
}

@target(javascript)
fn search_text_of(current_route: AppRoute) -> String {
  case current_route {
    People(search_text: search_text) -> search_text
    Home | Nested | Person(_) | FilesIndex | Files(_) | NotFound(_) -> ""
  }
}

@target(javascript)
fn nav_link(
  routes: Route(AppRoute),
  label: String,
  target: AppRoute,
  active: Bool,
  in_section: Bool,
) -> Node(AppMessage) {
  html.li([
    html.a([html.text(label)])
    |> router.link(routes, target, Navigate)
    |> html.class(
      "hover:bg-blue-600 font-medium px-3 py-1 rounded transition data-active:bg-blue-700/50",
    )
    |> html.class_if("bg-blue-700/50", in_section)
    |> html.bool_attr("data-active", active)
    |> html.attr_if("aria-current", "page", active),
  ])
  |> html.key(label)
}

@target(javascript)
pub fn app() -> Component(AppProps, AppModel, AppMessage, Nil) {
  component.logic(
    name: "App",
    init: fn(props: AppProps) {
      let initial = router.current(props.router).route
      let search_text = search_text_of(initial)
      step.stay(AppModel(
        route: initial,
        search_input: search_text,
        search_history: add_search_to_history([], search_text),
      ))
    },
    update: fn(ctx, model: AppModel, message: AppMessage) {
      let props = component.update_props(ctx)
      case message {
        Navigate(target) ->
          step.stay(model) |> step.run(router.push_noop(props.router, target))
        ChangedRoute(location) -> {
          let search_text = search_text_of(location.route)
          step.stay(AppModel(
            route: location.route,
            search_input: search_text,
            search_history: add_search_to_history(
              model.search_history,
              search_text,
            ),
          ))
        }
        AppSearchInputChanged(value) ->
          step.stay(AppModel(..model, search_input: value))
      }
    },
  )
  |> component.with_subscriptions(fn(_model, props: AppProps) {
    router.subscription(props.router, ChangedRoute)
  })
  |> component.with_head(fn(model: AppModel, _props: AppProps) {
    [head.Title(route_title(model.route))]
  })
  |> component.with_view(fn(_ctx, model: AppModel, props: AppProps) {
    let current_route = model.route
    let is_home = current_route == Home
    let is_people = case current_route {
      People(_) -> True
      Home | Nested | Person(_) | FilesIndex | Files(_) | NotFound(_) -> False
    }
    let is_person = case current_route {
      Person(_) -> True
      Home | Nested | People(_) | FilesIndex | Files(_) | NotFound(_) -> False
    }
    let is_files_index = current_route == FilesIndex
    let is_files = case current_route {
      Files(_) -> True
      Home | Nested | People(_) | Person(_) | FilesIndex | NotFound(_) -> False
    }
    let is_nested = current_route == Nested

    let page = case current_route {
      Home -> home_page()
      Nested -> nested_page()
      People(search_text: search_text) ->
        component.lazy_child_with(
          props.people_page,
          PeoplePageProps(
            routes: props.routes,
            router: props.router,
            client: props.client,
            search_text: search_text,
            search_input: model.search_input,
            search_history: model.search_history,
          ),
          component.child_options("people-page")
            |> component.on_child_event(fn(event) {
              case event {
                SearchInputChanged(value) -> AppSearchInputChanged(value)
              }
            })
            |> component.with_loading(fn() {
              html.p([html.text("Loading…")])
              |> html.class("text-lg text-gray-600")
            })
            |> component.with_fallback(fn(_reason) {
              html.p([
                html.text("Couldn't load this page. Reload to try again."),
              ])
              |> html.class("text-lg text-gray-600")
            }),
        )
      Person(person_id: id) -> person_page(props.routes, id, Navigate)
      FilesIndex -> files_index_page(props.routes, Navigate)
      Files(path: segments) -> files_page(props.routes, segments, Navigate)
      NotFound(path: path) -> not_found_page(props.routes, path, Navigate)
    }

    html.div([
      html.header([
        html.nav([
          html.ul([
            nav_link(props.routes, "Home", Home, is_home, False),
            nav_link(
              props.routes,
              "People",
              People(search_text: ""),
              is_people,
              is_person,
            ),
            nav_link(
              props.routes,
              "Files",
              FilesIndex,
              is_files_index,
              is_files,
            ),
            nav_link(props.routes, "Nested", Nested, is_nested, False),
          ])
          |> html.class("max-w-4xl mx-auto flex gap-6 list-none"),
        ])
        |> html.class("bg-blue-500 text-white p-4 mb-6")
        |> html.aria("label", "Main"),
      ]),
      html.main([page]) |> html.class("max-w-4xl mx-auto px-4 py-8"),
    ])
    |> html.class("min-h-screen bg-gray-100")
  })
}

@target(javascript)
pub fn main() -> Nil {
  let routes = app_route()
  let active_router = case router.browser(routes, NotFound("/")) {
    Ok(browser_router) -> browser_router
    Error(_) -> router.memory(routes, "/", NotFound("/"))
  }
  let client = query.new_client()
  let lazy_people =
    component.lazy_load("PeoplePage", fn(resolve, _reject) {
      let comp = people_page()
      schedule_microtask(fn() { resolve(comp) })
    })
  case
    browser_host.mount_by_id(
      app(),
      AppProps(
        routes: routes,
        router: active_router,
        client: client,
        people_page: lazy_people,
      ),
      "root",
    )
  {
    Ok(_mounted) -> Nil
    Error(reason) -> panic as reason
  }
}

@internal
pub type JsOnlyTarget
