import Foundation
import Synchronization
import UnicordEngine
import UnicordFormat
import UnicordStore

/// The library over a real data folder: read through the parser, numbered by the engine and
/// written through the store's managed write. Each call reads the folder again, so a hand edit is
/// seen at the next call; `changes()` says when to call.
public final class FolderLibrary: Library {
  struct State {
    var random: any RandomNumberGenerator & Sendable
    var listeners: [UUID: AsyncStream<Void>.Continuation] = [:]
    var watch: FolderWatch?
    /// The built-in tracker templates' example lines, by template reference, once read.
    var examples: [String: [String]]?
    /// The last read of the settings file, whose values stand for what a later read refuses.
    var settings: SettingsRead?
  }

  let data: URL
  let local: URL
  let templateFolder: URL?
  let zone: Zone
  let clock: @Sendable () -> Int
  let watchSource: FolderWatch.Source
  let state: Mutex<State>

  /// - Parameters:
  ///   - data: the data folder.
  ///   - local: the local folder, which holds the lock and `device.json`.
  ///   - templates: the built-in templates, a folder of packs; nil offers none.
  ///   - zone: the IANA zone the device is in.
  ///   - clock: the current time, in milliseconds since 1970.
  ///   - random: the source of device slugs, entry ids and tracker ids.
  public init(
    data: URL, local: URL, templates: URL?, zone: String, clock: @escaping @Sendable () -> Int,
    random: some RandomNumberGenerator & Sendable, watch: FolderWatch.Source = .fsEvents
  ) throws(LibraryError) {
    guard let zone = Zone(identifier: zone) else { throw .invalidArguments("zone") }
    self.data = data.resolvingSymlinksInPath()
    self.local = local.resolvingSymlinksInPath()
    self.templateFolder = templates
    self.zone = zone
    self.clock = clock
    self.watchSource = watch
    self.state = Mutex(State(random: random))
  }

  deinit {
    state.withLock { $0.watch?.stop() }
  }

  public func changes() -> AsyncStream<Void> {
    let (stream, continuation) = AsyncStream.makeStream(
      of: Void.self, bufferingPolicy: .bufferingNewest(1))
    let key = UUID()
    let watch = state.withLock { state -> FolderWatch? in
      state.listeners[key] = continuation
      guard state.watch == nil else { return nil }
      let watch = FolderWatch(folder: data, source: watchSource) { [weak self] in self?.notify() }
      state.watch = watch
      return watch
    }
    watch?.start()
    continuation.onTermination = { [weak self] _ in
      self?.state.withLock { _ = $0.listeners.removeValue(forKey: key) }
    }
    return stream
  }

  func notify() {
    for listener in state.withLock({ Array($0.listeners.values) }) { listener.yield() }
  }

  /// Draws from the injected source.
  func random<T: Sendable>(_ body: (inout any RandomNumberGenerator & Sendable) -> T) -> T {
    state.withLock { (state: inout sending State) -> T in
      var generator = state.random
      let result = body(&generator)
      state.random = generator
      return result
    }
  }

  func writer() throws(LibraryError) -> ManagedWrite {
    do {
      return try ManagedWrite(data: data, local: local)
    } catch {
      throw Self.mapped(error)
    }
  }

  static func mapped(_ error: StoreError) -> LibraryError {
    switch error {
    case .folderBusy: .folderBusy
    case .overtaken(let path): .writeOvertaken(path)
    case .exists(let path): .nameUnavailable(path)
    case .invalid(let path, let codes):
      .validationFailed(path + ": " + codes.joined(separator: ", "))
    case .unavailable(let path): .dataFolderUnavailable(path)
    case .deviceUnknown: .dataFolderUnavailable("device_unknown")
    case .storage(let detail): .storageFailed(detail)
    }
  }

  /// Runs a batch of managed writes under one hold of the lock.
  func batch<T>(_ body: (ManagedWrite) throws(StoreError) -> T) throws(LibraryError) -> T {
    let write = try writer()
    do {
      return try write.locked { () throws(StoreError) -> T in try body(write) }
    } catch {
      throw Self.mapped(error)
    }
  }
}

