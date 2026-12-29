import Foundation
import KeelFixtures
import Testing

@testable import UnicordEngine

// Every case of spec/engine/fixtures/time.json and each of its variants, run against the engine's
// time rules (spec/engine/time.md). Settings a case does not write take their catalogue defaults,
// read from spec/settings so the defaults have one home.
@Suite struct TimeCaseTests {
  static func manifest() throws -> Manifest {
    try SpecFolder.enclosing().manifest(area: "engine", group: "time")
  }

  @Test(arguments: try manifest().cases)
  func eachTimeCase(_ item: Case) throws {
    let input = try JSONValue(parsing: item.inputBytes(), path: item.name)
    let base = try TimeRun(
      context: try need(input.object), query: try need(item["query"]?.object))
    var failures = try base.mismatches(try need(item.expected)).map { "\(item.name): \($0)" }
    for variant in item["variants"]?.array ?? [] {
      let name = "\(item.name)/\(try need(variant["name"]?.string))"
      let run = try base.applying(try need(variant.object))
      failures += try run.mismatches(try need(variant["expected"])).map { "\(name): \($0)" }
    }
    #expect(failures.isEmpty, "\(failures.joined(separator: "\n"))")
  }
}

/// One time case or variant, ready to run: its context and query as the manifest writes them.
struct TimeRun {
  var context: [String: JSONValue]
  var query: [String: JSONValue]

  init(context: [String: JSONValue], query: [String: JSONValue]) throws {
    self.context = context
    self.query = query
  }

  /// The run a variant describes: `settings` replaces keys one by one, every other member the
  /// whole member, and `null` removes it.
  func applying(_ variant: [String: JSONValue]) throws -> TimeRun {
    var run = self
    for (member, value) in variant where member != "name" && member != "expected" {
      switch (member, value) {
      case ("query", .object(let query)): run.query = query
      case ("settings", .object(let keys)):
        var settings = run.context["settings"]?.object ?? [:]
        settings.merge(keys) { $1 }
        run.context["settings"] = .object(settings)
      case (_, .null): run.context[member] = nil
      default: run.context[member] = value
      }
    }
    return run
  }

  /// What differs between the answer and the members `expected` names.
  func mismatches(_ expected: JSONValue) throws -> [String] {
    let answer = try self.answer()
    var found: [String] = []
    for (member, value) in try need(expected.object) {
      Comparison.compare(value, answer[member], at: member, into: &found)
    }
    return found
  }

  // MARK: The context

  private var clock: (now: Instant, zone: Zone) {
    get throws {
      let clock = try need(context["clock"])
      return (
        try Stamp.instant(try need(clock["now"]?.string)),
        try Stamp.zone(try need(clock["zone"]?.string))
      )
    }
  }

  private var settings: TimeSettings {
    get throws {
      let written = context["settings"]?.object ?? [:]
      func value(_ key: String) throws -> String {
        try need(written[key]?.string ?? CatalogueDefaults.time[key])
      }
      return TimeSettings(
        dayStartsAt: try need(ClockTime(try value("time.day_starts_at"))),
        weekStartsOn: try need(Weekday(word: try value("time.week_starts_on"))),
        logicalDayZone: try need(LogicalDayZone(rawValue: try value("time.logical_day_zone"))))
    }
  }

  private var tracker: [String: JSONValue] { context["tracker"]?.object ?? [:] }

  /// The log that holds the days asked about, when the case gives one.
  private var log: DayBoundary? {
    get throws {
      guard let log = context["log"] else { return nil }
      return DayBoundary(
        zone: try Stamp.zone(try need(log["tz"]?.string)),
        rollover: try need(ClockTime(try need(log["rollover"]?.string))))
    }
  }

  /// The rollover a write at the clock's moment would copy into a new log.
  private var newRollover: ClockTime {
    get throws {
      let own = try tracker["day"]?["rollover"].map { try need(ClockTime(try need($0.string))) }
      return DayBoundary.rollover(tracker: own, settings: try settings)
    }
  }

  /// How the days asked about are cut: by their log, else as a new log would cut them.
  private var boundary: DayBoundary {
    get throws {
      if let log = try log { return log }
      let zone = try settings.logicalDayZone.zone(device: try clock.zone, home: nil)
      return DayBoundary(zone: zone, rollover: try newRollover)
    }
  }

  private var today: Day {
    get throws {
      let log = try self.log
      return DayBoundary.today(
        at: try clock.now, device: try clock.zone, home: log?.zone,
        rollover: try log?.rollover ?? newRollover, settings: try settings)
    }
  }

  private var calendar: PeriodCalendar {
    get throws {
      let week = try tracker["week_start"].map { try need(Weekday(word: try need($0.string))) }
      let year = try tracker["year_start"].map { try need(MonthDay(try need($0.string))) }
      return PeriodCalendar(weekStart: week, yearStart: year, settings: try settings)
    }
  }

  // MARK: The answer

