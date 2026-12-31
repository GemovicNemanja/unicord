import Foundation
import UnicordEngine
import UnicordFormat
import UnicordStore

/// A session still running in one log (`spec/format/entries.md`, Time): the entry, where it
/// sits, and when it started.
struct OpenSession {
  /// `timers.max_open_hours`'s default, for a settings read that holds no value.
  static let defaultMaxOpenHours = 16

  let id: String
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

/// Why a stop wrote nothing, in the words `validationFailed` carries.
enum StopRefusal {
  static let gone = "the running session is no longer in its log"
}

extension FolderLibrary {
  /// The writer the app's one-tap actions write as: the menu, whose name lines leave out.
  static let actionWriter = "menu"

  /// Stops the session timer of `name` that this device's logs hold running: writes its end,
  /// stamps `updated=`, and under `day.attribute_to: end` files a session stopped on a later
  /// logical day under the stop's day, with its id, every token, its block and a dated start, in
  /// one batch (`spec/format/edits.md`, Sessions): the new place first, then the old one emptied.
  func stop(tracker name: String) throws(LibraryError) -> LoggedEntry {
    let now = clock()
    let device = Self.device(in: local)
    let view = read(now: now, logsOf: device ?? "")
    guard let tracker = view.tracker(named: name) else { throw .notFound(name) }
    guard let device, let session = tracker.running(on: device) else { throw .notFound("stop") }
    guard let trackerID = tracker.id else { throw .validationFailed(tracker.path) }
    let byEnd = tracker.frontmatter["day"]?["attribute_to"]?.string == "end"
    let written = try batch { (write) throws(StoreError) -> LoggedEntry in
      guard let current = try write.read(session.path) else {
        throw .invalid(session.path, [StopRefusal.gone])
      }
      let found = try Self.locate(session.id, in: current, at: session.path)
      let ended = Self.end(now, after: found.started)
      let stopDay = session.boundary.day(containing: Instant(milliseconds: ended))
      guard byEnd, stopDay > found.day else {
        // Filed by its start, or stopped on the day it sits under: its end is written in place.
        var stopped: EntryLine?
        try write.replace(session.path) { (bytes) throws(StoreError) -> [UInt8] in
          guard let bytes else { throw .invalid(session.path, [StopRefusal.gone]) }
          let here = try Self.locate(session.id, in: bytes, at: session.path)
          let line = try self.stopped(
            here, ended: ended, now: now, under: here.day, here.boundary, tracker, view)
          guard
            let next = LogBody.replacing(
              entryAt: here.number, with: line.text, in: bytes, body: here.body)
          else { throw .invalid(session.path, [StopRefusal.gone]) }
          stopped = line
          return next
        }
        return self.logged(stopped, tracker: tracker, day: found.day)
      }
      // The stop's day takes the session, in this device's log of that day's period.
      let target = try self.log(
        for: stopDay, of: tracker, trackerID: trackerID, device: device, write: write)
      let block = try Self.block(of: found, in: current, at: session.path)
      var moved: EntryLine?
      try write.replace(target.path) { (bytes) throws(StoreError) -> [UInt8] in
        var bytes = bytes.flatMap { $0.isEmpty ? nil : $0 } ?? target.fresh
        let header = try Self.header(bytes, at: target.path, trackerID: trackerID)
        var source = found
        var moving = block
        if target.path == session.path {
          // One log holds both days: the old place is emptied in the same replace.
          source = try Self.locate(session.id, in: bytes, at: session.path)
          guard
            let removed = LogBody.removing(entryAt: source.number, from: bytes, body: source.body)
          else { throw .invalid(session.path, [StopRefusal.gone]) }
          bytes = removed.bytes
          moving = removed.block
        }
        let day = header.boundary.day(containing: Instant(milliseconds: ended))
        let line = try self.stopped(
          source, ended: ended, now: now, under: day, header.boundary, tracker, view)
        moved = line
        let body = FileReader.read(bytes, file: target.path).body ?? bytes.count..<bytes.count
        return LogBody.inserting(
          line, date: day.description, weekday: Digits.weekday(day),
          rollover: header.boundary.rollover.seconds, to: bytes, body: body, block: moving)
      }
      if target.path != session.path {
        try write.replace(session.path) { (bytes) throws(StoreError) -> [UInt8] in
          guard let bytes else { throw .invalid(session.path, [StopRefusal.gone]) }
          let here = try Self.locate(session.id, in: bytes, at: session.path)
          guard let removed = LogBody.removing(entryAt: here.number, from: bytes, body: here.body)
          else { throw .invalid(session.path, [StopRefusal.gone]) }
          return removed.bytes
        }
      }
      return self.logged(moved, tracker: tracker, day: stopDay)
    }
    notify()
    return written
  }

  /// One running session as a log's bytes hold it now: its line number, the day it sits under,
  /// the line, its start and the log's day boundary and body.
  struct Located {
    let number: Int
    let day: Day
    let entry: EntryLine
    let started: Int
    let boundary: DayBoundary
    let body: Range<Int>
  }

