import Foundation
import KeelFixtures
import Testing
import UnicordFormat

@testable import UnicordEngine

/// The cases of `spec/format/fixtures/dashboards.json` whose panels the format reads and whose
/// codes the engine does not raise yet, each of which must still fail: panels without a tracker or
/// with two, query keys without a source, an `items()` panel with a tracker, `ahead` on its charts
/// and within its limit, a chart that cannot draw its field, a field under a former name, and
/// segment periods.
let dashboardCasesAheadOfCode: Set<String> = [
  "ahead-on-another-chart", "ahead-past-its-limit", "align-on-bars", "align-without-segments",
  "chart-cannot-draw-text", "items-panel-with-tracker", "length-without-segment-buckets",
  "panel-field-former-name", "panel-with-two-sources", "panel-without-source",
  "query-key-without-source", "segment-bucket-without-segments", "segments-against-last-year",
  "segments-by-week", "segments-without-a-tracker",
]

// The format's dashboard cases through the engine (spec/format/dashboard.md, Checks): each case's
// files read as one folder, and every panel the folder keeps resolved by the engine's `Panel`
// against the trackers it keeps, raising exactly the codes the case expects of it that the format
// does not report. A case whose dashboard loses a panel is the format's alone.
@Suite struct DashboardCaseTests {
  static let cases: [(String, JSONValue, JSONValue)] = {
    guard let manifest = try? SpecFolder.enclosing().manifest(area: "format", group: "dashboards")
    else { return [] }
    return manifest.cases.compactMap { item in
      guard let input = try? JSONValue(parsing: item.inputBytes(), path: item.name),
        let expected = item.expected
      else { return nil }
      return (item.name, input, expected)
    }
  }()

  @Test func everyCaseIsRead() throws {
    #expect(!Self.cases.isEmpty)
    #expect(dashboardCasesAheadOfCode.isSubset(of: Set(Self.cases.map(\.0))))
    // The cases of series and trackers keep every panel, so the engine checks each of them.
    let checked = try Self.cases.filter { try Self.mismatches($0.1, $0.2) != nil }.map(\.0)
    for name in [
      "series-on-two-scales", "series-two-dimensions-on-one-scale", "series-three-dimensions",
      "series-goal-judges-no-series", "trackers-on-two-scales", "trackers-three-dimensions",
    ] {
      #expect(checked.contains(name), "\(name) is not checked")
    }
  }

  @Test func eachCaseRaisesTheEnginesCodes() throws {
    var failures: [String] = []
    for (name, input, expected) in Self.cases {
      let found = try Self.mismatches(input, expected)
      if dashboardCasesAheadOfCode.contains(name) {
        if found == [] { failures.append("\(name) passes: take it out of the list") }
      } else if let found, !found.isEmpty {
        failures += found.map { "\(name): \($0)" }
      }
    }
    #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
  }

  /// What differs between the codes the engine raises for each panel and those the case expects;
  /// nil when the folder does not keep every panel the dashboard writes.
  static func mismatches(_ input: JSONValue, _ expected: JSONValue) throws -> [String]? {
    var bytes: [String: [UInt8]] = [:]
    for file in input["files"]?.array ?? [] {
      let path = try need(file["path"]?.string)
      let keys = try need(file["frontmatter"]?.object).sorted { $0.key < $1.key }
      let text = keys.map { "\($0.key): \(Self.yaml($0.value))\n" }.joined()
      bytes[path] = Array("---\n\(text)---\n".utf8)
    }
    let folder = FolderLoader.load(bytes)
    guard let dashboard = folder.files.first(where: { $0.type == "dashboard" }),
      let written = input["files"]?.array?.first(where: {
        $0["path"]?.string == dashboard.path
      })?["frontmatter"]?["panels"]?.array,
      let panels = dashboard.frontmatter?["panels"]?.items, panels.count == written.count
    else { return nil }
    var trackers: [String: TrackerRules] = [:]
    for file in folder.files where file.type == "tracker" {
      guard let frontmatter = file.frontmatter, let name = frontmatter["name"]?.string else {
        continue
      }
      trackers[name] = TrackerRules(frontmatter)
    }
    var found: [String] = []
    for (index, panel) in panels.enumerated() {
      let at = "/panels/\(index)"
      let codes = (expected["diagnostics"]?.array ?? []).filter {
        let pointer = $0["pointer"]?.string ?? ""
        return (pointer == at || pointer.hasPrefix(at + "/"))
          && DiagnosticCode(rawValue: $0["code"]?.string ?? "") == nil
      }.compactMap { $0["code"]?.string }
      let first =
        panel["tracker"] ?? panel["series"]?.items?.first?["tracker"]
        ?? panel["trackers"]?.items?.first
      // A panel that names no tracker reads as one of a tracker that declares nothing.
      let rules = first?.string.flatMap { trackers[$0] } ?? TrackerRules(panel)
      let raised = Panel(
        panel, dashboardPeriod: dashboard.frontmatter?["period"], rules: rules,
        trackers: trackers
      ).problems
      if Set(raised) != Set(codes) { found.append("\(at): raised \(raised), expected \(codes)") }
    }
    return found
  }

  /// A JSON value written as YAML in flow style, every string quoted.
  static func yaml(_ value: JSONValue) -> String {
    switch value {
    case .null: "null"
    case .bool(let flag): flag ? "true" : "false"
    case .integer(let whole): String(whole)
    case .number(let number): String(number)
    case .string(let text):
      "\""
        + text.replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    case .array(let items): "[" + items.map(yaml).joined(separator: ", ") + "]"
    case .object(let members):
      "{"
        + members.sorted { $0.key < $1.key }.map { "\(yaml(.string($0.key))): \(yaml($0.value))" }
        .joined(separator: ", ") + "}"
    }
  }
}
