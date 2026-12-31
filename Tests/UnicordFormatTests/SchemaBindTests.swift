import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

// What the fixtures leave unstated about the schema bind: whole files loaded through stage 4, the
// units each problem leaves out, and the tables of the rules the schemas cannot state, read back
// from the pages that state them.
@Suite struct SchemaBindTests {
  static let id = "id: \"4d069fe5-ce08-4c12-81d7-57842d202439\""

  static func load(_ text: String, file: String = "trackers/alpha.md") -> LoadedFile {
    FileLoader.load(Array(text.utf8), file: file)
  }

  static func tracker(_ keys: String) -> String {
    "---\nunicord: 1\ntype: tracker\n\(id)\nname: alpha\n\(keys)---\nBody.\n"
  }

  // MARK: Whole files

  @Test func validTrackerIsKeptWithNothingReported() throws {
    let loaded = Self.load(
      Self.tracker(
        "value:\n  kind: count\ngoals:\n  daily:\n    - from: 2026-01-01\n      at_least: 3\n"))
    #expect(loaded.diagnostics.isEmpty)
    #expect(loaded.status == .kept && loaded.type == "tracker")
    #expect(loaded.frontmatter?["goals"]?["daily"]?.items?.count == 1)
  }

  // A retired colour name reads with nothing reported and is kept as written, never rewritten to
  // its family (tracker.md, Colours).
  @Test func retiredColoursAreKeptAsWritten() throws {
    let loaded = Self.load(
      Self.tracker(
        """
        color: purple
        fields:
          x:
            kind: choice
            options: [a, b]
            colors: {a: red, b: gray}

        """))
    #expect(loaded.diagnostics.isEmpty)
    #expect(loaded.status == .kept)
    let kept = try #require(loaded.frontmatter)
    #expect(kept["color"]?.string == "purple")
    #expect(kept["fields"]?["x"]?["colors"]?["a"]?.string == "red")
    #expect(kept["fields"]?["x"]?["colors"]?["b"]?.string == "gray")
  }

