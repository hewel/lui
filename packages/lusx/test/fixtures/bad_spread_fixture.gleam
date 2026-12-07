import lusx
import lusx/c
import lusx/s

pub fn spread_style() -> lusx.Style {
  let tail = [s.bg(c.blue_600), s.text_sm]
  lusx.style([s.p(4), s.flex, ..tail])
}
