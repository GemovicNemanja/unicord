import KeelFixtures
import Testing

@testable import UnicordFormat

// The cases of the schema bind, stage 4 (spec/format/README.md, Fixtures): paths classified by the
// layout, keys classified in two tiers, the header checks, and tracker definitions bound to their
// schema and the rules of fields.md, rows.md, tracker.md and actions.md.
@Suite struct SchemaCaseTests {
  static let definitions = Result { try OrderedManifest("definitions") }
  static let header = Result { try OrderedManifest("header") }

  /// Codes `definitions.json` expects that later stages report: stage 7's references, digest and
  /// paths across files, and stage 8's formulas, defines, units, judgement keys, actions and
  /// charts. A case's diagnostics of these codes are set aside; the rest must match exactly. Each
  /// code leaves this list once the module reports it, which the test below enforces.
  static let codesOfLaterStages: Set = [
    "action_not_one_tap", "aggregate_stock_sum", "chart_kind_mismatch",
    "computed_reads_live_item", "default_unit_missing", "define_cycle", "define_deprecated",
    "define_reads_data", "define_reserved_name", "define_shadowed", "definition_meaning_changed",
    "formula_cycle", "formula_filter_target", "formula_invalid", "formula_kind_mismatch",
    "formula_percent_doubled", "formula_too_complex", "formula_unit_mismatch", "function_reserved",
    "goal_key_invalid", "goal_versions_unordered", "minmax_positional", "name_shadowed",
    "now_not_allowed",
    "rollup_defaulted", "rule_effect_invalid", "schedule_invalid", "snapshot_scale_unit",
    "streak_unit_mismatch", "temperature_affine", "tsel_invalid", "unit_alias", "unit_new",
    "unit_redefined", "unit_unknown", "where_map_form",
  ]

  @Test(arguments: try SpecFolder.enclosing().manifest(area: "format", group: "paths").cases)
  func eachPathCase(_ item: Case) throws {
    let path = try need(item["input"]?["json"]?["path"]?.string, "path")
    let entry = FolderLayout.classify(path)
    var members: [String: JSONValue] = ["role": .string(entry.role)]
    if let type = entry.type { members["type"] = .string(type) }
    if let code = entry.code { members["code"] = .string(code) }
    #expect(JSONValue.object(members) == item.expected, "\(item.name)")
  }

  @Test(arguments: try SpecFolder.enclosing().manifest(area: "format", group: "keys").cases)
  func eachKeyCase(_ item: Case) throws {
    let input = try need(item["input"]?["json"], "json")
    let known = (input["known"]?.array ?? []).compactMap(\.string)
    let reserved = Set((input["reserved"]?.array ?? []).compactMap(\.string))
    let key = try need(input["key"]?.string, "key")
    let outcome: JSONValue =
      switch KeyClass.of(key, allowed: known, reserved: reserved) {
      case .known: .object(["known": .bool(true)])
      case .reserved: .object(["diagnostic": .object(["code": .string("field_reserved_newer")])])
      case .newer: .object(["diagnostic": .object(["code": .string("field_unknown_newer")])])
      case .typo(let suggestion):
        .object([
          "diagnostic": .object([
            "code": .string("field_unknown"), "suggestion": .string(suggestion),
          ])
        ])
      }
    #expect(outcome == item.expected, "\(item.name)")
  }

  @Test(arguments: try header.get().manifest.cases)
  func eachHeaderCase(_ item: Case) throws {
    let manifest = try Self.header.get()
    let input = try manifest.input(item)
    let path = try need(input["path"]?.string, "path")
    let frontmatter = try need(input["frontmatter"], "frontmatter")
    let outcome = Header.check(frontmatter, span: frontmatter.span, path: path)
    let listed = try need(item.expected?["diagnostics"]?.array, "diagnostics")
    let failures = DiagnosticSet.mismatches(manifest.diagnostics(outcome.findings), listed)
    #expect(failures.isEmpty, "\(item.name): \(failures.joined(separator: "\n"))")
  }

  /// Definition cases whose codes the module reports elsewhere but not where these cases need
  /// them: a path under a former name inside a formula, which only parsing the formula finds.
  /// Each must still fail, so a case leaves the list once the module reports it.
  static let definitionCasesOfLaterWork: Set = ["path-under-former-name"]

  @Test(arguments: try definitions.get().manifest.cases)
  func eachDefinitionCase(_ item: Case) throws {
    let manifest = try Self.definitions.get()
    let input = try manifest.input(item)
    let tracker = try need(input["tracker"], "tracker")
    let listed = try need(item.expected?["diagnostics"]?.array, "diagnostics").filter {
      !Self.codesOfLaterStages.contains($0["code"]?.string ?? "")
    }
    let bound = SchemaBind.ownKeys(tracker, type: "tracker")
    var entries = [
      FolderEntry(
        path: "trackers/case.md", type: "tracker", written: tracker, removed: bound.removed)
    ]
    entries += Self.others(input)
    let checked = CrossFile.check(entries)
    let findings = bound.findings + checked[0].findings
    let failures = DiagnosticSet.mismatches(manifest.diagnostics(findings), listed)
    if Self.definitionCasesOfLaterWork.contains(item.name) {
      #expect(!failures.isEmpty, "\(item.name) passes: take it out of definitionCasesOfLaterWork")
    } else {
      #expect(failures.isEmpty, "\(item.name): \(failures.joined(separator: "\n"))")
    }
    if let goals = item.expected?["goals"]?.array {
      let read = checked[0].result?["goals"]?.members?.map(\.key) ?? []
      #expect(read == goals.compactMap(\.string), "\(item.name): goals read")
    }
  }

