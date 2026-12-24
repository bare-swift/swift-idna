# ``IDNA``

Internationalized Domain Names — UTS #46 + NFC + RFC 3492 Punycode. Sendable, Foundation-free.

## Overview

`IDNA` converts hostnames between Unicode form (`Bücher.Example`) and ACE
Punycode form (`xn--bcher-kva.example`) per [Unicode TR #46](https://www.unicode.org/reports/tr46/).
It bundles the Unicode 16.0 tables it needs, so callers don't
pre-normalize, and it applies the UTS #46 validity criteria, including the
bidi rule (RFC 5893) and the joiner rules (RFC 5892).

```swift
import IDNA

try IDNA.toASCII("Bücher.Example")          // "xn--bcher-kva.example"
try IDNA.toUnicode("xn--bcher-kva.example") // "bücher.example"
IDNA.compareEqual("Bücher.Example",
                  "xn--bcher-kva.example")  // true
```

Processing is nontransitional. ``IDNA/Options`` turns on the rules that
differ between uses: ``IDNA/Options/lenient`` (the default) matches the
WHATWG URL Standard, and ``IDNA/Options/strict`` asks for valid DNS host
names, as the `idna` crate's `domain_to_ascii_strict` does.

```swift
try IDNA.toASCII("a_b.example")                    // "a_b.example"
try IDNA.toASCII("a_b.example", options: .strict)  // throws
```

The processing is a port of the `idna` 1.1.0 crate
([RFC-0057](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0057-idna-validity.md))
and passes all of `IdnaTestV2.txt` for Unicode 16.0.

## Topics

### Hostname-level

- ``IDNA/toASCII(_:options:)``
- ``IDNA/toUnicode(_:options:)``
- ``IDNA/compareEqual(_:_:)``
- ``IDNA/Options``

### Label-level Punycode

- ``IDNA/Punycode``

### Errors

- ``IDNAError``
