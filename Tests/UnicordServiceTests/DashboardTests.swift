import Foundation
import Testing
import UnicordEngine

@testable import UnicordService

/// Dashboards read from a disposable folder: a tracker made from a built-in template, entries
/// logged over two weeks with gaps, and its template's panels written to a dashboard by hand.
@Suite struct DashboardTests {
  typealias Built = BuiltInTodayTests

  @Test func panelsCarryTheirHistory() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let start = Built.today.adding(days: -13)
    let slug = try await Built.library(folders, at: Built.instant(start, 6, 0))
      .useTemplate("health/water", params: [:])
    // Every day but the 5th and 9th back, 2500 mL on even days and 1500 mL on odd ones.
    for back in (0...13).reversed() where back != 5 && back != 9 {
      let library = try Built.library(
        folders, at: Built.instant(Built.today.adding(days: -back), 20, 0))
      _ = try await library.log(tracker: slug, line: "19:00 \(back % 2 == 0 ? 2500 : 1500) mL")
    }
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    try """
    ---
    unicord: 1
    type: dashboard
    id: "0b6f0f5e-2a43-4c38-9d4e-5e9a1d7c3f21"
    name: today
    title: Today
    order: 1
    panels:
      - {tracker: \(slug), chart: ring, period: day, goal: daily, label: Today}
      - {tracker: \(slug), chart: bars, period: {rolling: "7d"}, bucket: day, goal: daily}
      - {tracker: \(slug), chart: bars, period: {rolling: "7d"}, goal: weekly}
      - {tracker: \(slug), source: entries, columns: [{field: value, stat: sum}]}
      - {tracker: nobody, chart: number}
    ---

    """.write(
      to: folders.data.appending(path: "dashboards/today.md"), atomically: true, encoding: .utf8)
    let library = try Built.library(folders, at: Built.instant(Built.today, 22, 30))
    let dashboards = await library.dashboards()
    let dashboard = try #require(dashboards.first)
    #expect(dashboards.count == 1 && dashboard.title == "Today" && dashboard.order == 1)
    // The panel naming no tracker is left out by the loader and reported as the folder's problem.
    #expect(dashboard.panels.count == 4)
    #expect(await library.snapshot().problems.contains { $0.code == "link_unresolved" })
    let ring = dashboard.panels[0]
    #expect(ring.chart == "ring" && ring.title == "Water" && ring.unit == "mL" && ring.drawn)
    #expect(ring.goal?.comparator == "at_least" && ring.goal?.target == 2000)
    #expect(ring.goal?.value == 2500 && ring.goal?.state == "met" && ring.value == 2500)
    let bars = dashboard.panels[1]
    #expect(bars.buckets.map(\.value) == [2500, nil, 2500, 1500, 2500, 1500, 2500])
    #expect(bars.buckets.map(\.goal) == ["met", "missed", "met", "missed", "met", "missed", "met"])
    #expect(bars.buckets.last?.state == "open" && bars.line)
    #expect(bars.summary.closed == 6 && bars.summary.withData == 5 && bars.summary.met == 3)
    #expect(bars.days == 7 && bars.daysWithData == 6 && bars.period == "rolling")
    #expect(dashboard.panels[2].problems == ["panel_invalid"] && !dashboard.panels[2].drawn)
    #expect(dashboard.panels[3].drawn && dashboard.panels[3].table?.rows.map(\.values) == [[25000]])
  }

  // Series of two trackers share the panel's days, each read by its own tracker on its own
  // scale; a ring shows today's pace.
  @Test func seriesReadEachTrackerOverTheSameDays() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let start = Built.today.adding(days: -2)
    let first = try Built.library(folders, at: Built.instant(start, 6, 0))
    let water = try await first.useTemplate("health/water", params: [:])
    let weight = try await first.useTemplate("health/weight", params: [:])
    for (back, line) in [(2, "19:00 1500 mL"), (1, "19:00 2500 mL"), (0, "19:00 500 mL")] {
      let library = try Built.library(
        folders, at: Built.instant(Built.today.adding(days: -back), 20, 0))
      _ = try await library.log(tracker: water, line: line)
      if back != 1 { _ = try await library.log(tracker: weight, line: "07:00 \(80 + back) kg") }
    }
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    try """
    ---
    unicord: 1
    type: dashboard
    id: "0b6f0f5e-2a43-4c38-9d4e-5e9a1d7c3f22"
    name: both
    panels:
      - {tracker: \(water), chart: bars, period: {rolling: "3d"}, bucket: day, series: [value, {tracker: \(weight), chart: line, label: Weight}]}
      - {trackers: [\(water), \(weight)], chart: line, period: {rolling: "3d"}, bucket: day}
      - {tracker: \(water), chart: ring, period: day, goal: daily, show: [pace]}
    ---

    """.write(
      to: folders.data.appending(path: "dashboards/both.md"), atomically: true, encoding: .utf8)
    let library = try Built.library(folders, at: Built.instant(Built.today, 22, 30))
    let panels = try #require(await library.dashboards().first).panels
    #expect(panels.count == 3 && panels.allSatisfy(\.drawn))
    for panel in panels.prefix(2) {
      #expect(panel.buckets.isEmpty && panel.series.map(\.tracker) == [water, weight])
      #expect(panel.series.map(\.axis) == ["left", "right"])
      #expect(panel.series[0].buckets.map(\.value) == [1500, 2500, 500])
      #expect(panel.series[1].buckets.map(\.value) == [82, nil, 80])
      #expect(panel.series.map(\.unit) == ["mL", "kg"])
    }
    #expect(panels[0].series.map(\.chart) == ["bars", "line"])
    #expect(panels[0].series.map(\.label) == [nil, "Weight"])
    #expect(
      panels[2].pace == PanelToday.Pace(expected: 2000, elapsed: 1, days: 1, difference: -1500))
  }

  @Test func aFolderWithoutDashboardsHasNone() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try Built.library(folders, at: Built.instant(Built.today, 9, 0))
    #expect(await library.dashboards().isEmpty)
    #expect(await MemoryLibrary().dashboards().isEmpty)
  }

  /// A use with its panels asked for: the first makes the dashboard, the next adds after the last
  /// panel, and a use without them, as an agent's, writes nothing to `dashboards/`.
  @Test func aUseWritesItsPanelsWhereItIsAsked() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try Built.library(folders, at: Built.instant(Built.today, 9, 0))
    let water = try await library.useTemplate(
      "health/water", params: [:], panels: .create(title: "My trackers"))
    let text = try folders.text("dashboards/my-trackers.md")
    #expect(text.contains("title: \"My trackers\"\npanels:\n  - {tracker: \(water), chart: ring,"))
    _ = try await library.useTemplate("health/mood", params: [:])
    let sleep = try await library.useTemplate(
      "health/sleep", params: [:], panels: .dashboard("my-trackers"))
    let dashboards = await library.dashboards()
    #expect(dashboards.map(\.title) == ["My trackers"])
    let trackers = dashboards.first?.panels.map(\.tracker) ?? []
    #expect(trackers == Array(repeating: water, count: 4) + Array(repeating: sleep, count: 5))
    // A session tracker's panels say so, and a scale's panel carries its range.
    let sleeps = dashboards.first?.panels.filter { $0.tracker == sleep } ?? []
    #expect(sleeps.allSatisfy(\.session) && sleeps.last?.scale == 1...5)
    #expect(dashboards.first?.panels.first?.session == false)
    #expect(await library.snapshot().problems.isEmpty)
    // Once the person deletes it, a use without panels never brings it back.
    try FileManager.default.removeItem(
      at: folders.data.appending(path: "dashboards/my-trackers.md"))
    _ = try await library.useTemplate("health/weight", params: [:])
    #expect(await library.dashboards().isEmpty)
  }

  /// The panels a use writes bind its params as its definition does (`spec/format/template.md`,
  /// Params): a reference inside a longer string writes the value given, or its default.
  @Test func aUseBindsItsParamsInThePanelsItWrites() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try Built.library(folders, at: Built.instant(Built.today, 9, 0))
    _ = try await library.useTemplate(
      "health/steps", params: [:], panels: .create(title: "My trackers"))
    _ = try await library.useTemplate(
      "health/steps", params: ["daily_goal": "10000"], panels: .dashboard("my-trackers"))
    let text = try folders.text("dashboards/my-trackers.md")
    #expect(text.contains("label: \"Days at 8000 steps or more in the last 30\"}"), "\(text)")
    #expect(text.contains("label: \"Days at 10000 steps or more in the last 30\"}"), "\(text)")
    #expect(!text.contains("{{"), "\(text)")
    #expect(await library.snapshot().problems.isEmpty)
  }

  /// Panels go after the last one in the list's own indent, or start a list; a flow list, a
  /// dashboard that does not read and a block mapping are each handled without loss.
  @Test func panelsAreAppendedAsWritten() throws {
    let head = "---\nunicord: 1\ntype: dashboard\nid: \"0b6f0f5e-2a43-4c38-9d4e-5e9a1d7c3f21\"\n"
    let items = ["- {tracker: b, chart: bars}", "- tracker: c\n  chart: line"]
    func appended(_ text: String) -> String? {
      FolderLibrary.appended(items, to: Array(text.utf8)).map {
        String(decoding: $0, as: UTF8.self)
      }
    }
    #expect(
      appended(head + "name: d\npanels:\n    - {tracker: a}\ntitle: D\n---\nBody\n")
        == head + "name: d\npanels:\n    - {tracker: a}\n    - {tracker: b, chart: bars}\n"
        + "    - tracker: c\n      chart: line\ntitle: D\n---\nBody\n")
    #expect(
      appended(head + "name: d\n---\n")
        == head
        + "name: d\npanels:\n  - {tracker: b, chart: bars}\n  - tracker: c\n    chart: line\n---\n")
    #expect(appended(head + "name: d\npanels: [{tracker: a}]\n---\n") == nil)
    #expect(appended("no frontmatter") == nil)
    let block = try #require(
      BuiltIn(
        pack: "p", file: "t.md",
        bytes: Array(
          "---\ntype: template\nname: t\nof: tracker\npanels:\n  - chart: bars\n    period: week\n---\n"
            .utf8)))
    #expect(
      try block.panelItems(tracker: "t", values: [:]).map(\.item) == [
        "- tracker: t\n  chart: bars\n  period: week"
      ])
  }
}
