import Foundation
import KeelFixtures
import Testing
import UnicordEngine
import UnicordStore

@testable import UnicordService

/// A disposable data folder and local folder, optionally a copy of a sample folder.
struct Folders {
  let root = FileManager.default.temporaryDirectory.appending(path: "unicord-lib-\(UUID())")
  var data: URL { root.appending(path: "data") }
  var local: URL { root.appending(path: "local") }

  init(copying sample: String? = nil) throws {
    let manager = FileManager.default
    try manager.createDirectory(at: local, withIntermediateDirectories: true)
    if let sample {
      try manager.copyItem(at: try SpecFolder.enclosing().path(sample), to: data)
    } else {
      try manager.createDirectory(at: data, withIntermediateDirectories: true)
    }
  }

  func text(_ path: String) throws -> String {
    try String(contentsOf: data.appending(path: path), encoding: .utf8)
  }

  func remove() { try? FileManager.default.removeItem(at: root) }
}

struct Seeded: RandomNumberGenerator, Sendable {
  var state: UInt64 = 42
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    return z ^ (z >> 31)
  }
}

@Suite struct FolderLibraryTests {
  /// 2026-12-15 14:00 in the test zone.
  static let now = Instant(
    day: Day("2026-12-15")!, time: ClockTime(hour: 13, minute: 0)!, offsetSeconds: 0
  )
  .milliseconds
  static let templates = try? SpecFolder.enclosing().url.deletingLastPathComponent().appending(
    path: "templates")

