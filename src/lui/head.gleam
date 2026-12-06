import gleam/dict.{type Dict}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lui/internal/ffi

pub type Direction {
  Ltr
  Rtl
}

pub type HeadEntry {
  Title(String)
  TitleTemplate(String)
  TitleTemplateFn(fn(String) -> String)
  Meta(name: String, content: String)
  MetaProperty(property: String, content: String)
  MetaKeyed(
    key: String,
    name: Option(String),
    property: Option(String),
    content: String,
  )
  Link(
    rel: String,
    href: String,
    attrs: List(#(String, String)),
    key: Option(String),
  )
  Lang(String)
  Dir(Direction)
  JsonLd(json: String, key: Option(String))
  HtmlClass(String)
  BodyClass(String)
  HtmlData(name: String, value: String)
  BodyData(name: String, value: String)
}

pub type MetaTag {
  MetaTag(
    identity: String,
    name: Option(String),
    property: Option(String),
    content: String,
  )
}

pub type LinkTag {
  LinkTag(
    identity: String,
    rel: String,
    href: String,
    attrs: List(#(String, String)),
  )
}

pub type JsonLdTag {
  JsonLdTag(identity: String, json: String)
}

pub type HeadConflict {
  HeadConflict(slot: String, paths: List(String))
}

pub type HeadNode {
  HeadNode(
    path: String,
    entries: List(HeadEntry),
    reducer: Option(fn(ResolvedHead) -> ResolvedHead),
    children: List(HeadNode),
  )
}

pub type ResolvedHead {
  ResolvedHead(
    title: Option(String),
    lang: Option(String),
    dir: Option(Direction),
    metas: List(MetaTag),
    links: List(LinkTag),
    json_lds: List(JsonLdTag),
    html_classes: List(String),
    body_classes: List(String),
    html_data: List(#(String, String)),
    body_data: List(#(String, String)),
    conflicts: List(HeadConflict),
  )
}

const empty_resolved_const =
  ResolvedHead(
    title: None,
    lang: None,
    dir: None,
    metas: [],
    links: [],
    json_lds: [],
    html_classes: [],
    body_classes: [],
    html_data: [],
    body_data: [],
    conflicts: [],
  )

pub fn empty_resolved() -> ResolvedHead {
  empty_resolved_const
}

/// Apply a title template string (e.g. `"%s | MyApp"`) to a child title.
pub fn apply_template(template: String, title: String) -> String {
  string.replace(in: template, each: "%s", with: title)
}

/// Fold a flat ancestor-to-descendant list of `HeadEntry` values into a `ResolvedHead`.
pub fn fold_head(entries: List(HeadEntry)) -> ResolvedHead {
  let acc =
    FlatAcc(
      title: None,
      template: None,
      lang: None,
      dir: None,
      metas: [],
      links: [],
      json_lds: [],
      html_classes: [],
      body_classes: [],
      html_data: [],
      body_data: [],
    )
  let final = list.fold(entries, acc, apply_flat_entry)
  ResolvedHead(
    title: final.title,
    lang: final.lang,
    dir: final.dir,
    metas: final.metas,
    links: final.links,
    json_lds: final.json_lds,
    html_classes: final.html_classes,
    body_classes: final.body_classes,
    html_data: final.html_data,
    body_data: final.body_data,
    conflicts: [],
  )
}

type FlatAcc {
  FlatAcc(
    title: Option(String),
    template: Option(fn(String) -> String),
    lang: Option(String),
    dir: Option(Direction),
    metas: List(MetaTag),
    links: List(LinkTag),
    json_lds: List(JsonLdTag),
    html_classes: List(String),
    body_classes: List(String),
    html_data: List(#(String, String)),
    body_data: List(#(String, String)),
  )
}

fn compose_template(
  outer: Option(fn(String) -> String),
  inner: fn(String) -> String,
) -> fn(String) -> String {
  case outer {
    None -> inner
    Some(outer_fn) -> fn(t) { outer_fn(inner(t)) }
  }
}

fn apply_flat_entry(acc: FlatAcc, entry: HeadEntry) -> FlatAcc {
  case entry {
    Title(raw) -> {
      let resolved = case acc.template {
        None -> raw
        Some(tpl) -> tpl(raw)
      }
      FlatAcc(..acc, title: Some(resolved))
    }
    TitleTemplate(tpl) ->
      FlatAcc(
        ..acc,
        template: Some(
          compose_template(acc.template, fn(t) { apply_template(tpl, t) }),
        ),
      )
    TitleTemplateFn(f) ->
      FlatAcc(..acc, template: Some(compose_template(acc.template, f)))
    Meta(name, content) -> {
      let tag =
        MetaTag(
          identity: "meta name:" <> name,
          name: Some(name),
          property: None,
          content: content,
        )
      FlatAcc(..acc, metas: upsert_meta(acc.metas, tag))
    }
    MetaProperty(property, content) -> {
      let tag =
        MetaTag(
          identity: "meta property:" <> property,
          name: None,
          property: Some(property),
          content: content,
        )
      FlatAcc(..acc, metas: upsert_meta(acc.metas, tag))
    }
    MetaKeyed(key, name, property, content) -> {
      let tag =
        MetaTag(
          identity: "meta key:" <> key,
          name: name,
          property: property,
          content: content,
        )
      FlatAcc(..acc, metas: upsert_meta(acc.metas, tag))
    }
    Link(rel, href, attrs, key) -> {
      let id = link_identity(rel, href, key)
      let tag = LinkTag(identity: id, rel: rel, href: href, attrs: attrs)
      FlatAcc(..acc, links: upsert_link(acc.links, tag))
    }
    Lang(code) -> FlatAcc(..acc, lang: Some(code))
    Dir(d) -> FlatAcc(..acc, dir: Some(d))
    JsonLd(json, key) -> {
      let id = json_ld_identity(json, key)
      let tag = JsonLdTag(identity: id, json: json)
      FlatAcc(..acc, json_lds: upsert_json_ld(acc.json_lds, tag))
    }
    HtmlClass(raw) ->
      FlatAcc(..acc, html_classes: append_tokens(acc.html_classes, raw))
    BodyClass(raw) ->
      FlatAcc(..acc, body_classes: append_tokens(acc.body_classes, raw))
    HtmlData(name, value) ->
      case is_valid_data_attr(name) {
        True ->
          FlatAcc(..acc, html_data: upsert_pair(acc.html_data, name, value))
        False -> acc
      }
    BodyData(name, value) ->
      case is_valid_data_attr(name) {
        True ->
          FlatAcc(..acc, body_data: upsert_pair(acc.body_data, name, value))
        False -> acc
      }
  }
}

/// Bottom-up, path-ordered head tree fold matching `@effect/ui` conflict & template rules.
pub fn fold_head_tree(root: HeadNode) -> ResolvedHead {
  case root {
    HeadNode(_, [], None, []) -> empty_resolved_const
    HeadNode(_, [Title(t)], None, []) ->
      ResolvedHead(..empty_resolved_const, title: Some(t))
    _ -> {
      let folded = visit_node(root)
      to_resolved(folded)
    }
  }
}

type SlotVal(a) {
  SlotUnset
  SlotSet(value: a, sig: String, path: String)
  SlotConflicted(paths: List(String))
}

type TreeState {
  TreeState(
    title: SlotVal(String),
    lang: SlotVal(String),
    dir: SlotVal(Direction),
    metas: Dict(String, SlotVal(MetaTag)),
    meta_order: List(String),
    links: Dict(String, SlotVal(LinkTag)),
    link_order: List(String),
    json_lds: Dict(String, SlotVal(JsonLdTag)),
    json_ld_order: List(String),
    html_classes: List(String),
    body_classes: List(String),
    html_data: Dict(String, SlotVal(String)),
    html_data_order: List(String),
    body_data: Dict(String, SlotVal(String)),
    body_data_order: List(String),
  )
}

fn empty_tree_state() -> TreeState {
  TreeState(
    title: SlotUnset,
    lang: SlotUnset,
    dir: SlotUnset,
    metas: dict.new(),
    meta_order: [],
    links: dict.new(),
    link_order: [],
    json_lds: dict.new(),
    json_ld_order: [],
    html_classes: [],
    body_classes: [],
    html_data: dict.new(),
    html_data_order: [],
    body_data: dict.new(),
    body_data_order: [],
  )
}

@external(javascript, "../lui_dom_ffi.mjs", "enable_dom_head")
fn enable_dom_head() -> fn(ResolvedHead) -> Nil

/// Register the head fold/signature engine and browser DOM head manager lazily.
pub fn register_engine() -> Nil {
  ffi.register_head_engine(
    fold_head_tree,
    resolved_signature,
    enable_dom_head(),
  )
}

fn visit_node(node: HeadNode) -> TreeState {
  let #(own_state, own_template) = collect_own_entries(node.path, node.entries)

  let combined = case node.children {
    [] -> own_state
    [single] -> {
      let merged_children = visit_node(single)
      combine_own_and_children(own_state, own_template, merged_children)
    }
    children -> {
      let sorted_children =
        ffi.sort_list(children, fn(a, b) { ffi.str_cmp_int(a.path, b.path) })
      let child_states = list.map(sorted_children, visit_node)
      let merged_children =
        list.fold(child_states, empty_tree_state(), merge_siblings)
      combine_own_and_children(own_state, own_template, merged_children)
    }
  }

  case node.reducer {
    None -> combined
    Some(reduce_fn) -> {
      let reduced = reduce_fn(to_resolved(combined))
      from_reduced(node.path, combined, reduced)
    }
  }
}

fn combine_own_and_children(
  own_state: TreeState,
  own_template: Option(fn(String) -> String),
  merged_children: TreeState,
) -> TreeState {
  // Title rule: own TitleTemplate applies ONLY to descendant title, never own Title.
  let combined_title = case merged_children.title {
    SlotUnset -> own_state.title
    SlotSet(child_title, _sig, path) ->
      case own_template {
        None -> SlotSet(child_title, child_title, path)
        Some(tpl) -> {
          let next = tpl(child_title)
          SlotSet(next, next, path)
        }
      }
    SlotConflicted(paths) -> SlotConflicted(paths)
  }

  // For non-title slots: descendant overrides ancestor.
  TreeState(
    title: combined_title,
    lang: override_slot(own_state.lang, merged_children.lang),
    dir: override_slot(own_state.dir, merged_children.dir),
    metas: override_dict(own_state.metas, merged_children.metas),
    meta_order: union_order(own_state.meta_order, merged_children.meta_order),
    links: override_dict(own_state.links, merged_children.links),
    link_order: union_order(own_state.link_order, merged_children.link_order),
    json_lds: override_dict(own_state.json_lds, merged_children.json_lds),
    json_ld_order: union_order(
      own_state.json_ld_order,
      merged_children.json_ld_order,
    ),
    html_classes: union_order(
      own_state.html_classes,
      merged_children.html_classes,
    ),
    body_classes: union_order(
      own_state.body_classes,
      merged_children.body_classes,
    ),
    html_data: override_dict(own_state.html_data, merged_children.html_data),
    html_data_order: union_order(
      own_state.html_data_order,
      merged_children.html_data_order,
    ),
    body_data: override_dict(own_state.body_data, merged_children.body_data),
    body_data_order: union_order(
      own_state.body_data_order,
      merged_children.body_data_order,
    ),
  )
}

fn collect_own_entries(
  path: String,
  entries: List(HeadEntry),
) -> #(TreeState, Option(fn(String) -> String)) {
  list.fold(entries, #(empty_tree_state(), None), fn(acc, entry) {
    let #(st, tpl) = acc
    case entry {
      Title(t) -> #(TreeState(..st, title: SlotSet(t, t, path)), tpl)
      TitleTemplate(t) -> #(st, Some(fn(below) { apply_template(t, below) }))
      TitleTemplateFn(f) -> #(st, Some(f))
      Meta(name, content) -> {
        let id = "meta name:" <> name
        let tag = MetaTag(id, Some(name), None, content)
        #(
          TreeState(
            ..st,
            metas: dict.insert(st.metas, id, SlotSet(tag, meta_sig(tag), path)),
            meta_order: add_unique(st.meta_order, id),
          ),
          tpl,
        )
      }
      MetaProperty(property, content) -> {
        let id = "meta property:" <> property
        let tag = MetaTag(id, None, Some(property), content)
        #(
          TreeState(
            ..st,
            metas: dict.insert(st.metas, id, SlotSet(tag, meta_sig(tag), path)),
            meta_order: add_unique(st.meta_order, id),
          ),
          tpl,
        )
      }
      MetaKeyed(key, name, property, content) -> {
        let id = "meta key:" <> key
        let tag = MetaTag(id, name, property, content)
        #(
          TreeState(
            ..st,
            metas: dict.insert(st.metas, id, SlotSet(tag, meta_sig(tag), path)),
            meta_order: add_unique(st.meta_order, id),
          ),
          tpl,
        )
      }
      Link(rel, href, attrs, key) -> {
        let id = link_identity(rel, href, key)
        let tag = LinkTag(id, rel, href, attrs)
        #(
          TreeState(
            ..st,
            links: dict.insert(st.links, id, SlotSet(tag, link_sig(tag), path)),
            link_order: add_unique(st.link_order, id),
          ),
          tpl,
        )
      }
      Lang(code) -> #(TreeState(..st, lang: SlotSet(code, code, path)), tpl)
      Dir(d) -> #(TreeState(..st, dir: SlotSet(d, dir_str(d), path)), tpl)
      JsonLd(json, key) -> {
        let id = json_ld_identity(json, key)
        let tag = JsonLdTag(id, json)
        #(
          TreeState(
            ..st,
            json_lds: dict.insert(st.json_lds, id, SlotSet(tag, json, path)),
            json_ld_order: add_unique(st.json_ld_order, id),
          ),
          tpl,
        )
      }
      HtmlClass(raw) -> #(
        TreeState(..st, html_classes: append_tokens(st.html_classes, raw)),
        tpl,
      )
      BodyClass(raw) -> #(
        TreeState(..st, body_classes: append_tokens(st.body_classes, raw)),
        tpl,
      )
      HtmlData(name, value) ->
        case is_valid_data_attr(name) {
          True -> #(
            TreeState(
              ..st,
              html_data: dict.insert(
                st.html_data,
                name,
                SlotSet(value, value, path),
              ),
              html_data_order: add_unique(st.html_data_order, name),
            ),
            tpl,
          )
          False -> acc
        }
      BodyData(name, value) ->
        case is_valid_data_attr(name) {
          True -> #(
            TreeState(
              ..st,
              body_data: dict.insert(
                st.body_data,
                name,
                SlotSet(value, value, path),
              ),
              body_data_order: add_unique(st.body_data_order, name),
            ),
            tpl,
          )
          False -> acc
        }
    }
  })
}

