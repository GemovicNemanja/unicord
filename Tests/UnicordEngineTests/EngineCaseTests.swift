import Foundation
import KeelFixtures
import Testing
import UnicordFormat

@testable import UnicordEngine

/// The `goal`, `streak`, `evaluate`, `series`, `today` and `panel` cases the engine does not compute yet, each named `<case>` or
/// `<case>/<variant>`. Each must exist, and must still fail: one that passes is taken out.
let engineCasesAheadOfCode: Set<String> = [
  // Universes and archived items.
  "archived-item-leaves-universe",
  "archived-item-leaves-universe/filtered-firsts",
  // Today rows per partition with their goals.
  "all-goals-met-per-partition",
  // Windowed counts and split sessions.
  "split-session/present-on-both-days",
  "windowed-count-counts-days",
  // Formulas: the standard defines.
  "standard-calendar-rules",
  "standard-dates",
  "standard-distance",
  "standard-iso-weeks",
  "standard-maps-and-shares",
  "standard-next-workdays",
  "standard-order-statistics",
  "standard-ranges-and-workdays",
  "standard-trigonometry",
  "standard-whole-months",
  // Formulas: functions, levels and scopes the evaluator does not compute.
  "inclusive-bounds/bucket-end",
  "lookup-outside-the-table",
  "next-reads-the-following-entry",
  "percentile-and-sample-statistics",
  "prev-chain-and-backfill",
  "prev-chain-and-backfill/backfill-invalidates-the-suffix",
  "reducers-of-nothing",
  "time-field-on-untimed-and-timed-entries",
  "weekday-and-calendar-numbers",
  "zone-of-date-and-hour",
  // Series: rates, units written without a space, splits, partitions and scans.
  "all-value-of-a-partitioned-metric",
  "all-value-of-a-partitioned-metric/mean-of-partitions",
  "all-value-of-a-partitioned-metric/one-partition",
  "all-value-of-a-partitioned-metric/partition-without-data",
  "converted-amounts-at-minor-unit",
  "partition-name-bound-without-entries",
  "partition-name-bound-without-entries/all-defaults-to-sum",
  "scan-carries-state-per-day",
  "split-session",
  "split-session/attributed-to-the-start",
  "split-session/duration-split",
]

// Every `goal`, `streak`, `evaluate`, `series`, `today` and `panel` case of the engine manifests, and each of their variants,
// run through the real parser into the engine's judgement and formulas (spec/engine/fixtures.md). Cases of other calls are
// run by the suites that compute them.
@Suite struct EngineCaseTests {
  static let calls: Set<String> = ["goal", "streak", "evaluate", "series", "today", "panel"]

  static func groups() throws -> [String] {
    let folder = try SpecFolder.enclosing().path("engine/fixtures")
    return try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".json") && $0 != "time.json" }
      .map { String($0.dropLast(".json".count)) }.sorted()
  }

  /// Every run of a manifest whose call this suite computes, by its name.
  static func runs(_ group: String) throws -> [(String, EngineRun, JSONValue)] {
    let manifest = try SpecFolder.enclosing().manifest(area: "engine", group: group)
    var runs: [(String, EngineRun, JSONValue)] = []
    for item in manifest.cases {
      let input = try JSONValue(parsing: item.inputBytes(), path: item.name)
      let base = EngineRun(
        context: try need(input.object), query: try need(item["query"]?.object),
        precision: item["precision"]?.integer ?? 15)
      runs.append((item.name, base, try need(item.expected)))
      for variant in item["variants"]?.array ?? [] {
        let name = "\(item.name)/\(try need(variant["name"]?.string))"
        runs.append(
          (name, try base.applying(try need(variant.object)), try need(variant["expected"])))
      }
    }
    return runs.filter { calls.contains($0.1.query["call"]?.string ?? "") }
  }

  @Test(arguments: try groups())
  func eachGoalStreakAndEvaluateCase(_ group: String) throws {
    var failures: [String] = []
    for (name, run, expected) in try Self.runs(group) {
      let found: [String]
      do {
        found = try run.mismatches(expected)
      } catch {
        found = ["the scenario does not build: \(error)"]
      }
      if engineCasesAheadOfCode.contains(name) {
        if found.isEmpty { failures.append("\(name) passes: take it out of the list") }
      } else {
        failures += found.map { "\(name): \($0)" }
      }
    }
    #expect(failures.isEmpty, "\(group): \(failures.joined(separator: "\n"))")
  }

  @Test func everyCaseSetAsideExists() throws {
    let names = Set(try Self.groups().flatMap { try Self.runs($0).map(\.0) })
    #expect(engineCasesAheadOfCode.subtracting(names).isEmpty)
  }
}

