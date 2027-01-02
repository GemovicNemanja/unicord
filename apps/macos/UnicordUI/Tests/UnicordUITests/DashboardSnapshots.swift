import Foundation
import Testing
import UnicordService

@testable import UnicordUI

/// The menu with a dashboard, drawn whole as the tall artboards draw it: every built-in template
/// used in its own disposable folder with its panels added to "My trackers", and six weeks of
/// entries a person would log, with gaps, today still open, a limit passed and a streak.
@MainActor @Suite(.serialized) struct DashboardSnapshots {
  typealias Shots = Snapshots

  /// One template's use: its params and the lines logged, each on a day counted back from the
  /// "Menu Busy" artboard's day, and the hand edits made to its tracker file before they are.
  struct Use: Sendable, CustomStringConvertible {
    let template: String
    let params: [String: String]
    let lines: [(Int, String)]
    var edits: [(String, String)] = []
    var description: String { template }
  }

  /// The days back with no entry, so every chart shows its gaps.
  nonisolated static let gaps: Set<Int> = [5, 9, 17, 23, 30]
  /// The days a daily line is logged on: six weeks back to yesterday, without the gaps.
  nonisolated static let days = (1...41).reversed().filter { !gaps.contains($0) }

  nonisolated static let uses: [Use] = [
    Use(
      template: "health/water", params: [:],
      lines: days.flatMap { back in
        [(back, "09:00 1000 mL"), (back, "15:00 \([500, 800, 1250, 1500][back % 4]) mL")]
      } + [(0, "08:00 500 mL"), (0, "11:30 250 mL")]),
    Use(
      template: "health/sleep", params: [:],
      lines: days.map { back in
        (
          back,
          ["23:10..06:50 rested=3", "00:15..07:30 rested=4", "22:50..06:40 rested=5"][back % 3]
        )
      } + [(0, "23:40..07:05 rested=4")]),
    Use(
      template: "health/weight", params: ["goal_weight": "78"],
      lines: days.filter { $0 % 2 == 0 }.map { back in
        let kilograms = 80.3 + Double(back) * 0.05 + [0, 0.3, -0.2][back % 3]
        return (back, "07:05 " + String(format: "%.1f", kilograms) + " kg")
      } + [(0, "07:10 80.3 kg")]),
    Use(
      template: "health/exercise", params: [:],
      // A week off two weeks ago, so the longest gap stands out.
      lines: days.filter { $0 % 3 != 1 && !(14...20).contains($0) }.map { back in
        (
          back,
          ["07:00 30m activity=walk", "18:30 45m activity=run", "19:00 1h activity=gym"][back % 3]
        )
      } + [(0, "07:00 25m activity=walk")]),
    Use(
      template: "health/mood", params: [:],
      lines: days.flatMap { back in
        // A walk every third morning, so the tags split into groups of different sizes.
        [
          (back, "09:30 \(3 + back % 3)" + (back % 3 == 0 ? " #walk" : "")),
          (back, "21:00 \(2 + back % 4) #work"),
        ]
      } + [(0, "09:30 4 #walk")]),
    Use(
      template: "health/medication", params: ["medicine": "First medicine"],
      lines: days.map { ($0, $0 % 11 == 0 ? "skipped // ran out" : "08:05 done") }
        + [(0, "08:05 done")]),
    Use(
      template: "health/caffeine-and-alcohol", params: [:],
      lines: days.flatMap { back -> [(Int, String)] in
        // The 6th back passes the caffeine limit; Saturdays bring a drink, the 13th back three.
        let coffees = back == 6 ? 5 : 2
        let caffeine = (0..<coffees).map { (back, "0\(8 + $0):10 drink=coffee caffeine=95") }
        let wine = back % 7 == 3 ? [(back, "20:30 drink=wine alcohol=\(back == 10 ? 3 : 1)")] : []
        return caffeine + wine
      } + [(0, "08:10 drink=coffee caffeine=95")]),
    Use(
      template: "body/symptoms",
      params: ["triggers": "true", "treatments": "true", "location": "true"],
      lines: days.filter { $0 % 4 == 0 }.map { ($0, "15:00 \(3 + $0 % 5) symptom=headache") }
        + days.filter { $0 % 6 == 1 }.map { ($0, "10:00 4 symptom=pain location=back") }),
    Use(
      template: "body/period", params: [:],
      lines: [
        (40, "3 start=true"), (39, "3"), (38, "2"), (37, "1"), (12, "3 start=true"),
        (11, "2"), (10, "2"), (9, "1"),
      ]),
    Use(
      template: "habits/daily-habit", params: ["name": "Stretch", "show_streak": "true"],
      // Some days missed, so the weekdays differ.
      lines: days.filter { $0 != 20 && $0 % 10 != 4 }.map {
        ($0, $0 == 13 ? "skipped // travelling" : "07:10 done")
      }),
    Use(
      template: "habits/quit-or-cut-down",
      params: [
        "what": "First habit", "cravings": "true", "started": "2026-11-01", "money": "true",
        "cost_per_day": "6.50 EUR",
      ],
      lines: [(33, "10:40 1 trigger=stress"), (19, "21:15 1 trigger=social"), (4, "18:00 1")]),
  ]