fn merge_slot(a: SlotVal(x), b: SlotVal(x)) -> SlotVal(x) {
  case a, b {
    SlotUnset, other -> other
    other, SlotUnset -> other
    SlotSet(val_a, sig_a, path_a), SlotSet(_val_b, sig_b, path_b) ->
      case sig_a == sig_b {
        True -> SlotSet(val_a, sig_a, path_a)
        False -> SlotConflicted(add_unique([path_a], path_b))
      }
    SlotConflicted(paths), SlotSet(_v, _s, path_b) ->
      SlotConflicted(add_unique(paths, path_b))
    SlotSet(_v, _s, path_a), SlotConflicted(paths) ->
      SlotConflicted(
        add_unique([path_a], case paths {
          [first, ..] -> first
          [] -> path_a
        }),
      )
    SlotConflicted(pa), SlotConflicted(pb) ->
      SlotConflicted(union_order(pa, pb))
  }
}

fn merge_slot_dicts(
  a: Dict(String, SlotVal(x)),
  b: Dict(String, SlotVal(x)),
) -> Dict(String, SlotVal(x)) {
  dict.fold(b, a, fn(acc, key, val_b) {
    case dict.get(acc, key) {
      Error(_) -> dict.insert(acc, key, val_b)
      Ok(val_a) -> dict.insert(acc, key, merge_slot(val_a, val_b))
    }
  })
}

