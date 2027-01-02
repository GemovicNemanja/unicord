import Foundation
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// Every built-in template used in a disposable folder, its examples logged on the days a person
/// would log them, and today's numbers read as the menu's glance reads them: nothing the canvas
/// shows as a value is uncertain.
@Suite struct BuiltInTodayTests {
  /// One template's use: its params, with the switches its examples need turned on, and the day
  /// each of its examples is logged on, counted back from today (0 is today).
  struct Use: Sendable, CustomStringConvertible {
    let template: String
    let params: [String: String]
    let daysBack: [Int]

    var description: String { template }
  }

  static let uses = [
    Use(
      template: "health/water", params: ["other_drinks": "true", "caffeine": "true"],
      daysBack: [0, 0]),
    Use(template: "health/sleep", params: [:], daysBack: [1, 0]),
    Use(
      template: "health/weight",
      params: [
        "goal_weight": "78", "body_fat": "true", "measurements": "true",
        "more_measurements": "true", "reach_date": "true",
      ],
      daysBack: [1, 0]),
    Use(template: "health/exercise", params: [:], daysBack: [1, 0]),
    Use(template: "health/mood", params: [:], daysBack: [0, 0]),
    Use(
      template: "health/medication", params: ["medicine": "First medicine"], daysBack: [0, 0, 1]),
    Use(template: "health/caffeine-and-alcohol", params: [:], daysBack: [0, 0]),
    Use(
      template: "health/food",
      params: [
        "track": "both", "calorie_goal": "2000", "protein_goal": "90", "meal": "true",
        "carbs_fat": "true", "fibre": "true",
      ],
      daysBack: [0, 0, 1]),
    Use(
      template: "health/steps", params: ["distance": "true", "active_minutes": "true"],
      daysBack: [0, 0]),
    Use(
      template: "body/symptoms",
      params: ["triggers": "true", "treatments": "true", "location": "true"], daysBack: [0, 0, 0]),
    Use(template: "body/period", params: [:], daysBack: [1, 0]),
    Use(
      template: "body/digestion",
      params: [
        "urgency": "true", "pain_and_bloating": "true", "what_you_ate": "true", "blood": "true",
        "note": "true",
      ],
      daysBack: [0, 0, 1]),
    Use(template: "habits/daily-habit", params: ["name": "First habit"], daysBack: [2, 0, 1]),
    Use(
      template: "habits/quit-or-cut-down",
      params: [
        "what": "First habit", "cravings": "true", "money": "true", "cost_per_day": "8 EUR",
      ],
      daysBack: [1, 0]),
    Use(
      template: "vitals/a-reading-each-day",
      params: ["name": "First reading", "unit": "bpm", "note": "true"], daysBack: [0, 0, 1]),
  ]

  /// Wednesday 16 December 2026, 22:30 in the test zone: the week opened on Monday.
  static let today = Day("2026-12-16")!
  static let zone = Zone(identifier: "Europe/Belgrade")!

  /// The instant of a clock on a day in the test zone.
  static func instant(_ day: Day, _ hour: Int, _ minute: Int) -> Int {
    zone.resolve(day, ClockTime(hour: hour, minute: minute)!).settled.milliseconds
  }