  /// A disposable folder at `root` with `uses` used in turn, each template's panels added to
  /// "My trackers", read as of the artboard's day.
  func model(_ uses: [Use], in root: URL) async throws -> MenuModel {
    func library(_ date: Date) throws -> FolderLibrary {
      try FolderLibrary(
        data: root.appending(path: "data"), local: root.appending(path: "local"),
        templates: Shots.builtIn, zone: "Europe/Belgrade",
        clock: { Int(date.timeIntervalSince1970 * 1000) }, random: SystemRandomNumberGenerator())
    }
    for folder in ["data", "local"] {
      try FileManager.default.createDirectory(
        at: root.appending(path: folder), withIntermediateDirectories: true)
    }
    let day: TimeInterval = 86_400
    let start = Shots.busyDay.addingTimeInterval(-45 * day)
    for (index, use) in uses.enumerated() {
      let slug = try await library(start).useTemplate(
        use.template, params: use.params,
        panels: index == 0 ? .create(title: "My trackers") : .dashboard("my-trackers"))
      if !use.edits.isEmpty {
        let file = root.appending(path: "data/trackers/\(slug).md")
        var text = try String(contentsOf: file, encoding: .utf8)
        for (old, new) in use.edits { text = text.replacing(old, with: new) }
        try Data(text.utf8).write(to: file)
      }
      for (back, line) in use.lines {
        let logged = try await library(Shots.busyDay.addingTimeInterval(-Double(back) * day))
          .record(tracker: slug, line: line)
        if case .refused(let error, _) = logged {
          Issue.record("\(use.template): \(line): \(error)")
        }
      }
    }
    let model = MenuModel(
      library: try library(Shots.busyDay), now: { Shots.busyDay },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    return model
  }

  static func folder() -> URL {
    FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-snapshot-\(UUID())", directoryHint: .isDirectory)
  }

  /// The "Menu First Dashboard" artboard's menu: Water and a daily habit, with their panels.
  @Test func menuFirstDashboard() async throws {
    let root = Self.folder()
    defer { try? FileManager.default.removeItem(at: root) }
    let uses = Self.uses.filter { ["health/water", "habits/daily-habit"].contains($0.template) }
    let model = try await model(uses, in: root)
    let dashboard = try #require(model.dashboard)
    #expect(dashboard.title == "My trackers" && model.problems.isEmpty)
    #expect(dashboard.cards.map(\.title).first == "Water")
    try Shots().draw("menu-first-dashboard", model, tallest: .infinity)
  }

  /// Water kept in US fluid ounces, its file edited by hand from the template's millilitres: every
  /// number reads "fl oz", never the registry's `fl_oz_us`.
  @Test func waterInFluidOunces() async throws {
    let root = Self.folder()
    defer { try? FileManager.default.removeItem(at: root) }
    let water = Use(
      template: "health/water", params: [:],
      lines: Self.days.flatMap { back in
        [(back, "09:00 32 fl_oz_us"), (back, "15:00 \([16, 24, 40, 48][back % 4]) fl_oz_us")]
      } + [(0, "08:00 16.9 fl_oz_us"), (0, "11:30 8 fl_oz_us")],
      edits: [
        ("unit: mL", "unit: fl_oz_us"), ("at_least: 2000", "at_least: 64"),
        ("\"250 mL\"", "\"8 fl_oz_us\""), ("\"500 mL\"", "\"16.9 fl_oz_us\""),
      ])
    let model = try await model([water], in: root)
    #expect(model.problems.isEmpty, "\(model.problems.map(\.message))")
    let row = try #require(model.rows.first)
    #expect(
      row.lines.first?.replacing("\u{00A0}", with: " ") == "24.9 of 64 fl oz · 39.1 fl oz left")
    #expect(row.actions.map { $0.title.replacing("\u{00A0}", with: " ") } == ["Glass", "Bottle"])
    let cards = try #require(model.dashboard?.cards)
    #expect(cards.allSatisfy { !"\($0)".contains("fl_oz_us") })
    try Shots().draw("menu-dashboard-water-fl-oz", model, tallest: .infinity)
  }

  /// Each built-in template's panels on their own, as its first use draws them.
  @Test(arguments: uses)
  func templatePanels(_ use: Use) async throws {
    let root = Self.folder()
    defer { try? FileManager.default.removeItem(at: root) }
    let model = try await model([use], in: root)
    #expect(model.problems.isEmpty, "\(use.template): \(model.problems.map(\.message))")
    let cards = try #require(model.dashboard?.cards)
    #expect(!cards.isEmpty)
    let name = use.template.split(separator: "/").last.map(String.init) ?? use.template
    try Shots().draw("menu-dashboard-\(name)", model, tallest: .infinity)
    if let sensitive = cards.first(where: \.sensitive) {
      model.toggleReveal(sensitive.tracker)
      try Shots().draw("menu-dashboard-\(name)-revealed", model, tallest: .infinity)
    }
  }
}
