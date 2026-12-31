import Foundation
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// Today's values and goal labels of trackers written by hand, read through the folder library.
@Suite struct TodayValuesTests {
  /// Writes a tracker and its one log, `lines` under their day headings.
  static func write(
    _ folders: Folders, _ name: String, id: String, keys: String, days: [(String, [String])],
    device: String = "mac-7f3a"
  ) throws {
    let trackers = folders.data.appending(path: "trackers/\(name)")
    try FileManager.default.createDirectory(at: trackers, withIntermediateDirectories: true)
    let tracker = """
      ---
      unicord: 1
      type: tracker
      id: "\(id)"
      name: \(name)
      created: 2026-11-01
      \(keys)
      ---

      """
    try Data(tracker.utf8).write(to: folders.data.appending(path: "trackers/\(name).md"))
    var log = """
      ---
      unicord: 1
      type: log
      tracker: "\(id)"
      period: "2026-12"
      device: \(device)
      tz: Europe/Belgrade
      rollover: "04:00"
      ---

      """
    for (date, lines) in days {
      log += "## \(date)\n\n" + lines.map { "- \($0)\n" }.joined() + "\n"
    }
    try Data(log.utf8).write(to: trackers.appending(path: "2026-12.\(device).md"))
  }

  static func snapshot(_ folders: Folders) async throws -> [String: TrackerToday] {
    let library = try FolderLibrary(
      data: folders.data, local: folders.local, templates: nil, zone: "Europe/Belgrade",
      clock: { FolderLibraryTests.now }, random: Seeded(), watch: FolderWatch.Source.manual().source
    )
    let trackers = await library.snapshot().trackers
    return Dictionary(uniqueKeysWithValues: trackers.map { ($0.slug, $0) })
  }

