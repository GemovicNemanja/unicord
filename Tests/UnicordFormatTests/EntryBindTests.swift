import Foundation
import KeelFixtures
import KeelYAML
import Testing

@testable import UnicordFormat

@Suite struct EntryBindTests {
  /// Codes of `entries.json` that stages other than the entry bind report: the body scan, time
  /// resolution, the id clock, provenance aliases, rules and partitions.
  static let codesOfOtherStages: Set = [
    "clock_future", "entry_id_missing", "src_alias", "rule_refused", "rule_warning",
    "partition_missing", "pending_confirmed_externally", "time_nonexistent", "time_ambiguous",
    "time_invalid",
  ]

  static let manifest = Result { try OrderedManifest("entries") }

  // Every case of entries.json reports exactly its codes of the bind, those of other stages set
  // aside, and refuses exactly when an error is expected.
  @Test(arguments: try manifest.get().manifest.cases)
  func eachEntryCase(_ item: Case) throws {
    let input = try Self.manifest.get().input(item)
    let tracker = try need(input["tracker"], "tracker")
    let text = try need(input["line"]?.string, "line")
    guard let line = try? EntryLine.parse(String(text.dropFirst(2))) else {
      let codes = item.expected?["diagnostics"]?.array?.compactMap { $0["code"]?.string } ?? []
      #expect(codes.contains("time_invalid"), "\(item.name) does not parse")
      return
    }
    let bound = EntryBind.bind(line, tracker: tracker, day: input["date"]?.string ?? "2026-12-15")
    let expected = (item.expected?["diagnostics"]?.array ?? []).compactMap { $0["code"]?.string }
      .filter { !Self.codesOfOtherStages.contains($0) }
    let reported = bound.problems.map(\.code).filter { $0 != "unit_alias" }
    #expect(reported.sorted() == expected.sorted(), "\(item.name): \(bound.problems)")
  }

  static func tracker(_ yaml: String) throws -> Value {
    let reader = YAMLReader(
      profile: OrderedManifest.reader.profile, maxDepth: 64)
    return Value(try reader.read(Array(yaml.utf8)))
  }

  static let volume = try? tracker(
    "{value: {kind: quantity, dimension: volume, unit: mL, min: 0}, fields: {effort: {kind: scale, min: 1, max: 10}, place: {kind: text, max_length: 8}}}"
  )

