import Foundation
import Synchronization
import Testing
import UnicordEngine
import UnicordStore

@testable import UnicordService

/// A clock a test moves.
final class TestClock: Sendable {
  let now: Mutex<Int>

  init(_ now: Int) { self.now = Mutex(now) }

  func set(_ milliseconds: Int) { now.withLock { $0 = milliseconds } }
  func read() -> Int { now.withLock { $0 } }
}

/// Session timers started and stopped through a tracker's actions (`spec/format/actions.md`;
/// `spec/format/edits.md`, Sessions): the open span, its end, `updated=`, the stop-day rule and
/// `timers.max_open_hours`.
@Suite struct SessionTimerTests {
  /// A time of day in the test zone, Europe/Belgrade, one hour east of UTC in winter.
  static func at(_ day: String, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Int {
    Instant(
      day: Day(day)!, time: ClockTime(hour: hour, minute: minute, second: second)!,
      offsetSeconds: 3600
    ).milliseconds
  }

  func library(_ folders: Folders, _ clock: TestClock, zone: String = "Europe/Belgrade") throws
    -> FolderLibrary
  {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: nil, zone: zone,
      clock: { clock.read() }, random: Seeded(), watch: FolderWatch.Source.manual().source)
  }

  func tracker(_ folders: Folders, _ name: String, _ keys: String = "") throws {
    try FolderLibraryWriteTests().tracker(
      folders, name, id: "00000000-0000-4000-8000-0000000000a1",
      "timing: session\nprimary: dur\n" + keys)
  }

  func device(_ folders: Folders) throws -> String {
    try FolderLibraryWriteTests().device(folders)
  }

  func focus(_ library: FolderLibrary) async throws -> TrackerToday {
    try #require(await library.snapshot().trackers.first { $0.slug == "focus" })
  }

