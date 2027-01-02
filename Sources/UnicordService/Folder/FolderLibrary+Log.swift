import Foundation
import UnicordEngine
import UnicordFormat
import UnicordStore

extension FolderLibrary {
  public func log(tracker: String, line: String) async throws(LibraryError) -> LoggedEntry {
    switch await record(tracker: tracker, line: line) {
    case .written(let entry): return entry
    case .refused(let error, _): throw error
    }
  }

  public func record(tracker: String, line: String) async -> LogOutcome {
    var text = Substring(line.trimmingCharacters(in: .whitespaces))
    if text.hasPrefix("- ") { text = text.dropFirst(2) }
    guard !text.isEmpty else { return .refused(.invalidArguments("line"), []) }
    guard !text.contains(where: \.isNewline) else {
      return .refused(.validationFailed("an entry is one line"), [])
    }
    let entry: EntryLine
    do {
      entry = try EntryLine.parse(String(text))
    } catch {
      return Self.refusal([EntryProblem(error.code, part: String(text))])
    }
    guard entry.id == nil else { return .refused(.invalidArguments("id"), []) }
    return write(entry, to: tracker)
  }

  public func perform(action: String, tracker: String) async throws(LibraryError) -> LoggedEntry {
    let now = clock()
    // This device's logs say whether a timer of its runs, which trades Start for Stop.
    let device = Self.device(in: local)
    guard let file = read(now: now, logsOf: device ?? "").tracker(named: tracker) else {
      throw .notFound(tracker)
    }
    let running = file.running(on: device) != nil
    guard
      let found = Action.list(
        file.frontmatter, file.rules, formulas(file, now: now), running: running
      ).first(where: {
        $0.summary.id == action
      })
    else { throw .notFound(action) }
    let content: String
    switch found.write {
    case .line(let line): content = line
    case .start(let line): content = line
    case .stop: return try stop(tracker: tracker)
    case nil: throw .invalidArguments(action)
    }
    var entry = EntryLine()
    if !content.isEmpty {
      do {
        entry = try EntryLine.parse(content)
      } catch {
        throw .validationFailed(error.code)
      }
    }
    var starting = false
    if case .start = found.write { starting = true }
    switch write(entry, to: tracker, starting: starting) {
    case .written(let written): return written
    case .refused(let error, _): throw error
    }
  }

  /// The refusal of a line for its problems: `validation_failed`, with a detail a person reads and
  /// every diagnostic, the warnings with the errors.
  static func refusal(_ problems: [EntryProblem]) -> LogOutcome {
    let shown = problems.filter { $0.severity != .info }
    let errors = shown.filter { Self.refuses($0) }
    let detail = errors.map { problem in
      var text = problem.message
      if let part = problem.part { text += " (" + part + ")" }
      if let fix = problem.fix { text += " Write " + fix + "." }
      return text
    }.joined(separator: " ")
    return .refused(.validationFailed(detail), shown.map(Self.diagnostic))
  }

  /// Whether a problem keeps a managed write from writing the line: every error, and a part this
  /// version would ignore, which a writer of this version never writes.
  static func refuses(_ problem: EntryProblem) -> Bool {
    problem.severity == .error
      || ["field_unknown_newer", "field_reserved_newer"].contains(problem.code)
  }

  static func diagnostic(_ problem: EntryProblem) -> EntryDiagnostic {
    EntryDiagnostic(
      code: problem.code, message: problem.message,
      severity: problem.severity == .error || refuses(problem) ? .error : .warning,
      part: problem.part, fix: problem.fix)
  }

  /// The device `device.json` in the local folder names, read without the lock to choose which
  /// logs to open; nil when there is none or it does not decode.
  static func device(in local: URL) -> String? {
    guard let data = FileManager.default.contents(atPath: local.appending(path: "device.json").path)
    else { return nil }
    return try? JSONDecoder().decode(DeviceIdentity.self, from: data).device
  }

