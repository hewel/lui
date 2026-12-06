# Official Gleam Reference: Conventions, Patterns, Anti-patterns & Externals

Authoritative distillation of two official Gleam documentation pages for auditing and design reviews.

## Provenance

| Document | Source URL | HTTP `Last-Modified` | Fetched |
| --- | --- | --- | --- |
| **Conventions, patterns, and anti-patterns** | <https://gleam.run/documentation/conventions-patterns-and-anti-patterns/> | `Thu, 26 Nov 2026 21:29:26 GMT` | `2026-12-06` (`2026-12-06T02:51:37Z` / `10:51:37+08:00`) |
| **Externals guide** | <https://gleam.run/documentation/externals/> | `Thu, 26 Nov 2026 21:29:26 GMT` | `2026-12-06` (`2026-12-06T02:51:37Z` / `10:51:37+08:00`) |

---

# Part 1: Conventions, Patterns, and Anti-patterns

Source: <https://gleam.run/documentation/conventions-patterns-and-anti-patterns/>

**Normative distinction stated by the guide:**
- **Conventions** and **Anti-patterns** are rules that should be adhered to **always**.
- **Patterns** are applied **whenever the programmer thinks they would benefit the code**.

## 1. Conventions (Always Follow)

**Language-enforced casing:** Gleam enforces `snake_case` for variables, constants, and functions, and `PascalCase` for types and variants.

### 1.1 Avoid unqualified importing of functions and constants
- **Rule:** Always use qualified syntax (`module.fn_name`, `module.constant`) for functions and constants defined in other modules.
- **Exception:** Types and record constructors *may* be imported unqualified if doing so does not harm readability.

```gleam
// Good
import gleam/list
import gleam/string

pub fn reverse(input: String) -> String {
  input
  |> string.to_graphemes
  |> list.reverse
  |> string.concat
}

// Bad
import gleam/list.{reverse}
import gleam/string.{to_graphemes, concat}
```

### 1.2 Annotate all module functions
- **Rule:** Every module-level function (both `pub` and private) must have explicit type annotations for **all argument types** and the **return type**.

```gleam
// Good
fn calculate_total(amounts: List(Int), service_charge: Int) -> Int {
  int.sum(amounts) * service_charge
}

// Bad: missing argument annotations or missing return annotation
fn calculate_total(amounts, service_charge) { ... }
fn calculate_total(amounts: List(Int), service_charge: Int) { ... }
```

### 1.3 Use `Result` for fallible functions
- **Rule:** Functions that can succeed or fail return `Result`, **never `Option`** and **never panic** (especially in libraries).
- **Rationale:** Using `Result` consistently removes boilerplate conversions between `Result` and `Option`.
- **Empty error payload:** When there is no extra failure detail to return, use `Result(a, Nil)`.
- **Application boundary caveat:** Panicking may be appropriate at the top level of application code when handling the `Result` returned by fallible functions.

```gleam
// Good
pub fn first(list: List(a)) -> Result(a, Nil) {
  case list {
    [item, ..] -> Ok(item)
    _ -> Error(Nil)
  }
}

// Bad: returns Option(a) or panics with `panic as "..."`
```

### 1.4 Use singular for module names
- **Rule:** Module names are singular, not plural (`app/user`, not `app/users`).
- **Scope:** Applies to **all path segments**, not only the final segment (`app/payment/invoice`, not `app/payments/invoice`).

### 1.5 Treat acronyms as single words
- **Rule:** Write acronyms as single words in both `PascalCase` and `snake_case`: `Json`, `build_json` — **not** `JSON` or `build_j_s_o_n`.
- **Rationale:** Using `JSON` causes the Gleam compiler's BEAM codegen to emit `j_s_o_n`.

### 1.6 Conventional conversion function naming
- **Rule 1 (`x_to_y`):** Name conversion functions `x_to_y` (e.g., `json_to_string`). Do **not** use `json_into_string`, `json_as_string`, or `string_of_json`.
- **Rule 2 (omit redundant module-matching prefix):** If the module name matches the input type name, omit the type name from the start of the function (e.g., in `src/my_app/identifier.gleam`, define `to_string(id: Identifier) -> String` instead of `identifier_to_string`, since callers write `identifier.to_string(id)`).
- **Rule 3 (use specific format/encoding/variant name):** Prefer the format/encoding name over a generic type name (`date_to_rfc3339(date: Date) -> String`, not `date_to_string`).
- **Rule 4 (prefer descriptive operation names):** If a clearer domain/operation verb exists, use it instead (`round(data: Float) -> Int`, not `float_to_int`).

