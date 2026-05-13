# swift-idna

RFC 3492 Punycode codec for Internationalized Domain Names — Sendable, Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-idna.git", from: "0.1.0")
```

```swift
.product(name: "IDNA", package: "swift-idna")
```

## Usage

```swift
import IDNA

IDNA.toASCII("bücher.example")              // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.example",
                  "xn--bcher-kva.example")  // true (ACE-form case-fold)

// Label-level codec (for fine-grained use, e.g. swift-uri's hostname normalizer):
IDNA.Punycode.encodeLabel("bücher")         // "xn--bcher-kva"
try IDNA.Punycode.decodeLabel("xn--bcher-kva")  // "bücher"
```

## Public API

- `IDNA.toASCII(_:) -> String` — Unicode hostname → ACE.
- `IDNA.toUnicode(_:) throws -> String` — ACE hostname → Unicode.
- `IDNA.compareEqual(_:_:) -> Bool` — non-throwing case-insensitive equality.
- `IDNA.Punycode.encode(_:) / decode(_:) throws` — raw Punycode codec (no prefix).
- `IDNA.Punycode.encodeLabel(_:) / decodeLabel(_:) throws` — label-level with `xn--` prefix handling.
- `IDNAError` typed-throws enum (4 cases).

## v0.1 scope (Punycode-only)

v0.1 ships **RFC 3492 Punycode** plus the spec-driven validity checks from
RFC 5891 § 4.2 (label length ≤ 63, hyphen position rules). It does NOT
implement UTS #46 mapping (case folding, Disallowed/Mapped/Deviation
classification) or NFC normalization.

**Caller responsibility in v0.1:** pre-normalize input before calling
`toASCII` — lowercase ASCII, NFC-normalize Unicode. Mismatched case or
NFC-different forms will produce different ACE output that won't round-
trip with a UTS #46-correct decoder.

**v0.2 will add** UTS #46 mapping + NFC normalization + Bidi rule +
ContextJ/O rules.

## Dependencies

**None.** No swift-bytes, no Foundation, no swift-crypto. Pure clean-room
RFC 3492 implementation.

## Documentation

Full DocC: <https://bare-swift.github.io/swift-idna/>

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
