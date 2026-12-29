import Foundation
import Testing
import UnicordService

@testable import UnicordUI

/// Each kind of Today line, from goals shaped as the service returns them.
@MainActor struct TodayLinesTests {
  let words = TodayLines(locale: Locale(identifier: "en_US"))

  static func v(_ number: Double, _ unit: String? = nil, _ text: String? = nil) -> TodayValue {
    TodayValue(text: text ?? "\(number)", number: number, unit: unit)
  }

  static func goal(
    _ comparator: String, _ value: TodayValue?, of target: TodayValue, left: TodayValue? = nil,
    period: String = "day", measure: String = "value", state: GoalToday.State = .open,
    level: Bool = false, name: String = "daily"
  ) -> GoalToday {
    GoalToday(
      name: name, label: "", fraction: 0.5, state: state, value: value, target: target,
      remaining: left, comparator: comparator, period: period, measure: measure, level: level)
  }

  /// A row's lines, its units' non-breaking spaces read as spaces.
  func lines(_ tracker: TrackerToday) -> [String] {
    words.lines(tracker).map { $0.replacing("\u{00A0}", with: " ") }
  }

  func line(_ goal: GoalToday) -> String {
    lines(TrackerToday(slug: "t", name: "T", goals: [goal]))[0]
  }

  @Test func aTargetSaysWhatIsLeftAndWhenItIsMet() {
    let g = Self.goal(
      "at_least", Self.v(1250, "mL"), of: Self.v(2000, "mL"), left: Self.v(750, "mL"))
    #expect(line(g) == "1,250 of 2,000 mL · 750 mL left")
    let met = Self.goal(
      "at_least", Self.v(2100, "mL"), of: Self.v(2000, "mL"), left: Self.v(0, "mL"), state: .met)
    #expect(line(met) == "Goal met · 2,100 of 2,000 mL")
    let week = Self.goal(
      "at_least", Self.v(5400, "s"), of: Self.v(9000, "s"), left: Self.v(3600, "s"),
      period: "week")
    #expect(line(week) == "1h 30m of 2h 30m this week")
  }

  @Test func aLimitCountsDownSoFarAndSaysHowFarOverItIs() {
    let under = Self.goal(
      "at_most", Self.v(158, "mg"), of: Self.v(400, "mg"), left: Self.v(242, "mg"))
    #expect(line(under) == "158 of 400 mg so far · 242 mg left")
    let over = Self.goal(
      "at_most", Self.v(430, "mg"), of: Self.v(400, "mg"), left: Self.v(-30, "mg"))
    #expect(line(over) == "430 of 400 mg so far · over by 30 mg")
  }

  @Test func aDaysGoalCountsTheWeekSoFar() {
    let days = Self.goal(
      "at_least", Self.v(2, nil, "2 days"), of: Self.v(5, nil, "5 days"),
      left: Self.v(3, nil, "3 days"), period: "week", measure: "days")
    #expect(line(days) == "2 of 5 days this week so far")
    let one = Self.goal(
      "at_least", Self.v(0, nil, "0 days"), of: Self.v(1, nil, "1 day"), period: "week",
      measure: "days")
    #expect(line(one) == "0 of 1 day this week so far")
  }

  @Test func twoGoalsShowBothNamedAndCompact() {
    let caffeine = Self.goal(
      "at_most", Self.v(158, "mg"), of: Self.v(400, "mg"), left: Self.v(242, "mg"),
      name: "caffeine")
    let alcohol = Self.goal(
      "at_most", Self.v(3, nil, "3"), of: Self.v(2, nil, "2"), left: Self.v(-1, nil, "-1"),
      name: "alcohol")
    let tracker = TrackerToday(slug: "t", name: "T", goals: [caffeine, alcohol])
    #expect(
      lines(tracker) == [
        "Caffeine · 158 of 400 mg so far", "Alcohol · 3 of 2 so far · over by 1",
      ])
  }

  @Test func aLevelSaysTodayAndWhereItStandsWithNoRing() {
    let above = Self.goal("at_most", Self.v(80.3, "kg"), of: Self.v(78, "kg"), level: true)
    #expect(line(above) == "80.3 kg today · 2.3 kg above goal")
    let within = Self.goal("at_most", Self.v(77.5, "kg"), of: Self.v(78, "kg"), level: true)
    #expect(line(within) == "77.5 kg today · within goal")
    let row = MenuModel.row(TrackerToday(slug: "w", name: "W", goal: above), place: 0)
    #expect(row.fraction == nil && row.hasGoal)
  }

  @Test func missingIsNeverZero() {
    let none = Self.goal("at_least", nil, of: Self.v(2000, "mL"))
    #expect(line(none) == "No entry yet · 2,000 mL a day")
    let limit = Self.goal("at_most", nil, of: Self.v(400, "mg"))
    #expect(line(limit) == "No entry yet · at most 400 mg a day")
    #expect(words.lines(TrackerToday(slug: "t", name: "T")) == ["No entry yet"])
    let done = TrackerToday(slug: "t", name: "T", today: TodayValue(text: "done", number: 1))
    #expect(words.lines(done) == ["done today"])
  }

  @Test func aStreakShowsOnlyWhenOnWithTheBestWhenLonger() {
    func lines(_ streak: StreakToday?) -> [String] {
      words.lines(TrackerToday(slug: "t", name: "T", streak: streak))
    }
    #expect(lines(nil) == ["No entry yet"])
    #expect(
      lines(.init(current: 26, best: 27, unit: "day", runs: 3))[1] == "26 days in a row · best 27")
    #expect(lines(.init(current: 1, best: 1, unit: "day", runs: 1))[1] == "1 day in a row")
    #expect(lines(.init(current: 2, best: 2, unit: "week", runs: 1))[1] == "2 weeks in a row")
  }

  @Test func numbersReadAsTheLocaleWritesThem() {
    let g = Self.goal(
      "at_least", Self.v(1250.5, "mL"), of: Self.v(2000, "mL"), left: Self.v(749.5, "mL"))
    let german = TodayLines(locale: Locale(identifier: "de_DE"))
    #expect(german.progress(g, compact: false).hasPrefix("1.250,5 of 2.000\u{00A0}mL"))
  }

  @Test func aRowTakesTheHueItsColourNames() {
    let row = MenuModel.row(TrackerToday(slug: "w", name: "W", color: "blue"), place: 3)
    #expect(row.color == "blue" && TrackerGlyph.hue(row.color) == .sky)
  }
}
