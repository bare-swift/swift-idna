// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Internal NFC normalization (Unicode TR #15). Not public; consumers use
/// ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
@usableFromInline
internal enum NFC {
    // Algorithm body comes in Tasks 8-10. Generated/NFC+Data.swift provides
    // cccCodePoints / cccValues / decompKeys / decompOffsets / decompLengths /
    // decompPayload / compFirst / compSecond / compResult / nfcQCNo.
}