/// One tracker as the folder holds it: its definition, its logs and what they read as.
struct TrackerFile {
  let path: String
  let slug: String
  let frontmatter: Value
  let rules: TrackerRules
  /// Where its days start: its own `day.rollover`, else `time.day_starts_at`.
  var rollover = TrackerRules.defaultRollover
  /// The `judgement.*` settings in force for it.
  var judgement = JudgementSettings.defaults
  var readings: [Day: [Reading]] = [:]
  var problems = 0
  var logs: [LogFile] = []
  /// Every entry read, before one id is counted once.
  var lines: [(id: String?, rank: Int, path: String, line: Int, reading: Reading)] = []
  /// The sessions still running, of the entries counted.
  var open: [OpenSession] = []
  /// After how many hours a running timer is stale: `timers.max_open_hours` in force for it.
  var maxOpenHours = OpenSession.defaultMaxOpenHours

  var id: String? { frontmatter["id"]?.string }

  /// Whether `name` names this tracker: its name, or a former name (`identity.md`, References).
  func answers(to name: String) -> Bool {
    slug == name
      || (frontmatter["former_names"]?.items ?? []).contains { $0.string == name }
  }
}

/// One log of a tracker: where it is, which device writes it and the period it holds, and whether
/// a writer may append to it.
struct LogFile {
  let path: String
  let device: String?
  let period: String?
  /// False for a log whose header or identity is in question, which is read or left out and
  /// never written (`log.md`, The frontmatter).
  let writable: Bool
}

/// The folder as one read saw it.
struct FolderView {
  var trackers: [TrackerFile] = []
  /// The tracker files left out for their problems, each listed with them.
  var leftOut: [TrackerToday] = []
  var problems: [ProblemSummary] = []
  /// `registry.md`'s frontmatter, whose units every definition sees.
  var registry: Value?
  /// Each dashboard's frontmatter as the loader kept it, panels it left out removed.
  var dashboards: [Value] = []

  /// The kept tracker a name or former name names.
  func tracker(named name: String) -> TrackerFile? {
    trackers.first { $0.slug == name } ?? trackers.first { $0.answers(to: name) }
  }
}

extension TrackerFile {
  /// One id, one entry (`spec/format/log.md`, Checks across entries): of the lines of this tracker
  /// that hold one id, the one with the latest `updated=`, else id time, counts, a tie going to
  /// the first by path and position.
  mutating func countEachIDOnce() {
    var kept: [String: (rank: Int, path: String, line: Int)] = [:]
    for entry in lines {
      guard let id = entry.id else { continue }
      if let held = kept[id] {
        let later = entry.rank > held.rank
        let tie = entry.rank == held.rank && (entry.path, entry.line) < (held.path, held.line)
        guard later || tie else { continue }
      }
      kept[id] = (entry.rank, entry.path, entry.line)
    }
    let counted = lines.filter { entry in
      entry.id.map { kept[$0]?.path == entry.path && kept[$0]?.line == entry.line } ?? true
    }
    open = open.filter { session in
      guard let id = session.id else { return true }
      return kept[id].map { $0.path == session.path && $0.line == session.line } ?? false
    }
    for entry in counted.sorted(by: { ($0.path, $0.line) < ($1.path, $1.line) }) {
      readings[entry.reading.day, default: []].append(entry.reading)
    }
    lines = []
  }
}

