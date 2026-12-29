import KeelFixtures
import Testing

@testable import UnicordFormat

// Every case of spec/format/fixtures/bytes.json and yaml.json, read through the first three parser
// stages and compared with the read outcome the case expects (spec/format/README.md, Fixtures).
@Suite struct ReadCaseTests {
  static func manifest(_ group: String) throws -> Manifest {
    try SpecFolder.enclosing().manifest(area: "format", group: group)
  }

  @Test(arguments: try manifest("bytes").cases)
  func eachBytesCase(_ item: Case) throws { try Self.run(item) }

  @Test(arguments: try manifest("yaml").cases)
  func eachYAMLCase(_ item: Case) throws { try Self.run(item) }

  // A case that matches every member it lists still fails when it leaves out the location.
  @Test func expectedDiagnosticWithoutALocationFails() throws {
    let read = FileReader.read(Array("---\na: yes\n---\n".utf8), file: "case.md")
    #expect(read.diagnostics.map(\.code) == [.yamlAmbiguousScalar])
    let listed = #"{"code": "yaml_ambiguous_scalar", "line": 2, "column": 4}"#
    let unlocated = #"{"code": "yaml_ambiguous_scalar", "column": 4}"#
    for (diagnostic, fails) in [(listed, false), (unlocated, true)] {
      let expected = try JSONValue(
        parsing: Array(#"{"diagnostics": [\#(diagnostic)]}"#.utf8), path: "inline")
      let failures = ReadOutcome.mismatches(read, expected)
      #expect(failures.contains { $0.hasPrefix("expected diagnostic lists no line") } == fails)
    }
  }

  static func run(_ item: Case) throws {
    let read = FileReader.read(try item.inputBytes(), file: "case.md")
    let failures = ReadOutcome.mismatches(read, try need(item.expected, "expected"))
    #expect(failures.isEmpty, "\(item.name): \(failures.joined(separator: "\n"))")
  }
}
