import Foundation
import KeelFixtures
import KeelJSONSchema
import Testing
import UnicordService

@testable import UnicordMCP

// The operations the tools and the command line share, over a library in memory: their
// envelopes, the hidden sensitive tracker, and one outcome per entry.
@Suite struct OperationsTests {
  static func envelope(_ json: String) throws -> [String: JSON] {
    guard case .object(let members) = try JSON(parsing: Array(json.utf8)) else {
      throw Unexpected("not an object: \(json)")
    }
    return members
  }

  static func validates(_ json: String) throws {
    let schema = try JSONSchema(Server.envelope)
    try schema.validate(.object(try envelope(json)))
  }

  @Test func trackerListLeavesOutSensitiveTrackers() async throws {
    let library = MemoryLibrary.sample()
    let answer = await Operations(library: library).trackerList()
    #expect(answer.value?.map(\.slug) == ["water", "focus", "stretch"])
    try Self.validates(answer.json)
    #expect(!answer.json.contains("journal"))
    #expect(
      answer.json.contains(
        #"{"actions":[{"id":"glass","label":"+1 glass"}],"goal":{"fraction":0.375,"label":"8 glass a day","state":"open","streak":4},"kind":"point","name":"water","title":"Water","today":{"number":3,"text":"3 glass","unit":"glass"}}"#
      ))
  }

  @Test func todayLeavesOutMissingValues() async throws {
    let answer = await Operations(library: MemoryLibrary.sample()).today()
    try Self.validates(answer.json)
    #expect(
      answer.json.contains(
        #"{"goal":{"fraction":0,"label":"Every day","state":"open","streak":0},"name":"stretch","title":"Stretch"}"#
      ))
    #expect(!answer.json.contains("journal"))
  }

  @Test func entryRecordGivesEachEntryItsOutcome() async throws {
    let library = MemoryLibrary.sample()
    let answer = await Operations(library: library).entryRecord([
      EntryInput(tracker: "water", line: "2 glass"),
      EntryInput(tracker: "journal", line: "hidden"),
      EntryInput(tracker: "nothing", line: "1"),
    ])
    try Self.validates(answer.json)
    #expect(library.logged.map(\.line) == ["2 glass"])
    let codes = answer.value?.map { $0.error?.code }
    #expect(codes == [nil, "reference_unknown", "reference_unknown"])
    // A hidden tracker and a missing one are refused alike (PLAN.md §7.4).
    #expect(
      answer.json
        == #"{"ok":true,"result":{"results":[{"day":"2026-01-01","line":"2 glass","outcome":"created","tracker":"water"},{"error":{"code":"reference_unknown","field":"/entries/1/tracker","message":"That name refers to nothing you can use.","retryable":false},"outcome":"invalid","tracker":"journal"},{"error":{"code":"reference_unknown","field":"/entries/2/tracker","message":"That name refers to nothing you can use.","retryable":false},"outcome":"invalid","tracker":"nothing"}]}}"#
    )
  }

  @Test func entryRecordRefusesAnInvalidLineAlone() async throws {
    let answer = await Operations(library: MemoryLibrary.sample()).entryRecord([
      EntryInput(tracker: "water", line: "1\n2")
    ])
    try Self.validates(answer.json)
    #expect(answer.value?.first?.error?.code == "validation_failed")
  }

  @Test func entryRecordRefusesTooManyEntries() async throws {
    let entries = Array(
      repeating: EntryInput(tracker: "water", line: "1"), count: Operations.maxEntries + 1)
    let answer = await Operations(library: MemoryLibrary.sample()).entryRecord(entries)
    try Self.validates(answer.json)
    #expect(answer.error?.code == "batch_too_large")
    #expect(answer.json.contains(#""details":{"max":50}"#))
  }

  @Test func templatesListAndUse() async throws {
    let operations = Operations(library: MemoryLibrary.sample())
    let list = await operations.templateList()
    try Self.validates(list.json)
    #expect(list.value?.map(\.id) == ["habits/water@1", "habits/streak@1"])
    #expect(list.json.contains(#""params":[{"label":"Name","name":"name"}]"#))

    let missing = await operations.templateUse("habits/streak@1", params: [:])
    try Self.validates(missing.json)
    #expect(missing.error?.code == "invalid_arguments")
    #expect(missing.error?.field == "/params/name")

    let unknown = await operations.templateUse("none@1", params: [:])
    #expect(unknown.error?.code == "not_found")

    let used = await operations.templateUse("habits/water@1", params: [:])
    try Self.validates(used.json)
    #expect(used.json == #"{"ok":true,"result":{"tracker":"water-2"}}"#)
  }

  @Test func textFromFilesIsInert() async throws {
    let library = MemoryLibrary(trackers: [TrackerToday(slug: "a", name: "A\u{202E}B")])
    let answer = await Operations(library: library).trackerList()
    #expect(!answer.json.unicodeScalars.contains("\u{202E}"))
  }

  @Test func aRunningTimerStaysOutOfEveryAnswer() async throws {
    let timer = RunningTimer(id: "focus@1766217600000", started: 1_766_217_600_000, staleAfter: 60)
    let library = MemoryLibrary(trackers: [
      TrackerToday(
        slug: "focus", name: "Focus", kind: .session,
        actions: [ActionSummary(id: "stop", label: "Stop", oneTap: true, timer: .stop)],
        running: timer)
    ])
    let operations = Operations(library: library)
    for json in [await operations.trackerList().json, await operations.today().json] {
      try Self.validates(json)
      for word in ["running", "timer", "started", "stale", timer.id] {
        #expect(!json.contains(word))
      }
    }
  }

  @Test func everyLibraryErrorHasARegistryCode() {
    let failures: [LibraryError] = [
      .notFound("x"), .invalidArguments("x"), .validationFailed("x"), .nameUnavailable("x"),
      .folderBusy, .writeOvertaken("x"), .dataFolderUnavailable("x"), .storageFailed("x"),
    ]
    for failure in failures {
      #expect(ErrorRegistry.entries[failure.code] != nil, "\(failure.code)")
      #expect(AnswerError(failure).code != "internal_error")
    }
    #expect(AnswerError(.folderBusy).retryable)
  }
}

