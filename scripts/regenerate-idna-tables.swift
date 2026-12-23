#!/usr/bin/env swift
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.
//
// Regenerates Sources/IDNA/Generated/{IdnaMappingTable+Data,NFC+Data,
// UnicodeProperties+Data}.swift from Unicode 16.0 reference data. Run from
// the swift-idna repo root:
//
//   swift scripts/regenerate-idna-tables.swift
//
// Where unicode.org can't be reached, put the files in one directory and set
// UCD_DIR to it (the same files are in unicode-org/unicodetools on GitHub,
// under unicodetools/data/{idna,ucd}/16.0.0/):
//
//   UCD_DIR=/path/to/files swift scripts/regenerate-idna-tables.swift
//
// Foundation is used here only because this is a host-side build-time tool.
// The bundled Sources/IDNA targets remain Foundation-free.

import Foundation

let unicodeVersion = "16.0.0"
let baseIDNA = "https://www.unicode.org/Public/idna/\(unicodeVersion)/"
let baseUCD  = "https://www.unicode.org/Public/\(unicodeVersion)/ucd/"

let outputDir = "Sources/IDNA/Generated"

// MARK: - Download

func download(_ url: String) -> String {
    if let dir = ProcessInfo.processInfo.environment["UCD_DIR"] {
        let name = url.split(separator: "/").last.map(String.init) ?? url
        guard let s = try? String(contentsOfFile: dir + "/" + name, encoding: .utf8) else {
            fatalError("Failed to read \(name) from \(dir)")
        }
        return s
    }
    guard let u = URL(string: url),
          let data = try? Data(contentsOf: u),
          let s = String(data: data, encoding: .utf8) else {
        fatalError("Failed to download \(url)")
    }
    return s
}

// MARK: - IdnaMappingTable parser

struct IDNARow {
    let start: UInt32
    let end: UInt32
    let status: UInt8
    let mappingOffset: UInt32
    let mappingLength: UInt8
}

func statusCode(_ s: String) -> UInt8 {
    switch s {
    case "valid": return 0
    case "ignored": return 1
    case "mapped": return 2
    case "deviation": return 3
    case "disallowed": return 4
    case "disallowed_STD3_valid": return 5
    case "disallowed_STD3_mapped": return 6
    default: fatalError("Unknown UTS #46 status: \(s)")
    }
}

func parseIDNAMappingTable(_ raw: String) -> (rows: [IDNARow], mappings: [UInt32]) {
    var rows: [IDNARow] = []
    var mappings: [UInt32] = []
    for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
        let trimmed = line.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
        let parts = trimmed.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count < 2 || parts[0].isEmpty { continue }
        let range = parts[0]
        let status = statusCode(parts[1])

        let (start, end): (UInt32, UInt32)
        if range.contains("..") {
            let split = range.components(separatedBy: "..")
            start = UInt32(split[0], radix: 16)!
            end   = UInt32(split[1], radix: 16)!
        } else {
            let v = UInt32(range, radix: 16)!
            start = v
            end = v
        }

        var mappingOffset: UInt32 = .max
        var mappingLength: UInt8 = 0
        if parts.count >= 3 && (status == 2 || status == 3 || status == 6) {
            let mappingPart = parts[2]
            if !mappingPart.isEmpty {
                let scalars = mappingPart.split(separator: " ").compactMap { UInt32($0, radix: 16) }
                if !scalars.isEmpty {
                    mappingOffset = UInt32(mappings.count)
                    mappingLength = UInt8(scalars.count)
                    mappings.append(contentsOf: scalars)
                }
            }
        }
        rows.append(IDNARow(start: start, end: end, status: status,
                            mappingOffset: mappingOffset, mappingLength: mappingLength))
    }
    return (rows, mappings)
}

// MARK: - UnicodeData parser

struct UCDEntry {
    let cp: UInt32
    let ccc: UInt8
    let decomp: [UInt32]?
}

func parseUnicodeData(_ raw: String) -> [UCDEntry] {
    var out: [UCDEntry] = []
    for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
        if line.isEmpty { continue }
        let parts = line.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
        if parts.count < 6 { continue }
        let cp = UInt32(parts[0], radix: 16)!
        let ccc = UInt8(parts[3]) ?? 0
        let decompField = parts[5]
        var decomp: [UInt32]? = nil
        if !decompField.isEmpty && !decompField.hasPrefix("<") {
            decomp = decompField.split(separator: " ").compactMap { UInt32($0, radix: 16) }
        }
        out.append(UCDEntry(cp: cp, ccc: ccc, decomp: decomp))
    }
    return out
}

