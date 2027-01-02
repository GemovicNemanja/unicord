import UnicordEngine
import UnicordFormat

/// The written forms the library shows numbers in: the format's own spellings of numbers, units,
/// durations and statuses, never sentences.
enum Display {
  static func value(_ number: Double, _ rules: TrackerRules) -> TodayValue {
    switch rules.kind {
    case .duration: TodayValue(text: duration(number), number: number, unit: "s")
    case .check: TodayValue(text: number > 0 ? "done" : "failed", number: number)
    default:
      TodayValue(
        text: rules.unit.map { "\(self.number(number)) \($0)" } ?? self.number(number),
        number: number, unit: rules.unit)
    }
  }

  /// The comparator, target and period, as `≥ 2000 mL / day`, `≥ 8 entries / day` or
  /// `≥ 30 distinct book / year`; a lifetime goal has no period.
  static func goal(_ standing: GoalStanding, _ rules: TrackerRules) -> String {
    let bound: String =
      switch standing.comparator {
      case .atLeast(let value): "≥ " + amount(value, standing)
      case .atMost(let value): "≤ " + amount(value, standing)
      case .exactly(let value): "= " + amount(value, standing)
      case .between(let low, let high): number(low) + "–" + amount(high, standing)
      case nil: standing.name
      }
    return period(standing.period).map { bound + " / " + $0 } ?? bound
  }

  /// A comparator as the format writes its key.
  static func comparator(_ comparator: GoalVersion.Comparator?) -> String? {
    switch comparator {
    case .atLeast: "at_least"
    case .atMost: "at_most"
    case .exactly: "exactly"
    case .between: "between"
    case nil: nil
    }
  }

  /// An amount a goal judges, in its written form: `2000 mL`, `8 entries`, `3 days`,
  /// `2 distinct book` or a duration.
  static func amount(_ value: Double, _ standing: GoalStanding) -> String {
    let written = number(value)
    switch standing.measure {
    case .entries: return written + (value == 1 ? " entry" : " entries")
    case .days: return written + (value == 1 ? " day" : " days")
    case .distinct: return written + " distinct " + (standing.field ?? "value")
    case .value, .slope, .minGap: break
    }
    if standing.duration { return value < 0 ? "-" + duration(-value) : duration(value) }
    if standing.daysDone { return written + (value == 1 ? " day" : " days") }
    return standing.unit.map { "\(written) \($0)" } ?? written
  }

  /// An amount a goal judges as a value: its written form, its number and its unit.
  static func goalValue(_ value: Double?, _ standing: GoalStanding) -> TodayValue? {
    guard let value else { return nil }
    let counts = standing.measure != .value || standing.daysDone
    return TodayValue(
      text: amount(value, standing), number: value,
      unit: standing.duration ? "s" : counts ? nil : standing.unit)
  }

  /// A goal's period as written: `day`, `week`, `month`, `quarter`, `year`, or `14 days` for runs
  /// of days; nil for the lifetime.
  static func period(_ period: GoalVersion.Period?) -> String? {
    switch period {
    case .calendar(.lifetime): nil
    case .calendar(let calendar): calendar.rawValue
    case .everyDays(let days, _): days == 1 ? "day" : "\(days) days"
    case nil: "period"
    }
  }

  /// A number with at most two decimals; one too large for a whole number is written as Swift
  /// writes a `Double`, so no value ever traps.
  /// A formula's value in its written form: a duration compact, a time of day `HH:MM`, an
  /// instant as its date and time in `zone`; nil when it is missing, uncertain or a list.
  static func formula(_ value: FormulaValue, _ metric: Metric, _ zone: Zone) -> TodayValue? {
    func clock(_ seconds: Int) -> String {
      let minutes = seconds / 60
      return (minutes / 60 < 10 ? "0" : "") + "\(minutes / 60):" + (minutes % 60 < 10 ? "0" : "")
        + "\(minutes % 60)"
    }
    switch value {
    case .number(var number, let unit):
      if let digits = metric.precision {
        let scale = (0..<max(0, digits)).reduce(1.0) { scale, _ in scale * 10 }
        number = (number * scale).rounded() / scale
      }
      if unit == "s" { return TodayValue(text: duration(number), number: number, unit: "s") }
      let text = self.number(number)
      return TodayValue(text: unit.map { "\(text) \($0)" } ?? text, number: number, unit: unit)
    case .bool(let flag): return TodayValue(text: flag ? "true" : "false", number: flag ? 1 : 0)
    case .text(let text): return TodayValue(text: text)
    case .date(let day): return TodayValue(text: day.description)
    case .clock(let seconds):
      return TodayValue(text: clock(seconds), number: Double(seconds), unit: "s")
    case .instant(let milliseconds):
      let wall = zone.wallClock(at: Instant(milliseconds: milliseconds))
      return TodayValue(text: "\(wall.day) \(clock(wall.time.seconds))")
    // A list of options has no one value to show.
    case .list, .null, .uncertain: return nil
    }
  }

