import Foundation
import KeelDesign
import Observation
import UnicordService

/// The menu panel's state over one library: today's rows, the problems, what each write from the
/// panel did, and which of the panel's inline parts are open. It reads the library
/// again on every change it reports, so hand edits and agents' writes show without a reopen.
/// Views only draw what it holds.
@MainActor @Observable public final class MenuModel {
  /// The panel's width in points (`PLAN.md` §9.4).
  public static let width: CGFloat = 368
  /// The tallest the panel grows before its body scrolls (`PLAN.md` §9.4).
  public static let maxHeight: CGFloat = 720
  /// What a missing value reads as; missing is never zero.
  nonisolated public static let missing = "—"
  /// Where the app's bundled CLI sits when it is installed in the Applications folder.
  public static let installedHelper = "/Applications/Unicord.app/Contents/Helpers/unicord"
  /// The settings file at the data folder's root (`spec/settings/README.md`).
  static let settingsName = "unicord.yaml"
  /// The prompts the empty menu offers to copy into an agent, as the "Menu Empty" artboard has them.
  public static let ideas: [String] = [
    tr("“Track my reading: 20 pages a day, and show this week in the menu bar.”"),
    tr("“I drank two glasses of water and had coffee at 9.”"),
  ]

  public private(set) var rows: [TrackerRow] = []
  /// The dashboard the menu shows, the first in `order`, with the panels drawn on the menu; nil
  /// while none exists, and the menu then draws no panel.
  public private(set) var dashboard: MenuDashboard?
  public private(set) var problems: [ProblemLine] = []
  public private(set) var failure: String?
  /// The trackers with a write in flight, whose controls wait for it.
  public private(set) var busy: Set<String> = []
  /// The outcome of the last write from each row, by tracker.
  public private(set) var outcomes: [String: WriteOutcome] = [:]
  /// The sensitive trackers shown in the clear until the panel closes.
  public private(set) var revealed: Set<String> = []
  /// The settings file, while the data folder has one.
  public private(set) var settingsFile: URL?
  /// Whether the "Connect an agent" row shows how to connect one.
  public private(set) var connectOpen = false
  /// Whether the trackers whose goal is met today show under the "done" line.
  public private(set) var doneOpen = false
  /// Whether the log field under "Log an entry" shows.
  public private(set) var logOpen = false
  /// The tracker the log field writes to.
  public var logTracker: String?
  /// The line in the log field.
  public var logDraft = ""
  /// The outcome of the last line the log field wrote.
  public private(set) var logOutcome: WriteOutcome?
  /// What was copied last, by the key of the row it came from, until the panel closes.
  public private(set) var copied: String?
  /// The appearance the app draws in.
  public private(set) var appearance: AppearanceChoice = .system
  /// The running timers the person said still run, by entry, asked about no more until the app
  /// quits.
  public private(set) var kept: Set<String> = []
  /// Hears after each read whether a timer the menu bar icon may show runs (`hornLit`).
  @ObservationIgnored public var onTimers: (@MainActor (Bool) -> Void)?
  /// The command that connects Claude Code to this app's CLI.
  public let connectCommand: String

  @ObservationIgnored private let library: any Library
  @ObservationIgnored private let now: @Sendable () -> Date
  @ObservationIgnored private let calendar: Calendar
  @ObservationIgnored private let locale: Locale
  @ObservationIgnored private var watching: Task<Void, Never>?
  /// Tells the rows again every `retell` while the library is followed and a timer runs.
  @ObservationIgnored var ticking: Task<Void, Never>?
  /// The trackers last read, whose running timers' words are told again as time passes.
  @ObservationIgnored private var trackers: [TrackerToday] = []
  /// How often a running timer's words are told again.
  static let retell: Duration = .seconds(20)

  /// A model over `library`; the clock, time zone and locale set the header's date. `failure` is
  /// a problem the app met before it had a library to ask, shown above the rows. `helper` is the
  /// path of the app's bundled CLI, which the connect command runs.
  public init(
    library: any Library, failure: String? = nil, helper: String = MenuModel.installedHelper,
    now: @escaping @Sendable () -> Date = { Date() },
    timeZone: TimeZone = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent
  ) {
    self.library = library
    self.failure = failure
    self.connectCommand = Self.connectCommand(helper: helper)
    self.now = now
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    calendar.locale = locale
    self.calendar = calendar
    self.locale = locale
  }