// MARK: - CompositionExclusions parser

func parseCompositionExclusions(_ raw: String) -> Set<UInt32> {
    var out: Set<UInt32> = []
    for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
        let trimmed = line.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
        let t = trimmed.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { continue }
        if let cp = UInt32(t, radix: 16) {
            out.insert(cp)
        }
    }
    return out
}

// MARK: - DerivedNormalizationProps parser

/// Code points whose NFC_QC is No or Maybe: the ones that rule out the
/// already-NFC fast path.
func parseNFCQuickCheckNotYes(_ raw: String) -> Set<UInt32> {
    var out: Set<UInt32> = []
    for line in raw.split(separator: "\n", omittingEmptySubsequences: false) {
        let trimmed = line.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
        let parts = trimmed.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count < 3 { continue }
        if parts[1] != "NFC_QC" { continue }
        if parts[2] != "N" && parts[2] != "M" { continue }
        let range = parts[0]
        if range.contains("..") {
            let split = range.components(separatedBy: "..")
            let start = UInt32(split[0], radix: 16)!
            let end = UInt32(split[1], radix: 16)!
            for cp in start...end { out.insert(cp) }
        } else if let cp = UInt32(range, radix: 16) {
            out.insert(cp)
        }
    }
    return out
}

// MARK: - Emit

extension Array {
    func chunks(of size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0+size, count)]) }
    }
}