  static func number(_ value: Double) -> String {
    guard value.isFinite, abs(value) < 1e15 else { return String(value) }
    if value == value.rounded() { return String(Int(value)) }
    let hundredths = (value * 100).rounded() / 100
    return hundredths == hundredths.rounded() ? String(Int(hundredths)) : String(hundredths)
  }

  /// Seconds in the written form of a duration: `1h30m`, `45m`, `20s`.
  static func duration(_ seconds: Double) -> String {
    guard seconds.isFinite, abs(seconds) < 1e15 else { return number(seconds) + "s" }
    let whole = Int(seconds.rounded())
    let (hours, minutes, rest) = (whole / 3600, whole / 60 % 60, whole % 60)
    var text = ""
    if hours > 0 { text += "\(hours)h" }
    if minutes > 0 { text += "\(minutes)m" }
    if rest > 0 || text.isEmpty { text += "\(rest)s" }
    return text
  }
}

/// A tracker's one-tap actions (`spec/format/actions.md`): the ones it declares, else the ones its
/// roles derive. An action this library cannot write in one tap is listed with `oneTap` false.
struct Action {
  /// What a one-tap action writes: an entry's content, a session timer started with the content
  /// beside its time, or the running timer stopped.
  enum Write: Equatable {
    case line(String)
    case start(String)
    case stop
  }

  let summary: ActionSummary
  /// What the action writes; nil when it needs the quick-log panel.
  let write: Write?

  /// The actions of a tracker whose formulas, at now, say which of its slots are due today;
  /// `running` says a session timer of this device runs for it, which trades every start for Stop
  /// (`spec/format/actions.md`, Derived actions).
  static func list(
    _ tracker: Value, _ rules: TrackerRules, _ formulas: Formulas, running: Bool = false
  ) -> [Action] {
    let required = (tracker["fields"]?.members ?? []).filter { $0.value["required"]?.bool == true }
      .map(\.key)
    let stop = Action(id: "stop", label: "Stop", write: .stop)
    // A start on an `exclusive` tracker also ends the running sessions of its group in the same
    // batch (`edits.md`, Exclusive sessions), which this library does not write: not one-tap.
    let exclusive = rules.session && tracker["exclusive"].map { $0.bool != false } == true
    if let declared = tracker["actions"]?.items {
      guard rules.session, running else {
        return declared.compactMap { declaredAction($0, required: required, exclusive: exclusive) }
      }
      // A running timer is stopped from the row that started it: each start gives way to Stop,
      // which comes first and takes the id `stop` over a declared action of that id.
      return [stop]
        + declared.filter { $0["start"] == nil && $0["id"]?.string != "stop" }.compactMap {
          declaredAction($0, required: required, exclusive: exclusive)
        }
    }
    if rules.session {
      guard !running else { return [stop] }
      return required.isEmpty && !exclusive
        ? [Action(id: "start", label: "Start", write: .start(""))]
        : [Action(id: "start", label: "Start", write: nil, starts: true)]
    }
    guard required.isEmpty || rules.kind == .occurrence else { return [] }
    if rules.partition == nil,
      rules.schedule?.version(on: formulas.history.today)?.slots.isEmpty == false
    {
      return slots(tracker, rules, formulas)
    }
    // A primary that is a named field is written by its name, its value quoted when it holds a
    // space.
    let named = rules.path.map { path in { (value: String) in "\(path)=" + quoted(value) } }
    func preset(_ index: Int, _ preset: String) -> Action {
      Action(id: "preset-\(index + 1)", label: preset, content: named?(preset) ?? preset)
    }
    switch rules.kind {
    case .check where rules.path == nil: return [Action(id: "done", label: "done", content: "done")]
    case .count:
      return [Action(id: "plus-one", label: "+1", content: named?("1") ?? "1")]
        + rules.presets.prefix(2).enumerated().map(preset)
    case .quantity,
      .duration where rules.path != "dur":
      return rules.presets.enumerated().map(preset)
    case .occurrence:
      return required.isEmpty ? [Action(id: "log-now", label: "now", content: "")] : []
    case .check, .duration, .scale, .position, .other: return []
    }
  }