  private func answer() throws -> [String: JSONValue] {
    switch try need(query["call"]?.string) {
    case "today":
      return ["date": .string(try today.description)]
    case "day":
      let instant = try Stamp.instant(try need(query["at"]?.string))
      return ["date": .string(try boundary.day(containing: instant).description)]
    case "window":
      let window = try boundary.window(of: try date("date"))
      return [
        "start": Stamp.json(window.start), "end": Stamp.json(window.end),
        "hours": .number(Double(window.milliseconds) / 3_600_000),
      ]
    case "clock":
      let (time, offset) = try Stamp.clock(try need(query["clock"]?.string))
      let resolution = try boundary.resolve(time, offsetSeconds: offset, under: try date("date"))
      let word: String
      switch resolution {
      case .exact: word = "exact"
      case .ambiguous: word = "ambiguous"
      case .nonexistent: word = "nonexistent"
      }
      return ["resolution": .string(word), "instant": Stamp.json(resolution.settled)]
    case "buckets":
      return ["buckets": .array(try buckets().map(json))]
    case let call:
      throw CaseError("unknown call \(call)")
    }
  }

  private func buckets() throws -> [Bucket] {
    let today = try self.today
    if let days = query["rolling_days"]?.integer {
      return [try need(RollingWindow(days: days)).bucket(today: today)]
    }
    switch try need(query["period"]?.string) {
    case "last_7_days": return [RollingWindow.last7Days.bucket(today: today)]
    case "last_30_days": return [RollingWindow.last30Days.bucket(today: today)]
    case let word:
      let period = try need(Period(rawValue: word))
      let ends = try need(query["range"]?.array).map { try Stamp.day(try need($0.string)) }
      let range = try need(DaySpan(first: ends[0], last: ends[1]))
      let origin = try tracker["created"].map { try Stamp.day(try need($0.string)) }
      return try calendar.buckets(
        of: period, covering: range, origin: origin ?? range.first, today: today)
    }
  }

  private func json(_ bucket: Bucket) throws -> JSONValue {
    let origin = try tracker["created"].map { try Stamp.day(try need($0.string)) }
    let range = query["range"]?.array?.first?.string.flatMap { Day($0) }
    var members: [String: JSONValue] = [
      "start": .string(bucket.span.first.description),
      "end": .string(bucket.span.last.description),
      "state": .string(bucket.state.rawValue),
      "elapsed_end": bucket.elapsedEnd.map { .string($0.description) } ?? .null,
      "days": .integer(
        bucket.countedDays(
          origin: origin ?? range ?? bucket.span.first,
          todayHasData: query["today_has_data"]?.bool ?? false)),
    ]
    if let from = query["from"]?.string {
      members["first_partial"] = .bool(bucket.isFirstPartial(from: try Stamp.day(from)))
    }
    return .object(members)
  }

  private func date(_ member: String) throws -> Day {
    try Stamp.day(try need(query[member]?.string))
  }
}

/// The catalogue defaults of the `time` settings, read from spec/settings.
enum CatalogueDefaults {
  static let time: [String: String] = {
    var defaults: [String: String] = [:]
    let catalogue = try? SpecFolder.enclosing().json("settings/catalogue/time.json")
    for key in catalogue?["keys"]?.array ?? [] {
      if let name = key["key"]?.string, let value = key["default"]?.string {
        defaults[name] = value
      }
    }
    return defaults
  }()
}

/// Reading and writing the time values a case writes as text.
enum Stamp {
  static func day(_ text: String) throws -> Day {
    try need(Day(text), "not a date: \(text)")
  }

  static func zone(_ name: String) throws -> Zone {
    try need(Zone(identifier: name), "not a zone: \(name)")
  }

  /// `HH:MM[:SS]` with an optional offset: `Z`, or `+HH:MM` or `-HH:MM`.
  static func clock(_ text: String) throws -> (ClockTime, Int?) {
    var clock = Substring(text)
    var offset: Int?
    if clock.hasSuffix("Z") {
      clock = clock.dropLast()
      offset = 0
    } else if let sign = clock.lastIndex(where: { $0 == "+" || $0 == "-" }) {
      let parts = clock[clock.index(after: sign)...].split(separator: ":")
      let hours = try need(parts.first.flatMap { Int($0) })
      let minutes = try need(parts.last.flatMap { Int($0) })
      offset = (clock[sign] == "-" ? -1 : 1) * (hours * 3600 + minutes * 60)
      clock = clock[..<sign]
    }
    return (try need(ClockTime(clock), "not a clock: \(text)"), offset)
  }

  /// An RFC 3339 date-time with seconds and an offset.
  static func instant(_ text: String) throws -> Instant {
    let parts = text.split(separator: "T", maxSplits: 1)
    let (time, offset) = try clock(String(try need(parts.last)))
    return Instant(
      day: try day(String(try need(parts.first))), time: time,
      offsetSeconds: try need(offset, "no offset: \(text)"))
  }

  static func json(_ instant: Instant) -> JSONValue {
    .object(["datetime": .integer(instant.milliseconds)])
  }
}

/// Compares an expected value with an answer, checking only what the expected value names.
enum Comparison {
  static func compare(
    _ expected: JSONValue, _ actual: JSONValue?, at path: String, into found: inout [String]
  ) {
    switch (expected, actual) {
    case (.object(let members), _) where members.keys.sorted() == ["datetime"]:
      let want = members["datetime"]?.string.flatMap { try? Stamp.instant($0) }
      if want == nil || actual?["datetime"]?.integer != want?.milliseconds {
        found.append("\(path): expected \(expected), got \(describe(actual))")
      }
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
        found.append("\(path): expected \(expected), got \(describe(actual))")
      }
    }
  }

  private static func describe(_ value: JSONValue?) -> String {
    value.map { "\($0)" } ?? "nothing"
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
