// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Errors thrown by ``IDNA/toASCII(_:)`` / ``IDNA/toUnicode(_:)``.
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

    /// A scalar in the input is `disallowed` per UTS #46 § 4 Table 1.
    /// The associated scalar identifies the offending code point.
    /// Added in v0.2.
    case disallowedCharacter(Unicode.Scalar)

    /// A scalar in the input is not covered by the UTS #46 mapping table.
    /// Defensive — should not occur with the bundled Unicode 16.0 table.
    /// Added in v0.2.
    case mappingNotFound(Unicode.Scalar)
}
