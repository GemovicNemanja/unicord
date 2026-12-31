import Testing
import UnicordFormat

@testable import UnicordEngine

@Suite struct TodayNumbersTests {
  static let zone = Zone(identifier: "Europe/Belgrade")
  static let boundary = DayBoundary(zone: zone!, rollover: ClockTime(hour: 4, minute: 0)!)
  static let today = Day("2026-12-16")!

  /// The rules of a tracker whose frontmatter holds `keys` after the header.
  static func rules(_ keys: String) throws -> TrackerRules {
    let text = """
      ---
      unicord: 1
      type: tracker
      id: "708ee581-1e7b-47b7-b667-118d25a330b9"
      name: t
      created: 2026-12-01
      \(keys)
      ---

      """
    let loaded = FileLoader.load(Array(text.utf8), file: "trackers/t.md")
    #expect(loaded.diagnostics.filter { $0.severity == .error }.isEmpty, "\(loaded.diagnostics)")
    return TrackerRules(try #require(loaded.frontmatter))
  }

  /// Readings of lines written under day headings: `["2026-12-16": ["08:00 500 mL"]]`.
  static func readings(_ days: [String: [String]], _ rules: TrackerRules) throws -> [Day: [Reading]]
  {
    let now = Instant(milliseconds: 1_765_900_000_000)
    var result: [Day: [Reading]] = [:]
    for (date, lines) in days {
      let day = try #require(Day(date))
      result[day] = try lines.map {
        Reading(try EntryLine.parse($0), day: day, boundary: boundary, rules: rules, now: now)
      }
    }
    return result
  }

  @Test func sumsAQuantityAndJudgesTheDailyGoal() throws {
    let rules = try Self.rules(
      """
      value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
      goals:
        daily: [{from: 2026-12-01, period: day, at_least: 2000}]
      streak: {enabled: true, threshold: "goal:daily", never_miss_twice: true}
      """)
    #expect(rules.kind == .quantity && rules.reducer == .sum && rules.presets.count == 2)
    let readings = try Self.readings(
      [
        "2026-12-16": ["08:00 500 mL", "09:00 250", "10:00 1 kg"],
        "2026-12-15": ["08:00 2000 mL"], "2026-12-13": ["08:00 2500"],
        "2026-12-12": ["08:00 2000"],
      ], rules)
    let today = TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules)
    #expect(today == Reduced(number: 750, uncertain: true))
    let goal = try #require(TodayNumbers.goal(rules: rules, readings: readings, today: Self.today))
    #expect(goal.state == .uncertain)
    let clean = readings.mapValues { $0.filter { !$0.foreignUnit } }
    let open = try #require(TodayNumbers.goal(rules: rules, readings: clean, today: Self.today))
    #expect(open.state == .open && open.fraction == 0.375 && open.period == .day)
    // The 14th was missed once between met days, which never_miss_twice passes over.
    #expect(TodayNumbers.streak(rules: rules, readings: clean, today: Self.today) == 3)
    // A unit that converts counts in the tracker's unit.
    let liters = try Self.readings(["2026-12-16": ["08:00 500 mL", "10:00 1.5 L"]], rules)
    #expect(
      TodayNumbers.reduce(liters[Self.today] ?? [], rules: rules) == Reduced(number: 2000))
  }

  @Test func missingIsNotZero() throws {
    let rules = try Self.rules("value: {kind: count}")
    #expect(TodayNumbers.reduce([], rules: rules).number == nil)
    #expect(TodayNumbers.reduce([], rules: rules, closed: true).number == nil)
    let limit = try Self.rules("value: {kind: count}\npolarity: limit")
    // A closed day of a limit is zero; an open today is never filled.
    #expect(TodayNumbers.reduce([], rules: limit, closed: true).number == 0)
    #expect(TodayNumbers.reduce([], rules: limit).number == nil)
    let skipped = try Self.readings(["2026-12-16": ["skipped"]], rules)
    #expect(TodayNumbers.reduce(skipped[Self.today] ?? [], rules: rules).number == nil)
  }

  @Test func checksCountWeeksByDaysDone() throws {
    let rules = try Self.rules(
      """
      value: {kind: check}
      goals:
        weekly: [{from: 2026-12-01, period: week, at_least: 3}]
      streak: {enabled: true}
      """)
    let readings = try Self.readings(
      ["2026-12-16": ["07:15 done"], "2026-12-14": ["done"], "2026-12-15": ["failed"]], rules)
    let goal = try #require(TodayNumbers.goal(rules: rules, readings: readings, today: Self.today))
    #expect(goal.value == 2 && goal.state == .open && goal.period == .week)
    #expect(TodayNumbers.streak(rules: rules, readings: readings, today: Self.today) == 1)
  }

  @Test func sessionDurationsSumUnlessTheFileUnitesThem() throws {
    let lines = ["09:00..10:00", "09:30..10:30", "05:00..05:30", "05:00..05:30", "dur=15m"]
    for (keys, expected) in [
      ("primary: dur", 11700.0), ("primary: dur\naggregate: {dur: sum}", 11700),
      ("primary: dur\naggregate: {dur: union_duration}", 8100),
      ("primary: dur\naggregate: union_duration", 8100),
      ("primary: dur\naggregate: {dur: max}", 3600),
      ("value: {kind: duration}\naggregate: {value: union_duration}", 7200),
      ("value: {kind: duration}", 4 * 3600),
    ] {
      let rules = try Self.rules("timing: session\n" + keys)
      #expect(rules.path == (keys.hasPrefix("value") ? nil : "dur"), "\(keys)")
      let spans = lines.map { $0.hasPrefix("dur") || keys.hasPrefix("primary") ? $0 : $0 + " 1h" }
      let readings = try Self.readings(["2026-12-16": spans], rules)
      let value = TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules)
      // A session's value is its own fact, here an hour each, and sums apart from its span.
      #expect(value == Reduced(number: expected), "\(keys)")
    }
    #expect(try Self.rules("timing: session\naggregate: union").reducer == nil)
  }

  @Test func readsEachKindOfPrimary() throws {
    let reading = try Self.rules(
      """
      timing: session
      value: {kind: position, unit: page}
      fields:
        book: {kind: link, to: books, positional: true}
      partition_by: book
      """)
    #expect(
      reading.kind == .position && reading.reducer == .sum && reading.positionalLink == "book")
    let pages = try Self.readings(
      ["2026-12-16": ["21:00..21:40 [[a]] 0..36", "22:00..22:30 [[b]] 36..71 state=started"]],
      reading)
    #expect(TodayNumbers.reduce(pages[Self.today] ?? [], rules: reading) == Reduced(number: 71))
    let fromBefore = try Self.readings(["2026-12-16": ["21:00..21:40 [[a]] ..36"]], reading)
    #expect(
      TodayNumbers.reduce(fromBefore[Self.today] ?? [], rules: reading)
        == Reduced(number: nil, uncertain: true))

    let distance = try Self.rules(
      """
      timing: session
      fields:
        dist: {kind: quantity, dimension: length, unit: km, required: true}
        rpe: {kind: scale, min: 1, max: 10}
      aggregate: {dist: sum, splits.hr: {entry: weighted_mean, weight: dur}}
      primary: dist
      """)
    #expect(distance.reducer == .sum && distance.unit == "km")
    let runs = try Self.readings(
      ["2026-12-16": ["07:00..07:50 dist=10 rpe=6", #"18:00..18:30 dist="5 km""#]], distance)
    #expect(TodayNumbers.reduce(runs[Self.today] ?? [], rules: distance) == Reduced(number: 15))

    let temperature = try Self.rules(
      """
      fields:
        temp: {kind: quantity, unit: degC}
        pressure: {kind: quantity, unit: hPa}
      primary: temp
      aggregate: {temp: mean, pressure: mean}
      """)
    let temps = try Self.readings(["2026-12-16": ["08:00 temp=10", "14:00 temp=20"]], temperature)
    #expect(TodayNumbers.reduce(temps[Self.today] ?? [], rules: temperature).number == 15)
    // Without a primary, the first numeric field heads the tracker; a temperature's mean.
    #expect(try Self.rules("fields:\n  temp: {kind: quantity, unit: degC}").reducer == .mean)

    let map = try Self.rules(
      "fields:\n  apps: {kind: map, keys: open, value: {kind: duration}}\nprimary: apps.mail")
    let apps = try Self.readings(
      ["2026-12-16": ["apps.mail=40m apps.web=1h", "apps.mail=20m"]], map)
    #expect(TodayNumbers.reduce(apps[Self.today] ?? [], rules: map).number == 3600)
  }

  @Test(arguments: [
    "computed:\n  totals: \"sum(items.nutrients)\"\nprimary: totals.energy_kcal",
    "computed:\n  dist: \"sum(sets.dist)\"\nprimary: dist",
    "value: {kind: choice, options: [a, b]}",
    "value: {kind: count}\naggregate: {value: {day: median, period: sum}}",
  ])
  func showsWhatItCannotComputeAsMissingNeverACount(keys: String) throws {
    let rules = try Self.rules(keys)
    #expect(rules.reducer == nil)
    let readings = try Self.readings(["2026-12-16": ["08:00 a", "09:00 2", "10:00"]], rules)
    #expect(
      TodayNumbers.today(rules: rules, readings: readings, today: Self.today)
        == Reduced(number: nil, uncertain: true))
  }

  @Test func countsEntriesWithoutAValue() throws {
    let rules = try Self.rules("fields:\n  place: {kind: text}")
    #expect(rules.kind == .occurrence && rules.reducer == .count)
    let readings = try Self.readings(["2026-12-16": ["08:00 place=x", "09:00", "skipped"]], rules)
    #expect(TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules).number == 2)
  }

  @Test func sumsTheLatestValueOfEachPartitionOfAStock() throws {
    let rules = try Self.rules(
      """
      value: {kind: quantity, dimension: currency, unit: EUR}
      stock_flow: stock
      fields:
        account: {kind: text, required: true}
      partition_by: account
      combine: sum_of_lasts
      goals:
        fund: [{from: 2026-06-01, period: lifetime, scope: pooled, at_least: 1000, by: 2027-06-30, start_value: 0}]
      """)
    #expect(rules.stock && rules.sumOfLasts && rules.reducer == .last)
    let readings = try Self.readings(
      [
        "2026-12-10": ["account=a 100", "account=b 40"], "2026-12-12": ["account=b 50"],
        "2026-12-16": ["account=a 120"],
      ], rules)
    #expect(
      TodayNumbers.today(rules: rules, readings: readings, today: Self.today)
        == Reduced(number: 170))
    let goal = try #require(TodayNumbers.goal(rules: rules, readings: readings, today: Self.today))
    #expect(goal.value == 170 && goal.state == .open && goal.period == .calendar(.lifetime))
    let none = try Self.rules(
      "value: {kind: quantity, unit: EUR}\nstock_flow: stock\nfields:\n  account: {kind: text}\n"
        + "partition_by: account\ncombine: none")
    #expect(TodayNumbers.today(rules: none, readings: readings, today: Self.today).uncertain)
  }

  @Test func judgesALimitOnlyOnceItsDayCloses() throws {
    let smoking = try Self.rules(
      """
      value: {kind: count, unit: cig}
      units: {cig: {dimension: count, label: cigarette}}
      polarity: limit
      day: {empty: zero}
      goals:
        limit: [{from: 2026-11-01, period: day, at_most: 0}]
      streak: {enabled: true, threshold: "goal:limit"}
      """)
    let readings = try Self.readings(["2026-12-07": ["09:00 2"]], smoking)
    #expect(TodayNumbers.today(rules: smoking, readings: readings, today: Self.today).number == nil)
    let goal = try #require(
      TodayNumbers.goal(rules: smoking, readings: readings, today: Self.today))
    #expect(goal.state == .open && goal.value == nil)
    // The 8th to the 15th closed at zero; today is open and neither counts nor breaks.
    #expect(TodayNumbers.streak(rules: smoking, readings: readings, today: Self.today) == 8)
    let over = try Self.readings(["2026-12-16": ["09:00 1"]], smoking)
    #expect(TodayNumbers.goal(rules: smoking, readings: over, today: Self.today)?.state == .missed)

    let screen = try Self.rules(
      """
      value: {kind: duration}
      polarity: limit
      day: {empty: missing}
      goals:
        daily: [{from: 2026-12-01, period: day, at_most: "2h"}]
      """)
    #expect(!screen.emptyZero)
    #expect(TodayNumbers.reduce([], rules: screen, closed: true).number == nil)
    let empty = TodayNumbers.goal(rules: screen, readings: [:], today: Self.today)
    #expect(empty?.state == .open && empty?.value == nil && empty?.duration == true)
    let under = try Self.readings(["2026-12-16": ["1h"]], screen)
    #expect(TodayNumbers.goal(rules: screen, readings: under, today: Self.today)?.state == .open)
  }

  @Test func judgesGoalsByTheirMeasureFilterAndPeriod() throws {
    let blocks = try Self.rules(
      """
      timing: session
      fields:
        task: {kind: text}
        done: {kind: check, default: true}
      primary: dur
      goals:
        daily: [{from: 2026-12-01, period: day, measure: entries, where: "done", at_least: 8}]
      """)
    let sessions = try Self.readings(
      ["2026-12-16": ["09:00..09:25", "09:30..09:43 done=false", "10:00..10:25 done=true"]], blocks)
    let daily = try #require(
      TodayNumbers.goal(rules: blocks, readings: sessions, today: Self.today))
    #expect(
      daily.measure == .entries && daily.value == 2 && daily.state == .open && daily.unit == nil)

    let weekly = try Self.rules(
      """
      timing: session
      fields:
        focus: {kind: choice, options: [deep, shallow]}
      primary: dur
      aggregate: {dur: union_duration}
      goals:
        deep: [{from: 2026-12-01, period: week, field: dur, where: "focus == 'deep'", at_least: "15h"}]
      """)
    let work = try Self.readings(
      [
        "2026-12-14": ["09:00..11:00 focus=deep"], "2026-12-16": ["09:00..10:00 focus=shallow"],
        "2026-12-15": ["09:00..10:00 focus=deep", "09:30..10:30 focus=deep"],
      ], weekly)
    let deep = try #require(TodayNumbers.goal(rules: weekly, readings: work, today: Self.today))
    #expect(deep.value == 3 * 3600 + 1800 && deep.duration && deep.period == .week)

    let books = try Self.rules(
      """
      timing: session
      value: {kind: position, unit: page}
      fields:
        book: {kind: link, to: books, positional: true}
        state: {kind: choice, options: [started, finished]}
      partition_by: book
      goals:
        books: [{from: 2026-01-01, period: year, scope: pooled, measure: distinct, field: book, where: "state == 'finished'", at_least: 30}]
      """)
    let read = try Self.readings(
      [
        "2026-03-02": ["[[a]] 0..10 state=finished"], "2026-12-16": ["[[b]] 0..5 state=finished"],
        "2026-12-15": ["[[a]] 10..20 state=finished", "[[c]] 0..9 state=started"],
        "2025-12-30": ["[[d]] 0..9 state=finished"],
      ], books)
    let year = try #require(TodayNumbers.goal(rules: books, readings: read, today: Self.today))
    #expect(year.value == 2 && year.period == .calendar(.year) && year.measure == .distinct)

    let every = try Self.rules(
      """
      value: {kind: count}
      goals:
        runs: [{from: 2026-12-01, period: {every_days: 7, anchor: 2026-12-03}, at_least: 3}]
      """)
    let counts = try Self.readings(
      ["2026-12-09": ["1"], "2026-12-10": ["2"], "2026-12-16": ["4"]], every)
    let span = try #require(TodayNumbers.goal(rules: every, readings: counts, today: Self.today))
    #expect(
      span.value == 6 && span.state == .met
        && span.period == .everyDays(7, anchor: Day("2026-12-03")!))

    let unknown = try Self.rules(
      """
      value: {kind: count}
      goals:
        g: [{from: 2026-12-01, period: month, where: "x > 2", at_least: 3}]
      """)
    let month = TodayNumbers.goal(rules: unknown, readings: counts, today: Self.today)
    #expect(month?.state == .uncertain && month?.period == .calendar(.month))
  }

  @Test(arguments: [
    ("aggregate: max", 5.0), ("aggregate: min", 1.0), ("aggregate: mean", 3.0),
    ("aggregate: last", 1.0), ("aggregate: count", 3.0), ("aggregate: first", 3.0),
  ])
  func reducesByTheNamedReducer(key: String, expected: Double) throws {
    let rules = try Self.rules("value: {kind: scale, min: 1, max: 5}\n" + key)
    let readings = try Self.readings(["2026-12-16": ["08:00 3", "09:00 5", "10:00 1"]], rules)
    #expect(TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules).number == expected)
  }

  @Test(arguments: ["inf", "-inf", "nan", "1e20", "0x10", "1.", ".5", "1e3", "+-1", "1.2.3"])
  func readsOnlyDecimalNumbers(word: String) throws {
    let rules = try Self.rules("value: {kind: count}")
    let readings = try Self.readings(["2026-12-16": ["08:00 \(word)"]], rules)
    #expect(readings[Self.today]?.first?.number == nil, "\(word)")
    #expect(Reading.decimal(word) == nil)
  }

  @Test func aSumPastTheLargestNumberIsUncertain() throws {
    let rules = try Self.rules("value: {kind: count}")
    let big = String(repeating: "9", count: 308)
    let readings = try Self.readings(["2026-12-16": ["08:00 \(big)", "09:00 \(big)"]], rules)
    #expect(Reading.decimal(big) != nil)
    let reduced = TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules)
    #expect(reduced.number == nil && reduced.uncertain)
    #expect(Reading.decimal("99999999999999999999999") == 1e23 && Reading.decimal("-2.5") == -2.5)
  }

  @Test func judgesEveryComparator() {
    #expect(TodayNumbers.judge(3, .atMost(2), closed: false) == .missed)
    #expect(TodayNumbers.judge(2, .atMost(2), closed: false) == .open)
    #expect(TodayNumbers.judge(2, .atMost(2), closed: true) == .met)
    #expect(TodayNumbers.judge(nil, .atMost(2), closed: true) == .missed)
    #expect(TodayNumbers.judge(nil, .atMost(2), closed: false) == .open)
    #expect(TodayNumbers.judge(1, .between(2, 4), closed: false) == .open)
    #expect(TodayNumbers.judge(3, .between(2, 4), closed: false) == .open)
    #expect(TodayNumbers.judge(3, .between(2, 4), closed: true) == .met)
    #expect(TodayNumbers.judge(2, .exactly(2), closed: true) == .met)
    #expect(TodayNumbers.judge(2, .atLeast(2), closed: false) == .met)
    #expect(TodayNumbers.judge(1, .atLeast(2), closed: true) == .missed)
  }

  @Test func leavesWhatItCannotComputeUncertain() throws {
    let rules = try Self.rules(
      """
      value: {kind: count}
      aggregate: {value: {day: median, period: sum}}
      goals:
        daily: [{from: 2026-12-01, period: day, at_least: 2, measure: slope}]
      streak: {enabled: true, threshold: "goal:daily"}
      """)
    #expect(rules.reducer == nil)
    let readings = try Self.readings(["2026-12-16": ["2"]], rules)
    #expect(TodayNumbers.reduce(readings[Self.today] ?? [], rules: rules).uncertain)
    let goal = TodayNumbers.goal(rules: rules, readings: readings, today: Self.today)
    #expect(goal?.state == .uncertain)
    #expect(TodayNumbers.streak(rules: rules, readings: readings, today: Self.today) == nil)
    #expect(Reading.seconds("1h30m") == 5400 && Reading.seconds("1h3") == nil)
  }
}

