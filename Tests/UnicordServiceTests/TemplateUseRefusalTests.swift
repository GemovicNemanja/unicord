import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// What a use refuses before it writes anything (`spec/format/template.md`, Params, On use): a
/// text in each position an expression stands, a brace in a text with holes, reversed range ends,
/// control characters, and an id that names nothing.
@Suite struct TemplateUseRefusalTests {
  /// Every expression position a definition or a panel holds, each behind its own switch.
  static let spots = #"""
    ---
    unicord: 1
    type: template
    name: spots
    title: Spots
    version: 1
    pack: test
    of: tracker
    params:
      spot: {kind: choice, options: [none, target, formula, metric, define, valid, when, where, child, say, list, having, segment], default: none, label: Spot}
      word: {kind: text, max_length: 20, default: walk, label: Word}
      words: {kind: list, of: {kind: text}, required: false, label: Words}
    tracker:
      title: Spots
      value: {kind: count}
      fields:
        note: {kind: text}
        other: {kind: text, valid: "value != '{{word}}'", only_if: "{{spot}} == valid"}
      computed: {same: "note == '{{word}}'", only_if: "{{spot}} == formula"}
      metrics:
        plain: {formula: "count(note == '{{word}}')", label: Plain, only_if: "{{spot}} == metric"}
        listed: {formula: "count(note in [{{words}}])", only_if: "{{spot}} == list"}
      define: {"is(x)": "x == '{{word}}'", only_if: "{{spot}} == define"}
      children: {c: {computed: {x: "'{{word}}'"}, only_if: "{{spot}} == child"}}
      goals:
        g:
          - {from: "{{created}}", period: day, at_least: "= len('{{word}}')", only_if: "{{spot}} == target"}
          - {from: "{{created}}", period: day, at_least: 1, where: "note == '{{word}}'", only_if: "{{spot}} == where"}
      rules:
        - {when: "note == '{{word}}'", say: Noted, only_if: "{{spot}} == when"}
        - {when: "value > 0", say: "Noted {{word}}", only_if: "{{spot}} == say"}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: bars, period: week}
      - {source: entries, group_by: note, having: "count > len('{{word}}')", only_if: "{{spot}} == having"}
      - {chart: strip, segments: {between: "note == '{{word}}'"}, only_if: "{{spot}} == segment"}
    ---
    Spots.
    """#

  /// A range of masses, a range over one fixed end, and an action whose label names a param.
  static let ranges = #"""
    ---
    unicord: 1
    type: template
    name: ranges
    title: Ranges
    version: 1
    pack: test
    of: tracker
    params:
      low: {kind: quantity, dimension: mass, required: false, label: Low}
      high: {kind: quantity, dimension: mass, required: false, label: High}
      most: {kind: quantity, dimension: dimensionless, required: false, label: Most}
      what: {kind: text, max_length: 40, default: "Mum's pills", label: What}
    tracker:
      title: Ranges
      value: {kind: quantity, unit: kg}
      goals:
        mass:
          - {from: "{{created}}", period: day, between: ["{{low}}", "{{high}}"]}
        fixed:
          - {from: "{{created}}", period: day, field: count, between: [10, "{{most}}"]}
      actions:
        - {id: took, label: "Took {{what}}", value: 1}
    examples:
      - "- 1"
      - "- 2"
    ---
    Ranges.
    """#

  func library(_ folders: Folders) throws -> FolderLibrary {
    try TemplatePanelBindTests().library(folders, ["spots": Self.spots, "ranges": Self.ranges])
  }

  @Test func refusesATextInEveryExpressionPositionAndABraceInHoles() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    let spots = [
      "target", "formula", "metric", "define", "valid", "when", "where", "child", "having",
      "segment",
    ]
    for spot in spots {
      await #expect(throws: LibraryError.invalidArguments("word"), "\(spot)") {
        try await library.useTemplate(
          "test/spots", params: ["spot": spot], panels: .create(title: "Spots"))
      }
    }
    await #expect(throws: LibraryError.invalidArguments("words")) {
      try await library.useTemplate("test/spots", params: ["spot": "list", "words": "a,b"])
    }
    // A text with holes takes a word, but never a brace that would open one.
    await #expect(throws: LibraryError.invalidArguments("word")) {
      try await library.useTemplate("test/spots", params: ["spot": "say", "word": "{note}"])
    }
    #expect(!TemplateUseTests().exists(folders, "trackers"))
    #expect(!TemplateUseTests().exists(folders, "dashboards"))
  }

  @Test func refusesEndsThatAreReversedInAnyUnitTheyConvertThrough() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    for params in [["low": "2 kg", "high": "500 g"], ["most": "5"]] {
      await #expect(throws: LibraryError.invalidArguments(params["high"] == nil ? "most" : "high"))
      {
        try await library.useTemplate("test/ranges", params: params)
      }
    }
    // A unit of another dimension than the param declares is refused as the param's.
    await #expect(throws: LibraryError.invalidArguments("low")) {
      try await library.useTemplate("test/ranges", params: ["low": "2 km", "high": "3 kg"])
    }
    #expect(!TemplateUseTests().exists(folders, "trackers"))
    _ = try await library.useTemplate(
      "test/ranges", params: ["low": "500 g", "high": "2 kg", "most": "20"])
    let text = try folders.text("trackers/ranges.md")
    #expect(text.contains(#"between: ["500 g", "2 kg"]"#) && text.contains("between: [10, 20]"))
  }

  @Test func refusesControlCharactersAndAnIdThatNamesNothing() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    for word in ["a\u{7}b", "a\u{202E}b", "a\u{2066}b", "a\u{0}b"] {
      await #expect(throws: LibraryError.invalidArguments("word")) {
        try await library.useTemplate("test/spots", params: ["word": word])
      }
    }
    for id in ["#", "#spots", ""] {
      await #expect(throws: LibraryError.notFound(id)) {
        try await library.useTemplate(id, params: [:])
      }
    }
  }

  @Test func theGalleryShowsAOneTapLabelAsItsTextReads() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let listed = await (try library(folders)).templates()
    #expect(listed.first { $0.id == "test/ranges@1" }?.presets == ["Took Mum's pills · 1"])
  }
}