fn merge_siblings(a: TreeState, b: TreeState) -> TreeState {
  TreeState(
    title: merge_slot(a.title, b.title),
    lang: merge_slot(a.lang, b.lang),
    dir: merge_slot(a.dir, b.dir),
    metas: merge_slot_dicts(a.metas, b.metas),
    meta_order: union_order(a.meta_order, b.meta_order),
    links: merge_slot_dicts(a.links, b.links),
    link_order: union_order(a.link_order, b.link_order),
    json_lds: merge_slot_dicts(a.json_lds, b.json_lds),
    json_ld_order: union_order(a.json_ld_order, b.json_ld_order),
    html_classes: union_order(a.html_classes, b.html_classes),
    body_classes: union_order(a.body_classes, b.body_classes),
    html_data: merge_slot_dicts(a.html_data, b.html_data),
    html_data_order: union_order(a.html_data_order, b.html_data_order),
    body_data: merge_slot_dicts(a.body_data, b.body_data),
    body_data_order: union_order(a.body_data_order, b.body_data_order),
  )
}

fn override_slot(ancestor: SlotVal(x), descendant: SlotVal(x)) -> SlotVal(x) {
  case descendant {
    SlotUnset -> ancestor
    other -> other
  }
}

fn override_dict(
  ancestor: Dict(String, SlotVal(x)),
  descendant: Dict(String, SlotVal(x)),
) -> Dict(String, SlotVal(x)) {
  dict.fold(descendant, ancestor, fn(acc, key, val) {
    case val {
      SlotUnset -> acc
      _ -> dict.insert(acc, key, val)
    }
  })
}

