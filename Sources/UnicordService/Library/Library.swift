import Foundation

/// The library the app and the CLI build on: one data folder, read as today's view of every
/// tracker, with logging and the built-in templates. Every call is safe from any task.
public protocol Library: AnyObject, Sendable {
  /// Every tracker with today's numbers, and every problem the folder holds.
  func snapshot() async -> LibrarySnapshot

  /// Appends one entry line, in the entry grammar, under today's heading of the tracker's log.
  /// A line holding a line end of any kind (`\n`, `\r` or another newline character) is refused
  /// with `validationFailed`, so a call never adds a heading or a second line; `perform` refuses
  /// the same of an action's line.
  func log(tracker: String, line: String) async throws(LibraryError) -> LoggedEntry

  /// Logs as `log` does, and says why a refused line was refused: the diagnostics binding it to the
  /// tracker raised. A library that does not bind lines refuses with no diagnostics.
  func record(tracker: String, line: String) async -> LogOutcome

  /// Writes the line the tracker's action declares.
  func perform(action: String, tracker: String) async throws(LibraryError) -> LoggedEntry

  /// The built-in templates that can be used.
  func templates() async -> [TemplateSummary]

  /// Creates a tracker from a template, with its parameters bound, and returns its slug.
  func useTemplate(_ id: String, params: [String: String]) async throws(LibraryError) -> String

  /// Creates a tracker from a template as `useTemplate(_:params:)` does, and in the same batch
  /// writes the panels the template brings where `panels` says.
  func useTemplate(_ id: String, params: [String: String], panels: PanelsTarget)
    async throws(LibraryError) -> String

  /// Fires once after each change to the folder, made by this library or by hand.
  func changes() -> AsyncStream<Void>

  /// Every dashboard with its panels computed as of now, in their `order`, then by name.
  func dashboards() async -> [DashboardToday]
}

extension Library {
  /// A library that reads no dashboards has none.
  public func dashboards() async -> [DashboardToday] { [] }

  public func record(tracker: String, line: String) async -> LogOutcome {
    do {
      return .written(try await log(tracker: tracker, line: line))
    } catch {
      return .refused(error, [])
    }
  }
}

/// What a log call did: the entry written, or the error with the diagnostics behind it.
public enum LogOutcome: Sendable, Equatable {
  case written(LoggedEntry)
  case refused(LibraryError, [EntryDiagnostic])
}

/// One diagnostic of an entry line: its code, the registry's message and severity
/// (`spec/format/diagnostics.json`), the part of the line it is about, and what to write instead
/// when one thing would do.
public struct EntryDiagnostic: Sendable, Equatable, Codable {
  public var code: String
  public var message: String
  public var severity: ProblemSummary.Severity
  public var part: String?
  public var fix: String?

  public init(
    code: String, message: String, severity: ProblemSummary.Severity, part: String? = nil,
    fix: String? = nil
  ) {
    self.code = code
    self.message = message
    self.severity = severity
    self.part = part
    self.fix = fix
  }
}

/// The positional value a written entry holds: the number and unit as written, and the number in
/// the tracker's unit, which is what it counts as.
public struct LoggedValue: Sendable, Equatable, Codable {
  public var number: Double?
  public var unit: String?
  public var counted: Double?
  public var status: String?

  public init(
    number: Double? = nil, unit: String? = nil, counted: Double? = nil, status: String? = nil
  ) {
    self.number = number
    self.unit = unit
    self.counted = counted
    self.status = status
  }
}

/// The whole folder as of one moment.
public struct LibrarySnapshot: Sendable, Equatable, Codable {
  public var folder: String
  public var trackers: [TrackerToday]
  public var problems: [ProblemSummary]

  public init(folder: String, trackers: [TrackerToday], problems: [ProblemSummary]) {
    self.folder = folder
    self.trackers = trackers
    self.problems = problems
  }
}

/// One tracker as it stands today.
public struct TrackerToday: Sendable, Equatable, Codable, Identifiable {
  public enum Kind: String, Sendable, Equatable, Codable {
    case point
    case session
  }

