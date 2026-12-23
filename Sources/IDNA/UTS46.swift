// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// UTS #46 processing (revision 33, Unicode 16.0, nontransitional), ported
/// from the `idna` 1.1.0 crate's `uts46.rs` (RFC-0057). The crate marks each
/// error with U+FFFD and keeps going; this port throws the first error.
enum UTS46 {
    /// The crate's guard against quadratic Punycode decoding (ICU-13727).
    static let maxDecodeInput = 2000
    /// The crate's guard against quadratic Punycode encoding (ICU-13727).
    static let maxEncodeInput = 1000

    static func toASCII(_ input: String, _ options: IDNA.Options) throws(IDNAError) -> String {
        let labels = try process(input, options)
        var out = ""
        out.reserveCapacity(input.utf8.count)
        for (n, label) in labels.enumerated() {
            if n > 0 { out.append(".") }
            if let ace = label.ace {
                out.append(ace)
            } else if label.scalars.allSatisfy({ $0.isASCII }) {
                out.unicodeScalars.append(contentsOf: label.scalars)
            } else {
                out.append("xn--")
                out.append(try PunycodeCodec.encode(label.scalars.map(\.value)))
            }
        }
        if options.verifyDnsLength { try verifyDnsLength(out) }
        return out
    }

    static func toUnicode(_ input: String, _ options: IDNA.Options) throws(IDNAError) -> String {
        let labels = try process(input, options)
        var out = ""
        out.reserveCapacity(input.utf8.count)
        for (n, label) in labels.enumerated() {
            if n > 0 { out.append(".") }
            out.unicodeScalars.append(contentsOf: label.scalars)
        }
        return out
    }

    /// One processed label: its Unicode form, and for a valid `xn--` input
    /// label, that label as it came in (lower-cased by the mapping step).
    struct Label {
        var scalars: [Unicode.Scalar]
        var ace: String?
    }

    /// UTS #46 § 4 steps 1–4 plus the validity criteria, on the whole name.
    static func process(_ input: String, _ options: IDNA.Options) throws(IDNAError) -> [Label] {
        // 1. Map, 2. normalize.
        var mapped: [Unicode.Scalar] = []
        mapped.reserveCapacity(input.unicodeScalars.count)
        for scalar in input.unicodeScalars {
            let r = IdnaMappingTable.lookup(scalar)
            switch r.status {
            case .valid, .deviation, .disallowed_STD3_valid:
                mapped.append(scalar)
            case .mapped, .disallowed_STD3_mapped:
                for cp in r.mapping {
                    guard let s = Unicode.Scalar(cp) else { throw .mappingNotFound(scalar) }
                    mapped.append(s)
                }
            case .ignored:
                continue
            case .disallowed:
                throw .disallowedCharacter(scalar)
            }
        }
        let normalized = NFC.normalize(mapped)
        if options.useSTD3ASCIIRules {
            for s in normalized where !isLDHOrDot(s) { throw .disallowedCharacter(s) }
        }

        // 3. Break into labels, 4. convert and validate each.
        var labels: [Label] = []
        var start = 0
        while true {
            var end = start
            while end < normalized.count && normalized[end] != "." { end += 1 }
            labels.append(try convert(normalized[start..<end], options))
            if end == normalized.count { break }
            start = end + 1
        }

        try checkBidi(labels)
        return labels
    }

    /// § 4.1 step 4 for one label: decode an `xn--` label, then apply the
    /// per-label validity criteria.
    static func convert(_ label: ArraySlice<Unicode.Scalar>, _ options: IDNA.Options) throws(IDNAError) -> Label {
        guard label.count >= 4, label.starts(with: ["x", "n", "-", "-"] as [Unicode.Scalar]) else {
            let scalars = Array(label)
            try checkLabel(scalars, options)
            return Label(scalars: scalars, ace: nil)
        }
        let digits = label.dropFirst(4)
        // Non-ASCII after the prefix; a trailing hyphen, which means nothing
        // after the prefix or an all-ASCII result; or input long enough to
        // make decoding quadratic.
        guard digits.allSatisfy(\.isASCII), label.last != "-", digits.count <= maxDecodeInput else {
            throw .invalidACELabel
        }
        var digitString = ""
        digitString.unicodeScalars.append(contentsOf: digits)
        var decoded: [Unicode.Scalar] = []
        for cp in try PunycodeCodec.decode(digitString) {
            guard let s = Unicode.Scalar(cp) else { throw .invalidCodePoint }
            decoded.append(s)
        }
        // V1, V4, V6: the decoded label must be NFC, have no dot, and hold
        // only valid (or deviation) code points; with STD3, only LDH ASCII.
        for s in decoded {
            if s == "." { throw .invalidACELabel }
            switch IdnaMappingTable.lookup(s).status {
            case .valid, .deviation: break
            default: throw .invalidACELabel
            }
            if options.useSTD3ASCIIRules && !isLDHOrDot(s) { throw .disallowedCharacter(s) }
        }
        if NFC.normalize(decoded) != decoded { throw .invalidACELabel }
        try checkLabel(decoded, options)
        var ace = ""
        ace.unicodeScalars.append(contentsOf: label)
        return Label(scalars: decoded, ace: ace)
    }