fn from_reduced(
  path: String,
  prev: TreeState,
  reduced: ResolvedHead,
) -> TreeState {
  let title = case reduced.title {
    Some(t) -> SlotSet(t, t, path)
    None ->
      case prev.title {
        SlotConflicted(paths) -> SlotConflicted(paths)
        _ -> SlotUnset
      }
  }
  let lang = case reduced.lang {
    Some(l) -> SlotSet(l, l, path)
    None ->
      case prev.lang {
        SlotConflicted(paths) -> SlotConflicted(paths)
        _ -> SlotUnset
      }
  }
  let dir = case reduced.dir {
    Some(d) -> SlotSet(d, dir_str(d), path)
    None ->
      case prev.dir {
        SlotConflicted(paths) -> SlotConflicted(paths)
        _ -> SlotUnset
      }
  }
  let metas =
    list.fold(reduced.metas, dict.new(), fn(acc, m) {
      dict.insert(acc, m.identity, SlotSet(m, meta_sig(m), path))
    })
  let links =
    list.fold(reduced.links, dict.new(), fn(acc, l) {
      dict.insert(acc, l.identity, SlotSet(l, link_sig(l), path))
    })
  let json_lds =
    list.fold(reduced.json_lds, dict.new(), fn(acc, j) {
      dict.insert(acc, j.identity, SlotSet(j, j.json, path))
    })
  let html_data =
    list.fold(reduced.html_data, dict.new(), fn(acc, pair) {
      dict.insert(acc, pair.0, SlotSet(pair.1, pair.1, path))
    })
  let body_data =
    list.fold(reduced.body_data, dict.new(), fn(acc, pair) {
      dict.insert(acc, pair.0, SlotSet(pair.1, pair.1, path))
    })
  TreeState(
    title: title,
    lang: lang,
    dir: dir,
    metas: metas,
    meta_order: list.map(reduced.metas, fn(m) { m.identity }),
    links: links,
    link_order: list.map(reduced.links, fn(l) { l.identity }),
    json_lds: json_lds,
    json_ld_order: list.map(reduced.json_lds, fn(j) { j.identity }),
    html_classes: reduced.html_classes,
    body_classes: reduced.body_classes,
    html_data: html_data,
    html_data_order: list.map(reduced.html_data, fn(p) { p.0 }),
    body_data: body_data,
    body_data_order: list.map(reduced.body_data, fn(p) { p.0 }),
  )
}

