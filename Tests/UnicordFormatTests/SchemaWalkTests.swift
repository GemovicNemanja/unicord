import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

// The schema walk reads the compiled-in schemas as JSON Schema does: every sample of every schema a
// data file is bound to is valid exactly when the walk finds nothing, and an invalid one is found
// where its manifest says (spec/format/README.md, the schema-sample manifests).
@Suite struct SchemaWalkTests {
  /// The sample manifests of the schemas the module compiles in, by group.
  static let groups = [
    "header-samples", "identity-samples", "tracker-samples", "log-samples", "collection-samples",
    "item-samples", "registry-samples", "pack-define-samples", "template-samples", "pack-samples",
    "dashboard-samples", "device-samples",
  ]

  static let manifests: [String: OrderedManifest] = {
    var manifests: [String: OrderedManifest] = [:]
    for group in groups { manifests[group] = try? OrderedManifest(group) }
    return manifests
  }()

  static var samples: [(String, Case)] {
    groups.flatMap { group in (manifests[group]?.manifest.cases ?? []).map { (group, $0) } }
  }

  @Test func everySampleManifestIsRead() {
    #expect(Set(Self.manifests.keys) == Set(Self.groups))
  }

  @Test(arguments: samples)
  func eachSample(_ group: String, _ item: Case) throws {
    let manifest = try need(Self.manifests[group], group)
    let schema = try need(manifest.manifest.document["schema"]?.string, "schema")
    let parts = schema.dropFirst("../".count).split(
      separator: "#", omittingEmptySubsequences: false)
    let place = SpecDocuments.resolve(
      "#" + (parts.count > 1 ? String(parts[1]) : ""),
      from: SchemaPlace(document: String(parts[0]), tokens: []))
    let findings = SchemaWalk().check(try manifest.input(item), place)
    let pointers = findings.map { pointerText($0.pointer) }
    if item.expected?["valid"]?.bool == true {
      #expect(findings.isEmpty, "\(group)/\(item.name): \(pointers)")
    } else {
      let pointer = try need(item.expected?["pointer"]?.string, "pointer")
      // Found at its pointer, or inside it, and nowhere else.
      let inside = { (found: String) in found == pointer || found.hasPrefix(pointer + "/") }
      #expect(
        !pointers.isEmpty && pointers.allSatisfy(inside),
        "\(group)/\(item.name): expected at \(pointer), found \(pointers)")
    }
  }

  // Every compiled-in file decodes and every pattern compiles, so none is read as empty or as
  // matching nothing.
  @Test func everyCompiledFileDecodesAndEveryPatternCompiles() throws {
    let spec = try SpecFolder.enclosing()
    #expect(SpecDocuments.documents.count == 12)
    for (name, document) in SpecDocuments.documents {
      let bytes = try spec.bytes("format/\(name)")
      let decoded = try JSONDecoder().decode(SpecJSON.self, from: Data(bytes))
      #expect(document == decoded, "\(name)")
    }
    var texts: Set<String> = []
    func collect(_ value: SpecJSON) {
      if let text = value["pattern"]?.string { texts.insert(text) }
      value.object?.values.forEach(collect)
      value.array?.forEach(collect)
    }
    SpecDocuments.documents.filter { $0.key.hasSuffix(".schema.json") }.values.forEach(collect)
    #expect(texts.count > 30)
    #expect(Set(SpecDocuments.patterns.keys) == texts)
  }

  // A pattern's `$` is the end of the text, as ECMA-262's is, never before a final line feed.
  @Test func patternEndIsTheEndOfTheText() {
    #expect(SpecDocuments.matches("alpha", pattern: "^[a-z]+$"))
    #expect(!SpecDocuments.matches("alpha\n", pattern: "^[a-z]+$"))
    #expect(SpecDocuments.matches("a$b", pattern: "^a\\$b$"))
    #expect(SpecDocuments.matches("$", pattern: "^[$]$"))
  }

  // A pattern's `.` and `\s` are ECMA-262's: a dot matches all but the four line terminators, and
  // white space is ECMA-262's set, inside a class too.
  @Test func dotAndSpaceAreECMAs() {
    for character in ["\u{0B}", "\u{0C}", "\u{85}", "a"] {
      #expect(
        SpecDocuments.matches("a\(character)b", pattern: "^a.b$"), "\(character.unicodeScalars)")
    }
    for character in ["\n", "\r", "\u{2028}", "\u{2029}"] {
      #expect(!SpecDocuments.matches("a\(character)b", pattern: "^a.b$"))
    }
    #expect(SpecDocuments.matches("a.b", pattern: "^a\\.b$"))
    #expect(!SpecDocuments.matches("axb", pattern: "^a\\.b$"))
    #expect(
      SpecDocuments.matches("a.", pattern: "^a[.]$")
        && !SpecDocuments.matches("ax", pattern: "^a[.]$"))
    #expect(SpecDocuments.matches("a\u{FEFF}b", pattern: "^a\\sb$"))
    #expect(!SpecDocuments.matches("a\u{85}b", pattern: "^a\\sb$"))
    #expect(SpecDocuments.matches("a\u{FEFF}b", pattern: "^a[\\sx]b$"))
    #expect(!SpecDocuments.matches("a\u{85}b", pattern: "^a[\\s]b$"))
  }

  // Items are compared as JSON Schema compares them: a whole number however it is written, and a
  // mapping whatever its order.
  @Test func itemsCompareAsJSON() {
    func value(_ kind: Value.Kind) -> Value { Value(kind, span: 0..<0) }
    #expect(SchemaWalk.plain(value(.integer(1))) == SchemaWalk.plain(value(.number(1.0))))
    #expect(SchemaWalk.plain(value(.integer(1))) != SchemaWalk.plain(value(.number(1.5))))
    let one = Value.Member(key: "a", keySpan: 0..<0, value: value(.integer(1)))
    let two = Value.Member(key: "b", keySpan: 0..<0, value: value(.integer(2)))
    #expect(
      SchemaWalk.plain(value(.mapping([one, two])))
        == SchemaWalk.plain(value(.mapping([two, one]))))
  }

  // Every place reserved.json names for a key or a value is one the walk knows, so no reserved
  // name is read as unknown.
  @Test func everyReservedPlaceIsKnown() {
    for entry in ReservedNames.entries where entry.kind == "key" || entry.kind == "value" {
      #expect(ReservedNames.places[entry.place] != nil, "\(entry.name) in \(entry.place)")
    }
    for places in ReservedNames.places.values {
      for place in places { #expect(SpecDocuments.schema(at: place) != nil, "\(place)") }
    }
    #expect(ReservedNames.neverSlugs.contains("none"))
  }
}
