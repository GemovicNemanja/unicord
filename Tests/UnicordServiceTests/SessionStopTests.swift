import Foundation
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// How a stop writes a running session's line and where (`spec/format/edits.md`, Sessions): the
/// line as written, the stop-day rule across logs, line ends and periods, an `exclusive` tracker,
/// a line without an id, and every refusal.
@Suite struct SessionStopTests {
  static let id = "01m9w80x1gc32nj3vjxvs95yam"
  let timers = SessionTimerTests()

  /// A library over `folders` with a session tracker `focus`, this device minted by one entry
  /// logged, and `log` its own log of December written as `body` under a header with `header`.
  func setUp(
    _ folders: Folders, _ clock: TestClock, zone: String = "Europe/Belgrade", keys: String = "",
    header: String = "rollover: \"04:00\"\n", tz: String = "Europe/Belgrade",
    period: String = "2026-12", body: String, lineEnd: String = "\n"
  ) async throws -> (library: FolderLibrary, path: String, device: String) {
    let library = try timers.library(folders, clock, zone: zone)
    try timers.tracker(folders, "focus", keys)
    let logged = try await library.log(tracker: "focus", line: "01:00..01:30")
    let device = try timers.device(folders)
    let path = "trackers/focus/\(period).\(device).md"
    #expect(logged.day.hasPrefix(period))
    let text = """
      ---
      unicord: 1
      type: log
      tracker: "00000000-0000-4000-8000-0000000000a1"
      period: "\(period)"
      device: \(device)
      tz: \(tz)
      \(header)---
      \(body)
      """
    try Data(text.replacing("\n", with: lineEnd).utf8).write(
      to: folders.data.appending(path: path))
    return (library, path, device)
  }

