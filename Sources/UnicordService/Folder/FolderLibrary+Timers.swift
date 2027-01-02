import Foundation
import UnicordEngine
import UnicordFormat
import UnicordStore

/// A session still running in one log (`spec/format/entries.md`, Time): the entry, where it
/// sits, and when it started.
struct OpenSession {
  /// `timers.max_open_hours`'s default, for a settings read that holds no value.
  static let defaultMaxOpenHours = 16

  /// Its id; nil for a line written by hand without one.
  let id: String?
  let path: String
  let line: Int
  let day: Day
  let entry: EntryLine
  /// The start, in milliseconds since 1970.
  let started: Int
  /// Where the days of its log start.
  let boundary: DayBoundary
}

extension TrackerFile {
  /// The running session this device's own logs hold, the latest started when there are
  /// several. Another device's timer is that device's to stop: this device never writes its log.
  func running(on device: String?) -> OpenSession? {
    guard let device, rules.session else { return nil }
    let own = Set(logs.filter { $0.device == device && $0.writable }.map(\.path))
    return open.filter { own.contains($0.path) }.max { $0.started < $1.started }
  }
}

/// Why a start or a stop wrote nothing, in the words `validationFailed` carries.
enum StopRefusal {
  static let gone = "the running session is no longer in its log"
  static let running = "a timer of this tracker is already running on this Mac"
  static let tracker = "the log does not name this tracker's id, so nothing is written"

  /// The code of `spec/format/diagnostics.json` that says a refusal, for a stop's warnings; nil
  /// for one the format registry has no code for, which only the stop's `stayed` error tells.
  /// A log naming another tracker is told by the nearest code the registry has.
  static func code(_ reason: String) -> String? {
    let code = reason == tracker ? "log_tracker_unknown" : reason
    return EntryProblem.registered(code) ? code : nil
  }
}

extension FolderLibrary {
  /// The writer the app's one-tap actions write as: the menu, whose name lines leave out.
  static let actionWriter = "menu"

  /// Stops the session timer of `name` that this device's logs hold running.
  func stop(tracker name: String) throws(LibraryError) -> LoggedEntry {
    let now = clock()
    let device = Self.device(in: local)
    let view = read(now: now, logsOf: device ?? "")
    guard let tracker = view.tracker(named: name) else { throw .notFound(name) }
    guard let device, let session = tracker.running(on: device) else { throw .notFound("stop") }
    let written = try stop(session, of: tracker, view: view, device: device, now: now)
    notify()
    return written
  }

