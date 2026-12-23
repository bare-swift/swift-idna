// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Errors thrown by ``IDNA/toASCII(_:options:)`` and
/// ``IDNA/toUnicode(_:options:)``.
public enum IDNAError: Error, Equatable, Sendable {
    /// A label is too long: over 63 bytes in the ASCII result when
    /// ``IDNA/Options/verifyDnsLength`` is on (RFC 1034 § 3.5), or a
    /// non-ASCII label of over 1,000 scalars, which the `idna` crate rejects
    /// to keep Punycode encoding from going quadratic.
    case labelTooLong

    /// Punycode decode failed. The associated string is a diagnostic
    /// identifying where in the decode the failure happened (e.g.
    /// `"digit out of range"`, `"input overflow"`).
    case invalidPunycode(String)

    /// Decoded Punycode produced a code point outside the legal Unicode
    /// range (must be ≤ 0x10FFFF and not in the surrogate range
    /// 0xD800..0xDFFF).
    case invalidCodePoint

    /// With ``IDNA/Options/checkHyphens``, a label starts or ends with a
    /// hyphen, or has hyphens in both its third and fourth positions
    /// (UTS #46 V2, V3).
    case invalidHyphenPosition

    /// A scalar is `disallowed` in the UTS #46 mapping table, or, with
    /// ``IDNA/Options/useSTD3ASCIIRules``, is ASCII other than `a-z`, `0-9`,
    /// `-` and `.` after mapping.
    case disallowedCharacter(Unicode.Scalar)

    /// A scalar in the input is not covered by the UTS #46 mapping table.
    /// Defensive — should not occur with the bundled Unicode 16.0 table.
    /// Added in v0.2.
    case mappingNotFound(Unicode.Scalar)

    /// An `xn--` label is not a valid encoding of a valid label: it has
    /// non-ASCII after the prefix, decodes to nothing or to ASCII only, or
    /// decodes to text that isn't NFC, holds a dot, or holds code points
    /// whose status isn't `valid` (UTS #46 § 4.1, V1, V4, V6). Added in 0.3.
    case invalidACELabel

    /// A label starts with a combining mark (`General_Category=Mark`,
    /// UTS #46 V5). Added in 0.3.
    case leadingCombiningMark

    /// U+200C ZERO WIDTH NON-JOINER or U+200D ZERO WIDTH JOINER is outside
    /// the contexts RFC 5892 Appendix A.1 and A.2 allow (UTS #46 V7).
    /// Added in 0.3.
    case invalidJoiner

    /// The name has right-to-left characters and a label breaks one of the
    /// six rules of RFC 5893 § 2 (UTS #46 V8). Added in 0.3.
    case bidiRule

    /// With ``IDNA/Options/verifyDnsLength``, the name is empty, has an
    /// empty label, or ends with a dot. Added in 0.3.
    case emptyLabel

    /// With ``IDNA/Options/verifyDnsLength``, the ASCII name is longer than
    /// 253 bytes. Added in 0.3.
    case domainTooLong
}
