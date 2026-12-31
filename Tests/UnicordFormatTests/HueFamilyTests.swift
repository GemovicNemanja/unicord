import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

@Suite struct HueFamilyTests {
  static func spec() throws -> SpecFolder { try SpecFolder.enclosing() }

  // Every name a reader accepts, and the family each reads as.
  @Test func everyNameReadsAsItsFamily() {
    let names: [String: HueFamily] = [
      "sky": .sky, "blue": .blue, "indigo": .indigo, "violet": .violet, "pink": .pink,
      "fuchsia": .fuchsia, "teal": .teal, "cyan": .cyan, "green": .green, "lime": .lime,
      "red": .pink, "orange": .fuchsia, "yellow": .lime, "purple": .violet, "gray": .blue,
    ]
    #expect(names.count == 15)
    for (name, family) in names { #expect(HueFamily.of(name) == family, "\(name)") }
    for word in ["", "slate", "amber", "grey", "Blue", " blue", "blue "] {
      #expect(HueFamily.of(word) == nil, "\(word)")
    }
  }

  // tracker.md's Colours section is the single home: its families, in order, are the enum's cases,
  // and its table, read row by row, is the retired map.
  @Test func helperIsTheColoursTable() throws {
    let page = try Self.spec().text("format/tracker.md")
    let start = try #require(page.range(of: "\n## Colours\n"))
    let rest = page[start.upperBound...]
    let section = rest.range(of: "\n## ").map { rest[..<$0.lowerBound] } ?? rest
    let listed = try #require(section.range(of: "hue families:"))
    let list = section[listed.upperBound...].prefix { $0 != "(" }
    #expect(Self.codes(String(list)) == HueFamily.allCases.map(\.rawValue))
    var table: [String: String] = [:]
    for line in section.split(separator: "\n") where line.hasPrefix("| `") {
      let cells = Self.codes(String(line))
      guard cells.count == 2 else { continue }
      #expect(table[cells[0]] == nil, "\(cells[0]) is listed twice")
      table[cells[0]] = cells[1]
    }
    #expect(table.count == 5)
    #expect(table == HueFamily.retired.mapValues(\.rawValue))
    for (name, family) in table {
      #expect(HueFamily(rawValue: name) == nil, "\(name) is a family")
      #expect(HueFamily.of(name)?.rawValue == family, "\(name)")
    }
  }

  // The schema's `hue` enum names exactly the families, in order, then the retired names.
  @Test func schemaEnumIsEveryNameTheHelperReads() throws {
    let hue = try Self.spec().json("format/tracker.schema.json")["$defs"]?["hue"]?["enum"]
    let names = try #require(hue?.array).compactMap(\.string)
    #expect(Array(names.prefix(10)) == HueFamily.allCases.map(\.rawValue))
    #expect(Set(names.dropFirst(10)) == Set(HueFamily.retired.keys))
    #expect(names.count == 15)
  }

  /// Built-in templates that still write a retired colour name. Each must still write one, so the
  /// list stays exact and shrinks as each template moves to its family.
  static let templatesWritingRetiredNames: Set<String> = [
    "body/period", "body/symptoms", "habits/quit-or-cut-down", "health/exercise",
    "health/medication", "health/mood", "health/sleep", "health/weight",
  ]

  // Every colour a built-in template writes reads as a family, and none but the set-aside
  // templates writes a retired name.
  @Test func builtInTemplatesWriteOnlyFamilies() throws {
    let root = try Self.spec().url.deletingLastPathComponent().appending(path: "templates")
    let manager = FileManager.default
    var colours: [String: [String]] = [:]
    for pack in try manager.contentsOfDirectory(atPath: root.path).sorted() {
      let folder = root.appending(path: pack)
      for file in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? []
      where file.hasSuffix(".md") {
        let bytes = Array(try Data(contentsOf: folder.appending(path: file)))
        let node = try #require(FileReader.read(bytes, file: file).frontmatter, "\(pack)/\(file)")
        colours["\(pack)/\(file.dropLast(3))"] = Self.colours(in: Value(node))
      }
    }
    #expect(colours.count >= 8)
    #expect(colours.values.contains { !$0.isEmpty })
    var writingRetired: Set<String> = []
    for (template, names) in colours {
      for name in names { #expect(HueFamily.of(name) != nil, "\(template): \(name)") }
      if names.contains(where: { HueFamily(rawValue: $0) == nil }) {
        writingRetired.insert(template)
      }
    }
    #expect(Self.templatesWritingRetiredNames.isSubset(of: colours.keys))
    #expect(writingRetired == Self.templatesWritingRetiredNames)
  }

  /// Every colour name a frontmatter writes: each `color` and each value of a `colors` mapping.
  static func colours(in value: Value) -> [String] {
    var found: [String] = []
    for member in value.members ?? [] {
      if member.key == "color", let name = member.value.string { found.append(name) }
      if member.key == "colors" {
        found += (member.value.members ?? []).compactMap { $0.value.string }
      }
      found += colours(in: member.value)
    }
    for item in value.items ?? [] { found += colours(in: item) }
    return found
  }

  /// Every text in backticks, in order.
  static func codes(_ text: String) -> [String] {
    let parts = text.split(separator: "`", omittingEmptySubsequences: false)
    return stride(from: 1, to: parts.count - 1, by: 2).map { String(parts[$0]) }
  }
}