  @Test func showsEachValueByItsPrimaryAndAggregate() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try Self.write(
      folders, "reading", id: "00000000-0000-4000-8000-000000000001",
      keys: """
        timing: session
        value: {kind: position, unit: page}
        fields:
          book: {kind: link, to: books, positional: true}
          state: {kind: choice, options: [started, finished]}
        partition_by: book
        goals:
          books: [{from: 2026-01-01, period: year, scope: pooled, measure: distinct, field: book, where: "state == 'finished'", at_least: 30}]
        """,
      days: [
        ("2026-12-15", ["21:00..21:40 [[a]] 0..36 state=started", "22:00..22:20 [[a]] 36..50"])
      ])
    try Self.write(
      folders, "running", id: "00000000-0000-4000-8000-000000000002",
      keys: """
        timing: session
        fields:
          dist: {kind: quantity, dimension: length, unit: km, required: true}
        aggregate: {dist: sum, splits.hr: {entry: weighted_mean, weight: dur}}
        primary: dist
        """,
      days: [("2026-12-15", ["07:00..07:50 dist=10", #"12:00..12:30 dist="5 km""#])])
    try Self.write(
      folders, "pomodoro", id: "00000000-0000-4000-8000-000000000003",
      keys: """
        timing: session
        fields:
          done: {kind: check, default: true}
        primary: dur
        goals:
          daily: [{from: 2026-12-01, period: day, measure: entries, where: "done", at_least: 8}]
        """,
      days: [("2026-12-15", ["09:00..09:25", "09:30..09:43 done=false", "10:00..10:25"])])
    try Self.write(
      folders, "meals", id: "00000000-0000-4000-8000-000000000004",
      keys: """
        value: {kind: choice, options: [breakfast, lunch]}
        children:
          items:
            fields:
              nutrients: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}}
        computed:
          totals: "sum(items.nutrients)"
        primary: totals.energy_kcal
        goals:
          sodium: [{from: 2026-12-01, period: day, field: totals.sodium_mg, at_most: 2300}]
        """,
      days: [("2026-12-15", ["08:05 breakfast", "13:20 lunch"])])
    let trackers = try await Self.snapshot(folders)

    let reading = try #require(trackers["reading"])
    #expect(reading.today == TodayValue(text: "50 page", number: 50, unit: "page"))
    #expect(reading.goal?.label == "≥ 30 distinct book / year" && reading.goal?.state == .open)
    #expect(trackers["running"]?.today == TodayValue(text: "15 km", number: 15, unit: "km"))
    let pomodoro = try #require(trackers["pomodoro"])
    #expect(pomodoro.today?.text == "1h3m" && pomodoro.goal?.label == "≥ 8 entries / day")
    #expect(pomodoro.goal?.fraction == 0.25 && pomodoro.goal?.state == .open)
    // A computed headline is missing, never the count of its entries.
    let meals = try #require(trackers["meals"])
    #expect(meals.today == nil)
    #expect(meals.goal?.label == "≤ 2300 mg / day" && meals.goal?.state == .uncertain)
  }

  @Test func showsAChecklistsShareAndHidesItsList() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try Self.write(
      folders, "list", id: "00000000-0000-4000-8000-000000000009",
      keys: """
        value: {kind: choice, multiple: true, options: [plan, write, review, send]}
        metrics:
          done_share: {level: day, formula: "share_of_options(value)"}
          ticked: {level: day, formula: "value"}
        """,
      days: [("2026-12-15", ["07:30 plan,write", "08:10 send"])])
    let list = try #require(try await Self.snapshot(folders)["list"])
    let metrics = Dictionary(uniqueKeysWithValues: list.metrics.map { ($0.name, $0) })
    #expect(metrics["done_share"]?.value?.text == "0.75")
    // A list of options has no one value to show, and is not uncertain either.
    #expect(metrics["ticked"]?.value == nil && metrics["ticked"]?.uncertain == false)
  }

  @Test func neverFillsAnOpenDayAndCountsOnlyClosedDaysInAStreak() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try Self.write(
      folders, "screen-time", id: "00000000-0000-4000-8000-000000000005",
      keys: """
        value: {kind: duration}
        polarity: limit
        day: {empty: missing}
        goals:
          daily: [{from: 2026-12-01, period: day, at_most: "2h"}]
        """,
      days: [("2026-12-14", ["3h"])])
    try Self.write(
      folders, "smoking", id: "00000000-0000-4000-8000-000000000006",
      keys: """
        units: {cig: {dimension: count, label: cigarette}}
        value: {kind: count, unit: cig}
        polarity: limit
        day: {empty: zero}
        goals:
          smoke-free: [{from: 2026-11-01, period: day, at_most: 0}]
        streak: {enabled: true, threshold: "goal:smoke-free"}
        """,
      days: [("2026-12-06", ["09:00 2"])])
    try Self.write(
      folders, "savings", id: "00000000-0000-4000-8000-000000000007",
      keys: """
        value: {kind: quantity, dimension: currency, unit: EUR}
        stock_flow: stock
        fields:
          account: {kind: text, required: true}
        partition_by: account
        combine: sum_of_lasts
        goals:
          fund: [{from: 2026-06-01, period: lifetime, scope: pooled, at_least: 10000, by: 2027-06-30, start_value: 4200}]
        """,
      days: [
        ("2026-12-01", ["account=current 1200", "account=reserve 4000"]),
        ("2026-12-15", ["account=current 1500"]),
      ])
    let trackers = try await Self.snapshot(folders)

    let screen = try #require(trackers["screen-time"])
    #expect(screen.today == nil)
    // Monday went over the limit; today is open, so this week has 1 day judged and none met.
    var open = GoalToday(
      name: "daily", label: "≤ 2h / day", fraction: nil, state: .open,
      target: TodayValue(text: "2h", number: 7200, unit: "s"),
      remaining: TodayValue(text: "2h", number: 7200, unit: "s"), ends: "2026-12-15",
      comparator: "at_most", period: "day")
    (open.daysMet, open.daysJudged) = (0, 1)
    #expect(screen.goal == open)
    let smoking = try #require(trackers["smoking"])
    #expect(smoking.today == nil)
    // The 7th to the 14th closed at zero; today is open, so it neither counts nor is met.
    #expect(smoking.goal?.label == "≤ 0 cig / day" && smoking.goal?.state == .open)
    #expect(smoking.goal?.streak == 8 && smoking.goal?.value == nil)
    #expect(smoking.goal?.remaining == TodayValue(text: "0 cig", number: 0, unit: "cig"))
    // The run from the tracker's start to the slip on the 6th is kept as the best.
    #expect(smoking.streak == StreakToday(current: 8, best: 35, unit: "day", runs: 2))
    let savings = try #require(trackers["savings"])
    #expect(savings.today == TodayValue(text: "5500 EUR", number: 5500, unit: "EUR"))
    #expect(savings.goal?.label == "≥ 10000 EUR" && savings.goal?.state == .open)
  }

  @Test func countsOneIDOnceAcrossLogs() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let id = "00000000-0000-4000-8000-000000000008"
    let keys = "value: {kind: count}"
    let line = "09:00 3 ^01m9w80p6rprfn73mt4hwxw259"
    try Self.write(folders, "count", id: id, keys: keys, days: [("2026-12-15", [line, line])])
    try Self.write(
      folders, "count", id: id, keys: keys,
      days: [
        ("2026-12-14", ["10:00 5 ^01m9w80p6rprfn73mt4hwxw25a"]), ("2026-12-15", [line, "11:00 1"]),
      ], device: "mac-9b2c")
    let trackers = try await Self.snapshot(folders)
    #expect(trackers["count"]?.today?.number == 4)

    // A copy with a later `updated=` counts instead.
    let edited = "09:00 7 updated=2026-12-15T12:00:00.000Z ^01m9w80p6rprfn73mt4hwxw259"
    try Self.write(
      folders, "count", id: id, keys: keys, days: [("2026-12-15", [edited, "11:00 1"])],
      device: "mac-9b2c")
    #expect(try await Self.snapshot(folders)["count"]?.today?.number == 8)
  }

