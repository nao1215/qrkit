//// Small helpers shared by qrkit internal modules.

import gleam/int
import gleam/list
import gleam/string

pub fn at(list: List(a), index: Int) -> Result(a, Nil) {
  case list, index {
    _, i if i < 0 -> Error(Nil)
    [first, ..], 0 -> Ok(first)
    [_, ..rest], i -> at(rest, i - 1)
    [], _ -> Error(Nil)
  }
}

pub fn at_or(list: List(a), index: Int, default default: a) -> a {
  case at(list, index) {
    Ok(value) -> value
    Error(_) -> default
  }
}

pub fn characters(text: String) -> List(String) {
  text
  |> string.to_utf_codepoints
  |> list.map(fn(codepoint) { string.from_utf_codepoints([codepoint]) })
}

/// Whether bit `index` (0 is the least significant) of `value` is set.
pub fn bit_at(value: Int, index: Int) -> Bool {
  int.bitwise_and(int.bitwise_shift_right(value, index), 1) == 1
}

pub fn bool_to_int(value: Bool) -> Int {
  case value {
    True -> 1
    False -> 0
  }
}

/// The length of the first of `rows`, or 0 when there is none.
pub fn row_width(rows: List(List(Bool))) -> Int {
  case rows {
    [first, ..] -> list.length(first)
    [] -> 0
  }
}

/// `numerator / denominator` rounded up, for a positive `denominator`.
pub fn divide_up(numerator: Int, denominator: Int) -> Int {
  { numerator + denominator - 1 } / denominator
}

/// Surround `rows` with `margin` light modules on every side.
pub fn pad_rows(rows: List(List(Bool)), margin: Int) -> List(List(Bool)) {
  let padded_row = list.repeat(False, row_width(rows) + margin * 2)
  let body =
    rows
    |> list.map(fn(row) {
      list.append(
        list.repeat(False, margin),
        list.append(row, list.repeat(False, margin)),
      )
    })
  list.append(
    list.repeat(padded_row, margin),
    list.append(body, list.repeat(padded_row, margin)),
  )
}
