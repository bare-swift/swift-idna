# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.3.0] - 2026-12-24

UTS #46 validity, ported from the `idna` 1.1.0 crate ([RFC-0057](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0057-idna-validity.md)). All 6,389 lines of `IdnaTestV2.txt` (Unicode 16.0) now pass, up from 2,717.

### Added
- The UTS #46 validity criteria: Punycode label validity (V1, V4, V6), leading combining marks (V5), ContextJ for U+200C and U+200D (V7, RFC 5892) and the bidi rule (V8, RFC 5893). Bidi and joiner checks are always on.
- `IDNA.Options` with `useSTD3ASCIIRules`, `checkHyphens` and `verifyDnsLength`, and the presets `.lenient` (the crate's `domain_to_ascii`, WHATWG URL) and `.strict` (the crate's `domain_to_ascii_strict`).
- `toASCII(_:options:)` and `toUnicode(_:options:)`.
- `IDNAError` cases `invalidACELabel`, `leadingCombiningMark`, `invalidJoiner`, `bidiRule`, `emptyLabel` and `domainTooLong`.
- Bundled Unicode 16.0 bidi class, joining type, `General_Category=Mark` and virama tables (`Generated/UnicodeProperties+Data.swift`), from the same script, which can now read the files from a local directory (`UCD_DIR`).
- Tests: the crate's `uts46.rs` harness over `IdnaTestV2.txt`, its Punycode vectors (`punycode_tests.json`, `bad_punycode_tests.json`), and hand-written cases for each rule.

### Changed
- **BREAKING: the default is now `.lenient`**, as in the crate: hyphens are no longer checked unless asked for (`IDNA.Options(checkHyphens: true)`).
- **BREAKING: `IDNA.Punycode.encode(_:)` and `encodeLabel(_:)` now throw** `invalidPunycode("overflow")` instead of wrapping silently when a delta overflows 32 bits (RFC 3492 § 6.4).
- `toUnicode` no longer throws `labelTooLong` for labels over 63 scalars; UTS #46 has no length limit there. Labels are split after mapping, so ideographic full stops (U+3002 and others) separate labels in `toUnicode` too.
- A non-ASCII label of over 1,000 scalars, or an `xn--` label of over 2,000 bytes, is an error, as in the crate (quadratic-time guard).

### Fixed
- NFC: Hangul syllables now decompose and compose, starter + starter pairs compose, and the already-NFC fast path is skipped for `NFC_QC=Maybe` code points. Conjoining jamo and some Indic vowel sequences were left decomposed before.

### Changed (toolchain)
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

## [0.2.0] - 2026-05-13

### Added
- **UTS #46 ToASCII / ToUnicode** pipelines per Unicode TR #46 § 4.
- **NFC normalization** (Unicode TR #15) bundled — no caller pre-normalization required.
- **Embedded Unicode 16.0 tables**: 9185 IdnaMappingTable ranges + Canonical Combining Class + Canonical Decomposition + Composition + NFC_Quick_Check_No. ~410 KiB Swift source; compiles to ~120 KiB at runtime.
- `IDNAError.disallowedCharacter(Unicode.Scalar)` — UTS #46 status = disallowed; associated scalar identifies the offender.
- `IDNAError.mappingNotFound(Unicode.Scalar)` — defensive case (should not occur with bundled data).
- `scripts/regenerate-idna-tables.swift` — host-side script to regenerate the tables from Unicode reference data. Manual cadence (Unicode releases yearly).
- 81 new tests across 6 suites (8 mapping + 15 NFC + 25 ToASCII + 25 ToUnicode + 20 round-trip + 6 error). 119 total tests; all green.

### Changed
- **BREAKING: `IDNA.toASCII(_:)` is now `throws(IDNAError)`.** Callers must add `try`.
- `IDNA.toUnicode(_:)` signature unchanged; internal pipeline is now UTS #46-conformant.
- Behavior change: callers no longer pre-normalize. v0.2 maps + NFC-normalizes internally.
- The `xn--` ACE prefix is now matched case-insensitively in ToUnicode (per RFC 5891).

### Hardcoded UTS #46 options
- Nontransitional handling (WHATWG / current default).
- Non-strict STD3 ASCII validation.
- Unicode 16.0 (bundled).

### Out of scope for v0.2 (deferred to v0.3)
- Bidi rule (RFC 5893)
- ContextJ / ContextO rules (RFC 5892)
- STD3 ASCII strict toggle
- Transitional handling toggle
- Custom mapping tables

### Migration (v0.1 → v0.2)
- Add `try` to every `IDNA.toASCII(...)` call. Old: `IDNA.toASCII(x)`. New: `try IDNA.toASCII(x)`.
- Remove caller-side pre-normalization. v0.2 handles UTS #46 mapping + NFC internally.
- `IDNA.toUnicode(_:)` and `IDNA.compareEqual(_:_:)` signatures unchanged.

### Dependencies
- No new dependencies.

### Phase 15
- Tranche 15A of [RFC-0020](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0020-phase-15-anchor-swift-idna-uts46.md). Closes Phase 13's documented UTS #46 deferral.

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
