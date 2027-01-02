import Foundation
import Testing
import UnicordFormat

@testable import UnicordService

/// The Food template under each of its choices: what it counts, the calorie goal's direction, the
/// weekly budget and the protein goal. Each use writes a tracker that reads without an error,
/// takes the lines that choice is meant for, and offers panels the engine computes.
@Suite struct FoodTemplateTests {
  struct Choice: Sendable, CustomStringConvertible {
    let params: [String: String]
    /// Lines logged, without their leading `- `.
    let lines: [String]
    /// The day each line is logged on, counted back from today; today for a line it leaves out.
    var back: [Int] = []

    var description: String {
      params.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
    }
  }

  static let calories = ["12:40 calories=650 food=\"chicken salad\"", "16:10 calories=320"]
  static let protein = ["08:10 protein=25", "13:00 protein=40 food=\"lentil soup\""]
  static let both = ["08:10 protein=25", "13:00 calories=540 protein=32", "16:10 calories=320"]

  static let choices = [
    Choice(params: [:], lines: calories),
    Choice(params: ["calorie_goal": "2000"], lines: calories),
    Choice(params: ["calorie_goal": "2000", "direction": "at_least"], lines: calories),
    Choice(params: ["weekly_budget": "true"], lines: calories),
    Choice(params: ["weekly_budget": "true", "weekly_goal": "14000"], lines: calories),
    Choice(
      params: ["weekly_budget": "true", "weekly_goal": "10000", "direction": "at_least"],
      lines: calories),
    Choice(
      params: ["track": "calories", "meal": "true", "carbs_fat": "true", "fibre": "true"],
      lines: ["19:30 calories=540 meal=dinner carbs=60 fat=18 fibre=9"]),
    Choice(params: ["track": "protein"], lines: protein),
    Choice(params: ["track": "protein", "protein_goal": "90"], lines: protein),
    Choice(params: ["track": "both"], lines: both),
    Choice(
      params: [
        "track": "both", "calorie_goal": "1800", "direction": "at_least", "protein_goal": "90",
        "show_streak": "true",
      ], lines: both),
  ]

