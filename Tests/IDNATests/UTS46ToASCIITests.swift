// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("UTS #46 ToASCII")
struct UTS46ToASCIITests {
    @Test("ASCII passes through unchanged")
    func ascii() throws(IDNAError) {
        #expect(try IDNA.toASCII("example.com") == "example.com")
    }

    @Test("Mixed-case ASCII lowercases")
    func mixedCaseASCII() throws(IDNAError) {
        #expect(try IDNA.toASCII("EXAMPLE.COM") == "example.com")
    }

    @Test("ümlaut: bücher.example")
    func umlaut() throws(IDNAError) {
        #expect(try IDNA.toASCII("bücher.example") == "xn--bcher-kva.example")
    }

    @Test("Mixed-case Unicode: Bücher.Example")
    func mixedCaseUnicode() throws(IDNAError) {
        #expect(try IDNA.toASCII("Bücher.Example") == "xn--bcher-kva.example")
    }

    @Test("Greek: παράδειγμα.com")
    func greek() throws(IDNAError) {
        let out = try IDNA.toASCII("παράδειγμα.com")
        #expect(out.hasPrefix("xn--"))
        #expect(out.hasSuffix(".com"))
    }

    @Test("Chinese simplified: 例子.com")
    func chineseSimplified() throws(IDNAError) {
        let out = try IDNA.toASCII("例子.com")
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Full-width digit U+FF10 maps to ASCII '0'")
    func fullwidthDigitMaps() throws(IDNAError) {
        #expect(try IDNA.toASCII("\u{FF10}.com") == "0.com")
    }

    @Test("Soft hyphen U+00AD is ignored")
    func softHyphenDropped() throws(IDNAError) {
        #expect(try IDNA.toASCII("a\u{00AD}b.com") == "ab.com")
    }

    @Test("Combining mark decomposed input composes via NFC")
    func decomposedComposes() throws(IDNAError) {
        let decomposed = "e\u{0301}.com"
        let precomposed = "é.com"
        let aceFromDecomposed = try IDNA.toASCII(decomposed)
        let aceFromPrecomposed = try IDNA.toASCII(precomposed)
        #expect(aceFromDecomposed == aceFromPrecomposed)
    }

    @Test("Already-ACE label passes through")
    func aceLabelPassesThrough() throws(IDNAError) {
        #expect(try IDNA.toASCII("xn--bcher-kva.example") == "xn--bcher-kva.example")
    }

    @Test("Mixed labels: one ASCII, one Unicode")
    func mixedLabels() throws(IDNAError) {
        let out = try IDNA.toASCII("café.example")
        #expect(out.hasSuffix(".example"))
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Multiple Unicode labels")
    func multipleUnicodeLabels() throws(IDNAError) {
        let out = try IDNA.toASCII("café.müller")
        let parts = out.split(separator: ".")
        #expect(parts.count == 2)
        #expect(parts.allSatisfy { $0.hasPrefix("xn--") })
    }

    @Test("Empty string returns empty")
    func empty() throws(IDNAError) {
        #expect(try IDNA.toASCII("") == "")
    }

    @Test("Single label without dot")
    func singleLabel() throws(IDNAError) {
        #expect(try IDNA.toASCII("Example") == "example")
    }

    @Test("Trailing dot preserved")
    func trailingDot() throws(IDNAError) {
        #expect(try IDNA.toASCII("example.com.") == "example.com.")
    }

    @Test("Multiple consecutive dots preserved")
    func consecutiveDots() throws(IDNAError) {
        #expect(try IDNA.toASCII("a..b") == "a..b")
    }

    @Test("Disallowed character throws")
    func disallowedThrows() {
        // U+FDD0 is a noncharacter; construct outside the string literal.
        let bad = String(Unicode.Scalar(0xFDD0)!)
        let input = "a" + bad + "b.com"
        do {
            _ = try IDNA.toASCII(input)
            Issue.record("Expected throw")
        } catch IDNAError.disallowedCharacter {
            // expected
        } catch {
            Issue.record("Wrong error: \(error)")
        }
    }

    @Test("Long Unicode label may exceed 63 bytes after ACE")
    func labelTooLong() {
        let longLabel = String(repeating: "ü", count: 50)
        do {
            _ = try IDNA.toASCII("\(longLabel).com")
        } catch IDNAError.labelTooLong {
            // expected
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Leading hyphen rejected")
    func leadingHyphenRejected() {
        do {
            _ = try IDNA.toASCII("-foo.com", options: IDNA.Options(checkHyphens: true))
            Issue.record("Expected throw")
        } catch IDNAError.invalidHyphenPosition {
            // expected
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Trailing hyphen rejected")
    func trailingHyphenRejected() {
        do {
            _ = try IDNA.toASCII("foo-.com", options: IDNA.Options(checkHyphens: true))
            Issue.record("Expected throw")
        } catch IDNAError.invalidHyphenPosition {
            // expected
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Sharp s 'ß' nontransitional (deviation)")
    func sharpS() throws(IDNAError) {
        let out = try IDNA.toASCII("faß.de")
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Greek final sigma 'ς' nontransitional (deviation)")
    func finalSigma() throws(IDNAError) {
        let out = try IDNA.toASCII("ς.example")
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Cyrillic example")
    func cyrillic() throws(IDNAError) {
        let out = try IDNA.toASCII("пример.com")
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Arabic example")
    func arabic() throws(IDNAError) {
        let out = try IDNA.toASCII("مثال.com")
        #expect(out.hasPrefix("xn--"))
    }

    @Test("Already-lowercase Unicode encodes to expected ACE")
    func lowercaseUnicode() throws(IDNAError) {
        let out = try IDNA.toASCII("café.com")
        #expect(out == "xn--caf-dma.com")
    }
}
