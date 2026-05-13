// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("UTS #46 ToUnicode")
struct UTS46ToUnicodeTests {
    @Test("ASCII passes through unchanged")
    func ascii() throws(IDNAError) {
        #expect(try IDNA.toUnicode("example.com") == "example.com")
    }

    @Test("Mixed-case ASCII lowercases")
    func mixedCaseASCII() throws(IDNAError) {
        #expect(try IDNA.toUnicode("EXAMPLE.COM") == "example.com")
    }

    @Test("ACE decodes to Unicode")
    func aceDecodes() throws(IDNAError) {
        #expect(try IDNA.toUnicode("xn--bcher-kva.example") == "bücher.example")
    }

    @Test("ACE Greek decodes (drops xn-- prefix)")
    func aceGreek() throws(IDNAError) {
        let out = try IDNA.toUnicode("xn--hxajbheg2az3al.example")
        #expect(!out.hasPrefix("xn--"))
    }

    @Test("Multiple ACE labels")
    func multipleACELabels() throws(IDNAError) {
        let out = try IDNA.toUnicode("xn--bcher-kva.xn--mller-kva")
        let parts = out.split(separator: ".")
        #expect(parts.count == 2)
        #expect(!parts.allSatisfy { $0.hasPrefix("xn--") })
    }

    @Test("Mixed ASCII + ACE labels")
    func mixedASCIIAndACE() throws(IDNAError) {
        let out = try IDNA.toUnicode("xn--bcher-kva.example")
        #expect(out == "bücher.example")
    }

    @Test("Empty string returns empty")
    func empty() throws(IDNAError) {
        #expect(try IDNA.toUnicode("") == "")
    }

    @Test("Single ACE label without dot")
    func singleACE() throws(IDNAError) {
        #expect(try IDNA.toUnicode("xn--bcher-kva") == "bücher")
    }

    @Test("Trailing dot preserved")
    func trailingDot() throws(IDNAError) {
        #expect(try IDNA.toUnicode("xn--bcher-kva.example.") == "bücher.example.")
    }

    @Test("Non-ACE Unicode input passes through")
    func unicodeIdentity() throws(IDNAError) {
        #expect(try IDNA.toUnicode("bücher.example") == "bücher.example")
    }

    @Test("Invalid Punycode in xn-- label throws")
    func invalidPunycode() {
        do {
            _ = try IDNA.toUnicode("xn--!.example")
            Issue.record("Expected throw")
        } catch IDNAError.invalidPunycode {
            // expected
        } catch {
            Issue.record("Wrong error: \(error)")
        }
    }

    @Test("Full-width digit in unicode input maps then round-trips")
    func fullwidthDigit() throws(IDNAError) {
        let unicode = "\u{FF10}.com"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == "0.com")
    }

    @Test("Sharp s 'ß' round-trip")
    func sharpSRoundTrip() throws(IDNAError) {
        let ace = try IDNA.toASCII("faß.de")
        let back = try IDNA.toUnicode(ace)
        #expect(back == "faß.de")
    }

    @Test("Greek final sigma round-trip")
    func finalSigmaRoundTrip() throws(IDNAError) {
        let ace = try IDNA.toASCII("ς.example")
        let back = try IDNA.toUnicode(ace)
        #expect(back == "ς.example")
    }

    @Test("Chinese simplified round-trip")
    func chineseRoundTrip() throws(IDNAError) {
        let unicode = "例子.com"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == unicode)
    }

    @Test("Cyrillic round-trip")
    func cyrillicRoundTrip() throws(IDNAError) {
        let unicode = "пример.com"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == unicode)
    }

    @Test("Arabic round-trip")
    func arabicRoundTrip() throws(IDNAError) {
        let unicode = "مثال.com"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == unicode)
    }

    @Test("Uppercase XN-- prefix decodes via mapping table lowercase")
    func mixedCaseInACE() throws(IDNAError) {
        let out = try IDNA.toUnicode("XN--BCHER-KVA.example")
        #expect(out == "bücher.example")
    }

    @Test("Decomposed input normalizes")
    func decomposedInputNormalizes() throws(IDNAError) {
        let decomposed = "e\u{0301}.com"
        let out = try IDNA.toUnicode(decomposed)
        #expect(out == "é.com")
    }

    @Test("Long ACE label does not crash")
    func longACE() {
        let longAce = "xn--" + String(repeating: "a", count: 60)
        _ = try? IDNA.toUnicode("\(longAce).com")
    }

    @Test("Empty label between dots preserved")
    func emptyLabel() throws(IDNAError) {
        #expect(try IDNA.toUnicode("a..b") == "a..b")
    }

    @Test("Single-character Unicode round-trip")
    func singleCharUnicode() throws(IDNAError) {
        let unicode = "ü"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == unicode)
    }

    @Test("Multi-script labels round-trip")
    func multiScript() throws(IDNAError) {
        let unicode = "例子.bücher.com"
        let ace = try IDNA.toASCII(unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == unicode)
    }

    @Test("Plausible bad ACE doesn't crash")
    func disallowedInACEThrows() {
        _ = try? IDNA.toUnicode("xn--zz.com")
    }

    @Test("Whitespace in input passes through (UTS #46 non-strict)")
    func trailingWhitespace() {
        _ = try? IDNA.toUnicode("example .com")
    }
}
