import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

// The cases across files (spec/format/README.md, Fixtures): each case's files read as one folder
// through stage 4 and stage 7, every file reporting exactly the diagnostics its case expects of it
// with a code the module reports; the worked library's and the shared samples' folders loaded from
// their bytes.
@Suite struct SchemaFileCaseTests {
  /// The manifests whose cases list whole files by path and frontmatter.
  static let groups = ["collections", "dashboards", "devices", "registry", "templates"]

  static let manifests: [String: OrderedManifest] = {
    var manifests: [String: OrderedManifest] = [:]
    for group in groups { manifests[group] = try? OrderedManifest(group) }
    return manifests
  }()

  static var cases: [(String, Case)] {
    groups.flatMap { group in (manifests[group]?.manifest.cases ?? []).map { (group, $0) } }
  }

  /// Cases that need what the module does not read yet: an item's values bound to its field
  /// specs, as an entry's are; built-in templates, which no data folder holds; a template's
  /// definition, items and params bound to its type; and a template panel's link to another
  /// template. Each must still fail here, so a case leaves the list once the module reads it.
  static let casesOfLaterWork: Set = [
    "item-value-wrong-kind", "requires-unresolved", "built-in-names-an-unrequired-collection",
    "pack-key-misspelled", "template-item-invalid", "identity-in-the-definition",
    "param-checked-by-kind", "panel-names-a-missing-template",
  ]

  /// Cases and sample files whose expectations contradict the contract, left for the owner's
  /// decision and never changed here: an item case whose collection links a collection the case
  /// does not hold, which `fields.md` (link) makes `link_unresolved`; and two sample dashboards
  /// whose YAML the strict profile refuses, a plain `on` key and a plain `30d`. Each must still
  /// fail, so an entry leaves the list once its fixture is corrected.
  static let inQuestion: Set = [
    "item-collection-unresolved", "worked/dashboards/today.md", "heavy/dashboards/overview.md",
  ]

  @Test func everyManifestIsRead() {
    #expect(Set(Self.manifests.keys) == Set(Self.groups))
  }

  @Test(arguments: cases)
  func eachCase(_ group: String, _ item: Case) throws {
    let manifest = try need(Self.manifests[group], group)
    let inputs = try need(try manifest.input(item)["files"]?.items, "files")
    let expected = try need(item.expected?["diagnostics"]?.array, "diagnostics")
    let folder = try FolderCase(inputs)
    let reversed = try FolderCase(inputs.reversed())
    #expect(Set(reversed.files) == Set(folder.files), "\(item.name) depends on the files' order")
    let paths = Set(folder.files.map(\.path))
    var failures: [String] = []
    for listed in expected {
      let file = listed["file"]?.string ?? ""
      if !paths.contains(file) { failures.append("no file \(file)") }
    }
    for file in folder.files {
      let listed = Self.listed(expected, of: file.path)
      failures += DiagnosticSet.mismatches(manifest.diagnostics(file.findings), listed).map {
        "\(file.path): \($0)"
      }
      failures += Self.panels(item, file, inputs)
    }
    if Self.casesOfLaterWork.contains(item.name) || Self.inQuestion.contains(item.name) {
      #expect(!failures.isEmpty, "\(item.name) passes: take it out of its list")
    } else {
      #expect(failures.isEmpty, "\(item.name): \(failures.joined(separator: "\n"))")
    }
  }

  @Test func casesSetAsideAreCases() throws {
    let names = Set(Self.cases.map(\.1.name))
    #expect(Self.casesOfLaterWork.isSubset(of: names))
    let spec = try SpecFolder.enclosing()
    var filesOfFolders: Set<String> = []
    for group in ["library", "samples"] {
      for item in try spec.manifest(area: "format", group: group).cases {
        let folder = try need(item["folder"]?.string, "folder")
        for path in try Self.files(under: spec.path("format/fixtures/" + folder)) {
          filesOfFolders.insert("\(item.name)/\(path)")
        }
      }
    }
    for entry in Self.inQuestion {
      #expect(names.contains(entry) || filesOfFolders.contains(entry), "\(entry) is no case")
    }
  }

  // The worked library and the shared samples are whole data folders, read from their bytes.
  @Test(arguments: ["library", "samples"])
  func eachFolder(_ group: String) throws {
    let spec = try SpecFolder.enclosing()
    let cases = try spec.manifest(area: "format", group: group).cases
    #expect(!cases.isEmpty)
    for item in cases {
      let folder = try need(item["folder"]?.string, "folder")
      let expected = try need(item.expected?["diagnostics"]?.array, "diagnostics")
      let paths = try Self.files(under: spec.path("format/fixtures/" + folder))
      #expect(!paths.isEmpty, "\(item.name): no files")
      var bytes: [String: [UInt8]] = [:]
      for path in paths { bytes[path] = try spec.bytes("format/fixtures/\(folder)/\(path)") }
      let loaded = FolderLoader.load(bytes)
      #expect(!loaded.files.isEmpty, "\(item.name): nothing parsed")
      for file in loaded.files {
        var failures = DiagnosticSet.mismatches(
          file.diagnostics, Self.listed(expected, of: file.path))
        if file.status != .kept { failures.append("status \(file.status)") }
        if Self.inQuestion.contains("\(item.name)/\(file.path)") {
          #expect(!failures.isEmpty, "\(item.name), \(file.path) passes: take it out of inQuestion")
        } else {
          #expect(
            failures.isEmpty, "\(item.name), \(file.path): \(failures.joined(separator: "\n"))")
        }
      }
    }
  }

  /// The diagnostics a case expects of one file with a code the module reports, without their
  /// `file`, which the comparison does not take.
  static func listed(_ expected: [JSONValue], of path: String) -> [JSONValue] {
    expected.filter {
      $0["file"]?.string == path && DiagnosticCode(rawValue: $0["code"]?.string ?? "") != nil
    }.map { listed in
      guard var members = listed.object else { return listed }
      members["file"] = nil
      return .object(members)
    }
  }

  /// A dashboard case's `panels`, the indexes of the panels read, where every diagnostic it
  /// expects has a code the module reports. A panel is read without the keys a newer version
  /// wrote, which are read as absent.
  static func panels(_ item: Case, _ file: FolderCase.File, _ inputs: [Value]) -> [String] {
    let expected = item.expected?["diagnostics"]?.array ?? []
    guard let indexes = item.expected?["panels"]?.array?.compactMap(\.integer),
      file.path.hasPrefix("dashboards/"),
      expected.allSatisfy({ DiagnosticCode(rawValue: $0["code"]?.string ?? "") != nil }),
      let input = inputs.first(where: { $0["path"]?.string == file.path }),
      let frontmatter = input["frontmatter"]
    else { return [] }
    let newer = SchemaBind.units(file.findings.filter(\.isNewer), type: "dashboard")
    let written = (frontmatter.removing(newer) ?? frontmatter)["panels"]?.items ?? []
    let read = file.kept?["panels"]?.items ?? []
    return read == indexes.map { written[$0] } ? [] : ["panels read: \(read.count)"]
  }

  /// Every file under a folder, by its path relative to it.
  static func files(under root: URL) throws -> [String] {
    let found = FileManager.default.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
    return found.filter { path in
      var isFolder: ObjCBool = false
      let full = root.appendingPathComponent(path).path
      return FileManager.default.fileExists(atPath: full, isDirectory: &isFolder)
        && !isFolder.boolValue
    }.sorted()
  }
}