extension FolderLibrary {
  /// The folder read: every kept tracker with its readings, every tracker file left out, and
  /// every problem. With `logsOf`, only that device's logs are read beside every other file, so a
  /// write to a large folder opens the few logs it can write to.
  func read(now: Int, logsOf device: String? = nil) -> FolderView {
    let files: [String: [UInt8]]
    do {
      files = try FolderRead.files(data) { path in
        device.map { !Self.isLog(path) || path.hasSuffix(".\($0).md") } ?? true
      }
    } catch {
      let problem = ProblemSummary(
        path: "", code: "data_folder_unavailable", message: data.path, severity: .error)
      return FolderView(problems: [problem])
    }
    let loaded = FolderRead.load(files)
    var view = FolderView()
    let settings = settings()
    view.problems = settings.problems.map {
      ProblemSummary(
        path: SettingsRead.file, code: $0.code, message: $0.message,
        severity: $0.severity == .error ? .error : .warning)
    }
    view.registry = loaded.first { $0.path == "registry.md" }?.frontmatter
    view.dashboards = loaded.compactMap { file in
      file.path.hasPrefix("dashboards/") && file.type == "dashboard" && file.status == .kept
        ? file.frontmatter : nil
    }
    var trackers: [TrackerFile] = []
    var leftOut: [String: Int] = [:]
    var leftOutIDs: [String: Int] = [:]
    for file in loaded where Self.isDefinition(file.path) {
      guard file.type == "tracker" || file.type == nil else { continue }
      if file.status == .kept, let frontmatter = file.frontmatter,
        let slug = frontmatter["name"]?.string
      {
        guard frontmatter["archived"] == nil || frontmatter["archived"]?.bool == false else {
          continue
        }
        let rules = TrackerRules(frontmatter, registry: view.registry)
        trackers.append(
          TrackerFile(
            path: file.path, slug: slug, frontmatter: frontmatter, rules: rules,
            rollover: rules.rollover ?? settings.dayStartsAt,
            judgement: settings.judgement(for: slug),
            maxOpenHours: settings.maxOpenHours(for: slug)))
      } else {
        leftOut[file.path] = view.leftOut.count
        if let id = file.read.frontmatter.flatMap({ Value($0)["id"]?.string }) {
          leftOutIDs[id] = view.leftOut.count
        }
        view.leftOut.append(Self.leftOut(file, bytes: files[file.path] ?? []))
      }
    }
    var byPath: [String: Int] = [:]
    for (index, tracker) in trackers.enumerated() { byPath[tracker.path] = index }
    for file in loaded {
      var diagnostics = file.diagnostics
      var owner = byPath[file.path]
      var stub = leftOut[file.path]
      if Self.isLog(file.path) {
        let id =
          file.frontmatter?["tracker"]?.string
          ?? file.read.frontmatter.flatMap {
            Value($0)["tracker"]?.string
          }
        owner = trackers.firstIndex { $0.id != nil && $0.id == id }
        if owner == nil, let id { stub = leftOutIDs[id] }
        // A log that cannot be read is still its folder's tracker's problem.
        if owner == nil, stub == nil, id == nil, let folder = Self.folder(of: file.path) {
          owner = trackers.firstIndex { String($0.path.dropLast(3)) == folder }
          if owner == nil {
            stub = view.leftOut.firstIndex { "trackers/" + $0.slug == folder }
          }
        }
        if let owner, file.type == "log", let frontmatter = file.frontmatter,
          let body = file.read.body
        {
          if trackers[owner].frontmatter["log"]?.bool == false {
            view.problems.append(
              Self.problem(file.path, "log_not_allowed"))
            trackers[owner].problems += 1
            continue
          }
          if let zone = frontmatter["tz"]?.string, Zone(identifier: zone) == nil {
            view.problems.append(Self.problem(file.path, "log_header_invalid"))
            trackers[owner].problems += 1
            continue
          }
          let log = LogBody.parse(files[file.path] ?? [], file: file.path, body: body)
          diagnostics += log.diagnostics
          read(log, frontmatter, into: &trackers[owner], path: file.path, now: now)
          let identity = diagnostics.contains { $0.code.rawValue == "log_identity_mismatch" }
          trackers[owner].logs.append(
            LogFile(
              path: file.path, device: frontmatter["device"]?.string,
              period: frontmatter["period"]?.string, writable: !identity))
        } else if let owner, file.type == "log" || file.read.frontmatter != nil {
          // A log the loader left out is never written, so a second one is not created beside it.
          trackers[owner].logs.append(
            LogFile(path: file.path, device: nil, period: nil, writable: false))
        } else if owner == nil, stub == nil, file.type == "log",
          !diagnostics.contains(where: { $0.code.rawValue == "log_tracker_unknown" })
        {
          view.problems.append(Self.problem(file.path, "log_tracker_unknown"))
        }
      }
      let shown = diagnostics.filter { $0.severity != .info }
      if let owner { trackers[owner].problems += shown.count }
      if let stub { view.leftOut[stub].problemCount += shown.count }
      view.problems += shown.map {
        ProblemSummary(
          path: file.path, code: $0.code.rawValue, message: $0.message,
          severity: $0.severity == .error ? .error : .warning)
      }
    }
    for index in trackers.indices { trackers[index].countEachIDOnce() }
    view.trackers = trackers
    return view
  }

