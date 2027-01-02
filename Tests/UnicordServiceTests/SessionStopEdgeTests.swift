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

  /// A fence of another kind under the line, which is not its row block (`entries.md`, Rows).
  static let foreign = "  ```json\n  {}\n  ```\n"

  @Test func aFenceOfAnotherKindStaysWhenItsLineMoves() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n" + Self.foreign)
    let before = try folders.text(path)
    // On its own day the line is rewritten and the fence left as it is.
    clock.set(SessionTimerTests.at("2026-12-31", 23, 0))
    let today = try await library.perform(action: "stop", tracker: "focus")
    #expect(today.stayed == nil)
    #expect(
      try folders.text(path) == before.replacing("- 21:00.. ^\(Self.id)", with: "- \(today.line)"))
    // On a later day the line moves and the fence, not its, stays where it was.
    try Data(before.utf8).write(to: folders.data.appending(path: path))
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    let later = try await library.perform(action: "stop", tracker: "focus")
    #expect(later.day == "2027-01-01" && later.warnings.isEmpty)
    #expect(later.stayed == nil)
    #expect(
      try folders.text("trackers/focus/2027-01.\(device).md").hasSuffix("- \(later.line)\n"))
    #expect(try folders.text(path).hasSuffix("## 2026-12-31 Thu\n\n" + Self.foreign))
  }

  @Test func aMoveRefusedBeforeAnythingIsRemovedStopsOnTheStartDay() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    let january = "trackers/focus/2027-01.\(device).md"
    let url = folders.data.appending(path: january)
    func header(_ tz: String, _ body: String) -> String {
      "---\nunicord: 1\ntype: log\ntracker: \"00000000-0000-4000-8000-0000000000a1\"\n"
        + "period: \"2027-01\"\ndevice: \(device)\ntz: \(tz)\n---\n" + body
    }
    let before = try folders.text(path)
    // The lookup refuses the target log; then its write refuses its header; then the new line
    // would land inside a comment left open, where it would not read.
    var (session, tracker, view) = try stops.session(library, at: clock.read())
    tracker.logs.append(LogFile(path: january, device: device, period: "2027-01", writable: false))
    let cases: [(TrackerFile, String?, String)] = [
      (tracker, nil, "log_identity_mismatch"),
      (
        try stops.session(library, at: clock.read()).1, header("Nowhere/Else", ""),
        "log_header_invalid"
      ),
      (
        try stops.session(library, at: clock.read()).1,
        header("Europe/Belgrade", "## 2027-01-01 Fri\n\n<!-- open\n"), "entry_invalid"
      ),
    ]
    for (file, text, code) in cases {
      try Data(before.utf8).write(to: folders.data.appending(path: path))
      if let text { try Data(text.utf8).write(to: url) }
      (session, _, view) = try stops.session(library, at: clock.read())
      let stopped = try library.stop(
        session, of: file, view: view, device: device,
        now: SessionTimerTests.at("2027-01-01", 7, 0))
      #expect(stopped.day == "2026-12-31" && stopped.warnings.map(\.code) == [code])
      #expect(stopped.stayed?.code == "validation_failed")
      #expect(try folders.text(path).hasSuffix("- \(stopped.line)\n"))
      if let text { #expect(try folders.text(january) == text) }
    }
  }

  @Test func aLineIsNeverLoggedWhereItWouldNotRead() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, _) = try await stops.setUp(
      folders, clock, body: "## 2026-12-20 Sun\n\n<!-- open\n")
    let before = try folders.text(path)
    await #expect(throws: LibraryError.validationFailed("\(path): entry_invalid")) {
      try await library.log(tracker: "focus", line: "07:00..08:00")
    }
    #expect(try folders.text(path) == before)
  }

  @Test func aLineWithoutAnIdWhoseTargetLogIsRefusedStopsInPlace() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. #late\n")
    var (session, tracker, view) = try stops.session(library, at: clock.read())
    let january = "trackers/focus/2027-01.\(device).md"
    tracker.logs.append(LogFile(path: january, device: device, period: "2027-01", writable: false))
    let stopped = try library.stop(
      session, of: tracker, view: view, device: device,
      now: SessionTimerTests.at("2027-01-01", 7, 0))
    // The lookup's own reason is told.
    #expect(
      stopped.day == "2026-12-31" && stopped.warnings.map(\.code) == ["log_identity_mismatch"])
    #expect(try folders.text(path).hasSuffix("- \(stopped.line)\n"))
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

  @Test func aStopEndsAnOpenPauseNeverBeforeItsStart() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, _) = try await stops.setUp(
      folders, clock,
      body: "## 2026-12-20 Sun\n\n- 09:00.. pause=09:10..09:20,09:41.. ^\(Self.id)\n")
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line.hasPrefix("09:00..10:00 pause=09:10..09:20,09:41..10:00 updated="))
    // A pause started inside the stop's minute, after the end written to the minute.
    let text = try folders.text(path).replacing(
      stopped.line, with: "09:00.. pause=10:00:30.. ^\(Self.id)")
    try Data(text.utf8).write(to: folders.data.appending(path: path))
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0, 50))
    let clamped = try await library.perform(action: "stop", tracker: "focus")
    #expect(clamped.line.hasPrefix("09:00..10:00 pause=10:00:30..10:00:30 updated="))
    let boundary = DayBoundary(
      zone: try #require(Zone(identifier: "Europe/Belgrade")),
      rollover: try #require(ClockTime("04:00")))
    // A pause left running overnight ends at the stop.
    let overnight = try EntryLine.parse("10:00.. pause=11:30..")
    #expect(
      FolderLibrary.pauseEnd(overnight, ended: SessionTimerTests.at("2026-12-21", 7, 0), boundary)
        == "07:00")
    // A pause across midnight is not clamped.
    let night = try EntryLine.parse("22:00.. pause=23:50..")
    #expect(
      FolderLibrary.pauseEnd(night, ended: SessionTimerTests.at("2026-12-21", 0, 10), boundary)
        == "00:10")
  }

  @Test func aSessionWithADurationOfItsOwnIsFinished() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, _, _) = try await stops.setUp(
      folders, clock, body: "## 2026-12-20 Sun\n\n- 09:00.. dur=1h ^\(Self.id)\n")
    // `dur=` gives the length of a session with one end (`entries.md`, Time): nothing runs.
    #expect(try await timers.focus(library).running == nil)
    #expect(try await timers.focus(library).actions.map(\.timer) == [.start])
    clock.set(SessionTimerTests.at("2026-12-20", 11, 0))
    let started = try await library.perform(action: "start", tracker: "focus")
    #expect(started.line.hasPrefix("11:00.. ^"))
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
    // 08:00 UTC comes before 04:00 in New York, the log's day start, so it takes its date too.
    #expect(started.line.hasPrefix("2026-12-20T09:00+01:00.. ^"))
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

  @Test func aTimerInLastMonthsLogBlocksAnOpenSpanThisMonth() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, _, _) = try await stops.setUp(
      folders, clock, body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    clock.set(SessionTimerTests.at("2027-01-01", 9, 0))
    guard
      case .refused(.validationFailed(let detail), _) = await library.record(
        tracker: "focus", line: "09:00..")
    else {
      Issue.record("an open span was written beside December's running timer")
      return
    }
    #expect(detail == "trackers/focus.md: \(StopRefusal.running)")
  }

  @Test func aStartIsRefusedForATimerInAnotherLogOfThisDevice() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, _, device) = try await stops.setUp(
      folders, clock, body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    clock.set(SessionTimerTests.at("2027-01-01", 9, 0))
    let outcome = library.write(try EntryLine.parse("09:00.."), to: "focus", starting: true)
    guard case .refused(.validationFailed(let detail), _) = outcome else {
      Issue.record("a start was written beside December's running timer")
      return
    }
    #expect(detail == "trackers/focus.md: \(StopRefusal.running)")
    #expect(
      !FileManager.default.fileExists(
        atPath: folders.data.appending(path: "trackers/focus/2027-01.\(device).md").path))
  }

  @Test func aStopWhoseTargetStorageFailsStopsOnTheStartDay() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    // The target log's path is a folder, which no write can replace.
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "trackers/focus/2027-01.\(device).md"),
      withIntermediateDirectories: true)
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    // The disk's refusal is the stop's `stayed` error, never a format diagnostic.
    #expect(stopped.day == "2026-12-31" && stopped.warnings.isEmpty)
    #expect(stopped.stayed?.code == "storage_failed")
    #expect(try folders.text(path).hasSuffix("- \(stopped.line)\n"))
  }

  @Test func aMoveWithinALogThatWouldNotReadBackStopsOnTheStartDay() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-30", 22, 0))
    let (library, path, _) = try await stops.setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-30 Wed\n\n- 21:00.. ^\(Self.id)\n\n## 2026-12-31 Thu\n\n<!-- open\n")
    let before = try folders.text(path)
    clock.set(SessionTimerTests.at("2026-12-31", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.day == "2026-12-30" && stopped.warnings.map(\.code) == ["entry_invalid"])
    #expect(
      try folders.text(path)
        == before.replacing("- 21:00.. ^\(Self.id)", with: "- \(stopped.line)"))
  }

  @Test func onlyFormatCodesBecomeAStopsWarnings() {
    #expect(StopRefusal.code(StopRefusal.gone) == nil)
    #expect(StopRefusal.code(StopRefusal.tracker) == "log_tracker_unknown")
    #expect(StopRefusal.code("log_header_invalid") == "log_header_invalid")
    #expect(StopRefusal.code("entry_changed") == nil)
    #expect(StopRefusal.code("storage_failed") == nil)
    #expect(StopRefusal.code("some reason in words") == nil)
  }

  /// A running line with a row block, an entry directly over it and a block of no entry directly
  /// under its block: taking it out would hand that block to the entry above.
  static func overOrphan(_ day: String) -> String {
    "## \(day)\n\n- 19:00..20:00 ^\(other)\n- 21:00.. ^\(id)\n  ```yaml\n  text: kept\n  ```\n"
      + "  ```yaml\n  text: orphan\n  ```\n"
  }

  @Test func aMoveThatWouldHandOverAnOrphanStopsOnTheStartDay() async throws {
    // Across logs, and within one log.
    for (start, stop, stopHour) in [
      ("2026-12-31 Thu", "2027-01-01", 7), ("2026-12-30 Wed", "2026-12-31", 7),
    ] {
      let folders = try Folders()
      defer { folders.remove() }
      let day = String(start.prefix(10))
      let clock = TestClock(SessionTimerTests.at(day, 22, 0))
      let (library, path, device) = try await stops.setUp(
        folders, clock, keys: "day: {attribute_to: end}\n", body: Self.overOrphan(start))
      let before = try folders.text(path)
      clock.set(SessionTimerTests.at(stop, stopHour, 0))
      let stopped = try await library.perform(action: "stop", tracker: "focus")
      #expect(stopped.day == day && stopped.warnings.map(\.code) == ["block_orphan"])
      #expect(stopped.stayed == .validationFailed("\(path): block_orphan"))
      #expect(
        try folders.text(path)
          == before.replacing("- 21:00.. ^\(Self.id)", with: "- \(stopped.line)"))
      #expect(
        !FileManager.default.fileExists(
          atPath: folders.data.appending(path: "trackers/focus/2027-01.\(device).md").path))
    }
  }

  @Test func aRemovalThatWouldHandOverAnOrphanLeavesADuplicate() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let owned = "- 21:00.. ^\(Self.id)\n  ```yaml\n  text: kept\n  ```\n"
    let (library, path, _) = try await stops.setUp(
      folders, clock, body: "## 2026-12-31 Thu\n\n- 19:00..20:00 ^\(Self.other)\n" + owned)
    let (session, tracker, _) = try stops.session(library, at: clock.read())
    let trackerID = try #require(tracker.id)
    let url = folders.data.appending(path: path)
    let moved = try FolderLibrary.locate(
      session, in: Array(try Data(contentsOf: url)), trackerID: trackerID,
      rollover: tracker.rollover)
    // After the move's first write, an orphan block appears under the old line's block.
    let text = try folders.text(path) + "  ```yaml\n  text: orphan\n  ```\n"
    try Data(text.utf8).write(to: url)
    let warnings = try library.batch { (write) throws(StoreError) -> [EntryDiagnostic] in
      FolderLibrary.remove(
        moved, block: Array("  ```yaml\n  text: kept\n  ```\n".utf8), of: session,
        trackerID: trackerID, rollover: tracker.rollover, write)
    }
    #expect(warnings.map(\.code) == ["entry_duplicate_id", "block_orphan"])
    #expect(try folders.text(path) == text)
  }

  @Test func aTimerCountedNowhereBlocksNoStart() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, _, device) = try await stops.setUp(
      folders, clock, body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    func log(_ period: String, header: String, _ body: String) throws {
      let text =
        "---\nunicord: 1\ntype: log\ntracker: \"00000000-0000-4000-8000-0000000000a1\"\n"
        + "period: \"\(header)\"\ndevice: \(device)\ntz: Europe/Belgrade\n---\n" + body
      try Data(text.utf8).write(
        to: folders.data.appending(path: "trackers/focus/\(period).\(device).md"))
    }
    // A copy left running by a removal that failed, whose id is counted at its new, later place.
    try log(
      "2027-01", header: "2027-01",
      "## 2027-01-01 Fri\n\n- 2026-12-31T21:00..07:00 updated=2027-01-01T06:00:00.000Z ^\(Self.id)\n"
    )
    clock.set(SessionTimerTests.at("2027-01-01", 9, 0))
    #expect(try await timers.focus(library).running == nil)
    #expect(try await timers.focus(library).actions.map(\.timer) == [.start])
    _ = try await library.perform(action: "start", tracker: "focus")
  }

  @Test func aTimerInALogNeverWrittenIsNotThisDevicesToStop() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await stops.setUp(
      folders, clock, body: "## 2026-12-31 Thu\n\n- 21:00.. ^\(Self.id)\n")
    var (_, tracker, _) = try stops.session(library, at: clock.read())
    #expect(tracker.running(on: device)?.path == path)
    // As a log whose name and header disagree is read: never written, so never stopped and
    // never in a start's way, which reads the same running set under the lock.
    tracker.logs = tracker.logs.map {
      LogFile(path: $0.path, device: $0.device, period: $0.period, writable: false)
    }
    #expect(tracker.running(on: device) == nil)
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