  public var slug: String
  public var name: String
  public var icon: String?
  /// The colour its file names (`color`, one of the format's eight), nil for none.
  public var color: String?
  public var sensitive: Bool
  public var kind: Kind
  /// Today's value, or nil when it is missing; missing is never zero.
  public var today: TodayValue?
  /// The goal shown first: the first that judges a day, else a week, else any other.
  public var goal: GoalToday?
  /// Every goal in force today, in the order the tracker writes them.
  public var goals: [GoalToday]
  /// The streak, when the tracker keeps one that is computed.
  public var streak: StreakToday?
  /// The metrics the tracker declares at the day or `now` level, as they stand today.
  public var metrics: [MetricToday] = []
  public var actions: [ActionSummary]
  public var problemCount: Int
  /// True when the definition is left out for its problems: it is listed, and nothing is
  /// computed for it or written to it until they are fixed.
  public var leftOut: Bool
  /// What its entries hold; nil for a tracker left out.
  public var schema: TrackerSchema?
  /// Its latest entry, which a form can log again; nil when it has none.
  public var last: LastEntry?

  public var id: String { slug }

  public init(
    slug: String, name: String, icon: String? = nil, color: String? = nil,
    sensitive: Bool = false, kind: Kind = .point, today: TodayValue? = nil, goal: GoalToday? = nil,
    goals: [GoalToday]? = nil, streak: StreakToday? = nil, actions: [ActionSummary] = [],
    problemCount: Int = 0, leftOut: Bool = false, schema: TrackerSchema? = nil
  ) {
    self.goals = goals ?? (goal.map { [$0] } ?? [])
    self.streak = streak
    self.leftOut = leftOut
    self.schema = schema
    self.slug = slug
    self.name = name
    self.icon = icon
    self.color = color
    self.sensitive = sensitive
    self.kind = kind
    self.today = today
    self.goal = goal
    self.actions = actions
    self.problemCount = problemCount
  }
}

/// What a tracker's entries hold, for an agent writing them: the positional value and every
/// named field with its kind, unit, bounds and options, the timing, and example lines.
public struct TrackerSchema: Sendable, Equatable, Codable {
  public struct Field: Sendable, Equatable, Codable {
    public var name: String
    public var kind: String
    public var unit: String?
    public var min: Double?
    public var max: Double?
    public var options: [String]?
    public var required: Bool
    /// The display name the spec gives (`label`), nil for none.
    public var label: String?
    /// A scale's words, one per point from `min` (`labels` as a list); empty for none.
    public var labels: [String] = []
    /// The quick values the spec gives (`presets`), as written.
    public var presets: [String] = []
    /// Whether a choice takes several options (`multiple`).
    public var multiple = false
    /// The units a quantity may be written in: its own, then the rest of its dimension's, as the
    /// tracker's and the folder's registries define them; empty for other kinds.
    public var units: [String] = []

    public init(
      name: String, kind: String, unit: String? = nil, min: Double? = nil, max: Double? = nil,
      options: [String]? = nil, required: Bool = false, label: String? = nil,
      labels: [String] = [], presets: [String] = [], multiple: Bool = false
    ) {
      self.name = name
      self.kind = kind
      self.unit = unit
      self.min = min
      self.max = max
      self.options = options
      self.required = required
      self.label = label
      self.labels = labels
      self.presets = presets
      self.multiple = multiple
    }
  }

  /// The positional value, nil when entries have none.
  public var value: Field?
  public var fields: [Field]
  /// `point` or `session`.
  public var timing: String
  /// Lines the tracker takes, from the template it was made from.
  public var examples: [String]
  /// The paths a form shows first (`quick_log`), in order; empty for none.
  public var quickLog: [String] = []
  /// Whether an entry may take a tag no group lists (`entry_tags.open`); nil when the tracker
  /// declares no `entry_tags`.
  public var tagsOpen: Bool?
  /// When the tracker's day starts (`day.rollover`), `HH:MM`; nil for midnight.
  public var rollover: String?