  /// The running session the library reads for `focus`, with the view it was read in.
  func session(_ library: FolderLibrary, at now: Int) throws -> (
    OpenSession, TrackerFile, FolderView
  ) {
    let device = FolderLibrary.device(in: library.local)
    let view = library.read(now: now, logsOf: device ?? "")
    let tracker = try #require(view.tracker(named: "focus"))
    return (try #require(tracker.running(on: device)), tracker, view)
  }

  @Test func aStopKeepsTheLineAsWrittenAndStopsALineWithAProblem() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, path, _) = try await setUp(
      folders, clock,
      body: """
        ## 2026-12-20 Sun

        - 09:00..  #deep  conf=sure  updated=2026-12-20T08:00:00.000Z ed=hand  //  as  written  ^\(Self.id)

        """)
    // `conf=sure` is not of its form: an error that leaves out the token alone.
    let (session, tracker, view) = try session(library, at: clock.read())
    let problems = EntryBind.bind(
      session.entry, tracker: tracker.frontmatter, registry: view.registry, day: "2026-12-20"
    ).problems
    #expect(problems.filter(FolderLibrary.refuses).map(\.code) == ["field_type"])
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    // Only the time and the change tokens change; the menu made the line, so `ed=` goes.
    let line =
      "09:00..10:00  #deep  conf=sure  updated=2026-12-20T09:00:00.000Z  //  as  written  ^\(Self.id)"
    #expect(stopped.line == line)
    #expect(try folders.text(path).contains("\n- \(line)\n"))
  }

  @Test func aLineIsRestampedPartByPart() throws {
    let stamp = "2026-12-20T09:00:00.000Z"
    func restamped(_ content: String, start: String? = nil, editor: String? = nil) throws
      -> String
    {
      try FolderLibrary.restamped(
        content, start: start, end: "10:00", pauseEnd: "10:00", updated: stamp, editor: editor)
    }
    #expect(try restamped("09:00.. ^\(Self.id)") == "09:00..10:00 updated=\(stamp) ^\(Self.id)")
    #expect(
      try restamped("[x] 09:00.. by=hand // a note", editor: "menu")
        == "[x] 09:00..10:00 by=hand updated=\(stamp) ed=menu // a note")
    #expect(
      try restamped("09:00.. ed=hand updated=x note=\"a // b\"", editor: "menu")
        == "09:00..10:00 ed=menu updated=\(stamp) note=\"a // b\"")
    #expect(try restamped("09:00..   ") == "09:00..10:00 updated=\(stamp)   ")
    #expect(throws: EntryLineError.self) { try restamped("09:00.. \"open") }
    // The start stays as written unless it is given; an open last pause ends with the session.
    #expect(try restamped("9:00:00.. x") == "9:00:00..10:00 x updated=\(stamp)")
    #expect(
      try restamped("09:00.. pause=09:10..09:20,09:41..", start: "2026-12-19T09:00")
        == "2026-12-19T09:00..10:00 pause=09:10..09:20,09:41..10:00 updated=\(stamp)")
    #expect(
      try restamped("09:00.. pause=09:10..09:20")
        == "09:00..10:00 pause=09:10..09:20 updated=\(stamp)")
    // Only a running time is restamped.
    #expect(throws: EntryLineError.timeInvalid) { try restamped("09:00..09:30 x") }
  }

  @Test func aStartOnAnExclusiveTrackerIsNotOneTap() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let library = try timers.library(folders, clock)
    try timers.tracker(folders, "focus", "exclusive: work\n")
    #expect(
      try await timers.focus(library).actions == [
        ActionSummary(id: "start", label: "Start", oneTap: false, timer: .start)
      ])
    await #expect(throws: LibraryError.invalidArguments("start")) {
      try await library.perform(action: "start", tracker: "focus")
    }
    try timers.tracker(
      folders, "focus", "exclusive: true\nactions:\n  - {id: go, label: Go, start: true}\n")
    #expect(try await timers.focus(library).actions.map(\.oneTap) == [false])
    try timers.tracker(
      folders, "focus", "exclusive: false\nactions:\n  - {id: go, label: Go, start: true}\n")
    #expect(try await timers.focus(library).actions.map(\.oneTap) == [true])
  }

  @Test func aStartUnderTheLockFindsATimerAlreadyRunning() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let library = try timers.library(folders, clock)
    try timers.tracker(folders, "focus")
    _ = try await library.perform(action: "start", tracker: "focus")
    let path = "trackers/focus/2026-12.\(try timers.device(folders)).md"
    let before = try folders.text(path)
    // What a second start finds once it holds the lock, whatever it read before.
    guard
      case .refused(.validationFailed(let detail), _) = library.write(
        EntryLine(), to: "focus", starting: true)
    else {
      Issue.record("a second start was written")
      return
    }
    #expect(detail.contains(StopRefusal.running))
    #expect(try folders.text(path) == before)
  }

  @Test func theTimersStopTakesTheIdStopOverADeclaredOne() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let library = try timers.library(folders, clock)
    try timers.tracker(
      folders, "focus",
      "actions:\n  - {id: go, label: Go, start: true}\n  - {id: stop, label: Halt, note: halt}\n")
    #expect(try await timers.focus(library).actions.map(\.timer) == [.start, nil])
    _ = try await library.perform(action: "go", tracker: "focus")
    #expect(
      try await timers.focus(library).actions == [
        ActionSummary(id: "stop", label: "Stop", oneTap: true, timer: .stop)
      ])
    clock.set(SessionTimerTests.at("2026-12-20", 9, 30))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line.hasPrefix("09:00..09:30 updated="))
  }

  @Test func aLineWithoutAnIdMovesWithinItsLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 22, 0))
    let (library, path, _) = try await setUp(
      folders, clock, keys: "day: {attribute_to: end}\n", header: "",
      body: """
        ## 2026-12-20 Sun

        - 21:00.. #late

        """)
    let started = SessionTimerTests.at("2026-12-20", 21, 0)
    let running = try #require(try await timers.focus(library).running)
    // Named by its tracker and start, never by its log, whose name holds the device's.
    #expect(running.id == "focus@\(started)" && running.started == started)
    clock.set(SessionTimerTests.at("2026-12-21", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    // One replace moves it, so no duplicate can be left; the hand wrote it, so the menu is its
    // editor.
    #expect(
      stopped.line
        == "2026-12-20T21:00..07:00 #late updated=2026-12-21T06:00:00.000Z ed=menu")
    #expect(stopped.day == "2026-12-21" && stopped.warnings.isEmpty)
    #expect(
      try folders.text(path).hasSuffix(
        "## 2026-12-20 Sun\n\n## 2026-12-21 Mon\n\n- \(stopped.line)\n"))
  }

  @Test func aLineWithoutAnIdStopsWhereItIsAcrossLogsAndSaysSo() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 22, 0))
    let (library, path, device) = try await setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: "## 2026-12-31 Thu\n\n- 21:00.. #late\n")
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(
      stopped.line
        == "21:00..2027-01-01T07:00 #late updated=2027-01-01T06:00:00.000Z ed=menu")
    #expect(stopped.day == "2026-12-31" && stopped.warnings.map(\.code) == ["entry_id_missing"])
    #expect(stopped.stayed?.code == "validation_failed")
    #expect(try folders.text(path).hasSuffix("## 2026-12-31 Thu\n\n- \(stopped.line)\n"))
    #expect(
      !FileManager.default.fileExists(
        atPath: folders.data.appending(path: "trackers/focus/2027-01.\(device).md").path))
  }

  @Test func aLogWithoutARolloverMovesItsSessionByTheTrackers() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 23, 0))
    let (library, path, _) = try await setUp(
      folders, clock, keys: "day: {attribute_to: end}\n", header: "",
      body: """
        ## 2026-12-20 Sun

        - 23:00.. ^\(Self.id)

        """)
    clock.set(SessionTimerTests.at("2026-12-21", 3, 0))
    let early = try await library.perform(action: "stop", tracker: "focus")
    // Before the tracker's 04:00 rollover the stop is on the day the session sits under.
    #expect(early.line.hasPrefix("23:00..03:00 ") && early.day == "2026-12-20")
    #expect(!(try folders.text(path).contains("## 2026-12-21")))
  }

  @Test func aSessionInAYearLogMovesToTheNextYearsLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 23, 0))
    let library = try timers.library(folders, clock)
    try timers.tracker(folders, "focus", "day: {attribute_to: end}\nlog_period: year\n")
    let started = try await library.perform(action: "start", tracker: "focus")
    let id = String(started.line.split(separator: "^").last ?? "")
    let device = try timers.device(folders)
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    let next = try folders.text("trackers/focus/2027.\(device).md")
    #expect(next.contains("period: \"2027\"\n"))
    #expect(next.hasSuffix("## 2027-01-01 Fri\n\n- \(stopped.line)\n"))
    #expect(!(try folders.text("trackers/focus/2026.\(device).md").contains(id)))
  }

  @Test func aBlockMovesFromACRLFLogIntoTheLineEndsOfAnLFLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 23, 0))
    let (library, path, device) = try await setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: """
        ## 2026-12-31 Thu

        - 23:00.. ^\(Self.id)
          ```yaml
          text: |
            one

            two
          ```
        - 23:30 // after

        """, lineEnd: "\r\n")
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    let january = try folders.text("trackers/focus/2027-01.\(device).md")
    #expect(!january.contains("\r"))
    #expect(
      january.hasSuffix(
        "- \(stopped.line)\n  ```yaml\n  text: |\n    one\n\n    two\n  ```\n"))
    let december = try folders.text(path)
    #expect(december.hasSuffix("## 2026-12-31 Thu\r\n\r\n- 23:30 // after\r\n"))
    #expect(!december.contains(Self.id) && !december.contains("```"))
  }

  @Test func aBlockThatNeverClosesLeavesItsSessionOut() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-31", 23, 0))
    let (library, path, _) = try await setUp(
      folders, clock, keys: "day: {attribute_to: end}\n",
      body: """
        ## 2026-12-31 Thu

        - 23:00.. ^\(Self.id)
          ```yaml
          text: open

        """)
    // It is `entry_invalid` (`entries.md`, Rows), shown, and no timer runs to stop.
    #expect(try await timers.focus(library).running == nil)
    let problems = library.read(now: clock.read()).problems.filter { $0.path == path }
    #expect(problems.map(\.code) == ["entry_invalid"])
    clock.set(SessionTimerTests.at("2027-01-01", 7, 0))
    await #expect(throws: LibraryError.notFound("stop")) {
      try await library.perform(action: "stop", tracker: "focus")
    }
  }

  @Test func aSessionGoneSinceItWasReadIsNotStopped() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let body = "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n"
    let (library, path, device) = try await setUp(folders, clock, body: body)
    let (session, tracker, view) = try session(library, at: clock.read())
    let later = SessionTimerTests.at("2026-12-20", 10, 0)
    let gone = LibraryError.validationFailed("\(path): \(StopRefusal.gone)")
    let url = folders.data.appending(path: path)
    // Stopped by hand between the read and the stop: the hand's end stays.
    let byHand = try folders.text(path).replacing("09:00..", with: "09:00..09:40")
    try Data(byHand.utf8).write(to: url)
    #expect(throws: gone) {
      try library.stop(session, of: tracker, view: view, device: device, now: later)
    }
    #expect(try folders.text(path) == byHand)
    // The log removed.
    try FileManager.default.removeItem(at: url)
    #expect(throws: gone) {
      try library.stop(session, of: tracker, view: view, device: device, now: later)
    }
  }

  @Test func aLineWithoutAnIdIsFoundOnlyAsItWasRead() throws {
    let header =
      "---\nunicord: 1\ntype: log\ntracker: x\ntz: Europe/Belgrade\n---\n## 2026-12-20 Sun\n\n"
    let day = try #require(Day("2026-12-20"))
    let boundary = DayBoundary(
      zone: try #require(Zone(identifier: "Europe/Belgrade")),
      rollover: try #require(ClockTime("04:00")))
    let entry = try EntryLine.parse("09:00.. #a")
    let session = OpenSession(
      id: nil, path: "log.md", line: 9, day: day, entry: entry,
      started: SessionTimerTests.at("2026-12-20", 9, 0), boundary: boundary)
    let rollover = try #require(ClockTime("04:00"))
    let found = try FolderLibrary.locate(
      session, in: Array((header + "- 09:00.. #a\n").utf8), trackerID: "x", rollover: rollover)
    #expect(found.number == 9 && found.text == "09:00.. #a")
    for changed in ["- 09:00.. #b\n", "- 09:00..10:00 #a\n", "\n- 09:00.. #a\n"] {
      #expect(throws: StoreError.invalid("log.md", [StopRefusal.gone])) {
        try FolderLibrary.locate(
          session, in: Array((header + changed).utf8), trackerID: "x", rollover: rollover)
      }
    }
    #expect(throws: StoreError.invalid("log.md", [StopRefusal.gone])) {
      try FolderLibrary.locate(session, in: nil, trackerID: "x", rollover: rollover)
    }
    // A log of another tracker holds none of its sessions.
    #expect(throws: StoreError.self) {
      try FolderLibrary.locate(
        session, in: Array((header + "- 09:00.. #a\n").utf8), trackerID: "y", rollover: rollover)
    }
  }

  @Test func aMovedLineChangedByHandIsKeptAndTheStopSaysSo() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let block = "  ```yaml\n  text: kept\n  ```\n"
    let body = "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n" + block
    let (library, path, _) = try await setUp(folders, clock, body: body)
    let (session, tracker, _) = try session(library, at: clock.read())
    let url = folders.data.appending(path: path)
    let trackerID = try #require(tracker.id)
    let moved = try FolderLibrary.locate(
      session, in: Array(try Data(contentsOf: url)), trackerID: trackerID,
      rollover: tracker.rollover)
    let movedBlock = Array(block.utf8)
    let original = try folders.text(path)
    for edit in [("09:00.. ^", "09:00.. #edited ^"), ("text: kept", "text: edited")] {
      let text = original.replacing(body, with: body.replacing(edit.0, with: edit.1))
      try Data(text.utf8).write(to: url)
      let warnings = try library.batch { (write) throws(StoreError) -> [EntryDiagnostic] in
        FolderLibrary.remove(
          moved, block: movedBlock, of: session, trackerID: trackerID, rollover: tracker.rollover,
          write)
      }
      #expect(warnings.map(\.code) == ["entry_duplicate_id"])
      #expect(try folders.text(path) == text)
    }
    // Unchanged, it is removed with its block; its heading stays.
    try Data(original.utf8).write(to: url)
    let warnings = try library.batch { (write) throws(StoreError) -> [EntryDiagnostic] in
      FolderLibrary.remove(
        moved, block: movedBlock, of: session, trackerID: trackerID, rollover: tracker.rollover,
        write)
    }
    #expect(warnings.isEmpty)
    #expect(try folders.text(path).hasSuffix("## 2026-12-20 Sun\n\n"))
    // Each failure is its own outcome: removed by hand, no duplicate is left; stopped by hand, the
    // id is still there; a log whose header no longer reads says why too.
    func removing(_ text: String) throws -> [String] {
      try Data(text.utf8).write(to: url)
      return try library.batch { (write) throws(StoreError) -> [EntryDiagnostic] in
        FolderLibrary.remove(
          moved, block: movedBlock, of: session, trackerID: trackerID,
          rollover: tracker.rollover, write)
      }.map(\.code)
    }
    #expect(try removing(original.replacing(body, with: "## 2026-12-20 Sun\n\n")).isEmpty)
    // A link to it is no entry of its.
    #expect(
      try removing(
        original.replacing(
          body, with: "## 2026-12-20 Sun\n\n- 10:00 // see [[focus#^\(Self.id)]]\n")
      ).isEmpty)
    #expect(
      try removing(original.replacing("09:00.. ^", with: "09:00..09:30 ^"))
        == ["entry_duplicate_id"])
    #expect(
      try removing(original.replacing("tz: Europe/Belgrade", with: "tz: Nowhere/Else"))
        == ["entry_duplicate_id", "log_header_invalid"])
  }

  @Test func aStopsEndIsStampedWhileTravellingAndInTheRepeatedHour() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let clock = TestClock(SessionTimerTests.at("2026-12-20", 9, 0))
    let (library, _, _) = try await setUp(
      folders, clock, zone: "America/New_York",
      body: "## 2026-12-20 Sun\n\n- 09:00.. ^\(Self.id)\n")
    clock.set(SessionTimerTests.at("2026-12-20", 10, 0))
    let stopped = try await library.perform(action: "stop", tracker: "focus")
    #expect(stopped.line.hasPrefix("09:00..04:00-05:00 updated="))
    // The clocks go back at 03:00 on 2026-10-25: the second 02:30 is written with its offset.
    let autumn = try Folders()
    defer { autumn.remove() }
    // The first 02:30, in summer time, is 00:30 UTC; the second an hour later.
    let first = SessionTimerTests.at("2026-10-25", 1, 30)
    let october = TestClock(SessionTimerTests.at("2026-10-24", 22, 0))
    let (again, _, _) = try await setUp(
      autumn, october, period: "2026-10", body: "## 2026-10-24 Sat\n\n- 23:00.. ^\(Self.id)\n")
    october.set(first + 3_600_000)
    let late = try await again.perform(action: "stop", tracker: "focus")
    #expect(late.line.hasPrefix("23:00..02:30+01:00 updated="))
  }

  @Test func stampsAndInstantsReadEveryForm() throws {
    let zone = try #require(Zone(identifier: "Europe/Belgrade"))
    let boundary = DayBoundary(zone: zone, rollover: try #require(ClockTime("04:00")))
    let day = try #require(Day("2026-12-20"))
    func instant(_ text: String, under day: Day = day) throws -> Int? {
      guard case .point(let stamp)? = try EntryLine.parse(text).when else { return nil }
      return FolderLibrary.instant(stamp, under: day, boundary)
    }
    let eight = SessionTimerTests.at("2026-12-20", 9, 0)
    #expect(try instant("08:00Z") == eight)
    #expect(try instant("13:30+05:30") == eight)
    #expect(try instant("05:00-03:00") == eight)
    #expect(try instant("09:00") == eight)
    // A dated stamp is on its date; a clock before the rollover is on the next calendar day.
    #expect(try instant("2026-12-19T23:40") == SessionTimerTests.at("2026-12-19", 23, 40))
    #expect(try instant("2026-12-19T23:40+01:00") == SessionTimerTests.at("2026-12-19", 23, 40))
    #expect(try instant("02:00") == SessionTimerTests.at("2026-12-21", 2, 0))

    // The clocks go back at 03:00 on 2026-10-25, so 02:30 comes twice in the 24 October's day:
    // the later one is written with its offset, which reads back as that instant.
    let october = try #require(Day("2026-10-24"))
    let first = Instant(
      day: try #require(Day("2026-10-25")), time: try #require(ClockTime("02:30")),
      offsetSeconds: 7200
    ).milliseconds
    let second = first + 3_600_000
    let early = FolderLibrary.stamp(first, under: october, boundary, device: zone)
    let late = FolderLibrary.stamp(second, under: october, boundary, device: zone)
    // Each clock the zone shows twice takes its offset.
    #expect(early.text == "02:30+02:00" && late.text == "02:30+01:00")
    #expect(try instant(late.text, under: october) == second)
    #expect(try instant(early.text, under: october) == first)
    // Outside the day's window a stamp takes its date.
    #expect(
      FolderLibrary.stamp(eight, under: october, boundary, device: zone).text == "2026-12-20T09:00")
    // A device whose offset is not the log zone's writes its own clock with its offset, dated
    // when the clock alone would name another instant under the heading.
    let york = try #require(Zone(identifier: "America/New_York"))
    let travelling = FolderLibrary.stamp(eight, under: day, boundary, device: york)
    // 03:00 is before the 04:00 rollover, so alone it would fall on the next date.
    #expect(travelling.text == "2026-12-20T03:00-05:00")
    #expect(try instant(travelling.text) == eight)
    let night = SessionTimerTests.at("2026-12-20", 23, 0)
    #expect(FolderLibrary.stamp(night, under: day, boundary, device: york).text == "17:00-05:00")
    let dawn = SessionTimerTests.at("2026-12-20", 5, 0)
    #expect(
      FolderLibrary.stamp(dawn, under: day, boundary, device: york).text
        == "2026-12-19T23:00-05:00")
  }
}
