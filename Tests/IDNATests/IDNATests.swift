// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

import Testing
@testable import IDNA

@Suite("IDNAError")
struct IDNAErrorTests {
    @Test("exhaustiveness compile-check")
    func cases() {
        let e: IDNAError = .labelTooLong
        switch e {
        case .labelTooLong, .invalidPunycode, .invalidCodePoint, .invalidHyphenPosition,
             .disallowedCharacter, .mappingNotFound, .invalidACELabel, .leadingCombiningMark,
             .invalidJoiner, .bidiRule, .emptyLabel, .domainTooLong:
            #expect(true)
        }
    }

    @Test("invalidPunycode carries a diagnostic string")
    func invalidPunycodePayload() {
        let e: IDNAError = .invalidPunycode("digit out of range")
        if case .invalidPunycode(let s) = e {
            #expect(s == "digit out of range")
        } else {
            Issue.record("expected .invalidPunycode")
        }
    }
}

@Suite("PunycodeCodec encode (RFC 3492 § 6.3)")
struct PunycodeCodecEncodeTests {
    @Test("empty input produces empty output")
    func empty() {
        let result = try! PunycodeCodec.encode([])
        #expect(result == "")
    }

    @Test("all-basic input: 'Bach' → 'Bach-'")
    func allBasic() {
        let input: [UInt32] = [0x42, 0x61, 0x63, 0x68]  // "Bach"
        let result = try! PunycodeCodec.encode(input)
        #expect(result == "Bach-")
    }

    @Test("single non-basic: U+00FC → 'tda'")
    func singleNonBasic() {
        let result = try! PunycodeCodec.encode([0x00FC])
        #expect(result == "tda")
    }

    @Test("RFC 3492 § 7.1 (B): Chinese-simplified")
    func chineseSimplified() {
        let input: [UInt32] = [0x4ED6, 0x4EEC, 0x4E3A, 0x4EC0, 0x4E48, 0x4E0D, 0x8BF4, 0x4E2D, 0x6587]
        let result = try! PunycodeCodec.encode(input)
        #expect(result == "ihqwcrb4cv8a8dqg056pqjye")
    }

    @Test("RFC 3492 § 7.1 (D): Czech 'Pročprostěnemluvíčesky'")
    func czech() {
        let input: [UInt32] = [
            0x0050, 0x0072, 0x006F, 0x010D, 0x0070, 0x0072, 0x006F, 0x0073,
            0x0074, 0x011B, 0x006E, 0x0065, 0x006D, 0x006C, 0x0075, 0x0076,
            0x00ED, 0x010D, 0x0065, 0x0073, 0x006B, 0x0079,
        ]
        let result = try! PunycodeCodec.encode(input)
        #expect(result == "Proprostnemluvesky-uyb24dma41a")
    }

    @Test("mixed ASCII + non-ASCII: 'bücher'")
    func bucher() {
        let input: [UInt32] = [0x0062, 0x00FC, 0x0063, 0x0068, 0x0065, 0x0072]
        let result = try! PunycodeCodec.encode(input)
        #expect(result == "bcher-kva")
    }
}

@Suite("PunycodeCodec decode (RFC 3492 § 6.2)")
struct PunycodeCodecDecodeTests {
    @Test("empty input produces empty output")
    func empty() throws {
        let result = try PunycodeCodec.decode("")
        #expect(result.isEmpty)
    }

    @Test("all-basic input: 'Bach-' → 'Bach'")
    func allBasic() throws {
        let result = try PunycodeCodec.decode("Bach-")
        #expect(result == [0x42, 0x61, 0x63, 0x68])
    }

    @Test("single non-basic: 'tda' → U+00FC")
    func singleNonBasic() throws {
        let result = try PunycodeCodec.decode("tda")
        #expect(result == [0x00FC])
    }

    @Test("RFC 3492 § 7.1 (B): Chinese-simplified decode")
    func chineseSimplified() throws {
        let result = try PunycodeCodec.decode("ihqwcrb4cv8a8dqg056pqjye")
        let expected: [UInt32] = [0x4ED6, 0x4EEC, 0x4E3A, 0x4EC0, 0x4E48, 0x4E0D, 0x8BF4, 0x4E2D, 0x6587]
        #expect(result == expected)
    }

