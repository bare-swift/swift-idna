# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-05-13

### Added
- `IDNA.toASCII(_ host: String) -> String` — Unicode hostname → ACE Punycode.
- `IDNA.toUnicode(_ host: String) throws(IDNAError) -> String` — ACE → Unicode.
- `IDNA.compareEqual(_:_:) -> Bool` — non-throwing case-insensitive ACE-form equality.
- `IDNA.Punycode` nested enum:
  - `encode(_:) -> String` / `decode(_:) throws -> String` — raw RFC 3492 codec at the label level (no `xn--` prefix).
  - `encodeLabel(_:) -> String` / `decodeLabel(_:) throws -> String` — label-level with `xn--` ACE prefix handling + RFC 5891 § 4.2 validity checks.
- `IDNAError` typed-throws enum: `labelTooLong`, `invalidPunycode(String)`, `invalidCodePoint`, `invalidHyphenPosition`.
- RFC 5891 § 4.2 validity (subset that doesn't need Unicode tables): label length ≤ 63 octets, no leading/trailing hyphen, hyphens at positions 3-4 only allowed for `xn--*` labels.
- 38 tests across 6 suites including:
  - IDNAError exhaustiveness (2 tests)
  - PunycodeCodec encode (6 tests, including 2 RFC vectors as direct samples)
  - PunycodeCodec decode (7 tests including error paths)
  - **RFC 3492 § 7.1 worked-example round-trip** parametrized over all 11 vectors × encode+decode = 22 cases (Arabic / Chinese simplified+traditional / Czech / Hebrew / Hindi / Japanese / Korean / Russian / Spanish / Vietnamese)
  - IDNA.Punycode label API + validity (11 tests)
  - IDNA hostname-level toASCII / toUnicode / compareEqual (10 tests)

### Dependencies
**None.** No swift-bytes, no Foundation, no swift-crypto.

### v0.1 scope — Punycode-only
- IS: RFC 3492 Punycode codec, RFC 5891 § 4.2 spec-driven validity checks.
- IS NOT: UTS #46 mapping table (Disallowed / Mapped / Deviation classifications), NFC normalization, Bidi rule, ContextJ/O rules. **Callers must pre-normalize** (lowercase ASCII, NFC-normalize Unicode) before calling `toASCII`.

### Limitations (out of scope for v0.1)
- **UTS #46 mapping** — deferred to v0.2.
- **NFC normalization** — deferred to v0.2.
- **Bidi / ContextJ / ContextO rules** — deferred to v0.2+.
- **IDNA 2003 compatibility mode** — out of scope; IDNA 2008 + RFC 3492 only.
- **IdnaTestV2.txt vectors** — deferred (these test UTS #46 behavior we don't implement yet).
