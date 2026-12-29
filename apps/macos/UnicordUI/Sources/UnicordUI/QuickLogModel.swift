import Foundation
import Observation
import UnicordService

/// The quick-log panel's state over one library (`PLAN.md` §9.5): the line typed in its field,
/// the tracker it names, the form that line fills, and what logging it did. The field is the one
/// source of truth: its first word picks the tracker and the rest is a line in the entry grammar,
/// which `EntryForm` reads into the form; each change in the form writes the line back into the
/// field. What it logs goes through the library's `record`, the call `entry_record` makes, so the
/// panel logs exactly the line an agent would. Views only draw what it holds.
@MainActor @Observable public final class QuickLogModel {
  /// The panel's width in points, as the quick-log artboards draw it.
  public static let width: CGFloat = 480

  /// Every tracker that takes entries, in the library's order.
  public private(set) var trackers: [TrackerToday] = []
  /// What the field holds: a tracker's name, then the line.
  public var query = "" {
    didSet {
      guard query != oldValue else { return }
      outcome = nil
      if prefilled != nil, query != repeated { prefilled = nil }
      if picking { selected = min(selected, max(0, matches.count - 1)) }
    }
  }
  /// The tracker the arrow keys have on, among `matches` while picking.
  public private(set) var selected = 0
  /// What the last log did: written, or refused with its diagnostics, until the line changes.
  public private(set) var outcome: QuickLogOutcome?
  /// The day of the entry "Repeat last" copied in, until the line changes.
  public private(set) var prefilled: String?
  /// Whether a write is in flight.
  public private(set) var busy = false

  @ObservationIgnored private var repeated: String?
  @ObservationIgnored private let library: any Library
  @ObservationIgnored private let now: @Sendable () -> Date
  @ObservationIgnored private let calendar: Calendar
  @ObservationIgnored private let locale: Locale
  /// The writes in flight, so a test can wait for them.
  @ObservationIgnored public private(set) var pending: [Task<Void, Never>] = []

  /// A model over `library`; the clock and time zone set the time a line is logged at, and the
  /// locale how numbers and days read.
  public init(
    library: any Library, now: @escaping @Sendable () -> Date = { Date() },
    timeZone: TimeZone = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent
  ) {
    self.library = library
    self.now = now
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    calendar.locale = locale
    self.calendar = calendar
    self.locale = locale
  }

  /// Reads the trackers again; a tracker left out for its problems takes no entries.
  public func refresh() async {
    trackers = await library.snapshot().trackers.filter { !$0.leftOut }
    if picking { selected = min(selected, max(0, matches.count - 1)) }
  }

  /// Starts afresh, on `tracker`'s form when one is named, else on the list of trackers.
  public func open(tracker: String? = nil) {
    outcome = nil
    prefilled = nil
    selected = 0
    query =
      tracker.flatMap { name in trackers.first { $0.slug == name } }.map { $0.slug + " " }
      ?? ""
  }

  // MARK: - The field

  /// The field's first word, which names the tracker, and the line after it; nil until a space
  /// follows the first word.
  var head: (word: String, rest: String?) {
    let trimmed = query.drop { $0 == " " }
    guard let space = trimmed.firstIndex(of: " ") else { return (String(trimmed), nil) }
    return (String(trimmed[..<space]), String(trimmed[trimmed.index(after: space)...]))
  }

  /// The trackers the first word may name: those whose name or title starts with it, every
  /// tracker while it is empty.
  public var matches: [TrackerToday] {
    let word = head.word.lowercased()
    guard !word.isEmpty else { return trackers }
    return trackers.filter { tracker in
      tracker.slug.hasPrefix(word)
        || tracker.name.lowercased().split(separator: " ").first?.hasPrefix(word) == true
    }
  }

  /// The tracker the form logs to: the first word's match once a space follows it.
  public var chosen: TrackerToday? {
    guard head.rest != nil else { return nil }
    let word = head.word.lowercased()
    return trackers.first { $0.slug == word } ?? matches.first
  }

  /// Whether the panel lists trackers to pick from, rather than one tracker's form.
  public var picking: Bool { chosen == nil }

  /// How many trackers Recent lists at most, and how many days back it looks.
  static let recentCount = 3
  static let recentDays = 7

