// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Sendable, Foundation-free IDN (Internationalized Domain Name) codec.
///
/// v0.2 implements UTS #46 + NFC normalization. v0.1's pre-normalization
/// contract is removed: callers may pass arbitrary Unicode hostnames.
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
/// **Migration from v0.1:** `toASCII(_:)` is now `throws(IDNAError)`.
/// See CHANGELOG for details.
public enum IDNA: Sendable {
    /// Convert a Unicode hostname to ACE per UTS #46. Maps each scalar
    /// through the UTS #46 mapping table (Unicode 16.0), NFC-normalizes,
    /// then Punycode-encodes any non-ASCII labels.
    ///
    /// Hardcodes UTS #46 defaults: nontransitional handling and non-strict
    /// STD3 ASCII validation. The Bidi rule and ContextJ/O rules are
    /// deferred to v0.3.
    public static func toASCII(_ host: String) throws(IDNAError) -> String {
        try UTS46.toASCII(host)
    }

    /// Convert an ACE hostname back to Unicode per UTS #46. Punycode-decodes
    /// each `xn--*` label, applies the UTS #46 mapping table, NFC-normalizes,
    /// and validates label lengths.
    public static func toUnicode(_ host: String) throws(IDNAError) -> String {
        try UTS46.toUnicode(host)
    }

    /// Case-insensitive ACE-form equality. Non-throwing — encoding failures
    /// surface as `false` rather than throws.
    public static func compareEqual(_ a: String, _ b: String) -> Bool {
        do {
            return try toASCII(a).lowercased() == toASCII(b).lowercased()
        } catch {
            return false
        }
    }
}
