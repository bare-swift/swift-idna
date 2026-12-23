// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Sendable, Foundation-free IDN (Internationalized Domain Name) codec.
///
/// Implements UTS #46 (Unicode 16.0, nontransitional) with its validity
/// criteria, ported from the `idna` 1.1.0 crate.
///
/// ```swift
/// import IDNA
///
/// try IDNA.toASCII("Bücher.Example")          // "xn--bcher-kva.example"
/// try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
/// IDNA.compareEqual("Bücher.Example",
///                   "xn--bcher-kva.example") // true
/// ```
///
/// Pass ``Options/strict`` for names that must be valid DNS host names.
public enum IDNA: Sendable {
    /// The UTS #46 processing options that differ between uses. The bidi and
    /// joiner rules (`CheckBidi`, `CheckJoiners`) are always on, as in the
    /// `idna` crate, and processing is always nontransitional.
    public struct Options: Sendable, Hashable {
        /// `UseSTD3ASCIIRules`: ASCII other than `a-z`, `0-9`, `-` and `.`
        /// is an error, after mapping (so `⑴`, which maps to `(1)`, fails).
        public var useSTD3ASCIIRules: Bool
        /// `CheckHyphens`: a label must not start or end with `-`, or have
        /// `--` in its third and fourth positions.
        public var checkHyphens: Bool
        /// `VerifyDnsLength`, for ``IDNA/toASCII(_:options:)`` only: no empty
        /// label or trailing dot, labels of at most 63 bytes and names of
        /// at most 253.
        public var verifyDnsLength: Bool

        public init(useSTD3ASCIIRules: Bool = false, checkHyphens: Bool = false, verifyDnsLength: Bool = false) {
            self.useSTD3ASCIIRules = useSTD3ASCIIRules
            self.checkHyphens = checkHyphens
            self.verifyDnsLength = verifyDnsLength
        }

        /// All three off: the crate's `domain_to_ascii`, and the WHATWG URL
        /// Standard's "domain to ASCII" (with `beStrict` false). The default.
        public static let lenient = Options()

        /// All three on: the crate's `domain_to_ascii_strict`, for names that
        /// must be valid DNS host names. The `IdnaTestV2` configuration.
        public static let strict = Options(useSTD3ASCIIRules: true, checkHyphens: true, verifyDnsLength: true)
    }

    /// Converts a host name to its ASCII (ACE) form per UTS #46 `ToASCII`.
    ///
    /// Maps each scalar through the Unicode 16.0 mapping table, normalizes to
    /// NFC, checks every label (Punycode labels, combining marks, joiners,
    /// the bidi rule, and the rules `options` turns on), and Punycode-encodes
    /// the non-ASCII labels.
    public static func toASCII(_ host: String, options: Options = .lenient) throws(IDNAError) -> String {
        try UTS46.toASCII(host, options)
    }

    /// Converts a host name to Unicode per UTS #46 `ToUnicode`: the same
    /// processing as ``toASCII(_:options:)``, returning each label decoded.
    /// `options.verifyDnsLength` is ignored.
    public static func toUnicode(_ host: String, options: Options = .lenient) throws(IDNAError) -> String {
        try UTS46.toUnicode(host, options)
    }

    /// Case-insensitive ACE-form equality under ``Options/lenient``.
    /// Non-throwing: a name that fails processing compares unequal.
    public static func compareEqual(_ a: String, _ b: String) -> Bool {
        do {
            return try toASCII(a).lowercased() == toASCII(b).lowercased()
        } catch {
            return false
        }
    }
}