  /// Stops `session` at `now`, in one batch (`spec/format/edits.md`, Sessions): writes its end and
  /// `updated=` on its line as written. Under `day.attribute_to: end`, a session stopped on a
  /// later logical day is filed under the stop's day with its id, every token, its block and a
  /// dated start: the new place first, read back, then the old line removed, unless it changed
  /// since it was moved. A line without an id moves only within its own log, where one replace
  /// leaves no duplicate. A move that is refused before anything is removed, a line without an
  /// id across logs among them, stops the session on its start day with the reason as a warning,
  /// so no timer is left running that cannot be stopped.
  func stop(
    _ session: OpenSession, of tracker: TrackerFile, view: FolderView, device: String, now: Int
  ) throws(LibraryError) -> LoggedEntry {
    guard let trackerID = tracker.id else { throw .validationFailed(tracker.path) }
    let byEnd = tracker.frontmatter["day"]?["attribute_to"]?.string == "end"
    let rollover = tracker.rollover
    return try batch { (write) throws(StoreError) -> LoggedEntry in
      let current = try write.read(session.path)
      let found = try Self.locate(session, in: current, trackerID: trackerID, rollover: rollover)
      let ended = Self.end(now, after: found.started)
      // The stop's day, in the clock of the log the session sits in, chooses where it is filed.
      let stopDay = found.boundary.day(containing: Instant(milliseconds: ended))
      func inPlace(_ warnings: [EntryDiagnostic], stayed: StoreError? = nil) throws(StoreError)
        -> LoggedEntry
      {
        var text = ""
        try write.replace(session.path) { (bytes) throws(StoreError) -> [UInt8] in
          let here = try Self.locate(session, in: bytes, trackerID: trackerID, rollover: rollover)
          text = try self.stopped(here, ended: ended, now: now, under: here.day, tracker, view).text
          // A rewrite leaves whatever is under the line as it is.
          guard let bytes,
            let next = LogBody.editing(entryAt: here.number, to: text, in: bytes, body: here.body)
          else { throw .invalid(session.path, [StopRefusal.gone]) }
          return next.bytes
        }
        var entry = self.logged(text, tracker: tracker, day: found.day, warnings: warnings)
        entry.stayed = stayed.map(Self.mapped)
        return entry
      }
      // A refused move: a stop on the start day, with the refusal as its `stayed` error and the
      // format codes among its reasons as its warnings.
      func refused(_ error: StoreError) throws(StoreError) -> LoggedEntry {
        switch error {
        case .invalid(_, let codes):
          try inPlace(
            codes.compactMap(StopRefusal.code).map { Self.diagnostic(EntryProblem($0)) },
            stayed: error)
        case .storage: try inPlace([], stayed: error)
        default: throw error
        }
      }
      guard byEnd, stopDay > found.day, let current else { return try inPlace([]) }
      let target: (path: String, fresh: [UInt8])
      do throws(StoreError) {
        target = try self.log(
          for: stopDay, of: tracker, trackerID: trackerID, device: device, write: write)
      } catch .invalid(let path, let codes) {
        return try refused(.invalid(path, codes))
      }
      guard found.entry.id != nil || target.path == session.path else {
        return try refused(.invalid(session.path, ["entry_id_missing"]))
      }
      var text = ""
      let moved: [UInt8]
      do throws(StoreError) {
        guard
          let moving = LogBody.editing(
            entryAt: found.number, to: nil, in: current, body: found.body)
        else { throw .invalid(session.path, ["block_orphan"]) }
        moved = moving.block
        try write.replace(target.path) { (bytes) throws(StoreError) -> [UInt8] in
          var bytes = bytes.flatMap { $0.isEmpty ? nil : $0 } ?? target.fresh
          var header = try Self.header(
            bytes, at: target.path, trackerID: trackerID, rollover: rollover)
          var source = found
          var block = moving.block
          if target.path == session.path {
            // One log holds both days: the old place is emptied in the same replace.
            source = try Self.locate(session, in: bytes, trackerID: trackerID, rollover: rollover)
            guard
              let removed = LogBody.editing(
                entryAt: source.number, to: nil, in: bytes, body: source.body)
            else { throw .invalid(session.path, ["block_orphan"]) }
            (bytes, block) = removed
            header.body =
              FileReader.read(bytes, file: target.path).body ?? bytes.count..<bytes.count
          }
          source.boundary = header.boundary
          let stopped = try self.stopped(
            source, ended: ended, now: now, under: stopDay, tracker, view)
          text = stopped.text
          let filed = LogBody.inserting(
            stopped.line, date: stopDay.description, weekday: Digits.weekday(stopDay),
            rollover: header.boundary.rollover.seconds, to: bytes, body: header.body,
            block: block, written: text)
          // Read back before the old place is removed, so nothing can vanish.
          try Self.filed(stopped.line, under: stopDay, in: filed, at: target.path)
          return filed
        }
      } catch {
        return try refused(error)
      }
      let warnings =
        target.path == session.path
        ? []
        : Self.remove(
          found, block: moved, of: session, trackerID: trackerID, rollover: rollover, write)
      return self.logged(text, tracker: tracker, day: stopDay, warnings: warnings)
    }
  }

  /// Refuses `bytes`, the log at `path` after a write, unless `line` reads in it as an entry
  /// under the heading of `day`: a write that lands inside a block, a comment or anything else
  /// that hides it is never made.
  static func filed(_ line: EntryLine, under day: Day, in bytes: [UInt8], at path: String)
    throws(StoreError)
  {
    let body = FileReader.read(bytes, file: path).body ?? bytes.count..<bytes.count
    let held = LogBody.parse(bytes, file: path, body: body).days.contains { heading in
      heading.date == day.description
        && heading.entries.contains { (try? $0.result.get()) == line }
    }
    guard held else { throw .invalid(path, ["entry_invalid"]) }
  }

