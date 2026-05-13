# ``IDNA``

Internationalized Domain Names — UTS #46 + NFC + RFC 3492 Punycode. Sendable, Foundation-free.

## Overview

`IDNA` converts hostnames between Unicode form (`Bücher.Example`) and ACE
Punycode form (`xn--bcher-kva.example`) per [Unicode TR #46](https://www.unicode.org/reports/tr46/).
v0.2 bundles the Unicode 16.0 IdnaMappingTable + NFC normalization tables
internally — callers don't need to pre-normalize.

```swift
import IDNA

try IDNA.toASCII("Bücher.Example")          // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.Example",
                  "xn--bcher-kva.example")  // true
```

UTS #46 options are hardcoded: nontransitional handling (WHATWG default)
and non-strict STD3 ASCII validation. The Bidi rule (RFC 5893) and
ContextJ/O rules (RFC 5892) are deferred to v0.3.

Per [RFC-0020](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0020-phase-15-anchor-swift-idna-uts46.md),
this is Tranche 15A of Phase 15.

## Topics

### Hostname-level

- ``IDNA/toASCII(_:)``
- ``IDNA/toUnicode(_:)``
- ``IDNA/compareEqual(_:_:)``

### Label-level Punycode

- ``IDNA/Punycode``

### Errors

- ``IDNAError``
