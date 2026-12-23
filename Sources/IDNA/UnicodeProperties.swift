// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// The Unicode 16.0 properties the UTS #46 validity rules need, from the
/// generated range tables in `Generated/UnicodeProperties+Data.swift`.
/// Bundled rather than read from `Unicode.Scalar.Properties`, whose Unicode
/// version follows the toolchain (RFC-0057 D4).
enum UnicodeProperties {
    /// Bidi classes that RFC 5893 tells apart. The raw values match the
    /// generator's codes.
    enum BidiClass: UInt8 {
        case l = 0, r, al, an, en, es, cs, et, on, bn, nsm, other
    }

    /// Joining types that the ContextJ rule tells apart. The raw values match
    /// the generator's codes.
    enum JoiningType: UInt8 {
        case u = 0, d, l, r, t, other
    }

    static func bidiClass(_ scalar: Unicode.Scalar) -> BidiClass {
        guard let i = find(scalar.value, bidiStarts, bidiEnds) else { return .l }
        return BidiClass(rawValue: bidiValues[i]) ?? .other
    }

    static func joiningType(_ scalar: Unicode.Scalar) -> JoiningType {
        guard let i = find(scalar.value, joiningStarts, joiningEnds) else { return .u }
        return JoiningType(rawValue: joiningValues[i]) ?? .other
    }

    /// `General_Category=Mark` (Mn, Mc or Me).
    static func isMark(_ scalar: Unicode.Scalar) -> Bool {
        find(scalar.value, markStarts, markEnds) != nil
    }

    /// `Canonical_Combining_Class=Virama` (9).
    static func isVirama(_ scalar: Unicode.Scalar) -> Bool {
        find(scalar.value, viramaStarts, viramaEnds) != nil
    }

    /// Binary search of sorted, non-overlapping inclusive ranges.
    private static func find(_ cp: UInt32, _ starts: [UInt32], _ ends: [UInt32]) -> Int? {
        var lo = 0
        var hi = starts.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < starts[mid] {
                hi = mid - 1
            } else if cp > ends[mid] {
                lo = mid + 1
            } else {
                return mid
            }
        }
        return nil
    }
}
