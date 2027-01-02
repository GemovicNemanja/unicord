import Foundation
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// The edges of starting and stopping a session (`spec/format/edits.md`, Sessions): row blocks
/// whose fences are not what they seem, a log in another clock, line ends, pauses and `dur=`, a
/// second open span, and the logs a move refuses to write.
@Suite struct SessionStopEdgeTests {
  static let id = SessionStopTests.id
  static let other = "01m9w80x1gc32nj3vjxvs95yan"
  let stops = SessionStopTests()
  let timers = SessionTimerTests()

  /// A literal text holding three backticks deeper than its fence.
  static let literal = "  ```yaml\n  text: |\n    ```\n    more\n  ```\n"

  @Test(arguments: [
    ("2026-12-20", "2026-12-21", "Sun", "Mon"), ("2026-12-31", "2027-01-01", "Thu", "Fri"),
  ])
  func aBlockHoldingBackticksDeeperMovesWhole(
    day: String, next: String, weekday: String, nextWeekday: String
  )
    async throws
  {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at(day, 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## \(day) \(weekday)\n\n- 21:00.. ^\(Self.id)\n" + Self.literal + "- 21:30 // after\n")
    clock.set(SessionTimerTests.at(next, 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.day == next)
    let target = next.hasPrefix("2027") ? "trackers/focus/2027-01.\(device).md" : path
    #expect(
      try folders.text(target).hasSuffix(
        "## \(next) \(nextWeekday)\n\n- \(stopped.line)\n" + Self.literal))
    let left = try folders.text(path)
    #expect(left.contains("## \(day) \(weekday)\n\n- 21:30 // after\n"))
    // Moved, not copied: in its own log the id is left only at its new place.
    #expect(left.components(separatedBy: Self.id).count == (target == path ? 2 : 1))
  }

  @Test(arguments: [("2026-12-20", "2026-12-21"), ("2026-12-30", "2027-01-01")])
  func aBlockThatNeverClosesTakesNeitherTheNextHeadingNorItsEntries(day: String, stop: String)
    async throws
  {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at(day, 22, 0))
    let weekday = day == "2026-12-20" ? "Sun" : "Wed"
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: """
        ## \(day) \(weekday)

        - 21:00.. ^\(Self.id)
          ```yaml
          text: open

        ## 2026-12-31 Thu

        - 09:00 ^\(Self.other)
          ```yaml
          text: b
          ```

        """)
    let before = try folders.text(path)
    clock.set(SessionTimerTests.at(stop, 7, 0))
    await #expect(throws: LibraryError.validationFailed("\(path): \(StopRefusal.block)")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
    #expect(try folders.text(path) == before)
    #expect(
      !FileManager.default.fileExists(
        atPath: folders.data.appending(path: "trackers/focus/2027-01.\(device).md").path))
  }

  @Test func aBlockThatNeverClosesStopsInPlace() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let body = "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n  ```yaml\n  text: open\n"
    let (library, path, _) = try await stops.setUp(folders, clock, body: body)
    let before = try folders.text(path)
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line == "09:00..10:00 updated=2026-12-20T09:00:00.000Z ^\(Self.id)")
    #expect(
      try folders.text(path) == before.replacing("- 09:00.. ^\(Self.id)", with: "- \(stopped.line)")
    )
  }

  @Test func anInPlaceStopKeepsTheLineEndsOfACRLFLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, _) = try await stops.setUp(
      folders, clock, body: "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n- 09:30 // after\n",
      lineEnd: "\r\n")
    let before = try folders.text(path)
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    let after = try folders.text(path)
    #expect(after == before.replacing("- 09:00.. ^\(Self.id)", with: "- \(stopped.line)"))
    #expect(!after.replacing("\r\n", with: "").contains("\n"))
  }

  @Test func aStopEndsAnOpenPauseAndRefusesADurationOfItsOwn() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, _) = try await stops.setUp(
      folders, clock,
      body: "## 2026-12-20 Sun\n\n- 09:00.. pause=09:10..09:20,09:41.. ^\(Self.id)\n")
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line.hasPrefix("09:00..10:00 pause=09:10..09:20,09:41..10:00 updated="))
    // A dur= beside both ends would contradict them.
    let text = try folders.text(path).replacing(stopped.line, with: "09:00.. dur=1h ^\(Self.id)")
    try Data(text.utf8).write(to: folders.data.appending(path: path))
    await #expect(throws: LibraryError.validationFailed("\(path): \(StopRefusal.duration)")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
    #expect(try folders.text(path) == text)
  }

  @Test func aStopIsRefusedForAnErrorTheRunningLineDidNotHave() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    // A line just inside the longest a line may be, which its end and updated= take past it.
    let note = String(repeating: "\u{1D538}", count: 1000)
    let (library, path, _) = try await stops.setUp(
      folders, clock,
      body: "## 2026-12-20 Sun\n\n- 09:00.. src=import-from-elsewhere // \(note) ^\(Self.id)\n")
    #expect(try await timers.focus(library).running != nil)
    let before = try folders.text(path)
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    await #expect(throws: LibraryError.validationFailed("trackers/focus.md: line_too_long")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
    #expect(try folders.text(path) == before)
  }

  @Test func aStartIsWrittenInTheClockOfItsLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    // Another zone: this Mac's clock, with its offset.
    let (library, path, _) = try await stops.setUp(
      folders, clock, tz: "America/New_York", body: "## 2026-12-20 Sun\n")
    let started = try await library.perform(action: "start", tracker: "focus")
    #expect(started.line.hasPrefix("09:00+01:00.. ^"))
    #expect(try folders.text(path).contains("- \(started.line)\n"))
    // Another rollover: 09:00 comes before it, so alone it would be the next date's.
    let later = try Folders()
    defer { later.remove() }
    let (again, _, _) = try await stops.setUp(
      later, clock, header: "rollover: \"10:00\"\n", body: "## 2026-12-20 Sun\n")
    let dated = try await again.perform(action: "start", tracker: "focus")
    #expect(dated.line.hasPrefix("2026-12-20T09:00.. ^"))
  }

  @Test func aLoggedOpenSpanIsRefusedWhileATimerRuns() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, body: "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n")
    let before = try folders.text(path)
    for line in ["10:00..", "10:00.. #deep"] {
      guard
        case .refused(.validationFailed(let detail), _) = await library.record(
          tracker: "focus", line: line)
      else {
        Issue.record("\(line) was written beside a running timer")
        continue
      }
      // Told by the tracker's file, never by the log, whose name holds the device's.
      #expect(detail == "trackers/focus.md: \(StopRefusal.running)")
      #expect(!detail.contains(device))
    }
    #expect(try folders.text(path) == before)
    // A closed span is written as ever.
    _ = try await library.log(tracker: "focus", line: "07:00..08:00")
  }

  @Test func exclusiveFalseIsNotExclusive() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try timers.library(folders, TestClock(SessionTimerTests.at("2026-12-20", 9, 0)))
    try timers.tracker(folders, "focus", "exclusive: false\n")
    #expect(try await timers.focus(library).actions.map(\.oneTap) == [true])
  }

  @Test func aMoveWritesNoLogItsTrackerCannotTrust() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, _, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    var (_, tracker, _) = try stops.session(library, at: clock.read())
    let day = try #require(Day("2027-01-01"))
    let path = "trackers/focus/2027-01.\(device).md"
    func log() throws(LibraryError) -> String {
      try library.batch { (write) throws(StoreError) -> String in
        try library.log(
          for: day, of: tracker, trackerID: "00000000-0000-4000-8000-0000000000a1",
          device: device, write: write
        ).path
      }
    }
    #expect(try log() == path)
    // This device's log of the month, with an identity in question.
    tracker.logs = [LogFile(path: path, device: device, period: "2027-01", writable: false)]
    #expect(throws: LibraryError.validationFailed("\(path): log_identity_mismatch")) { try log() }
    // A file where the new log would go that does not read as a log.
    tracker.logs = [LogFile(path: path, device: nil, period: nil, writable: false)]
    #expect(throws: LibraryError.validationFailed("\(path): log_header_invalid")) { try log() }
  }
}
