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
