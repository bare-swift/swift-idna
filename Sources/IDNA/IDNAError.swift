// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Errors thrown by ``IDNA/toUnicode(_:)`` / ``IDNA/Punycode/decode(_:)``
/// and the related label-level functions.
public enum IDNAError: Error, Equatable, Sendable {
    /// A decoded label exceeded the 63-byte DNS label limit
    /// (RFC 1034 § 3.5 / RFC 5891 § 4.2.4).
    case labelTooLong

    /// Punycode decode failed. The associated string is a diagnostic
    /// identifying where in the decode the failure happened (e.g.
    /// `"digit out of range"`, `"input overflow"`).
    case invalidPunycode(String)

    /// Decoded Punycode produced a code point outside the legal Unicode
    /// range (must be ≤ 0x10FFFF and not in the surrogate range
    /// 0xD800..0xDFFF).
    case invalidCodePoint

    /// A label had a hyphen in a disallowed position per RFC 5891 § 4.2.3.1:
    /// leading, trailing, or at BOTH positions 3 and 4 when the label is
    /// not the `xn--*` ACE form.
    case invalidHyphenPosition
}
