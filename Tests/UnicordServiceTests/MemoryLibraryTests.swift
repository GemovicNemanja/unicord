import Foundation
import KeelFixtures
import Testing

@testable import UnicordService

@Suite struct MemoryLibraryTests {
  @Test func sampleSnapshotHoldsItsTrackersAndProblems() async {
    let library = MemoryLibrary.sample()
    let snapshot = await library.snapshot()
    #expect(snapshot.folder == "/memory/sample")
    #expect(snapshot.trackers.map(\.slug) == ["water", "focus", "stretch", "journal"])
    #expect(snapshot.trackers.first { $0.slug == "stretch" }?.today == nil)
    #expect(snapshot.trackers.first { $0.slug == "focus" }?.kind == .session)
    #expect(snapshot.trackers.first { $0.slug == "journal" }?.sensitive == true)
    #expect(snapshot.problems.count == 1)
    #expect(await library.templates().map(\.id) == ["habits/water@1", "habits/streak@1"])
  }

  @Test func logAddsTheLeadingNumberAndRecordsTheEntry() async throws {
    let library = MemoryLibrary.sample()
    let entry = try await library.log(tracker: "water", line: " 2 glass ")
    #expect(entry == LoggedEntry(tracker: "water", line: "2 glass", day: "2026-01-01"))
    let water = await library.snapshot().trackers.first { $0.slug == "water" }
    #expect(water?.today == TodayValue(text: "5 glass", number: 5, unit: "glass"))
    #expect(library.logged == [entry])
  }

  @Test func logWithoutANumberCountsOneFromMissing() async throws {
    let library = MemoryLibrary.sample()
    _ = try await library.log(tracker: "stretch", line: "done")
    let stretch = await library.snapshot().trackers.first { $0.slug == "stretch" }
    #expect(stretch?.today == TodayValue(text: "1", number: 1))
  }

  @Test func logRefusesUnknownTrackersAndBadLines() async {
    let library = MemoryLibrary.sample()
    await #expect(throws: LibraryError.notFound("nope")) {
      try await library.log(tracker: "nope", line: "1")
    }
    await #expect(throws: LibraryError.invalidArguments("line")) {
      try await library.log(tracker: "water", line: "  ")
    }
    await #expect(throws: LibraryError.validationFailed("an entry is one line")) {
      try await library.log(tracker: "water", line: "1\n2")
    }
    #expect(library.logged.isEmpty)
  }

  @Test func performWritesTheActionsLine() async throws {
    let library = MemoryLibrary.sample()
    let entry = try await library.perform(action: "glass", tracker: "water")
    #expect(entry.line == "1 glass")
    await #expect(throws: LibraryError.notFound("other")) {
      try await library.perform(action: "other", tracker: "water")
    }
    await #expect(throws: LibraryError.notFound("nope")) {
      try await library.perform(action: "glass", tracker: "nope")
    }
  }

  @Test func performFallsBackToOneWithoutADeclaredLine() async throws {
    let library = MemoryLibrary(
      trackers: [
        TrackerToday(
          slug: "a", name: "A", actions: [ActionSummary(id: "tap", label: "Tap", oneTap: true)])
      ])
    #expect(try await library.perform(action: "tap", tracker: "a").line == "1")
  }

  @Test func useTemplateAddsATrackerWithAFreeSlug() async throws {
    let library = MemoryLibrary.sample()
    #expect(try await library.useTemplate("habits/water@1", params: [:]) == "water-2")
    #expect(try await library.useTemplate("habits/water@1", params: [:]) == "water-3")
    #expect(
      try await library.useTemplate("habits/streak@1", params: ["name": "Read"]) == "daily-habit")
    let slugs = await library.snapshot().trackers.map(\.slug)
    #expect(slugs.suffix(3) == ["water-2", "water-3", "daily-habit"])
  }

  @Test func useTemplateRefusesUnknownTemplatesAndMissingParams() async {
    let library = MemoryLibrary.sample()
    await #expect(throws: LibraryError.notFound("habits/none@1")) {
      try await library.useTemplate("habits/none@1", params: [:])
    }
    await #expect(throws: LibraryError.invalidArguments("name")) {
      try await library.useTemplate("habits/streak@1", params: [:])
    }
  }

  @Test func changesFireAfterEachWrite() async throws {
    let library = MemoryLibrary.sample()
    var iterator = library.changes().makeAsyncIterator()
    _ = try await library.log(tracker: "water", line: "1")
    #expect(await iterator.next() != nil)
    _ = try await library.useTemplate("habits/water@1", params: [:])
    #expect(await iterator.next() != nil)
  }

  @Test func errorsCarryTheirSpecCodes() {
    let cases: [(LibraryError, String)] = [
      (.notFound("x"), "not_found"), (.invalidArguments("x"), "invalid_arguments"),
      (.validationFailed("x"), "validation_failed"), (.nameUnavailable("x"), "name_unavailable"),
      (.folderBusy, "folder_busy"), (.writeOvertaken("x"), "write_overtaken"),
      (.dataFolderUnavailable("x"), "data_folder_unavailable"),
      (.storageFailed("x"), "storage_failed"),
    ]
    for (error, code) in cases { #expect(error.code == code) }
    #expect(LibraryError.folderBusy.detail == nil)
    #expect(LibraryError.notFound("x").detail == "x")
  }

  @Test func errorCodesExistInTheRegistry() throws {
    let text = try SpecFolder.enclosing().text("mcp/errors.json")
    for code in [
      "not_found", "invalid_arguments", "validation_failed", "name_unavailable", "folder_busy",
      "write_overtaken", "data_folder_unavailable", "storage_failed",
    ] {
      #expect(text.contains("\"\(code)\""), "\(code)")
    }
  }

  @Test func snapshotRoundTripsThroughJSON() async throws {
    let snapshot = await MemoryLibrary.sample().snapshot()
    let data = try JSONEncoder().encode(snapshot)
    #expect(try JSONDecoder().decode(LibrarySnapshot.self, from: data) == snapshot)
  }
}