  /// The header's date, such as "Wed 23 Dec", in the locale's order.
  public var dateLine: String {
    var style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar)
      .weekday(.abbreviated).day().month(.abbreviated)
    style.timeZone = calendar.timeZone
    return now().formatted(style)
  }

  /// The Needs you section's label, "Needs you · 2": the stale timers and the problems.
  public var needsYouLabel: String {
    let count = problems.count + staleTimers.count
    return tr("Needs you · \(count)")
  }

  /// The running timers past `timers.max_open_hours` not yet answered with Keep, in the order of
  /// the rows.
  public var staleTimers: [StaleTimer] {
    rows.compactMap { row in
      guard let running = row.running, running.stale, !kept.contains(running.entry) else {
        return nil
      }
      let hidden = row.sensitive && !revealed.contains(row.id)
      return StaleTimer(
        id: row.id, title: row.title, question: hidden ? tr("Still running?") : running.question,
        started: hidden ? nil : running.started)
    }
  }

  /// Whether anything waits in Needs you: a stale timer or a problem.
  public var needsYou: Bool { !staleTimers.isEmpty || !problems.isEmpty }

  /// Whether a session timer runs on this Mac.
  public var timerRunning: Bool { rows.contains { $0.running != nil } }

  /// Whether the menu bar icon shows a timer running: never for a sensitive tracker's, which
  /// would tell anyone who sees the menu bar that it runs (`PLAN.md` §7.4).
  public var hornLit: Bool { rows.contains { $0.running != nil && !$0.sensitive } }

  /// The trackers still open today, in the library's order.
  public var openRows: [TrackerRow] { rows.filter { !$0.done } }
  /// The trackers whose goal is met today.
  public var doneRows: [TrackerRow] { rows.filter(\.done) }

  /// The Today section's label: "Today · 2 of 5", the goals met of the trackers with a goal, or
  /// "Today" when none has one.
  public var todayLabel: String {
    let goals = rows.filter(\.hasGoal).count
    guard goals > 0 else { return tr("Today") }
    let met = String(doneRows.count)
    return tr("Today · \(met) of \(String(goals))")
  }

  /// The folded line of the trackers done today, "2 done · Water, Focus"; nil when none is.
  public var doneLine: String? {
    let done = doneRows
    guard !done.isEmpty else { return nil }
    let count = done.count
    let names = done.map(\.title).joined(separator: ", ")
    return tr("\(count) done · \(names)")
  }

  /// Whether a part of the panel is open that Escape closes before it closes the panel.
  public var hasOpenPart: Bool {
    logOpen || connectOpen || doneOpen
  }

  /// Reads the library, then again after every change it reports, until `stop()`.
  public func start() {
    guard watching == nil else { return }
    let changes = library.changes()
    watching = Task { [weak self] in
      await self?.refresh()
      for await _ in changes {
        guard let self else { return }
        await self.refresh()
      }
    }
  }

  /// Ticks while the library is followed and a timer runs, and only then.
  func tick() {
    guard watching != nil, timerRunning else {
      ticking?.cancel()
      ticking = nil
      return
    }
    guard ticking == nil else { return }
    ticking = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: Self.retell)
        guard let self, !Task.isCancelled else { return }
        self.retell()
      }
    }
  }

  /// Stops following the library's changes.
  public func stop() {
    watching?.cancel()
    watching = nil
    ticking?.cancel()
    ticking = nil
  }

  /// Tells the rows again as of now, from the trackers last read: a running timer's time moves.
  public func retell() {
    let date = now()
    rows = trackers.enumerated().map {
      Self.row($1, place: $0, locale: locale, now: date, calendar: calendar, kept: kept)
    }
  }

  /// Reads today's rows and the problems again.
  public func refresh() async {
    let snapshot = await library.snapshot()
    trackers = snapshot.trackers
    retell()
    tick()
    onTimers?(hornLit)
    dashboard = (await library.dashboards()).first.map { self.dashboard($0) }
    let folder = URL(filePath: snapshot.folder, directoryHint: .isDirectory)
    problems = snapshot.problems.enumerated().map { index, problem in
      ProblemLine(
        id: "\(index)", path: problem.path, message: problem.message,
        file: Self.file(problem.path, in: folder))
    }
    let settings = folder.appending(path: Self.settingsName)
    settingsFile = FileManager.default.fileExists(atPath: settings.path) ? settings : nil
    if let chosen = logTracker, !rows.contains(where: { $0.id == chosen }) { logTracker = nil }
  }

  /// A problem's file: its path under the data folder, or the path itself when it is absolute.
  static func file(_ path: String, in folder: URL) -> URL? {
    guard !path.isEmpty else { return nil }
    return path.hasPrefix("/") ? URL(filePath: path) : folder.appending(path: path)
  }

  /// Opens the log field under "Log an entry", on the first tracker when none is chosen, or
  /// closes it.
  public func toggleLog() {
    logOpen.toggle()
    if logOpen, logTracker == nil { logTracker = rows.first?.id }
    if !logOpen { logOutcome = nil }
  }

  /// Logs the field's line to its tracker; on success the field empties and stays open for the
  /// next line, on failure the line stays and the error shows under it.
  public func submitLog() {
    let line = logDraft.trimmingCharacters(in: .whitespaces)
    guard let tracker = logTracker, !line.isEmpty, !busy.contains(tracker) else { return }
    write(tracker: tracker) { library throws(LibraryError) in
      try await library.log(tracker: tracker, line: line)
    } done: { model, outcome in
      model.logOutcome = outcome
      if !outcome.failed { model.logDraft = "" }
    }
  }

  /// Runs a one-tap action; its outcome shows in the tracker's row.
  public func perform(action: String, tracker: String) {
    guard !busy.contains(tracker) else { return }
    write(tracker: tracker) { library throws(LibraryError) in
      try await library.perform(action: action, tracker: tracker)
    } done: { model, outcome in
      model.outcomes[tracker] = outcome
    }
  }

  /// The writes in flight, so a test can wait for them.
  @ObservationIgnored public private(set) var pending: [Task<Void, Never>] = []

  /// Waits until every write started from the panel has finished.
  public func settle() async {
    while let next = pending.first {
      await next.value
      pending.removeFirst()
    }
  }

  private func write(
    tracker: String,
    _ call: @escaping @Sendable (any Library) async throws(LibraryError) -> LoggedEntry,
    done: @escaping @MainActor (MenuModel, WriteOutcome) -> Void
  ) {
    busy.insert(tracker)
    let library = library
    let task = Task { [weak self] in
      let outcome: WriteOutcome
      do throws(LibraryError) {
        outcome = Self.outcome(try await call(library))
      } catch {
        outcome = WriteOutcome(text: Self.message(error), failed: true)
      }
      guard let self else { return }
      done(self, outcome)
      self.busy.remove(tracker)
      await self.refresh()
    }
    pending.append(task)
  }

  /// Stops the tracker's running timer; the outcome shows in its row.
  public func stopTimer(_ tracker: String) {
    perform(action: "stop", tracker: tracker)
  }

  /// The person says the tracker's stale timer still runs: Needs you asks no more about it until
  /// the app quits, and its row reads as any running timer's.
  public func keep(_ tracker: String) {
    guard let entry = rows.first(where: { $0.id == tracker })?.running?.entry else { return }
    kept.insert(entry)
    retell()
  }

  /// Shows or blurs a sensitive tracker's values.
  public func toggleReveal(_ tracker: String) {
    if revealed.contains(tracker) { revealed.remove(tracker) } else { revealed.insert(tracker) }
  }

  /// Shows or hides how to connect an agent.
  public func toggleConnect() { connectOpen.toggle() }

  /// Shows or folds the trackers done today.
  public func toggleDone() { doneOpen.toggle() }

  /// Marks what was just copied, by the key of its row, so its button reads "Copied".
  public func markCopied(_ key: String) { copied = key }

  /// Chooses the appearance the app draws in.
  public func choose(appearance: AppearanceChoice) { self.appearance = appearance }

  /// Escape: closes the innermost open part (the log field, the connect steps, the done trackers)
  /// and says whether it closed one. With none open the panel itself closes.
  public func escape() -> Bool {
    if logOpen {
      toggleLog()
    } else if connectOpen {
      connectOpen = false
    } else if doneOpen {
      doneOpen = false
    } else {
      return false
    }
    return true
  }

  /// The panel closed: sensitive values blur again, outcomes clear and every inline part closes.
  public func panelClosed() {
    revealed = []
    outcomes = [:]
    logOutcome = nil
    copied = nil
    logOpen = false
    connectOpen = false
    doneOpen = false
  }

  // MARK: - Words

  /// `dashboard` as the menu draws it: each panel drawn on the menu, a tracker's hue by its place
  /// among today's rows.
  func dashboard(_ dashboard: DashboardToday) -> MenuDashboard {
    let words = PanelWords(locale: locale, calendar: calendar)
    let places = Dictionary(
      rows.map { ($0.id, $0.place) }, uniquingKeysWith: { first, _ in first })
    // A number the engine does not compute has nothing behind it, so it is left out, not shown
    // as missing; so is a chart of several series, which no card draws.
    let cards = dashboard.panels.enumerated()
      .filter {
        $1.drawn && $1.surfaces.contains("menu") && !Self.uncomputed($1) && $1.series.isEmpty
      }
      .map { index, panel in
        words.card(panel, id: "\(dashboard.name)-\(index)", place: places[panel.tracker] ?? index)
      }
    return MenuDashboard(name: dashboard.name, title: dashboard.title, cards: cards)
  }

  /// Whether a panel is one number the engine does not compute.
  static func uncomputed(_ panel: PanelToday) -> Bool {
    panel.uncertain && panel.bucket == nil && panel.text == nil
  }

  static func row(
    _ tracker: TrackerToday, place: Int, locale: Locale = .autoupdatingCurrent,
    now: Date = Date(timeIntervalSince1970: 0),
    calendar: Calendar = Calendar(identifier: .gregorian),
    kept: Set<String> = []
  ) -> TrackerRow {
    let goal = tracker.goal
    let running = tracker.running.map { timer in
      TimerWords(locale: locale, calendar: calendar)
        .running(timer, now: now, kept: kept.contains(timer.id))
    }
    var row = TrackerRow(
      id: tracker.slug, title: tracker.name, icon: tracker.icon, color: tracker.color,
      value: tracker.today?.text,
      lines: running.map { [$0.line] } ?? TodayLines(locale: locale).lines(tracker),
      fraction: goal?.level == true ? nil : goal?.fraction.map { min(max($0, 0), 1) },
      // A running timer keeps its row open, where its Stop is.
      hasGoal: goal != nil, done: goal?.state == .met && running == nil, place: place,
      actions: tracker.actions.filter(\.oneTap).map {
        .init(
          id: $0.id, title: UnitWords.amounts(in: $0.label), starts: $0.timer == .start)
      },
      sensitive: tracker.sensitive)
    row.running = running
    return row
  }

  /// The command that adds the app's CLI to Claude Code as an MCP server, its path quoted when it
  /// holds a space.
  static func connectCommand(helper: String) -> String {
    let path = helper.contains(" ") ? "'\(helper)'" : helper
    return "claude mcp add unicord -- \(path) mcp"
  }

  /// What the row says of a written entry. A stop that stayed on its start day says why the
  /// move was refused, in the words of its code in `spec/mcp/errors.json`; its warnings have no
  /// place in the one line the row gives an outcome.
  static func outcome(_ entry: LoggedEntry) -> WriteOutcome {
    switch entry.stayed {
    case nil:
      WriteOutcome(text: tr("Logged “\(entry.line)”"), failed: false)
    case .storageFailed?:
      WriteOutcome(
        text: tr("Stopped on its start day: Unicord couldn’t write to the disk."), failed: true)
    case _?:
      WriteOutcome(
        text: tr("Stopped on its start day: moving it would leave an invalid file."),
        failed: true)
    }
  }

  static func message(_ error: LibraryError) -> String {
    switch error {
    case .notFound(let name): tr("Nothing named “\(name)” exists.")
    case .invalidArguments(let name):
      name == "line" ? tr("Type something to log.") : tr("Give a value for “\(name)”.")
    case .validationFailed(let why): tr("Not saved: \(why)")
    case .nameUnavailable(let name): tr("“\(name)” is taken; choose another name.")
    case .folderBusy: tr("Another Unicord process is writing. Try again.")
    case .writeOvertaken: tr("Another change to the same file finished first. Try again.")
    case .dataFolderUnavailable(let why): tr("The data folder can’t be used: \(why)")
    case .storageFailed(let why): tr("Unicord couldn’t write to the disk: \(why)")
    }
  }
}
