import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// A built-in whose readings are judged only against a range the person chose: the unit is the
/// text its choice writes, the range and its share appear only once both numbers are given, and
/// the panels the use writes bind them.
@Suite struct BuiltInOwnRangeTests {
  static let template = "vitals/blood-sugar"

  /// Readings in mmol/L from Thursday 10 December, the day of use, to today, Wednesday 16
  /// December: two on Friday, one on Tuesday and two today. The numbers are arbitrary.
  static let readings: [(back: Int, line: String)] = [
    (5, "07:10 6 when=fasting"), (5, "13:30 10 when=after_meal"), (1, "22:00 7 when=bedtime"),
    (0, "07:05 3.5 when=fasting"), (0, "12:40 6.5 when=before_meal"),
  ]

  static func used(_ folders: Folders, params: [String: String]) async throws
    -> (slug: String, tracker: TrackerToday, panels: [PanelToday])
  {
    let today = BuiltInTodayTests.today
    let slug = try await BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(today.adding(days: -6), 6, 0)
    ).useTemplate(template, params: params, panels: .create(title: "My trackers"))
    for (back, line) in readings {
      let library = try BuiltInTodayTests.library(
        folders, at: BuiltInTodayTests.instant(today.adding(days: -back), 23, 50))
      if case .refused(let error, let codes) = await library.record(tracker: slug, line: line) {
        Issue.record("\(line) refused: \(error) \(codes.map(\.code))")
      }
    }
    let library = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(today, 22, 30))
    let snapshot = await library.snapshot()
    let errors = snapshot.problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map { "\($0.path) \($0.code)" })")
    let tracker = try #require(snapshot.trackers.first { $0.slug == slug })
    let panels = try #require(await library.dashboards().first).panels
    return (slug, tracker, panels)
  }

  @Test func writesTheUnitAsItsTextAndNoRangeUntilOneIsChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateUseTests().library(folders)
    _ = try await library.useTemplate(Self.template, params: [:])
    let plain = try folders.text("trackers/blood-sugar.md")
    #expect(plain.contains("\ntitle: \"Blood sugar\"\n"), "\(plain)")
    #expect(
      plain.contains(
        "\nvalue: {kind: quantity, unit: \"mg/dL\", min: 0, label: Reading}\n"
      ), "\(plain)")
    #expect(plain.contains("\nsensitivity: sensitive\n"))
    #expect(plain.contains("\ncolor: cyan\n") && plain.contains("\nicon: droplet\n"))
    #expect(plain.contains("\nquick_log: [value, when]\n"))
    #expect(plain.contains("\naggregate:\n  value: {day: mean, period: mean, weight: entry}\n"))
    #expect(!plain.contains("goals:") && !plain.contains("carbs:") && !plain.contains("display:"))
    // The range switch without its two numbers writes no range.
    _ = try await library.useTemplate(
      Self.template, params: ["my_range": "true", "range_low": "50"])
    #expect(!(try folders.text("trackers/blood-sugar-2.md")).contains("goals:"))
    _ = try await library.useTemplate(
      Self.template,
      params: ["unit": "mmol_l", "my_range": "true", "range_low": "5.5", "range_high": "9.5"])
    let ranged = try folders.text("trackers/blood-sugar-3.md")
    #expect(ranged.contains("unit: \"mmol/L\"") && ranged.contains("display: {precision: 1}"))
    #expect(
      ranged.contains("\n  range:\n    - {from: 2026-12-15, period: day, between: [5.5, 9.5]}\n"),
      "\(ranged)")
    // The text is written; the option word never is, and a text the choice does not list is
    // refused.
    #expect(!ranged.contains("mmol_l") && !ranged.contains("{{"))
    await #expect(throws: LibraryError.invalidArguments("unit")) {
      try await library.useTemplate(Self.template, params: ["unit": "mmol/L"])
    }
    // A range whose low end is above its high end would judge every reading outside it, so the
    // use refuses it before writing anything.
    await #expect(throws: LibraryError.invalidArguments("range_high")) {
      try await library.useTemplate(
        Self.template, params: ["my_range": "true", "range_low": "150", "range_high": "50"],
        panels: .create(title: "Reversed"))
    }
    #expect(!TemplateUseTests().exists(folders, "trackers/blood-sugar-4.md"))
    #expect(!TemplateUseTests().exists(folders, "dashboards/reversed.md"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func countsTheReadingsInsideTheRangeThePersonChose() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (slug, tracker, panels) = try await Self.used(
      folders,
      params: ["unit": "mmol_l", "my_range": "true", "range_low": "5.5", "range_high": "9.5"])

    // Today: the mean of 3.5 and 6.5, in the unit chosen, judged against the range so far.
    #expect(tracker.today?.number == 5 && tracker.today?.unit == "mmol/L", "\(tracker)")
    #expect(tracker.goal?.comparator == "between" && tracker.streak == nil)

    // The panels the use wrote bind the range: no reference is left in the dashboard.
    let dashboard = try folders.text("dashboards/my-trackers.md")
    #expect(dashboard.contains("if(value < 5.5, 'below', if(value > 9.5, 'above', 'in range'))"))
    #expect(!dashboard.contains("{{") && dashboard.contains("tracker: \(slug)"), "\(dashboard)")
    #expect(panels.count == 4)

    // The 7-day average is the mean of its 5 readings, each counted once, whichever day it was
    // on; 3 of its 7 days hold a reading.
    let average = try #require(panels[0].value)
    #expect(abs(average - 33 / 5) < 1e-9 && panels[0].daysWithData == 3, "\(panels[0])")

    // A week of readings: each day's mean, the range drawn and judged on the days with one.
    let week = panels[1].buckets.map(\.value)
    #expect(week == [nil, 8, nil, nil, nil, 7, 5], "\(week)")
    #expect(panels[1].buckets[1].goal == "met" && panels[1].buckets[5].goal == "met")

    // By when: every reading counts in the average of when it was taken, most readings first.
    let when = panels[2].table?.rows.map { "\($0.key) \($0.size) \($0.values)" }
    #expect(
      when == [
        "fasting 2 [Optional(4.75), Optional(2.0)]", "after_meal 1 [Optional(10.0), Optional(1.0)]",
        "bedtime 1 [Optional(7.0), Optional(1.0)]",
        "before_meal 1 [Optional(6.5), Optional(1.0)]",
      ], "\(String(describing: when))")

    // In the range: each reading counted once, inside, above or below, never a day's mean.
    let range = panels[3].table?.rows.map { "\($0.key) \($0.size)" }
    #expect(range == ["in range 3", "above 1", "below 1"], "\(String(describing: range))")
  }

  @Test func leavesTheShareOutWithoutARange() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (_, tracker, panels) = try await Self.used(folders, params: ["unit": "mmol_l"])
    #expect(tracker.goals.isEmpty && panels.count == 3)
    #expect(panels[1].buckets.allSatisfy { $0.goal == nil })
    let dashboard = try folders.text("dashboards/my-trackers.md")
    #expect(!dashboard.contains("in range") && !dashboard.contains("{{"), "\(dashboard)")
  }
}
