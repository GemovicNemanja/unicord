import Foundation
import KeelFixtures
import Testing
import UnicordFormat
import UnicordStore

@testable import UnicordEngine
@testable import UnicordService

/// The template cases the code does not compute yet, each named `<pack>/<template>/<case>` or
/// `<pack>/<template>/<case>/<variant>`. Each must exist, and must still fail: one that passes is
/// taken out.
let templateCasesAheadOfCode: Set<String> = [
  // A field read as a path takes the tracker's `aggregate`, not its own kind's reducer.
  "body/digestion/pain-and-bloating-each-on-its-own-scale",
  // Series of one partition.
  "body/symptoms/the-worst-of-a-day",
  // A day metric reading a text field as the count of its present values.
  "mind/daily-questions/answers-written-in-a-day",
  // A series of a computed field.
  "mind/thought-record/records-in-a-day",
  // The `near` comparator.
  "vitals/a-reading-each-day/a-goal-of-at-most/near-within-its-range",
]

/// Every case of every built-in template's fixture manifest, and each of its variants: the template
/// used in a disposable folder, its examples written into a log under their headings, the folder
/// read as the app reads it, and the engine's answer compared with what the case expects
/// (`spec/engine/fixtures.md`, Template cases).
@Suite struct TemplateCaseTests {
  static let root = FolderLibraryTests.templates

  /// Every template that wraps a tracker, as `<pack>/<name>`.
  static func trackerTemplates() throws -> [String] {
    let root = try #require(Self.root)
    let manager = FileManager.default
    var found: [String] = []
    for pack in try manager.contentsOfDirectory(atPath: root.path).sorted() {
      let folder = root.appending(path: pack)
      guard manager.fileExists(atPath: folder.appending(path: "pack.md").path) else { continue }
      for file in try manager.contentsOfDirectory(atPath: folder.path).sorted()
      where file.hasSuffix(".md") && file != "pack.md" {
        let bytes = try Data(contentsOf: folder.appending(path: file))
        let read = FileReader.read(Array(bytes), file: file)
        if read.frontmatter.map(Value.init)?["of"]?.string == "tracker" {
          found.append("\(pack)/\(file.dropLast(".md".count))")
        }
      }
    }
    return found
  }

  /// The manifests beside the templates, as `<pack>/<name>`.
  static func manifests() throws -> [String] {
    let root = try #require(Self.root)
    let manager = FileManager.default
    var found: [String] = []
    for pack in try manager.contentsOfDirectory(atPath: root.path).sorted() {
      let folder = root.appending(path: "\(pack)/fixtures")
      guard let files = try? manager.contentsOfDirectory(atPath: folder.path) else { continue }
      found += files.filter { $0.hasSuffix(".json") }.sorted()
        .map { "\(pack)/\($0.dropLast(".json".count))" }
    }
    return found
  }