  func codes(_ text: String, _ tracker: Value? = volume) throws -> [String] {
    let line = try EntryLine.parse(text)
    let bound = EntryBind.bind(try #require(tracker), line: line)
    return bound.problems.filter { $0.severity != .info }.map(\.code)
  }

  @Test func refusesWhatCannotBeCounted() throws {
    #expect(try codes("250 kg") == ["unit_dimension_mismatch"])
    #expect(try codes("1 cup") == ["unit_unknown"])
    #expect(try codes("250ml") == ["value_unit_glued"])
    #expect(try codes("250mL") == ["value_unit_glued"])
    #expect(try codes("-5") == ["value_out_of_range"])
    #expect(try codes("99999999999999999999999") == ["yaml_number_out_of_range"])
    #expect(try codes("250 mL 500 mL") == ["entry_value_unparsed"])
    #expect(try codes("250 #Home") == ["tag_invalid"])
    #expect(try codes("250 effort=11") == ["value_out_of_range"])
    #expect(try codes("250 foo=bar") == ["field_unknown_newer"])
    #expect(try codes("250 efort=3") == ["field_unknown"])
    #expect(try codes("250 place=far-and-away") == ["value_out_of_range"])
    #expect(try codes("1,5") == ["number_locale"])
    #expect(try codes("250 // " + String(repeating: "a", count: 1001)) == ["note_too_long"])
    #expect(try codes(String(repeating: "a", count: 4100)).contains("line_too_long"))
  }

  @Test func readsAndConvertsUnits() throws {
    let tracker = try #require(Self.volume)
    let liters = EntryBind.bind(tracker, line: try EntryLine.parse("0.5 L"))
    #expect(liters.problems.isEmpty)
    #expect(liters.value == BoundValue(number: 0.5, unit: "L", counted: 500))
    #expect(liters.line.text == "0.5 L")
    let lower = EntryBind.bind(tracker, line: try EntryLine.parse("250 ml"))
    #expect(lower.problems.map(\.code) == ["unit_alias"] && !lower.refused)
    #expect(lower.line.text == "250 mL" && lower.value.counted == 250)
    let glued = EntryBind.bind(tracker, line: try EntryLine.parse("250ml"))
    #expect(glued.problems.first?.fix == "250 mL")
    let bare = EntryBind.bind(tracker, line: try EntryLine.parse("250"))
    #expect(bare.value == BoundValue(number: 250, counted: 250))
    let mismatch = EntryBind.bind(tracker, line: try EntryLine.parse("250 kg"))
    #expect(mismatch.problems.first?.fix == "mL")
  }

  @Test func namedQuantitiesTakeTheirUnitQuoted() throws {
    let tracker = try Self.tracker(
      "{fields: {dist: {kind: quantity, dimension: length, unit: km}}}")
    #expect(try codes("dist=10km", tracker) == ["value_unit_glued"])
    #expect(try codes(#"dist="10 km""#, tracker) == [])
    #expect(try codes(#"dist="5000 m""#, tracker) == [])
    #expect(try codes(#"dist="5 kg""#, tracker) == ["unit_dimension_mismatch"])
    #expect(try codes("dist=10", tracker) == [])
  }

  @Test func statusesAndMarks() throws {
    #expect(try codes("done") == [])
    #expect(try codes("done 500 mL") == ["value_conflict"])
    #expect(try codes("complete") == ["day_mark_not_enabled"])
    let marked = try Self.tracker("{day: {completeness: true}}")
    #expect(try codes("complete", marked) == [])
    #expect(try codes("skipped #travel", marked) == [])
    let none = try Self.tracker("{title: x}")
    #expect(try codes("3", none) == ["entry_value_unparsed"])
  }

  @Test func ordersFieldsAsTheCanonicalLine() throws {
    let tracker = try #require(Self.volume)
    let line = try EntryLine.parse("by=agent place=desk 250 effort=3")
    #expect(EntryBind.bind(tracker, line: line).line.text == "250 effort=3 place=desk by=agent")
  }
}

extension EntryBind {
  fileprivate static func bind(_ tracker: Value, line: EntryLine) -> EntryBinding {
    bind(line, tracker: tracker, day: "2026-12-15")
  }
}

@Suite struct TemplateExampleBindTests {
  // Every example line of every built-in tracker template binds to its tracker without an error,
  // with the units of its own registry entries and those of the templates it requires.
  @Test func everyBuiltInExampleBinds() throws {
    let root = try SpecFolder.enclosing().url.deletingLastPathComponent().appending(
      path: "templates")
    let manager = FileManager.default
    var templates: [String: Value] = [:]
    var files = 0
    for pack in try manager.contentsOfDirectory(atPath: root.path).sorted() {
      let folder = root.appending(path: pack)
      for file in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? []
      where file.hasSuffix(".md") && file != "pack.md" {
        files += 1
        let bytes = Array(try Data(contentsOf: folder.appending(path: file)))
        guard let node = FileReader.read(bytes, file: file).frontmatter else { continue }
        templates["\(pack)/\(file.dropLast(3))"] = Value(node)
      }
    }
    // Every template file is read, and the walk finds the whole built-in set.
    #expect(templates.count == files && files >= 8)
    var checked = 0
    var examples = 0
    for (name, template) in templates where template["of"]?.string == "tracker" {
      let tracker = try #require(template["tracker"], "\(name)")
      let required = (template["requires"]?.items ?? []).compactMap { $0.string }.compactMap {
        templates[$0]?["registry"]
      }
      examples += template["examples"]?.items?.count ?? 0
      for example in template["examples"]?.items ?? [] {
        guard let first = example.string?.split(separator: "\n").first, first.hasPrefix("- ")
        else { continue }
        let line = try EntryLine.parse(String(first.dropFirst(2)))
        var units = template["registry"]?["units"]
        for registry in required where units == nil { units = registry["units"] }
        let registry = units.map { _ in template["registry"] ?? required[0] }
        let bound = EntryBind.bind(line, tracker: tracker, registry: registry, day: "2026-12-15")
        let errors = bound.problems.filter { $0.severity == .error }
        #expect(errors.isEmpty, "\(name): \(first): \(errors)")
        checked += 1
      }
    }
    // Every example of every tracker template is bound.
    #expect(checked == examples && checked >= 16)
  }
}