fn to_resolved(st: TreeState) -> ResolvedHead {
  let conflicts = []
  let #(title, conflicts) = unpack_slot("title", st.title, conflicts)
  let #(lang, conflicts) = unpack_slot("lang", st.lang, conflicts)
  let #(dir, conflicts) = unpack_slot("dir", st.dir, conflicts)
  let #(metas, conflicts) = unpack_dict(st.meta_order, st.metas, conflicts)
  let #(links, conflicts) = unpack_dict(st.link_order, st.links, conflicts)
  let #(json_lds, conflicts) =
    unpack_dict(st.json_ld_order, st.json_lds, conflicts)
  let #(html_data, conflicts) =
    unpack_pairs("html ", st.html_data_order, st.html_data, conflicts)
  let #(body_data, conflicts) =
    unpack_pairs("body ", st.body_data_order, st.body_data, conflicts)
  ResolvedHead(
    title: title,
    lang: lang,
    dir: dir,
    metas: metas,
    links: links,
    json_lds: json_lds,
    html_classes: st.html_classes,
    body_classes: st.body_classes,
    html_data: html_data,
    body_data: body_data,
    conflicts: list.reverse(conflicts),
  )
}

fn unpack_slot(
  slot: String,
  val: SlotVal(a),
  conflicts: List(HeadConflict),
) -> #(Option(a), List(HeadConflict)) {
  case val {
    SlotUnset -> #(None, conflicts)
    SlotSet(v, _sig, _path) -> #(Some(v), conflicts)
    SlotConflicted(paths) -> #(None, [HeadConflict(slot, paths), ..conflicts])
  }
}