  /// A template's manifest, read in place by the shared loader, which refuses one that is
  /// missing, is not JSON or holds no case.
  static func manifest(_ template: String) throws -> Manifest {
    let parts = template.split(separator: "/").map(String.init)
    return try SpecFolder(url: try #require(Self.root)).manifest(area: parts[0], group: parts[1])
  }

  /// Every run of a template's manifest, by its name.
  static func runs(_ template: String) throws -> [(String, TemplateRun, JSONValue)] {
    var runs: [(String, TemplateRun, JSONValue)] = []
    for item in try manifest(template).cases {
      let input = try JSONValue(parsing: item.inputBytes(), path: item.name)
      let base = try TemplateRun(
        template: template, world: need(input.object), query: need(item["query"]?.object),
        precision: item["precision"]?.integer ?? 15)
      let name = "\(template)/\(item.name)"
      runs.append((name, base, try need(item.expected)))
      for variant in item["variants"]?.array ?? [] {
        runs.append(
          (
            "\(name)/\(try need(variant["name"]?.string))", try base.applying(need(variant.object)),
            try need(variant["expected"])
          ))
      }
    }
    return runs
  }

  @Test func everyTrackerTemplateHasAManifestAndEveryManifestATemplate() throws {
    let templates = try Self.trackerTemplates()
    #expect(!templates.isEmpty)
    #expect(try Self.manifests() == templates)
    for template in templates {
      #expect(throws: Never.self, "\(template)") { try Self.manifest(template) }
    }
  }

  @Test(arguments: try manifests())
  func eachCaseComputesWhatItsTemplateExpects(_ template: String) async throws {
    var failures: [String] = []
    let runs = try Self.runs(template)
    #expect(!runs.isEmpty, "\(template) holds no case")
    for (name, run, expected) in runs {
      let found: [String]
      do {
        found = try await run.mismatches(expected)
      } catch {
        found = ["the case does not run: \(error)"]
      }
      if templateCasesAheadOfCode.contains(name) {
        if found.isEmpty { failures.append("\(name) passes: take it out of the list") }
      } else {
        failures += found.map { "\(name): \($0)" }
      }
    }
    #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
  }

  @Test func everyCaseSetAsideExists() throws {
    let names = Set(try Self.manifests().flatMap { try Self.runs($0).map(\.0) })
    #expect(templateCasesAheadOfCode.subtracting(names).isEmpty)
  }

  /// Each case, its input and each variant hold only the members `template-case.schema.json`
  /// names, so a misspelt member never passes as checking nothing.
  @Test func everyMemberIsOneTheSchemaNames() throws {
    let schema = try SpecFolder.enclosing().json("engine/template-case.schema.json")
    func members(_ value: JSONValue?) throws -> Set<String> {
      Set(try need(value?["properties"]?.object).keys)
    }
    let definitions = schema["$defs"]
    let (cases, world, variants) = (
      try members(schema), try members(definitions?["world"]), try members(definitions?["variant"])
    )
    for template in try Self.manifests() {
      for item in try need(Self.manifest(template).document["cases"]?.array) {
        let written = try need(item.object)
        let name = "\(template)/\(written["name"]?.string ?? "?")"
        #expect(Set(written.keys).subtracting(cases).isEmpty, "\(name): \(written.keys.sorted())")
        #expect(Set(try need(item["input"]?.object).keys) == ["json"], "\(name)")
        let given = Set(try need(item["input"]?["json"]?.object).keys)
        #expect(given.subtracting(world).isEmpty, "\(name): \(given.sorted())")
        for variant in item["variants"]?.array ?? [] {
          let keys = Set(try need(variant.object).keys)
          #expect(keys.subtracting(variants).isEmpty, "\(name): \(keys.sorted())")
        }
      }
    }
  }
}

/// One template case or variant, ready to run.
struct TemplateRun {
  let template: String
  var world: [String: JSONValue]
  var query: [String: JSONValue]
  var precision: Int

  /// The run a variant describes: `clock`, `examples`, `query` and `precision` replace the case's;
  /// `params` and `settings` replace its entries key by key, and `null` removes one.
  func applying(_ variant: [String: JSONValue]) throws -> TemplateRun {
    var run = self
    for (member, value) in variant where member != "name" && member != "expected" {
      switch (member, value) {
      case ("query", .object(let query)): run.query = query
      case ("precision", .integer(let digits)): run.precision = digits
      case ("clock", _), ("examples", _): run.world[member] = value
      case ("params", .object(let keys)), ("settings", .object(let keys)):
        var merged = run.world[member]?.object ?? [:]
        for (key, item) in keys {
          if item == .null { merged[key] = nil } else { merged[key] = item }
        }
        run.world[member] = .object(merged)
      default: throw CaseError("a variant's \(member) is not one a template case takes")
      }
    }
    return run
  }

  /// What differs between the answer and the members `expected` names.
  func mismatches(_ expected: JSONValue) async throws -> [String] {
    guard let answer = try await answer() else { return ["the engine computes no answer"] }
    var found: [String] = []
    for (member, value) in try need(expected.object) {
      let actual = Self.normalized(answer[member], like: value, precision: precision)
      Self.compare(Self.rounded(value, precision: precision), actual, at: member, into: &found)
    }
    return found
  }