  /// A problem of a whole file with its code's message from the registry.
  static func problem(_ path: String, _ code: String) -> ProblemSummary {
    let entry = EntryProblem(code)
    return ProblemSummary(
      path: path, code: code, message: entry.message,
      severity: entry.severity == .error ? .error : .warning)
  }

  /// Whether a path is a tracker definition's place, `trackers/<name>.md` (`layout.md`).
  static func isDefinition(_ path: String) -> Bool {
    path.hasPrefix("trackers/") && path.hasSuffix(".md")
      && path.dropFirst("trackers/".count).contains("/") == false
  }

  /// Whether a path is a log's place, `trackers/<folder>/…/<period>.<device>.md`.
  static func isLog(_ path: String) -> Bool {
    path.hasPrefix("trackers/") && path.hasSuffix(".md")
      && path.dropFirst("trackers/".count).contains("/")
  }

  /// The log folder a log path sits in, `trackers/<folder>`.
  static func folder(of path: String) -> String? {
    let names = path.split(separator: "/")
    guard names.count >= 3 else { return nil }
    return names[0] + "/" + names[1]
  }

  /// A tracker file left out for its problems, as listed: its name when it reads, else its file's.
  static func leftOut(_ file: LoadedFile, bytes: [UInt8]) -> TrackerToday {
    let written = file.read.frontmatter.map(Value.init)
    let stem = String(file.path.dropFirst("trackers/".count).dropLast(3))
    let title = written?["title"]?.string ?? stem
    // A file that does not read may still say it is sensitive; never show such a file to agents.
    let text = String(decoding: bytes, as: UTF8.self)
    let sensitive =
      written?["sensitivity"]?.string == "sensitive"
      || text.split(whereSeparator: \.isNewline).contains {
        $0.trimmingCharacters(in: .whitespaces).hasPrefix("sensitivity:")
          && $0.contains("sensitive")
      }
    return TrackerToday(
      slug: stem, name: title, icon: written?["icon"]?.string, sensitive: sensitive,
      leftOut: true)
  }

  private func read(
    _ log: LogBody, _ frontmatter: Value, into tracker: inout TrackerFile, path: String, now: Int
  ) {
    let zone = frontmatter["tz"]?.string.flatMap { Zone(identifier: $0) } ?? self.zone
    let rollover =
      frontmatter["rollover"]?.string.flatMap { ClockTime($0) } ?? tracker.rollover
    let boundary = DayBoundary(zone: zone, rollover: rollover)
    for day in log.days {
      guard let date = Day(day.date) else { continue }
      for entry in day.entries {
        guard case .success(let line) = entry.result else { continue }
        let reading = Reading(
          line, day: date, boundary: boundary, rules: tracker.rules,
          now: Instant(milliseconds: now))
        let rank =
          line.field("updated").flatMap(Self.milliseconds)
          ?? line.id.flatMap { ULID.milliseconds(of: $0) } ?? 0
        tracker.lines.append((line.id, rank, path, entry.line, reading))
        // A timer started this very second has no span yet, and runs all the same; so does one
        // written by hand without an id, which is read and counted at once (`entries.md`, Ids).
        if case .span(let start?, nil) = line.when, Self.runs(line),
          let started = Self.instant(start, under: date, boundary)
        {
          tracker.open.append(
            OpenSession(
              id: line.id, path: path, line: entry.line, day: date, entry: line,
              started: started, boundary: boundary))
        }
      }
    }
  }

  /// An `updated=` stamp, an instant in UTC with milliseconds, in milliseconds since 1970.
  static func milliseconds(_ stamp: String) -> Int? {
    let parts = stamp.split(separator: "T")
    guard parts.count == 2, let day = Day(parts[0]), parts[1].hasSuffix("Z") else { return nil }
    let clock = parts[1].dropLast().split(separator: ".")
    guard (1...2).contains(clock.count), let time = ClockTime(clock[0]) else { return nil }
    let fraction = clock.count == 2 ? Int(clock[1]) ?? 0 : 0
    return Instant(day: day, time: time, offsetSeconds: 0).milliseconds + fraction
  }

  /// The logical day of `now` for a tracker in the device's zone.
  func today(_ tracker: TrackerFile, now: Int) -> Day {
    DayBoundary(zone: zone, rollover: tracker.rollover).day(containing: Instant(milliseconds: now))
  }