  /// One check per slot due today, named by its clock (`slot-0800`). It logs in one tap only when
  /// repeating the last entry writes `done` alone: a `check` primary and no other field.
  private static func slots(_ tracker: Value, _ rules: TrackerRules, _ formulas: Formulas)
    -> [Action]
  {
    let done = rules.kind == .check && rules.path == nil && tracker["fields"] == nil
    return (formulas.slots(on: formulas.history.today) ?? []).map { slot in
      let minutes = slot.time.seconds / 60
      let (hours, rest) = (minutes / 60, minutes % 60)
      let clock = (hours < 10 ? "0" : "") + "\(hours):" + (rest < 10 ? "0" : "") + "\(rest)"
      return Action(
        id: "slot-" + clock.replacing(":", with: ""), label: clock, content: done ? "done" : nil)
    }
  }

  init(id: String, label: String, content: String?) {
    self.init(id: id, label: label, write: content.map(Write.line))
  }

  init(id: String, label: String, write: Write?, starts: Bool = false) {
    let timer: ActionSummary.Timer? =
      switch write {
      case .start: .start
      case .stop: .stop
      case .line: nil
      case nil: starts ? .start : nil
      }
    summary = ActionSummary(id: id, label: label, oneTap: write != nil, timer: timer)
    self.write = write
  }

  /// The entry content of a line action; nil for a timer or an action that needs the panel.
  var content: String? {
    if case .line(let content) = write { content } else { nil }
  }

  private static func declaredAction(_ action: Value, required: [String], exclusive: Bool)
    -> Action?
  {
    guard let id = action["id"]?.string else { return nil }
    let label = action["label"]?.string ?? id
    let unsupported = ["repeat", "for", "entries", "toggle", "pending", "children"]
    let fields = action["fields"]?.members ?? []
    let missing = required.contains { name in !fields.contains { $0.key == name } }
    // `start: true` starts a timer; a maximum or a switch needs what this library does not write.
    let start = action["start"]
    guard !unsupported.contains(where: { action[$0] != nil }), !missing,
      start == nil || (start?.bool == true && !exclusive)
    else {
      return Action(id: id, label: label, write: nil, starts: start != nil)
    }
    var parts: [String] = []
    if let value = action["value"].flatMap({ $0.string ?? written($0) }) { parts.append(value) }
    parts += fields.compactMap { member in written(member.value).map { "\(member.key)=\($0)" } }
    parts += (action["tags"]?.items ?? []).compactMap(\.string).map { "#" + $0 }
    if let note = action["note"]?.string { parts.append("// " + note) }
    let content = parts.joined(separator: " ")
    return Action(id: id, label: label, write: start == nil ? .line(content) : .start(content))
  }

  /// A YAML value in its written form on a line; a text with a space is quoted.
  private static func written(_ value: Value) -> String? {
    if let number = value.number { return Display.number(number) }
    if let bool = value.bool { return bool ? "true" : "false" }
    guard let text = value.string else { return nil }
    return quoted(text)
  }

  /// A text as a line writes it: quoted when it holds a space or a quote.
  private static func quoted(_ text: String) -> String {
    guard text.contains(" ") || text.contains("\"") else { return text }
    let escaped = text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"")
    return "\"" + escaped + "\""
  }
}