  // MARK: The world

  var now: Int {
    get throws { try Self.instant(try need(world["clock"]?["now"]?.string)) }
  }

  var zone: String {
    get throws { try need(world["clock"]?["zone"]?.string) }
  }

  /// The params given on use, written as the Templates window passes them.
  var params: [String: String] {
    get throws {
      try (world["params"]?.object ?? [:]).mapValues { value in
        switch value {
        case .string(let text): text
        case .integer(let whole): String(whole)
        case .number(let number): String(describing: number)
        case .bool(let flag): flag ? "true" : "false"
        default: throw CaseError("a param is not a string, a number or a boolean: \(value)")
        }
      }
    }
  }

  /// Each heading with the examples written under it, ranges expanded, in date order.
  var headings: [(Day, [Int])] {
    get throws {
      var days: [(Day, [Int])] = []
      var seen: Set<Day> = []
      for (key, numbers) in try need(world["examples"]?.object, "examples") {
        let ends = key.components(separatedBy: "..")
        let first = try need(Day(ends[0]), "a date: \(key)")
        let last = try need(Day(ends.count == 2 ? ends[1] : ends[0]), "a date: \(key)")
        let written = try need(numbers.array).map { try need($0.integer, "an example's number") }
        for offset in 0...first.days(to: last) {
          let day = first.adding(days: offset)
          guard seen.insert(day).inserted else { throw CaseError("\(day) given twice") }
          days.append((day, written))
        }
      }
      return days.sorted { $0.0 < $1.0 }
    }
  }

  func library(_ folders: Folders, at instant: Int) throws -> FolderLibrary {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: TemplateCaseTests.root,
      zone: try zone, clock: { instant }, random: Seeded(),
      watch: FolderWatch.Source.manual().source)
  }

  /// The settings file holding the case's settings, each key under its section.
  func settingsFile() throws -> String? {
    guard let settings = world["settings"]?.object, !settings.isEmpty else { return nil }
    var sections: [String: [String]] = [:]
    for (key, value) in settings.sorted(by: { $0.key < $1.key }) {
      let parts = key.split(separator: ".", maxSplits: 1).map(String.init)
      guard parts.count == 2 else { throw CaseError("not a setting key: \(key)") }
      let written: String
      switch value {
      case .string(let text) where text.allSatisfy({ $0.isLowercase || $0 == "_" }): written = text
      case .string(let text): written = "\"\(text)\""
      case .integer, .bool: written = "\(value)"
      default: throw CaseError("a setting the harness cannot write: \(key)")
      }
      sections[parts[0], default: []].append("  \(parts[1]): \(written)")
    }
    return sections.keys.sorted().map {
      "\($0):\n" + sections[$0, default: []].joined(separator: "\n")
    }
    .joined(separator: "\n") + "\n"
  }

  /// The template's examples as it writes them, each with its row block.
  func examples() throws -> [String] {
    let root = try need(TemplateCaseTests.root, "the templates folder")
    let bytes = try Data(contentsOf: root.appending(path: "\(template).md"))
    let read = FileReader.read(Array(bytes), file: "\(template).md")
    let frontmatter = try need(read.frontmatter.map(Value.init), "the template's frontmatter")
    return try (frontmatter["examples"]?.items ?? []).map { try need($0.string, "an example") }
  }