/// One engine case or variant, ready to run.
struct EngineRun {
  var context: [String: JSONValue]
  var query: [String: JSONValue]
  var precision: Int

  /// The run a variant describes: `clock`, `query` and `precision` replace the case's; the other
  /// members replace its entries key by key, and `null` removes one.
  func applying(_ variant: [String: JSONValue]) throws -> EngineRun {
    var run = self
    for (member, value) in variant where member != "name" && member != "expected" {
      switch (member, value) {
      case ("query", .object(let query)): run.query = query
      case ("precision", .integer(let digits)): run.precision = digits
      case ("clock", _): run.context["clock"] = value
      case (_, .object(let keys)):
        var merged = run.context[member]?.object ?? [:]
        for (key, item) in keys {
          if item == .null { merged[key] = nil } else { merged[key] = item }
        }
        run.context[member] = .object(merged)
      default: throw CaseError("a variant's \(member) is not an object")
      }
    }
    return run
  }

  /// What differs between the answer and the members `expected` names.
  func mismatches(_ expected: JSONValue) throws -> [String] {
    guard let answer = try answer() else { return ["the engine computes no answer"] }
    var found: [String] = []
    for (member, value) in try need(expected.object) {
      let actual = Self.normalized(answer[member], like: value, precision: precision)
      Comparison.compare(
        Self.rounded(value, precision: precision), actual, at: member, into: &found)
    }
    return found
  }

  // MARK: The world

  var clock: (now: Instant, zone: Zone) {
    get throws {
      let clock = try need(context["clock"])
      return (
        try Stamp.instant(try need(clock["now"]?.string)),
        try Stamp.zone(try need(clock["zone"]?.string))
      )
    }
  }

  func setting(_ key: String) -> String? {
    context["settings"]?[key]?.string ?? CatalogueDefaults.time[key]
  }

  var settings: JudgementSettings {
    get throws {
      var settings = JudgementSettings()
      // The setting's spelling, `monday`, not a file's `mon`, which the settings file refuses.
      if let word = setting("time.week_starts_on") {
        settings.weekStartsOn = try need(
          Weekday.allCases.first { "\($0)" == word }, "a weekday as the setting writes it: \(word)")
      }
      if let value = setting("judgement.first_partial_period") {
        settings.firstPartialPeriod = try need(.init(rawValue: value), value)
      }
      if let value = setting("judgement.prorate_excused") {
        settings.prorateExcused = try need(.init(rawValue: value), value)
      }
      if let value = setting("judgement.backfills_in_streaks") {
        settings.backfillsInStreaks = try need(.init(rawValue: value), value)
      }
      return settings
    }
  }

  var dayStartsAt: ClockTime {
    get throws { try need(ClockTime(try need(setting("time.day_starts_at")))) }
  }

  /// Each heading of a tracker's log with its lines, ranges expanded.
  func headings(_ slug: String) throws -> [(Day, [JSONValue])] {
    var days: [(Day, [JSONValue])] = []
    var seen: Set<Day> = []
    for (key, lines) in context["logs"]?[slug]?.object ?? [:] {
      let ends = key.components(separatedBy: "..")
      let first = try Stamp.day(ends[0])
      let last = try Stamp.day(ends.count == 2 ? ends[1] : ends[0])
      for offset in 0...first.days(to: last) {
        let day = first.adding(days: offset)
        guard seen.insert(day).inserted else { throw CaseError("\(slug): \(day) given twice") }
        days.append((day, try need(lines.array)))
      }
    }
    return days.sorted { $0.0 < $1.0 }
  }