func emitIDNAMappingFile(_ rows: [IDNARow], _ mappings: [UInt32]) -> String {
    var s = """
    // SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
    // Copyright (c) 2026 The bare-swift Project Authors.
    //
    // GENERATED FILE — do not edit by hand. Regenerate via:
    //   swift scripts/regenerate-idna-tables.swift
    // Source: Unicode 16.0 IdnaMappingTable.txt

    extension IdnaMappingTable {
        @usableFromInline
        internal static let rangeStarts: [UInt32] = [\n
    """
    for chunk in rows.chunks(of: 16) {
        s += "        " + chunk.map { String($0.start) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline\n    internal static let rangeEnds: [UInt32] = [\n"
    for chunk in rows.chunks(of: 16) {
        s += "        " + chunk.map { String($0.end) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline\n    internal static let rangeStatus: [UInt8] = [\n"
    for chunk in rows.chunks(of: 32) {
        s += "        " + chunk.map { String($0.status) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline\n    internal static let rangeMappingOffset: [UInt32] = [\n"
    for chunk in rows.chunks(of: 16) {
        s += "        " + chunk.map { $0.mappingOffset == .max ? "UInt32.max" : String($0.mappingOffset) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline\n    internal static let rangeMappingLength: [UInt8] = [\n"
    for chunk in rows.chunks(of: 32) {
        s += "        " + chunk.map { String($0.mappingLength) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline\n    internal static let mappingPayload: [UInt32] = [\n"
    for chunk in mappings.chunks(of: 16) {
        s += "        " + chunk.map { String($0) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "}\n"
    return s
}

func emitNFCFile(_ ucd: [UCDEntry], _ exclusions: Set<UInt32>, _ nfcQCNotYes: Set<UInt32>) -> String {
    let cccEntries = ucd.filter { $0.ccc != 0 }.map { ($0.cp, $0.ccc) }.sorted { $0.0 < $1.0 }
    let decompEntries = ucd.compactMap { e -> (UInt32, [UInt32])? in
        guard let d = e.decomp else { return nil }
        return (e.cp, d)
    }.sorted { $0.0 < $1.0 }
    var compEntries: [(first: UInt32, second: UInt32, result: UInt32)] = []
    for (cp, d) in decompEntries where d.count == 2 && !exclusions.contains(cp) {
        compEntries.append((first: d[0], second: d[1], result: cp))
    }
    compEntries.sort { $0.first == $1.first ? $0.second < $1.second : $0.first < $1.first }

    var s = """
    // SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
    // Copyright (c) 2026 The bare-swift Project Authors.
    //
    // GENERATED FILE — do not edit by hand. Regenerate via:
    //   swift scripts/regenerate-idna-tables.swift
    // Source: Unicode 16.0 UnicodeData.txt + CompositionExclusions.txt +
    //         DerivedNormalizationProps.txt

    extension NFC {
        @usableFromInline internal static let cccCodePoints: [UInt32] = [\n
    """
    for chunk in cccEntries.chunks(of: 16) {
        s += "        " + chunk.map { String($0.0) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let cccValues: [UInt8] = [\n"
    for chunk in cccEntries.chunks(of: 32) {
        s += "        " + chunk.map { String($0.1) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"

    var decompPayload: [UInt32] = []
    var decompOffsets: [UInt32] = []
    var decompLengths: [UInt8] = []
    var decompKeys: [UInt32] = []
    for (cp, d) in decompEntries {
        decompKeys.append(cp)
        decompOffsets.append(UInt32(decompPayload.count))
        decompLengths.append(UInt8(d.count))
        decompPayload.append(contentsOf: d)
    }
    s += "    @usableFromInline internal static let decompKeys: [UInt32] = [\n"
    for chunk in decompKeys.chunks(of: 16) {
        s += "        " + chunk.map(String.init).joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let decompOffsets: [UInt32] = [\n"
    for chunk in decompOffsets.chunks(of: 16) {
        s += "        " + chunk.map(String.init).joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let decompLengths: [UInt8] = [\n"
    for chunk in decompLengths.chunks(of: 32) {
        s += "        " + chunk.map(String.init).joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let decompPayload: [UInt32] = [\n"
    for chunk in decompPayload.chunks(of: 16) {
        s += "        " + chunk.map(String.init).joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"

    s += "    @usableFromInline internal static let compFirst: [UInt32] = [\n"
    for chunk in compEntries.chunks(of: 16) {
        s += "        " + chunk.map { String($0.first) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let compSecond: [UInt32] = [\n"
    for chunk in compEntries.chunks(of: 16) {
        s += "        " + chunk.map { String($0.second) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "    @usableFromInline internal static let compResult: [UInt32] = [\n"
    for chunk in compEntries.chunks(of: 16) {
        s += "        " + chunk.map { String($0.result) }.joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"

    let nfcQCNotYesSorted = Array(nfcQCNotYes).sorted()
    s += "    @usableFromInline internal static let nfcQCNotYes: [UInt32] = [\n"
    for chunk in nfcQCNotYesSorted.chunks(of: 16) {
        s += "        " + chunk.map(String.init).joined(separator: ", ") + ",\n"
    }
    s += "    ]\n"
    s += "}\n"
    return s
}

// MARK: - Property files (extracted/Derived*.txt)

/// Parses a `Derived*.txt` file into one value per code point, applying the
/// `# @missing` defaults first and the data lines over them.
func parseProperty(_ raw: String, initial: String) -> [String] {
    var values = [String](repeating: initial, count: 0x110000)
    func apply(_ field: Substring, _ value: String) {
        let r = field.trimmingCharacters(in: .whitespaces)
        let bounds = r.components(separatedBy: "..").map { Int($0, radix: 16)! }
        for cp in bounds[0]...(bounds.count > 1 ? bounds[1] : bounds[0]) { values[cp] = value }
    }
    let lines = raw.split(separator: "\n", omittingEmptySubsequences: true)
    for line in lines where line.hasPrefix("# @missing:") {
        let parts = line.dropFirst("# @missing:".count).split(separator: ";")
        apply(parts[0], parts[1].trimmingCharacters(in: .whitespaces))
    }
    for line in lines where !line.hasPrefix("#") {
        let body = line.split(separator: "#", maxSplits: 1).first ?? ""
        let parts = body.split(separator: ";")
        if parts.count < 2 { continue }
        apply(parts[0], parts[1].trimmingCharacters(in: .whitespaces))
    }
    return values
}

/// Merges runs of equal codes into ranges, leaving out `skip`.
func ranges(_ codes: [UInt8], skip: UInt8) -> [(UInt32, UInt32, UInt8)] {
    var out: [(UInt32, UInt32, UInt8)] = []
    var cp = 0
    while cp < codes.count {
        let v = codes[cp]
        var end = cp
        while end + 1 < codes.count && codes[end + 1] == v { end += 1 }
        if v != skip { out.append((UInt32(cp), UInt32(end), v)) }
        cp = end + 1
    }
    return out
}

func emitTable(_ name: String, _ rs: [(UInt32, UInt32, UInt8)], values: Bool) -> String {
    var s = ""
    for (suffix, column) in [("Starts", 0), ("Ends", 1)] {
        s += "    static let \(name)\(suffix): [UInt32] = [\n"
        for chunk in rs.chunks(of: 12) {
            s += "        " + chunk.map { String(column == 0 ? $0.0 : $0.1) }.joined(separator: ", ") + ",\n"
        }
        s += "    ]\n"
    }
    if values {
        s += "    static let \(name)Values: [UInt8] = [\n"
        for chunk in rs.chunks(of: 24) {
            s += "        " + chunk.map { String($0.2) }.joined(separator: ", ") + ",\n"
        }
        s += "    ]\n"
    }
    return s
}

/// Bidi classes the RFC 5893 rules tell apart; everything else is `other`.
/// Keep in step with `UnicodeProperties.BidiClass`.
let bidiCodes: [String: UInt8] = [
    "L": 0, "R": 1, "AL": 2, "AN": 3, "EN": 4, "ES": 5, "CS": 6, "ET": 7, "ON": 8, "BN": 9, "NSM": 10,
]
let bidiOther: UInt8 = 11
/// Joining types the ContextJ rule tells apart; everything else is `other`.
/// Keep in step with `UnicodeProperties.JoiningType`.
let joiningCodes: [String: UInt8] = ["U": 0, "D": 1, "L": 2, "R": 3, "T": 4]
let joiningOther: UInt8 = 5

func emitPropertiesFile(bidi: String, joining: String, category: String, ccc: String) -> String {
    let bidiValues = parseProperty(bidi, initial: "L").map { bidiCodes[$0] ?? bidiOther }
    let joiningValues = parseProperty(joining, initial: "U").map { joiningCodes[$0] ?? joiningOther }
    let markValues = parseProperty(category, initial: "Cn").map { ["Mn", "Mc", "Me"].contains($0) ? UInt8(1) : 0 }
    let viramaValues = parseProperty(ccc, initial: "0").map { $0 == "9" ? UInt8(1) : 0 }

    var s = """
    // SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
    // Copyright (c) 2026 The bare-swift Project Authors.
    //
    // GENERATED FILE — do not edit by hand. Regenerate via:
    //   swift scripts/regenerate-idna-tables.swift
    // Source: Unicode 16.0 DerivedBidiClass.txt, DerivedJoiningType.txt,
    // DerivedGeneralCategory.txt, DerivedCombiningClass.txt

    extension UnicodeProperties {

    """
    s += "    // Bidi class ranges; code points in no range are L.\n"
    s += emitTable("bidi", ranges(bidiValues, skip: 0), values: true)
    s += "    // Joining type ranges; code points in no range are U.\n"
    s += emitTable("joining", ranges(joiningValues, skip: 0), values: true)
    s += "    // General_Category=Mark (Mn, Mc, Me) ranges.\n"
    s += emitTable("mark", ranges(markValues, skip: 0), values: false)
    s += "    // Canonical_Combining_Class=9 (Virama) ranges.\n"
    s += emitTable("virama", ranges(viramaValues, skip: 0), values: false)
    s += "}\n"
    return s
}

// MARK: - main

print("Downloading Unicode 16.0 reference data...")
let idnaRaw = download(baseIDNA + "IdnaMappingTable.txt")
let ucdRaw  = download(baseUCD + "UnicodeData.txt")
let excRaw  = download(baseUCD + "CompositionExclusions.txt")
let nfcRaw  = download(baseUCD + "DerivedNormalizationProps.txt")

print("Parsing...")
let (rows, mappings) = parseIDNAMappingTable(idnaRaw)
let ucd = parseUnicodeData(ucdRaw)
let exclusions = parseCompositionExclusions(excRaw)
let nfcQCNotYes = parseNFCQuickCheckNotYes(nfcRaw)

print("Emitting IdnaMappingTable+Data.swift (\(rows.count) ranges, \(mappings.count) mapping scalars)...")
try emitIDNAMappingFile(rows, mappings).write(toFile: "\(outputDir)/IdnaMappingTable+Data.swift", atomically: true, encoding: .utf8)

print("Emitting NFC+Data.swift...")
try emitNFCFile(ucd, exclusions, nfcQCNotYes).write(toFile: "\(outputDir)/NFC+Data.swift", atomically: true, encoding: .utf8)

print("Emitting UnicodeProperties+Data.swift...")
let bidiRaw = download(baseUCD + "extracted/DerivedBidiClass.txt")
let joiningRaw = download(baseUCD + "extracted/DerivedJoiningType.txt")
let categoryRaw = download(baseUCD + "extracted/DerivedGeneralCategory.txt")
let cccRaw = download(baseUCD + "extracted/DerivedCombiningClass.txt")
try emitPropertiesFile(bidi: bidiRaw, joining: joiningRaw, category: categoryRaw, ccc: cccRaw)
    .write(toFile: "\(outputDir)/UnicodeProperties+Data.swift", atomically: true, encoding: .utf8)

print("Done.")