    @Test("RFC 3492 § 7.1 (D): Czech decode")
    func czech() throws {
        let result = try PunycodeCodec.decode("Proprostnemluvesky-uyb24dma41a")
        let expected: [UInt32] = [
            0x0050, 0x0072, 0x006F, 0x010D, 0x0070, 0x0072, 0x006F, 0x0073,
            0x0074, 0x011B, 0x006E, 0x0065, 0x006D, 0x006C, 0x0075, 0x0076,
            0x00ED, 0x010D, 0x0065, 0x0073, 0x006B, 0x0079,
        ]
        #expect(result == expected)
    }

    @Test("'bcher-kva' decodes to 'bücher'")
    func bucher() throws {
        let result = try PunycodeCodec.decode("bcher-kva")
        let expected: [UInt32] = [0x0062, 0x00FC, 0x0063, 0x0068, 0x0065, 0x0072]
        #expect(result == expected)
    }

    @Test("rejects digit out of range")
    func invalidDigit() {
        #expect(throws: IDNAError.self) {
            _ = try PunycodeCodec.decode("ab!cd")
        }
    }
}

@Suite("RFC 3492 § 7.1 worked-example round-trip")
struct PunycodeRFCVectorsTests {
    static let vectors: [(name: String, decoded: [UInt32], encoded: String)] = [
        ("A. Arabic (Egyptian)",
         [0x0644, 0x064A, 0x0647, 0x0645, 0x0627, 0x0628, 0x062A, 0x0643,
          0x0644, 0x0645, 0x0648, 0x0634, 0x0639, 0x0631, 0x0628, 0x064A, 0x061F],
         "egbpdaj6bu4bxfgehfvwxn"),

        ("B. Chinese (simplified)",
         [0x4ED6, 0x4EEC, 0x4E3A, 0x4EC0, 0x4E48, 0x4E0D, 0x8BF4, 0x4E2D, 0x6587],
         "ihqwcrb4cv8a8dqg056pqjye"),

        ("C. Chinese (traditional)",
         [0x4ED6, 0x5011, 0x7232, 0x4EC0, 0x9EBD, 0x4E0D, 0x8AAA, 0x4E2D, 0x6587],
         "ihqwctvzc91f659drss3x8bo0yb"),

        ("D. Czech",
         [0x0050, 0x0072, 0x006F, 0x010D, 0x0070, 0x0072, 0x006F, 0x0073,
          0x0074, 0x011B, 0x006E, 0x0065, 0x006D, 0x006C, 0x0075, 0x0076,
          0x00ED, 0x010D, 0x0065, 0x0073, 0x006B, 0x0079],
         "Proprostnemluvesky-uyb24dma41a"),

        ("E. Hebrew",
         [0x05DC, 0x05DE, 0x05D4, 0x05D4, 0x05DD, 0x05E4, 0x05E9, 0x05D5,
          0x05D8, 0x05DC, 0x05D0, 0x05DE, 0x05D3, 0x05D1, 0x05E8, 0x05D9,
          0x05DD, 0x05E2, 0x05D1, 0x05E8, 0x05D9, 0x05EA],
         "4dbcagdahymbxekheh6e0a7fei0b"),

        ("F. Hindi (Devanagari)",
         [0x092F, 0x0939, 0x0932, 0x094B, 0x0917, 0x0939, 0x093F, 0x0928,
          0x094D, 0x0926, 0x0940, 0x0915, 0x094D, 0x092F, 0x094B, 0x0902,
          0x0928, 0x0939, 0x0940, 0x0902, 0x092C, 0x094B, 0x0932, 0x0938,
          0x0915, 0x0924, 0x0947, 0x0939, 0x0948, 0x0902],
         "i1baa7eci9glrd9b2ae1bj0hfcgg6iyaf8o0a1dig0cd"),

        ("G. Japanese (kanji + hiragana)",
         [0x306A, 0x305C, 0x307F, 0x3093, 0x306A, 0x65E5, 0x672C, 0x8A9E,
          0x3092, 0x8A71, 0x3057, 0x3066, 0x304F, 0x308C, 0x306A, 0x3044,
          0x306E, 0x304B],
         "n8jok5ay5dzabd5bym9f0cm5685rrjetr6pdxa"),

        ("H. Korean (Hangul syllables)",
         [0xC138, 0xACC4, 0xC758, 0xBAA8, 0xB4E0, 0xC0AC, 0xB78C, 0xB4E4,
          0xC774, 0xD55C, 0xAD6D, 0xC5B4, 0xB97C, 0xC774, 0xD574, 0xD55C,
          0xB2E4, 0xBA74, 0xC5BC, 0xB9C8, 0xB098, 0xC88B, 0xC744, 0xAE4C],
         "989aomsvi5e83db1d2a355cv1e0vak1dwrv93d5xbh15a0dt30a5jpsd879ccm6fea98c"),

        ("I. Russian (Cyrillic)",
         [0x043F, 0x043E, 0x0447, 0x0435, 0x043C, 0x0443, 0x0436, 0x0435,
          0x043E, 0x043D, 0x0438, 0x043D, 0x0435, 0x0433, 0x043E, 0x0432,
          0x043E, 0x0440, 0x044F, 0x0442, 0x043F, 0x043E, 0x0440, 0x0443,
          0x0441, 0x0441, 0x043A, 0x0438],
         "b1abfaaepdrnnbgefbadotcwatmq2g4l"),

        ("J. Spanish",
         [0x0050, 0x006F, 0x0072, 0x0071, 0x0075, 0x00E9, 0x006E, 0x006F,
          0x0070, 0x0075, 0x0065, 0x0064, 0x0065, 0x006E, 0x0073, 0x0069,
          0x006D, 0x0070, 0x006C, 0x0065, 0x006D, 0x0065, 0x006E, 0x0074,
          0x0065, 0x0068, 0x0061, 0x0062, 0x006C, 0x0061, 0x0072, 0x0065,
          0x006E, 0x0045, 0x0073, 0x0070, 0x0061, 0x00F1, 0x006F, 0x006C],
         "PorqunopuedensimplementehablarenEspaol-fmd56a"),

        ("K. Vietnamese",
         [0x0054, 0x1EA1, 0x0069, 0x0073, 0x0061, 0x006F, 0x0068, 0x1ECD,
          0x006B, 0x0068, 0x00F4, 0x006E, 0x0067, 0x0074, 0x0068, 0x1EC3,
          0x0063, 0x0068, 0x1EC9, 0x006E, 0x00F3, 0x0069, 0x0074, 0x0069,
          0x1EBF, 0x006E, 0x0067, 0x0056, 0x0069, 0x1EC7, 0x0074],
         "TisaohkhngthchnitingVit-kjcr8268qyxafd2f1b9g"),
    ]

