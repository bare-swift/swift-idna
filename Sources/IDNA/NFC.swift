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
            if isNFCQCNo(s.value) { return false }
        }
        return true
    }

    @inlinable
    internal static func isNFCQCNo(_ cp: UInt32) -> Bool {
        var lo = 0
        var hi = nfcQCNo.count - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if cp < nfcQCNo[mid] { hi = mid - 1 }
            else if cp > nfcQCNo[mid] { lo = mid + 1 }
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

    /// Unicode TR #15 R2 — combine adjacent (starter, mark) pairs using
    /// the composition table, respecting blocking rules.
    @inlinable
    internal static func canonicalCompose(_ cps: inout [UInt32]) {
        var write = 0
        var lastStarter = -1
        var lastStarterCCCBoundary: UInt8 = 0

        for read in cps.indices {
            let cp = cps[read]
            let curCCC = ccc(cp)

            if write == 0 || lastStarter < 0 || curCCC == 0 {
                cps[write] = cp
                if curCCC == 0 {
                    lastStarter = write
                    lastStarterCCCBoundary = 0
                }
                write += 1
                continue
            }

            if lastStarterCCCBoundary >= curCCC && curCCC != 0 {
                cps[write] = cp
                lastStarterCCCBoundary = max(lastStarterCCCBoundary, curCCC)
                write += 1
                continue
            }

            if let composed = lookupComposition(first: cps[lastStarter], second: cp) {
                cps[lastStarter] = composed
            } else {
                cps[write] = cp
                lastStarterCCCBoundary = max(lastStarterCCCBoundary, curCCC)
                write += 1
            }
        }

        cps.removeLast(cps.count - write)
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