  /// The trackers to pick from, by section: those with a goal still open today first; then
  /// Recent, the others logged on one of the last seven days but not today, newest first, each
  /// with the day it was last logged; then the rest.
  public var sections: [QuickLogSection] {
    let picks = matches.map { tracker in
      QuickLogPick(
        row: MenuModel.row(tracker, place: trackers.firstIndex(of: tracker) ?? 0, locale: locale),
        line: nil)
    }
    let due = picks.filter { $0.row.hasGoal && !$0.row.done }
    let recent =
      matches.compactMap { tracker -> (QuickLogPick, String)? in
        guard let last = tracker.last?.day,
          let pick = picks.first(where: { $0.id == tracker.slug }),
          !due.contains(pick), let today = day(of: tracker), last < today,
          let first = shifted(today, by: -Self.recentDays), last >= first,
          let date = Self.date(last, calendar)
        else { return nil }
        let named = date.formatted(dayStyle)
        return (QuickLogPick(row: pick.row, line: tr("Last \(named)")), last)
      }
      .sorted { $0.1 > $1.1 }.prefix(Self.recentCount).map(\.0)
    let rest = picks.filter { pick in
      !due.contains(pick) && !recent.contains { $0.id == pick.id }
    }
    var sections: [QuickLogSection] = []
    if !due.isEmpty {
      let count = due.count
      sections.append(QuickLogSection(id: "due", title: tr("Due today · \(count)"), rows: due))
    }
    if !recent.isEmpty {
      sections.append(QuickLogSection(id: "recent", title: tr("Recent"), rows: Array(recent)))
    }
    if !rest.isEmpty {
      sections.append(QuickLogSection(id: "all", title: tr("All trackers"), rows: rest))
    }
    return sections
  }

  /// The tracker rows in the order the list draws them, which the arrow keys walk.
  var listed: [QuickLogPick] { sections.flatMap(\.rows) }

  /// The tracker row the arrow keys are on while picking.
  public var highlighted: String? {
    let rows = listed
    return rows.indices.contains(selected) ? rows[selected].id : nil
  }

