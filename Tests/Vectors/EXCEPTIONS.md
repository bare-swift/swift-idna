# Test vector exceptions

Source crate: `idna` 1.1.0 (static.crates.io), `tests/`.

| Crate test file | Status |
|---|---|
| `IdnaTestV2.txt` via `uts46.rs` | Ported (`IdnaTestV2Tests`, `IdnaTestV2Data.swift`). All 6,389 lines pass for `toUnicode` and nontransitional `toASCII`. As in the crate: the transitional `toAsciiT` columns are not run, and `X4_2` is ignored for `toUnicode`. The crate also runs a third pass through its `process` entry point; swift-idna has no such entry point, so that pass is not ported. |
| `punycode_tests.json`, `bad_punycode_tests.json` via `punycode.rs` | Ported (`PunycodeVectorTests`). The crate's `encode_str` appends `-` to all-ASCII input; `IDNA.Punycode.encode` passes ASCII through unchanged, so the encode half of the comparison uses the internal codec, which matches the crate. |
| `unit.rs`, `unitbis.rs` | Ported (`CrateUnitTests`). unitbis.rs passes `AsciiDenyList::URL`, which swift-idna has no option for; none of those inputs hold a URL-denied character, so `.lenient` stands in. unitbis.rs's commented-out `test_examples` is the same as unit.rs's and is ported once. |
| `deprecated.rs` | Not ported: the crate's deprecated `Config` API. |