    /// V2, V3 (hyphens), V5 (leading mark), V7 (ContextJ) and the crate's
    /// encode-length guard.
    static func checkLabel(_ label: [Unicode.Scalar], _ options: IDNA.Options) throws(IDNAError) {
        if options.checkHyphens {
            if label.first == "-" || label.last == "-" { throw .invalidHyphenPosition }
            if label.count >= 4 && label[2] == "-" && label[3] == "-" { throw .invalidHyphenPosition }
        }
        if let first = label.first, UnicodeProperties.isMark(first) { throw .leadingCombiningMark }
        for i in label.indices where label[i] == "\u{200C}" || label[i] == "\u{200D}" {
            guard i > 0 else { throw .invalidJoiner }
            if UnicodeProperties.isVirama(label[i - 1]) { continue }
            // ZWJ is allowed only after a virama.
            guard label[i] == "\u{200C}" else { throw .invalidJoiner }
            // ZWNJ: (L|D) T* before it and T* (R|D) after it.
            guard joins(label[..<i].reversed(), .l), joins(label[(i + 1)...], .r) else {
                throw .invalidJoiner
            }
        }
        if label.count > maxEncodeInput && !label.allSatisfy(\.isASCII) { throw .labelTooLong }
    }

    /// Whether the first non-transparent scalar has joining type D or `side`.
    static func joins(_ scalars: some Sequence<Unicode.Scalar>, _ side: UnicodeProperties.JoiningType) -> Bool {
        for s in scalars {
            let jt = UnicodeProperties.joiningType(s)
            if jt == .d || jt == side { return true }
            if jt != .t { return false }
        }
        return false
    }

    /// V8: in a bidi domain name (any R, AL or AN scalar), every non-empty
    /// label must satisfy the six rules of RFC 5893 § 2.
    static func checkBidi(_ labels: [Label]) throws(IDNAError) {
        let isBidi = labels.contains { label in
            label.scalars.contains { s in
                switch UnicodeProperties.bidiClass(s) {
                case .r, .al, .an: true
                default: false
                }
            }
        }
        guard isBidi else { return }
        for label in labels {
            guard let first = label.scalars.first else { continue }
            let firstClass = UnicodeProperties.bidiClass(first)
            // Rule 1: the first character is L, R or AL.
            let isLTR: Bool
            switch firstClass {
            case .l: isLTR = true
            case .r, .al: isLTR = false
            default: throw .bidiRule
            }
            // Trailing NSMs are allowed (rules 3 and 6).
            var lastIndex = label.scalars.count - 1
            while lastIndex > 0 && UnicodeProperties.bidiClass(label.scalars[lastIndex]) == .nsm {
                lastIndex -= 1
            }
            guard lastIndex > 0 else { continue }
            let lastClass = UnicodeProperties.bidiClass(label.scalars[lastIndex])
            if isLTR {
                // Rule 6: ends in L or EN; rule 5: only these classes inside.
                guard lastClass == .l || lastClass == .en else { throw .bidiRule }
                for s in label.scalars[1..<lastIndex] {
                    switch UnicodeProperties.bidiClass(s) {
                    case .l, .en, .es, .cs, .et, .on, .bn, .nsm: continue
                    default: throw .bidiRule
                    }
                }
            } else {
                // Rule 3: ends in R, AL, EN or AN; rule 2: only these classes
                // inside; rule 4: not both EN and AN.
                var sawEN = false
                var sawAN = false
                switch lastClass {
                case .r, .al: break
                case .en: sawEN = true
                case .an: sawAN = true
                default: throw .bidiRule
                }
                for s in label.scalars[1..<lastIndex] {
                    switch UnicodeProperties.bidiClass(s) {
                    case .r, .al, .es, .cs, .et, .on, .bn, .nsm: continue
                    case .en: sawEN = true
                    case .an: sawAN = true
                    default: throw .bidiRule
                    }
                }
                if sawEN && sawAN { throw .bidiRule }
            }
        }
    }

    /// § 4.2 VerifyDnsLength on the ASCII result: no trailing dot, no empty
    /// label, labels of at most 63 bytes, at most 253 bytes in all.
    static func verifyDnsLength(_ ascii: String) throws(IDNAError) {
        let bytes = ascii.utf8
        if bytes.count > 253 { throw .domainTooLong }
        var labelLength = 0
        for b in bytes {
            if b == UInt8(ascii: ".") {
                if labelLength == 0 { throw .emptyLabel }
                labelLength = 0
            } else {
                labelLength += 1
                if labelLength > 63 { throw .labelTooLong }
            }
        }
        // Also catches the empty name and a trailing dot.
        if labelLength == 0 { throw .emptyLabel }
    }

    /// `UseSTD3ASCIIRules`: ASCII must be a-z, 0-9, `-` or `.` (upper case
    /// is already mapped away). Non-ASCII passes.
    static func isLDHOrDot(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x61...0x7A, 0x30...0x39, 0x2D, 0x2E: true
        case 0x80...: true
        default: false
        }
    }
}
