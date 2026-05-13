// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("Round-trip ToASCII → ToUnicode")
struct RoundTripTests {
    static let vectors: [(unicode: String, name: String)] = [
        ("bücher.example",     "Latin umlaut"),
        ("café.example",       "Latin acute"),
        ("naïve.example",      "Latin diaeresis"),
        ("müller.example",     "Latin umlaut"),
        ("例子.com",            "Chinese simplified"),
        ("παράδειγμα.com",     "Greek"),
        ("пример.com",         "Cyrillic"),
        ("مثال.com",           "Arabic"),
        ("مثال.إختبار",        "Arabic two-label"),
        ("résumé",             "Single label Latin")
    ]

    @Test("Round-trip: Unicode → ACE → Unicode preserves original", arguments: Self.vectors)
    func roundTripUnicodeACE(vector: (unicode: String, name: String)) throws(IDNAError) {
        let ace = try IDNA.toASCII(vector.unicode)
        let back = try IDNA.toUnicode(ace)
        #expect(back == vector.unicode, "\(vector.name): expected \(vector.unicode), got \(back)")
    }

    @Test("Round-trip: ACE → Unicode → ACE preserves ACE", arguments: Self.vectors)
    func roundTripACEUnicode(vector: (unicode: String, name: String)) throws(IDNAError) {
        let ace = try IDNA.toASCII(vector.unicode)
        let backToACE = try IDNA.toASCII(try IDNA.toUnicode(ace))
        #expect(backToACE == ace, "\(vector.name): ACE round-trip failed")
    }
}