  /// A use of Food with `choice`'s params and its lines logged, its offered panels written
  /// to a dashboard, read at 22:30.
  static func used(_ choice: Choice, in folders: Folders) async throws -> (
    TrackerToday, [PanelToday]
  ) {
    let today = BuiltInTodayTests.today
    let start = today.adding(days: -(choice.back.max() ?? 0))
    let slug = try await BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(start, 6, 0)
    ).useTemplate("health/food", params: choice.params)
    for (index, line) in choice.lines.enumerated() {
      let back = index < choice.back.count ? choice.back[index] : 0
      let library = try BuiltInTodayTests.library(
        folders, at: BuiltInTodayTests.instant(today.adding(days: -back), 23, 50))
      if case .refused(let error, let diagnostics) = await library.record(tracker: slug, line: line)
      {
        Issue.record("\(choice): \(line) refused: \(error) \(diagnostics.map(\.code))")
      }
    }
    let written = try BuiltInPanelTests.panels(
      "health/food", params: choice.params, tracker: slug)
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    let file = """
      ---
      unicord: 1
      type: dashboard
      id: "7b1e6f72-4c8a-4d3f-9b2a-3e5c8d0a1f24"
      name: offered
      panels:
      \(FolderLibrary.indented(written, by: "  "))
      ---

      """
    try file.write(
      to: folders.data.appending(path: "dashboards/offered.md"), atomically: true, encoding: .utf8)
    let read = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(today, 22, 30))
    let snapshot = await read.snapshot()
    let errors = snapshot.problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(choice): \(errors.map { "\($0.path) \($0.code)" })")
    let tracker = try #require(snapshot.trackers.first { $0.slug == slug })
    let panels = try #require(await read.dashboards().first).panels
    #expect(panels.count == written.count, "\(choice)")
    return (tracker, panels)
  }

  @Test(arguments: choices)
  func everyChoiceReadsAndComputesItsPanels(_ choice: Choice) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels) = try await Self.used(choice, in: folders)
    #expect(tracker.today != nil, "\(choice): today's value is missing")
    for goal in tracker.goals {
      #expect(goal.state != .uncertain, "\(choice): \(goal.label) is uncertain")
    }
    for metric in tracker.metrics {
      #expect(!metric.uncertain, "\(choice): \(metric.name) is uncertain")
    }
    #expect(!panels.isEmpty, "\(choice)")
    for (index, panel) in panels.enumerated() {
      #expect(
        panel.drawn && !panel.uncertain && panel.problems.isEmpty,
        "\(choice) panel \(index): \(panel.problems)")
    }
  }

  @Test func countsWhatIsChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateSwitchTests().builtIn(folders)
    for track in ["calories", "protein", "both"] {
      _ = try await library.useTemplate("health/food", params: ["track": track])
    }
    let calories = try folders.text("trackers/food.md")
    #expect(calories.contains("calories: {kind: quantity") && !calories.contains("protein: {"))
    #expect(!calories.contains("goals:") && calories.contains("polarity: neutral"))
    let protein = try folders.text("trackers/food-2.md")
    #expect(!protein.contains("calories: {") && protein.contains("protein: {kind: quantity"))
    let both = try folders.text("trackers/food-3.md")
    #expect(both.contains("calories: {kind: quantity") && both.contains("protein: {kind: quantity"))
    for text in [calories, protein, both] {
      #expect(!text.contains("meal:") && !text.contains("carbs:") && !text.contains("fibre:"))
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func judgesTheCalorieGoalByItsDirection() async throws {
    let cases: [([String: String], String, String)] = [
      (["calorie_goal": "2000"], "calories", "at_most"),
      (["calorie_goal": "2000", "direction": "at_least"], "calories", "at_least"),
      (["weekly_budget": "true", "weekly_goal": "14000"], "calories-week", "at_most"),
      (
        ["weekly_budget": "true", "weekly_goal": "10000", "direction": "at_least"],
        "calories-week", "at_least"
      ),
    ]
    for (params, name, comparator) in cases {
      let folders = try Folders()
      defer { folders.remove() }
      let (tracker, _) = try await Self.used(
        Choice(params: params, lines: Self.calories), in: folders)
      let goal = try #require(tracker.goals.first, "\(params)")
      #expect(tracker.goals.count == 1 && goal.name == name, "\(params)")
      #expect(goal.comparator == comparator && goal.state == .open, "\(params)")
      #expect(goal.value?.number == 970, "\(params)")
    }
  }

  @Test func aWeeklyBudgetJudgesTheWeekInsteadOfTheDay() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    // The daily goal is not asked while the weekly budget is on, so a value given for it is left
    // out with the goal it would fill.
    let choice = Choice(
      params: ["weekly_budget": "true", "weekly_goal": "14000", "calorie_goal": "2000"],
      lines: Self.calories)
    let tracker = try await Self.used(choice, in: folders).0
    #expect(tracker.goals.map(\.name) == ["calories-week"])
    let goal = try #require(tracker.goal)
    #expect(goal.period == "week" && goal.target?.number == 14000 && goal.ends == "2026-12-20")
    #expect(goal.remaining?.number == 13030)
  }

  @Test func countsProteinTowardItsOwnGoal() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let choice = Choice(params: ["track": "both", "protein_goal": "90"], lines: Self.both)
    let tracker = try await Self.used(choice, in: folders).0
    #expect(tracker.today?.number == 860 && tracker.today?.unit == "kcal")
    let goal = try #require(tracker.goals.first { $0.name == "protein" })
    #expect(goal.comparator == "at_least" && goal.value?.number == 57)
    #expect(goal.target?.number == 90 && goal.remaining?.number == 33)
  }

  @Test func aWeekAveragesOnlyTheDaysLogged() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    // Monday and Tuesday logged, today (Wednesday) not: 1510 kcal over 2 days.
    let choice = Choice(
      params: [:], lines: ["12:40 calories=650", "16:10 calories=320", "19:30 calories=540"],
      back: [2, 2, 1])
    let panels = try await Self.used(choice, in: folders).1
    let weeks = try #require(panels.first { (12...13).contains($0.buckets.count) })
    let week = try #require(weeks.buckets.last)
    #expect(week.first == "2026-12-14" && week.state == "open" && week.value == 755)
  }
}
