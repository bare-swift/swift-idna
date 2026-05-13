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
    static func encode(_ input: [UInt32]) -> String {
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
            delta = delta &+ (m &- n) &* (h &+ 1)
            n = m
            // 4. For each code point, advance position or emit.
            for cp in input {
                if cp < n {
                    delta &+= 1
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
            delta += 1
            n += 1
        }

        return String(output)
    }
}