  /// The tracker's history as the harness builds it from the scenario (fixtures.md, The scenario).
  func history(_ slug: String) throws -> History {
    let (now, zone) = try clock
    let headings = try headings(slug)
    let written = try need(context["trackers"]?[slug]?.string, "the tracker \(slug)")
    let rollover = try dayStartsAt
    let fallback = DayBoundary(zone: zone, rollover: rollover).day(containing: now)
    let created = headings.first?.0 ?? fallback
    var header = "unicord: 1\ntype: tracker\n"
    let serial = slug.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 0xFFFF_FFFF }
    let own = Set(written.split(separator: "\n").compactMap { $0.split(separator: ":").first })
    for (key, value) in [
      ("id", "\"00000000-0000-4000-8000-\(String(format: "%012x", serial))\""),
      ("name", slug), ("created", created.description), ("revision", "1"),
    ] where !own.contains(Substring(key)) {
      header += "\(key): \(value)\n"
    }
    let text = "---\n" + header + written + (written.hasSuffix("\n") ? "" : "\n") + "---\n"
    let loaded = FileLoader.load(Array(text.utf8), file: "trackers/\(slug).md")
    let errors = loaded.diagnostics.filter { $0.severity == .error }
    guard errors.isEmpty, let frontmatter = loaded.frontmatter else {
      throw CaseError("\(slug) does not read: \(errors.map(\.code))")
    }
    let rules = TrackerRules(frontmatter)
    let log = context["log_files"]?[slug]
    let boundary = DayBoundary(
      zone: try log?["tz"]?.string.map(Stamp.zone) ?? zone,
      rollover: try log?["rollover"]?.string.map { try need(ClockTime($0)) } ?? rollover)
    var readings: [Day: [Reading]] = [:]
    for (day, lines) in headings {
      for item in lines {
        let content = try need(item.string ?? item["line"]?.string)
        var reading = Reading(
          try EntryLine.parse(content), day: day, boundary: boundary, rules: rules, now: now)
        if let recorded = item["recorded"]?.string {
          reading.backfill =
            try Stamp.instant(recorded).milliseconds >= boundary.window(of: day).end.milliseconds
        }
        readings[day, default: []].append(reading)
      }
    }
    let today = DayBoundary(zone: zone, rollover: rules.rollover ?? rollover)
      .day(containing: now)
    return History(rules: rules, readings: readings, today: today, settings: try settings)
  }

  // MARK: The calls

  func answer() throws -> [String: JSONValue]? {
    if query["call"]?.string == "panel" { return try panel() }
    // A formula case without a tracker reads no history: an empty tracker stands in.
    var run = self
    if query["tracker"] == nil {
      run.context["trackers"] = .object(["formulas": .string("value: {kind: count}\n")])
      run.query["tracker"] = .string("formulas")
    }
    return try run.answered()
  }

  private func answered() throws -> [String: JSONValue]? {
    let history = try history(try need(query["tracker"]?.string))
    switch query["call"]?.string {
    case "streak":
      guard let streak = try formulas(history).streak() else { return nil }
      var units: [String: JSONValue] = [:]
      for unit in streak.units { units[unit.first.description] = .string(unit.state.rawValue) }
      return [
        "current": .integer(streak.current), "longest": .integer(streak.longest),
        "units": .object(units),
        "added_later": .array(
          streak.units.filter(\.addedLater).map { .string($0.first.description) }),
      ]
    case "goal":
      let name = try need(query["goal"]?.string)
      guard let goal = history.rules.goals.first(where: { $0.name == name }) else { return nil }
      let range = try need(query["range"]?.array).map { try Stamp.day(try need($0.string)) }
      // Judged with the clock and the log's day boundary, as a goal on a metric needs.
      let periods = try formulas(history).history.periods(
        of: goal, from: range[0], through: range[1])
      return ["periods": .array(periods.map(Self.json))]
    case "series":
      return try series(history)
    case "evaluate":
      let level: Formulas.Level
      switch query["level"]?.string {
      case "day": level = .day(try Stamp.day(try need(query["date"]?.string)))
      case "now" where query["period"] == nil: level = .now
      case "now":
        let period = try need(Period(rawValue: try need(query["period"]?.string)))
        level = .nowIn(try need(history.calendar(nil).span(of: period, containing: history.today)))
      case "period":
        let day = try Stamp.day(try need(query["date"]?.string))
        let period = try need(Period(rawValue: try need(query["period"]?.string)))
        level = .period(try need(history.calendar(nil).span(of: period, containing: day)))
      default: return nil
      }
      let formulas = try formulas(history)
      var values: [String: JSONValue] = [:]
      for (name, text) in try need(query["formulas"]?.object) {
        guard
          let expression = try? Expression.parse(
            try need(text.string), units: history.rules.units.registry)
        else { return nil }
        let value = formulas.evaluate(expression, at: level)
        if value == .uncertain { return nil }
        values[name] = Self.json(value)
      }
      return ["values": .object(values)]
    case "today":
      guard let rows = try formulas(history).due() else { return nil }
      let slug = try need(query["tracker"]?.string)
      return [
        "today": .array(
          rows.map { row in
            var members: [String: JSONValue] = [
              "tracker": .string(slug),
              "state": .string(row.slot?.state.rawValue ?? row.state.rawValue),
            ]
            if let slot = row.slot {
              let minutes = slot.time.seconds / 60
              members["slot"] = .string(
                String(format: "%02d:%02d", minutes / 60, minutes % 60))
            }
            if row.unit != history.today { members["unit"] = .string(row.unit.description) }
            if let entry = row.entry {
              members["entry"] = .string("\(entry.day)#\(entry.index + 1)")
            }
            return .object(members)
          })
      ]
    default:
      return nil
    }
  }

  /// The formulas of the query's tracker, or of `slug`, at the clock's instant and on its log's
  /// days.
  func formulas(_ history: History, of slug: String? = nil) throws -> Formulas {
    let (now, zone) = try clock
    let log = context["log_files"]?[try slug ?? need(query["tracker"]?.string)]
    let boundary = DayBoundary(
      zone: try log?["tz"]?.string.map(Stamp.zone) ?? zone,
      rollover: try log?["rollover"]?.string.map { try need(ClockTime($0)) } ?? dayStartsAt)
    return Formulas(history: history, boundary: boundary, now: now)
  }

  /// A `panel` call: the panel read as a dashboard's `panels` list writes it, over every tracker
  /// of the scenario, the one it names, or else its first series' or first of `trackers`, giving
  /// its days.
  func panel() throws -> [String: JSONValue]? {
    let text = try need(query["panel"]?.string)
    let file = Array(
      "---\nunicord: 1\ntype: dashboard\nid: \"\(Self.dashboardID)\"\nname: board\npanels:\n  - \(text)\n---\n"
        .utf8)
    let loaded = FileLoader.load(file, file: "dashboards/board.md")
    guard loaded.diagnostics.isEmpty, let written = loaded.frontmatter?["panels"]?.items?.first
    else { throw CaseError("the panel does not read: \(loaded.diagnostics.map(\.code))") }
    var histories: [String: History] = [:]
    var formulas: [String: Formulas] = [:]
    for slug in context["trackers"]?.object?.keys.sorted() ?? [] {
      histories[slug] = try history(slug)
      formulas[slug] = try self.formulas(try need(histories[slug]), of: slug)
    }
    let first =
      written["tracker"] ?? written["series"]?.items?.first?["tracker"]
      ?? written["trackers"]?.items?.first
    let main = try need(first?.string.flatMap { formulas[$0] }, "the panel's tracker")
    let panel = Panel(
      written, dashboardPeriod: nil, rules: main.history.rules,
      trackers: histories.mapValues(\.rules))
    let result = main.panel(panel, trackers: formulas)
    var answer: [String: JSONValue] = [
      "problems": .array(panel.problems.map(JSONValue.string)), "drawn": .bool(panel.drawn),
      "series": .array(
        result.series.map { series in
          var members: [String: JSONValue] = [
            "tracker": .string(series.series.tracker), "axis": .string(series.series.axis.rawValue),
            "chart": .string(series.series.chart.rawValue),
            "buckets": .array(
              series.cells.map { cell in
                var bucket = Self.json(cell.bucket, unit: series.duration ? "s" : series.unit)
                if let goal = cell.goal { bucket["goal"] = .string(goal.rawValue) }
                return .object(bucket)
              }),
          ]
          if let label = series.series.label { members["label"] = .string(label) }
          return .object(members)
        }),
      "pace": .null,
    ]
    if let pace = result.pace {
      answer["pace"] = .object([
        "expected": .number(pace.expected),
        "days": .array([.integer(pace.elapsed), .integer(pace.days)]),
        "share": .number(pace.share),
        "difference": pace.difference.map(JSONValue.number) ?? .null,
      ])
    }
    return answer
  }

  static let dashboardID = "00000000-0000-4000-8000-0000000000d0"

  /// A bucket as a `series` call gives it, its value in `unit`.
  static func json(_ bucket: SeriesBucket, unit: String?) -> [String: JSONValue] {
    var value = JSONValue.null
    if let number = bucket.value, !bucket.uncertain {
      value = unit.map { .object(["q": .number(number), "unit": .string($0)]) } ?? .number(number)
    }
    return [
      "start": .string(bucket.first.description), "end": .string(bucket.last.description),
      "state": .string(bucket.state.rawValue), "value": value,
      "coverage": .object(["days": .array([.integer(bucket.daysWithData), .integer(bucket.days)])]),
    ]
  }

  /// A `series` call: each bucket of the period over the range, and each logical day's value. A
  /// partition query is one the engine does not answer.
  func series(_ history: History) throws -> [String: JSONValue]? {
    guard query["partition"] == nil,
      let period = Period(rawValue: try need(query["period"]?.string))
    else { return nil }
    let range = try need(query["range"]?.array).map { try Stamp.day(try need($0.string)) }
    let (now, zone) = try clock
    let formulas = Formulas(
      history: history, boundary: DayBoundary(zone: zone, rollover: try dayStartsAt), now: now)
    let path = query["path"]?.string
    var selection = Selection(path: path == "value" ? nil : path)
    selection.stat = query["stat"]?.string.map(Selection.stat)
    let read = history.rules.metrics.contains { $0.name == path } ? nil : history.rules
    let unit = path == "dur" ? "s" : (path == nil || path == "value" ? read?.unit : nil)
    func value(_ bucket: SeriesBucket) -> JSONValue {
      guard let number = bucket.value, !bucket.uncertain else { return .null }
      let measured = unit ?? (read.flatMap { _ in Self.unit(of: path, history) })
      return measured.map { .object(["q": .number(number), "unit": .string($0)]) }
        ?? .number(number)
    }
    let buckets = formulas.buckets(selection, of: period, from: range[0], through: range[1])
    let days = formulas.buckets(selection, of: .day, from: range[0], through: range[1])
    var byDay: [String: JSONValue] = [:]
    for day in days { byDay[day.first.description] = value(day) }
    return [
      "buckets": .array(
        buckets.map { bucket in
          .object([
            "start": .string(bucket.first.description), "end": .string(bucket.last.description),
            "state": .string(bucket.state.rawValue), "value": value(bucket),
            "coverage": .object([
              "days": .array([.integer(bucket.daysWithData), .integer(bucket.days)])
            ]),
          ])
        }),
      "days": .object(byDay),
    ]
  }

  /// The unit a named field's values are in, `s` for a duration.
  static func unit(of path: String?, _ history: History) -> String? {
    guard let path, path != "value" else { return nil }
    let definition = history.rules.definition.at(["fields", path])
    if definition?["kind"]?.string == "duration" { return "s" }
    return definition?["unit"]?.string
  }

  static func json(_ value: FormulaValue) -> JSONValue {
    switch value {
    case .number(let number, let unit?): .object(["q": .number(number), "unit": .string(unit)])
    case .number(let number, nil): .number(number)
    case .bool(let flag): .bool(flag)
    case .text(let text): .string(text)
    case .date(let day): .object(["date": .string(day.description)])
    case .instant(let milliseconds): Stamp.json(Instant(milliseconds: milliseconds))
    case .clock(let seconds):
      .object(["clock": .string(String(format: "%02d:%02d", seconds / 3600, seconds % 3600 / 60))])
    case .list(let items): .array(items.map(json))
    case .null, .uncertain: .null
    }
  }

  static func json(_ period: JudgedPeriod) -> JSONValue {
    func value(_ number: Double?) -> JSONValue {
      guard let number else { return .null }
      if period.duration { return .object(["q": .number(number), "unit": .string("s")]) }
      if let unit = period.unit { return .object(["q": .number(number), "unit": .string(unit)]) }
      return .number(number)
    }
    var members: [String: JSONValue] = [
      "start": .string(period.first.description), "end": .string(period.last.description),
      "state": .string(period.state.rawValue), "value": value(period.value),
    ]
    if let comparator = period.comparator {
      members["target"] =
        switch comparator {
        case .between(let low, let high): .array([value(low), value(high)])
        default: value(comparator.target)
        }
    }
    if let credit = period.credit { members["credit"] = .number(credit) }
    if let remaining = period.remaining { members["remaining"] = value(remaining) }
    return .object(members)
  }

  // MARK: Comparing

  /// The answer with each quantity in the unit `expected` writes it in, and every number rounded
  /// to the case's precision.
  static func normalized(_ actual: JSONValue?, like expected: JSONValue, precision: Int)
    -> JSONValue?
  {
    switch (actual, expected) {
    case (.object(let got)?, .object(let want)):
      if let q = got["q"].flatMap(number), let unit = got["unit"]?.string,
        let target = want["unit"]?.string
      {
        let converted =
          unit == target
          ? q
          : UnitRegistry.builtIn.convert(q, from: unit, to: target)
            ?? (unit == "s" ? Reading.seconds("1" + target).map { q / $0 } : nil)
        return .object([
          "q": .number(rounded(converted ?? .nan, precision: precision)),
          "unit": .string(converted == nil ? unit : target),
        ])
      }
      var members = got
      for (key, value) in want {
        members[key] = normalized(got[key], like: value, precision: precision)
      }
      return .object(members)
    case (.array(let got)?, .array(let want)) where got.count == want.count:
      return .array(
        zip(got, want).map { normalized($0, like: $1, precision: precision) ?? .null })
    case (.object(let got)?, _) where got["q"] != nil:
      return got["q"].flatMap(number).map { .number(rounded($0, precision: precision)) }
    case (.number(let value)?, _): return .number(rounded(value, precision: precision))
    default: return actual
    }
  }

  static func rounded(_ value: JSONValue, precision: Int) -> JSONValue {
    switch value {
    case .number(let number): .number(rounded(number, precision: precision))
    case .array(let items): .array(items.map { rounded($0, precision: precision) })
    case .object(let members): .object(members.mapValues { rounded($0, precision: precision) })
    default: value
    }
  }

  static func rounded(_ number: Double, precision: Int) -> Double {
    guard number.isFinite, number != 0 else { return number }
    return Double(String(format: "%.\(precision - 1)e", number)) ?? number
  }

  static func number(_ value: JSONValue) -> Double? {
    switch value {
    case .integer(let whole): Double(whole)
    case .number(let number): number
    default: nil
    }
  }
}