  /// One running session as a log's bytes hold it now: its line number, the day it sits under,
  /// the line and its content as written, its start, and the log's path, day boundary and body.
  struct Located {
    let number: Int
    let day: Day
    let entry: EntryLine
    let text: String
    let started: Int
    var boundary: DayBoundary
    let path: String
    var body: Range<Int>
  }

  /// Finds `session` running in `bytes`: by its id, or a line without one by its place and
  /// content; refused when the log no longer holds it running.
  static func locate(
    _ session: OpenSession, in bytes: [UInt8]?, trackerID: String, rollover: ClockTime
  ) throws(StoreError) -> Located {
    let path = session.path
    guard let bytes else { throw .invalid(path, [StopRefusal.gone]) }
    let header = try header(bytes, at: path, trackerID: trackerID, rollover: rollover)
    let lines = bytes.split(separator: 0x0A, omittingEmptySubsequences: false)
    for day in LogBody.parse(bytes, file: path, body: header.body).days {
      guard let date = Day(day.date) else { continue }
      for entry in day.entries {
        guard case .success(let line) = entry.result,
          session.id.map({ line.id == $0 })
            ?? (entry.line == session.line && line == session.entry),
          case .span(let start?, nil) = line.when, runs(line),
          let started = instant(start, under: date, header.boundary)
        else { continue }
        guard lines.indices.contains(entry.line - 1) else {
          throw .invalid(path, [StopRefusal.gone])
        }
        let raw = lines[entry.line - 1]
        let text = String(
          decoding: (raw.last == 0x0D ? raw.dropLast() : raw).dropFirst(2), as: UTF8.self)
        return Located(
          number: entry.line, day: date, entry: line, text: text, started: started,
          boundary: header.boundary, path: path, body: header.body)
      }
    }
    throw .invalid(path, [StopRefusal.gone])
  }

  /// Removes the session `moved` took from its log, the second write of a move. The session is
  /// already stopped in its new place, so a failure here is told, not thrown: nothing when the
  /// old line is gone; else the old line stays, a duplicate the id rule settles (`log.md`, Checks
  /// across entries), with the problems that kept the log from being written.
  static func remove(
    _ moved: Located, block: [UInt8], of session: OpenSession, trackerID: String,
    rollover: ClockTime, _ write: ManagedWrite
  ) -> [EntryDiagnostic] {
    let duplicate = diagnostic(EntryProblem("entry_duplicate_id"))
    do {
      try write.replace(session.path) { (bytes) throws(StoreError) -> [UInt8] in
        let here = try locate(session, in: bytes, trackerID: trackerID, rollover: rollover)
        return try removing(moved, block: block, at: here, from: bytes ?? [])
      }
      return []
    } catch .invalid(_, [StopRefusal.gone]) {
      // Gone as a running session: a duplicate only while an entry of the log has its id.
      let bytes = (try? write.read(session.path)).flatMap { $0 } ?? []
      let body = FileReader.read(bytes, file: session.path).body ?? bytes.count..<bytes.count
      let held = LogBody.parse(bytes, file: session.path, body: body).days.flatMap(\.entries)
        .contains { moved.entry.id != nil && (try? $0.result.get().id) == moved.entry.id }
      return held ? [duplicate] : []
    } catch .invalid(_, let codes) {
      // Changed by hand since it was moved, or a log the write refuses: each problem is told
      // by its format code; `entry_changed` and a refusal in words have none, so only the
      // duplicate they leave is told.
      let told = codes.compactMap(StopRefusal.code)
      return [duplicate] + told.map { diagnostic(EntryProblem($0)) }
    } catch {
      return [duplicate]
    }
  }

  /// The log without the session `moved` was, now `here`, refused with `entry_changed` when its
  /// line or block is no longer what was moved, so a hand edit made since is kept, and with
  /// `block_orphan` when taking it out would leave the entry above over a block under no entry.
  static func removing(_ moved: Located, block: [UInt8], at here: Located, from bytes: [UInt8])
    throws(StoreError) -> [UInt8]
  {
    guard here.text == moved.text else { throw .invalid(here.path, ["entry_changed"]) }
    guard let removed = LogBody.editing(entryAt: here.number, to: nil, in: bytes, body: here.body)
    else { throw .invalid(here.path, ["block_orphan"]) }
    guard removed.block == block else { throw .invalid(here.path, ["entry_changed"]) }
    return removed.bytes
  }

