// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Port of the idna 1.1.0 crate's tests/unit.rs and tests/unitbis.rs.
// unit.rs uses the deprecated `Config` (default: everything off, so
// `.lenient`); unitbis.rs uses `Uts46` with explicit flags. `.strict` is
// STD3 + Hyphens::Check + DnsLength::Verify. unitbis.rs passes
// `AsciiDenyList::URL` without the length check; none of its inputs hold a
// URL-denied character, so `Options(checkHyphens: false)` stands in for it.

import IDNA
import Testing

@Suite("idna crate unit tests")
struct CrateUnitTests {
    static let prefixOnly = ["xn--", "xn---", "xn-----", "xn--.", "xn--...", ".xn--", "...xn--", "xn--.xn--", "xn--.example.org"]

    /// servo/rust-url#373, with the length check.
    @Test func punycodePrefixWithLengthCheck() {
        for input in Self.prefixOnly {
            #expect(throws: IDNAError.self, "\(input)") { try IDNA.toASCII(input, options: .strict) }
        }
    }

    /// servo/rust-url#373, without the length check (unit.rs with STD3 and
    /// hyphens; unitbis.rs with neither).
    @Test func punycodePrefixWithoutLengthCheck() {
        let unitOptions = IDNA.Options(useSTD3ASCIIRules: true, checkHyphens: true)
        for input in Self.prefixOnly {
            #expect(throws: IDNAError.self, "\(input)") { try IDNA.toASCII(input, options: unitOptions) }
            #expect(throws: IDNAError.self, "\(input)") { try IDNA.toASCII(input, options: .lenient) }
        }
    }

    @Test func punycodeInvalidEncoding() {
        #expect(throws: IDNAError.self) { try IDNA.toASCII("xn--55555577") }
    }

    /// UTS #46 Table "Example Processing".
    @Test func examples() throws {
        #expect(try IDNA.toUnicode("Bloß.de") == "bloß.de")
        #expect(try IDNA.toUnicode("xn--blo-7ka.de") == "bloß.de")
        #expect(try IDNA.toUnicode("u\u{308}.com") == "ü.com")
        #expect(try IDNA.toUnicode("xn--tda.com") == "ü.com")
        #expect(throws: IDNAError.self) { try IDNA.toUnicode("xn--u-ccb.com") }
        #expect(throws: IDNAError.self) { try IDNA.toUnicode("a⒈com") }
        #expect(throws: IDNAError.self) { try IDNA.toUnicode("xn--a-ecp.ru") }
        #expect(throws: IDNAError.self) { try IDNA.toUnicode("xn--0.pt") }
        #expect(try IDNA.toUnicode("日本語。ＪＰ") == "日本語.jp")
        #expect(try IDNA.toUnicode("☕.us") == "☕.us")
    }

    /// IdnaTest line 784: a label starting with a combining mark.
    @Test func v5() {
        #expect(throws: IDNAError.self) { try IDNA.toASCII("\u{11C3A}", options: .strict) }
        #expect(throws: IDNAError.self) { try IDNA.toASCII("\u{850f}.\u{11C3A}", options: .strict) }
        #expect(throws: IDNAError.self) { try IDNA.toASCII("\u{850f}\u{ff61}\u{11C3A}", options: .strict) }
    }

    @Test func v8BidiRules() throws {
        #expect(try IDNA.toASCII("abc", options: .strict) == "abc")
        #expect(try IDNA.toASCII("123", options: .strict) == "123")
        #expect(try IDNA.toASCII("אבּג", options: .strict) == "xn--kdb3bdf")
        #expect(try IDNA.toASCII("ابج", options: .strict) == "xn--mgbcm")
        #expect(try IDNA.toASCII("abc.ابج", options: .strict) == "abc.xn--mgbcm")
        #expect(try IDNA.toASCII("אבּג.ابج", options: .strict) == "xn--kdb3bdf.xn--mgbcm")
        // Bidi domain names cannot start with digits.
        #expect(throws: IDNAError.self) { try IDNA.toASCII("0a.\u{05D0}", options: .strict) }
        #expect(throws: IDNAError.self) { try IDNA.toASCII("0à.\u{05D0}", options: .strict) }
        // Bidi characters may be Punycode-encoded.
        #expect(throws: IDNAError.self) { try IDNA.toASCII("xn--0ca24w", options: .strict) }
    }

    @Test func emojiDomains() throws {
        #expect(try IDNA.toASCII("☕.com", options: .strict) == "xn--53h.com")
    }

    @Test func unicodeBeforeDelimiter() {
        #expect(throws: IDNAError.self) { try IDNA.toASCII("xn--f\u{34a}-PTP") }
        #expect(throws: IDNAError.self) { try IDNA.toASCII("xn--f\u{34a}-PTP", options: .strict) }
    }

    @Test func upperCaseASCIIInPunycode() throws {
        #expect(try IDNA.toUnicode("xn--A-1ga", options: IDNA.Options(useSTD3ASCIIRules: true, checkHyphens: true)) == "aö")
    }
}