  @Test func eachProblemLeavesOutItsSmallestUnit() throws {
    let text = Self.tracker(
      """
      fields:
        x:
          kind: count
          options: [a]
        z:
          kind: count
          requird: true
      children:
        a:
          max_rows: 1001
        b:
          label: Kept
      actions:
        - id: one
          start: true
        - id: two
      polarity: sideways
      color: teal

      """)
    let loaded = Self.load(text)
    let codes = loaded.diagnostics.map { "\($0.code.rawValue) \($0.pointer ?? "-")" }
    #expect(
      Set(codes) == [
        "field_type /fields/x/options", "field_unknown /fields/z/requird",
        "field_type /children/a/max_rows", "field_type /actions/0/start", "field_type /polarity",
      ])
    let kept = try #require(loaded.frontmatter)
    #expect(kept["fields"]?["x"] == nil)
    #expect(kept["fields"]?["z"]?["kind"]?.string == "count")
    #expect(kept["fields"]?["z"]?["requird"] == nil)
    #expect(kept["children"]?["a"] == nil && kept["children"]?["b"] != nil)
    #expect(kept["actions"]?.items?.map { $0["id"]?.string } == ["two"])
    #expect(kept["polarity"] == nil && kept["color"]?.string == "teal")
    #expect(loaded.status == .kept)
  }

  @Test func typoOffersTheRenameAndIsLocated() throws {
    let text = Self.tracker("titel: Alpha\n")
    let loaded = Self.load(text)
    let typo = try #require(loaded.diagnostics.first)
    #expect(typo.code == .fieldUnknown && typo.pointer == "/titel")
    #expect(typo.line == 6 && typo.column == 1)
    #expect(typo.fix?.safety == .offered)
    #expect(typo.fix?.edits.map(\.text) == ["title"])
    let span = try #require(typo.fix?.edits.first?.span)
    #expect(String(decoding: Array(text.utf8)[span], as: UTF8.self) == "titel")
  }

  @Test func newerVersionIsReadOnlyAndNothingElseIsChecked() {
    let loaded = Self.load("---\nunicord: 2\ntype: tracker\nwhatever: [1]\n---\n")
    #expect(loaded.status == .readOnly)
    #expect(loaded.diagnostics.map(\.code) == [.versionUnsupported])
    #expect(loaded.frontmatter == nil)
  }

  @Test func refusedPathSpansTheFirstLine() {
    let loaded = Self.load(Self.tracker(""), file: "trackers/alpha/notes.md")
    #expect(loaded.status == .leftOut)
    let refused = loaded.diagnostics.last
    #expect(refused?.code == .logPathInvalid && refused?.span == 0..<3 && refused?.line == 1)
  }

  @Test func readProblemStopsBeforeTheSchemaBind() {
    let loaded = Self.load("---\nunicord: 1\na: yes\n---\n")
    #expect(loaded.diagnostics.map(\.code) == [.yamlAmbiguousScalar])
    #expect(loaded.status == .leftOut)
  }

  @Test func frontmatterThatIsNoMappingSpansTheFrontmatter() {
    let list = Self.load("---\n- a\n---\n")
    #expect(list.diagnostics.map(\.code) == [.frontmatterNotMapping])
    #expect(list.diagnostics.first?.span == 4..<8 && list.diagnostics.first?.pointer == "")
    let empty = Self.load("---\n---\n")
    #expect(empty.diagnostics.map(\.code) == [.frontmatterNotMapping])
    #expect(empty.diagnostics.first?.span == 4..<4)
  }

  @Test func identityProblemLeavesOutTheFile() {
    let loaded = Self.load("---\nunicord: 1\ntype: tracker\nid: x\nname: Alpha\n---\n")
    #expect(loaded.diagnostics.map(\.code) == [.idInvalid, .nameInvalid])
    #expect(loaded.status == .leftOut && loaded.frontmatter == nil)
  }

  @Test func sharedKeyOfTheWrongShapeIsLeftOutAndTheFileKept() {
    let loaded = Self.load(Self.tracker("tags: one\nformer_names: [old, Old]\n"))
    #expect(Set(loaded.diagnostics.map(\.code)) == [.fieldType, .nameInvalid])
    #expect(loaded.status == .kept)
    #expect(loaded.frontmatter?["tags"] == nil)
    #expect(loaded.frontmatter?["former_names"]?.items?.map(\.string) == ["old"])
  }

  @Test func registryHoldsNoIdentity() {
    let loaded = Self.load(
      "---\nunicord: 1\ntype: registry\nname: shared\n---\n", file: "registry.md")
    #expect(loaded.diagnostics.map(\.code) == [.fieldUnknownNewer])
    #expect(loaded.diagnostics.first?.pointer == "/name")
  }

  @Test func collectionFieldMayNotTakeAnItemKey() {
    let text =
      "---\nunicord: 1\ntype: collection\n\(Self.id)\nname: things\nfields:\n  parent:\n    kind: text\n  maker:\n    kind: text\n---\n"
    let loaded = Self.load(text, file: "library/things.md")
    #expect(loaded.diagnostics.map { $0.pointer } == ["/fields/parent"])
    #expect(loaded.diagnostics.first?.code == .fieldReserved)
    #expect(loaded.frontmatter?["fields"]?["maker"] != nil)
  }

  @Test func dashboardPanelIsItsOwnUnit() {
    let text =
      "---\nunicord: 1\ntype: dashboard\n\(Self.id)\nname: today\npanels:\n  - tracker: alpha\n    window: 0\n  - tracker: beta\n---\n"
    let loaded = Self.load(text, file: "dashboards/today.md")
    #expect(loaded.diagnostics.map { $0.pointer } == ["/panels/0/window"])
    #expect(loaded.frontmatter?["panels"]?.items?.map { $0["tracker"]?.string } == ["beta"])
  }

  // A value a newer version reserved is set aside where no enum lists the values, as on a panel's
  // chart, whose schema is a pattern; the panel is read without it.
  @Test func reservedValueIsSetAsideWithoutAnEnum() throws {
    let text =
      "---\nunicord: 1\ntype: dashboard\n\(Self.id)\nname: today\npanels:\n  - tracker: alpha\n    chart: timeline\n---\n"
    let loaded = Self.load(text, file: "dashboards/today.md")
    #expect(loaded.diagnostics.map(\.code) == [.fieldReservedNewer])
    #expect(loaded.diagnostics.first?.pointer == "/panels/0/chart")
    let panel = try #require(loaded.frontmatter?["panels"]?.items?.first)
    #expect(panel["chart"] == nil && panel["tracker"]?.string == "alpha")
  }

  // MARK: Every pass reads the file as written

  static func actions(_ items: [String]) -> String {
    "actions:\n" + items.map { "  - \($0)\n" }.joined()
  }

  // An item another problem leaves out still counts toward its limit, in written order.
  @Test func limitsCountWhatAnotherProblemLeavesOut() throws {
    let items = ["5"] + (2...17).map { "id: a\($0)" }
    let loaded = Self.load(Self.tracker(Self.actions(items)))
    let found = loaded.diagnostics.map { "\($0.code.rawValue) \($0.pointer ?? "-")" }
    #expect(found == ["field_type /actions/0", "schema_too_large /actions/16"])
    let read = try #require(loaded.frontmatter?["actions"]?.items)
    #expect(read.map { $0["id"]?.string } == (2...16).map { "a\($0)" })
  }

  @Test func fieldsCountWhatAnotherProblemLeavesOut() {
    let fields = (1...65).map { index in
      let name = "f" + String(repeating: "0", count: 3 - String(index).count) + String(index)
      return index == 1 ? "  \(name): 5\n" : "  \(name):\n    kind: count\n"
    }
    let loaded = Self.load(Self.tracker("fields:\n" + fields.joined()))
    let found = loaded.diagnostics.map { "\($0.code.rawValue) \($0.pointer ?? "-")" }
    #expect(found == ["field_type /fields/f001", "schema_too_large /fields/f065"])
    #expect(loaded.frontmatter?["fields"]?.members?.count == 63)
  }

  // A pointer is the path in the file, never an index into what is left after another problem.
  @Test func pointersArePathsInTheFile() throws {
    let text = Self.tracker(Self.actions(["5", "id: two", "{id: three, start: true}"]))
    let loaded = Self.load(text)
    #expect(loaded.diagnostics.map(\.pointer) == ["/actions/0", "/actions/2/start"])
    let start = try #require(loaded.diagnostics.last)
    #expect(start.code == .fieldType)
    #expect(String(decoding: Array(text.utf8)[start.span], as: UTF8.self) == "start: true")
    #expect(loaded.frontmatter?["actions"]?.items?.map { $0["id"]?.string } == ["two"])
  }

  // MARK: The registry

  // The unit a registry problem leaves out is the one set or define, and its limits are a
  // tracker's.
  @Test func registryLeavesOutTheOneSet() {
    let text = "---\nunicord: 1\ntype: registry\noption_sets:\n  good: [ax, bx]\n  bad: 5\n---\n"
    let loaded = Self.load(text, file: "registry.md")
    #expect(
      loaded.diagnostics.map { "\($0.code.rawValue) \($0.pointer ?? "-")" } == [
        "field_type /option_sets/bad"
      ])
    #expect(loaded.frontmatter?["option_sets"]?["good"]?.items?.count == 2)
    #expect(loaded.frontmatter?["option_sets"]?["bad"] == nil)
  }

  @Test func registryDefinesAreBounded() {
    let defines = (1...33).map { "  d\($0)(): \"1\"\n" }.joined()
    let loaded = Self.load(
      "---\nunicord: 1\ntype: registry\ndefine:\n\(defines)---\n", file: "registry.md")
    #expect(
      loaded.diagnostics.map { "\($0.code.rawValue) \($0.pointer ?? "-")" } == [
        "schema_too_large /define/d33()"
      ])
    #expect(loaded.frontmatter?["define"]?.members?.count == 32)
  }

  @Test(
    arguments: [
      ("/units/km2/label", "/units/km2"), ("/option_sets/a/0", "/option_sets/a"),
      ("/define/f()", "/define/f()"), ("/convert/1 a", "/convert"), ("/tags/0", "/tags"),
    ])
  func registryUnits(_ pointer: String, _ unit: String) {
    let tokens = pointer.split(separator: "/").map(String.init)
    #expect(pointerText(SchemaBind.smallestUnit(tokens, type: "registry")) == unit)
  }

  // MARK: Units and pointers

  @Test(
    arguments: [
      ("tracker", "/fields/x/options/0", "/fields/x"),
      ("tracker", "/children/a/children/b/fields/c/of/kind", "/children/a/children/b/fields/c"),
      ("tracker", "/children/a/rules/0/then", "/children/a/rules/0"),
      ("tracker", "/children/a/max_rows", "/children/a"),
      ("tracker", "/goals/daily/3/at_least", "/goals/daily/3"),
      ("tracker", "/goals/daily", "/goals/daily"),
      ("tracker", "/goals", "/goals"),
      ("tracker", "/schedule/0", "/schedule/0"),
      ("tracker", "/view/chart", "/view"),
      ("tracker", "", ""),
      ("dashboard", "/panels/2/period/from", "/panels/2"),
      ("device", "/created", "/created"),
    ])
  func smallestUnit(_ type: String, _ pointer: String, _ unit: String) {
    let tokens = pointer.split(separator: "/").map(String.init)
    #expect(pointerText(SchemaBind.smallestUnit(tokens, type: type)) == unit)
  }

  @Test func pointerTokensAreEscaped() {
    #expect(pointerText(["a/b", "c~d", ""]) == "/a~1b/c~0d/")
    #expect(pointerText([]) == "")
  }

  // MARK: Samples through the rules

  // A valid sample of a definition's schema passes the rules the schema cannot state as well.
  @Test(arguments: ["tracker", "collection"])
  func validSamplesPassTheDefinitionRules(_ type: String) throws {
    let manifest = try OrderedManifest("\(type)-samples")
    for item in manifest.manifest.cases where item.expected?["valid"]?.bool == true {
      let findings = SchemaBind.ownKeys(try manifest.input(item), type: type).findings
      #expect(findings.isEmpty, "\(item.name): \(findings.map { pointerText($0.pointer) })")
    }
  }

  // MARK: Tables read back from the pages that state them

  // The parameters of each kind and the field spec's own keys are fields.md's tables.
  @Test func kindParametersAreTheKindsTableOfFieldsPage() throws {
    let page = try SpecFolder.enclosing().text("format/fields.md")
    let kinds = Self.section(page, "## Kinds")
    var table: [String: Set<String>] = [:]
    for row in Self.rows(kinds) where row.count >= 2 {
      guard let kind = Self.backticked(row[0]).first else { continue }
      table[kind] = Set(Self.backticked(row[1]).compactMap(Self.key))
    }
    #expect(table == Definition.kindParameters)
    let spec = Self.section(page, "## The field spec")
    let keys = Self.rows(spec).flatMap { Self.backticked($0[0]) }
    #expect(Set(keys) == Definition.specKeys)
    let field = try need(
      SpecDocuments.schema(
        at: SchemaPlace(
          document: "tracker.schema.json", tokens: ["$defs", "field", "properties"]))?.object)
    let parameters = Definition.kindParameters.values.reduce(Set<String>()) { $0.union($1) }
    // `writes` belongs to a template's choice param alone, which the field schema also describes;
    // a definition's field that holds it is `field_type`, as fields.md's choice section says.
    let paramOnly: Set = ["writes"]
    #expect(Self.section(page, "### choice").contains("`writes`"))
    #expect(Set(field.keys) == Definition.specKeys.union(parameters).union(paramOnly))
  }

  // The reserved field names are fields.md's, word for word.
  @Test func reservedNamesAreTheFieldNamesOfFieldsPage() throws {
    let page = try SpecFolder.enclosing().text("format/fields.md")
    let names = Self.section(page, "## Field names")
    func words(after marker: String, until end: String) -> Set<String> {
      guard let start = names.range(of: marker),
        let stop = names[start.upperBound...].range(of: end)
      else { return [] }
      return Set(Self.backticked(String(names[start.upperBound..<stop.lowerBound])))
    }
    let atEveryLevel = words(after: "**At every level:**", until: ".")
    #expect(atEveryLevel == ["it"])
    let entry = words(after: "**Reserved at the entry level:**", until: "**In a row:**")
    #expect(entry.union(atEveryLevel) == Definition.entryReserved)
    let row = words(after: "**In a row:**", until: "**At every level:**")
    #expect(row.union(atEveryLevel) == Definition.rowReserved)
    let child = words(after: "**As a child's name:**", until: "**In a collection:**")
    #expect(child == Definition.childReserved)
  }

  /// A section of a page, from its heading to the next heading of its level or higher.
  static func section(_ page: String, _ heading: String) -> String {
    guard let start = page.range(of: "\n" + heading + "\n") else { return "" }
    let rest = page[start.upperBound...]
    let end = rest.range(of: "\n## ")?.lowerBound ?? rest.endIndex
    return String(rest[..<end])
  }

  /// The cells of each row of a text's first table, its header and rule left out.
  static func rows(_ text: String) -> [[String]] {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let table = lines.drop { !$0.hasPrefix("|") }.prefix { $0.hasPrefix("|") }
    return table.filter { $0.hasPrefix("| `") }.map { line in
      line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }
  }

  /// The key a backticked parameter names, as in `approx: allowed`; nil for a value such as
  /// `{low, high}`.
  static func key(_ text: String) -> String? {
    let key = String(text.prefix { $0 != ":" })
    return key.allSatisfy({ $0.isLowercase || $0 == "_" }) && !key.isEmpty ? key : nil
  }

  /// Every text in backticks.
  static func backticked(_ text: String) -> [String] {
    let parts = text.split(separator: "`", omittingEmptySubsequences: false)
    return stride(from: 1, to: parts.count, by: 2).map { String(parts[$0]) }
  }
}
