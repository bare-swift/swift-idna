// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Internal NFC normalization (Unicode TR #15). Not public; consumers use
/// ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
@usableFromInline
internal enum NFC {
    /// Canonical Combining Class for a scalar (default 0).
    @inlinable
    internal static func ccc(_ cp: UInt32) -> UInt8 {
        var lo = 0
        var hi = cccCodePoints.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < cccCodePoints[mid] { hi = mid - 1 }
            else if cp > cccCodePoints[mid] { lo = mid + 1 }
            else { return cccValues[mid] }
        }
        return 0
    }

    /// Canonical decomposition for a single scalar; identity if no entry.
    @inlinable
    internal static func decompose(_ cp: UInt32) -> [UInt32] {
        var lo = 0
        var hi = decompKeys.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < decompKeys[mid] { hi = mid - 1 }
            else if cp > decompKeys[mid] { lo = mid + 1 }
            else {
                let start = Int(decompOffsets[mid])
                let length = Int(decompLengths[mid])
                return Array(decompPayload[start..<(start + length)])
            }
        }
        return [cp]
    }

    /// Recursive full canonical decomposition.
    @inlinable
    internal static func fullDecompose(_ scalars: [Unicode.Scalar]) -> [UInt32] {
        var out: [UInt32] = []
        out.reserveCapacity(scalars.count * 2)
        for s in scalars {
            decomposeRecursive(s.value, into: &out)
        }
        return out
    }

    @inlinable
    internal static func decomposeRecursive(_ cp: UInt32, into out: inout [UInt32]) {
        if cp >= hangulSBase && cp < hangulSBase + hangulSCount {
            // Hangul syllables decompose algorithmically (Unicode § 3.12).
            let sIndex = cp - hangulSBase
            out.append(hangulLBase + sIndex / hangulNCount)
            out.append(hangulVBase + (sIndex % hangulNCount) / hangulTCount)
            let t = sIndex % hangulTCount
            if t != 0 { out.append(hangulTBase + t) }
            return
        }
        let d = decompose(cp)
        if d.count == 1 && d[0] == cp {
            out.append(cp)
        } else {
            for sub in d {
                decomposeRecursive(sub, into: &out)
            }
        }
    }

    /// Top-level NFC normalization. Fast-paths inputs already in NFC.
    @inlinable
    internal static func normalize(_ scalars: [Unicode.Scalar]) -> [Unicode.Scalar] {
        if isQuickCheckYes(scalars) {
            return scalars
        }
        var cps = fullDecompose(scalars)
        canonicalOrder(&cps)
        canonicalCompose(&cps)
        return cps.compactMap { Unicode.Scalar($0) }
    }

    @inlinable
    internal static func isQuickCheckYes(_ scalars: [Unicode.Scalar]) -> Bool {
        for s in scalars {
            if ccc(s.value) != 0 { return false }
            if isNFCQCNotYes(s.value) { return false }
        }
        return true
    }

    @inlinable
    internal static func isNFCQCNotYes(_ cp: UInt32) -> Bool {
        var lo = 0
        var hi = nfcQCNotYes.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < nfcQCNotYes[mid] { hi = mid - 1 }
            else if cp > nfcQCNotYes[mid] { lo = mid + 1 }
            else { return true }
        }
        return false
    }

    /// Unicode TR #15 R1 — stable-sort each combining-mark run by CCC ascending.
    @inlinable
    internal static func canonicalOrder(_ cps: inout [UInt32]) {
        var i = 0
        let n = cps.count
        while i < n {
            while i < n && ccc(cps[i]) == 0 { i += 1 }
            let runStart = i
            while i < n && ccc(cps[i]) != 0 { i += 1 }
            let runEnd = i
            var j = runStart + 1
            while j < runEnd {
                var k = j
                while k > runStart && ccc(cps[k - 1]) > ccc(cps[k]) {
                    cps.swapAt(k - 1, k)
                    k -= 1
                }
                j += 1
            }
        }
    }

    /// Unicode TR #15 R2 (canonical composition, UAX #15 § 3.12): each
    /// character combines with the last starter unless something between
    /// them blocks it (a starter, or a mark of the same or higher class).
    /// Starter + starter pairs combine too, which covers Hangul L+V, LV+T and
    /// table pairs whose second character has class 0.
    @inlinable
    internal static func canonicalCompose(_ cps: inout [UInt32]) {
        var write = 0
        var starter = -1
        // Class of the last character kept after the starter; -1 when the
        // starter is the last character kept.
        var lastClass = -1
        for read in cps.indices {
            let cp = cps[read]
            let cc = Int(ccc(cp))
            if starter >= 0 && (lastClass == -1 || (lastClass != 0 && lastClass < cc)),
               let composed = compose(cps[starter], cp) {
                cps[starter] = composed
                continue
            }
            cps[write] = cp
            if cc == 0 {
                starter = write
                lastClass = -1
            } else {
                lastClass = cc
            }
            write += 1
        }
        cps.removeLast(cps.count - write)
    }

    @usableFromInline static let hangulSBase: UInt32 = 0xAC00
    @usableFromInline static let hangulLBase: UInt32 = 0x1100
    @usableFromInline static let hangulVBase: UInt32 = 0x1161
    @usableFromInline static let hangulTBase: UInt32 = 0x11A7
    @usableFromInline static let hangulLCount: UInt32 = 19
    @usableFromInline static let hangulVCount: UInt32 = 21
    @usableFromInline static let hangulTCount: UInt32 = 28
    @usableFromInline static let hangulNCount: UInt32 = 588
    @usableFromInline static let hangulSCount: UInt32 = 11172

    /// The primary composite of a pair, algorithmic for Hangul.
    @inlinable
    internal static func compose(_ first: UInt32, _ second: UInt32) -> UInt32? {
        if first >= hangulLBase && first < hangulLBase + hangulLCount
            && second >= hangulVBase && second < hangulVBase + hangulVCount {
            let l = first - hangulLBase
            let v = second - hangulVBase
            return hangulSBase + (l * hangulVCount + v) * hangulTCount
        }
        if first >= hangulSBase && first < hangulSBase + hangulSCount
            && (first - hangulSBase) % hangulTCount == 0
            && second > hangulTBase && second < hangulTBase + hangulTCount {
            return first + (second - hangulTBase)
        }
        return lookupComposition(first: first, second: second)
    }

    @inlinable
    internal static func lookupComposition(first: UInt32, second: UInt32) -> UInt32? {
        var lo = 0
        var hi = compFirst.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            let f = compFirst[mid]
            if first < f { hi = mid - 1 }
            else if first > f { lo = mid + 1 }
            else {
                var i = mid
                while i > 0 && compFirst[i - 1] == first { i -= 1 }
                while i < compFirst.count && compFirst[i] == first {
                    if compSecond[i] == second { return compResult[i] }
                    if compSecond[i] > second { return nil }
                    i += 1
                }
                return nil
            }
        }
        return nil
    }
}