  public init(
    value: Field?, fields: [Field], timing: String, examples: [String] = [],
    quickLog: [String] = []
  ) {
    self.value = value
    self.fields = fields
    self.timing = timing
    self.examples = examples
    self.quickLog = quickLog
  }
}

/// A tracker's latest entry, as a form repeats it: its content without its time, its check, its
/// metadata tokens and its id, and the logical day it was logged on.
public struct LastEntry: Sendable, Equatable, Codable {
  /// The content to log again, in the entry grammar without `- `.
  public var line: String
  /// The logical day it was logged on, as `yyyy-mm-dd`.
  public var day: String

  public init(line: String, day: String) {
    self.line = line
    self.day = day
  }
}

/// A value as shown, with its number and unit when it has them.
public struct TodayValue: Sendable, Equatable, Codable {
  public var text: String
  public var number: Double?
  public var unit: String?

  public init(text: String, number: Double? = nil, unit: String? = nil) {
    self.text = text
    self.number = number
    self.unit = unit
  }
}

/// Progress toward the goal in force for the current period.
public struct GoalToday: Sendable, Equatable, Codable {
  public enum State: String, Sendable, Equatable, Codable {
    case met
    case open
    case missed
    case uncertain
  }

  /// The goal's name in the tracker file.
  public var name: String
  public var label: String
  /// How far along the period is, from 0 to 1, or nil when no fraction applies.
  public var fraction: Double?
  public var state: State
  /// Consecutive met periods up to today, or nil when no streak is computed.
  public var streak: Int?
  /// The value judged for the period so far, nil when it is missing or uncertain.
  public var value: TodayValue?
  /// The target in force, nil when the state is uncertain.
  public var target: TodayValue?
  /// What is left before the target while the period runs: for an `at_least` goal how far the
  /// value is below it, never negative; for an `at_most` goal the target less the value, negative
  /// once past it. Nil for a range, and when the state is uncertain.
  public var remaining: TodayValue?
  /// The period's last day, as `yyyy-mm-dd`; the value is so far until it ends.
  public var ends: String?
  /// How it judges, as the format writes it: `at_least`, `at_most`, `exactly` or `between`; nil
  /// for a target this reader cannot read.
  public var comparator: String?
  /// The period it judges, as `Display.period` writes it (`day`, `week`, `14 days`); nil for the
  /// lifetime.
  public var period: String?
  /// What it counts, as the format writes it: `value`, `entries`, `days`, `distinct` and so on.
  public var measure: String
  /// Whether the value judged is a level read on the day, such as a stock's reading, rather than
  /// an amount the period adds up.
  public var level: Bool
  /// For a goal judged day by day, the days of this week it met, and the days judged so far.
  public var daysMet: Int?
  public var daysJudged: Int?

  public init(
    name: String = "", label: String, fraction: Double? = nil, state: State, streak: Int? = nil,
    value: TodayValue? = nil, target: TodayValue? = nil, remaining: TodayValue? = nil,
    ends: String? = nil, comparator: String? = nil, period: String? = nil,
    measure: String = "value", level: Bool = false
  ) {
    self.comparator = comparator
    self.period = period
    self.measure = measure
    self.level = level
    self.name = name
    self.label = label
    self.fraction = fraction
    self.state = state
    self.streak = streak
    self.value = value
    self.target = target
    self.remaining = remaining
    self.ends = ends
  }
}

/// A tracker's streak as it stands today (`PLAN.md` §6.7): the run alive today, the longest run,
/// and the unit both count.
public struct StreakToday: Sendable, Equatable, Codable {
  /// Units in a row up to today, forgiven and paused units included but not counted.
  public var current: Int
  /// The longest run, earlier runs included.
  public var best: Int
  /// `day`, `week` or `month`.
  public var unit: String
  /// How many runs there have been, the one alive today included.
  public var runs: Int

