import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

// The engine's cases stand for data folders that the format reads (spec/engine/fixtures.md, The
// scenario), so every definition they write reads under the strict YAML profile without a
// diagnostic, and every goal a query names is a goal name the format allows.
@Suite struct EngineScenarioTests {
  static func groups() throws -> [String] {
    let folder = try SpecFolder.enclosing().path("engine/fixtures")
    return try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".json") }.map { String($0.dropLast(".json".count)) }.sorted()
  }

  @Test(arguments: try groups())
  func everyDefinitionReadsAndEveryGoalIsAGoalName(_ group: String) throws {
    let spec = try SpecFolder.enclosing()
    let manifest = try spec.manifest(area: "engine", group: group)
    let pattern = try need(
      spec.json("format/tracker.schema.json")["$defs"]?["id-word"]?["pattern"]?.string)
    let goalName = try Regex(pattern)
    var failures: [String] = []
    for item in manifest.cases {
      let variants = item["variants"]?.array ?? []
      let scenarios = [item["input"]?["json"]] + variants.map { $0 as JSONValue? }
      for (name, text) in scenarios.flatMap({ Self.definitions(in: $0) }) {
        let bytes = Array("---\n\(text)\(text.hasSuffix("\n") ? "" : "\n")---\n".utf8)
        let codes = FileReader.read(bytes, file: "\(name).md").diagnostics.map(\.code)
        if !codes.isEmpty { failures.append("\(item.name) \(name): \(codes)") }
      }
      let queries = [item["query"]] + variants.map { $0["query"] }
      for goal in queries.compactMap({ $0?["goal"]?.string })
      where goal.wholeMatch(of: goalName) == nil {
        failures.append("\(item.name): goal \(goal) is not a goal name")
      }
    }
    #expect(failures.isEmpty, "\(group): \(failures.joined(separator: "\n"))")
  }

  @Test func aPlainOnKeyIsCaught() {
    let scenario = JSONValue.object([
      "trackers": .object(["t": .string("rules:\n  - {id: a, on: day, then: notify}\n")])
    ])
    let (name, text) = Self.definitions(in: scenario)[0]
    let read = FileReader.read(Array("---\n\(text)---\n".utf8), file: "\(name).md")
    #expect(read.diagnostics.map(\.code) == [.yamlAmbiguousScalar])
  }

  /// Every definition a scenario writes as YAML: its trackers', and its collections' with their
  /// items'. A tracker or collection a variant removes is null and has none.
  static func definitions(in scenario: JSONValue?) -> [(String, String)] {
    var found: [(String, String)] = []
    for (slug, text) in scenario?["trackers"]?.object ?? [:] {
      if let text = text.string { found.append(("trackers/\(slug)", text)) }
    }
    for (slug, collection) in scenario?["collections"]?.object ?? [:] {
      if let text = collection["definition"]?.string { found.append(("library/\(slug)", text)) }
      for (item, text) in collection["items"]?.object ?? [:] {
        if let text = text.string { found.append(("library/\(slug)/\(item)", text)) }
      }
    }
    return found.sorted { $0.0 < $1.0 }
  }
}
