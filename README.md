# swift-idna

Internationalized Domain Names — UTS #46 + NFC normalization + RFC 3492 Punycode codec. Sendable, Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-idna.git", from: "0.2.0")
```

```swift
.product(name: "IDNA", package: "swift-idna")
```

## Usage

```swift
import IDNA

// v0.2: full UTS #46 + NFC. No caller pre-normalization required.
try IDNA.toASCII("Bücher.Example")          // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.Example",
                  "xn--bcher-kva.example")  // true (catches errors → false)

// Label-level Punycode codec (unchanged from v0.1):
IDNA.Punycode.encodeLabel("bücher")             // "xn--bcher-kva"
try IDNA.Punycode.decodeLabel("xn--bcher-kva")  // "bücher"
```

## Public API

- `IDNA.toASCII(_:) throws(IDNAError) -> String` — Unicode hostname → ACE (UTS #46 + NFC).
- `IDNA.toUnicode(_:) throws(IDNAError) -> String` — ACE hostname → Unicode (UTS #46 + NFC).
- `IDNA.compareEqual(_:_:) -> Bool` — non-throwing case-insensitive equality.
- `IDNA.Punycode.encode(_:) / decode(_:) throws` — raw Punycode codec (no prefix).
- `IDNA.Punycode.encodeLabel(_:) / decodeLabel(_:) throws` — label-level with `xn--` prefix handling.
- `IDNAError` typed-throws enum (6 cases).

## v0.2 scope

v0.2 ships full **UTS #46** ToASCII / ToUnicode pipelines (map + NFC + Punycode) per
Unicode TR #46, bundling the Unicode 16.0 IdnaMappingTable + NFC tables (~120 KiB).

**Hardcoded options:** nontransitional handling (WHATWG default), non-strict STD3
ASCII validation.

**Deferred to v0.3:** Bidi rule (RFC 5893), ContextJ/O rules (RFC 5892), STD3-strict
toggle, transitional-toggle, custom mapping tables.

## Dependencies

**None.** No swift-bytes, no Foundation, no swift-crypto. Pure clean-room
RFC 3492 implementation.

## Documentation

Full DocC: <https://bare-swift.github.io/swift-idna/>

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