  /// The template used on the earliest heading's day, its examples written under their headings
  /// into this device's logs, and the folder read at the clock's instant: the tracker the query
  /// names and its formulas.
  func used(in folders: Folders) async throws -> Formulas {
    let headings = try headings
    let first = try need(headings.first?.0, "a heading")
    let zone = try need(Zone(identifier: try zone), "a zone")
    if let settings = try settingsFile() {
      try settings.write(
        to: folders.data.appending(path: SettingsRead.file), atomically: true, encoding: .utf8)
    }
    let noon = try need(ClockTime(hour: 12, minute: 0))
    let start = zone.resolve(first, noon).settled.milliseconds
    let user = try library(folders, at: start)
    let slug = try await user.useTemplate(template, params: try params)
    let name = try need(query["tracker"]?.string, "the query's tracker")
    guard slug == name else { throw CaseError("the use made \(slug), the query names \(name)") }
    let tracker = try need(user.read(now: start).tracker(named: slug), "the tracker \(slug)")
    let trackerID = try need(tracker.id, "the tracker's id")
    let device = FolderLibrary.device(in: folders.local) ?? "harness-0001"
    let boundary = DayBoundary(zone: zone, rollover: tracker.rollover)
    let examples = try examples()
    let byYear = tracker.frontmatter["log_period"]?.string == "year"
    var logs: [String: String] = [:]
    var random = Seeded()
    for (day, numbers) in headings {
      let period = String(day.description.prefix(byYear ? 4 : 7))
      // One blank line after each heading and before the next (`spec/format/log.md`, The body).
      var text =
        logs[period].map { $0 + "\n" } ?? user.newLog(trackerID, period, device, tracker.rollover)
      text += "## \(day) \(Digits.weekday(day))\n\n"
      var last = Int.min
      for number in numbers {
        guard examples.indices.contains(number - 1) else {
          throw CaseError("the template has no example \(number)")
        }
        var lines = examples[number - 1].split(separator: "\n", omittingEmptySubsequences: false)
        let line = try EntryLine.parse(String(lines[0].dropFirst(2)))
        let reading = Reading(
          line, day: day, boundary: boundary, rules: tracker.rules,
          now: Instant(milliseconds: start))
        // A line's id is the instant its clock names on its day, else the day's start, each
        // later than the one before it under the heading.
        last = max(reading.instant ?? boundary.window(of: day).start.milliseconds, last + 1)
        lines[0] += " ^" + ULID.make(milliseconds: last, random: &random)
        text += lines.joined(separator: "\n") + "\n"
      }
      logs[period] = text
    }
    let folder = folders.data.appending(path: String(tracker.path.dropLast(".md".count)))
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for (period, text) in logs {
      try text.write(
        to: folder.appending(path: "\(period).\(device).md"), atomically: true, encoding: .utf8)
    }
    let now = try now
    let reader = try library(folders, at: now)
    let view = reader.read(now: now)
    let problems = view.problems.filter { $0.severity == .error || $0.path == SettingsRead.file }
    guard problems.isEmpty else {
      throw CaseError("the folder reads with \(problems.map { "\($0.path) \($0.code)" })")
    }
    return reader.formulas(try need(view.tracker(named: slug), "the tracker read"), now: now)
  }

  // MARK: The calls

  func answer() async throws -> [String: JSONValue]? {
    let folders = try Folders()
    defer { folders.remove() }
    let formulas = try await used(in: folders)
    let history = formulas.history
    switch query["call"]?.string {
    case "streak":
      guard let streak = formulas.streak() else { return nil }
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
      let range = try range()
      let periods = history.periods(of: goal, from: range.0, through: range.1)
      return ["periods": .array(periods.map(EngineAnswer.json))]
    case "series":
      return try series(formulas)
    case "evaluate":
      return try evaluate(formulas)
    case "today":
      return try today(formulas)
    case "panel":
      return try panel(formulas)
    default:
      return nil
    }
  }