  /// A tracker's formulas over its readings, at `now` and in the device's zone.
  func formulas(_ tracker: TrackerFile, now: Int) -> Formulas {
    let history = History(
      rules: tracker.rules, readings: tracker.readings, today: today(tracker, now: now),
      settings: tracker.judgement)
    let boundary = DayBoundary(zone: zone, rollover: tracker.rollover)
    return Formulas(history: history, boundary: boundary, now: Instant(milliseconds: now))
  }

  public func snapshot() async -> LibrarySnapshot {
    let now = clock()
    let view = read(now: now)
    let device = Self.device(in: local)
    return LibrarySnapshot(
      folder: data.path,
      trackers: view.trackers.map { summary($0, now: now, device: device) } + view.leftOut,
      problems: view.problems)
  }

  func summary(_ tracker: TrackerFile, now: Int, device: String? = nil) -> TrackerToday {
    let rules = tracker.rules
    let day = today(tracker, now: now)
    let reduced = TodayNumbers.today(rules: rules, readings: tracker.readings, today: day)
    let value = reduced.uncertain ? nil : reduced.number.map { Display.value($0, rules) }
    let formulas = formulas(tracker, now: now)
    let history = formulas.history
    // A streak of intervals has no words in the menu, so it is left out.
    let streak = formulas.streak().flatMap { $0.interval ? nil : $0 }
    let standings = TodayNumbers.goals(
      rules: rules, readings: tracker.readings, today: day, settings: tracker.judgement,
      boundary: formulas.boundary, now: formulas.now)
    var goals = standings.map { standing in
      GoalToday(
        name: standing.name, label: Display.goal(standing, rules), fraction: standing.fraction,
        state: GoalToday.State(rawValue: standing.state.rawValue) ?? .uncertain,
        streak: streak?.current,
        value: standing.state == .uncertain ? nil : Display.goalValue(standing.value, standing),
        target: Display.goalValue(standing.target, standing),
        remaining: Display.goalValue(standing.remaining, standing),
        ends: standing.last?.description, comparator: Display.comparator(standing.comparator),
        period: Display.period(standing.period), measure: standing.measure.rawValue,
        level: rules.stock && standing.field == nil && standing.measure == .value)
    }
    for index in goals.indices {
      guard let goal = rules.goals.first(where: { $0.name == goals[index].name }),
        let days = history.daysMet(goal)
      else { continue }
      (goals[index].daysMet, goals[index].daysJudged) = days
    }
    let frontmatter = tracker.frontmatter
    let running = tracker.running(on: device).map { session in
      RunningTimer(
        id: session.id ?? "\(tracker.slug)@\(session.started)", started: session.started,
        staleAfter: tracker.maxOpenHours * 3600)
    }
    var summary = TrackerToday(
      slug: tracker.slug, name: frontmatter["title"]?.string ?? tracker.slug,
      icon: frontmatter["icon"]?.string, color: frontmatter["color"]?.string,
      sensitive: frontmatter["sensitivity"]?.string == "sensitive",
      kind: rules.session ? .session : .point, today: value,
      goal: TodayNumbers.shown(standings).flatMap { shown in goals.first { $0.name == shown.name }
      },
      goals: goals,
      streak: streak.map {
        StreakToday(
          current: $0.current, best: $0.longest, unit: $0.unit.rawValue, runs: $0.runs.count)
      },
      actions: Action.list(frontmatter, rules, formulas, running: running != nil).map(\.summary),
      problemCount: tracker.problems,
      schema: TrackerSchema(frontmatter, examples: examples(frontmatter["template"]?.string)))
    summary.running = running
    summary.metrics = rules.metrics.filter { $0.level != .period }.map { metric in
      // A day metric without a value today shows the latest day of the last 30 that has one.
      let days = metric.level == .day ? (0..<30).map { day.adding(days: -$0) } : [day]
      for shown in days {
        let value = formulas.metric(metric.name, on: shown)
        if value == .null { continue }
        return MetricToday(
          name: metric.name, label: metric.label, value: Display.formula(value, metric, zone),
          uncertain: value == .uncertain, day: metric.level == .day ? shown.description : nil)
      }
      return MetricToday(name: metric.name, label: metric.label)
    }
    return summary
  }
}
