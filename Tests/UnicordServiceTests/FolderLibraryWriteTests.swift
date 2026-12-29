import Foundation
import Testing
import UnicordEngine
import UnicordStore

@testable import UnicordService

/// What a managed write refuses, where it files what it accepts, and how the folder's left-out
/// files are listed.
@Suite struct FolderLibraryWriteTests {
  func library(_ folders: Folders) throws -> FolderLibrary {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: FolderLibraryTests.templates,
      zone: "Europe/Belgrade", clock: { FolderLibraryTests.now }, random: Seeded(),
      watch: FolderWatch.Source.manual().source)
  }

  static let header = "---\nunicord: 1\ntype: tracker\n"

  func tracker(_ folders: Folders, _ name: String, id: String, _ keys: String) throws {
    let text = Self.header + "id: \"\(id)\"\nname: \(name)\n" + keys + "---\n"
    let url = folders.data.appending(path: "trackers/\(name).md")
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  func device(_ folders: Folders) throws -> String {
    try JSONDecoder().decode(
      DeviceIdentity.self, from: Data(contentsOf: folders.local.appending(path: "device.json"))
    ).device
  }

  func refusal(_ outcome: LogOutcome) -> [String]? {
    guard case .refused(.validationFailed, let diagnostics) = outcome else { return nil }
    return diagnostics.filter { $0.severity == .error }.map(\.code)
  }

  @Test func refusesEveryLineItCannotReadOrCount() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(
      folders, "q", id: "00000000-0000-4000-8000-000000000001",
      """
      value: {kind: quantity, dimension: volume, unit: mL, min: 0}
      fields:
        effort: {kind: scale, min: 1, max: 10}
        dist: {kind: quantity, dimension: length, unit: km}
        place: {kind: text}

      """)
    let refused: [(String, String)] = [
      ("250 kg", "unit_dimension_mismatch"), ("1 cup", "unit_unknown"),
      ("250ml", "value_unit_glued"), ("250mL", "value_unit_glued"), ("-5", "value_out_of_range"),
      ("99999999999999999999999", "yaml_number_out_of_range"),
      ("250 mL 500 mL", "entry_value_unparsed"), ("250 #Home", "tag_invalid"),
      ("250 effort=11", "value_out_of_range"), ("250 foo=bar", "field_unknown_newer"),
      ("250 dist=10km", "value_unit_glued"), ("2.5 place=hello world", "unit_unknown"),
      (String(repeating: "x", count: 4100), "line_too_long"),
    ]
    for (line, code) in refused {
      let outcome = await library.record(tracker: "q", line: line)
      #expect(refusal(outcome)?.contains(code) == true, "\(line): \(outcome)")
    }
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/q").path))
    let glued = await library.record(tracker: "q", line: "250ml")
    if case .refused(.validationFailed(let detail), let diagnostics) = glued {
      #expect(diagnostics.first?.fix == "250 mL" && detail.contains("Write 250 mL."))
      #expect(diagnostics.first?.message == "A space belongs between a number and its unit.")
    }

    // A unit that converts is written as given and counted in the tracker's unit.
    guard case .written(let liters) = await library.record(tracker: "q", line: "0.5 L") else {
      Issue.record("0.5 L is refused")
      return
    }
    #expect(liters.line.hasPrefix("0.5 L ^"))
    #expect(liters.value == LoggedValue(number: 0.5, unit: "L", counted: 500))
    guard case .written(let lower) = await library.record(tracker: "q", line: "250 ml") else {
      Issue.record("250 ml is refused")
      return
    }
    #expect(lower.line.hasPrefix("250 mL ^"))
    #expect(await library.snapshot().trackers.first?.today?.number == 750)

    // A long note still writes, and comes back as a warning.
    let long = await library.record(
      tracker: "q", line: "1 // " + String(repeating: "a", count: 1001))
    guard case .written(let noted) = long else {
      Issue.record("a long note is refused")
      return
    }
    #expect(noted.warnings.map(\.code) == ["note_too_long"])
  }

  @Test func writesUntimedLinesWithoutATimeAndInTimeOrder() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(
      folders, "m", id: "00000000-0000-4000-8000-000000000002",
      "value: {kind: count}\nday: {completeness: true}\n")
    for line in ["12:00 2", "08:00 1", "complete", "skipped #travel", "13:00 3", "02:00 4", "5"] {
      let outcome = await library.record(tracker: "m", line: line)
      guard case .written = outcome else {
        Issue.record("\(line): \(outcome)")
        continue
      }
    }
    let log = try folders.text("trackers/m/2026-12.\(try device(folders)).md")
    let lines = log.split(separator: "\n").filter { $0.hasPrefix("- ") }.map {
      String($0.dropFirst(2).dropLast(28))
    }
    // Untimed first, in the order written, then by time from the 04:00 rollover.
    #expect(
      lines == ["complete", "skipped #travel", "5", "08:00 1", "12:00 2", "13:00 3", "02:00 4"])
  }

  @Test func filesANewDayInDateOrderAndFindsTheDevicesLogById() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(folders, "w", id: "00000000-0000-4000-8000-000000000003", "value: {kind: count}\n")
    _ = try await library.log(tracker: "w", line: "1")
    let device = try device(folders)
    let old = "trackers/w/2026-12.\(device).md"
    // The tracker is renamed by hand and its log moved; a later day is already written.
    let moved = "trackers/elsewhere/2026-12.\(device).md"
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "trackers/elsewhere"), withIntermediateDirectories: true)
    var text = try folders.text(old)
    text = text.replacing("## 2026-12-15 Tue\n\n", with: "## 2026-12-16 Wed\n\n")
    try Data(text.utf8).write(to: folders.data.appending(path: moved))
    try FileManager.default.removeItem(at: folders.data.appending(path: old))
    try FileManager.default.removeItem(at: folders.data.appending(path: "trackers/w.md"))
    try tracker(
      folders, "v", id: "00000000-0000-4000-8000-000000000003",
      "former_names: [w]\nvalue: {kind: count}\n")
    let entry = try await library.log(tracker: "w", line: "2")
    #expect(entry.tracker == "v")
    let after = try folders.text(moved)
    #expect(after.contains("---\n## 2026-12-15 Tue\n\n- \(entry.line)\n\n## 2026-12-16 Wed\n"))
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/v").path))
  }

  @Test func neverWritesALogItCannotDateOrATrackerThatDoesNotLog() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(folders, "z", id: "00000000-0000-4000-8000-000000000004", "value: {kind: count}\n")
    _ = try await library.log(tracker: "z", line: "4")
    let path = "trackers/z/2026-12.\(try device(folders)).md"
    let mars = try folders.text(path).replacing("tz: Europe/Belgrade", with: "tz: Mars/Olympus")
    try Data(mars.utf8).write(to: folders.data.appending(path: path))
    let snapshot = await library.snapshot()
    #expect(snapshot.problems.contains { $0.path == path && $0.code == "log_header_invalid" })
    #expect(snapshot.trackers.first { $0.slug == "z" }?.today == nil)
    if case .written = await library.record(tracker: "z", line: "1") {
      Issue.record("a log with an unknown zone is written")
    }
    #expect(try folders.text(path) == mars)

    try tracker(
      folders, "derived", id: "00000000-0000-4000-8000-000000000005",
      "log: false\nmetrics: {value: {formula: \"1\"}}\n")
    #expect(refusal(await library.record(tracker: "derived", line: "1")) == ["log_not_allowed"])
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/derived").path)
    )
  }

  @Test func listsEveryTrackerFileWithItsProblems() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "trackers"), withIntermediateDirectories: true)
    let files = [
      "yaml": Self.header
        + "id: \"00000000-0000-4000-8000-000000000010\"\nname: yaml\nvalue: {kind: [\n---\n",
      "unclosed": Self.header + "id: \"00000000-0000-4000-8000-000000000011\"\nname: unclosed\n",
      "noid": Self.header + "name: noid\n---\n",
      "upper": Self.header + "id: \"00000000-0000-4000-8000-000000000012\"\nname: Upper\n---\n",
      "twin-a": Self.header + "id: \"00000000-0000-4000-8000-000000000013\"\nname: twin-a\n---\n",
      "twin-b": Self.header + "id: \"00000000-0000-4000-8000-000000000013\"\nname: twin-b\n---\n",
      "secret": Self.header + "name: secret\nsensitivity: sensitive\n---\n",
    ]
    for (name, text) in files {
      try Data(text.utf8).write(to: folders.data.appending(path: "trackers/\(name).md"))
    }
    let snapshot = await library.snapshot()
    for name in files.keys {
      let listed = snapshot.trackers.first { $0.slug == name }
      #expect(listed?.leftOut == true && (listed?.problemCount ?? 0) > 0, "\(name): \(snapshot)")
      let problem = snapshot.problems.first { $0.path == "trackers/\(name).md" }
      #expect(problem != nil && problem?.message.isEmpty == false, "\(name)")
    }
    #expect(snapshot.trackers.first { $0.slug == "secret" }?.sensitive == true)
    #expect(
      snapshot.problems.contains {
        $0.path == "trackers/twin-a.md" && $0.code == "identity_conflict"
      })
    let refused = await library.record(tracker: "twin-a", line: "1")
    guard case .refused(.validationFailed, let diagnostics) = refused else {
      Issue.record("a left-out tracker is written: \(refused)")
      return
    }
    #expect(diagnostics.contains { $0.code == "identity_conflict" })
  }

  @Test func showsTheEncodingProblemOfALogOnItsTracker() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(folders, "e", id: "00000000-0000-4000-8000-000000000020", "value: {kind: count}\n")
    _ = try await library.log(tracker: "e", line: "1")
    let path = "trackers/e/2026-12.\(try device(folders)).md"
    var bytes = Array(try folders.text(path).utf8)
    bytes += Array("- 2 // it".utf8) + [0x92] + Array("s\n".utf8)
    try Data(bytes).write(to: folders.data.appending(path: path))
    let snapshot = await library.snapshot()
    #expect(snapshot.problems.contains { $0.path == path && $0.code == "encoding_invalid" })
    #expect((snapshot.trackers.first { $0.slug == "e" }?.problemCount ?? 0) > 0)
  }

  @Test func aWriteOpensOnlyTheLogsOfThisDevice() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    try tracker(folders, "w", id: "00000000-0000-4000-8000-000000000004", "value: {kind: count}\n")
    _ = try await library.log(tracker: "w", line: "1")
    let device = try device(folders)
    let other = folders.data.appending(path: "trackers/w/2026-12.mac-ffff.md")
    try Data(
      "---\nunicord: 1\ntype: log\ntracker: \"00000000-0000-4000-8000-000000000004\"\ndevice: mac-ffff\ntz: Europe/Belgrade\n---\n"
        .utf8
    ).write(to: other)
    #expect(library.read(now: FolderLibraryTests.now).tracker(named: "w")?.logs.count == 2)
    let view = library.read(now: FolderLibraryTests.now, logsOf: device)
    #expect(view.tracker(named: "w")?.logs.map(\.path) == ["trackers/w/2026-12.\(device).md"])
    let entry = try await library.log(tracker: "w", line: "2")
    #expect(try folders.text("trackers/w/2026-12.\(device).md").contains("- \(entry.line)\n"))
  }
}