fn unpack_dict(
  order: List(String),
  table: Dict(String, SlotVal(a)),
  conflicts: List(HeadConflict),
) -> #(List(a), List(HeadConflict)) {
  let #(items, next_conflicts) =
    list.fold(order, #([], conflicts), fn(acc, key) {
      let #(out, conf) = acc
      case dict.get(table, key) {
        Ok(SlotSet(v, _sig, _path)) -> #([v, ..out], conf)
        Ok(SlotConflicted(paths)) -> #(out, [HeadConflict(key, paths), ..conf])
        _ -> acc
      }
    })
  #(list.reverse(items), next_conflicts)
}

fn unpack_pairs(
  prefix: String,
  order: List(String),
  table: Dict(String, SlotVal(String)),
  conflicts: List(HeadConflict),
) -> #(List(#(String, String)), List(HeadConflict)) {
  let #(items, next_conflicts) =
    list.fold(order, #([], conflicts), fn(acc, key) {
      let #(out, conf) = acc
      case dict.get(table, key) {
        Ok(SlotSet(v, _sig, _path)) -> #([#(key, v), ..out], conf)
        Ok(SlotConflicted(paths)) -> #(out, [
          HeadConflict(prefix <> key, paths),
          ..conf
        ])
        _ -> acc
      }
    })
  #(list.reverse(items), next_conflicts)
}

/// Stable deterministic signature of a `ResolvedHead` used by runtime to skip no-op `apply_head` calls.
pub fn resolved_signature(head: ResolvedHead) -> String {
  case
    head.lang,
    head.dir,
    head.metas,
    head.links,
    head.json_lds,
    head.html_classes,
    head.body_classes,
    head.html_data,
    head.body_data
  {
    None, None, [], [], [], [], [], [], [] ->
      option.unwrap(head.title, "")
      <> "\u{0000}\u{0000}\u{0000}\u{0000}\u{0000}\u{0000}\u{0000}\u{0000}\u{0000}"
    _, _, _, _, _, _, _, _, _ -> {
      let title_s = option.unwrap(head.title, "")
      let lang_s = option.unwrap(head.lang, "")
      let dir_s = case head.dir {
        None -> ""
        Some(d) -> dir_str(d)
      }
      let metas_s =
        head.metas
        |> list.map(meta_sig)
        |> string.join("\u{0001}")
      let links_s =
        head.links
        |> list.map(link_sig)
        |> string.join("\u{0001}")
      let json_s =
        head.json_lds
        |> list.map(fn(j) { j.identity <> "=" <> j.json })
        |> string.join("\u{0001}")
      let hc_s = string.join(head.html_classes, " ")
      let bc_s = string.join(head.body_classes, " ")
      let hd_s =
        head.html_data
        |> list.map(fn(p) { p.0 <> "=" <> p.1 })
        |> string.join("\u{0001}")
      let bd_s =
        head.body_data
        |> list.map(fn(p) { p.0 <> "=" <> p.1 })
        |> string.join("\u{0001}")
      string.join(
        [
          title_s,
          lang_s,
          dir_s,
          metas_s,
          links_s,
          json_s,
          hc_s,
          bc_s,
          hd_s,
          bd_s,
        ],
        "\u{0000}",
      )
    }
  }
}

