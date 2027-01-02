import Foundation
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// The Symptoms template: "None today", the three-word scale, an open list of treatments and each
/// preset. Every use writes a tracker that reads without an error and offers panels the engine
/// computes.
@Suite struct SymptomsTemplateTests {
  static let template = "body/symptoms"

  /// A library over `folders` whose clock reads `instant`.
  static func library(_ folders: Folders, at instant: Int, zone: String = "Europe/Belgrade") throws
    -> FolderLibrary
  {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: FolderLibraryTests.templates,
      zone: zone, clock: { instant }, random: Seeded(), watch: FolderWatch.Source.manual().source)
  }

  /// The offered panels of a use with `params`, written to a dashboard of their own, as read at
  /// `instant`.
  static func offered(
    _ params: [String: String], tracker: String, in folders: Folders, at instant: Int,
    template: String = template
  ) async throws -> [PanelToday] {
    let written = try BuiltInPanelTests.panels(template, params: params, tracker: tracker)
    try dashboard(written, in: folders)
    let read = try library(folders, at: instant)
    let problems = await read.snapshot().problems.filter { $0.path.hasPrefix("dashboards/") }
    #expect(problems.isEmpty, "\(params): \(problems.map(\.code))")
    let panels = try #require(await read.dashboards().first).panels
    #expect(panels.count == written.count, "\(params)")
    return panels
  }

  static func dashboard(_ panels: [String], in folders: Folders) throws {
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    let file = """
      ---
      unicord: 1
      type: dashboard
      id: "3c9e2b57-8d41-4f6a-b0e2-5a7d1c4f9e38"
      name: offered
      panels:
      \(FolderLibrary.indented(panels, by: "  "))
      ---

      """
    try file.write(
      to: folders.data.appending(path: "dashboards/offered.md"), atomically: true, encoding: .utf8)
  }

  static func record(_ line: String, tracker: String, in library: FolderLibrary) async
    -> LoggedEntry?
  {
    switch await library.record(tracker: tracker, line: line) {
    case .written(let entry): return entry
    case .refused(let error, let diagnostics):
      Issue.record("\(line) refused: \(error) \(diagnostics.map(\.code))")
      return nil
    }
  }

  static func computed(_ panels: [PanelToday], _ context: String) {
    for (index, panel) in panels.enumerated() {
      #expect(
        panel.drawn && !panel.uncertain && panel.problems.isEmpty,
        "\(context) panel \(index): \(panel.problems)")
    }
  }

  // MARK: None today

  @Test func noneTodayLogsADayInOneTap() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let today = BuiltInTodayTests.today
    let yesterday = today.adding(days: -1)
    let slug = try await Self.library(folders, at: BuiltInTodayTests.instant(yesterday, 6, 0))
      .useTemplate(Self.template, params: ["show_streak": "true"])
    let before = try Self.library(folders, at: BuiltInTodayTests.instant(yesterday, 20, 0))
    _ = await Self.record("15:00 5 symptom=headache", tracker: slug, in: before)
    let library = try Self.library(folders, at: BuiltInTodayTests.instant(today, 21, 0))
    let action = try #require(
      await library.snapshot().trackers.first { $0.slug == slug }?.actions.first)
    #expect(action == ActionSummary(id: "none-today", label: "None today", oneTap: true))
    let logged = try await library.perform(action: "none-today", tracker: slug)
    #expect(logged.line.hasPrefix("0 ^") && logged.day == today.description, "\(logged.line)")
    let tracker = try #require(await library.snapshot().trackers.first { $0.slug == slug })
    // Today reads as 0, none, and the day counts toward the streak as a logged day.
    #expect(tracker.today?.number == 0 && tracker.sensitive)
    #expect(tracker.streak?.current == 2)
    let panels = try await Self.offered(
      ["show_streak": "true"], tracker: slug, in: folders,
      at: BuiltInTodayTests.instant(today, 21, 0))
    Self.computed(panels, "none today")
    // None today is in no symptom's chart.
    for panel in panels {
      #expect(!panel.groups.contains { $0.name == "(none)" }, "\(panel.label ?? panel.chart)")
    }
  }

  // MARK: Mild, moderate, severe

  @Test func ratesInThreeWordsWhenAsked() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let today = BuiltInTodayTests.today
    let params = ["words": "true", "show_streak": "true"]
    let slug = try await Self.library(folders, at: BuiltInTodayTests.instant(today, 6, 0))
      .useTemplate(Self.template, params: params)
    let text = try folders.text("trackers/\(slug).md")
    #expect(!text.contains("\nvalue:"))
    #expect(
      text.contains(
        "severity: {kind: scale, min: 0, max: 3, labels: [none, mild, moderate, severe]"))
    let library = try Self.library(folders, at: BuiltInTodayTests.instant(today, 21, 0))
    _ = await Self.record("15:00 symptom=headache severity=2", tracker: slug, in: library)
    _ = await Self.record("18:00 symptom=back_pain severity=1", tracker: slug, in: library)
    let none = try await library.perform(action: "none-today", tracker: slug)
    #expect(none.line.hasPrefix("severity=0 ^"), "\(none.line)")
    let tracker = try #require(await library.snapshot().trackers.first { $0.slug == slug })
    #expect(tracker.today?.number == 2)
    // The streak counts a day by its 0 to 10 value, which this form does not hold, so its switch
    // is not asked and no streak is written rather than one that misses None today.
    #expect(tracker.streak == nil && !text.contains("enabled: true"))
    let panels = try await Self.offered(
      params, tracker: slug, in: folders, at: BuiltInTodayTests.instant(today, 22, 30))
    Self.computed(panels, "words")
  }

  // MARK: Options

  @Test func takesATreatmentOfTheirOwnAndEachOptionWhenOn() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let today = BuiltInTodayTests.today
    let params = [
      "location": "true", "feels": "true", "how_long": "true", "triggers": "true",
      "treatments": "true", "crash_days": "true", "energy": "true",
    ]
    let slug = try await Self.library(folders, at: BuiltInTodayTests.instant(today, 6, 0))
      .useTemplate(Self.template, params: params)
    let text = try folders.text("trackers/\(slug).md")
    #expect(
      text.contains(
        "treatment: {kind: choice, multiple: true, options: [\"rest\", \"pain_reliever\", \"heat\", \"cold\", \"stretching\"], open: true"
      ))
    #expect(text.contains("side: {kind: choice, options: [left, right, both]"))
    let library = try Self.library(folders, at: BuiltInTodayTests.instant(today, 22, 0))
    let lines = [
      "09:00 energy=4",
      "13:10 5 symptom=headache location=head,face side=right feels=pressing lasted=45m",
      "14:00 3 symptom=headache treatment=magnesium,rest helped=false",
      "17:30 6 symptom=fatigue crash=true",
    ]
    for line in lines {
      let entry = try #require(await Self.record(line, tracker: slug, in: library), "\(line)")
      #expect(entry.warnings.allSatisfy { $0.severity != .error }, "\(line)")
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
    let panels = try await Self.offered(
      params, tracker: slug, in: folders, at: BuiltInTodayTests.instant(today, 22, 30))
    Self.computed(panels, "every option")
    // Energy alone names no symptom, so the days with each symptom hold only the two rated.
    let days = try #require(panels.first { $0.label == "Days with each symptom" })
    #expect(days.groups.map(\.name).sorted() == ["fatigue", "headache"])
    #expect(days.groups.allSatisfy { $0.values.last == 1 }, "\(days.groups)")
    let crash = try #require(panels.first { $0.label == "Crash days a month" })
    #expect(crash.buckets.last?.value == 1)
    let energy = try #require(panels.first { $0.label == "Energy" })
    #expect(energy.buckets.last?.value == 4)
  }

  @Test func leavesEveryOptionOutUntilItIsOn() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    _ = try await Self.library(
      folders, at: BuiltInTodayTests.instant(BuiltInTodayTests.today, 6, 0)
    )
    .useTemplate(Self.template, params: [:])
    let text = try folders.text("trackers/symptoms.md")
    for field in ["severity", "location", "side", "feels", "lasted", "triggers", "treatment"] {
      #expect(!text.contains("\n    \(field): {"), "\(field)")
    }
    for field in ["helped", "crash", "energy"] {
      #expect(!text.contains("\n    \(field): {"), "\(field)")
    }
    #expect(text.contains("value: {kind: scale, min: 0, max: 10"))
    #expect(text.contains("sensitivity: sensitive") && text.contains("title: \"Symptoms\""))
  }

  // MARK: Presets

  @Test func listsSixPresetsAfterTheTemplate() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let listed = await (try Self.library(folders, at: 0)).templates()
    let symptoms = listed.filter { $0.id.hasPrefix("body/symptoms@") }
    #expect(
      symptoms.map(\.id) == [
        "body/symptoms@5", "body/symptoms@5#pain", "body/symptoms@5#allergies",
        "body/symptoms@5#menopause", "body/symptoms@5#long-covid", "body/symptoms@5#skin",
        "body/symptoms@5#premenstrual",
      ])
    #expect(
      symptoms.dropFirst().map(\.name) == [
        "Pain", "Allergies", "Menopause", "Long COVID and fatigue", "Skin",
        "Premenstrual symptoms",
      ])
    #expect(symptoms.dropFirst().allSatisfy { $0.presetOf == "body/symptoms@5" })
  }

  @Test(arguments: ["pain", "allergies", "menopause", "long-covid", "skin", "premenstrual"])
  func eachPresetReadsLogsAndComputesItsPanels(_ preset: String) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let today = BuiltInTodayTests.today
    let library = try Self.library(folders, at: BuiltInTodayTests.instant(today, 6, 0))
    let summary = try #require(
      await library.templates().first { $0.id == "body/symptoms@5#\(preset)" })
    let values = Dictionary(
      uniqueKeysWithValues: summary.params.compactMap { param in
        param.defaultValue.map { (param.name, $0) }
      })
    let slug = try await library.useTemplate("body/symptoms#\(preset)", params: [:])
    let text = try folders.text("trackers/\(slug).md")
    #expect(text.contains("sensitivity: sensitive"), "\(preset)")
    let first = try #require(values["symptoms"]?.split(separator: ",").first, "\(preset)")
    let evening = try Self.library(folders, at: BuiltInTodayTests.instant(today, 22, 0))
    _ = await Self.record("15:00 5 symptom=\(first)", tracker: slug, in: evening)
    let errors = await evening.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(preset): \(errors.map(\.code))")
    let tracker = try #require(await evening.snapshot().trackers.first { $0.slug == slug })
    #expect(tracker.today?.number == 5, "\(preset)")
    let panels = try await Self.offered(
      values, tracker: slug, in: folders, at: BuiltInTodayTests.instant(today, 22, 30))
    Self.computed(panels, preset)
  }
}
