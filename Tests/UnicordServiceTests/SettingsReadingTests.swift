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