  /// The other trackers and the collections a definition case reads, by name, each as a file of
  /// its folder, and each collection's `items` as items of it.
  static func others(_ input: Value) -> [FolderEntry] {
    func named(_ name: String, _ value: Value, _ extra: [String: String] = [:]) -> Value {
      let members =
        (value.members ?? [])
        + ([("name", name)] + extra.sorted { $0.key < $1.key }).map {
          Value.Member(key: $0.0, keySpan: 0..<0, value: Value(.string($0.1), span: 0..<0))
        }
      return Value(.mapping(members), span: value.span)
    }
    var entries: [FolderEntry] = []
    for other in input["trackers"]?.members ?? [] {
      entries.append(
        FolderEntry(
          path: "trackers/\(other.key).md", type: "tracker", written: named(other.key, other.value))
      )
    }
    for collection in input["collections"]?.members ?? [] {
      entries.append(
        FolderEntry(
          path: "library/\(collection.key).md", type: "collection",
          written: named(collection.key, collection.value)))
      for item in collection.value["items"]?.items?.compactMap(\.string) ?? [] {
        let empty = Value(.mapping([]), span: 0..<0)
        entries.append(
          FolderEntry(
            path: "library/\(collection.key)/\(item).md", type: "library",
            written: named(item, empty, ["collection": collection.key])))
      }
    }
    return entries
  }

  @Test func definitionCasesSetAsideAreCases() throws {
    let names = Set(try Self.definitions.get().manifest.cases.map(\.name))
    #expect(Self.definitionCasesOfLaterWork.isSubset(of: names))
  }

  // The identity checks across files, each case's files given by their identity members.
  @Test(arguments: try SpecFolder.enclosing().manifest(area: "format", group: "identity").cases)
  func eachIdentityCase(_ item: Case) throws {
    let manifest = try OrderedManifest("identity")
    var entries = try Self.identities(try manifest.input(item))
    Identity.check(&entries)
    let expected = try need(item.expected?["diagnostics"]?.array, "diagnostics")
    for entry in entries {
      let listed = SchemaFileCaseTests.listed(expected, of: entry.path)
      let failures = DiagnosticSet.mismatches(manifest.diagnostics(entry.findings), listed)
      #expect(failures.isEmpty, "\(item.name), \(entry.path): \(failures.joined(separator: "\n"))")
    }
  }

  // A reference resolved among the files the identity checks kept.
  @Test(arguments: try SpecFolder.enclosing().manifest(area: "format", group: "references").cases)
  func eachReferenceCase(_ item: Case) throws {
    let manifest = try OrderedManifest("references")
    let input = try manifest.input(item)
    var entries = try Self.identities(input)
    Identity.check(&entries)
    let text = try need(input["reference"]?["text"]?.string, "text")
    let types = Set((input["reference"]?["types"]?.items ?? []).compactMap(\.string))
    var outcome: [String: JSONValue] = [:]
    func diagnostic(_ code: DiagnosticCode) -> JSONValue {
      .object(["code": .string(code.rawValue)])
    }
    switch References(entries).resolve(text, types: types) {
    case .resolved(let file, let step):
      outcome["resolved"] = .string(entries[file].path)
      if step == .formerName { outcome["diagnostic"] = diagnostic(.linkViaFormerName) }
      if step == .alias { outcome["diagnostic"] = diagnostic(.linkViaAlias) }
    case .ambiguous: outcome["diagnostic"] = diagnostic(.linkAmbiguous)
    case .unresolved: outcome["diagnostic"] = diagnostic(.linkUnresolved)
    }
    #expect(JSONValue.object(outcome) == item.expected, "\(item.name)")
  }

  /// A case's files, each given by its path, type and identity members.
  static func identities(_ input: Value) throws -> [FolderEntry] {
    try need(input["files"]?.items, "files").map { file in
      FolderEntry(
        path: try need(file["path"]?.string, "path"), type: file["type"]?.string, written: file)
    }
  }

  // The list of codes set aside is exactly the codes the manifest expects that the module does
  // not report, and each is registered.
  @Test func codesSetAsideAreExactlyThoseOfLaterStages() throws {
    let spec = try SpecFolder.enclosing()
    let registered = Set(
      (try spec.json("format/diagnostics.json")["codes"]?.array ?? []).compactMap {
        $0["code"]?.string
      })
    var expected: Set<String> = []
    for item in try Self.definitions.get().manifest.cases {
      expected.formUnion(FormatManifestTests.codes(in: item.expected))
    }
    let unreported = expected.filter { DiagnosticCode(rawValue: $0) == nil }
    #expect(unreported == Self.codesOfLaterStages)
    #expect(Self.codesOfLaterStages.isSubset(of: registered))
  }
}
