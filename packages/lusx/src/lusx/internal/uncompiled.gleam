/// Uncompiled runtime fallback for `lusx.style(decls)` (used by `gleam test`).
/// Zero dependency on `lusx/internal/catalog` or `lusx/internal/planner`.
import gleam/list
import lusx/internal/fold.{type FoldResult, StaticSlot, TombstoneSlot}
import lusx/internal/ir
import lusx/s.{type Decl}

pub fn compile_style(decls: List(Decl)) -> FoldResult {
  decls
  |> list.map(s.to_ir)
  |> fold.fold_decls(ir.DarkMedia)
}

pub fn fold_to_slot_entries(
  decls: List(Decl),
) -> List(#(String, Bool, String)) {
  let res = compile_style(decls)
  list.map(res.slots, fn(entry) {
    let #(key, slot) = entry
    case slot {
      StaticSlot(cls) -> #(key, True, cls)
      TombstoneSlot -> #(key, False, "")
    }
  })
}