  @Test func derivesOneActionPerSlotDueTodayAndLogsIt() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try Self.write(
      folders, "teeth", id: "00000000-0000-4000-8000-000000000012",
      keys: """
        value: {kind: check}
        schedule:
          - {from: 2026-12-01, daily: true, at: ["21:30", "07:30"], window_minutes: 60}
        """,
      days: [("2026-12-15", ["07:40 done"])])
    try Self.write(
      folders, "drops", id: "00000000-0000-4000-8000-000000000013",
      keys: """
        value: {kind: count}
        schedule:
          - {from: 2026-12-01, weekdays: [tue], at: ["09:00"], window_minutes: 30}
        """,
      days: [])
    try Self.write(
      folders, "walks", id: "00000000-0000-4000-8000-000000000014",
      keys: """
        value: {kind: check}
        schedule:
          - {from: 2026-12-01, weekdays: [mon], at: ["09:00"], window_minutes: 30}
        """,
      days: [])
    let trackers = try await Self.snapshot(folders)
    // A check repeats as `done`; a count needs the panel; the 15th, a Tuesday, has no Monday slot.
    #expect(
      trackers["teeth"]?.actions == [
        ActionSummary(id: "slot-0730", label: "07:30", oneTap: true),
        ActionSummary(id: "slot-2130", label: "21:30", oneTap: true),
      ])
    #expect(
      trackers["drops"]?.actions == [ActionSummary(id: "slot-0900", label: "09:00", oneTap: false)]
    )
    #expect(trackers["walks"]?.actions == [])

    let identity = DeviceIdentity(
      device: "mac-7f3a", created: "2026-06-01T08:00:00.000Z", highWaterMs: 0)
    try JSONEncoder().encode(identity).write(to: folders.local.appending(path: "device.json"))
    let library = try FolderLibrary(
      data: folders.data, local: folders.local, templates: nil, zone: "Europe/Belgrade",
      clock: { FolderLibraryTests.now }, random: Seeded(), watch: FolderWatch.Source.manual().source
    )
    let entry = try await library.perform(action: "slot-2130", tracker: "teeth")
    #expect(entry.day == "2026-12-15" && entry.line.contains("done"))
    await #expect(throws: LibraryError.invalidArguments("slot-0900")) {
      try await library.perform(action: "slot-0900", tracker: "drops")
    }
  }

  @Test func showsStreaksOfDuePredicatesAndLeavesOutIntervals() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try Self.write(
      folders, "pill", id: "00000000-0000-4000-8000-000000000010",
      keys: """
        value: {kind: check}
        schedule:
          - {from: 2026-12-01, due: "mod(days_between(date('2026-12-01'), d), 7) < 5"}
        streak: {enabled: true}
        """,
      days: (1...12).filter { $0 % 7 != 6 && $0 % 7 != 0 }.map {
        ("2026-12-\(String(format: "%02d", $0))", ["21:00 done"])
      })
    try Self.write(
      folders, "chores", id: "00000000-0000-4000-8000-000000000011",
      keys: """
        value: {kind: check}
        schedule:
          - {from: 2026-12-01, after_last_days: 7}
        streak: {enabled: true}
        """,
      days: [("2026-12-10", ["10:00 done"])])
    let trackers = try await Self.snapshot(folders)
    // Ten days due and done; the break days between them neither count nor break the run.
    #expect(trackers["pill"]?.streak == StreakToday(current: 10, best: 10, unit: "day", runs: 1))
    #expect(try #require(trackers["chores"]).streak == nil)
  }

  @Test func labelsEachGoalByItsPeriodAndMeasure() throws {
    let text =
      "---\nunicord: 1\ntype: tracker\nid: \"00000000-0000-4000-8000-000000000009\"\nname: t\n---\n"
    let rules = TrackerRules(
      try #require(FileLoader.load(Array(text.utf8), file: "trackers/t.md").frontmatter))
    func label(_ standing: GoalStanding) -> String { Display.goal(standing, rules) }
    let anchor = try #require(Day("2026-12-03"))
    #expect(
      label(
        GoalStanding(name: "g", period: .calendar(.month), comparator: .atLeast(3), state: .open))
        == "≥ 3 / month")
    #expect(
      label(
        GoalStanding(
          name: "g", period: .everyDays(14, anchor: anchor), comparator: .atMost(1),
          measure: .entries, state: .open)) == "≤ 1 entry / 14 days")
    #expect(
      label(
        GoalStanding(
          name: "g", period: .week, comparator: .atLeast(3), daysDone: true, state: .open))
        == "≥ 3 days / week")
    #expect(
      label(
        GoalStanding(name: "fund", period: .calendar(.quarter), comparator: nil, state: .uncertain))
        == "fund / quarter")
  }
}
