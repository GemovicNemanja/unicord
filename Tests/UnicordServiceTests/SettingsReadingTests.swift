import Foundation
import KeelSettings
import Testing
import UnicordEngine
import UnicordStore

@testable import UnicordService

/// The settings file as the folder library reads it: each scope combined, the values Today's
/// numbers and new logs take from it, and its problems listed beside the folder's.
@Suite struct SettingsReadingTests {
  @Test func combinesATrackersLineWithTheGlobalOne() {
    let file = """
      reminders:
        enabled: true
        times: ["20:00"]
      trackers:
        focus:
          reminders:
            times: ["09:00", "21:00"]
      clients:
        helper:
          agents:
            max_entries_per_call: 80
      """
    let read = SettingsRead.read(Array(file.utf8), after: nil)
    #expect(read.value("reminders.times", tracker: "focus") == .list(["09:00", "21:00"]))
    #expect(read.value("reminders.times", tracker: "other") == .list(["20:00"]))
    #expect(read.value("reminders.enabled", tracker: "focus") == .boolean(true))
    #expect(read.value("reminders.skip_when", tracker: "focus") == .text("logged"))
    #expect(read.value("notifications.quiet_hours") == .text("22:00-07:00"))
    // A cap takes the smaller of the agent's line and the global value; protected keys are not
    // this read's to give.
    #expect(read.value("agents.max_entries_per_call", agent: "helper") == .integer(50))
    #expect(read.value("agents.access") == nil && read.value("no.such_key") == nil)
  }

  /// A weekly goal's days met and last day, a weekly streak and a chart's week buckets, for the
  /// trackers `t` and `own` and the dashboard `weeks`.
  struct Week: Equatable {
    var met: Double?
    var ends: String?
    var streak: Int?
    var buckets: [String]
    var weekStart: Int
  }

  static func weeks(_ library: FolderLibrary) async throws -> [String: Week] {
    let trackers = await library.snapshot().trackers
    let panels = try #require(await library.dashboards().first).panels
    var weeks: [String: Week] = [:]
    for (slug, panel) in [("t", panels[0]), ("own", panels[1])] {
      let tracker = try #require(trackers.first { $0.slug == slug })
      weeks[slug] = Week(
        met: tracker.goal?.value?.number, ends: tracker.goal?.ends,
        streak: tracker.streak?.current, buckets: panel.buckets.map(\.first),
        weekStart: panel.weekStart)
    }
    #expect(panels[2].weekStart == weeks["t"]?.weekStart)
    return weeks
  }

  /// `time.week_starts_on` starts the weeks of a weekly goal, a weekly streak and a chart
  /// bucketed by week, for a tracker, goal and panel that write no `week_start`; a tracker's own
  /// `week_start` beats it, and a line under `trackers`, a scope the key does not take, is ignored.
  @Test func timeWeekStartsOnIsHonoured() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let keys = """
      value: {kind: check}
      goals:
        weekly: [{from: 2026-11-01, period: week, measure: days, at_least: 3}]
      streak: {enabled: true, unit: week, threshold: any}
      """
    // Today is Tuesday 15 December; Sunday 13 December starts a week only when weeks start on
    // Sunday. Sunday 6 December is the only earlier entry.
    let days = ["2026-12-06", "2026-12-13", "2026-12-14", "2026-12-15"].map { ($0, ["done"]) }
    try TodayValuesTests.write(
      folders, "t", id: "00000000-0000-4000-8000-0000000000b1", keys: keys, days: days)
    try TodayValuesTests.write(
      folders, "own", id: "00000000-0000-4000-8000-0000000000b2",
      keys: keys + "\nweek_start: mon", days: days)
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    try Data(
      """
      ---
      unicord: 1
      type: dashboard
      id: "0b6f0f5e-2a43-4c38-9d4e-5e9a1d7c3f22"
      name: weeks
      title: Weeks
      panels:
        - {tracker: t, chart: bars, period: {rolling: "14d"}, bucket: week}
        - {tracker: own, chart: bars, period: {rolling: "14d"}, bucket: week}
        - {tracker: t, chart: heatmap, period: {rolling: "14d"}, bucket: day}
      ---

      """.utf8
    ).write(to: folders.data.appending(path: "dashboards/weeks.md"))
    let settings = folders.data.appending(path: SettingsRead.file)
    let library = try FolderLibraryTests().library(folders)

    let monday = Week(
      met: 2, ends: "2026-12-20", streak: 3, buckets: ["2026-11-30", "2026-12-07", "2026-12-14"],
      weekStart: 1)
    let sunday = Week(
      met: 3, ends: "2026-12-19", streak: 2, buckets: ["2026-11-29", "2026-12-06", "2026-12-13"],
      weekStart: 7)

    // Without the line, weeks start on the catalogue's default, Monday.
    #expect(try await Self.weeks(library) == ["t": monday, "own": monday])
    try Data("time:\n  week_starts_on: sunday\n".utf8).write(to: settings)
    #expect(try await Self.weeks(library) == ["t": sunday, "own": monday])
    try Data("time:\n  week_starts_on: monday\n".utf8).write(to: settings)
    #expect(try await Self.weeks(library) == ["t": monday, "own": monday])

    // The key takes only the global scope, so a tracker's line changes nothing and is reported.
    try Data("trackers:\n  t:\n    time:\n      week_starts_on: sunday\n".utf8).write(to: settings)
    #expect(try await Self.weeks(library) == ["t": monday, "own": monday])
    #expect(await library.snapshot().problems.map(\.code) == ["settings_scope_invalid"])
  }

  @Test func todayAndNewLogsFollowTheFile() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let id = "00000000-0000-4000-8000-0000000000a1"
    let keys = """
      value: {kind: check}
      goals:
        weekly: [{from: 2026-11-01, period: week, measure: days, at_least: 5}]
      """
    let days = [("2026-12-14", ["excused"]), ("2026-12-15", ["excused"])]
    try TodayValuesTests.write(folders, "t", id: id, keys: keys, days: days)
    let settings = folders.data.appending(path: SettingsRead.file)
    let library = try FolderLibraryTests().library(folders)
    // Two excused days lower this week's target unless the file says otherwise for the tracker.
    #expect(await library.snapshot().trackers.first?.goal?.target?.number == 4)
    try Data("trackers:\n  t:\n    judgement:\n      prorate_excused: none\n".utf8)
      .write(to: settings)
    #expect(await library.snapshot().trackers.first?.goal?.target?.number == 5)

    // A tracker without day.rollover starts its days, and its new logs, when the file says.
    try Data("time:\n  day_starts_at: \"06:00\"\n".utf8).write(to: settings)
    let six = try #require(ClockTime(hour: 6, minute: 0))
    #expect(library.read(now: FolderLibraryTests.now).trackers.first?.rollover == six)
    #expect(library.newLog(id, "2027-01", "mac-7f3a", six).contains("rollover: \"06:00\""))

    // A broken file keeps the last good read in force and is listed with the folder's problems.
    try Data("time:\n\tday_starts_at: \"07:00\"\n".utf8).write(to: settings)
    let snapshot = await library.snapshot()
    #expect(library.read(now: FolderLibraryTests.now).trackers.first?.rollover == six)
    #expect(
      snapshot.problems
        == [
          ProblemSummary(
            path: "unicord.yaml", code: "settings_file_invalid",
            message:
              "Unicord can’t read the settings file, so the settings it read last stay in force.",
            severity: .error)
        ])
  }
}
