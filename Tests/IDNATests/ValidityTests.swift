// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Hand-written cases for each RFC-0057 check, so a failure names the rule.
// IdnaTestV2Tests covers the same rules exhaustively.

import IDNA
import Testing

@Suite("UTS #46 validity (RFC-0057)")
struct ValidityTests {
    @Test func lenientIsTheDefault() throws {
        #expect(try IDNA.toASCII("-foo-.com") == "-foo-.com")
        #expect(try IDNA.toASCII("a_b.example") == "a_b.example")
        #expect(try IDNA.toASCII("a..b") == "a..b")
        #expect(IDNA.Options() == .lenient)
    }

    @Test func strictOptions() throws {
        #expect(throws: IDNAError.invalidHyphenPosition) { try IDNA.toASCII("ab--c.com", options: .strict) }
        #expect(throws: IDNAError.disallowedCharacter("_")) { try IDNA.toASCII("a_b.example", options: .strict) }
        // U+2474 maps to "(1)", which STD3 rejects after mapping.
        #expect(throws: IDNAError.disallowedCharacter("(")) { try IDNA.toASCII("\u{2474}.example", options: .strict) }
        #expect(throws: IDNAError.emptyLabel) { try IDNA.toASCII("a..b", options: .strict) }
        #expect(throws: IDNAError.emptyLabel) { try IDNA.toASCII("example.com.", options: .strict) }
        #expect(throws: IDNAError.emptyLabel) { try IDNA.toASCII("", options: .strict) }
        #expect(throws: IDNAError.labelTooLong) {
            try IDNA.toASCII(String(repeating: "a", count: 64) + ".com", options: .strict)
        }
        #expect(throws: IDNAError.domainTooLong) {
            try IDNA.toASCII(Array(repeating: String(repeating: "a", count: 63), count: 4).joined(separator: "."), options: .strict)
        }
        #expect((try? IDNA.toASCII(String(repeating: "a", count: 63) + ".com", options: .strict)) != nil)
    }

    @Test func leadingCombiningMark() throws {
        #expect(throws: IDNAError.leadingCombiningMark) { try IDNA.toASCII("\u{0301}a.com") }
        #expect(throws: IDNAError.leadingCombiningMark) { try IDNA.toUnicode("a.\u{0300}b") }
    }

    @Test func joiners() throws {
        // ZWJ between Latin letters: no virama before it.
        #expect(throws: IDNAError.invalidJoiner) { try IDNA.toASCII("a\u{200D}b.com") }
        #expect(throws: IDNAError.invalidJoiner) { try IDNA.toASCII("a\u{200C}b.com") }
        #expect(throws: IDNAError.invalidJoiner) { try IDNA.toASCII("\u{200C}a.com") }
        // After a virama (Devanagari ka + virama + ZWJ + ssa), both are fine.
        _ = try IDNA.toASCII("\u{0915}\u{094D}\u{200D}\u{0937}.com")
        _ = try IDNA.toASCII("\u{0915}\u{094D}\u{200C}\u{0937}.com")
        // ZWNJ between two dual-joining Arabic letters (beh, beh).
        _ = try IDNA.toASCII("\u{0628}\u{200C}\u{0628}.com")
    }

    @Test func bidi() throws {
        // An RTL label may not end in a European digit after an Arabic one.
        #expect(throws: IDNAError.bidiRule) { try IDNA.toASCII("\u{0628}\u{0661}1.com") }
        // In a bidi name, an LTR label must not start with a digit.
        #expect(throws: IDNAError.bidiRule) { try IDNA.toASCII("1a.\u{05D0}\u{05D1}") }
        // An RTL label must not hold L characters.
        #expect(throws: IDNAError.bidiRule) { try IDNA.toASCII("\u{05D0}a\u{05D1}.com") }
        #expect(try IDNA.toASCII("\u{05D0}\u{05D1}.com") == "xn--4dbc.com")
        #expect(try IDNA.toUnicode("xn--4dbc.com") == "\u{05D0}\u{05D1}.com")
    }

    @Test func aceLabels() throws {
        // Decodes to ASCII only.
        #expect(throws: IDNAError.invalidACELabel) { try IDNA.toASCII("xn--abc-.com") }
        #expect(throws: IDNAError.invalidACELabel) { try IDNA.toASCII("xn--.com") }
        // Non-ASCII after the prefix.
        #expect(throws: IDNAError.invalidACELabel) { try IDNA.toASCII("xn--bücher.com") }
        // "xn--Bcher-kva" decodes to "Bücher" only before mapping; mapping
        // lower-cases first, so it is accepted and comes out lower case.
        #expect(try IDNA.toASCII("XN--Bcher-KVA.com") == "xn--bcher-kva.com")
        // An encoding of decomposed u + U+0308 is not NFC.
        let decomposed = try! IDNA.Punycode.encode("bu\u{0308}cher")
        #expect(throws: IDNAError.invalidACELabel) { try IDNA.toUnicode("xn--\(decomposed).com") }
    }

    @Test func hangulNormalizes() throws {
        // Conjoining jamo compose to the syllable before encoding.
        #expect(try IDNA.toUnicode("\u{1112}\u{1161}\u{11AB}.com") == "\u{D55C}.com")
    }

    @Test func toUnicodeHasNoLengthLimit() throws {
        let long = String(repeating: "ü", count: 70)
        #expect(try IDNA.toUnicode(long + ".com") == long + ".com")
    }
}
