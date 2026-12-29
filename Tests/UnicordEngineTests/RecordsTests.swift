import Testing
import UnicordFormat

@testable import UnicordEngine

/// Records panels (spec/engine/panels.md, Records): each declared record, one per group, then the
/// best day, the longest streak and the longest gap; ties keep the earlier record, and what is
/// not computed says so instead of showing a value.
@Suite struct RecordsTests {
  static let workouts = """
    value: {kind: duration}
    fields:
      activity: {kind: text}
      km: {kind: count}
    streak: {enabled: true}
    records:
      - {of: km, best: max, level: entry, group_by: activity, label: Longest}
      - {of: value, best: max, level: week, label: Best week}
      - {of: sets.weight, best: max, level: row, group_by: sets.exercise, label: Top weight}
    """

  static let days: [String: [String]] = [
    "2026-12-01": ["07:00 30m activity=run km=5"], "2026-12-02": ["07:00 45m activity=walk km=3"],
    "2026-12-03": ["07:00 20m activity=run km=5"], "2026-12-08": ["07:00 1h activity=run km=8"],
    "2026-12-09": ["07:00 30m activity=walk"], "2026-12-10": ["07:00 30m activity=walk"],
    "2026-12-11": ["07:00 30m activity=walk"], "2026-12-16": ["07:00 1h30m activity=run km=7"],
  ]

  static func day(_ text: String) -> Day? { Day(text) }

  @Test func eachRecordKeepsItsBestAndTheEarlierOfATie() throws {
    let result = try PanelTests.result(
      Self.workouts, Self.days, panel: "{tracker: t, chart: table, period: lifetime, stat: records}"
    )
    #expect(result.panel.drawn && result.panel.chart == .table && result.panel.bucket == nil)
    let records = try #require(result.records)
    #expect(
      records.map(\.kind) == [
        .declared, .declared, .declared, .declared, .bestDay, .longestStreak, .longestGap,
      ])
    // One record per group, in the order the groups first appear; run's 5 km on the 3rd ties the
    // 1st and sets nothing.
    #expect(
      records[0].group == "run" && records[0].value == 8
        && records[0].first == Self.day("2026-12-08"))
    #expect(records[1].group == "walk" && records[1].value == 3 && records[1].label == "Longest")
    #expect(records[2].label == "Best week" && records[2].value == 9000 && records[2].duration)
    #expect(records[2].first == Self.day("2026-12-07") && records[2].last == Self.day("2026-12-13"))
    // A row-level record is not computed, and holds no value.
    #expect(records[3].label == "Top weight" && !records[3].computed && records[3].value == nil)
    #expect(records[4].value == 5400 && records[4].first == PanelTests.today && records[4].duration)
    #expect(records[5].value == 4 && records[5].per == .day && !records[5].open)
    #expect(records[5].first == Self.day("2026-12-08") && records[5].last == Self.day("2026-12-11"))
    // Two gaps of four days: the earlier keeps the record.
    #expect(records[6].value == 4 && records[6].first == Self.day("2026-12-04") && !records[6].open)
  }

  @Test func theBestDayFollowsTheBetterWayAndAGapReachingTodayIsOpen() throws {
    let days = ["2026-12-02": ["08:00 3"], "2026-12-05": ["08:00 1"], "2026-12-10": ["08:00 2"]]
    let limit = try PanelTests.result(
      "value: {kind: count}\npolarity: limit", days,
      panel: "{tracker: t, period: lifetime, stat: records}")
    let records = try #require(limit.records)
    #expect(limit.panel.chart == .table && records.map(\.kind) == [.bestDay, .longestGap])
    // A limit's day without an entry is zero, so the first of those holds the best day.
    #expect(records[0].value == 0 && records[0].first == Self.day("2026-12-01"))
    // Today has no entry yet, so the gap runs through yesterday and may still grow.
    #expect(records[1].value == 5 && records[1].last == Self.day("2026-12-15") && records[1].open)
    let neutral = try PanelTests.result(
      "value: {kind: count}\npolarity: neutral", days,
      panel: "{tracker: t, period: lifetime, stat: records}")
    #expect(neutral.records?.map(\.kind) == [.longestGap])
    let none = try PanelTests.result(
      "value: {kind: count}", [:], panel: "{tracker: t, period: lifetime, stat: records}")
    #expect(none.records?.map(\.value) == [nil, nil])
  }

  @Test func theLongestStreakFollowsTheScheduleAndLeavesOutIntervals() throws {
    let panel = "{tracker: t, period: lifetime, stat: records}"
    // A due predicate is judged through the formulas, so its streak holds a record.
    let due = try PanelTests.result(
      "value: {kind: check}\nschedule:\n"
        + "  - {from: 2026-12-01, due: \"mod(days_between(date('2026-12-01'), d), 2) == 0\"}\n"
        + "streak: {enabled: true}", ["2026-12-15": ["08:00 done"]], panel: panel)
    #expect(due.records?.map(\.kind).contains(.longestStreak) == true)
    // Each unit of an interval streak is one interval, not a day, so no record counts it in days.
    let interval = try PanelTests.result(
      "value: {kind: check}\nschedule:\n  - {from: 2026-12-01, after_last_days: 2}\n"
        + "streak: {enabled: true}",
      ["2026-12-10": ["08:00 done"], "2026-12-12": ["08:00 done"]], panel: panel)
    #expect(interval.records?.isEmpty == false)
    #expect(interval.records?.map(\.kind).contains(.longestStreak) == false)
  }

  @Test func recordsAreDrawnOnlyAsATable() throws {
    for panel in [
      "{tracker: t, chart: bars, stat: records}",
      "{tracker: t, stat: records, source: entries, columns: [{field: value, stat: sum}]}",
    ] {
      let result = try PanelTests.result(Self.workouts, Self.days, panel: panel)
      #expect(!result.panel.drawn && result.records == nil, "\(panel)")
    }
    let unread = try PanelTests.result(
      "value: {kind: count}\nrecords: [{of: value, best: max, for_each: {k: [1, 2]}}]", [:],
      panel: "{tracker: t, stat: records}")
    #expect(unread.records?.first?.computed == false)
  }
}
