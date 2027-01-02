import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// The panels a use writes, bound as its definition is (`spec/format/template.md`, Params and
/// Links to other templates): flow and block panels, whole-string references as literals of their
/// kind, fragments that must read as the text they are, and offered panels that cannot be bound.
@Suite struct TemplatePanelBindTests {
  static let first = #"""
    ---
    unicord: 1
    type: template
    name: first
    title: First
    version: 1
    pack: test
    of: tracker
    params:
      label: {kind: text, max_length: 60, default: Plain, label: Label}
      days: {kind: count, min: 1, default: 3, label: Days}
    tracker:
      title: First
      value: {kind: count}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: bars, period: {from: "{{created}}", to: "{{today}}"}, label: "Since {{created}}, {{label}}"}
      - {chart: bars, period: week, window: "{{days}}"}
      - chart: line
        period: week
        label: "Block {{label}}"
      - chart: line
        period: month
        label: 'Single {{label}}'
    ---
    Counts.
    """#

  /// Another template whose panels draw First's tracker, one of them naming a param that has
  /// neither a value nor a default.
  static let second = #"""
    ---
    unicord: 1
    type: template
    name: second
    title: Second
    version: 1
    pack: test
    of: tracker
    params:
      who: {kind: text, max_length: 20, label: Who}
      named: {kind: check, default: false, label: Named}
      nick: {kind: text, max_length: 20, label: Nick}
    ask_if:
      nick: "{{named}}"
    tracker:
      title: Second
      value: {kind: count}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: line, trackers: [{template: test/first}], label: "{{who}} next to it"}
      - {chart: bars, trackers: [{template: test/first}], label: Next to it}
      - {chart: bars, trackers: [{template: test/first}], period: month, label: "{{nick}} too"}
    ---
    Counts.
    """#

  /// A fragment in a plain scalar of a block panel, and a text param inside an expression.
  static let loose = #"""
    ---
    unicord: 1
    type: template
    name: loose
    title: Loose
    version: 1
    pack: test
    of: tracker
    params:
      word: {kind: text, max_length: 20, default: walks, label: Word}
      grouped: {kind: check, default: false, label: Grouped}
    tracker:
      title: Loose
      value: {kind: count}
      fields:
        note: {kind: text}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - chart: bars
        period: week
        label: Days of {{word}}
      - {source: entries, group_by: {expr: "if(note == '{{word}}', 'yes', 'no')"}, columns: [{id: total, field: value, stat: count}], only_if: "{{grouped}}"}
    ---
    Counts.
    """#

  func library(_ folders: Folders, _ files: [String: String]) throws -> FolderLibrary {
    let pack = folders.root.appending(path: "templates/test")
    try FileManager.default.createDirectory(at: pack, withIntermediateDirectories: true)
    for (name, text) in files { try Data(text.utf8).write(to: pack.appending(path: "\(name).md")) }
    return try TemplateUseTests().library(
      folders, templates: folders.root.appending(path: "templates"))
  }

  @Test func bindsFlowAndBlockPanelsAndWritesAWholeReferenceAsItsKind() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, ["first": Self.first])
    let given = #"Mum's "hi": now \ here"#
    _ = try await library.useTemplate(
      "test/first", params: ["label": given], panels: .create(title: "Mine"))
    let text = try folders.text("dashboards/mine.md")
    // `created` and `today` are the day of use; a count is written as a number; a text is
    // escaped in a double-quoted scalar and has its quotes doubled in a single-quoted one.
    #expect(text.contains("period: {from: 2026-12-15, to: 2026-12-15}"), "\(text)")
    #expect(text.contains(#"label: "Since 2026-12-15, Mum's \"hi\": now \\ here"}"#), "\(text)")
    #expect(text.contains("window: 3}") && text.contains(#"  label: "Block Mum's \"hi\": now"#))
    #expect(text.contains(#"  label: 'Single Mum''s "hi": now \ here'"#) && !text.contains("{{"))
    #expect(await library.snapshot().problems.isEmpty)
    let labels = try #require(await library.dashboards().first).panels.map(\.label)
    #expect(
      labels == ["Since 2026-12-15, " + given, nil, "Block " + given, "Single " + given],
      "\(labels)")
  }

  @Test func refusesATextThatWouldNotReadAsItselfBeforeWritingAnything() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, ["loose": Self.loose])
    _ = try await library.useTemplate("test/loose", params: [:], panels: .create(title: "Mine"))
    #expect(try folders.text("dashboards/mine.md").contains("\n    label: Days of walks\n"))
    // In a plain scalar `: `, ` #`, `,` and a trailing `:` would change it; in an expression any
    // text would be code.
    for params in [["word": "a: b"], ["word": "a #b"], ["word": "a, b"], ["word": "ab:"]] + [
      ["grouped": "true"]
    ] {
      await #expect(throws: LibraryError.invalidArguments("word"), "\(params)") {
        try await library.useTemplate("test/loose", params: params, panels: .create(title: "Other"))
      }
    }
    let trackers = try FileManager.default.contentsOfDirectory(
      atPath: folders.data.appending(path: "trackers").path)
    #expect(trackers == ["loose.md"] && !TemplateUseTests().exists(folders, "dashboards/other.md"))
    // The use MCP's `template_use` makes writes no panels, so a panel's expression refuses none.
    #expect(try await library.useTemplate("test/loose", params: ["grouped": "true"]) == "loose-2")
  }

  @Test func leavesOutAnOfferedPanelThatNamesAParamWithoutAValue() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, ["first": Self.first, "second": Self.second])
    _ = try await library.useTemplate("test/second", params: ["who": "Ana"])
    _ = try await library.useTemplate("test/first", params: [:], panels: .create(title: "Mine"))
    let text = try folders.text("dashboards/mine.md")
    #expect(text.contains("label: Next to it}") && !text.contains("next to it"), "\(text)")
    // A param not asked is empty: it cuts only the label that names it.
    #expect(text.contains("period: month}") && !text.contains(" too"), "\(text)")
    #expect(await library.snapshot().problems.isEmpty)
  }
}
