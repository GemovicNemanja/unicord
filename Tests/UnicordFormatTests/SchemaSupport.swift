import KeelFixtures
import KeelYAML

@testable import UnicordFormat

/// A format manifest read a second time as YAML, whose flow syntax JSON is, so every case's input
/// keeps its keys in the order the manifest writes them: `JSONValue` holds objects as
/// dictionaries, and the limits count in written order (`spec/format/tracker.md`, Keys). The cases
/// themselves still come from `KeelFixtures`, and each ordered input is proved equal to its case's.
struct OrderedManifest: Sendable {
  let manifest: Manifest
  /// The manifest's bytes, which every span of an ordered input points into.
  let bytes: [UInt8]
  private let inputs: [String: Value]

  /// Reads JSON as YAML: flow collections across lines, nulls and exponents allowed.
  static let reader = YAMLReader(
    profile: YAMLProfile(
      byteOrderMark: .skip, null: .accept, exponents: .accept, plainDates: .refuse,
      flowPlainColon: .accept, multiLineFlow: .accept, multiLineScalars: .accept,
      foldedScalars: .refuse, keepChomping: .refuse, errorKinds: .merged),
    maxDepth: 64)

  init(_ group: String) throws {
    let spec = try SpecFolder.enclosing()
    manifest = try spec.manifest(area: "format", group: group)
    bytes = try spec.bytes("format/fixtures/\(group).json")
    let document = Value(try Self.reader.read(bytes))
    var inputs: [String: Value] = [:]
    for item in document["cases"]?.items ?? [] {
      guard let name = item["name"]?.string, let json = item["input"]?["json"] else { continue }
      inputs[name] = json
    }
    self.inputs = inputs
  }

  /// A case's `json` input in written order, proved to hold what `KeelFixtures` read.
  func input(_ item: Case) throws -> Value {
    let input = try need(inputs[item.name], "the ordered input of \(item.name)")
    guard Self.json(input) == item["input"]?["json"] else {
      throw Unexpected("\(item.name): the ordered input differs from the case's")
    }
    return input
  }

  /// A value as `KeelFixtures` reads it.
  static func json(_ value: Value) -> JSONValue {
    switch value.kind {
    case .null: .null
    case .bool(let flag): .bool(flag)
    case .integer(let number): .integer(number)
    case .number(let number): .number(number)
    case .string(let text): .string(text)
    case .sequence(let items): .array(items.map(json))
    case .mapping(let members):
      .object(Dictionary(members.map { ($0.key, json($0.value)) }, uniquingKeysWith: { a, _ in a }))
    }
  }

  /// Findings as diagnostics located in the manifest's bytes, as a loaded file's would be.
  func diagnostics(_ findings: [Finding]) -> [Diagnostic] {
    let source = SourceFile(bytes, file: "case.md")
    return findings.map {
      source.diagnostic($0.code, span: $0.span, fix: $0.fix, pointer: pointerText($0.pointer))
    }
  }
}

/// Diagnostics compared as a set by the members a case lists (`spec/format/README.md`, Fixtures),
/// each located.
enum DiagnosticSet {
  static func mismatches(_ diagnostics: [Diagnostic], _ listed: [JSONValue]) -> [String] {
    let reported = diagnostics.map(ReadOutcome.json(of:))
    var found: [String] = []
    for diagnostic in reported where !ReadOutcome.isLocated(diagnostic) {
      found.append("reported diagnostic has no line and column from 1: \(diagnostic)")
    }
    if reported.count != listed.count {
      found.append("reported \(reported.count) diagnostics, expected \(listed.count): \(reported)")
    }
    var unmatched = reported
    for diagnostic in listed {
      guard let members = diagnostic.object,
        let index = unmatched.firstIndex(where: { ReadOutcome.matches($0, members) })
      else {
        found.append("no reported diagnostic matches \(diagnostic); reported \(reported)")
        continue
      }
      unmatched.remove(at: index)
    }
    return found
  }
}

/// A case's files, each a `path` and a `frontmatter` written as JSON, read through stage 4 and
/// then stage 7 as a folder of them would be, the registry's option sets given to every
/// definition.
struct FolderCase {
  struct File: Hashable {
    let path: String
    let findings: [Finding]
    let kept: Value?
  }

  let files: [File]

  init(_ inputs: [Value]) throws {
    var sets: [String: [String]] = [:]
    for input in inputs where input["frontmatter"]?["type"]?.string == "registry" {
      for set in input["frontmatter"]?["option_sets"]?.members ?? [] {
        sets[set.key] = set.value.items?.compactMap(\.string) ?? []
      }
    }
    var stage4: [[Finding]] = []
    var entries: [FolderEntry] = []
    for input in inputs {
      let path = try need(input["path"]?.string, "path")
      let frontmatter = try need(input["frontmatter"], "frontmatter")
      let bound = SchemaBind.file(
        frontmatter, span: frontmatter.span, path: path, registrySets: sets)
      stage4.append(bound.findings)
      entries.append(
        FolderEntry(
          path: path, type: bound.type, written: bound.status == .kept ? frontmatter : nil,
          removed: bound.removed))
    }
    let checked = CrossFile.check(entries)
    files = zip(stage4, checked).map { findings, entry in
      File(path: entry.path, findings: findings + entry.findings, kept: entry.result)
    }
  }
}
