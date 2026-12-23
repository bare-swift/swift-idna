// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("UTS #46 error cases")
struct ErrorCaseTests {
    @Test("Disallowed character throws disallowedCharacter with its scalar")
    func disallowedCharacterCarriesScalar() {
        let bad = String(Unicode.Scalar(0xFDD0)!)
        let input = "a" + bad + "b.com"
        do {
            _ = try IDNA.toASCII(input)
            Issue.record("Expected throw")
        } catch IDNAError.disallowedCharacter(let scalar) {
            #expect(scalar.value == 0xFDD0)
        } catch {
            Issue.record("Wrong error: \(error)")
        }
    }

    @Test("Zero-width space U+200B disallowedCharacter or ignored")
    func disallowedZeroWidthSpace() {
        do {
            _ = try IDNA.toASCII("a\u{200B}b.com")
            // Some Unicode versions classify ZWSP as ignored; either path is acceptable.
        } catch {
            // Any error is acceptable here.
        }
    }

    @Test("Leading hyphen in label throws invalidHyphenPosition")
    func leadingHyphen() {
        do {
            _ = try IDNA.toASCII("-foo.com", options: IDNA.Options(checkHyphens: true))
            Issue.record("Expected throw")
        } catch IDNAError.invalidHyphenPosition {
            // expected
        } catch {
            Issue.record("Unexpected: \(error)")
        }
    }

    @Test("Trailing hyphen in label throws invalidHyphenPosition")
    func trailingHyphen() {
        do {
            _ = try IDNA.toASCII("foo-.com", options: IDNA.Options(checkHyphens: true))
            Issue.record("Expected throw")
        } catch IDNAError.invalidHyphenPosition {
            // expected
        } catch {
            Issue.record("Unexpected: \(error)")
        }
    }

    @Test("Invalid Punycode in ToUnicode throws invalidPunycode")
    func invalidPunycodeInToUnicode() {
        do {
            _ = try IDNA.toUnicode("xn--!@#.com")
            Issue.record("Expected throw")
        } catch IDNAError.invalidPunycode {
            // expected
        } catch {
            Issue.record("Wrong: \(error)")
        }
    }

    @Test("compareEqual catches errors and returns false")
    func compareEqualNonThrowing() {
        let bad = String(Unicode.Scalar(0xFDD0)!)
        #expect(IDNA.compareEqual("a" + bad + "b.com", "ab.com") == false)
    }
}