/// Aggregation pipelines (`spec/format/rows.md`, Aggregation; `spec/engine/aggregation.md`): a
/// reducer per level, and a field's own `aggregate`.
@Suite struct PipelineTests {
  static func levels(_ yaml: String) throws -> (day: Reducer?, period: Reducer?, entries: Bool)? {
    let rules = try TodayNumbersTests.rules("value: {kind: count}\naggregate:\n  value: \(yaml)")
    guard rules.reducer != nil else { return nil }
    return (rules.reducer, rules.periodReducer, rules.weighsEntries)
  }

  @Test func readsEachLevel() throws {
    let split = try #require(try Self.levels("{day: max, period: sum}"))
    #expect(split.day == .max && split.period == .sum && !split.entries)
    // A day level alone rolls up as itself; an entry level alone stands for the day's.
    #expect(try Self.levels("{day: max}")?.period == nil)
    let counted = try #require(try Self.levels("{entry: count}"))
    #expect(counted.day == .count && counted.period == nil)
    // An entry level that keeps the one value as it is changes nothing.
    #expect(try Self.levels("{entry: sum, day: max, period: mean}")?.day == .max)
    // Weighting by a path changes a mean only; elsewhere it is ignored.
    #expect(try Self.levels("{day: max, period: sum, weight: value}")?.period == .sum)
  }

