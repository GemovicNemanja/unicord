import Foundation
import KeelFixtures
import Testing
import UnicordEngine
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// The Symptoms template: the values its fixture manifest states, "None today", the three-word
/// scale, an open list of treatments and each preset. Every use writes a tracker that reads
/// without an error and offers panels the engine computes.
@Suite struct SymptomsTemplateTests {
  static let template = "body/symptoms"

  /// The manifest `templates/body/fixtures/symptoms.json`.
  static func manifest() throws -> Manifest {
    let root = try #require(FolderLibraryTests.templates)
    return try SpecFolder(url: root).manifest(area: "body", group: "symptoms")
  }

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

  // MARK: The fixture manifest

  /// One case or variant of the manifest, settled: the variant's members over its case's.
  struct Run: Sendable, CustomStringConvertible {
    let name: String
    let now: String
    let zone: String
    let params: [String: String]
    let examples: [String: [Int]]
    let query: JSONValue
    let expected: JSONValue

    var description: String { name }
  }

  static func runs() throws -> [Run] {
    func params(_ value: JSONValue?) -> [String: String] {
      (value?.object ?? [:]).compactMapValues { value in
        switch value {
        case .bool(let flag): flag ? "true" : "false"
        case .integer(let number): String(number)
        case .number(let number): String(number)
        case .string(let text): text
        default: nil
        }
      }
    }
    func examples(_ value: JSONValue?) -> [String: [Int]]? {
      value?.object?.mapValues { $0.array?.compactMap(\.integer) ?? [] }
    }
    var runs: [Run] = []
    for item in try manifest().cases {
      let world = try #require(item["input"]?["json"])
      let clock = try #require(world["clock"])
      let base = Run(
        name: item.name, now: try #require(clock["now"]?.string),
        zone: try #require(clock["zone"]?.string), params: params(world["params"]),
        examples: try #require(examples(world["examples"])), query: try #require(item["query"]),
        expected: try #require(item.expected))
      runs.append(base)
      for variant in item["variants"]?.array ?? [] {
        let clock = variant["clock"]
        runs.append(
          Run(
            name: "\(item.name)/\(variant["name"]?.string ?? "?")",
            now: clock?["now"]?.string ?? base.now, zone: clock?["zone"]?.string ?? base.zone,
            params: base.params.merging(params(variant["params"])) { $1 },
            examples: examples(variant["examples"]) ?? base.examples,
            query: variant["query"] ?? base.query, expected: try #require(variant["expected"])))
      }
    }
    return runs
  }

  /// The panel that draws a `series` query: its path over the range, in buckets of its period,
  /// of one partition when it names one.
  static func panel(_ query: JSONValue, partitionBy: String?) throws -> String {
    #expect(query["call"]?.string == "series")
    let range = (query["range"]?.array ?? []).compactMap { $0.string }
    try #require(range.count == 2)
    let period = try #require(query["period"]?.string)
    var parts = [
      "tracker: symptoms", "chart: line", "period: {from: \"\(range[0])\", to: \"\(range[1])\"}",
      "bucket: \(period)",
      "group_by: none",
    ]
    if let path = query["path"]?.string, path != "value" { parts.append("field: \(path)") }
    if let stat = query["stat"]?.string { parts.append("stat: \(stat)") }
    if let partition = query["partition"]?.string, partition != "all" {
      let name = try #require(partitionBy)
      parts.append("where: \"\(name) == '\(partition)'\"")
    }
    return "{" + parts.joined(separator: ", ") + "}"
  }

  static func number(_ value: JSONValue?) -> Double? {
    switch value {
    case .integer(let number)?: Double(number)
    case .number(let number)?: number
    case .object(let quantity)?: number(quantity["q"])
    default: nil
    }
  }

  @Test(arguments: try runs())
  func computesWhatTheFixtureSays(_ run: Run) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let zone = try #require(Zone(identifier: run.zone))
    func instant(_ day: Day, _ hour: Int, _ minute: Int) throws -> Int {
      zone.resolve(day, try #require(ClockTime(hour: hour, minute: minute))).settled.milliseconds
    }
    let now =
      Int(try #require(ISO8601DateFormatter().date(from: run.now)).timeIntervalSince1970)
      * 1000
    let lines = try BuiltInTodayTests.examples(Self.template)
    let days = try run.examples.keys.sorted().map { key in
      (try #require(Day(key), "\(run): \(key)"), run.examples[key] ?? [])
    }
    let first = try #require(days.first?.0)
    let slug = try await Self.library(folders, at: try instant(first, 6, 0), zone: run.zone)
      .useTemplate(Self.template, params: run.params)
    #expect(slug == "symptoms", "\(run)")
    for (day, numbers) in days {
      let library = try Self.library(folders, at: try instant(day, 23, 50), zone: run.zone)
      for number in numbers {
        _ = await Self.record(lines[number - 1], tracker: slug, in: library)
      }
    }
    let definition = try folders.text("trackers/\(slug).md")
    let partitionBy = definition.split(separator: "\n").first { $0.hasPrefix("partition_by: ") }
      .map { String($0.dropFirst("partition_by: ".count)) }
    try Self.dashboard(["- " + (try Self.panel(run.query, partitionBy: partitionBy))], in: folders)
    let read = try Self.library(folders, at: now, zone: run.zone)
    let errors = await read.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(run): \(errors.map { "\($0.path) \($0.code)" })")
    let panel = try #require(await read.dashboards().first?.panels.first)
    #expect(panel.drawn && !panel.uncertain && panel.problems.isEmpty, "\(run): \(panel.problems)")
    if let expected = run.expected["days"]?.object {
      for (day, value) in expected {
        let bucket = try #require(panel.buckets.first { $0.first == day }, "\(run): \(day)")
        #expect(bucket.value == Self.number(value), "\(run): \(day)")
      }
    }
    for (index, expected) in (run.expected["buckets"]?.array ?? []).enumerated() {
      let bucket = try #require(
        panel.buckets.first { $0.first == expected["start"]?.string }, "\(run): bucket \(index)")
      #expect(bucket.last == expected["end"]?.string, "\(run): bucket \(index)")
      #expect(bucket.value == Self.number(expected["value"]), "\(run): bucket \(index)")
      if let state = expected["state"]?.string { #expect(bucket.state == state, "\(run)") }
      if let coverage = expected["coverage"]?["days"]?.array?.compactMap(\.integer) {
        #expect([bucket.daysWithData, bucket.days] == coverage, "\(run): bucket \(index)")
      }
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
