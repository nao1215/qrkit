//// Bit-level writer used by the standard QR encoder.

import gleam/bit_array
import gleam/int
import gleam/list
import qrkit/internal/util

pub opaque type BitStream {
  BitStream(parts: List(BitArray), length_bits: Int)
}

pub fn new() -> BitStream {
  BitStream([], 0)
}

pub fn length_bits(stream: BitStream) -> Int {
  let BitStream(_, length_bits) = stream
  length_bits
}

pub fn append_bits(stream: BitStream, value: Int, size bits: Int) -> BitStream {
  let BitStream(parts, length_bits) = stream
  BitStream([<<value:size(bits)>>, ..parts], length_bits + bits)
}

pub fn append_bytes(stream: BitStream, bytes: BitArray) -> BitStream {
  let BitStream(parts, length_bits) = stream
  BitStream([bytes, ..parts], length_bits + bit_array.bit_size(bytes))
}

/// The data codewords of a symbol that holds `capacity` bits: `stream`, a
/// terminator of up to `terminator` zero bits, zeros up to a whole codeword,
/// then the pad codewords 0xEC and 0x11 in turn. `stream` must fit.
///
/// The final data codeword of Micro QR M1, M3-L and M3-M holds only 4 bits,
/// and ISO/IEC 18004 7.4.10 pads it with 0000. A pad codeword there would put
/// bits into the error correction input that the symbol never carries, and a
/// reader would see one codeword error.
pub fn to_codewords(
  stream: BitStream,
  capacity capacity: Int,
  terminator terminator: Int,
) -> List(Int) {
  let remaining = capacity - length_bits(stream)
  let aligned =
    append_bits(stream, 0, size: int.min(remaining, terminator))
    |> pad_to_byte_boundary
  let missing = capacity / 8 - length_bits(aligned) / 8
  let padded =
    int.range(from: 0, to: int.max(missing, 0), with: aligned, run: fn(acc, i) {
      case i % 2 {
        0 -> append_bits(acc, 0xEC, size: 8)
        _ -> append_bits(acc, 0x11, size: 8)
      }
    })
  append_bits(padded, 0, size: int.max(capacity - length_bits(padded), 0))
  |> pad_to_byte_boundary
  |> to_bit_array
  |> to_byte_list([])
}

fn pad_to_byte_boundary(stream: BitStream) -> BitStream {
  append_bits(stream, 0, size: { 8 - length_bits(stream) % 8 } % 8)
}

pub fn to_bit_array(stream: BitStream) -> BitArray {
  let BitStream(parts, _) = stream
  parts |> list.reverse |> bit_array.concat
}

fn to_byte_list(bits: BitArray, acc: List(Int)) -> List(Int) {
  case bits {
    <<byte, rest:bytes>> -> to_byte_list(rest, [byte, ..acc])
    _ -> list.reverse(acc)
  }
}

/// The bits of `bytes`, most significant bit of each byte first.
pub fn bytes_to_bits(bytes: List(Int)) -> List(Bool) {
  bytes
  |> list.fold([], fn(acc, byte) {
    [
      util.bit_at(byte, 0),
      util.bit_at(byte, 1),
      util.bit_at(byte, 2),
      util.bit_at(byte, 3),
      util.bit_at(byte, 4),
      util.bit_at(byte, 5),
      util.bit_at(byte, 6),
      util.bit_at(byte, 7),
      ..acc
    ]
  })
  |> list.reverse
}

/// Group `bits` into bytes, most significant bit first. A final group of
/// fewer than 8 bits is dropped.
pub fn bits_to_bytes(bits: List(Bool)) -> List(Int) {
  list.sized_chunk(bits, 8)
  |> list.filter(fn(chunk) { list.length(chunk) == 8 })
  |> list.map(bits_to_int)
}

/// The unsigned integer `bits` spell, most significant bit first.
pub fn bits_to_int(bits: List(Bool)) -> Int {
  list.fold(bits, 0, fn(acc, bit) { acc * 2 + util.bool_to_int(bit) })
}