  /// Finds the running session `id` in `bytes`, refusing when the log no longer holds it running.
  static func locate(_ id: String, in bytes: [UInt8], at path: String) throws(StoreError)
    -> Located
  {
    let header = try header(bytes, at: path, trackerID: nil)
    let log = LogBody.parse(bytes, file: path, body: header.body)
    for day in log.days {
      guard let date = Day(day.date) else { continue }
      for entry in day.entries {
        guard case .success(let line) = entry.result, line.id == id,
          case .span(let start?, nil) = line.when,
          let started = instant(start, under: date, header.boundary)
        else { continue }
        return Located(
          number: entry.line, day: date, entry: line, started: started,
          boundary: header.boundary, body: header.body)
      }
    }
    throw .invalid(path, [StopRefusal.gone])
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
  static func header(_ bytes: [UInt8], at path: String, trackerID: String?) throws(StoreError)
    -> (boundary: DayBoundary, body: Range<Int>)
  {
    let read = FileReader.read(bytes, file: path)
    guard let node = read.frontmatter else { throw .invalid(path, ["log_header_invalid"]) }
    let header = Value(node)
    if let trackerID, header["tracker"]?.string != trackerID {
      throw .invalid(path, ["the log does not name this tracker's id, so nothing is written"])
    }
    guard let zone = header["tz"]?.string.flatMap({ Zone(identifier: $0) }),
      let rollover = header["rollover"]?.string.flatMap({ ClockTime($0) })
    else { throw .invalid(path, ["log_header_invalid"]) }
    return (DayBoundary(zone: zone, rollover: rollover), read.body ?? bytes.count..<bytes.count)
  }

  /// The row block and indented lines under a session's line, which go with it when it moves.
  static func block(of session: Located, in bytes: [UInt8], at path: String) throws(StoreError)
    -> [UInt8]
  {
    guard let removed = LogBody.removing(entryAt: session.number, from: bytes, body: session.body)
    else { throw .invalid(path, [StopRefusal.gone]) }
    return removed.block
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

  /// The stopped session's line, filed under `day` of a log whose days `boundary` sets: its start
  /// and end as a writer writes them there, `updated=` and, when the writer is not its creator,
  /// `ed=`, in the canonical order; refused when it no longer binds to the tracker.
  func stopped(
    _ session: Located, ended: Int, now: Int, under day: Day, _ boundary: DayBoundary,
    _ tracker: TrackerFile, _ view: FolderView
  ) throws(StoreError) -> EntryLine {
    var line = session.entry
    line.when = .span(
      Self.stamp(session.started, under: day, boundary),
      Self.stamp(ended, under: day, boundary))
    let previous = line.field("updated").flatMap(Self.milliseconds) ?? 0
    let minted = line.id.flatMap(ULID.milliseconds(of:)) ?? 0
    let updated = max(now, previous + 1, minted + 1)
    line.fields.removeAll { $0.name == "updated" || $0.name == "ed" }
    line.fields.append(EntryLine.Field(name: "updated", value: Self.utc(updated)))
    if (line.field("by") ?? Self.actionWriter) != Self.actionWriter {
      line.fields.append(EntryLine.Field(name: "ed", value: Self.actionWriter))
    }
    let binding = EntryBind.bind(
      line, tracker: tracker.frontmatter, registry: view.registry, day: day.description)
    let refusing = binding.problems.filter(Self.refuses)
    guard refusing.isEmpty else { throw .invalid(tracker.path, refusing.map(\.code)) }
    var bound = binding.line
    bound.id = line.id
    return bound
  }

  /// How a writer writes the instant `at` under the heading of `day` in a log whose days
  /// `boundary` sets (`PLAN.md` §3.5, Clocks): its time of day, its seconds only when not zero;
  /// with its date when it falls outside the day's window; and with its offset when the zone shows
  /// that time twice and it is the later of the two.
  static func stamp(_ at: Int, under day: Day, _ boundary: DayBoundary) -> EntryLine.Stamp {
    let instant = Instant(milliseconds: at)
    let wall = boundary.zone.wallClock(at: instant)
    let seconds = wall.time.seconds
    var stamp = EntryLine.Stamp(
      hour: seconds / 3600, minute: seconds / 60 % 60, second: seconds % 60)
    let window = boundary.window(of: day)
    if instant < window.start || instant >= window.end { stamp.date = wall.day.description }
    let whole = Instant(milliseconds: at - ((at % 1000) + 1000) % 1000)
    if case .ambiguous(let earlier, _) = boundary.zone.resolve(wall.day, wall.time),
      earlier != whole
    {
      let offset = boundary.zone.offsetSeconds(at: instant)
      let size = abs(offset)
      stamp.offset =
        (offset < 0 ? "-" : "+") + Digits.clock(size - size % 60)
    }
    return stamp
  }

  /// An instant as `updated=` writes it: UTC with milliseconds, `2026-12-16T14:02:11.513Z`.
  static func utc(_ milliseconds: Int) -> String {
    let whole = milliseconds >= 0 ? milliseconds / 86_400_000 : (milliseconds + 1) / 86_400_000 - 1
    let day = Day(number: whole)
    let rest = milliseconds - day.number * 86_400_000
    let fraction = rest % 1000
    let digits = fraction < 10 ? "00\(fraction)" : fraction < 100 ? "0\(fraction)" : "\(fraction)"
    let clock = rest / 1000
    let seconds = clock % 60
    return "\(day)T" + Digits.clock(clock) + ":" + (seconds < 10 ? "0" : "") + "\(seconds)."
      + digits + "Z"
  }

  func logged(_ line: EntryLine?, tracker: TrackerFile, day: Day) -> LoggedEntry {
    LoggedEntry(tracker: tracker.slug, line: line?.text ?? "", day: day.description)
  }
}
