import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// How a form reads a typed line into its parts and writes them back, and the last entry it
/// repeats.
@Suite struct EntryFormTests {
  typealias Field = TrackerSchema.Field

  static let water = TrackerSchema(
    value: Field(name: "value", kind: "quantity", unit: "mL"),
    fields: [
      Field(name: "drink", kind: "choice", options: ["water", "tea"]),
      Field(name: "place", kind: "text"),
    ], timing: "point")
  static let journal = TrackerSchema(
    value: Field(name: "value", kind: "text"), fields: [], timing: "point")
  static let occurrence = TrackerSchema(value: nil, fields: [], timing: "point")

  @Test func readsEachPartOfALine() throws {
    let form = try #require(
      EntryForm.read(
        "09:30 250 mL drink=tea place=\"the office\" #home // first", schema: Self.water))
    #expect(form.when == "09:30" && form.value == "250 mL")
    #expect(form.field("drink") == "tea" && form.field("place") == "the office")
    #expect(form.tags == ["#home"] && form.note == "first")
    #expect(
      form.line(schema: Self.water) == "09:30 250 mL drink=tea place=\"the office\" #home // first")
  }

  @Test func whatTheValueCannotTakeBecomesTheNote() throws {
    let water = try #require(EntryForm.read("250 green tea", schema: Self.water))
    #expect(water.value == "250" && water.note == "green tea")
    #expect(water.line(schema: Self.water) == "250 // green tea")
    let twice = try #require(EntryForm.read("250 mL 500 mL // late", schema: Self.water))
    #expect(twice.value == "250 mL" && twice.note == "500 mL late")
    let none = try #require(EntryForm.read("done after lunch", schema: Self.occurrence))
    #expect(none.value == "done" && none.note == "after lunch")
    let words = try #require(EntryForm.read("a quiet day", schema: Self.occurrence))
    #expect(words.value == nil && words.note == "a quiet day")
    let text = try #require(EntryForm.read("a quiet day", schema: Self.journal))
    #expect(text.value == "a quiet day" && text.line(schema: Self.journal) == "\"a quiet day\"")
  }

  @Test func settingAFieldRewritesTheLineInDefinitionOrder() throws {
    var form = try #require(EntryForm.read("place=home 250", schema: Self.water))
    form.set("drink", to: "tea")
    form.set("value", to: "500 mL")
    #expect(form.line(schema: Self.water) == "500 mL drink=tea place=home")
    form.set("place", to: " ")
    form.set("value", to: "")
    #expect(form.line(schema: Self.water) == "drink=tea")
    #expect(EntryForm.quoted("say \"hi\"") == "\"say \\\"hi\\\"\"")
  }

  @Test func aLineThatDoesNotReadHasNoForm() {
    #expect(EntryForm.read("250 place=\"open", schema: Self.water) == nil)
    #expect(EntryForm.read("", schema: Self.water) == EntryForm())
  }

  @Test func theLastEntryIsRepeatedWithoutItsTimeOrMetadata() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try FolderLibraryWriteTests().library(folders)
    try FolderLibraryWriteTests().tracker(
      folders, "q", id: "00000000-0000-4000-8000-000000000001",
      "value: {kind: quantity, dimension: volume, unit: mL}\n")
    #expect(await library.snapshot().trackers.first?.last == nil)
    _ = await library.record(tracker: "q", line: "08:00 250 mL #home")
    _ = await library.record(tracker: "q", line: "07:00 500 mL // earlier")
    let last = try #require(await library.snapshot().trackers.first?.last)
    #expect(last.line == "250 mL #home")
    #expect(last.day == "2026-12-15")
  }

  @Test func aSpanIsPlacedUnderItsDayAsTheEngineReadsIt() throws {
    let form = try #require(EntryForm.read("23:40..07:05", schema: nil))
    let span = try #require(
      form.span(day: "2026-12-15", zone: "Europe/Belgrade", rollover: nil, now: 0))
    // 23:40 on the 15th in the test zone is 22:40 UTC; the end is the next morning.
    #expect(span.lowerBound == 1_797_374_400_000)
    #expect(span.count == (7 * 3600 + 25 * 60) * 1000)
    #expect(
      EntryForm.read("08:00 250", schema: nil)?.span(
        day: "2026-12-15", zone: "Europe/Belgrade", rollover: nil, now: 0) == nil)
  }

  @Test func theSchemaGivesAQuantitysUnitsAndItsValueOnlyActionsAsPresets() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try FolderLibraryWriteTests().library(folders)
    try FolderLibraryWriteTests().tracker(
      folders, "q", id: "00000000-0000-4000-8000-000000000001",
      """
      value: {kind: quantity, dimension: volume, unit: mL}
      entry_tags: {groups: {where: [home, work]}}
      day: {rollover: "04:00"}
      actions:
        - {id: glass, label: Glass, value: "250 mL"}
        - {id: tea, label: Tea, value: "250 mL", tags: [home]}

      """)
    let schema = try #require(await library.snapshot().trackers.first?.schema)
    let value = try #require(schema.value)
    #expect(value.units.first == "mL")
    #expect(value.units.contains("L") && value.units.contains("cup_us"))
    #expect(value.presets == ["250 mL"])
    #expect(schema.tagsOpen == true && schema.rollover == "04:00")
  }
}