    @Test("RFC 3492 § 7.1 encode matches", arguments: PunycodeRFCVectorsTests.vectors)
    func encodeMatches(_ vec: (name: String, decoded: [UInt32], encoded: String)) {
        let result = try! PunycodeCodec.encode(vec.decoded)
        #expect(result == vec.encoded, "\(vec.name): expected \(vec.encoded), got \(result)")
    }

    @Test("RFC 3492 § 7.1 decode matches", arguments: PunycodeRFCVectorsTests.vectors)
    func decodeMatches(_ vec: (name: String, decoded: [UInt32], encoded: String)) throws {
        let result = try PunycodeCodec.decode(vec.encoded)
        #expect(result == vec.decoded, "\(vec.name): decode mismatch")
    }
}

@Suite("IDNA.Punycode label API")
struct PunycodeLabelTests {
    @Test("encode pure-ASCII label passes through unchanged")
    func encodeASCIIPassthrough() {
        #expect(try! IDNA.Punycode.encode("example") == "example")
    }

    @Test("encode Unicode label (no xn-- prefix added)")
    func encodeUnicodeNoPrefix() {
        let result = try! IDNA.Punycode.encode("bücher")
        #expect(result == "bcher-kva")
    }

    @Test("encodeLabel pure-ASCII passes through")
    func encodeLabelASCII() {
        #expect(try! IDNA.Punycode.encodeLabel("example") == "example")
    }

    @Test("encodeLabel Unicode adds xn-- prefix")
    func encodeLabelUnicode() {
        #expect(try! IDNA.Punycode.encodeLabel("bücher") == "xn--bcher-kva")
    }