  public init(current: Int, best: Int, unit: String, runs: Int) {
    self.current = current
    self.best = best
    self.unit = unit
    self.runs = runs
  }
}

/// One action a tracker declares.
public struct ActionSummary: Sendable, Equatable, Codable, Identifiable {
  public var id: String
  public var label: String
  /// True when one tap logs it, with nothing to fill in.
  public var oneTap: Bool

  public init(id: String, label: String, oneTap: Bool) {
    self.id = id
    self.label = label
    self.oneTap = oneTap
  }
}

/// One built-in template.
public struct TemplateSummary: Sendable, Equatable, Codable, Identifiable {
  public struct Param: Sendable, Equatable, Codable {
    public var name: String
    public var label: String
    /// The default, or nil when the person must give a value.
    public var defaultValue: String?
    /// The param's field kind, such as `count` or `quantity`; nil when the template names none.
    public var kind: String?
    /// The unit a bare number is in, for a quantity that declares one.
    public var unit: String?
    /// The values a choice takes, in order.
    public var options: [String] = []
    /// The one sentence the template gives to explain it (`help`).
    public var help: String?
    /// The period of the goal it sets, such as `day`, when it is a goal's threshold.
    public var period: String?
    /// Whether it may be left empty (`required: false`), which leaves out what it would fill.
    public var optional = false
    /// The words each option shows, in the order of `options` (`labels`); empty when it has none.
    public var optionLabels: [String] = []
    /// The condition on an earlier param under which it is asked (`ask_if`); nil when always.
    public var askIf: String?

    public init(
      name: String, label: String, defaultValue: String? = nil, kind: String? = nil,
      unit: String? = nil
    ) {
      self.name = name
      self.label = label
      self.defaultValue = defaultValue
      self.kind = kind
      self.unit = unit
    }
  }

  /// The template's reference, such as `pack/name@1`.
  public var id: String
  public var pack: String
  public var name: String
  public var summary: String
  public var params: [Param]
  /// The words the gallery shows: the template's icon name, what one tap logs (each action's
  /// label, with its value when that is an amount, or else its value's presets), up to two of
  /// its example lines without the leading `- `, and its pack's title, summary and icon.
  public var icon: String?
  /// The colour its tracker takes (`color`, one of the format's eight).
  public var color: String?
  public var presets: [String] = []
  public var examples: [String] = []
  public var packTitle: String?
  public var packSummary: String?
  public var packIcon: String?
  /// For a preset, the template it starts from, whose entry it follows; nil for a template.
  public var presetOf: String?
  /// How many panels it brings for a dashboard, before its switches are settled.
  public var panels = 0

  public init(id: String, pack: String, name: String, summary: String, params: [Param] = []) {
    self.id = id
    self.pack = pack
    self.name = name
    self.summary = summary
    self.params = params
  }
}

/// A template's condition on its params (`spec/format/template.md`, Switches): `{{p}}`, `!{{p}}`,
/// `{{p}} == word` or `{{p}} != word`.
public struct TemplateCondition: Sendable, Equatable {
  /// The param it names.
  public let name: String
  let negated: Bool
  /// `==` or `!=` with the word compared, or nil for a yes-or-no test.
  let comparison: String?
  let word: String

  /// The condition `text` writes, or nil for a text of another form.
  public init?(_ text: String) {
    var text = Substring(text.trimmingCharacters(in: .whitespaces))
    negated = text.hasPrefix("!")
    if negated { text = text.dropFirst() }
    guard text.hasPrefix("{{"), let close = text.firstRange(of: "}}") else { return nil }
    name = String(text[text.index(text.startIndex, offsetBy: 2)..<close.lowerBound])
    let rest = text[close.upperBound...].split(separator: " ")
    switch (negated, rest.count) {
    case (_, 0): (comparison, word) = (nil, "")
    case (false, 2) where ["==", "!="].contains(rest[0]):
      (comparison, word) = (String(rest[0]), String(rest[1]))
    default: return nil
    }
    guard !name.isEmpty, !name.contains(where: { $0 == "{" || $0 == "}" || $0 == " " }) else {
      return nil
    }
  }