  /// A day as the panel names it: "Mon 14 Dec", as the locale orders it.
  var dayStyle: Date.FormatStyle {
    var style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar)
      .weekday(.abbreviated).month(.abbreviated).day()
    style.timeZone = calendar.timeZone
    return style
  }

  /// The day `tracker` is on now, as `yyyy-mm-dd`: today's date, or yesterday's before the hour
  /// its day starts at.
  func day(of tracker: TrackerToday?) -> String? {
    let rollover = tracker?.schema?.rollover.flatMap { text -> Int? in
      let parts = text.split(separator: ":").compactMap { Int($0) }
      return parts.count == 2 ? parts[0] * 3600 + parts[1] * 60 : nil
    }
    let parts = calendar.dateComponents(
      [.year, .month, .day], from: now().addingTimeInterval(-Double(rollover ?? 0)))
    guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
    return String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// `day` moved by `days`, as `yyyy-mm-dd`.
  func shifted(_ day: String, by days: Int) -> String? {
    guard let date = Self.date(day, calendar),
      let moved = calendar.date(byAdding: .day, value: days, to: date)
    else { return nil }
    let parts = calendar.dateComponents([.year, .month, .day], from: moved)
    guard let year = parts.year, let month = parts.month, let day = parts.day else { return nil }
    return String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// The row the form's tracker draws as, with its place's hue and today's line.
  public var chosenRow: TrackerRow? {
    chosen.map { MenuModel.row($0, place: trackers.firstIndex(of: $0) ?? 0, locale: locale) }
  }

  /// The arrow keys: while picking, the next or previous tracker in the list; on a form, the
  /// next or previous tracker of all, keeping the line.
  public func move(_ step: Int) {
    if picking {
      let count = listed.count
      guard count > 0 else { return }
      selected = (selected + step + count) % count
      return
    }
    guard let chosen, let index = trackers.firstIndex(of: chosen), !trackers.isEmpty else {
      return
    }
    let next = trackers[(index + step + trackers.count) % trackers.count]
    query = next.slug + " " + (head.rest ?? "")
  }

  /// Opens `tracker`'s form, keeping nothing typed after its name.
  public func choose(_ tracker: String) {
    guard let found = trackers.first(where: { $0.slug == tracker }) else { return }
    query = found.slug + " "
  }

  // MARK: - The form

  /// The line after the tracker's name, read into the form; nil while it does not read.
  public var form: EntryForm? {
    guard let chosen, let rest = head.rest else { return nil }
    return EntryForm.read(rest, schema: chosen.schema)
  }

  /// Whether the form's tracker logs sessions, which take a start and an end.
  public var session: Bool { chosen?.schema?.timing == "session" || chosen?.kind == .session }

  /// The form's controls: the value, then the tracker's `quick_log` fields when it names any,
  /// else all of its fields, with every required field and every field the line already holds.
  public var controls: [QuickLogControl] {
    guard let schema = chosen?.schema else { return [] }
    let given = Set(form?.fields.map(\.name) ?? [])
    let first = schema.quickLog.filter { $0 != "value" }
    let shown =
      first.isEmpty
      ? schema.fields
      : first.compactMap { name in schema.fields.first { $0.name == name } }
        + schema.fields.filter {
          !first.contains($0.name) && ($0.required || given.contains($0.name))
        }
    return (schema.value.map { [$0] } ?? []).map { QuickLogControl(field: $0, value: true) }
      + shown.map { QuickLogControl(field: $0, value: false) }
  }

  /// The text of `field`'s control: the number alone when its unit is one the unit select
  /// offers, which shows beside the field.
  public func value(_ field: String) -> String {
    let text = form?.field(field) ?? ""
    guard let unit = writtenUnit(field) else { return text }
    return String(text.dropLast(unit.count + 1))
  }

  /// Gives the form's `field` the text `value` and writes the line back into the field. A bare
  /// number given to a field with a unit takes the unit shown beside it.
  public func set(_ field: String, to value: String) {
    let text = value.trimmingCharacters(in: .whitespaces)
    let written = Self.number(text) != nil ? unit(field).map { text + " " + $0 } ?? text : text
    rewrite { $0.set(field, to: written) }
  }

  /// The unit shown beside `field`'s number: the one its value is written in, else the field's
  /// own; nil for a kind without one.
  public func unit(_ field: String) -> String? {
    guard let spec = spec(field), ["quantity", "count"].contains(spec.kind) else { return nil }
    return writtenUnit(field) ?? spec.unit
  }

  /// Writes `field`'s number in `unit`.
  public func setUnit(_ field: String, to unit: String) {
    let number = value(field)
    guard Self.number(number) != nil else { return }
    rewrite { $0.set(field, to: number + " " + unit) }
  }

  /// A preset chip: for an amount, added to the number in the field when both are in one unit,
  /// else given in its place.
  public func usePreset(_ field: String, _ preset: String) {
    let words = preset.split(separator: " ").map(String.init)
    guard let spec = spec(field), ["quantity", "count"].contains(spec.kind),
      let amount = words.first.flatMap(Self.number),
      let current = Self.number(value(field)),
      (words.count > 1 ? words[1] : spec.unit) == unit(field)
    else { return rewrite { $0.set(field, to: preset) } }
    let sum = (current + amount).formatted(
      .number.grouping(.never).locale(Locale(identifier: "en")))
    set(field, to: sum)
  }

  /// What a preset chip reads: an amount as "+250", anything else as written.
  public func presetLabel(_ field: String, _ preset: String) -> String {
    guard let spec = spec(field), ["quantity", "count"].contains(spec.kind),
      let number = preset.split(separator: " ").first.map(String.init), Self.number(number) != nil
    else { return preset }
    return "+" + number
  }

  private func spec(_ field: String) -> TrackerSchema.Field? {
    controls.first(where: { $0.id == field })?.field
  }

  /// The unit `field`'s value is written in, when it is one the field may take.
  private func writtenUnit(_ field: String) -> String? {
    guard let spec = spec(field), ["quantity", "count"].contains(spec.kind) else { return nil }
    let words = (form?.field(field) ?? "").split(separator: " ").map(String.init)
    guard words.count == 2, Self.number(words[0]) != nil else { return nil }
    let units = spec.units.isEmpty ? spec.unit.map { [$0] } ?? [] : spec.units
    return units.contains(words[1]) ? words[1] : nil
  }

  /// A number as the entry grammar writes it, nil for any other text.
  static func number(_ text: String) -> Double? {
    text.isEmpty ? nil : Double(text.replacingOccurrences(of: ",", with: ""))
  }

  /// Gives the form's note the text `note`.
  public func setNote(_ note: String) {
    rewrite { $0.note = note.isEmpty ? nil : note }
  }

  /// Whether the form shows its Note row: when the line has a note, or the form has room, with
  /// only a value to give. A note can always be typed after `//`.
  public var noteShown: Bool {
    form?.note != nil || (!session && controls.count <= 1)
  }

  /// Whether the form shows its Tags row: when the line has tags or the tracker declares them.
  public var tagsShown: Bool {
    form?.tags.isEmpty == false || chosen?.schema?.tagsOpen != nil
  }

  /// Whether a tag no group lists may be added: unless the tracker closes its tags.
  public var tagsOpen: Bool { chosen?.schema?.tagsOpen != false }

  /// Adds `tag`, written with or without its `#`, to the line's tags.
  public func addTag(_ tag: String) {
    let word = tag.trimmingCharacters(in: .whitespaces).drop { $0 == "#" }
    guard !word.isEmpty, !word.contains(" ") else { return }
    rewrite { form in
      if !form.tags.contains("#" + word) { form.tags.append("#" + word) }
    }
  }

  /// The instants a session's span covers, as the engine places it under the tracker's day.
  var spanInstants: Range<Int>? {
    guard let chosen, let form, let day = day(of: chosen) else { return nil }
    return form.span(
      day: day, zone: calendar.timeZone.identifier, rollover: chosen.schema?.rollover,
      now: Int(now().timeIntervalSince1970 * 1000))
  }

  /// The days a session's start and end fall on, "Tue 15 Dec", nil while it has none.
  public var spanDays: (start: String, end: String)? {
    guard let range = spanInstants else { return nil }
    let date = { (ms: Int) in Date(timeIntervalSince1970: Double(ms) / 1000) }
    return (date(range.lowerBound).formatted(dayStyle), date(range.upperBound).formatted(dayStyle))
  }

  /// How long a session's span is, "7h 25m", nil while it has none.
  public var spanLength: String? {
    guard let range = spanInstants else { return nil }
    let formatter = DateComponentsFormatter()
    formatter.allowedUnits = [.hour, .minute]
    formatter.unitsStyle = .abbreviated
    formatter.zeroFormattingBehavior = .dropAll
    var calendar = self.calendar
    calendar.locale = locale
    formatter.calendar = calendar
    return formatter.string(from: Double(range.count) / 1000)
  }

  /// How the line typed was read, as chips: the tracker its first word names, a session's span
  /// with its length, and the words that became the note. Nil when the line holds neither a span
  /// nor a note, so there is nothing to say.
  public var readAs: [String]? {
    guard let chosen, let form, form.note != nil || spanInstants != nil else { return nil }
    var chips = [head.word + " → " + chosen.name]
    if let when = form.when, let length = spanLength { chips.append(when + " → " + length) }
    if let note = form.note { chips.append(tr("\(note) → note")) }
    return chips
  }

  /// Gives a session's start or end a clock, writing the span the two make.
  public func setSpan(start: String? = nil, end: String? = nil) {
    let span = self.span
    let from = (start ?? span.start).trimmingCharacters(in: .whitespaces)
    let to = (end ?? span.end).trimmingCharacters(in: .whitespaces)
    rewrite { $0.when = from.isEmpty && to.isEmpty ? nil : from + ".." + to }
  }

  /// A session's start and end as the line writes them, empty when it has none.
  public var span: (start: String, end: String) {
    guard let when = form?.when, let range = when.range(of: "..") else {
      return (form?.when ?? "", "")
    }
    return (String(when[..<range.lowerBound]), String(when[range.upperBound...]))
  }

  private func rewrite(_ change: (inout EntryForm) -> Void) {
    guard let chosen, var form else { return }
    change(&form)
    let line = form.line(schema: chosen.schema)
    query = chosen.slug + " " + line
  }

  /// "Repeat last": copies the tracker's latest entry into the form, without its time.
  public func repeatLast() {
    guard let chosen, let last = chosen.last else { return }
    let text = chosen.slug + " " + last.line
    query = text
    repeated = text
    prefilled = last.day
  }

  /// Whether "Repeat last" is offered: the tracker has an entry and nothing is typed yet, or the
  /// form holds the entry it copied.
  public var repeatOffered: Bool {
    chosen?.last != nil
      && (head.rest?.trimmingCharacters(in: .whitespaces).isEmpty == true
        || prefilled != nil)
  }

  /// "Prefilled from Monday 14 Dec", while the form holds the entry "Repeat last" copied.
  public var prefilledLine: String? {
    guard let prefilled, let date = Self.date(prefilled, calendar) else { return nil }
    var style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar)
      .weekday(.wide).month(.abbreviated).day()
    style.timeZone = calendar.timeZone
    let day = date.formatted(style)
    return tr("Prefilled from \(day)")
  }

  static func date(_ day: String, _ calendar: Calendar) -> Date? {
    let parts = day.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }

  // MARK: - The line

  /// The clock a point logged now is written at, `HH:MM` in the panel's zone.
  var clock: String {
    let parts = calendar.dateComponents([.hour, .minute], from: now())
    let pad = { (value: Int?) in String(format: "%02d", value ?? 0) }
    return pad(parts.hour) + ":" + pad(parts.minute)
  }

  /// "today at 23:25": when a point without a time of its own is logged.
  public var whenLine: String {
    form?.when.map { tr("at \($0)") } ?? tr("today at \(clock)")
  }

  /// The line the panel logs: the form written back, with the clock now when a point has no time
  /// of its own; the line as typed while it does not read. Nil while there is nothing to log.
  public var line: String? {
    guard let chosen, let rest = head.rest else { return nil }
    guard let form else {
      let typed = rest.trimmingCharacters(in: .whitespaces)
      return typed.isEmpty ? nil : typed
    }
    var written = form
    if written.when == nil, !session { written.when = clock }
    // A bare amount is written in the unit it reads in, so the line says what it means.
    if let value = written.value, Self.number(value) != nil, let unit = unit("value") {
      written.value = value + " " + unit
    }
    let line = written.line(schema: chosen.schema)
    return line == clock && chosen.schema?.value != nil ? nil : line
  }

  /// What the line logs, in words: an amount added ("+500 mL Water"), a rating of its scale with
  /// its word and tags ("Day 4 of 5 · Good · #calm"), or a session's length and ends ("Sleep 7h
  /// 25m · Wed 23:40 to Thu 07:05"). Nil for other lines and while the line does not read.
  public var summary: String? {
    guard let chosen, let form, line != nil else { return nil }
    let name = chosen.name
    var parts: [String] = []
    if session {
      guard let length = spanLength, let range = spanInstants else { return nil }
      var style = Date.FormatStyle(
        date: .omitted, time: .omitted, locale: locale, calendar: calendar
      ).weekday(.abbreviated)
      style.timeZone = calendar.timeZone
      let date = { (ms: Int) in Date(timeIntervalSince1970: Double(ms) / 1000) }
      let start = date(range.lowerBound).formatted(style) + " " + span.start
      let end = date(range.upperBound).formatted(style) + " " + span.end
      parts = [name + " " + length, tr("\(start) to \(end)")]
    } else if let control = controls.first(where: \.value), let given = form.value {
      switch control.field.kind {
      case "quantity", "count":
        let amount = unit(control.id).map { value(control.id) + " " + $0 } ?? given
        parts = ["+" + amount + " " + name]
      case "scale":
        guard let point = control.points.first(where: { $0.value == given }),
          let top = control.points.last?.value
        else { return nil }
        parts = [tr("\(name) \(given) of \(top)")]
        if let word = point.label { parts.append(word.capitalizedFirst) }
      default: return nil
      }
    } else {
      return nil
    }
    parts += form.tags
    return parts.joined(separator: " · ")
  }

  /// The diagnostics of the last refusal that are about `field`'s value, or about the line as a
  /// whole for nil.
  public func problems(_ field: String?) -> [EntryDiagnostic] {
    guard let outcome, outcome.failed else { return [] }
    let named = Set(controls.filter { !$0.value }.map(\.id))
    return outcome.diagnostics.filter { diagnostic in
      let part = diagnostic.part ?? ""
      let owner = part.split(separator: "=").first.map(String.init).flatMap {
        part.contains("=") && named.contains($0) ? $0 : nil
      }
      let valueText = form?.value ?? ""
      let isValue = owner == nil && !part.isEmpty && valueText.contains(part)
      switch field {
      case "value"?: return isValue
      case let name?: return owner == name
      case nil: return owner == nil && !isValue
      }
    }
  }

  /// Writes a diagnostic's fix in place of the part it is about.
  public func useFix(_ diagnostic: EntryDiagnostic) {
    guard let part = diagnostic.part, let fix = diagnostic.fix, let range = query.range(of: part)
    else { return }
    query.replaceSubrange(range, with: fix)
  }

  // MARK: - Logging

  /// Logs the line; `done` hears whether it was written, so the panel closes or empties for the
  /// next line. A refused line stays with its diagnostics under the fields they are about.
  public func log(done: @escaping @MainActor (Bool) -> Void = { _ in }) {
    guard !busy, let chosen, let line else { return }
    busy = true
    let library = library
    let slug = chosen.slug
    let task = Task { [weak self] in
      let outcome = await library.record(tracker: slug, line: line)
      guard let self else { return }
      self.busy = false
      switch outcome {
      case .written(let entry):
        self.query = slug + " "
        self.outcome = QuickLogOutcome(
          text: tr("Logged “\(entry.line)”"), failed: false, diagnostics: entry.warnings)
        done(true)
      case .refused(let error, let diagnostics):
        self.outcome = QuickLogOutcome(
          text: MenuModel.message(error), failed: true, diagnostics: diagnostics)
        done(false)
      }
      await self.refresh()
    }
    pending.append(task)
  }

  /// Waits until every write started from the panel has finished.
  public func settle() async {
    while let next = pending.first {
      await next.value
      pending.removeFirst()
    }
  }
}