  /// A `panel` call over the template's tracker, read as a dashboard's `panels` list writes it:
  /// the codes it raises, whether it is drawn, and its pace.
  func panel(_ formulas: Formulas) throws -> [String: JSONValue]? {
    let text = try need(query["panel"]?.string)
    let file = Array(
      "---\nunicord: 1\ntype: dashboard\nid: \"00000000-0000-4000-8000-0000000000d0\"\nname: board\npanels:\n  - \(text)\n---\n"
        .utf8)
    let loaded = FileLoader.load(file, file: "dashboards/board.md")
    guard loaded.diagnostics.isEmpty, let written = loaded.frontmatter?["panels"]?.items?.first
    else { throw CaseError("the panel does not read: \(loaded.diagnostics.map(\.code))") }
    let panel = Panel(written, dashboardPeriod: nil, rules: formulas.history.rules)
    let result = formulas.panel(panel)
    var answer: [String: JSONValue] = [
      "problems": .array(panel.problems.map(JSONValue.string)), "drawn": .bool(panel.drawn),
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

  /// An `evaluate` call at the day, period or `now` level: each formula's value, or no answer
  /// when one does not parse or is uncertain.
  func evaluate(_ formulas: Formulas) throws -> [String: JSONValue]? {
    let history = formulas.history
    let level: Formulas.Level
    switch query["level"]?.string {
    case "day": level = .day(try need(Day(try need(query["date"]?.string))))
    case "now" where query["period"] == nil: level = .now
    case "period":
      let day = try need(Day(try need(query["date"]?.string)))
      let period = try need(Period(rawValue: try need(query["period"]?.string)))
      level = .period(try need(history.calendar(nil).span(of: period, containing: day)))
    default: return nil
    }
    var values: [String: JSONValue] = [:]
    for (name, text) in try need(query["formulas"]?.object) {
      guard
        let expression = try? Expression.parse(
          try need(text.string), units: history.rules.units.registry)
      else { return nil }
      let value = formulas.evaluate(expression, at: level)
      if value == .uncertain { return nil }
      values[name] = EngineAnswer.json(value)
    }
    return ["values": .object(values)]
  }

  /// A `today` call: the tracker's Today rows in their order, a slot's row with its clock and its
  /// own state.
  func today(_ formulas: Formulas) throws -> [String: JSONValue]? {
    guard let rows = formulas.due() else { return nil }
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
            members["slot"] = .string(String(format: "%02d:%02d", minutes / 60, minutes % 60))
          }
          if row.unit != formulas.history.today {
            members["unit"] = .string(row.unit.description)
          }
          if let entry = row.entry { members["entry"] = .string("\(entry.day)#\(entry.index + 1)") }
          return .object(members)
        })
    ]
  }

  func range() throws -> (Day, Day) {
    let range = try need(query["range"]?.array).map { try need(Day(try need($0.string))) }
    guard range.count == 2 else { throw CaseError("a range is two dates") }
    return (range[0], range[1])
  }

  /// A `series` call: each bucket of the period over the range, and each logical day's value. A
  /// partition query is one the engine does not answer.
  func series(_ formulas: Formulas) throws -> [String: JSONValue]? {
    guard query["partition"] == nil,
      let period = Period(rawValue: try need(query["period"]?.string))
    else { return nil }
    let history = formulas.history
    let (from, through) = try range()
    let path = query["path"]?.string
    var selection = Selection(path: path == "value" ? nil : path)
    selection.stat = query["stat"]?.string.map(Selection.stat)
    let rules = history.rules
    let metric = rules.metrics.first { $0.name == path }
    let primary = path == nil || path == "value"
    // The primary's unit, a duration's seconds, else a field's own unit; a metric's comes with
    // its value.
    let unit =
      path == "dur" || (primary && rules.kind == .duration)
      ? "s" : primary ? rules.unit : metric == nil ? EngineAnswer.unit(of: path, history) : nil
    // A check is true or false (`spec/format/fields.md`, Kinds), which a chart reads as 1 or 0.
    let check =
      metric == nil && selection.stat == nil
      && (primary
        ? rules.kind == .check
        : rules.definition.at(["fields", path ?? ""])?["kind"]?.string == "check")
    func metricUnit(_ bucket: SeriesBucket) -> String? {
      guard let metric, let span = DaySpan(first: bucket.first, last: bucket.last) else {
        return nil
      }
      let values =
        metric.level == .period
        ? [formulas.metric(metric.name, over: span)]
        : (0...span.first.days(to: span.last)).map {
          formulas.metric(metric.name, on: span.first.adding(days: $0))
        }
      return values.lazy.compactMap { value -> String? in
        if case .number(_, let unit) = value { unit } else { nil }
      }.first
    }
    func value(_ bucket: SeriesBucket) -> JSONValue {
      guard let number = bucket.value, !bucket.uncertain else { return .null }
      if check { return .bool(number != 0) }
      return (unit ?? metricUnit(bucket)).map {
        .object(["q": .number(number), "unit": .string($0)])
      } ?? .number(number)
    }
    let buckets = formulas.buckets(selection, of: period, from: from, through: through)
    let days = formulas.buckets(selection, of: .day, from: from, through: through)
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

  // MARK: Comparing

  /// An RFC 3339 date-time with seconds and an offset, in milliseconds since 1970.
  static func instant(_ text: String) throws -> Int {
    let parts = text.split(separator: "T", maxSplits: 1).map(String.init)
    guard parts.count == 2 else { throw CaseError("not an instant: \(text)") }
    var clock = Substring(parts[1])
    var offset = 0
    if clock.hasSuffix("Z") {
      clock = clock.dropLast()
    } else if let sign = clock.lastIndex(where: { $0 == "+" || $0 == "-" }) {
      let pieces = clock[clock.index(after: sign)...].split(separator: ":").compactMap { Int($0) }
      guard pieces.count == 2 else { throw CaseError("not an offset: \(text)") }
      offset = (clock[sign] == "-" ? -1 : 1) * (pieces[0] * 3600 + pieces[1] * 60)
      clock = clock[..<sign]
    } else {
      throw CaseError("no offset: \(text)")
    }
    return Instant(
      day: try need(Day(parts[0]), "a date: \(text)"),
      time: try need(ClockTime(clock), "a clock: \(text)"), offsetSeconds: offset
    ).milliseconds
  }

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

  /// Compares an expected value with an answer, checking only what the expected value names.
  static func compare(
    _ expected: JSONValue, _ actual: JSONValue?, at path: String, into found: inout [String]
  ) {
    switch (expected, actual) {
    case (.object(let members), .object(let got)?):
      for (key, value) in members {
        compare(value, got[key], at: "\(path).\(key)", into: &found)
      }
    case (.array(let items), .array(let got)?):
      guard items.count == got.count else {
        found.append("\(path): expected \(items.count) items, got \(got.count)")
        return
      }
      for (index, item) in items.enumerated() {
        compare(item, got[index], at: "\(path)[\(index)]", into: &found)
      }
    case (.integer(let want), .number(let got)?) where Double(want) == got: return
    case (.number(let want), .number(let got)?) where want == got: return
    default:
      if expected != actual {
        found.append("\(path): expected \(expected), got \(actual.map { "\($0)" } ?? "nothing")")
      }
    }
  }
}

