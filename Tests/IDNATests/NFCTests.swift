// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("NFC normalization")
struct NFCTests {
    private static func scalars(_ s: String) -> [Unicode.Scalar] {
        Array(s.unicodeScalars)
    }

    @Test("ASCII passes through unchanged")
    func asciiIdentity() {
        let input = Self.scalars("hello")
        #expect(NFC.normalize(input) == input)
    }

    @Test("'é' (precomposed U+00E9) is already NFC")
    func precomposedEIsIdentity() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0x00E9)!]
        #expect(NFC.normalize(input) == input)
    }

    @Test("'e' + combining acute composes to 'é'")
    func eDecomposedComposes() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0x0065)!, Unicode.Scalar(0x0301)!]
        let expected: [Unicode.Scalar] = [Unicode.Scalar(0x00E9)!]
        #expect(NFC.normalize(input) == expected)
    }

    @Test("two combining marks reorder by CCC after fullDecompose + canonicalOrder")
    func combiningMarksReorder() {
        let input: [Unicode.Scalar] = [
            Unicode.Scalar(0x0061)!,
            Unicode.Scalar(0x0301)!,
            Unicode.Scalar(0x0327)!
        ]
        var decomposed = NFC.fullDecompose(input)
        NFC.canonicalOrder(&decomposed)
        #expect(decomposed == [0x0061, 0x0327, 0x0301])
    }

    @Test("'ñ' (U+00F1 precomposed) stays as one scalar")
    func nTildePrecomposedIsIdentity() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0x00F1)!]
        #expect(NFC.normalize(input) == input)
    }

    @Test("'n' + combining tilde composes to 'ñ'")
    func nDecomposedComposes() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0x006E)!, Unicode.Scalar(0x0303)!]
        #expect(NFC.normalize(input) == [Unicode.Scalar(0x00F1)!])
    }

    @Test("'A' + combining ring composes to 'Å'")
    func aRingComposes() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0x0041)!, Unicode.Scalar(0x030A)!]
        #expect(NFC.normalize(input) == [Unicode.Scalar(0x00C5)!])
    }

    @Test("Hangul precomposed syllable stays unchanged")
    func hangulPrecomposedIsIdentity() {
        let input: [Unicode.Scalar] = [Unicode.Scalar(0xAC00)!]
        #expect(NFC.normalize(input) == input)
    }

    @Test("ASCII string with embedded combining mark normalizes")
    func mixedString() {
        let input = Array("re\u{0301}sume\u{0301}".unicodeScalars)
        let expected = Array("résumé".unicodeScalars)
        #expect(NFC.normalize(input) == expected)
    }

    @Test("Independent combining marks on different bases compose independently")
    func twoSeparatedComposites() {
        let input = Array("a\u{0301}b\u{0301}".unicodeScalars)
        let actual = NFC.normalize(input)
        #expect(actual.count == 3)
        #expect(actual[0] == Unicode.Scalar(0x00E1)!)
        #expect(actual[1] == Unicode.Scalar(0x0062)!)
        #expect(actual[2] == Unicode.Scalar(0x0301)!)
    }

    @Test("a + cedilla + acute composes acute onto 'a' (cedilla doesn't block)")
    func orderingRun() {
        // Input scalars [a, cedilla(CCC 202), acute(CCC 230)].
        // canonicalOrder keeps them in that order (already sorted).
        // canonicalCompose: cedilla doesn't compose with 'a'. Acute's prior CCC boundary is 202 < 230,
        // so acute is NOT blocked; (a, acute) → 'á'. Result: [á, cedilla].
        let input: [Unicode.Scalar] = [
            Unicode.Scalar(0x0061)!,
            Unicode.Scalar(0x0327)!,
            Unicode.Scalar(0x0301)!
        ]
        let out = NFC.normalize(input)
        #expect(out.count == 2)
        #expect(out[0] == Unicode.Scalar(0x00E1)!)  // 'á'
        #expect(out[1] == Unicode.Scalar(0x0327)!)  // cedilla
    }

    @Test("empty input")
    func emptyInput() {
        #expect(NFC.normalize([]) == [])
    }

    @Test("long ASCII string round-trips identically via fast path")
    func longAsciiFastPath() {
        let input = Array(String(repeating: "abcdefghij", count: 50).unicodeScalars)
        #expect(NFC.normalize(input) == input)
    }

    @Test("CCC table contains expected value for combining acute (230)")
    func cccLookupAcute() {
        #expect(NFC.ccc(0x0301) == 230)
    }

    @Test("CCC table returns 0 for non-combining ASCII")
    func cccLookupAscii() {
        #expect(NFC.ccc(0x0061) == 0)
    }
}
