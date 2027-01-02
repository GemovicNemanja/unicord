import Foundation
import KeelCharts
import Testing
import UnicordService

@testable import UnicordUI

/// The words and shapes a dashboard's panels take in the menu: one sentence each, gaps kept as
/// gaps, "so far" while a period runs, goals and limits in words, and sensitive panels kept apart.
@MainActor struct PanelWordsTests {
  let words = PanelWords(
    locale: Locale(identifier: "en_GB"),
    calendar: {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: "Europe/Belgrade") ?? .gmt
      calendar.firstWeekday = 2
      return calendar
    }())

  /// Seven days of water, the 12th with no entry and the 16th still open, against 2,000 mL.
  static func water() -> PanelToday {
    var panel = PanelToday(
      tracker: "water", title: "Water", chart: "bars", period: "rolling", days: 7,
      first: "2026-12-10", last: "2026-12-16")
    panel.unit = "mL"
    panel.bucket = "day"
    let values: [Double?] = [2500, 1500, nil, 2000, 2200, 900, 750]
    panel.buckets = values.enumerated().map { index, value in
      PanelToday.Bucket(
        first: "2026-12-1\(index)", last: "2026-12-1\(index)",
        state: index == 6 ? "open" : "closed",
        value: value, daysWithData: value == nil ? 0 : 1)
    }
    panel.goal = PanelToday.Goal(
      name: "daily", comparator: "at_least", target: 2000, value: 750, remaining: 1250)
    panel.line = true
    (panel.summary.closed, panel.summary.withData, panel.summary.mean) = (6, 5, 1820)
    (panel.summary.met, panel.summary.judged) = (3, 6)
    return panel
  }

  @Test func barsKeepTheirGapAndSayHowOftenTheGoalWasMet() throws {
    let panel = Self.water()
    let card = words.card(panel, id: "d-0", place: 0)
    #expect(card.wide && card.caption == "last 7 days" && card.detail == "goal 2,000\u{00A0}mL")
    #expect(card.summary == "Goal met on 3 of 6 days")
    guard case .bars(let buckets, let goal) = card.content else {
      Issue.record("\(card.content)")
      return
    }
    // The day with no entry is a gap, never a zero, and today is still open.
    #expect(buckets[2].value == nil && buckets.map(\.value).compactMap { $0 }.count == 6)
    #expect(buckets.last?.isOpen == true && goal == .atLeast(2000))
  }

  @Test func withoutAGoalTheSentenceIsTheAverageAndItsCoverage() {
    var panel = Self.water()
    (panel.goal, panel.line, panel.summary.judged) = (nil, false, 0)
    #expect(words.detail(panel) == nil)
    #expect(words.summary(panel) == "Average 1,820\u{00A0}mL · 5 of 6 days")
    panel.marks = true
    #expect(words.summary(panel) == "Entries on 5 of 6 days")
    panel.bucket = "month"
    #expect(words.summary(panel) == "Entries in 5 of 6 months")
    panel.bucket = "day"
    panel.summary.withData = 0
    #expect(words.summary(panel) == "No entries yet")
  }

  @Test func aLimitCountsDownAndSaysWhenItIsPassed() throws {
    var panel = PanelToday(
      tracker: "c", title: "Caffeine", chart: "progress", first: "2026-12-16", last: "2026-12-16")
    panel.unit = "mg"
    panel.goal = PanelToday.Goal(
      name: "limit", comparator: "at_most", target: 400, value: 95, remaining: 305)
    let card = words.card(panel, id: "d-0", place: 0)
    #expect(!card.wide)
    guard case .goal(_, _, let text, let of, let left, let ring) = card.content else {
      Issue.record("\(card.content)")
      return
    }
    #expect(
      text == "95" && !ring && of == "of 400\u{00A0}mg so far" && left == "305\u{00A0}mg left")
    panel.goal?.value = 475
    panel.goal?.remaining = -75
    guard case .goal(_, _, _, _, let over, _) = words.content(panel) else { return }
    #expect(over == "over by 75\u{00A0}mg")
    // A ring's words sit beside and under its value, as the tile on the canvas sets them.
    panel.chart = "ring"
    panel.goal = PanelToday.Goal(
      name: "daily", comparator: "at_least", target: 2000, value: 750, remaining: 1250)
    panel.unit = "mL"
    guard case .goal(_, _, let water, let ofWater, let toGo, true) = words.content(panel) else {
      Issue.record("\(words.content(panel))")
      return
    }
    #expect(water == "750" && ofWater == "of 2,000\u{00A0}mL" && toGo == "1,250\u{00A0}mL to go")
  }

  @Test func aNumberSaysSoFarWhileItsPeriodRunsAndNoEntryWhenEmpty() {
    var panel = PanelToday(
      tracker: "s", title: "Sleep", chart: "number", period: "week", days: 7, first: "2026-12-14",
      last: "2026-12-20")
    panel.buckets = [
      PanelToday.Bucket(first: "2026-12-14", last: "2026-12-20", state: "open", value: 12)
    ]
    panel.value = 12
    panel.unit = "km"
    guard case .number(let value, let unit, let caption) = words.number(panel) else { return }
    #expect(value == "12" && unit == "km" && caption == "so far")
    panel.value = nil
    guard case .number(let missing, _, let none) = words.number(panel) else { return }
    #expect(missing == MenuModel.missing && none == "No entry yet")
    // Last night's session is whole, though the day it is filed under runs on.
    var night = PanelToday(
      tracker: "s", title: "Sleep", chart: "number", first: "2026-12-16", last: "2026-12-16")
    night.buckets = [
      PanelToday.Bucket(first: "2026-12-16", last: "2026-12-16", state: "open", value: 26_700)
    ]
    (night.value, night.duration, night.session) = (26_700, true, true)
    guard case .number(let slept, _, let closed) = words.number(night) else { return }
    #expect(slept == "7h 25m" && closed == nil)
  }

  @Test func aScaleSpansItsRangeWithItsEndsAndMiddleMarked() {
    var panel = Self.water()
    (panel.chart, panel.goal, panel.line, panel.unit) = ("line", nil, false, nil)
    panel.scale = 1...5
    guard case .line(_, _, _, let scale) = words.content(panel) else { return }
    #expect(scale == 1...5)
    #expect(PanelCardView.ticks(1...5).map(\.label) == ["1", "3", "5"])
    #expect(PanelCardView.ticks(0...5).map(\.label) == ["0", "5"])
  }

  @Test func aStreakCountsInItsOwnUnit() {
    var panel = PanelToday(
      tracker: "h", title: "Stretch", chart: "number", first: "2026-12-16", last: "2026-12-16")
    var streak = StreakToday(current: 1, best: 4, unit: "week", runs: 2)
    panel.streak = streak
    guard case .number(let value, _, let caption) = words.number(panel) else { return }
    #expect(value == "1" && caption == "week in a row · best 4")
    streak.current = 5
    panel.streak = streak
    guard case .number(_, _, let more) = words.number(panel) else { return }
    #expect(more == "weeks in a row")
  }

  @Test func aCalendarShowsAQuarterFromTheWeeksFirstDay() throws {
    var panel = PanelToday(
      tracker: "h", title: "Stretch", chart: "heatmap", period: "year", days: 365,
      first: "2026-01-01", last: "2026-12-31")
    panel.marks = true
    var day = try #require(words.date("2026-01-01"))
    var buckets: [PanelToday.Bucket] = []
    for index in 0..<365 {
      let text = day.formatted(.iso8601.year().month().day().timeZone(separator: .omitted))
      let state = index < 349 ? "closed" : index == 349 ? "open" : "future"
      buckets.append(
        PanelToday.Bucket(
          first: String(text.prefix(10)), last: String(text.prefix(10)), state: state,
          value: index % 5 == 0 ? nil : 1, mark: index % 5 == 0 || state == "future" ? nil : "done"
        ))
      day = words.calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }
    panel.buckets = buckets
    guard case .calendar(let columns, let rows, let months) = words.calendarGrid(panel) else {
      return
    }
    #expect(rows.first == "M" && rows.count == 7)
    #expect(columns.count >= PanelWords.menuWeeks && columns.count <= PanelWords.menuWeeks + 1)
    let cells = columns.flatMap { $0 }
    #expect(cells.contains { $0.state == .done } && cells.contains { $0.state == .noEntry })
    #expect(cells.contains { $0.state == .ahead } && cells.contains { $0.isOpen })
    #expect(months.map(\.text).contains("Dec"))
    #expect(columns[1].first?.spokenLabel.hasPrefix("Monday") == true)

    // Its weeks start on the panel's week start, not the locale's first weekday.
    panel.weekStart = 7
    guard case .calendar(let sunday, let sundayRows, _) = words.calendarGrid(panel) else {
      Issue.record("not a calendar")
      return
    }
    #expect(sundayRows.first == "S" && sundayRows[1] == "M" && sundayRows.count == 7)
    #expect(sunday.dropFirst().allSatisfy { $0.first?.spokenLabel.hasPrefix("Sunday") == true })
  }

  @Test func theMenuDrawsTheFirstDashboardsMenuPanelsAndKeepsSensitiveOnesApart() async {
    var water = Self.water()
    water.drawn = true
    var hidden = water
    hidden.surfaces = ["window"]
    var uncomputed = PanelToday(
      tracker: "s", title: "Sleep", chart: "number", first: "2026-12-16", last: "2026-12-16")
    (uncomputed.drawn, uncomputed.uncertain) = (true, true)
    var sensitive = PanelToday(
      tracker: "p", title: "Private", chart: "bars", first: "2026-12-16", last: "2026-12-16",
      sensitive: true)
    sensitive.drawn = true
    var several = water
    several.series = [
      PanelToday.Series(tracker: "water", title: "Water", chart: "bars", axis: "left")
    ]
    let library = MemoryLibrary(dashboards: [
      DashboardToday(
        name: "my-trackers", title: "My trackers",
        panels: [water, hidden, uncomputed, sensitive, several]),
      DashboardToday(name: "other", title: "Other", panels: [water]),
    ])
    let model = MenuModel(library: library)
    await model.refresh()
    let dashboard = model.dashboard
    #expect(dashboard?.title == "My trackers" && dashboard?.label == "My trackers · 2 panels")
    #expect(dashboard?.cards.map(\.tracker) == ["water", "p"])
    #expect(dashboard?.cards.last?.sensitive == true)
    #expect(DashboardSection.rows(dashboard?.cards ?? []).count == 2)
  }

  @Test func tilesPairUpAndWidePanelsStandAlone() {
    let tile = words.card(
      PanelToday(tracker: "a", title: "A", chart: "number", first: "", last: ""), id: "1",
      place: 0)
    let wide = words.card(Self.water(), id: "2", place: 0)
    let rows = DashboardSection.rows([tile, tile, tile, wide, tile])
    #expect(rows.map(\.count) == [2, 1, 1, 1])
  }

  @Test func aMetricTileWritesItsValueAsTheLocaleDoesAndNeverSaysSoFar() {
    var panel = PanelToday(
      tracker: "t", title: "T", chart: "number", period: "lifetime", days: 90,
      first: "2026-09-18", last: "2026-12-16")
    panel.buckets = [
      PanelToday.Bucket(first: "2026-09-18", last: "2026-12-16", state: "open", value: nil)
    ]
    func tile(_ text: TodayValue, duration: Bool = false) -> PanelCard.Content {
      (panel.text, panel.duration) = (text, duration)
      return words.number(panel)
    }
    let days = TodayValue(text: "672h", number: 28 * 86_400, unit: "s")
    #expect(tile(days, duration: true) == .number(value: "28d", unit: nil, caption: nil))
    let spread = TodayValue(text: "24m45s", number: 1485, unit: "s")
    #expect(tile(spread, duration: true) == .number(value: "25m", unit: nil, caption: nil))
    let rate = TodayValue(text: "-0.21 kg", number: -0.21, unit: "kg")
    #expect(tile(rate) == .number(value: "-0.21", unit: "kg", caption: nil))
    // A time of day keeps its own words.
    let clock = TodayValue(text: "08:10", number: 29_400, unit: "s")
    #expect(tile(clock) == .number(value: "08:10", unit: nil, caption: nil))
  }

  @Test func aQueryShowsEachGroupWithItsSize() {
    typealias Table = PanelToday.Table
    let done = Table.Column(id: "done", label: "Days done", stat: "count")
    var days = Table(
      source: "days", columns: [done],
      rows: [
        Table.Row(key: "1", size: 4, values: [3]), Table.Row(key: "5", size: 2, values: [0]),
      ], elements: 6, weekdays: true)
    guard case .rows(let rows, let scale) = words.query(days, chart: "bars") else {
      Issue.record("not rows")
      return
    }
    // Days done fill toward each weekday's own days, which the words name.
    #expect(rows.map(\.name) == ["Mon", "Fri"] && scale == 0...1)
    #expect(rows.map(\.detail) == ["75% · 3 of 4", "0% · 0 of 2"] && rows[0].value == 0.75)
    #expect(words.summary(days) == "Over 6 days")
    let mean = Table.Column(id: "mean", label: "Average", stat: "mean")
    days = Table(
      source: "entries",
      columns: [mean, Table.Column(id: "n", label: "Days", stat: "distinct_days")],
      rows: [
        Table.Row(key: "first", size: 3, values: [3.5, 3]),
        Table.Row(key: "4", label: "good", size: 1, values: [nil, 1]),
        Table.Row(key: "(none)", size: 9, values: [2.75, 8]),
      ], elements: 12, multi: true)
    #expect(
      words.query(days, chart: "table")
        == .table(
          header: ["", "Average", "Days"],
          rows: [["First", "3.5", "3"], ["Good", "—", "1"], ["None", "2.75", "8"]]))
    #expect(words.summary(days) == "From 12 entries · one entry can count in several groups")
  }

  @Test func recordsSayWhatIsNotComputedOrNotSetYet() {
    typealias Record = PanelToday.Record
    var best = Record(kind: "declared", label: "Longest", group: "run", value: 5400)
    (best.first, best.duration) = ("2026-12-08", true)
    var streak = Record(kind: "longest_streak", value: 4)
    (streak.first, streak.last, streak.per) = ("2026-12-08", "2026-12-11", "day")
    var gap = Record(kind: "longest_gap", value: 5)
    (gap.first, gap.last, gap.open) = ("2026-12-11", "2026-12-15", true)
    var unread = Record(kind: "declared", label: "Top weight")
    unread.computed = false
    let records = [best, unread, Record(kind: "best_day"), streak, gap]
    guard case .table(let header, let rows) = words.records(records) else {
      Issue.record("not a table")
      return
    }
    #expect(header == ["Record", "Best", "When"])
    #expect(rows[0] == ["Longest · Run", "1h 30m", "8 Dec"])
    #expect(
      rows[1] == ["Top weight", "Not computed", ""] && rows[2] == ["Best day", "None yet", ""])
    #expect(rows[3] == ["Longest streak", "4 days in a row", "8\u{2009}–\u{2009}11 Dec"])
    #expect(rows[4] == ["Longest gap", "5 days so far", "11\u{2009}–\u{2009}15 Dec"])
    #expect(
      words.summary(records: records, days: 16) == "Over 16 days · some records are not computed")
  }
}
