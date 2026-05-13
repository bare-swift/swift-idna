// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Internal UTS #46 mapping table lookup. Not public; consumers use
/// ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
@usableFromInline
internal enum IdnaMappingTable {
    @usableFromInline
    internal enum Status: UInt8 {
        case valid = 0
        case ignored = 1
        case mapped = 2
        case deviation = 3
        case disallowed = 4
        case disallowed_STD3_valid = 5
        case disallowed_STD3_mapped = 6
    }

    @usableFromInline
    internal struct LookupResult {
        @usableFromInline let status: Status
        @usableFromInline let mapping: ArraySlice<UInt32>

        @usableFromInline init(status: Status, mapping: ArraySlice<UInt32>) {
            self.status = status
            self.mapping = mapping
        }
    }

    // Lookup body comes in Task 6. Generated/IdnaMappingTable+Data.swift
    // provides rangeStarts / rangeEnds / rangeStatus / rangeMappingOffset /
    // rangeMappingLength / mappingPayload.
}
