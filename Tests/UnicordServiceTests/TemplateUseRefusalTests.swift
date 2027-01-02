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
      spot: {kind: choice, options: [none, target, formula, metric, define, valid, when, where, child, list, having, segment, whole, every, due, expr, of, open_while, satisfied, scale, unless, value_of, weight, while, mark], default: none, label: Spot}
      word: {kind: text, max_length: 20, default: walk, label: Word}
      limit: {kind: text, max_length: 20, required: false, label: Limit}
      words: {kind: list, of: {kind: text}, required: false, label: Words}
      kept: {kind: text, max_length: 20, required: false, label: Kept}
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
      keyed:
        due: {due: "note == '{{word}}'", only_if: "{{spot}} == due"}
        expr: {expr: "note == '{{word}}'", only_if: "{{spot}} == expr"}
        of: {of: "note == '{{word}}'", only_if: "{{spot}} == of"}
        open_while: {open_while: "note == '{{word}}'", only_if: "{{spot}} == open_while"}
        satisfied: {satisfied: "note == '{{word}}'", only_if: "{{spot}} == satisfied"}
        scale: {scale: "note == '{{word}}'", only_if: "{{spot}} == scale"}
        unless: {unless: "note == '{{word}}'", only_if: "{{spot}} == unless"}
        value_of: {value_of: "note == '{{word}}'", only_if: "{{spot}} == value_of"}
        weight: {weight: "note == '{{word}}'", only_if: "{{spot}} == weight"}
        while: {while: "note == '{{word}}'", only_if: "{{spot}} == while"}
      children: {c: {computed: {x: "'{{word}}'"}, only_if: "{{spot}} == child"}}
      goals:
        g:
          - {from: "{{created}}", period: day, at_least: "= len('{{word}}')", only_if: "{{spot}} == target"}
          - {from: "{{created}}", period: day, at_least: 1, where: "note == '{{word}}'", only_if: "{{spot}} == where"}
          - {from: "{{created}}", period: day, at_least: "{{limit}}", only_if: "{{spot}} == whole"}
      schedules:
        s: [{from: "{{created}}", every_days: "{{limit}}", only_if: "{{spot}} == every"}]
      rules:
        - {id: noted, "on": entry, when: "note == '{{word}}'", then: warn, say: Noted, only_if: "{{spot}} == when"}
    registry: {define: {"has(x)": "x == '{{kept}}'", "one(x)": "x == 1"}}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: bars, period: week}
      - {source: entries, group_by: note, having: "count > len('{{word}}')", only_if: "{{spot}} == having"}
      - {chart: strip, segments: {between: "note == '{{word}}'"}, only_if: "{{spot}} == segment"}
      - {chart: line, marks: [{value: "{{limit}}"}], only_if: "{{spot}} == mark"}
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

  /// A plain label with an apostrophe, a field label and a rule's `say` holding the person's text,
  /// and quantities of a named count or of either of two dimensions.
  static let quotes = #"""
    ---
    unicord: 1
    type: template
    name: quotes
    title: Quotes
    version: 1
    pack: test
    of: tracker
    params:
      word: {kind: text, max_length: 20, default: walks, label: Word}
      question: {kind: text, max_length: 60, default: How was it?, label: Question}
      said: {kind: text, max_length: 20, default: fine, label: Said}
      then: {kind: text, max_length: 20, default: rest, label: Then}
      laps: {kind: quantity, dimension: count, required: false, label: Laps}
      share: {kind: quantity, dimension: [dimensionless, mass], required: false, label: Share}
    tracker:
      title: Quotes
      value: {kind: count}
      units: {lap: {dimension: count}}
      fields:
        answer:
          kind: text
          label: Don't forget {{word}}
        asked: {kind: text, label: "{{question}}"}
        quoted:
          kind: text
          label: 'It''s {{said}}'
        listed:
          kind: text
          label: Walks [more], 'then {{then}}
      rules:
        - {id: asked, "on": entry, when: "value > 0", then: warn, say: "You wrote {{question}}"}
    examples:
      - "- 1"
      - "- 2"
    ---
    Quotes.
    """#

  /// A collection that declares `word` as a choice, and a tracker template whose `word` is text
  /// and that requires it: the use's kinds decide.
  static let shelf = #"""
    ---
    unicord: 1
    type: template
    name: shelf
    title: Shelf
    version: 1
    pack: test
    of: collection
    params:
      word: {kind: choice, options: [walks], default: walks, label: Word}
    collection:
      title: Shelf
      item_title: Thing
      fields:
        note: {kind: text}
      computed: {same: "note == '{{word}}'"}
    items:
      - {name: first-thing, title: "First {{word}}"}
    ---
    Things.
    """#

  static let shelved = #"""
    ---
    unicord: 1
    type: template
    name: shelved
    title: Shelved
    version: 1
    pack: test
    of: tracker
    requires: [test/shelf]
    params:
      word: {kind: text, max_length: 20, default: walks, label: Word}
    tracker:
      title: Shelved
      value: {kind: count}
    examples:
      - "- 1"
      - "- 2"
    ---
    Shelved.
    """#

  func library(_ folders: Folders) throws -> FolderLibrary {
    try TemplatePanelBindTests().library(
      folders,
      [
        "spots": Self.spots, "ranges": Self.ranges, "quotes": Self.quotes, "shelf": Self.shelf,
        "shelved": Self.shelved,
      ])
  }

  func nothingWritten(_ folders: Folders) -> Bool {
    !TemplateUseTests().exists(folders, "trackers")
      && !TemplateUseTests().exists(folders, "library")
      && !TemplateUseTests().exists(folders, "dashboards")
  }

  @Test func refusesATextInEveryExpressionPositionAndATargetItWouldMakeAFormula() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    let spots = [
      "target", "formula", "metric", "define", "valid", "when", "where", "child", "having",
      "segment", "due", "expr", "of", "open_while", "satisfied", "scale", "unless",
      "value_of", "weight", "while",
    ]
    for spot in spots {
      await #expect(throws: LibraryError.invalidArguments("word"), "\(spot)") {
        try await library.useTemplate(
          "test/spots", params: ["spot": spot], panels: .create(title: "Spots"))
      }
    }
    // The registry's own definitions are written whatever the switches say.
    await #expect(throws: LibraryError.invalidArguments("kept")) {
      try await library.useTemplate("test/spots", params: ["kept": "walk"])
    }
    await #expect(throws: LibraryError.invalidArguments("words")) {
      try await library.useTemplate("test/spots", params: ["spot": "list", "words": "a,b"])
    }
    // A text bound whole as a target or a schedule's parameter would read as a formula.
    for spot in ["whole", "every", "mark"] {
      await #expect(throws: LibraryError.invalidArguments("limit"), "\(spot)") {
        try await library.useTemplate(
          "test/spots", params: ["spot": spot, "limit": "= 1 + 1"], panels: .create(title: "Spots"))
      }
    }
    // A required collection's text is checked by the kinds of the template used.
    await #expect(throws: LibraryError.invalidArguments("word")) {
      try await library.useTemplate("test/shelved", params: [:])
    }
    #expect(nothingWritten(folders))
  }

  @Test func writesAPersonsTextWhereItReadsAsWrittenAndRefusesItElsewhere() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    // An apostrophe inside a plain scalar opens no quote, so the text after it is still plain.
    await #expect(throws: LibraryError.invalidArguments("word")) {
      try await library.useTemplate("test/quotes", params: ["word": "a #b"])
    }
    #expect(nothingWritten(folders))
    _ = try await library.useTemplate("test/quotes", params: ["question": "Why {not}?"])
    let text = try folders.text("trackers/quotes.md")
    // A label is text, so a brace is kept; in a rule's `say` it is written `{{`.
    #expect(text.contains("label: Don't forget walks\n") && text.contains(#"label: "Why {not}?""#))
    #expect(text.contains(#"say: "You wrote Why {{not}?""#), "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func readsAQuotedScalarToItsEndAndAFlowIndicatorOnlyInAFlow() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    // Outside a flow collection a `[` or a `,` starts nothing, so the `'` after it is plain.
    await #expect(throws: LibraryError.invalidArguments("then")) {
      try await library.useTemplate("test/quotes", params: ["then": "a #b"])
    }
    #expect(nothingWritten(folders))
    // A `''` is a quote inside a single-quoted scalar, which still holds what follows it.
    _ = try await library.useTemplate("test/quotes", params: ["said": "it's a: b"])
    let text = try folders.text("trackers/quotes.md")
    #expect(text.contains("label: 'It''s it''s a: b'\n"), "\(text)")
    #expect(text.contains("label: Walks [more], 'then rest\n"), "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func readsAQuantityByTheDimensionItsParamDeclares() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    for params in [["laps": "3 kg"], ["share": "5 km"]] {
      await #expect(throws: LibraryError.invalidArguments(params.keys.first ?? "")) {
        try await library.useTemplate("test/quotes", params: params)
      }
    }
    _ = try await library.useTemplate("test/quotes", params: ["laps": "3 lap", "share": "5 %"])
  }

  @Test func readsARangeInTheUnitOfTheTrackersValue() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateUseTests().library(folders)
    let sugar = ["my_range": "true", "range_low": "50 mg/dL", "range_high": "125"]
    _ = try await library.useTemplate("vitals/blood-sugar", params: sugar)
    #expect(try folders.text("trackers/blood-sugar.md").contains("between: [50, 125]"))
    let pulse = try await library.useTemplate(
      "vitals/a-reading-each-day", params: ["name": "Pulse", "unit": "bpm", "goal": "60 bpm"])
    let written = try folders.text("trackers/\(pulse).md")
    #expect(!written.contains("60 bpm") && written.contains("60"), "\(written)")
    // A unit with an offset is a scale, not a width: converting one to another is refused, and
    // the value's own unit is kept.
    let warm = try await library.useTemplate(
      "vitals/a-reading-each-day",
      params: ["name": "Warmth", "unit": "degF", "goal": "98.6 degF", "band": "1 degF"])
    #expect(try folders.text("trackers/\(warm).md").contains("98.6"))
    for (name, given) in [("band", "1 degC"), ("goal", "37 degC")] {
      await #expect(throws: LibraryError.invalidArguments(name), "\(given)") {
        try await library.useTemplate(
          "vitals/a-reading-each-day",
          params: ["name": "Heat", "unit": "degF", "goal": "98.6"].merging([name: given]) { $1 })
      }
    }
    // Another unit, known or not, is not the value's.
    for (template, params, name) in [
      ("vitals/blood-sugar", ["my_range": "true", "range_low": "50 kg"], "range_low"),
      ("vitals/blood-sugar", ["my_range": "true", "range_low": "5 mmol/L"], "range_low"),
      ("vitals/a-reading-each-day", ["name": "Pace", "unit": "ms", "goal": "5 beats"], "goal"),
    ] {
      await #expect(throws: LibraryError.invalidArguments(name), "\(params)") {
        try await library.useTemplate(template, params: params)
      }
    }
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
    #expect(nothingWritten(folders))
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
    for id in ["#", "#spots", "", "#test/spots", "test/spots#"] {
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
