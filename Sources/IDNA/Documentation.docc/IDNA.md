# ``IDNA``

RFC 3492 Punycode codec for Internationalized Domain Names — Sendable, Foundation-free.

## Overview

`IDNA` converts hostnames between Unicode form (`bücher.example`) and ACE
Punycode form (`xn--bcher-kva.example`) per [RFC 3492](https://www.rfc-editor.org/rfc/rfc3492).

```swift
import IDNA

IDNA.toASCII("bücher.example")              // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.example",
                  "xn--bcher-kva.example")  // true
```

**v0.1 ships Punycode only.** UTS #46 mapping (case folding, Disallowed /
Mapped / Deviation classifications) and NFC normalization are deferred
to v0.2. Callers must pre-normalize input before calling ``IDNA/toASCII(_:)``.

Per [RFC-0018](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0018-phase-13-anchor-internationalization.md),
this is Tranche 13B of Phase 13's internationalization wave.

## Topics

### Hostname-level

- ``IDNA/toASCII(_:)``
- ``IDNA/toUnicode(_:)``
- ``IDNA/compareEqual(_:_:)``

### Label-level Punycode

- ``IDNA/Punycode``

### Errors

- ``IDNAError``
