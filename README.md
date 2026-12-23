# swift-idna

Internationalized Domain Names — UTS #46 + NFC normalization + RFC 3492 Punycode codec. Sendable, Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-idna.git", from: "0.3.0")
```

```swift
.product(name: "IDNA", package: "swift-idna")
```

## Usage

```swift
import IDNA

// Full UTS #46 with validity checks. No caller pre-normalization required.
try IDNA.toASCII("Bücher.Example")          // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.Example",
                  "xn--bcher-kva.example")  // true (catches errors → false)

// Label-level Punycode codec:
try IDNA.Punycode.encodeLabel("bücher")         // "xn--bcher-kva"
try IDNA.Punycode.decodeLabel("xn--bcher-kva")  // "bücher"
```

## Public API

- `IDNA.toASCII(_:options:) throws(IDNAError) -> String`: host name to ACE, per UTS #46 `ToASCII`.
- `IDNA.toUnicode(_:options:) throws(IDNAError) -> String`: host name to Unicode, per UTS #46 `ToUnicode`.
- `IDNA.Options`: `useSTD3ASCIIRules`, `checkHyphens`, `verifyDnsLength`; presets `.lenient` (the default, WHATWG URL) and `.strict` (valid DNS host names).
- `IDNA.compareEqual(_:_:) -> Bool`: non-throwing, case-insensitive equality of the ACE forms.
- `IDNA.Punycode.encode(_:) / decode(_:)`: raw RFC 3492 codec (no prefix), both throwing.
- `IDNA.Punycode.encodeLabel(_:) / decodeLabel(_:)`: label level, with `xn--` prefix handling.
- `IDNAError`: one typed-throws enum.

## Conformance

A port of the `idna` 1.1.0 crate's UTS #46 processing (Unicode 16.0, nontransitional), with the bundled Unicode 16.0 mapping, NFC, bidi class, joining type, mark and virama tables. All 6,389 lines of `IdnaTestV2.txt` pass under the crate's own test configuration (`.strict`). The crate collects every error and marks it with U+FFFD; this package throws the first one.

```swift
try IDNA.toASCII("a_b.example")                     // "a_b.example"
try IDNA.toASCII("a_b.example", options: .strict)   // throws disallowedCharacter("_")
try IDNA.toASCII("a\u{200D}b.example")              // throws invalidJoiner
```

## Dependencies

**None.** No swift-bytes, no Foundation, no swift-crypto. Pure clean-room
RFC 3492 implementation.

## Documentation

Full DocC: <https://bare-swift.github.io/swift-idna/>

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