  /// Whether an entry is a session still running.
  static func runs(_ entry: LogBody.Entry) -> Bool {
    guard case .success(let line) = entry.result else { return false }
    return runs(line)
  }

  /// Whether a line is a session still running: a start and no end, and no `dur=`, which gives
  /// the length of a session with one end (`entries.md`, Time), so one is finished.
  static func runs(_ line: EntryLine) -> Bool {
    guard case .span(_?, nil) = line.when else { return false }
    return line.field("dur") == nil
  }

  /// The instant a stamp written under the heading of `day` names (`entries.md`, Time): a dated
  /// stamp on its date, else on the heading's day or after the rollover the next; in its offset
  /// when it has one, else in the log's zone.
  static func instant(_ stamp: EntryLine.Stamp, under day: Day, _ boundary: DayBoundary) -> Int? {
    guard let clock = ClockTime(hour: stamp.hour, minute: stamp.minute, second: stamp.second)
    else { return nil }
    var offset: Int?
    if let written = stamp.offset {
      if written == "Z" {
        offset = 0
      } else {
        let parts = written.dropFirst().split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        offset = (written.hasPrefix("-") ? -1 : 1) * (parts[0] * 3600 + parts[1] * 60)
      }
    }
    if let date = stamp.date.flatMap({ Day($0) }) {
      if let offset { return Instant(day: date, time: clock, offsetSeconds: offset).milliseconds }
      return boundary.zone.resolve(date, clock).settled.milliseconds
    }
    return boundary.resolve(clock, offsetSeconds: offset, under: day).settled.milliseconds
  }

  /// A log's day boundary and body, refusing a log that names another tracker or no usable zone.
  /// A log without its own `rollover` starts its days at the tracker's, as the reader reads it.
  static func header(_ bytes: [UInt8], at path: String, trackerID: String?, rollover: ClockTime)
    throws(StoreError) -> (boundary: DayBoundary, body: Range<Int>)
  {
    let read = FileReader.read(bytes, file: path)
    guard let node = read.frontmatter else { throw .invalid(path, ["log_header_invalid"]) }
    let header = Value(node)
    if let trackerID, header["tracker"]?.string != trackerID {
      throw .invalid(path, [StopRefusal.tracker])
    }
    guard let zone = header["tz"]?.string.flatMap({ Zone(identifier: $0) }) else {
      throw .invalid(path, ["log_header_invalid"])
    }
    let rollover = header["rollover"]?.string.flatMap({ ClockTime($0) }) ?? rollover
    return (DayBoundary(zone: zone, rollover: rollover), read.body ?? bytes.count..<bytes.count)
  }

  /// Where this device files an entry of `day`: its log of that period, found by the tracker's id,
  /// a month log before a year log, else a new one in the tracker's folder (`log.md`, Where an
  /// entry is filed), with the bytes a new one starts from.
  func log(
    for day: Day, of tracker: TrackerFile, trackerID: String, device: String, write: ManagedWrite
  ) throws(StoreError) -> (path: String, fresh: [UInt8]) {
    let month = String(day.description.prefix(7))
    let year = Digits.year(day)
    let period = tracker.frontmatter["log_period"]?.string == "year" ? year : month
    let own = tracker.logs.filter { $0.device == device }
    let existing = own.first { $0.period == month } ?? own.first { $0.period == year }
    if let existing, !existing.writable { throw .invalid(existing.path, ["log_identity_mismatch"]) }
    let path = existing?.path ?? "\(String(tracker.path.dropLast(3)))/\(period).\(device).md"
    if existing == nil, tracker.logs.contains(where: { $0.path == path && !$0.writable }) {
      throw .invalid(path, ["log_header_invalid"])
    }
    let filed = existing?.period ?? period
    return (path, Array(newLog(trackerID, filed, device, tracker.rollover).utf8))
  }

