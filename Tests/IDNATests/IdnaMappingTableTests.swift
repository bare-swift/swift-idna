// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Testing
@testable import IDNA

@Suite("IdnaMappingTable lookup")
struct IdnaMappingTableTests {
    @Test("ASCII letter 'a' is valid with no mapping")
    func asciiLowercaseIsValid() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar("a"))
        #expect(r.status == .valid)
        #expect(r.mapping.isEmpty)
    }

    @Test("ASCII uppercase 'A' maps to lowercase 'a'")
    func asciiUppercaseMaps() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar("A"))
        #expect(r.status == .mapped)
        #expect(Array(r.mapping) == [0x61])
    }

    @Test("full-width digit U+FF10 maps to ASCII '0'")
    func fullwidthDigitMaps() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0xFF10)!)
        #expect(r.status == .mapped)
        #expect(Array(r.mapping) == [0x30])
    }

    @Test("Greek small final sigma U+03C2 is deviation")
    func greekFinalSigmaIsDeviation() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0x03C2)!)
        #expect(r.status == .deviation)
    }

    @Test("zero-width joiner U+200D is deviation")
    func zwjIsDeviation() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0x200D)!)
        #expect(r.status == .deviation)
    }

    @Test("soft hyphen U+00AD is ignored")
    func softHyphenIsIgnored() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0x00AD)!)
        #expect(r.status == .ignored)
    }

    @Test("U+0000 NULL is valid per UTS #46 (NV8 — IDNA2008-invalid but UTS #46 lets it through)")
    func nullIsValidPerUTS46() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0))
        #expect(r.status == .valid)
    }

    @Test("U+FDD0 noncharacter is disallowed")
    func noncharacterIsDisallowed() {
        let r = IdnaMappingTable.lookup(Unicode.Scalar(0xFDD0)!)
        #expect(r.status == .disallowed)
    }
}