  /// Files one entry under today's heading of this device's log of the tracker, through one
  /// managed write, once it binds to the tracker: the device identity, the id minted above the
  /// high-water mark, the line inserted in time order.
  /// With `starting`, the entry is a session timer started now: its time is the open span from
  /// this minute, written in the clock of the log it goes to.
  func write(_ given: EntryLine, to name: String, starting: Bool = false) -> LogOutcome {
    let now = clock()
    var given = given
    let minute = now - ((now % 60_000) + 60_000) % 60_000
    // Only this device's logs can take the line; a device not yet minted has none.
    let device = Self.device(in: local)
    let view = read(now: now, logsOf: device ?? "")
    guard let tracker = view.tracker(named: name) else {
      if let stub = view.leftOut.first(where: { $0.slug == name }) {
        let problems = view.problems.filter { $0.path == "trackers/\(stub.slug).md" }
        let detail = problems.map(\.message).joined(separator: " ")
        return .refused(
          .validationFailed(detail.isEmpty ? "trackers/\(stub.slug).md" : detail),
          problems.map {
            EntryDiagnostic(
              code: $0.code, message: $0.message, severity: $0.severity, part: $0.path)
          })
      }
      return .refused(.notFound(name), [])
    }
    guard let trackerID = tracker.id else { return .refused(.validationFailed(tracker.path), []) }
    if tracker.frontmatter["log"]?.bool == false {
      return Self.refusal([EntryProblem("log_not_allowed")])
    }
    let rules = tracker.rules
    let day = today(tracker, now: now)
    if starting {
      let boundary = DayBoundary(zone: zone, rollover: tracker.rollover)
      given.when = .span(Self.stamp(minute, under: day, boundary, device: zone), nil)
    }
    let binding = EntryBind.bind(
      given, tracker: tracker.frontmatter, registry: view.registry, day: day.description)
    if binding.problems.contains(where: Self.refuses) { return Self.refusal(binding.problems) }
    var entry = binding.line
    // One entry is one line: a line end inside it would write a heading or a second entry.
    guard !entry.text.contains(where: \.isNewline) else {
      return .refused(.validationFailed("an entry is one line"), [])
    }
    let month = String(day.description.prefix(7))
    let year = Digits.year(day)
    let period = tracker.frontmatter["log_period"]?.string == "year" ? year : month
    let folder = String(tracker.path.dropLast(3))
    let rollover = tracker.rollover.seconds
    let written: EntryLine
    do {
      written = try batch { (write) throws(StoreError) -> EntryLine in
        var identity = try random { generator in
          Result { () throws(StoreError) in
            try DeviceIdentity.current(write, now: now, random: &generator)
          }
        }.get()
        // The folder was read for the device named before the lock; another means device.json
        // changed in between, and the logs read are not this device's.
        guard device == nil || device == identity.device else { throw .deviceUnknown }
        // This device's log of the period, found by the tracker's id wherever it is, a month log
        // before a year log; else a new one in the tracker's folder (`log.md`, Where an entry is
        // filed).
        let own = tracker.logs.filter { $0.device == identity.device }
        let existing = own.first { $0.period == month } ?? own.first { $0.period == year }
        if let existing, !existing.writable {
          throw .invalid(existing.path, ["log_identity_mismatch"])
        }
        let path = existing?.path ?? "\(folder)/\(period).\(identity.device).md"
        if existing == nil,
          tracker.logs.contains(where: { $0.path == path && !$0.writable })
        {
          throw .invalid(path, ["log_header_invalid"])
        }
        // Decided under the lock for every line that starts a timer, a start or a line logged
        // as `a..`: a timer any log of this device holds running is stopped first. Told by the
        // tracker's path, since a log's names this device.
        if Self.runs(entry) {
          for other in own where other.path != path {
            guard let bytes = try write.read(other.path) else { continue }
            let body = FileReader.read(bytes, file: other.path).body ?? bytes.count..<bytes.count
            let log = LogBody.parse(bytes, file: other.path, body: body)
            if log.days.flatMap(\.entries).contains(where: Self.runs) {
              throw .invalid(tracker.path, [StopRefusal.running])
            }
          }
        }
        try write.replace(path) { (current) throws(StoreError) -> [UInt8] in
          // A missing or empty log takes the new-file form; any other log must be this tracker's.
          let fresh = Array(newLog(trackerID, period, identity.device, tracker.rollover).utf8)
          let bytes = current.flatMap { $0.isEmpty ? nil : $0 } ?? fresh
          let read = FileReader.read(bytes, file: path)
          guard let node = read.frontmatter, Value(node)["tracker"]?.string == trackerID else {
            throw .invalid(path, ["the log does not name this tracker's id, so nothing is written"])
          }
          guard let zone = Value(node)["tz"]?.string, let fileZone = Zone(identifier: zone) else {
            throw .invalid(path, ["log_header_invalid"])
          }
          if starting {
            // The start is written in the clock of the log, whose zone may not be this Mac's.
            let fileRollover =
              Value(node)["rollover"]?.string.flatMap { ClockTime($0) } ?? tracker.rollover
            let boundary = DayBoundary(zone: fileZone, rollover: fileRollover)
            entry.when = .span(Self.stamp(minute, under: day, boundary, device: self.zone), nil)
          }
          let body = read.body ?? bytes.count..<bytes.count
          let entries = LogBody.parse(bytes, file: path, body: body).days.flatMap(\.entries)
          if Self.runs(entry), entries.contains(where: Self.runs) {
            throw .invalid(tracker.path, [StopRefusal.running])
          }
          let newest =
            entries.compactMap { try? $0.result.get().id }.compactMap(ULID.milliseconds)
            .filter { $0 <= now + 600_000 }.max() ?? 0
          let id = max(now, max(identity.highWaterMs, newest) + 1)
          entry.id = random { ULID.make(milliseconds: id, random: &$0) }
          guard (try? EntryLine.parse(entry.text)) == entry else {
            throw .invalid(path, ["entry_invalid"])
          }
          try identity.raise(to: id, write)
          return LogBody.inserting(
            entry, date: day.description, weekday: Digits.weekday(day), rollover: rollover,
            to: bytes, body: body)
        }
        return entry
      }
    } catch {
      return .refused(error, [])
    }
    notify()
    let value = binding.value
    return .written(
      LoggedEntry(
        tracker: tracker.slug, line: written.text, day: day.description,
        value: LoggedValue(
          number: value.number, unit: value.unit ?? (value.number == nil ? nil : rules.unit),
          counted: value.counted, status: value.status),
        warnings: binding.problems.filter { $0.severity == .warning }.map(Self.diagnostic)))
  }

  /// The frontmatter of a new log (`spec/format/log.md`): the zone and rollover copied once.
  func newLog(_ tracker: String, _ period: String, _ device: String, _ rollover: ClockTime)
    -> String
  {
    """
    ---
    unicord: 1
    type: log
    tracker: "\(tracker)"
    period: "\(period)"
    device: \(device)
    tz: \(zone.identifier)
    rollover: "\(Digits.clock(rollover.seconds))"
    ---

    """
  }
}

/// Zero-padded written forms of dates and clocks.
enum Digits {
  static func clock(_ seconds: Int) -> String {
    pad(seconds / 3600) + ":" + pad(seconds / 60 % 60)
  }

  static func year(_ day: Day) -> String { String(day.description.prefix(4)) }

  static func weekday(_ day: Day) -> String {
    ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day.weekday.rawValue - 1]
  }

  private static func pad(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
}
