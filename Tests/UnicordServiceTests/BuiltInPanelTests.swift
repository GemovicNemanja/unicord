import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// The panels each built-in template offers its tracker, read in a dashboard that holds them all:
/// each is computed, or waits in `panelsAheadOfCode` until the engine computes it.
@Suite struct BuiltInPanelTests {
  /// The panels the engine does not compute yet, by template and by their place among the panels
  /// its use keeps: records. Each must still be undrawn.
  static let panelsAheadOfCode: [String: Set<Int>] = [
    "health/exercise": [4]
  ]

  /// Each query panel's groups over the examples: the group, its size and its columns' values.
  static let tables: [String: [Int: String]] = [
    "health/mood": [2: "2 1 1; 4 1 1", 3: "walk 1 4,1; work 1 2,1"],
    "body/symptoms": [2: "headache 2 1,4.5,6; pain 1 1,4,4"],
    "habits/daily-habit": [4: "1 1 1; 2 1 0; 3 1 1"],
  ]

  /// What the metric tiles show over the examples: a spread of times of day as a duration, a
  /// rate of change, the time of the last match; one day matching is no time between.
  static let metricTexts: [String: [Int: String?]] = [
    "health/sleep": [2: "24m45s", 3: "24m45s"], "health/weight": [1: "-0.21 kg"],
    "body/period": [1: nil], "health/caffeine-and-alcohol": [3: "08:10"],
  ]

  /// The panels a use of `template` with `params` keeps, as a use writes them, its tracker named.
  static func panels(_ template: String, params: [String: String], tracker: String) throws
    -> [String]
  {
    let all = BuiltIn.all(in: FolderLibraryTests.templates)
    let found = try #require(BuiltIn.resolve(template, among: all))
    let values = try found.values(params, preset: nil, today: BuiltInTodayTests.today.description)
    return try found.settled(values).panelItems(tracker: tracker).map(\.item)
  }

  @Test(arguments: BuiltInTodayTests.uses)
  func everyPanelIsComputed(_ use: BuiltInTodayTests.Use) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let tracker = try await BuiltInTodayTests.used(use, in: folders)
    let written = try Self.panels(use.template, params: use.params, tracker: tracker.slug)
    #expect(!written.isEmpty, "\(use.template)")
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    let file = """
      ---
      unicord: 1
      type: dashboard
      id: "6a0d5e61-3b7f-4c2e-8a19-2f4b7c9d0e13"
      name: offered
      panels:
      \(FolderLibrary.indented(written, by: "  "))
      ---

      """
    try file.write(
      to: folders.data.appending(path: "dashboards/offered.md"), atomically: true, encoding: .utf8)
    let library = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(BuiltInTodayTests.today, 22, 30))
    let problems = await library.snapshot().problems.filter { $0.path.hasPrefix("dashboards/") }
    #expect(problems.isEmpty, "\(use.template): \(problems.map(\.code))")
    let panels = try #require(await library.dashboards().first).panels
    #expect(panels.count == written.count, "\(use.template)")
    let waiting = Self.panelsAheadOfCode[use.template] ?? []
    for (index, panel) in panels.enumerated() {
      let computed = panel.drawn && !panel.uncertain && panel.problems.isEmpty
      if let rows = Self.tables[use.template]?[index] {
        let found = panel.table?.rows.map { row in
          let values = row.values.map { $0.map { $0 == $0.rounded() ? "\(Int($0))" : "\($0)" } }
          return "\(row.key) \(row.size) " + values.map { $0 ?? "-" }.joined(separator: ",")
        }
        #expect(found?.joined(separator: "; ") == rows, "\(use.template) panel \(index)")
      }
      if let text = Self.metricTexts[use.template]?[index] {
        #expect(panel.text?.text == text, "\(use.template) panel \(index)")
      }
      if waiting.contains(index) {
        #expect(!computed, "\(use.template) panel \(index) is computed: take it out of the list")
      } else {
        #expect(computed, "\(use.template) panel \(index): \(written[index]) \(panel.problems)")
      }
    }
  }
}
