// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

// Port of the idna 1.1.0 crate's tests/uts46.rs over IdnaTestV2.txt
// (RFC-0057 D5): ToUnicode with STD3 and hyphen checks, ToASCII
// (nontransitional) with STD3, hyphen and DNS-length checks. The crate skips
// the transitional ToASCII columns and ignores X4_2 for ToUnicode; so does
// this port.

import IDNA
import Testing

@Suite("IdnaTestV2 (Unicode 16.0)")
struct IdnaTestV2Tests {
    struct Line {
        let number: Int
        let source: String
        let toUnicode: String
        let toUnicodeStatus: [String]
        let toASCII: String
        let toASCIIStatus: [String]
    }

    static func unescape(_ field: Substring) -> String {
        var out = String.UnicodeScalarView()
        var it = Array(field.unicodeScalars)[...]
        while let c = it.popFirst() {
            guard c == "\\", let kind = it.first else { out.append(c); continue }
            switch kind {
            case "u":
                it.removeFirst()
                let hex = String(String.UnicodeScalarView(it.prefix(4)))
                it.removeFirst(4)
                if let scalar = Unicode.Scalar(UInt32(hex, radix: 16)!) {
                    out.append(scalar)
                } else {
                    // A surrogate: the crate's harness keeps the escape as
                    // text, upper-cased.
                    out.append(contentsOf: "\\u\(hex.uppercased())".unicodeScalars)
                }
            case "\\":
                it.removeFirst()
                out.append("\\")
            default:
                out.append(c)
            }
        }
        return String(out)
    }

    static func status(_ field: Substring) -> [String] {
        let trimmed = field.trimmingSpaces
        guard trimmed.hasPrefix("[") else { return [] }
        return trimmed.dropFirst().dropLast().split(separator: ",").map { String($0.trimmingSpaces) }
    }

    static let lines: [Line] = idnaTestV2Lines.enumerated().map { n, raw in
        let f = raw.split(separator: ";", omittingEmptySubsequences: false).map(\.trimmingSpaces)
        let source = unescape(f[0])
        let toUnicode = f[1].isEmpty ? source : unescape(f[1])
        let toUnicodeStatus = status(f[2])
        let toASCII = f[3].isEmpty ? toUnicode : unescape(f[3])
        let toASCIIStatus = f[4].isEmpty ? toUnicodeStatus : status(f[4])
        return Line(number: n + 1, source: source, toUnicode: toUnicode, toUnicodeStatus: toUnicodeStatus,
                    toASCII: toASCII, toASCIIStatus: toASCIIStatus)
    }

    static let unicodeOptions = IDNA.Options(useSTD3ASCIIRules: true, checkHyphens: true)

    @Test func lineCount() {
        #expect(Self.lines.count == 6389)
    }

    @Test func toUnicode() {
        var failures: [String] = []
        for line in Self.lines {
            let result = Result { () throws(IDNAError) in try IDNA.toUnicode(line.source, options: Self.unicodeOptions) }
            if !line.toUnicodeStatus.isEmpty {
                if line.toUnicodeStatus.contains("X4_2") { continue }
                if case .success(let s) = result {
                    failures.append("line \(line.number): expected \(line.toUnicodeStatus), got \(s.debugDescription) for \(line.source.debugDescription)")
                }
            } else {
                switch result {
                case .success(let s) where s == line.toUnicode: break
                case .success(let s): failures.append("line \(line.number): got \(s.debugDescription), want \(line.toUnicode.debugDescription)")
                case .failure(let e): failures.append("line \(line.number): threw \(e) for \(line.source.debugDescription)")
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.count) failures:\n\(failures.prefix(40).joined(separator: "\n"))")
    }

    @Test func toASCII() {
        var failures: [String] = []
        for line in Self.lines {
            let result = Result { () throws(IDNAError) in try IDNA.toASCII(line.source, options: .strict) }
            if !line.toASCIIStatus.isEmpty {
                if case .success(let s) = result {
                    failures.append("line \(line.number): expected \(line.toASCIIStatus), got \(s.debugDescription) for \(line.source.debugDescription)")
                }
            } else {
                switch result {
                case .success(let s) where s == line.toASCII: break
                case .success(let s): failures.append("line \(line.number): got \(s.debugDescription), want \(line.toASCII.debugDescription)")
                case .failure(let e): failures.append("line \(line.number): threw \(e) for \(line.source.debugDescription)")
                }
            }
        }
        #expect(failures.isEmpty, "\(failures.count) failures:\n\(failures.prefix(40).joined(separator: "\n"))")
    }
}

extension Substring {
    var trimmingSpaces: Substring {
        var s = self
        while s.first == " " { s.removeFirst() }
        while s.last == " " { s.removeLast() }
        return s
    }
}