  @Test func startsATimerAndStopsItWhereItSits() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 21, 40, 30))
    let library = try library(folders, clock)
    try tracker(folders, "focus")
    #expect(
      try await focus(library).actions == [
        ActionSummary(id: "start", label: "Start", oneTap: true, timer: .start)
      ])
    #expect(try await focus(library).running == nil)

    let started = try await library.perform(action: "start", tracker: "focus")
    #expect(started.day == "2026-12-20")
    #expect(started.line.hasPrefix("21:40.. ^"))
    let id = String(started.line.split(separator: "^").last ?? "")
    let path = "trackers/focus/2026-12.\(try device(folders)).md"
    #expect(try folders.text(path).hasSuffix("## 2026-12-20 Sun\n\n- \(started.line)\n"))
    let running = try #require(try await focus(library).running)
    #expect(running.id == id && running.started == Self.at("2026-12-20", 21, 40))
    #expect(running.staleAfter == 16 * 3600 && running.elapsed(at: clock.read()) == 30)
    #expect(try await focus(library).actions.map(\.id) == ["stop"])
    // A second start while one runs is not offered.
    await #expect(throws: LibraryError.notFound("start")) {
      try await library.perform(action: "start", tracker: "focus")
    }

    clock.set(Self.at("2026-12-20", 22, 45, 10))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line == "21:40..22:45 updated=2026-12-20T21:45:10.000Z ^\(id)")
    #expect(stopped.day == "2026-12-20")
    #expect(try folders.text(path).hasSuffix("## 2026-12-20 Sun\n\n- \(stopped.line)\n"))
    let after = try await focus(library)
    #expect(after.running == nil && after.actions.map(\.id) == ["start"])
    #expect(after.today?.number == 3900)
    await #expect(throws: LibraryError.notFound("stop")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
  }

  @Test func aStopInTheSameMinuteWritesItsSeconds() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 21, 40, 5))
    let library = try library(folders, clock)
    try tracker(folders, "focus")
    _ = try await library.perform(action: "start", tracker: "focus")
    clock.set(Self.at("2026-12-20", 21, 40, 50))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line.hasPrefix("21:40..21:40:50 updated="))
    #expect(try await focus(library).today?.number == 50)
  }

  @Test func aSessionFiledByItsStartKeepsItsPlaceAndDatesALateEnd() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 22, 0))
    let library = try library(folders, clock)
    try tracker(folders, "focus")
    _ = try await library.perform(action: "start", tracker: "focus")
    // Past midnight but before the 04:00 rollover: still the day it sits under.
    clock.set(Self.at("2026-12-21", 1, 0))
    let early = try await library.perform(action: "stop", tracker: "focus")
    #expect(early.line.hasPrefix("22:00..01:00 ") && early.day == "2026-12-20")

    clock.set(Self.at("2026-12-21", 22, 0))
    _ = try await library.perform(action: "start", tracker: "focus")
    clock.set(Self.at("2026-12-22", 6, 30))
    let late = try await library.perform(action: "stop", tracker: "focus")
    #expect(late.line.hasPrefix("22:00..2026-12-22T06:30 ") && late.day == "2026-12-21")
    let text = try folders.text("trackers/focus/2026-12.\(try device(folders)).md")
    #expect(text.contains("## 2026-12-21 Mon\n\n- \(late.line)\n"))
    #expect(!text.contains("## 2026-12-22"))
  }

  @Test func aSessionFiledByItsEndMovesToTheStopsDay() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 23, 40))
    let library = try library(folders, clock)
    try tracker(folders, "focus", "day: {attribute_to: end}\n")
    let started = try await library.perform(action: "start", tracker: "focus")
    let id = String(started.line.split(separator: "^").last ?? "")
    let path = "trackers/focus/2026-12.\(try device(folders)).md"
    clock.set(Self.at("2026-12-21", 7, 5, 12))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line == "2026-12-20T23:40..07:05 updated=2026-12-21T06:05:12.000Z ^\(id)")
    #expect(stopped.day == "2026-12-21")
    let text = try folders.text(path)
    // The heading it left stays; the line is under the stop's day, once.
    #expect(
      text.hasSuffix("## 2026-12-20 Sun\n\n## 2026-12-21 Mon\n\n- \(stopped.line)\n"), "\(text)")
    #expect(text.components(separatedBy: id).count == 2)
    let after = try await focus(library)
    #expect(after.running == nil && after.today?.number == 7 * 3600 + 25 * 60)
  }

  @Test func aSessionStoppedInTheNextMonthMovesWithItsBlockToThatMonthsLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-31", 23, 0))
    let library = try library(folders, clock)
    try tracker(folders, "focus", "day: {attribute_to: end}\n")
    let started = try await library.perform(action: "start", tracker: "focus")
    let id = String(started.line.split(separator: "^").last ?? "")
    let device = try device(folders)
    let december = "trackers/focus/2026-12.\(device).md"
    // A row block and a later entry written by hand under the running line.
    let block = "  ```yaml\n  text: a note too long for the line\n  ```\n"
    let url = folders.data.appending(path: december)
    let held = try folders.text(december).replacing(
      "- \(started.line)\n", with: "- \(started.line)\n" + block)
    try Data(held.utf8).write(to: url)

    clock.set(Self.at("2027-01-01", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(
      stopped.line.hasPrefix("2026-12-31T23:00..07:00 updated=") && stopped.day == "2027-01-01")
    let january = try folders.text("trackers/focus/2027-01.\(device).md")
    #expect(january.contains("period: \"2027-01\"\ndevice: \(device)\ntz: Europe/Belgrade\n"))
    #expect(january.hasSuffix("## 2027-01-01 Fri\n\n- \(stopped.line)\n" + block))
    let left = try folders.text(december)
    #expect(!left.contains(id) && !left.contains("```"))
    #expect(left.hasSuffix("## 2026-12-31 Thu\n\n"))
    #expect(try await focus(library).today?.number == 8 * 3600)
  }

  @Test func aDeclaredStartWritesItsPartsAndGivesWayToStop() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 9, 15))
    let library = try library(folders, clock)
    try tracker(
      folders, "focus",
      """
      actions:
        - {id: go, label: Go, start: true, tags: [deep]}
        - {id: short, label: Short, start: {max: "25m"}}

      """)
    let problems = await library.snapshot().problems
    #expect(problems.isEmpty, "\(problems)")
    let before = try await focus(library).actions
    #expect(before.map(\.id) == ["go", "short"] && before.map(\.oneTap) == [true, false])
    #expect(before.map(\.timer) == [.start, .start])
    let started = try await library.perform(action: "go", tracker: "focus")
    #expect(started.line.hasPrefix("09:15.. #deep ^"))
    let running = try await focus(library)
    #expect(
      running.actions.map(\.id) == ["stop"] && running.running?.elapsed(at: clock.read()) == 0)
    clock.set(Self.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    // The line as written keeps its order: the stamp goes after its tag.
    #expect(stopped.line.hasPrefix("09:15..10:00 #deep updated=2026-12-20T09:00:00.000Z ^"))
  }

  @Test func anotherDevicesTimerIsThatDevicesToStop() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 10, 0))
    let library = try library(folders, clock)
    try tracker(folders, "focus")
    _ = try await library.log(tracker: "focus", line: "08:00..09:00")
    let other = folders.data.appending(path: "trackers/focus/2026-12.mac-other.md")
    try Data(
      """
      ---
      unicord: 1
      type: log
      tracker: "00000000-0000-4000-8000-0000000000a1"
      period: "2026-12"
      device: mac-other
      tz: Europe/Belgrade
      rollover: "04:00"
      ---
      ## 2026-12-20 Sun

      - 09:30.. ^01m9w80x1gc32nj3vjxvs95yam

      """.utf8
    ).write(to: other)
    let focus = try await focus(library)
    #expect(focus.running == nil && focus.actions.map(\.id) == ["start"])
    await #expect(throws: LibraryError.notFound("stop")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
  }

  @Test func timersMaxOpenHoursIsHonoured() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(Self.at("2026-12-20", 8, 0))
    let library = try library(folders, clock)
    try tracker(folders, "focus")
    try FolderLibraryWriteTests().tracker(
      folders, "long", id: "00000000-0000-4000-8000-0000000000a2", "timing: session\n")
    try Data(
      """
      timers:
        max_open_hours: 2
      trackers:
        long:
          timers:
            max_open_hours: 48

      """.utf8
    ).write(to: folders.data.appending(path: "unicord.yaml"))
    _ = try await library.perform(action: "start", tracker: "focus")
    _ = try await library.perform(action: "start", tracker: "long")
    clock.set(Self.at("2026-12-20", 11, 0))
    let trackers = await library.snapshot().trackers
    let focus = try #require(trackers.first { $0.slug == "focus" }?.running)
    let long = try #require(trackers.first { $0.slug == "long" }?.running)
    #expect(focus.staleAfter == 2 * 3600 && focus.stale(at: clock.read()))
    #expect(!focus.stale(at: Self.at("2026-12-20", 10, 0)))
    #expect(long.staleAfter == 48 * 3600 && !long.stale(at: clock.read()))
  }
}
