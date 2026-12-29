import Foundation
import Testing
import UnicordService

@testable import UnicordUI

/// What the gallery reads from a folder of built-in packs: each template's icon, presets, example
/// lines and choices, each pack's words, and the gallery's order, packs by their `order` and
/// templates by title (`spec/format/template.md`).
struct TemplateWordsTests {
  let root = FileManager.default.temporaryDirectory.appending(
    path: "unicord-ui-template-words-\(UUID())", directoryHint: .isDirectory)

  func write(_ path: String, _ text: String) throws {
    let file = root.appending(path: path)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
  }

  func template(_ pack: String, _ name: String, _ title: String, extra: String = "") -> String {
    """
    ---
    unicord: 1
    type: template
    name: \(name)
    title: \(title)
    summary: \(title) a day.
    icon: check
    version: 1
    pack: \(pack)
    of: tracker
    \(extra)tracker:
      title: \(title)
      value: {kind: quantity, unit: mL, presets: ["250 mL", "500 mL"]}
    examples:
      - "- 07:48 500 mL"
      - "- 12:30 250 mL // a note"
      - "- 18:00 100 mL"
    ---

    """
  }

  @MainActor @Test func theGalleryReadsEachTemplatesWordsInItsOrder() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let templates = root.appending(path: "Templates", directoryHint: .isDirectory)
    try write(
      "Templates/alpha/pack.md",
      "---\nunicord: 1\ntype: pack\ntitle: Alpha\nsummary: Last.\nicon: grid\norder: 2\n---\n")
    try write(
      "Templates/beta/pack.md",
      "---\nunicord: 1\ntype: pack\ntitle: Beta\nsummary: First.\nicon: retry\norder: 1\n---\n")
    try write("Templates/alpha/one.md", template("alpha", "one", "One"))
    try write(
      "Templates/beta/zed.md",
      template(
        "beta", "zed", "Zed",
        extra: "params:\n  unit: {kind: choice, options: [kg, lb], default: kg, label: Unit}\n"))
    try write("Templates/beta/ash.md", template("beta", "ash", "Ash"))
    let data = root.appending(path: "data", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
    let library = LibraryFactory.library(
      folder: data, templates: templates, environment: ["UNICORD_LOCAL": root.path], home: root)

    let summaries = await library.templates()
    #expect(summaries.map(\.id) == ["beta/ash@1", "beta/zed@1", "alpha/one@1"])
    let zed = try #require(summaries.first { $0.name == "Zed" })
    #expect(zed.icon == "check")
    #expect(zed.presets == ["250 mL", "500 mL"])
    #expect(zed.examples == ["07:48 500 mL", "12:30 250 mL // a note"])
    #expect(zed.params.first?.options == ["kg", "lb"])
    #expect(zed.packTitle == "Beta" && zed.packSummary == "First." && zed.packIcon == "retry")

    let model = TemplatesModel(library: library)
    await model.refresh()
    #expect(model.packs.map(\.title) == ["Beta", "Alpha"])
    #expect(model.packs.first?.icon == "retry")
    #expect(model.templates.first?.presetChips == ["+250 mL", "+500 mL"])
  }

  @MainActor @Test func aSwitchIsWrittenAsAYesOrNoAndOneTapValuesAreNamed() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let templates = root.appending(path: "Templates", directoryHint: .isDirectory)
    try write(
      "Templates/alpha/pack.md",
      "---\nunicord: 1\ntype: pack\ntitle: Alpha\nsummary: One.\nicon: grid\norder: 1\n---\n")
    try write(
      "Templates/alpha/cup.md",
      """
      ---
      unicord: 1
      type: template
      name: cup
      title: Cup
      summary: Cups a day.
      icon: contrast
      version: 1
      pack: alpha
      of: tracker
      params:
        streak: {kind: check, default: false, label: Show a streak, help: Skips don’t break it.}
        most: {kind: quantity, unit: mL, default: 2000, label: Most}
      tracker:
        title: Cup
        color: blue
        value: {kind: quantity, unit: mL}
        goals:
          daily: [{from: "{{created}}", period: day, at_most: "{{most}}"}]
        streak: {enabled: "{{streak}}"}
        actions:
          - {id: small, label: Small, value: "250 mL"}
          - {id: none, label: Nothing}
      ---

      """)
    let data = root.appending(path: "data", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
    let library = LibraryFactory.library(
      folder: data, templates: templates, environment: ["UNICORD_LOCAL": root.path], home: root)

    let cup = try #require(await library.templates().first)
    #expect(cup.presets == ["Small · 250 mL", "Nothing"])
    #expect(cup.params.first?.help == "Skips don’t break it.")
    #expect(cup.color == "blue")
    #expect(cup.params.map(\.period) == [nil, "day"])
    let model = TemplatesModel(library: library, folder: templates)
    await model.refresh()
    model.open("alpha/cup@1")
    #expect(model.sheet?.template.options.map(\.id) == ["streak"])
    model.toggle("streak")
    model.add()
    await model.settle()
    #expect(model.sheet == nil)
    let written = try String(
      contentsOf: data.appending(path: "trackers/cup.md"), encoding: .utf8)
    #expect(written.contains("streak: {enabled: true}"))
  }
}
