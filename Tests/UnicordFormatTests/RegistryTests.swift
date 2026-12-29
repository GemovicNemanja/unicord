import Foundation
import KeelFixtures
import KeelYAML
import Testing

@testable import UnicordFormat

// The compiled-in registry and limits are spec/format's files, and the codes the module reports
// and the YAML mapping are the ones the spec lists.
@Suite struct RegistryTests {
  static func spec() throws -> SpecFolder { try SpecFolder.enclosing() }

  @Test func compiledRegistryIsTheSpecRegistry() throws {
    let codes = try need(try Self.spec().json("format/diagnostics.json")["codes"]?.array)
    #expect(DiagnosticRegistry.entries.count == codes.count)
    for entry in codes {
      let code = try need(entry["code"]?.string, "a code")
      let compiled = DiagnosticRegistry.entries[code]
      #expect(compiled?.severity.rawValue == entry["severity"]?.string, "\(code)")
      #expect(compiled?.message == entry["message"]?.string, "\(code)")
    }
  }

  // Each code the module reports is in the registry, under one of the stages it implements.
  @Test(arguments: DiagnosticCode.allCases)
  func everyCodeIsRegisteredForItsStage(_ code: DiagnosticCode) throws {
    let codes = try need(try Self.spec().json("format/diagnostics.json")["codes"]?.array)
    let entry = try need(codes.first { $0["code"]?.string == code.rawValue }, "\(code.rawValue)")
    let stage = entry["stage"]?.string ?? ""
    #expect(
      ["bytes", "split", "yaml", "schema_bind", "cross_file", "body_scan"].contains(stage),
      "\(stage)")
    let diagnostic = SourceFile([], file: "a.md").diagnostic(code, span: 0..<0)
    #expect(diagnostic.severity.rawValue == entry["severity"]?.string)
    #expect(diagnostic.message == entry["message"]?.string)
  }

  @Test func compiledLimitsAreTheSpecLimits() throws {
    let limits = try need(try Self.spec().json("format/limits.json")["limits"]?.array)
    #expect(FormatLimits.values.count == limits.count)
    for limit in limits {
      let name = try need(limit["name"]?.string, "a name")
      #expect(FormatLimits.values[name] == limit["value"]?.integer, "\(name)")
    }
    #expect(FormatLimits.frontmatterBytes == FormatLimits.values["frontmatter_bytes"])
    #expect(FormatYAML.reader.maxDepth == FormatLimits.values["yaml_depth"])
  }

  // spec/format/yaml.md's Codes table, read row by row, is the mapping the reader uses, and names
  // every one of Keel's kinds once.
  @Test func yamlCodesAreTheTableOfYAMLPage() throws {
    let page = try Self.spec().text("format/yaml.md")
    var table: [String: String] = [:]
    for line in page.split(separator: "\n") where line.hasPrefix("| `") {
      let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
      guard cells.count >= 2, let kind = Self.firstCode(cells[0]),
        let code = Self.firstCode(cells[1])
      else { continue }
      #expect(table[kind] == nil, "\(kind) is listed twice")
      table[kind] = code
    }
    #expect(Set(table.keys) == Set(YAMLErrorKind.allCases.map(\.rawValue)))
    for kind in YAMLErrorKind.allCases {
      #expect(FormatYAML.code(for: kind).rawValue == table[kind.rawValue], "\(kind)")
    }
  }

  /// The first text in backticks in a table cell.
  static func firstCode(_ cell: String) -> String? {
    let parts = cell.split(separator: "`", omittingEmptySubsequences: false)
    return parts.count >= 3 ? String(parts[1]) : nil
  }
}
