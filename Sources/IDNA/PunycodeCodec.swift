// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// RFC 3492 Punycode codec. Stateless; all functions are pure.
///
/// Input/output for `encode` is `[UInt32] → String`: an array of Unicode
/// scalar values to an ASCII Punycode string. `decode` reverses this.
/// Both follow RFC 3492 § 6.2 and § 6.3 directly.
internal enum PunycodeCodec {
    // MARK: - Constants (RFC 3492 § 5)
    static let base: UInt32 = 36
    static let tmin: UInt32 = 1
    static let tmax: UInt32 = 26
    static let skew: UInt32 = 38
    static let damp: UInt32 = 700
    static let initialBias: UInt32 = 72
    static let initialN: UInt32 = 128
    static let maxCodePoint: UInt32 = 0x10FFFF

    // MARK: - Digit ↔ value
    /// Map base-36 digit value (0..35) to ASCII Character.
    /// 0..25 → 'a'..'z' (lowercase letters); 26..35 → '0'..'9'.
    static func digit(_ d: UInt32) -> Character {
        precondition(d < 36)
        if d < 26 {
            return Character(Unicode.Scalar(UInt32(0x61) + d)!)  // 'a' + d
        } else {
            return Character(Unicode.Scalar(UInt32(0x30) + d - 26)!)  // '0' + (d-26)
        }
    }

    /// Reverse of `digit`. Returns nil if not a base-36 digit.
    /// Case-insensitive on letters (per RFC 3492: implementations MAY
    /// accept uppercase; decoder canonicalizes to lowercase).
    static func digitValue(_ c: Character) -> UInt32? {
        guard let scalar = c.unicodeScalars.first?.value else { return nil }
        switch scalar {
        case 0x30...0x39: return scalar - 0x30 + 26  // '0'..'9' → 26..35
        case 0x41...0x5A: return scalar - 0x41       // 'A'..'Z' → 0..25 (case-insensitive)
        case 0x61...0x7A: return scalar - 0x61       // 'a'..'z' → 0..25
        default: return nil
        }
    }

    // MARK: - Bias adaptation (RFC 3492 § 6.1)
    static func adapt(delta: UInt32, numPoints: UInt32, firstTime: Bool) -> UInt32 {
        var d = firstTime ? (delta / damp) : (delta / 2)
        d += d / numPoints
        var k: UInt32 = 0
        while d > ((base - tmin) * tmax) / 2 {
            d /= (base - tmin)
            k += base
        }
        return k + ((base - tmin + 1) * d) / (d + skew)
    }

    // MARK: - Encode (RFC 3492 § 6.3)
    /// Throws `invalidPunycode("overflow")` when a delta doesn't fit in 32
    /// bits (RFC 3492 § 6.4), as the `idna` crate's `encode_str` returns
    /// `None`.
    static func encode(_ input: [UInt32]) throws(IDNAError) -> String {
        if input.isEmpty { return "" }

        var output: [Character] = []
        var h: UInt32 = 0
        var b: UInt32 = 0
        for cp in input where cp < 128 {
            output.append(Character(Unicode.Scalar(cp)!))
            h += 1
            b += 1
        }
        // Emit delimiter if we have any basic chars (reference behaviour:
        // even all-basic inputs get a trailing '-' so the decoder knows
        // where the basic part ends).
        if b > 0 {
            output.append("-")
        }
        if UInt32(input.count) == b {
            return String(output)
        }

        var n = initialN
        var delta: UInt32 = 0
        var bias = initialBias

        while h < UInt32(input.count) {
            // 2. Find next-larger non-basic code point.
            var m: UInt32 = .max
            for cp in input where cp >= n && cp < m {
                m = cp
            }
            // 3. Increase delta enough to advance to (m, 0).
            let (step, o1) = (m - n).multipliedReportingOverflow(by: h + 1)
            let (sum, o2) = delta.addingReportingOverflow(step)
            if o1 || o2 { throw .invalidPunycode("overflow") }
            delta = sum
            n = m
            // 4. For each code point, advance position or emit.
            for cp in input {
                if cp < n {
                    if delta == .max { throw .invalidPunycode("overflow") }
                    delta += 1
                } else if cp == n {
                    var q = delta
                    var k = base
                    while true {
                        let t: UInt32
                        if k <= bias { t = tmin }
                        else if k >= bias + tmax { t = tmax }
                        else { t = k - bias }
                        if q < t { break }
                        output.append(digit(t + ((q - t) % (base - t))))
                        q = (q - t) / (base - t)
                        k += base
                    }
                    output.append(digit(q))
                    bias = adapt(delta: delta, numPoints: h + 1, firstTime: h == b)
                    delta = 0
                    h += 1
                }
            }
            if delta == .max { throw .invalidPunycode("overflow") }
            delta += 1
            n += 1
        }

        return String(output)
    }

    // MARK: - Decode (RFC 3492 § 6.2)
    static func decode(_ input: String) throws(IDNAError) -> [UInt32] {
        if input.isEmpty { return [] }

        let chars = Array(input)
        var output: [UInt32] = []

        // 1. Locate the last delimiter ('-'). Everything before it is the
        //    basic part; everything after is the variable-length-integer
        //    encoded extended part. If no '-' is present, the whole input
        //    is the extended part (no basic chars).
        let basicEnd: Int
        if let lastDash = chars.lastIndex(of: "-") {
            basicEnd = lastDash
        } else {
            basicEnd = 0
        }

        // 2. Copy the basic part to output (verify all are ASCII).
        for i in 0..<basicEnd {
            let scalar = chars[i].unicodeScalars.first!.value
            if scalar >= 128 {
                throw .invalidPunycode("basic part contains non-ASCII")
            }
            output.append(scalar)
        }

        // 3. Variable-length integer decode loop.
        var i: UInt32 = 0
        var n = initialN
        var bias = initialBias
        var idx = basicEnd > 0 ? basicEnd + 1 : 0  // skip the delimiter

        while idx < chars.count {
            let oldI = i
            var w: UInt32 = 1
            var k = base
            while true {
                if idx >= chars.count {
                    throw .invalidPunycode("input truncated mid-integer")
                }
                guard let d = digitValue(chars[idx]) else {
                    throw .invalidPunycode("digit out of range")
                }
                idx += 1
                if w == 0 || d > (UInt32.max - i) / w {
                    throw .invalidPunycode("input overflow")
                }
                i &+= d &* w
                let t: UInt32
                if k <= bias { t = tmin }
                else if k >= bias + tmax { t = tmax }
                else { t = k - bias }
                if d < t { break }
                if w > UInt32.max / (base - t) {
                    throw .invalidPunycode("input overflow")
                }
                w &*= (base - t)
                k += base
            }

            let outLen = UInt32(output.count) + 1
            bias = adapt(delta: i - oldI, numPoints: outLen, firstTime: oldI == 0)

            if i / outLen > UInt32.max - n {
                throw .invalidPunycode("input overflow")
            }
            n &+= i / outLen
            i %= outLen

            if n > maxCodePoint || (n >= 0xD800 && n <= 0xDFFF) {
                throw .invalidCodePoint
            }
            output.insert(n, at: Int(i))
            i += 1
        }

        return output
    }
}