  @Test func leavesWhatItDoesNotComputeUncertain() throws {
    #expect(try Self.levels("{day: median, period: sum}") == nil)
    #expect(try Self.levels("{day: max, period: median}") == nil)
    // `count` of an entry's one value is 1, so it is not the value the day's reducer would read.
    #expect(try Self.levels("{entry: count, day: sum}") == nil)
    #expect(try Self.levels("{day: mean, period: mean, weight: value}") == nil)
  }

  @Test func combinesTheDaysByThePeriodLevel() throws {
    var rules = try TodayNumbersTests.rules(
      "value: {kind: count}\naggregate:\n  value: {day: mean, period: mean}")
    let days: [(number: Double?, values: Int)] = [(6, 3), (2, 1), (nil, 0)]
    // Each day counts once, and a day without a value is left out, never read as zero.
    #expect(rules.combine(days) == 4)
    // Under `weight: entry` a day with three values weighs three times a day with one.
    rules.weighsEntries = true
    #expect(rules.combine(days) == 5)
    #expect(rules.combine([(nil, 0)]) == nil)
    rules.periodReducer = .sum
    #expect(rules.combine(days) == 8)
    rules.periodReducer = .count
    #expect(rules.combine(days) == 2)
  }

  @Test func aFieldKeepsItsOwnReducer() throws {
    let rules = try TodayNumbersTests.rules(
      """
      value: {kind: count}
      fields:
        distance: {kind: quantity, dimension: length, unit: km, aggregate: max}
        active: {kind: duration, aggregate: {day: max, period: sum}}
        other: {kind: count, aggregate: max}
      aggregate:
        value: {day: max, period: sum}
        other: min
      """)
    #expect(rules.reducer == .max && rules.periodReducer == .sum)
    #expect(rules.judged(by: "distance").reducer == .max)
    let active = rules.judged(by: "active")
    #expect(active.reducer == .max && active.periodReducer == .sum)
    // The tracker's map names a path ahead of the field's own.
    #expect(rules.judged(by: "other").reducer == .min)
  }

  @Test func aSplitDayJudgesAWeekGoalOnItsDailyHighs() throws {
    let rules = try TodayNumbersTests.rules(
      """
      value: {kind: count}
      aggregate:
        value: {day: max, period: sum}
      week_start: mon
      goals:
        weekly: [{from: 2026-12-01, period: week, at_least: 20000}]
      """)
    let readings = try TodayNumbersTests.readings(
      ["2026-12-14": ["08:00 3000", "20:00 9000"], "2026-12-16": ["08:00 2500", "12:00 4000"]],
      rules)
    let today = TodayNumbersTests.today
    #expect(TodayNumbers.today(rules: rules, readings: readings, today: today).number == 4000)
    let goal = try #require(TodayNumbers.goal(rules: rules, readings: readings, today: today))
    #expect(goal.period == .week && goal.value == 13000 && goal.state == .open)
    #expect(goal.remaining == 7000)
  }
}
