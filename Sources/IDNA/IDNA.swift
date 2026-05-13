// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Sendable, Foundation-free IDN (Internationalized Domain Name) codec.
///
/// **v0.1 scope is RFC 3492 Punycode only.** UTS #46 mapping (case
/// folding, disallowed-char checks, Deviation handling) and NFC
/// normalization are deferred to v0.2. v0.1 callers MUST pre-normalize:
/// lowercase + NFC-normalize input before calling ``toASCII(_:)``.
///
/// ```swift
/// import IDNA
///
/// IDNA.toASCII("bücher.example")              // "xn--bcher-kva.example"
/// try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
/// IDNA.compareEqual("Bücher.example",
///                   "xn--bcher-kva.example")  // true (ACE-form case-fold)
/// ```
///
/// Per [RFC-0018](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0018-phase-13-anchor-internationalization.md),
/// this is Tranche 13B of Phase 13's internationalization wave.
public enum IDNA: Sendable {
    /// Convert a Unicode hostname to ACE (Punycode) form. Each label is
    /// encoded independently; labels that are already pure ASCII pass
    /// through unchanged. Empty input returns empty.
    ///
    /// Pre-normalization is the CALLER's responsibility in v0.1.
    public static func toASCII(_ host: String) -> String {
        if host.isEmpty { return "" }
        var out: [String] = []
        out.reserveCapacity(8)
        for label in host.split(separator: ".", omittingEmptySubsequences: false) {
            out.append(Punycode.encodeLabel(String(label)))
        }
        return out.joined(separator: ".")
    }

    /// Convert an ACE hostname back to Unicode. Labels prefixed with
    /// `xn--` are Punycode-decoded; other labels pass through after
    /// RFC 5891 § 4.2 validity checks.
    public static func toUnicode(_ host: String) throws(IDNAError) -> String {
        if host.isEmpty { return "" }
        var out: [String] = []
        out.reserveCapacity(8)
        for label in host.split(separator: ".", omittingEmptySubsequences: false) {
            out.append(try Punycode.decodeLabel(String(label)))
        }
        return out.joined(separator: ".")
    }

    /// Case-insensitive ACE-form equality. Encode both sides via
    /// ``toASCII(_:)`` and compare lowercased results. Returns `false` if
    /// either argument's ACE encoding fails (rather than throwing —
    /// equality queries shouldn't trap).
    public static func compareEqual(_ a: String, _ b: String) -> Bool {
        toASCII(a).lowercased() == toASCII(b).lowercased()
    }
}