// --- Internal Helpers ---

fn dir_str(d: Direction) -> String {
  case d {
    Ltr -> "ltr"
    Rtl -> "rtl"
  }
}

fn meta_sig(m: MetaTag) -> String {
  m.identity
  <> "\u{0002}"
  <> option.unwrap(m.name, "")
  <> "\u{0002}"
  <> option.unwrap(m.property, "")
  <> "\u{0002}"
  <> m.content
}

fn link_sig(l: LinkTag) -> String {
  let attrs_s =
    l.attrs
    |> ffi.sort_list(fn(a, b) { ffi.str_cmp_int(a.0, b.0) })
    |> list.map(fn(p) { p.0 <> "=" <> p.1 })
    |> string.join("\u{0003}")
  l.identity
  <> "\u{0002}"
  <> l.rel
  <> "\u{0002}"
  <> l.href
  <> "\u{0002}"
  <> attrs_s
}

fn link_identity(rel: String, href: String, key: Option(String)) -> String {
  case rel == "canonical", key {
    True, _ -> "link canonical"
    False, Some(k) -> "link key:" <> k
    False, None -> "link " <> rel <> " " <> href
  }
}

fn json_ld_identity(json: String, key: Option(String)) -> String {
  case key {
    Some(k) -> "jsonld key:" <> k
    None -> "jsonld " <> json
  }
}

fn is_valid_data_attr(name: String) -> Bool {
  string.starts_with(name, "data-") && name != "data-eui"
}

fn upsert_meta(list_in: List(MetaTag), tag: MetaTag) -> List(MetaTag) {
  let #(found, rev) =
    list.fold(list_in, #(False, []), fn(acc, item) {
      case item.identity == tag.identity {
        True -> #(True, [tag, ..acc.1])
        False -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([tag, ..rev])
  }
}

fn upsert_link(list_in: List(LinkTag), tag: LinkTag) -> List(LinkTag) {
  let #(found, rev) =
    list.fold(list_in, #(False, []), fn(acc, item) {
      case item.identity == tag.identity {
        True -> #(True, [tag, ..acc.1])
        False -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([tag, ..rev])
  }
}

fn upsert_json_ld(list_in: List(JsonLdTag), tag: JsonLdTag) -> List(JsonLdTag) {
  let #(found, rev) =
    list.fold(list_in, #(False, []), fn(acc, item) {
      case item.identity == tag.identity {
        True -> #(True, [tag, ..acc.1])
        False -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([tag, ..rev])
  }
}

fn upsert_pair(
  list_in: List(#(String, String)),
  key: String,
  value: String,
) -> List(#(String, String)) {
  let #(found, rev) =
    list.fold(list_in, #(False, []), fn(acc, item) {
      case item.0 == key {
        True -> #(True, [#(key, value), ..acc.1])
        False -> #(acc.0, [item, ..acc.1])
      }
    })
  case found {
    True -> list.reverse(rev)
    False -> list.reverse([#(key, value), ..rev])
  }
}

fn add_unique(xs: List(String), item: String) -> List(String) {
  case list.contains(xs, item) {
    True -> xs
    False -> list.append(xs, [item])
  }
}

fn union_order(a: List(String), b: List(String)) -> List(String) {
  list.fold(b, a, add_unique)
}

fn append_tokens(existing: List(String), raw: String) -> List(String) {
  raw
  |> string.split(" ")
  |> list.flat_map(fn(s) { string.split(s, "\t") })
  |> list.flat_map(fn(s) { string.split(s, "\n") })
  |> list.map(string.trim)
  |> list.filter(fn(t) { t != "" })
  |> list.fold(existing, add_unique)
}