  static func library(_ folders: Folders, at instant: Int) throws -> FolderLibrary {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: FolderLibraryTests.templates,
      zone: "Europe/Belgrade", clock: { instant }, random: Seeded(),
      watch: FolderWatch.Source.manual().source)
  }

  /// A template's examples that fit on one line, without their leading `- `.
  static func examples(_ template: String) throws -> [String] {
    let root = try #require(FolderLibraryTests.templates)
    let bytes = try Data(contentsOf: root.appending(path: "\(template).md"))
    let read = FileReader.read(Array(bytes), file: "\(template).md")
    let frontmatter = try #require(read.frontmatter.map(Value.init))
    return (frontmatter["examples"]?.items ?? []).compactMap(\.string)
      .filter { !$0.contains("\n") }.map { String($0.dropFirst(2)) }
  }

  /// The tracker a use made, after its examples were logged, as it stands at 22:30 today.
  static func used(_ use: Use, in folders: Folders) async throws -> TrackerToday {
    let start = today.adding(days: -(use.daysBack.max() ?? 0))
    let slug = try await library(folders, at: instant(start, 6, 0))
      .useTemplate(use.template, params: use.params)
    let examples = try examples(use.template)
    #expect(examples.count == use.daysBack.count, "\(use.template)")
    for (line, back) in zip(examples, use.daysBack) {
      // Each example is logged that day, after the clock it names.
      let library = try library(folders, at: instant(today.adding(days: -back), 23, 50))
      if case .refused(let error, let diagnostics) = await library.record(tracker: slug, line: line)
      {
        Issue.record("\(use.template): \(line) refused: \(error) \(diagnostics.map(\.code))")
      }
    }
    let snapshot = try await library(folders, at: instant(today, 22, 30)).snapshot()
    let errors = snapshot.problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(use.template): \(errors.map(\.code))")
    return try #require(snapshot.trackers.first { $0.slug == slug })
  }

  @Test(arguments: uses)
  func todayIsNeverUncertainWhereTheCanvasShowsAValue(_ use: Use) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let tracker = try await Self.used(use, in: folders)
    #expect(tracker.today != nil, "\(use.template): today's value is missing")
    for goal in tracker.goals {
      #expect(goal.state != .uncertain, "\(use.template): \(goal.label) is uncertain")
      #expect(goal.target != nil && goal.ends != nil, "\(use.template): \(goal.label)")
    }
  }

  @Test func eachGlanceReadsAsTheCanvasShowsIt() async throws {
    var trackers: [String: TrackerToday] = [:]
    for use in Self.uses {
      let folders = try Folders()
      defer { folders.remove() }
      trackers[use.template] = try await Self.used(use, in: folders)
    }
    func mL(_ n: Double) -> TodayValue { TodayValue(text: "\(Int(n)) mL", number: n, unit: "mL") }

    // Water: 750 of 2000 mL so far, 1250 to go.
    let water = try #require(trackers["health/water"]?.goal)
    #expect(water.value == mL(750) && water.target == mL(2000) && water.remaining == mL(1250))
    #expect(water.state == .open && water.ends == "2026-12-16")
    #expect(water.comparator == "at_least" && water.period == "day" && !water.level)
    #expect(trackers["health/water"]?.color == "sky")

    // Sleep: last night only, 6h15m of 8h, 1h45m under the goal.
    let sleep = try #require(trackers["health/sleep"])
    #expect(sleep.today?.text == "6h15m" && sleep.goal?.remaining?.text == "1h45m")
    // The nights of this week judged so far: last night's short sleep missed; tonight is open.
    #expect(sleep.goal?.daysMet == 0 && sleep.goal?.daysJudged == 1)

    // Exercise: the week so far, 1h30m of 2h30m, an hour to go, and no streak until turned on.
    let exercise = try #require(trackers["health/exercise"])
    #expect(exercise.goal?.value?.text == "1h30m" && exercise.goal?.remaining?.text == "1h")
    #expect(exercise.goal?.ends == "2026-12-20" && exercise.streak == nil)

    // Caffeine and alcohol: both limits count down so far.
    let intake = try #require(trackers["health/caffeine-and-alcohol"])
    #expect(intake.goals.map(\.name) == ["caffeine", "alcohol"])
    #expect(intake.goals.map(\.state) == [.open, .open])
    #expect(intake.goals[0].remaining?.text == "305 mg" && intake.goals[0].value?.text == "95 mg")
    #expect(intake.goals[1].remaining?.number == 1 && intake.goals[1].value?.number == 1)
    #expect(intake.goals.map(\.comparator) == ["at_most", "at_most"])

    // Steps: two readings today count the higher one, so 10230 meets the goal of 8000.
    let steps = try #require(trackers["health/steps"])
    #expect(steps.today?.text == "10230 steps" && steps.goal?.state == .met)
    #expect(steps.goal?.target?.number == 8000 && steps.color == "green")

    // Daily habit: 2 of 7 days this week so far, the skipped day left out; a weekly streak that
    // has not closed a week yet.
    let habit = try #require(trackers["habits/daily-habit"])
    #expect(habit.goal?.value?.text == "2 days" && habit.goal?.remaining?.text == "5 days")
    #expect(habit.goal?.measure == "days" && habit.goal?.period == "week")
    #expect(habit.streak == StreakToday(current: 0, best: 0, unit: "week", runs: 0))

    // Quit or cut down: a slip yesterday ended the first run; today is open.
    let quit = try #require(trackers["habits/quit-or-cut-down"])
    #expect(quit.goal?.state == .open && quit.goal?.remaining?.number == 0)
    #expect(quit.streak?.unit == "day" && quit.streak?.current == 0)

    // Digestion: two times today, never private unless the person asks, in the green family.
    let digestion = try #require(trackers["body/digestion"])
    #expect(digestion.today?.number == 2 && !digestion.sensitive && digestion.streak == nil)
    #expect(digestion.color == "green" && digestion.goals.isEmpty)

    // Medication: taken today, without a streak until turned on, the last dose 1h20m ago.
    let medicine = try #require(trackers["health/medication"])
    #expect(medicine.today?.text == "done" && medicine.streak == nil && medicine.sensitive)
    #expect(Self.metric("since_last", of: medicine) == "1h20m")

    // The metrics each template's panels show at a glance.
    #expect(Self.metric("days_free", of: quit) == "1")
    #expect(Self.metric("money_kept", of: quit) == "8 EUR")
    let period = try #require(trackers["body/period"])
    let weight = try #require(trackers["health/weight"])
    #expect(Self.metric("cycle_day", of: period) == "2")
    #expect(Self.metric("trend", of: weight) == "81.4 kg")
    #expect(Self.metric("last_caffeine", of: intake) == "08:10")

    // A reading each day: today's first reading, in the unit given on use, with no goal.
    let reading = try #require(trackers["vitals/a-reading-each-day"])
    #expect(reading.today?.text == "58 bpm" && reading.goal == nil && reading.streak == nil)
  }

  /// A metric's value as the glance writes it, or why there is none.
  static func metric(_ name: String, of tracker: TrackerToday) -> String {
    guard let metric = tracker.metrics.first(where: { $0.name == name }) else { return "absent" }
    return metric.value?.text ?? (metric.uncertain ? "uncertain" : "missing")
  }

  @Test func everyNowAndDayMetricIsComputed() async throws {
    for use in Self.uses {
      let folders = try Folders()
      defer { folders.remove() }
      let tracker = try await Self.used(use, in: folders)
      for metric in tracker.metrics {
        #expect(!metric.uncertain, "\(use.template): \(metric.name) is uncertain")
      }
    }
  }

  @Test func aGoalOnAReadingIsALevelNotAnAmount() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let use = Use(
      template: "health/weight",
      params: ["goal_weight": "78", "body_fat": "true", "measurements": "true"], daysBack: [1, 0])
    let goal = try #require(try await Self.used(use, in: folders).goal)
    #expect(goal.level && goal.comparator == "at_most" && goal.value?.number == 81.1)
  }

  /// "When I’d reach my goal" is a date once the trend has 4 weeks behind it: 81.4 kg 29 days ago
  /// and a trend of 81.37 kg today fall 0.03 kg in 28 days, so 81.3 kg is 66 days on.
  @Test func theGoalDateComesFromFourWeeksOfTheTrend() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let measured = ["body_fat": "true", "measurements": "true", "reach_date": "true"]
    let use = Use(
      template: "health/weight", params: measured.merging(["goal_weight": "81.3"]) { $1 },
      daysBack: [29, 0])
    let tracker = try await Self.used(use, in: folders)
    #expect(Self.metric("reach_by", of: tracker) == "2027-02-20")
    let away = Use(
      template: "health/weight",
      params: measured.merging(["goal_weight": "85", "direction": "up"]) { $1 }, daysBack: [29, 0])
    let other = try Folders()
    defer { other.remove() }
    #expect(Self.metric("reach_by", of: try await Self.used(away, in: other)) == "missing")
  }
}