/// One section of the trackers to pick from.
public struct QuickLogSection: Identifiable, Equatable, Sendable {
  public let id: String
  public let title: String
  public let rows: [QuickLogPick]
}

/// One tracker to pick: its row, and the line it shows in place of today's, if any.
public struct QuickLogPick: Identifiable, Equatable, Sendable {
  public let row: TrackerRow
  public let line: String?

  public var id: String { row.id }
}

/// One control of the form: a field of the tracker's, or its positional value.
public struct QuickLogControl: Identifiable, Equatable, Sendable {
  public let field: TrackerSchema.Field
  /// Whether it is the positional value, which the line writes without a name.
  public let value: Bool

  public var id: String { value ? "value" : field.name }

  /// What the control is labelled: the field's label, else for the value a word for its kind,
  /// else the field's name.
  public var label: String {
    if let label = field.label { return label }
    guard value else { return field.name.replacing("_", with: " ").capitalizedFirst }
    switch field.kind {
    case "quantity", "count": return tr("Amount")
    case "duration": return tr("Length")
    case "scale": return tr("Rating")
    case "check": return tr("Done")
    case "choice": return tr("Choice")
    default: return tr("Value")
    }
  }

  /// A scale's points from its minimum to its maximum, each with its word when it has one; empty
  /// for a scale of more than eleven points, which takes a field.
  public var points: [(value: String, label: String?)] {
    guard field.kind == "scale", let low = field.min, let high = field.max, high >= low,
      high - low <= 10, low == low.rounded(), high == high.rounded()
    else { return [] }
    return (Int(low)...Int(high)).enumerated().map { index, point in
      (String(point), field.labels.indices.contains(index) ? field.labels[index] : nil)
    }
  }
}

/// What a log from the panel did.
public struct QuickLogOutcome: Equatable, Sendable {
  public let text: String
  public let failed: Bool
  /// The diagnostics of the line: why it was refused, or the warnings it was written with.
  public let diagnostics: [EntryDiagnostic]
}

extension String {
  /// The text with its first letter in capitals.
  var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