  /// The end a stop at `now` writes: to the minute, or to the second when the minute would not
  /// fall after the start, and never at or before it (`entries.md`, a session's end after its
  /// start).
  static func end(_ now: Int, after started: Int) -> Int {
    let minute = now - ((now % 60_000) + 60_000) % 60_000
    if minute > started { return minute }
    let second = now - ((now % 1000) + 1000) % 1000
    return max(second, started + 1000)
  }

  /// The stopped session's line as written, filed under `day` of a log whose days its
  /// `boundary` sets, with the line it reads as: only its time, now with the end, an open last
  /// pause, `updated=` and `ed=` change (`edits.md`: a managed write never reformats a line), and
  /// its start stays as written while it stays under its heading. It binds only to check it,
  /// refused for an error the running line did not have, so a line with a problem still stops.
  func stopped(
    _ session: Located, ended: Int, now: Int, under day: Day, _ tracker: TrackerFile,
    _ view: FolderView
  ) throws(StoreError) -> (text: String, line: EntryLine) {
    let line = session.entry
    let start =
      day == session.day
      ? nil : Self.stamp(session.started, under: day, session.boundary, device: zone)
    let end = Self.stamp(ended, under: day, session.boundary, device: zone)
    let pauseEnd = Self.pauseEnd(line, ended: ended, session.boundary)
    let previous = line.field("updated").flatMap(Self.milliseconds) ?? 0
    let minted = line.id.flatMap(ULID.milliseconds(of:)) ?? 0
    let updated = Self.utc(max(now, previous + 1, minted + 1))
    // A line without an id or a `by=` was written by hand (`entries.md`, IDs).
    let writer = line.field("by") ?? (line.id == nil ? "hand" : Self.actionWriter)
    let editor = writer == Self.actionWriter ? nil : Self.actionWriter
    let text: String
    let stopped: EntryLine
    do {
      text = try Self.restamped(
        session.text, start: start?.text, end: end.text, pauseEnd: pauseEnd,
        updated: updated, editor: editor)
      stopped = try EntryLine.parse(text)
    } catch {
      throw .invalid(session.path, [error.code])
    }
    func refused(_ line: EntryLine, _ day: Day) -> [String] {
      EntryBind.bind(
        line, tracker: tracker.frontmatter, registry: view.registry, day: day.description
      )
      .problems.filter(Self.refuses).map(\.code)
    }
    let before = Set(refused(line, session.day))
    let added = refused(stopped, day).filter { !before.contains($0) }
    guard added.isEmpty else { throw .invalid(tracker.path, added) }
    return (text, stopped)
  }

  /// `content`, a running entry line's content as written, with its end written, its start as
  /// `start` or as written when nil, an open last span of `pause=` ended at `pauseEnd`, and its
  /// `updated=` and `ed=` set, `ed=` removed when `editor` is nil; every other byte as it was. A
  /// token it adds goes before the note.
  static func restamped(
    _ content: String, start: String?, end: String, pauseEnd: String, updated: String,
    editor: String?
  ) throws(EntryLineError) -> String {
    var rest = Substring(content)
    var id = ""
    if let space = rest.lastIndex(of: " "), rest[rest.index(after: space)...].hasPrefix("^") {
      id = String(rest[space...])
      rest = rest[..<space]
    }
    let check = ["[ ]", "[x]", "[X]"].first { rest.hasPrefix($0) } ?? ""
    rest = rest.dropFirst(check.count)
    // Each part with the spaces written before it.
    var parts: [(gap: Substring, token: String)] = []
    var cursor = rest.startIndex
    for token in try EntryLine.tokens(rest) {
      let start = rest[cursor...].firstIndex { $0 != " " } ?? rest.endIndex
      guard let after = rest.index(start, offsetBy: token.count, limitedBy: rest.endIndex) else {
        throw .invalid(content)
      }
      parts.append((rest[cursor..<start], token))
      cursor = after
    }
    // A running session's time is its first part, `a..`.
    guard let first = parts.first?.token, first.hasSuffix("..") else { throw .timeInvalid }
    parts[0].token = (start.map { $0 + ".." } ?? first) + end
    if let pause = parts.firstIndex(where: { $0.token.hasPrefix("pause=") }),
      parts[pause].token.hasSuffix("..")
    {
      parts[pause].token += pauseEnd
    }
    func place(_ name: String, _ value: String?, after previous: String?) {
      if let found = parts.firstIndex(where: { $0.token.hasPrefix(name + "=") }) {
        if let value { parts[found].token = name + "=" + value } else { parts.remove(at: found) }
        return
      }
      guard let value else { return }
      let next = previous.flatMap { name in parts.firstIndex { $0.token.hasPrefix(name + "=") } }
      let note = parts.firstIndex { $0.token.hasPrefix("//") } ?? parts.endIndex
      parts.insert((" ", name + "=" + value), at: next.map { $0 + 1 } ?? note)
    }
    place("updated", updated, after: nil)
    place("ed", editor, after: "updated")
    return check + parts.map { $0.gap + $0.token }.joined() + rest[cursor...] + id
  }

