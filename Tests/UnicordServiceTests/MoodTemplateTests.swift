import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// The Mood template's words, direction and starting tags, its presets and its switches, used in
/// a disposable folder (`templates/health/mood.md`).
@Suite struct MoodTemplateTests {
  @Test func eachPresetWritesItsWordsItsDirectionAndItsTags() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateUseTests().library(folders)
    let listed = await library.templates()
    let taps = Dictionary(uniqueKeysWithValues: listed.map { ($0.id, $0.presets) })
    #expect(
      taps["health/mood@5"] == ["Awful · 1", "Bad · 2", "Okay · 3", "Good · 4", "Great · 5"])
    #expect(
      taps["health/mood@5#stress"] == [
        "None · 1", "A little · 2", "Some · 3", "A lot · 4", "Overwhelmed · 5",
      ])
    #expect(
      listed.filter { $0.presetOf == "health/mood@5" }.map(\.name) == [
        "Energy", "Stress", "Anxiety", "Highs and lows",
      ])

    _ = try await library.useTemplate("health/mood", params: [:])
    let plain = try folders.text("trackers/mood.md")
    #expect(plain.contains("\ntitle: \"Mood\"\n") && plain.contains("\npolarity: \"build\"\n"))
    #expect(
      plain.contains("labels: [\"Awful\", \"Bad\", \"Okay\", \"Good\", \"Great\"]"), "\(plain)")
    #expect(
      plain.contains(
        "entry_tags: {open: true, groups: {tags: [\"work\", \"friends\", \"family\", \"exercise\", \"outdoors\", \"rest\"]}}"
      ), "\(plain)")

    let presets: [(preset: String, title: String, polarity: String, first: String, tag: String)] =
      [
        ("energy", "Energy", "build", "Drained", "screens"),
        ("stress", "Stress", "limit", "None", "deadline"),
        ("anxiety", "Anxiety", "limit", "Calm", "news"),
        ("highs-and-lows", "Highs and lows", "neutral", "Very low", "alone"),
      ]
    for (number, item) in presets.enumerated() {
      _ = try await library.useTemplate("health/mood#\(item.preset)", params: [:])
      let text = try folders.text("trackers/mood-\(number + 2).md")
      #expect(text.contains("\ntitle: \"\(item.title)\"\n"), "\(item.preset)")
      #expect(text.contains("\npolarity: \"\(item.polarity)\"\n"), "\(item.preset)")
      #expect(text.contains("labels: [\"\(item.first)\", "), "\(item.preset)")
      #expect(text.contains("{id: awful, label: \"\(item.first)\", value: 1}"), "\(item.preset)")
      #expect(text.contains("\"\(item.tag)\""), "\(item.preset)")
    }
    // A preset's words and tags are defaults the person may change.
    _ = try await library.useTemplate(
      "health/mood#stress", params: ["word_5": "Too much", "starting_tags": "school"])
    let changed = try folders.text("trackers/mood-6.md")
    #expect(changed.contains("{id: great, label: \"Too much\", value: 5}"), "\(changed)")
    #expect(changed.contains("entry_tags: {open: true, groups: {tags: [\"school\"]}}\n"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func eachSwitchWritesOnlyWhatItTurnsOn() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateUseTests().library(folders)
    _ = try await library.useTemplate("health/mood", params: ["feeling_words": "calm"])
    let plain = try folders.text("trackers/mood.md")
    for absent in ["aggregate:", "feelings: {", "energy: {", "rollover:"] {
      #expect(!plain.contains(absent), "\(absent)")
    }
    _ = try await library.useTemplate(
      "health/mood",
      params: [
        "once_a_day": "true", "name_feeling": "true", "feeling_words": "calm,tired",
        "energy": "true", "late_day": "true",
      ])
    let text = try folders.text("trackers/mood-2.md")
    #expect(text.contains("aggregate: {value: {day: last, period: mean}}"), "\(text)")
    #expect(
      text.contains(
        "feelings: {kind: choice, multiple: true, options: [\"calm\", \"tired\"], open: true, label: Feeling}"
      ), "\(text)")
    #expect(text.contains("energy: {kind: scale, min: 1, max: 5,"), "\(text)")
    #expect(text.contains("day: {rollover: \"04:00\"}"), "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }
}
