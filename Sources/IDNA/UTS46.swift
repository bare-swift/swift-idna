// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// UTS #46 ToASCII / ToUnicode pipelines. Internal; consumers use
/// the public ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
///
/// Hardcoded options per RFC-0020:
/// - Nontransitional (deviation chars kept as-is).
/// - Non-strict STD3 (disallowed_STD3_* treated as valid/mapped).
/// - Unicode 16.0 mapping table (bundled).
@usableFromInline
internal enum UTS46 {
    /// UTS #46 § 4.1 ToASCII processing pipeline.
    @inlinable
    internal static func toASCII(_ input: String) throws(IDNAError) -> String {
        if input.isEmpty { return "" }

        // 1. Map each scalar via IdnaMappingTable.
        var mapped: [Unicode.Scalar] = []
        mapped.reserveCapacity(input.unicodeScalars.count)
        for scalar in input.unicodeScalars {
            let r = IdnaMappingTable.lookup(scalar)
            switch r.status {
            case .valid, .deviation, .disallowed_STD3_valid:
                mapped.append(scalar)
            case .mapped, .disallowed_STD3_mapped:
                for cp in r.mapping {
                    if let s = Unicode.Scalar(cp) { mapped.append(s) }
                }
            case .ignored:
                continue
            case .disallowed:
                throw .disallowedCharacter(scalar)
            }
        }

        // 2. NFC normalize.
        let normalized = NFC.normalize(mapped)

        // 3. Split into labels at '.', encode each, validate.
        var aceLabels: [String] = []
        aceLabels.reserveCapacity(8)
        var currentLabel: [Unicode.Scalar] = []
        currentLabel.reserveCapacity(64)

        for s in normalized {
            if s.value == 0x2E {
                aceLabels.append(try encodeLabel(currentLabel))
                currentLabel.removeAll(keepingCapacity: true)
            } else {
                currentLabel.append(s)
            }
        }
        aceLabels.append(try encodeLabel(currentLabel))

        return aceLabels.joined(separator: ".")
    }

    @inlinable
    internal static func encodeLabel(_ scalars: [Unicode.Scalar]) throws(IDNAError) -> String {
        if scalars.isEmpty { return "" }
        let isASCII = scalars.allSatisfy { $0.value < 0x80 }
        let label: String
        if isASCII {
            label = String(String.UnicodeScalarView(scalars))
        } else {
            label = "xn--" + IDNA.Punycode.encode(String(String.UnicodeScalarView(scalars)))
        }
        guard label.utf8.count <= 63 else { throw .labelTooLong }
        guard !label.hasPrefix("-") && !label.hasSuffix("-") else { throw .invalidHyphenPosition }
        if !label.hasPrefix("xn--") && label.count >= 4 {
            let chars = Array(label)
            if chars[2] == "-" && chars[3] == "-" {
                throw .invalidHyphenPosition
            }
        }
        return label
    }

    /// UTS #46 ToUnicode pipeline.
    @inlinable
    internal static func toUnicode(_ input: String) throws(IDNAError) -> String {
        if input.isEmpty { return "" }

        // 1. Decode xn-- labels.
        var decoded: [Unicode.Scalar] = []
        var labelBuf: [Character] = []
        labelBuf.reserveCapacity(64)

        func flushLabel(addDot: Bool) throws(IDNAError) {
            let s = String(labelBuf)
            // RFC 5891: xn-- prefix is case-insensitive.
            if s.count >= 4 && s.prefix(4).lowercased() == "xn--" {
                let unicode = try IDNA.Punycode.decode(String(s.dropFirst(4)))
                for scalar in unicode.unicodeScalars { decoded.append(scalar) }
            } else {
                for scalar in s.unicodeScalars { decoded.append(scalar) }
            }
            if addDot {
                if let dot = Unicode.Scalar(0x2E) { decoded.append(dot) }
            }
        }

        for ch in input {
            if ch == "." {
                try flushLabel(addDot: true)
                labelBuf.removeAll(keepingCapacity: true)
            } else {
                labelBuf.append(ch)
            }
        }
        try flushLabel(addDot: false)

        // 2. Apply mapping + 3. NFC normalize.
        var mapped: [Unicode.Scalar] = []
        mapped.reserveCapacity(decoded.count)
        for scalar in decoded {
            let r = IdnaMappingTable.lookup(scalar)
            switch r.status {
            case .valid, .deviation, .disallowed_STD3_valid:
                mapped.append(scalar)
            case .mapped, .disallowed_STD3_mapped:
                for cp in r.mapping {
                    if let s = Unicode.Scalar(cp) { mapped.append(s) }
                }
            case .ignored:
                continue
            case .disallowed:
                throw .disallowedCharacter(scalar)
            }
        }
        let normalized = NFC.normalize(mapped)

        // 4. Validate label lengths.
        var labelLen = 0
        for s in normalized {
            if s.value == 0x2E {
                if labelLen > 63 { throw .labelTooLong }
                labelLen = 0
            } else {
                labelLen += 1
            }
        }
        if labelLen > 63 { throw .labelTooLong }

        return String(String.UnicodeScalarView(normalized))
    }
}