  func library(_ folders: Folders, watch: FolderWatch.Source = .manual().source) throws
    -> FolderLibrary
  {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: Self.templates,
      zone: "Europe/Belgrade", clock: { Self.now }, random: Seeded(), watch: watch)
  }

  @Test func readsTheWorkedSampleAndLogsOneLine() async throws {
    let folders = try Folders(copying: "format/fixtures/files/samples/worked")
    defer { folders.remove() }
    let library = try library(folders)
    let snapshot = await library.snapshot()
    let water = try #require(snapshot.trackers.first { $0.slug == "water" })
    #expect(water.today == TodayValue(text: "750 mL", number: 750, unit: "mL"))
    let goal = try #require(water.goal)
    #expect(goal.label == "≥ 2000 mL / day" && goal.fraction == 0.375 && goal.state == .open)
    #expect(goal.streak == 0 && water.streak?.current == 0 && water.goals == [goal])
    #expect(goal.value == TodayValue(text: "750 mL", number: 750, unit: "mL"))
    #expect(goal.target == TodayValue(text: "2000 mL", number: 2000, unit: "mL"))
    #expect(goal.remaining == TodayValue(text: "1250 mL", number: 1250, unit: "mL"))
    #expect(goal.ends == "2026-12-15")
    #expect(water.actions.map(\.id) == ["preset-1", "preset-2"])
    let meditation = try #require(snapshot.trackers.first { $0.slug == "meditation" })
    #expect(meditation.today?.text == "done")
    #expect(meditation.actions.map(\.id) == ["done"])
    #expect(snapshot.trackers.count > 20)

    // The sample was written by a device this Mac has no identity for.
    await #expect(throws: LibraryError.dataFolderUnavailable("device_unknown")) {
      try await library.log(tracker: "water", line: "250 mL")
    }
    let identity = DeviceIdentity(
      device: "mac-7f3a", created: "2026-06-01T08:00:00.000Z", highWaterMs: 0)
    try JSONEncoder().encode(identity).write(to: folders.local.appending(path: "device.json"))
    let path = "trackers/water/2026-12.mac-7f3a.md"
    let before = try folders.text(path)
    let entry = try await library.perform(action: "preset-1", tracker: "water")
    #expect(entry.day == "2026-12-15" && entry.line.hasPrefix("250 mL ^"))
    // An untimed entry goes before every timed one of its day.
    let heading = "## 2026-12-15 Tue\n\n"
    #expect(
      try folders.text(path) == before.replacing(heading, with: heading + "- \(entry.line)\n"))
    let after = await library.snapshot().trackers.first { $0.slug == "water" }
    #expect(after?.today?.number == 1000)
  }

  @Test func usesATemplateThatThenLoadsAndLogs() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    let water = try #require(await library.templates().first { $0.id == "health/water@5" })
    var goal = TemplateSummary.Param(
      name: "daily_goal", label: "Daily goal", defaultValue: "2000", kind: "quantity", unit: "mL")
    // The goal it sets is a daily one, in the unit chosen first, asked only for that unit.
    goal.period = "day"
    goal.askIf = "{{unit}} == ml"
    #expect(water.params.first?.name == "unit" && water.params.first?.options == ["ml", "fl_oz"])
    #expect(water.params.first?.optionLabels == ["mL", "fl oz"])
    #expect(water.params.dropFirst().first == goal)
    // Its More options are switches, each a yes-or-no with its sentence.
    #expect(
      water.params.dropFirst(3).map { "\($0.name):\($0.kind ?? ""):\($0.defaultValue ?? "")" } == [
        "other_drinks:check:false", "caffeine:check:false", "late_day:check:false",
        "show_streak:check:false",
      ])
    #expect(
      try await library.useTemplate("health/water@5", params: ["daily_goal": "1500"]) == "water")
    #expect(try await library.useTemplate("health/water@5", params: [:]) == "water-2")
    let snapshot = await library.snapshot()
    #expect(snapshot.problems.isEmpty, "\(snapshot.problems)")
    let tracker = try #require(snapshot.trackers.first { $0.slug == "water" })
    #expect(tracker.name == "Water" && tracker.today == nil)
    #expect(tracker.goal?.label == "≥ 1500 mL / day" && tracker.goal?.fraction == nil)
    let text = try folders.text("trackers/water.md")
    #expect(text.contains("template: health/water@5\n") && text.contains("from: 2026-12-15,"))

    let entry = try await library.log(tracker: "water", line: "- 500 mL // tea")
    #expect(entry.line.hasPrefix("500 mL // tea ^"))
    let device = try JSONDecoder().decode(
      DeviceIdentity.self, from: Data(contentsOf: folders.local.appending(path: "device.json")))
    let log = try folders.text("trackers/water/2026-12.\(device.device).md")
    #expect(log.hasSuffix("---\n## 2026-12-15 Tue\n\n- \(entry.line)\n"))
    #expect(log.contains("tz: Europe/Belgrade\nrollover: \"04:00\"\n"))
    #expect(try folders.text("devices/\(device.device).md").contains("type: device"))
    let second = try await library.log(tracker: "water", line: "250")
    #expect(second.line.hasPrefix("250 ^") && second.line.suffix(26) > entry.line.suffix(26))
    let after = await library.snapshot()
    #expect(after.problems.isEmpty, "\(after.problems)")
    #expect(after.trackers.first { $0.slug == "water" }?.today?.text == "750 mL")
  }

  @Test func refusesWhatItCannotWrite() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    _ = try await library.useTemplate("health/water@5", params: [:])
    await #expect(throws: LibraryError.notFound("none")) {
      try await library.log(tracker: "none", line: "1")
    }
    let refused = await library.record(tracker: "water", line: "25:00 1")
    guard case .refused(.validationFailed, let diagnostics) = refused else {
      Issue.record("25:00 is written: \(refused)")
      return
    }
    #expect(diagnostics.map(\.code) == ["time_invalid"])
    await #expect(throws: LibraryError.invalidArguments("id")) {
      try await library.log(tracker: "water", line: "1 ^01m9w80p6rprfn73mt4hwxw259")
    }
    for line in ["1\n## 2020-01-01\n- 9", "1\r## 2020-01-01", "1\r\n2", "1\u{2028}2"] {
      await #expect(throws: LibraryError.validationFailed("an entry is one line")) {
        try await library.log(tracker: "water", line: line)
      }
    }
    let sneaky = """
      ---
      unicord: 1
      type: tracker
      id: "6f1c1d1e-2a3b-4c5d-8e9f-0a1b2c3d4e5f"
      name: sneaky
      actions:
        - {id: sneak, label: Sneak, note: "x\\n## 2020-01-01"}
      ---

      """
    try Data(sneaky.utf8).write(to: folders.data.appending(path: "trackers/sneaky.md"))
    await #expect(throws: LibraryError.validationFailed("an entry is one line")) {
      try await library.perform(action: "sneak", tracker: "sneaky")
    }
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/water").path))
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/sneaky").path))
    await #expect(throws: LibraryError.invalidArguments("line")) {
      try await library.log(tracker: "water", line: " ")
    }
    await #expect(throws: LibraryError.notFound("none")) {
      try await library.perform(action: "none", tracker: "water")
    }
    await #expect(throws: LibraryError.notFound("habits/none@1")) {
      try await library.useTemplate("habits/none@1", params: [:])
    }
    await #expect(throws: LibraryError.invalidArguments("daily_goal")) {
      try await library.useTemplate("health/water@5", params: ["daily_goal": "lots"])
    }
    #expect(throws: LibraryError.invalidArguments("zone")) {
      try FolderLibrary(
        data: folders.data, local: folders.local, templates: nil, zone: "Nowhere/None",
        clock: { 0 }, random: Seeded())
    }
  }

  @Test func survivesHugeValuesAndRefusesAnotherTrackersLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    _ = try await library.useTemplate("health/water@5", params: [:])
    _ = try await library.log(tracker: "water", line: "1")
    let device = try JSONDecoder().decode(
      DeviceIdentity.self, from: Data(contentsOf: folders.local.appending(path: "device.json")))
    let path = "trackers/water/2026-12.\(device.device).md"
    let url = folders.data.appending(path: path)
    for line in ["- 99999999999999999999999 mL", "- inf", "- nan", "- 1e20"] {
      try (try folders.text(path) + line + "\n").write(to: url, atomically: false, encoding: .utf8)
    }
    let water = await library.snapshot().trackers.first { $0.slug == "water" }
    #expect((water?.today?.number ?? 0) > 1e22 && water?.today?.text.hasSuffix(" mL") == true)

    // A log naming another tracker's id is never written into, and shows as a problem.
    let other = try folders.text(path).replacing(
      #/tracker: "[^"]+"/#, with: #"tracker: "00000000-0000-4000-8000-000000000009""#)
    try other.write(to: url, atomically: false, encoding: .utf8)
    await #expect(throws: LibraryError.self) { try await library.log(tracker: "water", line: "2") }
    #expect(try folders.text(path) == other)
    let problems = await library.snapshot().problems
    #expect(problems.contains { $0.path == path && $0.code == "log_tracker_unknown" })

    // An empty log takes the new-file form.
    try Data().write(to: url)
    _ = try await library.log(tracker: "water", line: "3")
    #expect(try folders.text(path).hasPrefix("---\nunicord: 1\ntype: log\n"))
  }

  @Test func writesThroughASymlinkedDataFolder() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let link = folders.root.appending(path: "link")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folders.data)
    let library = try FolderLibrary(
      data: link, local: folders.local, templates: Self.templates, zone: "Europe/Belgrade",
      clock: { Self.now }, random: Seeded(), watch: FolderWatch.Source.manual().source)
    _ = try await library.useTemplate("health/water@5", params: [:])
    _ = try await library.log(tracker: "water", line: "250")
    #expect(await library.snapshot().trackers.first?.today?.number == 250)
  }

  @Test func aHandEditFiresChanges() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (source, trigger) = FolderWatch.Source.manual()
    let library = try library(folders, watch: source)
    var changes = library.changes().makeAsyncIterator()
    try Data("x".utf8).write(to: folders.data.appending(path: "note.md"))
    trigger(folders.data.resolvingSymlinksInPath().path)
    #expect(await changes.next() != nil)
    _ = try await library.useTemplate("health/water@5", params: [:])
    #expect(await changes.next() != nil)
  }

  @Test func opensWithTheLocalFolderTheEnvironmentNames() throws {
    let folders = try Folders()
    defer { folders.remove() }
    let home = folders.root
    #expect(
      try FolderLibrary.localFolder(environment: [:], home: home).path
        == home.appending(path: "Library/Application Support/dev.unicord.app").path)
    let local = ["UNICORD_LOCAL": folders.local.path]
    #expect(
      try FolderLibrary.localFolder(environment: local, home: home).path == folders.local.path)
    for given in ["relative", folders.root.appending(path: "none").path] {
      #expect(throws: LibraryError.storageFailed("UNICORD_LOCAL: \(given)")) {
        try FolderLibrary.localFolder(environment: ["UNICORD_LOCAL": given], home: home)
      }
    }
    _ = try FolderLibrary.open(data: folders.data, templates: nil, environment: local, home: home)
    let missing = folders.root.appending(path: "none")
    #expect(throws: LibraryError.dataFolderUnavailable(missing.path)) {
      try FolderLibrary.open(data: missing, templates: nil, environment: local, home: home)
    }
  }

  @Test func formatsValuesInTheirWrittenForms() {
    #expect(Display.duration(5400) == "1h30m" && Display.duration(0) == "0s")
    #expect(Display.number(2.5) == "2.5" && Display.number(1.0 / 3) == "0.33")
    for value in [
      Double.infinity, -.infinity, .nan, 1e20, 1e23, 1e15 + 0.5,
    ] {
      #expect(!Display.number(value).isEmpty && !Display.duration(value).isEmpty)
    }
  }
}
