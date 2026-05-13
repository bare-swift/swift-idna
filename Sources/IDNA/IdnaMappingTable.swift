// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Internal UTS #46 mapping table lookup. Not public; consumers use
/// ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
@usableFromInline
internal enum IdnaMappingTable {
    @usableFromInline
    internal enum Status: UInt8 {
        case valid = 0
        case ignored = 1
        case mapped = 2
        case deviation = 3
        case disallowed = 4
        case disallowed_STD3_valid = 5
        case disallowed_STD3_mapped = 6
    }

    @usableFromInline
    internal struct LookupResult {
        @usableFromInline let status: Status
        @usableFromInline let mapping: ArraySlice<UInt32>

        @usableFromInline init(status: Status, mapping: ArraySlice<UInt32>) {
            self.status = status
            self.mapping = mapping
        }
    }

    /// Binary-search the sorted range table for the scalar.
    /// Falls back to `.valid` for scalars not covered by any range
    /// (Unicode's "default" status per UTS #46 § 4 — same as `valid`).
    @inlinable
    internal static func lookup(_ scalar: Unicode.Scalar) -> LookupResult {
        let cp = scalar.value
        var lo = 0
        var hi = rangeStarts.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < rangeStarts[mid] {
                hi = mid - 1
            } else if cp > rangeEnds[mid] {
                lo = mid + 1
            } else {
                let status = Status(rawValue: rangeStatus[mid]) ?? .valid
                let offset = rangeMappingOffset[mid]
                let length = Int(rangeMappingLength[mid])
                if offset == .max || length == 0 {
                    return LookupResult(status: status, mapping: ArraySlice())
                }
                let start = Int(offset)
                return LookupResult(
                    status: status,
                    mapping: mappingPayload[start..<(start + length)]
                )
            }
        }
        return LookupResult(status: .valid, mapping: ArraySlice())
    }
}