  /// Whether it holds over `values` by param name, a name missing from them being empty.
  public func holds(_ values: [String: String]) -> Bool {
    let value = values[name] ?? ""
    switch comparison {
    case "==": return value == word
    case "!=": return value != word
    default: return negated == (value.isEmpty || value == "false")
    }
  }
}

/// One diagnostic in the folder.
public struct ProblemSummary: Sendable, Equatable, Codable {
  public enum Severity: String, Sendable, Equatable, Codable {
    case error
    case warning
  }

  /// The file's path relative to the data folder.
  public var path: String
  public var code: String
  public var message: String
  public var severity: Severity

  public init(path: String, code: String, message: String, severity: Severity) {
    self.path = path
    self.code = code
    self.message = message
    self.severity = severity
  }
}

/// What a log call wrote.
public struct LoggedEntry: Sendable, Equatable, Codable {
  public var tracker: String
  /// The line as written, without its line ending.
  public var line: String
  /// The logical day it was written under, as `yyyy-mm-dd`.
  public var day: String
  /// The positional value as bound, nil when the library does not bind lines.
  public var value: LoggedValue?
  /// Diagnostics of the line that did not keep it from being written.
  public var warnings: [EntryDiagnostic]

  public init(
    tracker: String, line: String, day: String, value: LoggedValue? = nil,
    warnings: [EntryDiagnostic] = []
  ) {
    self.tracker = tracker
    self.line = line
    self.day = day
    self.value = value
    self.warnings = warnings
  }
}

/// Why a library call did nothing. Each case carries its code from `spec/mcp/errors.json`.
public enum LibraryError: Error, Sendable, Equatable {
  /// No tracker, action or template by that name.
  case notFound(String)
  /// An argument cannot be used: a parameter without a value, or an empty line.
  case invalidArguments(String)
  /// The line or file would not read, so nothing was written.
  case validationFailed(String)
  /// The file the call would create already exists.
  case nameUnavailable(String)
  /// Another process holds the folder's lock.
  case folderBusy
  /// The file changed between reading and replacing it.
  case writeOvertaken(String)
  /// The data folder is missing or cannot be read.
  case dataFolderUnavailable(String)
  /// The disk refused the write.
  case storageFailed(String)

  /// The error code, as `spec/mcp/errors.json` names it.
  public var code: String {
    switch self {
    case .notFound: "not_found"
    case .invalidArguments: "invalid_arguments"
    case .validationFailed: "validation_failed"
    case .nameUnavailable: "name_unavailable"
    case .folderBusy: "folder_busy"
    case .writeOvertaken: "write_overtaken"
    case .dataFolderUnavailable: "data_folder_unavailable"
    case .storageFailed: "storage_failed"
    }
  }

  /// The subject the error is about, when it has one.
  public var detail: String? {
    switch self {
    case .notFound(let value), .invalidArguments(let value), .validationFailed(let value),
      .nameUnavailable(let value), .writeOvertaken(let value), .dataFolderUnavailable(let value),
      .storageFailed(let value):
      value
    case .folderBusy: nil
    }
  }
}

/// A metric as it stands today (`spec/engine/evaluation.md`): a day metric's value today, or on
/// the latest of the last 30 days that has one, and a `now` metric's value now.
public struct MetricToday: Sendable, Equatable, Codable {
  public var name: String
  public var label: String?
  /// Nil when missing, or when the engine does not compute the formula.
  public var value: TodayValue?
  /// The formula needs what the engine does not compute: no value is shown, and none is guessed.
  public var uncertain: Bool
  /// The day a day metric's value is from, as `yyyy-mm-dd`; nil for a `now` metric.
  public var day: String?

  public init(
    name: String, label: String? = nil, value: TodayValue? = nil, uncertain: Bool = false,
    day: String? = nil
  ) {
    self.name = name
    self.label = label
    self.value = value
    self.uncertain = uncertain
    self.day = day
  }
}