/// The engine's values as an engine case writes them.
enum EngineAnswer {
  /// The unit a named field's values are in, `s` for a duration.
  static func unit(of path: String?, _ history: History) -> String? {
    guard let path, path != "value" else { return nil }
    let definition = history.rules.definition.at(["fields", path])
    if definition?["kind"]?.string == "duration" { return "s" }
    return definition?["unit"]?.string
  }

  /// A formula's value: a quantity with its unit, a date, a number, a yes-or-no or a text.
  static func json(_ value: FormulaValue) -> JSONValue {
    switch value {
    case .number(let number, let unit?): .object(["q": .number(number), "unit": .string(unit)])
    case .number(let number, nil): .number(number)
    case .bool(let flag): .bool(flag)
    case .text(let text): .string(text)
    case .date(let day): .object(["date": .string(day.description)])
    case .list(let items): .array(items.map(json))
    case .instant, .clock, .null, .uncertain: .null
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
}

struct CaseError: Error, CustomStringConvertible {
  let description: String

  init(_ description: String) {
    self.description = description
  }
}

/// The value, or a thrown `CaseError` naming what was missing.
func need<T>(_ value: T?, _ what: String = "a value the case needs") throws -> T {
  guard let value else { throw CaseError("missing \(what)") }
  return value
}