    @Test("decode pure-Punycode (no prefix expected)")
    func decodeRaw() throws {
        #expect(try IDNA.Punycode.decode("bcher-kva") == "bücher")
    }

    @Test("decodeLabel strips xn-- prefix and decodes")
    func decodeLabelACE() throws {
        #expect(try IDNA.Punycode.decodeLabel("xn--bcher-kva") == "bücher")
    }

    @Test("decodeLabel plain-ASCII passes through")
    func decodeLabelPassthrough() throws {
        #expect(try IDNA.Punycode.decodeLabel("example") == "example")
    }

    @Test("validity: leading hyphen rejected")
    func leadingHyphen() {
        #expect(throws: IDNAError.invalidHyphenPosition) {
            _ = try IDNA.Punycode.decodeLabel("-foo")
        }
    }

    @Test("validity: trailing hyphen rejected")
    func trailingHyphen() {
        #expect(throws: IDNAError.invalidHyphenPosition) {
            _ = try IDNA.Punycode.decodeLabel("foo-")
        }
    }

    @Test("validity: hyphens at positions 3+4 allowed only for xn--")
    func position34HyphensOnlyForACE() {
        // OK: actual xn-- prefix.
        #expect(throws: Never.self) {
            _ = try IDNA.Punycode.decodeLabel("xn--bcher-kva")
        }
        // Bad: any other label with hyphens at positions 3 AND 4.
        #expect(throws: IDNAError.invalidHyphenPosition) {
            _ = try IDNA.Punycode.decodeLabel("ab--foo")
        }
    }

    @Test("validity: label > 63 octets rejected on decode of long output")
    func labelTooLong() {
        let longAscii = String(repeating: "a", count: 70)
        let encoded = try! "xn--" + IDNA.Punycode.encode(longAscii)
        #expect(throws: IDNAError.labelTooLong) {
            _ = try IDNA.Punycode.decodeLabel(encoded)
        }
    }
}

@Suite("IDNA hostname-level API")
struct IDNAHostnameAPITests {
    @Test("empty input round-trips")
    func empty() throws {
        #expect(try IDNA.toASCII("") == "")
        #expect(try IDNA.toUnicode("") == "")
    }

    @Test("pure-ASCII hostname passes through")
    func asciiPassthrough() throws {
        #expect(try IDNA.toASCII("example.com") == "example.com")
        #expect(try IDNA.toUnicode("example.com") == "example.com")
    }

    @Test("Unicode hostname → ACE")
    func unicodeToACE() throws {
        #expect(try IDNA.toASCII("bücher.example") == "xn--bcher-kva.example")
    }

    @Test("ACE hostname → Unicode")
    func aceToUnicode() throws {
        #expect(try IDNA.toUnicode("xn--bcher-kva.example") == "bücher.example")
    }

    @Test("mixed labels: one Unicode, one ASCII")
    func mixedLabels() throws {
        let ace = try IDNA.toASCII("bücher.example.com")
        #expect(ace == "xn--bcher-kva.example.com")
        #expect(try IDNA.toUnicode(ace) == "bücher.example.com")
    }

    @Test("multi-label all-Unicode")
    func multiLabelUnicode() throws {
        let ace = try IDNA.toASCII("bücher.müller")
        #expect(ace == "xn--bcher-kva.xn--mller-kva")
        #expect(try IDNA.toUnicode(ace) == "bücher.müller")
    }

    @Test("compareEqual: Unicode form vs ACE form")
    func compareEqualUnicodeAndACE() {
        #expect(IDNA.compareEqual("bücher.example", "xn--bcher-kva.example"))
    }

    @Test("compareEqual: case-insensitive on ACE comparison")
    func compareEqualCaseInsensitive() {
        #expect(IDNA.compareEqual("bücher.example", "XN--BCHER-KVA.example"))
    }

    @Test("compareEqual: different hostnames")
    func compareEqualDifferent() {
        #expect(!IDNA.compareEqual("bücher.example", "müller.example"))
    }

    @Test("compareEqual: simple ASCII inequality")
    func compareEqualSimpleASCIINotEqual() {
        #expect(!IDNA.compareEqual("a", "b"))
    }
}
