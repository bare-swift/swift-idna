// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

extension IDNA {
    /// RFC 3492 Punycode codec at the label level.
    ///
    /// Two granularities:
    /// - ``encode(_:)`` / ``decode(_:)`` work on raw Punycode strings
    ///   (no `xn--` prefix handling).
    /// - ``encodeLabel(_:)`` / ``decodeLabel(_:)`` work on full IDN labels
    ///   (add / strip the `xn--` ACE prefix when needed) and enforce the
    ///   RFC 5891 § 4.2 validity checks that don't require Unicode tables.
    public enum Punycode: Sendable {
        /// Encode a Unicode label to Punycode (without the `xn--` prefix).
        /// Pure ASCII input passes through unchanged. Throws
        /// ``IDNAError/invalidPunycode(_:)`` when the input is so long that a
        /// delta overflows 32 bits (RFC 3492 § 6.4).
        public static func encode(_ unicode: String) throws(IDNAError) -> String {
            if unicode.allSatisfy({ $0.isASCII }) {
                return unicode
            }
            let scalars = unicode.unicodeScalars.map { $0.value }
            return try PunycodeCodec.encode(scalars)
        }

        /// Decode a Punycode label (without the `xn--` prefix) to Unicode.
        public static func decode(_ punycode: String) throws(IDNAError) -> String {
            let scalars = try PunycodeCodec.decode(punycode)
            return scalarsToString(scalars)
        }

        /// Encode a label to its IDN ACE form. If the input contains any
        /// non-ASCII scalar, the result is `xn--` + Punycode-encoded.
        /// Pure ASCII input passes through unchanged. Throws as
        /// ``encode(_:)`` does.
        public static func encodeLabel(_ unicode: String) throws(IDNAError) -> String {
            if unicode.allSatisfy({ $0.isASCII }) {
                return unicode
            }
            return try "xn--" + encode(unicode)
        }

        /// Decode an IDN ACE label (strips `xn--` prefix and Punycode-
        /// decodes). Plain ASCII labels pass through after validity checks.
        public static func decodeLabel(_ ace: String) throws(IDNAError) -> String {
            try validateLabel(ace)
            if let payload = stripACEPrefix(ace) {
                let decoded = try decode(payload)
                if decoded.utf8.count > 63 {
                    throw .labelTooLong
                }
                return decoded
            }
            return ace
        }

        // MARK: - Internals

        private static func stripACEPrefix(_ label: String) -> String? {
            // ACE prefix is case-insensitive per RFC 5890 § 2.3.2.1.
            if label.count >= 4 {
                let prefix = label.prefix(4).lowercased()
                if prefix == "xn--" {
                    return String(label.dropFirst(4))
                }
            }
            return nil
        }

        private static func validateLabel(_ label: String) throws(IDNAError) {
            if label.isEmpty { return }
            // Length cap (DNS label limit).
            if label.utf8.count > 63 {
                throw .labelTooLong
            }
            // Leading / trailing hyphen.
            if label.hasPrefix("-") || label.hasSuffix("-") {
                throw .invalidHyphenPosition
            }
            // Hyphens at positions 3 AND 4 (1-indexed) — only allowed for xn--.
            let chars = Array(label)
            if chars.count >= 4 && chars[2] == "-" && chars[3] == "-" {
                let prefix = label.prefix(4).lowercased()
                if prefix != "xn--" {
                    throw .invalidHyphenPosition
                }
            }
        }

        private static func scalarsToString(_ scalars: [UInt32]) -> String {
            var out = ""
            out.reserveCapacity(scalars.count)
            for cp in scalars {
                if let scalar = Unicode.Scalar(cp) {
                    out.unicodeScalars.append(scalar)
                }
            }
            return out
        }
    }
}
