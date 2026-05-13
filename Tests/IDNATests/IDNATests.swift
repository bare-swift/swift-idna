// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

import Testing
@testable import IDNA

@Suite("IDNAError")
struct IDNAErrorTests {
    @Test("exhaustiveness compile-check")
    func cases() {
        let e: IDNAError = .labelTooLong
        switch e {
        case .labelTooLong, .invalidPunycode, .invalidCodePoint, .invalidHyphenPosition:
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
        let result = PunycodeCodec.encode([])
        #expect(result == "")
    }

    @Test("all-basic input: 'Bach' → 'Bach-'")
    func allBasic() {
        let input: [UInt32] = [0x42, 0x61, 0x63, 0x68]  // "Bach"
        let result = PunycodeCodec.encode(input)
        #expect(result == "Bach-")
    }

    @Test("single non-basic: U+00FC → 'tda'")
    func singleNonBasic() {
        let result = PunycodeCodec.encode([0x00FC])
        #expect(result == "tda")
    }

    @Test("RFC 3492 § 7.1 (B): Chinese-simplified")
    func chineseSimplified() {
        let input: [UInt32] = [0x4ED6, 0x4EEC, 0x4E3A, 0x4EC0, 0x4E48, 0x4E0D, 0x8BF4, 0x4E2D, 0x6587]
        let result = PunycodeCodec.encode(input)
        #expect(result == "ihqwcrb4cv8a8dqg056pqjye")
    }

    @Test("RFC 3492 § 7.1 (D): Czech 'Pročprostěnemluvíčesky'")
    func czech() {
        let input: [UInt32] = [
            0x0050, 0x0072, 0x006F, 0x010D, 0x0070, 0x0072, 0x006F, 0x0073,
            0x0074, 0x011B, 0x006E, 0x0065, 0x006D, 0x006C, 0x0075, 0x0076,
            0x00ED, 0x010D, 0x0065, 0x0073, 0x006B, 0x0079,
        ]
        let result = PunycodeCodec.encode(input)
        #expect(result == "Proprostnemluvesky-uyb24dma41a")
    }

    @Test("mixed ASCII + non-ASCII: 'bücher'")
    func bucher() {
        let input: [UInt32] = [0x0062, 0x00FC, 0x0063, 0x0068, 0x0065, 0x0072]
        let result = PunycodeCodec.encode(input)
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