extension OperationsTests {
  // The envelope schema is the spec's, bundled, and refuses what the spec refuses.
  @Test func theOutputSchemaIsTheSpecsEnvelope() throws {
    guard case .object(let members) = Server.envelope else { throw Unexpected("not an object") }
    #expect(members["if"] != nil)
    #expect(members["$defs"] != nil)
    let schema = try JSONSchema(Server.envelope)
    #expect(throws: JSONSchemaFailure.self) { try schema.validate(.object(["ok": .bool(true)])) }
    #expect(throws: JSONSchemaFailure.self) {
      try schema.validate(.object(["ok": .bool(false), "error": .object([:])]))
    }
  }

  // A tracker made from a template is named only when the caller can see it (PLAN.md §7.4).
  @Test func templateUseDoesNotNameASensitiveTracker() async throws {
    let answer = await Operations(library: Sensitive()).templateUse("habits/water@1", params: [:])
    try Self.validates(answer.json)
    #expect(
      answer.json
        == #"{"ok":true,"result":{"hidden":true,"note":"The tracker was created. It is private, so agents can't see it."}}"#
    )
    #expect(answer.value == .some(nil))
  }

  @Test func anUnavailableFolderAnswersEveryOperation() async throws {
    let operations = Operations(unavailable: .dataFolderUnavailable(""))
    let answers = [
      await operations.trackerList().json, await operations.today().json,
      await operations.entryRecord([EntryInput(tracker: "a", line: "1")]).json,
      await operations.templateList().json, await operations.templateUse("t", params: [:]).json,
    ]
    for json in answers {
      try Self.validates(json)
      #expect(json.contains(#""code":"data_folder_unavailable""#))
    }
  }
}

// A library whose every tracker is sensitive, as a template marked sensitive makes them.
final class Sensitive: Library {
  let inner = MemoryLibrary.sample()

  func snapshot() async -> LibrarySnapshot {
    var snapshot = await inner.snapshot()
    for index in snapshot.trackers.indices { snapshot.trackers[index].sensitive = true }
    return snapshot
  }
  func log(tracker: String, line: String) async throws(LibraryError) -> LoggedEntry {
    try await inner.log(tracker: tracker, line: line)
  }
  func perform(action: String, tracker: String) async throws(LibraryError) -> LoggedEntry {
    try await inner.perform(action: action, tracker: tracker)
  }
  func templates() async -> [TemplateSummary] { await inner.templates() }
  func useTemplate(_ id: String, params: [String: String]) async throws(LibraryError) -> String {
    try await inner.useTemplate(id, params: params)
  }
  func useTemplate(_ id: String, params: [String: String], panels: PanelsTarget)
    async throws(LibraryError) -> String
  {
    try await inner.useTemplate(id, params: params, panels: panels)
  }
  func changes() -> AsyncStream<Void> { inner.changes() }
}

struct Unexpected: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}