### 1.7 Conventional fallible function naming
- **Rule 1:** Name `Result`-returning functions after the domain and operation (e.g., `parse_json`, `enqueue`).
- **Rule 2 (`try_` prefix):** If a function is a `Result`-handling / early-returning variant of an existing function and no better domain-specific name exists, use the `try_` prefix (e.g., `try_map` corresponding to `map`).
- **Rule 3:** Avoid names rooted in design patterns or abstract concepts (e.g., avoid `monadic_bind`).

### 1.8 Use the core libraries
- **Rule:** Build on Gleam's core-team packages as a shared ecosystem foundation; **do not replicate** types or functionality they provide (e.g., do not create a new time type instead of using `gleam_time`'s `Timestamp`).
- **Listed core packages:**
  - `gleam_stdlib` (<https://hexdocs.pm/gleam_stdlib>)
  - `gleam_time` (<https://hexdocs.pm/gleam_time>)
  - `gleam_json` (<https://hexdocs.pm/gleam_json>)
  - `gleam_http` (<https://hexdocs.pm/gleam_http>)
  - `gleam_erlang` (<https://hexdocs.pm/gleam_erlang>)
  - `gleam_otp` (<https://hexdocs.pm/gleam_otp>)
  - `gleam_javascript` (<https://hexdocs.pm/gleam_javascript>)

### 1.9 Keep development tool config in `gleam.toml`
- **Rule:** File-based configuration for extra dev tooling (security scanners, licence checkers, build tools, etc.) belongs in `gleam.toml` under `[tools.$TOOL_NAME]` (e.g., `[tools.lustre.dev]`, `[tools.lustre.build]`).
- **Forbidden:** Dedicated tool config files such as `my-tool.toml` or `config/my-tool.yaml`.
- **Dynamic config:** May be supplied via environment variables or CLI arguments.

### 1.10 Use the correct source code directory
Gleam's build tool defines three source roots with distinct visibility rules:
- `src/`: Production library/application code. Can import from `dependencies` and `src/` **only** (cannot import `dev_dependencies`, `dev/`, or `test/`).
- `test/`: Automated unit and integration tests. Can import from any dependencies and any directory.
- `dev/`: Development-only code (code generators, helper scripts). Can import from any dependencies and any directory.

---

## 2. Patterns (Apply When Beneficial)

### 2.1 Design descriptive errors
- Design error variants around the **business domain**, not around underlying dependencies.
- Carry rich contextual fields on each variant (paths, identifiers, wrapped lower-level `reason` errors) to support debugging and informative user messages.

```gleam
// Good: domain-oriented variants with context and wrapped lower-level causes
pub type NoteBookError {
  NoteAlreadyExists(path: String)
  NoteCouldNotBeCreated(path: String, reason: simplifile.FileError)
  NoteCouldNotBeRead(path: String, reason: simplifile.FileError)
  NoteInvalidFrontmatter(path: String, reason: tom.ParseError)
}

// Bad: bare variants without detail (NoteCouldNotBeRead)
// Bad: dependency-oriented variants (FileError, TomlError)
```

### 2.2 Comment liberally
- Write comments explaining both **what** the code does and **why** it does it.
- Particularly valuable in multi-author or long-lived codebases, and when a future bug creates a mismatch between what the code actually does and what the author intended.
- Comments do not excuse unclear code, and clear code still benefits from comments.

### 2.3 Make invalid states impossible
- Encode domain invariants in custom types so illegal combinations cannot be constructed, turning type definitions into compiler-checked documentation of business rules.
- Example: Replace `Visitor(id: Option(Int), email: Option(String))` (which allows invalid partial states like `id: Some(123), email: None`) with:

```gleam
pub type Visitor {
  LoggedInUser(id: Int, email: String)
  Guest
}
```

### 2.4 Replace `Bool`s with custom types
- **Drawbacks of `Bool`:**
  1. `Bool`, `True`, and `False` carry no meaning without surrounding context.
  2. Unrelated `Bool` values share the same type, so mixing them up produces no type error.
  3. Adding a third state later forces a larger refactor; adding a 2nd/3rd `Bool` creates 4/8 state combinations that are error-prone and unclear.
- **Alternative:** Define a small descriptive custom type (e.g., `pub type Role { Student Teacher }` instead of `is_student: Bool`).

### 2.5 The sans-io pattern
- **Purpose:** Design API clients and SDKs without coupling to any specific HTTP client so callers control execution across targets (Erlang & JS), frameworks, retries, and rate limiting.
- **Structure:** Provide a pair of pure functions per API action using `gleam/http/request.{type Request}` and `gleam/http/response.{type Response}`:
  - `*_request(...) -> Request(String)` to construct the HTTP request.
  - `*_response(response: Response(String)) -> Result(Data, ApiError)` to parse the HTTP response.
- **Why not pass an HTTP-sending callback?** Taking a sender function locks callers to one signature and prevents cross-target Erlang + JavaScript support (one target uses promises, the other does not).

### 2.6 The builder pattern
- **Purpose:** Flexible pipeline construction for records with multiple optional fields (commonly configuration):

```gleam
button.new(text: "Continue")
|> button.colour("green")
|> button.large
|> button.to_html
```

- **Constructor (`new`):** Takes required fields as arguments and sets optional fields to defaults.
- **Opaque vs. transparent records:**
  - Leave the type **non-opaque** when users benefit from direct record construction/manipulation for full control.
  - Make the type **opaque** when builder functions must be enforced for validation or data integrity invariants.
- **Builder modifiers:** Take the builder record as the first argument and return an updated record (`Button(..button, colour: value)`). Modifiers are not limited to simple field setters; they can execute domain logic (e.g., `large` deleting `"small"` and inserting `"large"` into a `Set` of classes).

---

## 3. Anti-patterns (Always Avoid)

### 3.1 Abbreviations
- **Rule:** Always write identifiers in full (`capacity`, `offset`, `continuation`, `process_data(session)` — never `cap`, `off`, `cnt`, `proc_dat(ss)`).
- **Rationale:** Abbreviations are ambiguous, force readers to guess (often incorrectly, especially across backgrounds/cultures), and hurt reading far more than they help typing.

### 3.2 Fragmented modules
- **Rule:** Do **not** prematurely split modules into many tiny files; large modules are not a problem. Design around the business domain and a small, focused user API.
- **Costs of over-splitting:**
  - Harder to understand and more import boilerplate (`my_library/client`, `config`, `decode`, `error`, `parser`, `types` instead of `import my_library`).
  - Harder to encapsulate internal details once internals must be made `pub` across sibling modules.
  - Breeds larger APIs with overlapping types and functions.
- **Warning signs:** Import cycles, or needing multiple module imports to accomplish a simple task.
- **Explicit AI warning in the official docs:** *"This anti-pattern is especially common with AI-generated code. If you are using AI in your coding pay extra attention to this rule."*

### 3.3 Panicking in libraries
- **Rule:** Libraries **must not** panic — do not use `panic` or `let assert` in library code.
- **Rationale:** Libraries cannot know the caller's execution context; panicking removes the caller's ability to handle failure via `Result`.
- **Sole exception:** Libraries specifically *about* OTP (the BEAM application framework), where non-local recovery via suitably designed supervision trees may justify panicking.

### 3.4 Global namespace pollution
- **Rule:** Because Gleam shares a global module namespace (inherited from BEAM) where duplicate module names across dependencies cause compile errors, every package must place its modules inside a directory matching the package name:

```text
# Good                              # Bad
src/                                src/
├── my_package.gleam                ├── distribution.gleam
└── my_package/                     ├── inventory.gleam
    ├── distribution.gleam          └── my_package.gleam
    └── inventory.gleam
```

### 3.5 Namespace trespassing
- **Rule:** Never place modules under a top-level directory belonging to a different package (e.g., never put modules in `src/lustre/` even when writing a Lustre companion package).
- **Rationale:** Causes module collisions and confusion; the original maintainers may reserve that namespace across multiple packages they own.

### 3.6 Grouping by design pattern
- **Rule:** Partition modules by **business domain** (`app/stock`, `app/billing`), never by:
  - Code kind (`app/constants`, `app/functions`, `app/types`, `app/utilities`)
  - Category theory (`app/functors`, `app/monads`, `app/monoids`, `app/semigroups`)
  - Architectural/OO design patterns (`app/controllers/...`, `app/decorator/...`, `app/model/...`, `app/services/...`, `app/views/...`)

### 3.7 Check-then-assert
- **Rule:** Never check a value's variant/state (e.g., `result.is_ok(data)` or `bool.guard(when: result.is_error(data), ...)`) and then extract it with `let assert Ok(value) = data`.
- **Fix:** Use `case` pattern matching, combinators (`result.try`, `result.map`), or `use value <- result.try(...)`.
- **Rationale:** Preserves type-system coupling between checking and using (preventing mismatches) and can improve performance.

### 3.8 Using `Dynamic` with FFI
- **Rule:** Never use `gleam/dynamic.{type Dynamic}` to type foreign arguments or return values that Gleam's type system cannot directly express (such as an Erlang function accepting `int | float` or a foreign handle/buffer).
- **Fix:** Define a dedicated external type (e.g., `pub type Buffer`) representing the exact expected type.
- **Rationale:** `Dynamic` allows callers to pass *any* value, leading to runtime errors.

### 3.9 Match all variants (avoid catch-all wildcards)
- **Rule:** Avoid wildcard catch-all branches (`_ -> ...`) in `case` expressions over custom types whenever possible.
- **Rationale:** Catch-all patterns disable Gleam's exhaustiveness checking when new variants are added later, allowing outdated logic to silently compile and produce bugs.

```gleam
// Bad: adding a third Role variant silently routes to handle_teacher()
case role {
  Student -> handle_student()
  _ -> handle_teacher()
}

// Good: compiler flags every match site if Role grows
case role {
  Student -> handle_student()
  Teacher -> handle_teacher()
}
```

### 3.10 Category theory overuse
- **Rule:** Avoid complex category-theory abstractions (e.g., generic `Monoid(a)` / `Catamorphism(a, b)` wrapper dictionaries). Solve specific problems with specific, concrete code.
- **Rationale:** Gleam lacks both the language ergonomics for these abstractions and the compiler/runtime optimizations to erase their significant runtime overhead; they also impose high cognitive load contrary to Gleam's simple, concrete style.

*(Note: The source HTML contains a commented-out unpublished `<!-- ## OTP anti-patterns ... TODO -->` block that is not rendered on the live page and therefore omitted as normative guidance.)*

---

# Part 2: Externals Guide

Source: <https://gleam.run/documentation/externals/>

> **Top-level official warning:** **Externals should be used sparingly.** Always prefer Gleam-based solutions, using externals only when there is no suitable alternative for your needs and development constraints.

## 1. What Are Externals & When to Use Them

- **Capabilities:** External types and external functions let Gleam call code in target-runtime languages:
  - **Erlang target:** Erlang, Elixir, LFE, and other BEAM languages.
  - **JavaScript target:** JavaScript and compile-to-JS languages.
- **Performance:** Calling an external function incurs **no additional performance overhead** compared to calling a Gleam function.
- **Disadvantages (why to minimize them):**
  1. **No static analysis / type checking:** The Gleam compiler cannot analyze or type-check external code → runtime errors and bugs become possible.
  2. **Reduced tooling:** The Gleam language server cannot operate across non-Gleam languages → weaker editor assistance.
  3. **Target portability cost:** Makes supporting both Erlang and JavaScript targets harder or impossible.
- **Appropriate use cases:**
  - Accessing an API provided directly by the underlying runtime (e.g., VM memory usage statistics).
  - Reusing existing non-Gleam code when budget/deadlines make a pure-Gleam implementation impractical.
  - Always check first whether an existing Gleam package already solves the problem.

## 2. Defining External Functions

- **Syntax:** A bodiless function annotated with `@external(target, module, function_name)`:
  1. `target`: `erlang` or `javascript`
  2. `module`: exporting module name/path
  3. `function_name`: exported function name

```gleam
@external(erlang, "lists", "reverse")
pub fn reverse_list(list: List(element)) -> List(element)
```

- **Mandatory type annotations:** Argument and return type annotations are **required** (never optional) on external functions.
- **Unverified trust boundary:** The compiler validates callers against your Gleam signature, but **cannot verify** that the external function exists, takes those types, or returns the declared type.
- **Testing guidance:** Write **more unit tests than usual** around external functions.

### 2.1 Multi-target externals
- An external function is only usable on targets for which it has an implementation; calling a JS-only external when compiling to Erlang causes a compile error.
- Stack multiple `@external` attributes on the same function to provide implementations for both targets:

```gleam
@external(erlang, "lists", "reverse")
@external(javascript, "./project_ffi.mjs", "reverse_list")
pub fn reverse_list(list: List(element)) -> List(element)
```

### 2.2 Gleam fallbacks
- A function may define **both** an `@external(...)` attribute **and** a Gleam function body.
- When compiling for a target with an `@external`, the external is used; on any other target, the Gleam implementation is used.
- Ideal when a pure-Gleam implementation works generally, but a target-specific optimized external is desired on one target:

```gleam
@external(erlang, "lists", "reverse")
pub fn reverse_list(list: List(element)) -> List(element) {
  reverse_and_prepend(list, [])
}
```

## 3. Defining External Types

- **Syntax:** Custom type declaration with **no constructors/variants**:

```gleam
pub type ErlangReference
```

- The Gleam type name does not need to match any name in the foreign language.
- Gleam knows nothing about the representation; values cannot be constructed or inspected directly in Gleam and must be created/manipulated exclusively via external functions.
- **Best practice:** Reuse core external types where appropriate (e.g., `gleam/erlang/reference`), or define **narrower, domain-specific external types** (e.g., `TransactionId`, `MessageTag`) when values are only valid for a subset of operations.

## 4. Designing APIs Using Externals

- **Rule:** Do **not** mirror the foreign library's API shape in Gleam. Design the public API as idiomatic Gleam — leveraging Gleam's type system to **make invalid states impossible**, regardless of how it is implemented internally.
- **Concrete example (handle isolation):** Erlang's `zip:open` returns an Erlang `pid()`. Exposing `gleam/erlang/process.Pid` in Gleam lets callers pass arbitrary pids to `zip` functions or treat zip handles as arbitrary processes (runtime errors). Instead, define a dedicated external type (`pub type ZipHandle`) so only valid zip handles can flow between `open` and `extract`:

```gleam
// Bad: leaks underlying Pid representation
pub fn open(zip: BitArray) -> Result(Pid, ZipError)
pub fn extract(zip: Pid, file: String) -> Result(BitArray, ZipError)

// Good: dedicated external handle type prevents misuse at compile time
pub type ZipHandle
pub fn open(zip: BitArray) -> Result(ZipHandle, ZipError)
pub fn extract(zip: ZipHandle, file: String) -> Result(BitArray, ZipError)
```

## 5. Erlang Externals

- Module and function names match Erlang directly (`@external(erlang, "pokemon", "badge_count")`). Any exported public function can be called.
- **Limitation:** Erlang macros are not usable from Gleam.

### Gleam Data Representation in Erlang
*(Any Erlang type not listed below must be represented in Gleam as an external type.)*

| Gleam Type | Erlang Representation | Rules & Pitfalls |
| --- | --- | --- |
| `Bool` | Boolean atoms `true` / `false` | — |
| `Int` | Erlang integer | — |
| `Float` | Erlang float | — |
| `String` | UTF-8 binary (`<<"Hello"/utf8>>`) | **Not** Erlang `string()` (charlist). Convert charlists with `unicode:characters_to_binary/1` or `gleam/erlang/charlist`. |
| `Nil` | Atom `nil` | — |
| `BitArray` | Bit string (`<<30, 56, 10>>`) | — |
| `List(a)` | Proper list (`[1, 2, 3]`) | Elements must be homogeneous. **Improper lists are invalid** in Gleam. |
| Tuple `#(a, b)` | Tuple (`{100, 1.9}`) | — |
| `Result(a, e)` | Tagged tuples `{ok, Val}` / `{error, Err}` | **Bare atoms `ok` or `error` are NOT compatible** with Gleam `Result`. |
| Custom types | Atom (0 fields) or tagged tuple (≥1 fields); `PascalCase` → `snake_case` | E.g., `Guest` → `guest`, `SuperUser(11)` → `{super_user, 11}`. Gleam emits `.hrl` record headers per custom type. |
| `Dict(k, v)` | Erlang map (`#{<<"a"/utf8>> => 1}`) | Keys must share one type; values must share one type. |

## 6. Elixir Externals

- Uses `@external(erlang, ...)` because Elixir targets the BEAM.
- Module name must include the `Elixir.` prefix (`@external(erlang, "Elixir.Pokemon", "badge_count")`).
- Any public function can be called; **Elixir macros are not usable** outside Elixir.
- **Data mapping:** Identical BEAM runtime representations expressed in Elixir syntax:
  - `Bool` ↔ `true`/`false`; `Int` ↔ integer; `Float` ↔ float; `String` ↔ Elixir UTF-8 string (`"..."`); `Nil` ↔ `nil`; `BitArray` ↔ `<<...>>`; `List` ↔ proper homogeneous list; Tuple ↔ `{...}`; `Result` ↔ `{:ok, v}` / `{:error, e}` (bare `:ok`/`:error` incompatible); Custom types ↔ `:snake_case` atoms or `{:snake_case, ...}` tuples (generated `.hrl` headers usable via Elixir's `Record` module); `Dict` ↔ Elixir map `%{...}` (homogeneous key/value types).

## 7. JavaScript Externals

### 7.1 Module paths and ES module rules
- The module argument in `@external(javascript, module, fn)` is emitted into a JS `import` statement.
- For local FFI files, use a path **relative to the Gleam file** containing the `@external` attribute (e.g., from `src/my_app.gleam` to `src/my_app/pokemon.mjs`: `"./my_app/pokemon.mjs"`).
- Any exported JS function can be referenced.
- Follow the target JS runtime's ES module resolution rules (e.g., Node.js may require `.mjs` extensions).

### 7.2 Using Node / npm modules
- Import npm packages with the same bare specifier used in JS (`@external(javascript, "has-flag", "hasFlag")`).
- Gleam has **no built-in `npm` or JS package manager support**; users/projects must configure their JS runtime (`package.json`, `npm install`, etc.).
- **Do not vendor npm dependencies** into packages published to Hex: vendoring prevents dependency deduplication (causing bloat) and makes security audits and patching extremely difficult. Instead, clearly document required Node packages for users.

### 7.3 Importing Gleam modules from JavaScript
- Every Gleam module compiles to an ES module with the same relative path and `.mjs` extension.
- **Same package:** Use the relative `.mjs` path (e.g., `src/code.mjs` → `"./visitor.mjs"`; `src/one/two/three.mjs` → `"../../do/ray/me.mjs"`; `test/hello.mjs` → `"./world.mjs"`).
- **Another Gleam package:** After compilation, all Gleam packages live as sibling directories under the build output root. Import by ascending above the current package root and descending into `<package_name>/<module_path>.mjs` (treating the dependency's `src/` as `<package_name>/`).
  - Example from `src/wibble/wobble.js` to `gleam/option` in `gleam_stdlib`: `"../../gleam_stdlib/gleam/option.mjs"`.
- **Gleam prelude (`gleam.mjs`):** Import as if located at `src/gleam.mjs` (provided internally by the Gleam build tool; do **not** create your own file at that path). For example, from `src/wibble/wobble.mjs`, import from `"../gleam.mjs"`.

### 7.4 Gleam Data in JavaScript (Official Interop API — Since Gleam v1.13)

> **Stability rule:** Since Gleam **v1.13**, compiled JavaScript exposes a dedicated functional API (`BitArray$*`, `List$*`, `Result$*`, `TypeName$*`) for constructing, checking, and deconstructing Gleam data types. Any JS type not listed below must be represented in Gleam as an external type. Use these documented functions and mappings rather than depending on undocumented internal object layouts.

#### Primitive and Direct Mappings

| Gleam Type | JavaScript Representation | Strict Rules & Pitfalls |
| --- | --- | --- |
| `Bool` | `boolean` (`true`, `false`) | — |
| `Int` | `number` | **Must be a whole number** (integer). |
| `Float` | `number` | Gleam has **no syntax for `Infinity` or `NaN` — avoid passing `Infinity` or `NaN`** to Gleam code. |
| `String` | `string` | — |
| `Nil` | `undefined` | Specifically `undefined` (not `null`). |
| Tuple `#(a, b)` | `Array` (`[100, 1.9]`) | **Tuples are immutable — NEVER mutate** an array used as a Gleam tuple (no `items.push(x)`, no `items[i] = x`). |

#### Prelude Constructed Types (from `src/gleam.mjs`)

1. **`BitArray`**
   - Construct: `BitArray$BitArray(new Uint8Array([...]))`
   - Check: `BitArray$isBitArray(value)` → `boolean`
   - Read bytes: `BitArray$data(value)` → `DataView`
   - **Exception pitfall:** `BitArray$data` **throws an exception** if the bit array's bit length is not divisible by 8.

2. **`List`**
   - Construct:
     - `List$Empty()` → `[]`
     - `List$NonEmpty(head, tail)` → `[head, ..tail]` (all elements must have the same type; `tail` must always be a valid list of the same element type).
   - Inspect / Deconstruct:
     - `List$isEmpty(list)` → `boolean`
     - `List$isNonEmpty(list)` → `boolean`
     - `List$NonEmpty$first(list)` → head element (requires non-empty list)
     - `List$NonEmpty$rest(list)` → tail list (requires non-empty list)
   - **Ergonomics recommendation:** Working with Gleam linked lists in JS is verbose; consider passing JS `Array`s via `gleam/javascript/array` (from `gleam_javascript`) and converting to/from `List` in Gleam code.

3. **`Result`**
   - Construct: `Result$Ok(value)`, `Result$Error(error)`
   - Inspect / Deconstruct:
     - `Result$isOk(result)` → `boolean`
     - `Result$isError(result)` → `boolean`
     - `Result$Ok$0(result)` → inner `Ok` value
     - `Result$Error$0(result)` → inner `Error` value
   - **Preconditions:** Every value passed to `Result$*` must be a Gleam `Result`; `Result$Ok$0` must only receive an `Ok`; `Result$Error$0` must only receive an `Error`.

#### Custom Types (from compiled `<module>.mjs`)
For a custom type defined in e.g. `src/school.gleam`:

```gleam
pub type SchoolPerson {
  Teacher(name: String)
  Student(name: String, year: Int)
}
```

Gleam generates and exports these functions from `./school.mjs` (never manually create a `.mjs` file at the compiled Gleam module path):
- **Constructors:** `TypeName$VariantName(...args)` — takes the same arguments as the Gleam variant constructor (e.g., `SchoolPerson$Teacher("Mr Schofield")`, `SchoolPerson$Student("Adam", 7)`).
- **Variant predicates:** `TypeName$isVariantName(value)` — returns `boolean`; input **must** be a `TypeName` value (e.g., `SchoolPerson$isTeacher(x)`).
- **Positional field accessors:** `TypeName$VariantName$0(value)`, `TypeName$VariantName$1(value)`, ... — input **must** be that specific variant.
- **Labelled field accessors:** `TypeName$VariantName$field_label(value)` (when the field is labelled) — input **must** be that specific variant (e.g., `SchoolPerson$Student$name(student)`, `SchoolPerson$Student$year(student)`).
- **Shared-label field accessors:** `TypeName$field_label(value)` — generated when **all** variants have a field with the same label in the **same position**; accepts any variant of `TypeName` (e.g., `SchoolPerson$name(teacher)` and `SchoolPerson$name(student)`).

#### Types Without Literal Syntax (e.g., `Dict`)
- No dedicated `$`-prefixed JS API is generated.
- Import and call the regular compiled Gleam module functions instead (e.g., `from_list` from `gleam_stdlib/gleam/dict.mjs` combined with `to_list` from `gleam_javascript/gleam/javascript/array.mjs` — note: the upstream docs example shows `gleam_stdlib` on the array import line by typo, whereas the prose correctly cites `gleam_javascript`):

```javascript
import { from_list as list_to_dict } from '../gleam_stdlib/gleam/dict.mjs';
import { to_list as array_to_list } from '../gleam_javascript/gleam/javascript/array.mjs';

list_to_dict(array_to_list([
  ["Lucy", 2],
  ["Ada", 1],
]));
```

---

## Scope Notes (What These Two Official Pages Do *Not* Specify)

To keep audit citations strictly grounded in primary docs, note that the two fetched pages do **not** directly document:
- The `@target(erlang)` / `@target(javascript)` conditional compilation attribute (only `@external(target, module, fn)` and Gleam fallback bodies are covered in the Externals guide).
- JavaScript exception throwing/catching across the FFI boundary (other than noting that `BitArray$data` throws on non-byte-aligned bit arrays and that unverified external code can cause runtime errors).
- Pre-v1.13 internal compiled JS class names, prototype/field layouts, or unsafe coercion patterns (the Externals guide documents only the v1.13+ functional interop API and primitive mappings as the supported JS contract).
