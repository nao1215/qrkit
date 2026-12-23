//// Standard QR Code version and capacity tables.

import qrkit/internal/error.{type EncodeError, DataExceedsCapacity}
import qrkit/internal/types.{type ErrorCorrection, High, Low, Medium, Quartile}
import qrkit/internal/util

const total_codewords_table = [
  0, 26, 44, 70, 100, 134, 172, 196, 242, 292, 346, 404, 466, 532, 581, 655, 733,
  815, 901, 991, 1085, 1156, 1258, 1364, 1474, 1588, 1706, 1828, 1921, 2051,
  2185, 2323, 2465, 2611, 2761, 2876, 3034, 3196, 3362, 3532, 3706,
]

const ec_blocks_table = [
  1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 1, 2, 2, 4, 1, 2, 4, 4, 2, 4, 4, 4, 2, 4,
  6, 5, 2, 4, 6, 6, 2, 5, 8, 8, 4, 5, 8, 8, 4, 5, 8, 11, 4, 8, 10, 11, 4, 9, 12,
  16, 4, 9, 16, 16, 6, 10, 12, 18, 6, 10, 17, 16, 6, 11, 16, 19, 6, 13, 18, 21,
  7, 14, 21, 25, 8, 16, 20, 25, 8, 17, 23, 25, 9, 17, 23, 34, 9, 18, 25, 30, 10,
  20, 27, 32, 12, 21, 29, 35, 12, 23, 34, 37, 12, 25, 34, 40, 13, 26, 35, 42, 14,
  28, 38, 45, 15, 29, 40, 48, 16, 31, 43, 51, 17, 33, 45, 54, 18, 35, 48, 57, 19,
  37, 51, 60, 19, 38, 53, 63, 20, 40, 56, 66, 21, 43, 59, 70, 22, 45, 62, 74, 24,
  47, 65, 77, 25, 49, 68, 81,
]

const ec_codewords_table = [
  7, 10, 13, 17, 10, 16, 22, 28, 15, 26, 36, 44, 20, 36, 52, 64, 26, 48, 72, 88,
  36, 64, 96, 112, 40, 72, 108, 130, 48, 88, 132, 156, 60, 110, 160, 192, 72,
  130, 192, 224, 80, 150, 224, 264, 96, 176, 260, 308, 104, 198, 288, 352, 120,
  216, 320, 384, 132, 240, 360, 432, 144, 280, 408, 480, 168, 308, 448, 532, 180,
  338, 504, 588, 196, 364, 546, 650, 224, 416, 600, 700, 224, 442, 644, 750, 252,
  476, 690, 816, 270, 504, 750, 900, 300, 560, 810, 960, 312, 588, 870, 1050,
  336, 644, 952, 1110, 360, 700, 1020, 1200, 390, 728, 1050, 1260, 420, 784,
  1140, 1350, 450, 812, 1200, 1440, 480, 868, 1290, 1530, 510, 924, 1350, 1620,
  540, 980, 1440, 1710, 570, 1036, 1530, 1800, 570, 1064, 1590, 1890, 600, 1120,
  1680, 1980, 630, 1204, 1770, 2100, 660, 1260, 1860, 2220, 720, 1316, 1950,
  2310, 750, 1372, 2040, 2430,
]

/// The side length in modules of `version` (1..40), which the callers of this
/// module have checked.
pub fn symbol_size(version: Int) -> Int {
  version * 4 + 17
}

pub fn total_codewords(version: Int) -> Int {
  util.at_or(total_codewords_table, version, default: 0)
}

pub fn ec_blocks(version: Int, ecc: ErrorCorrection) -> Int {
  lookup_by_ecc(ec_blocks_table, version, ecc)
}

pub fn data_codewords(version: Int, ecc: ErrorCorrection) -> Int {
  total_codewords(version) - lookup_by_ecc(ec_codewords_table, version, ecc)
}

pub fn data_capacity_bits(version: Int, ecc: ErrorCorrection) -> Int {
  data_codewords(version, ecc) * 8
}

/// The smallest version in `min_version..max_version` that holds
/// `bits_needed`. The error reports the capacity of `max_version` when a
/// larger version would do, and of version 40 when none would.
pub fn smallest_for_bits(
  bits_needed: Int,
  ecc: ErrorCorrection,
  min_version: Int,
  max_version: Int,
) -> Result(Int, EncodeError) {
  let fits = bits_needed <= data_capacity_bits(min_version, ecc)
  case fits, min_version <= max_version {
    True, True -> Ok(min_version)
    True, False ->
      Error(DataExceedsCapacity(
        bits_needed,
        data_capacity_bits(max_version, ecc),
      ))
    False, _ if min_version >= 40 ->
      Error(DataExceedsCapacity(bits_needed, data_capacity_bits(40, ecc)))
    False, _ ->
      smallest_for_bits(bits_needed, ecc, min_version + 1, max_version)
  }
}

fn lookup_by_ecc(table: List(Int), version: Int, ecc: ErrorCorrection) -> Int {
  util.at_or(table, { version - 1 } * 4 + ecc_index(ecc), default: 0)
}

fn ecc_index(ecc: ErrorCorrection) -> Int {
  case ecc {
    Low -> 0
    Medium -> 1
    Quartile -> 2
    High -> 3
  }
}