// entry_record over a real folder: a refused line carries its diagnostics, and a created one
// echoes the value it was read as.
@Suite struct EntryRecordFolderTests {
  @Test func refusedLinesCarryDiagnosticsAndCreatedOnesTheirValue() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "unicord-mcp-\(UUID())")
    defer { try? FileManager.default.removeItem(at: root) }
    let data = root.appending(path: "data")
    let local = root.appending(path: "local")
    try FileManager.default.createDirectory(
      at: data.appending(path: "trackers"), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: local, withIntermediateDirectories: true)
    let tracker = """
      ---
      unicord: 1
      type: tracker
      id: "00000000-0000-4000-8000-000000000001"
      name: q
      value: {kind: quantity, dimension: volume, unit: mL}
      ---

      """
    try Data(tracker.utf8).write(to: data.appending(path: "trackers/q.md"))
    let library = try FolderLibrary(
      data: data, local: local, templates: nil, zone: "Europe/Belgrade",
      clock: { 1_765_803_600_000 }, random: SystemRandomNumberGenerator())
    let answer = await Operations(library: library).entryRecord([
      EntryInput(tracker: "q", line: "250ml"), EntryInput(tracker: "q", line: "0.5 L"),
    ])
    try OperationsTests.validates(answer.json)
    let refused = try #require(answer.value?.first?.error)
    #expect(refused.code == "validation_failed" && refused.field == "/entries/0/line")
    #expect(refused.diagnostics.map { $0.code } == ["value_unit_glued"])
    #expect(
      answer.json.contains(
        #""diagnostics":[{"code":"value_unit_glued","fix":"250 mL","message":"A space belongs between a number and its unit.","part":"250ml","severity":"error"}]"#
      ))
    #expect(
      answer.json.contains(#""counted":500,"#) && answer.json.contains(#""unit":"L","value":0.5"#))
  }
}

@Suite struct ErrorReasonTests {
  @Test func anUnknownDeviceIsSaidSo() {
    let error = AnswerError(.dataFolderUnavailable("device_unknown"))
    #expect(error.json.compact.contains(#""reason":"device_unknown""#))
    #expect(AnswerError(.dataFolderUnavailable("")).json.compact.contains(#""reason":"missing""#))
  }
}

// What agents read before writing: each tracker's schema with its template's examples, each
// template param's kind and unit, and a private tracker's creation said without naming it.
@Suite struct AgentSchemaTests {
  @Test func listsSchemasParamsAndHidesAPrivateTracker() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "unicord-mcp-\(UUID())")
    defer { try? FileManager.default.removeItem(at: root) }
    let data = root.appending(path: "data")
    let local = root.appending(path: "local")
    for folder in [data, local] {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    let templates = try SpecFolder.enclosing().url.deletingLastPathComponent().appending(
      path: "templates")
    let library = try FolderLibrary(
      data: data, local: local, templates: templates, zone: "Europe/Belgrade",
      clock: { 1_765_803_600_000 }, random: SystemRandomNumberGenerator())
    let operations = Operations(library: library)
    let list = await operations.templateList()
    try OperationsTests.validates(list.json)
    #expect(
      list.json.contains(
        #"{"ask_if":"{{unit}} == ml","default":"2000","kind":"quantity","label":"Daily goal","name":"daily_goal","unit":"mL"}"#
      ))
    // An optional param, one asked only under a condition with its options, and a preset after
    // its template.
    #expect(
      list.json.contains(
        #"{"kind":"quantity","label":"Goal weight","name":"goal_weight","optional":true}"#))
    #expect(
      list.json.contains(
        #"{"ask_if":"{{goal_weight}}","default":"down","kind":"choice","label":"Toward it","name":"direction","options":["down","up","near"]}"#
      ))
    #expect(list.json.contains(#""id":"habits/daily-habit@6#meditation","#))
    #expect(list.json.contains(#""preset_of":"habits/daily-habit@6""#))
    #expect(
      await operations.templateUse("habits/daily-habit#journal", params: [:]).value
        == "daily-habit")
    #expect(await operations.templateUse("health/water@5", params: [:]).value == "water")
    let trackers = await operations.trackerList()
    try OperationsTests.validates(trackers.json)
    #expect(
      trackers.json.contains(
        #""schema":{"examples":["07:48 500 mL","12:30 250 mL drink=tea caffeine=45"],"timing":"point","value":{"kind":"quantity","name":"value","unit":"mL"}}"#
      ))
    let hidden = await operations.templateUse("health/medication@5", params: ["medicine": "Iron"])
    try OperationsTests.validates(hidden.json)
    #expect(
      hidden.json.contains(#""hidden":true"#) && !hidden.json.contains("medication")
        && !hidden.json.contains("Iron"))
  }
}