  /// How a writer writes the instant `at` under the heading of `day` in a log whose days
  /// `boundary` sets (`entries.md`, Time): its time of day, its seconds only when not zero; with
  /// the offset of the `device` zone's clock when that offset is not the log zone's, as while
  /// travelling, or the zone's offset when the zone shows that time twice; and with its date when
  /// it falls outside the day's window or the clock alone would name another instant under the
  /// heading, so the engine and the spec read it alike.
  static func stamp(_ at: Int, under day: Day, _ boundary: DayBoundary, device: Zone)
    -> EntryLine.Stamp
  {
    let moment = Instant(milliseconds: at)
    let whole = at - ((at % 1000) + 1000) % 1000
    let travelling = device.offsetSeconds(at: moment) != boundary.zone.offsetSeconds(at: moment)
    let clock = travelling ? device : boundary.zone
    let wall = clock.wallClock(at: moment)
    let seconds = wall.time.seconds
    var stamp = EntryLine.Stamp(
      hour: seconds / 3600, minute: seconds / 60 % 60, second: seconds % 60)
    var twice = false
    if case .ambiguous = boundary.zone.resolve(wall.day, wall.time) { twice = true }
    if travelling || twice {
      let offset = clock.offsetSeconds(at: moment)
      let size = abs(offset)
      stamp.offset = (offset < 0 ? "-" : "+") + Digits.clock(size - size % 60)
    }
    let window = boundary.window(of: day)
    if moment < window.start || moment >= window.end
      || instant(stamp, under: day, boundary) != whole
    {
      stamp.date = wall.day.description
    }
    return stamp
  }

  /// The clock an open last pause of `line` ends at, the stop's in the log's zone, never before
  /// the pause's start: a pause started inside the minute the end was rounded down from ends where
  /// it started.
  static func pauseEnd(_ line: EntryLine, ended: Int, _ boundary: DayBoundary) -> String {
    let wall = boundary.zone.wallClock(at: Instant(milliseconds: ended))
    let seconds = wall.time.seconds
    let end = EntryLine.Stamp(hour: seconds / 3600, minute: seconds / 60 % 60, second: seconds % 60)
    guard let pause = line.field("pause"), pause.hasSuffix(".."),
      let last = pause.split(separator: ",").last, let clock = ClockTime(String(last.dropLast(2)))
    else { return end.text }
    // Only a pause started after the stop's end was written down to the minute, less than a
    // minute after it, comes after the end; every other clock started before it.
    let later = boundary.zone.resolve(wall.day, clock).settled.milliseconds - ended
    return later > 0 && later < 60_000 ? String(last.dropLast(2)) : end.text
  }

  /// An instant as `updated=` writes it: UTC with milliseconds, `2026-12-16T14:02:11.513Z`.
  static func utc(_ milliseconds: Int) -> String {
    let rest = (milliseconds % 86_400_000 + 86_400_000) % 86_400_000
    let day = Day(number: (milliseconds - rest) / 86_400_000)
    let fraction = String(rest % 1000 + 1000).dropFirst()
    let seconds = String(rest / 1000 % 60 + 100).dropFirst()
    return "\(day)T\(Digits.clock(rest / 1000)):\(seconds).\(fraction)Z"
  }

  func logged(_ text: String, tracker: TrackerFile, day: Day, warnings: [EntryDiagnostic] = [])
    -> LoggedEntry
  {
    LoggedEntry(tracker: tracker.slug, line: text, day: day.description, warnings: warnings)
  }
}
