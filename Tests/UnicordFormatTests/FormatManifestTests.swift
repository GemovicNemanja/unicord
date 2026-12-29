import Foundation
import KeelFixtures
import Testing

// Checks the format manifests hold together before any parser reads them (spec/format/README.md,
// Fixtures): every case of the log contract's manifests builds its input, generated ones included,
// whose length and digest KeelFixtures checks; and every code any format case expects is one the
// diagnostics registry lists, so a misspelled code fails here instead of in the parser's tests;
// and every registered code has a format case, except the codes named in `casesElsewhere`; and every
// case that reads a whole data folder names a stored folder that holds files.
@Suite struct FormatManifestTests {
  static let logGroups = ["lines", "entries", "logs", "edits"]
  static let fileGroups = ["collections", "registry", "templates", "dashboards", "devices"]
  static let folderGroups = ["library", "samples"]

  /// Codes whose cases cannot be format cases: `history_truncated` is an evaluation limit, which
  /// only the engine's manifests reach, and the `settings_*` codes are the settings file's, whose
  /// cases are `spec/settings`'s. Each must stay registered, and leaves this list once a format
  /// case expects it.
  static let casesElsewhere = [
    "history_truncated", "settings_file_invalid", "settings_key_former", "settings_key_unknown",
    "settings_scope_invalid", "settings_value_invalid",
  ]

  @Test(arguments: logGroups)
  func everyLogCaseBuildsItsInput(_ group: String) throws {
    let manifest = try SpecFolder.enclosing().manifest(area: "format", group: group)
    try manifest.checkCases { item in
      guard item.expected != nil else { throw Missing.expected }
      if item["input"] != nil { _ = try item.inputBytes() }
    }
  }

  @Test(arguments: fileGroups)
  func everyFileCaseNamesItsFiles(_ group: String) throws {
    let manifest = try SpecFolder.enclosing().manifest(area: "format", group: group)
    try manifest.checkCases { item in
      guard item.expected != nil else { throw Missing.expected }
      let input = item["input"]?["json"]
      guard let files = input?["files"]?.array else { throw Missing.files }
      for file in files + (input?["builtins"]?.array ?? []) {
        guard file["path"]?.string != nil, file["frontmatter"]?.object != nil else {
          throw Missing.files
        }
      }
    }
  }

  @Test(arguments: folderGroups)
  func everyFolderCaseNamesAStoredFolder(_ group: String) throws {
    let spec = try SpecFolder.enclosing()
    let manifest = try spec.manifest(area: "format", group: group)
    try manifest.checkCases { item in
      guard item.expected != nil else { throw Missing.expected }
      guard let folder = item["folder"]?.string else { throw Missing.folder }
      let path = spec.path("format/fixtures/\(folder)").path
      let files = FileManager.default.enumerator(atPath: path)?.allObjects ?? []
      guard !files.isEmpty else { throw Missing.folder }
    }
  }

  @Test func everyRegisteredCodeHasAFormatCase() throws {
    let spec = try SpecFolder.enclosing()
    let registered = Set(
      (try spec.json("format/diagnostics.json")["codes"]?.array ?? []).compactMap {
        $0["code"]?.string
      })
    var expected: Set<String> = []
    for group in try Self.groups(in: spec) {
      let manifest = try spec.manifest(area: "format", group: group)
      guard manifest.document["schema"] == nil else { continue }
      for item in manifest.cases { expected.formUnion(Self.codes(in: item.expected)) }
    }
    #expect(registered.subtracting(expected).sorted() == Self.casesElsewhere)
  }

  @Test func everyExpectedCodeIsRegistered() throws {
    let spec = try SpecFolder.enclosing()
    let registered = Set(
      (try spec.json("format/diagnostics.json")["codes"]?.array ?? []).compactMap {
        $0["code"]?.string
      })
    #expect(registered.count > 100)
    var unknown: [String] = []
    for group in try Self.groups(in: spec) {
      let manifest = try spec.manifest(area: "format", group: group)
      guard manifest.document["schema"] == nil else { continue }
      for item in manifest.cases {
        for code in Self.codes(in: item.expected) where !registered.contains(code) {
          unknown.append("\(group)/\(item.name): \(code)")
        }
      }
    }
    #expect(unknown == [])
  }

  @Test func codesAreFoundAtAnyDepth() throws {
    let outcome = try JSONValue(
      parsing: Array(
        #"{"diagnostics": [{"code": "a"}], "entry": {"x": {"code": "b"}}, "code": 3}"#.utf8),
      path: "inline JSON")
    #expect(Self.codes(in: outcome).sorted() == ["a", "b"])
  }

  /// The groups of every manifest in the format area, by file name.
  static func groups(in spec: SpecFolder) throws -> [String] {
    let folder = spec.path("format/fixtures")
    return try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".json") }
      .map { String($0.dropLast(".json".count)) }
      .sorted()
  }

  /// Every string member named `code` in an expected outcome, at any depth.
  static func codes(in value: JSONValue?) -> [String] {
    switch value {
    case .object(let members)?:
      let own = members["code"]?.string.map { [$0] } ?? []
      return own + members.values.flatMap { codes(in: $0) }
    case .array(let elements)?: return elements.flatMap { codes(in: $0) }
    default: return []
    }
  }

  enum Missing: Error { case expected, files, folder }
}
