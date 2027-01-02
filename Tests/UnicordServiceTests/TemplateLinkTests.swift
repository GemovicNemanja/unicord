import Foundation
import KeelFixtures
import Testing
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// Conditions joined by `and` and `or`, and panels that name another template, on use
/// (`spec/format/template.md`, Switches, Asked only when and Links to other templates), over the
/// cases of `spec/format/fixtures/templates.json` whose outcome a use decides.
@Suite struct TemplateLinkTests {
  /// A case's files written as built-in templates beside the data folder: a built-in at its
  /// pack's path, and a data folder's template in the pack `custom`, where a link that names it
  /// as a custom template finds nothing, since a use reads built-ins only.
  func library(_ folders: Folders, case name: String) throws -> FolderLibrary {
    let root = folders.root.appending(path: "templates")
    let input = try Self.input(name)
    for file in (input["files"]?.items ?? []) + (input["builtins"]?.items ?? []) {
      let path = try #require(file["path"]?.string).split(separator: "/")
      let pack = path.first == "templates" ? "custom" : String(path[path.count - 2])
      let frontmatter = try #require(file["frontmatter"])
      try write(root.appending(path: "\(pack)/\(path[path.count - 1])"), Self.yaml(frontmatter))
    }
    return try TemplateUseTests().library(folders, templates: root)
  }

  func write(_ url: URL, _ text: String) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  /// A case's `json` input in written order, read from its line of the manifest, which holds one
  /// case a line, and proved to hold what `KeelFixtures` read.
  static func input(_ name: String) throws -> Value {
    let spec = try SpecFolder.enclosing()
    let item = try #require(
      try spec.manifest(area: "format", group: "templates").cases.first { $0.name == name })
    let text = String(decoding: try spec.bytes("format/fixtures/templates.json"), as: UTF8.self)
    var line = try #require(
      text.split(separator: "\n").first { $0.contains("{\"name\": \"\(name)\",") }
    ).trimmingCharacters(in: .whitespaces)
    if line.hasSuffix(",") { line.removeLast() }
    let read = FileReader.read(Array("---\n\(line)\n---\n".utf8), file: "case.md")
    let value = Value(try #require(read.frontmatter))
    #expect(json(value)["input"] == item["input"], "\(name): the ordered case differs")
    return try #require(value.at(["input", "json"]))
  }

  /// A value as `KeelFixtures` reads it.
  static func json(_ value: Value) -> JSONValue {
    switch value.kind {
    case .null: .null
    case .bool(let flag): .bool(flag)
    case .integer(let number): .integer(number)
    case .number(let number): .number(number)
    case .string(let text): .string(text)
    case .sequence(let items): .array(items.map(json))
    case .mapping(let members):
      .object(Dictionary(members.map { ($0.key, json($0.value)) }, uniquingKeysWith: { a, _ in a }))
    }
  }

  /// A frontmatter as a template file: its keys and theirs in block style, every value below them
  /// in flow style, as the built-in packs write them.
  static func yaml(_ frontmatter: Value) -> String {
    var text = "---\n"
    for member in frontmatter.members ?? [] {
      if let members = member.value.members, !members.isEmpty {
        text += "\(member.key):\n" + members.map { "  \($0.key): \(flow($0.value))\n" }.joined()
      } else if let items = member.value.items, !items.isEmpty {
        text += "\(member.key):\n" + items.map { "  - \(flow($0))\n" }.joined()
      } else {
        text += "\(member.key): \(flow(member.value))\n"
      }
    }
    return text + "---\nCounts.\n"
  }

  static func flow(_ value: Value) -> String {
    switch value.kind {
    case .null: "null"
    case .bool(let flag): "\(flag)"
    case .integer(let number): "\(number)"
    case .number(let number): "\(number)"
    case .string(let text):
      "\"" + text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    case .sequence(let items): "[" + items.map(flow).joined(separator: ", ") + "]"
    case .mapping(let members):
      "{" + members.map { "\($0.key): \(flow($0.value))" }.joined(separator: ", ") + "}"
    }
  }

  /// The panels of the dashboard `my-trackers`, one a line as a use writes them.
  func panels(_ folders: Folders) throws -> [String] {
    let path = folders.data.appending(path: "dashboards/my-trackers.md").path
    guard FileManager.default.fileExists(atPath: path) else { return [] }
    return try folders.text("dashboards/my-trackers.md").split(separator: "\n")
      .filter { $0.hasPrefix("  - ") }.map { String($0.dropFirst(4)) }
  }

  func use(_ library: FolderLibrary, _ id: String, _ params: [String: String] = [:])
    async throws -> String
  {
    try await library.useTemplate(id, params: params, panels: .create(title: "My trackers"))
  }

  // MARK: Conditions

  /// What each condition of `conditions-joined-by-and-and-or` writes: the fields, the goal and
  /// the second panel each set of values turns on.
  @Test(arguments: [
    ([:], ["plain"], false),
    (["notes": "true", "measure": "rating"], ["note", "rating", "extra"], true),
    (["measure": "rating", "all": "true"], ["rating", "extra"], false),
    (["notes": "true", "all": "true"], ["note", "rating", "extra"], false),
    (["notes": "true"], ["note"], true),
  ])
  func joinedConditionsWriteWhatTheyHold(
    _ params: [String: String], _ fields: [String], _ goal: Bool
  ) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, case: "conditions-joined-by-and-and-or")
    #expect(try await use(library, "custom/joined", params) == "joined")
    let text = try folders.text("trackers/joined.md")
    #expect(!text.contains("only_if") && !text.contains("{{"), "\(text)")
    for field in ["note", "rating", "extra", "plain"] {
      #expect(text.contains("\(field): {kind") == fields.contains(field), "\(field): \(text)")
    }
    #expect(text.contains("\ngoals:") == goal, "\(text)")
    #expect(text.contains("at_most: 3") == goal)
    let panels = try panels(folders)
    #expect(panels.count == (goal ? 2 : 1), "\(panels)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  /// A case whose conditions a use refuses, with the code its fixture lists, writing nothing.
  @Test(arguments: [
    ("condition-joined-wrongly", "custom/odd"), ("joined-condition-names-no-param", "custom/odd"),
    ("joined-ask-if-names-a-later-param", "custom/later"),
  ])
  func refusesAJoinedConditionAsItsCaseSays(_ name: String, _ template: String) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, case: name)
    let spec = try SpecFolder.enclosing()
    let item = try #require(
      try spec.manifest(area: "format", group: "templates").cases.first { $0.name == name })
    let codes = Set((item.expected?["diagnostics"]?.array ?? []).compactMap { $0["code"]?.string })
    let code = try #require(codes.first)
    #expect(codes.count == 1)
    await #expect(throws: LibraryError.validationFailed(code)) {
      try await library.useTemplate(template, params: [:])
    }
    #expect(!FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers").path))
  }

  @Test func readsEveryFormOfACondition() {
    let values = ["a": "true", "b": "false", "w": "and"]
    for (text, holds) in [
      ("{{a}}", true), ("!{{b}}", true), ("{{w}} == and", true), ("{{w}} != and or {{a}}", true),
      ("{{a}} and {{b}}", false), ("{{a}} and {{b}} or {{a}}", true),
      ("{{b}} or {{a}} and {{b}}", false), ("{{b}} or !{{b}} and {{w}} == and", true),
    ] {
      #expect(TemplateCondition(text)?.holds(values) == holds, "\(text)")
    }
    #expect(TemplateCondition("{{b}} or {{a}} and {{w}} == x")?.names == ["b", "a", "w"])
    for text in [
      "{{a}} && {{b}}", "{{a}} and", "{{a}}  or {{b}}", "and {{a}}", "{{a}} == ", "!{{a}} == x",
      "{{a}} or or {{b}}", "{{a}} {{b}}", "{{}}",
    ] {
      #expect(TemplateCondition(text) == nil, "\(text)")
    }
  }

  // MARK: Links

  /// Each link case's template, used once every built-in tracker template of its case has a
  /// tracker, writes every panel its case does not list as left out, each link written as the
  /// tracker made from the template it names, and none it lists.
  @Test(arguments: [
    ("panel-names-another-template", "rated"), ("panel-names-a-missing-template", "odd"),
    ("panel-names-no-tracker-template", "odd"),
  ])
  func leavesOutThePanelsItsCaseLists(_ name: String, _ template: String) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, case: name)
    let input = try Self.input(name)
    var made: [String: String] = [:]
    for builtIn in input["builtins"]?.items ?? []
    where builtIn.at(["frontmatter", "of"])?.string == "tracker" {
      let pack = try #require(builtIn.at(["frontmatter", "pack"])?.string)
      let named = try #require(builtIn.at(["frontmatter", "name"])?.string)
      made["\(pack)/\(named)"] = try await library.useTemplate("\(pack)/\(named)", params: [:])
    }
    let spec = try SpecFolder.enclosing()
    let item = try #require(
      try spec.manifest(area: "format", group: "templates").cases.first { $0.name == name })
    let leftOut = Set(
      (item.expected?["diagnostics"]?.array ?? []).compactMap { diagnostic in
        diagnostic["pointer"]?.string?.split(separator: "/").dropFirst().first.flatMap { Int($0) }
      })
    let file = try #require(
      (input["files"]?.items ?? []).first { $0.at(["frontmatter", "name"])?.string == template })
    let written = (file.at(["frontmatter", "panels"])?.items ?? []).enumerated().filter {
      !leftOut.contains($0.offset)
    }.map(\.element)
    #expect(try await use(library, "custom/\(template)") == template)
    let panels = try panels(folders)
    #expect(panels.count == written.count, "\(panels)")
    for (panel, spec) in zip(panels, written) {
      let links = try (spec["trackers"]?.items ?? []).map { link in
        try #require(made[link["template"]?.string ?? ""])
      }
      let lead =
        links.isEmpty
        ? "{tracker: \(template)," : "{trackers: [\(([template] + links).joined(separator: ", "))],"
      #expect(panel.hasPrefix(lead), "\(panel)")
    }
  }

  /// A built-in's panel that names another built-in, offered by a use of either one once the other
  /// has a tracker, drawing the newest tracker made from each, and counted among the panels the
  /// gallery says a use brings; using either alone offers neither.
  @Test func eitherSideOffersTheLinkedPanel() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, case: "panel-names-another-template")
    func brings(_ id: String) async -> Int? {
      await library.templates().first { $0.id.hasPrefix(id + "@") }?.panels
    }
    #expect(await brings("basics/daily") == 0)
    let line = "{trackers: [hours, daily], chart: \"line\", period: \"month\"}"
    #expect(try await use(library, "basics/daily") == "daily")
    #expect(try panels(folders).isEmpty)
    #expect(await brings("basics/hours") == 2)
    #expect(try await use(library, "basics/hours") == "hours")
    #expect(try panels(folders) == ["{tracker: hours, chart: \"bars\", period: \"week\"}", line])

    // From the other side: a second daily tracker is the newest, so hours' panel draws it.
    #expect(await brings("basics/daily") == 1)
    try FileManager.default.removeItem(at: folders.data.appending(path: "dashboards"))
    #expect(try await use(library, "basics/daily") == "daily-2")
    #expect(try panels(folders) == [line.replacing("daily]", with: "daily-2]")])
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func usingOneAloneOffersNeither() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders, case: "panel-names-another-template")
    #expect(try await use(library, "basics/hours") == "hours")
    #expect(try panels(folders) == ["{tracker: hours, chart: \"bars\", period: \"week\"}"])
  }

  /// A pack of templates whose panels link one another: `first` in block and flow style, and
  /// `third` to itself, with a version, and with a bucket a week is too short for.
  static let pack = [
    "first": #"""
    ---
    unicord: 1
    type: template
    name: first
    title: First
    version: 1
    pack: test
    of: tracker
    params:
      extra: {kind: check, default: false, label: Extra}
    tracker:
      title: First
      value: {kind: count}
      fields:
        rating: {kind: scale, min: 1, max: 5}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - chart: line
        trackers:
          - template: test/second
        period: month
      - {chart: line, field: rating, trackers: [{template: test/second}]}
      - {chart: bars, trackers: [{template: test/second}], only_if: "{{extra}}"}
    ---
    Counts.

    """#,
    "second": #"""
    ---
    unicord: 1
    type: template
    name: second
    title: Second
    version: 1
    pack: test
    of: tracker
    tracker:
      title: Second
      value: {kind: count}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: number}
    ---
    Counts.

    """#,
    "third": #"""
    ---
    unicord: 1
    type: template
    name: third
    title: Third
    version: 1
    pack: test
    of: tracker
    tracker:
      title: Third
      value: {kind: count}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: number}
      - {chart: line, trackers: [{template: test/third}]}
      - {chart: line, trackers: [{template: test/second@1}]}
      - {chart: bars, bucket: month, trackers: [{template: test/second}]}
    ---
    Counts.

    """#,
    "fourth": #"""
    ---
    unicord: 1
    type: template
    name: fourth
    title: Fourth
    version: 1
    pack: test
    of: tracker
    tracker:
      title: Fourth
      value: {kind: count}
      fields:
        rating: {kind: scale, min: 1, max: 5}
        load: {kind: quantity, unit: kg}
        reach: {kind: quantity, unit: m}
    examples:
      - "- 1"
      - "- 2"
    panels:
      - {chart: line, period: month, series: [value, {tracker: {template: test/second}, label: Second}]}
      - chart: bars
        series:
          - rating
          - tracker:
              template: test/second
            axis: right
      - {chart: line, series: [value, {tracker: {template: test/second}, field: rating}]}
      - {chart: line, series: [load, reach, {tracker: {template: test/second}}]}
      - {chart: line, series: [value, {tracker: {template: test/fourth}}]}
    ---
    Counts.

    """#,
  ]

  func pack(_ folders: Folders, _ names: [String]) throws -> FolderLibrary {
    let root = folders.root.appending(path: "templates")
    for name in names {
      try write(root.appending(path: "test/\(name).md"), try #require(Self.pack[name]))
    }
    return try TemplateUseTests().library(folders, templates: root)
  }

  /// A linked panel in block style is written with the new tracker first of its `trackers`; one
  /// whose field the linked tracker lacks is left out, and so is one its defaults switch off.
  @Test func writesABlockPanelAndChecksWhatItDraws() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, ["first", "second"])
    #expect(try await use(library, "test/second") == "second")
    try FileManager.default.removeItem(at: folders.data.appending(path: "dashboards"))
    #expect(try await use(library, "test/first", ["extra": "true"]) == "first")
    let text = try folders.text("dashboards/my-trackers.md")
    #expect(
      text.contains(
        "\n  - chart: line\n    trackers: [first, second]\n    period: month\n"
          + "  - {chart: bars, trackers: [first, second]}\n---\n"), "\(text)")
    #expect(!text.contains("rating"))

    // From the other side, the switch is settled by its default, which leaves its panel out.
    try FileManager.default.removeItem(at: folders.data.appending(path: "dashboards"))
    #expect(try await use(library, "test/second") == "second-2")
    let other = try folders.text("dashboards/my-trackers.md")
    #expect(
      other.contains(
        "\n  - {tracker: second-2, chart: number}\n  - chart: line\n"
          + "    trackers: [first, second-2]\n    period: month\n---\n"), "\(other)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  /// A link to its own template or with a version is left out, and a panel whose bucket is longer
  /// than the period of the dashboard it goes to is left out there and kept in a new one.
  @Test func leavesOutASelfLinkAVersionAndABucketTooLong() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, ["second", "third"])
    #expect(try await library.useTemplate("test/second", params: [:]) == "second")
    #expect(try await use(library, "test/third") == "third")
    let written = try panels(folders)
    #expect(
      written == [
        "{tracker: third, chart: number}",
        "{chart: bars, bucket: month, trackers: [third, second]}",
      ])
    try write(
      folders.data.appending(path: "dashboards/weekly.md"),
      "---\nunicord: 1\ntype: dashboard\nid: \"5d6e7f80-91a2-4b3c-8d4e-5f6071829304\"\n"
        + "name: weekly\nperiod: week\n---\n")
    #expect(
      try await library.useTemplate("test/third", params: [:], panels: .dashboard("weekly"))
        == "third-2")
    let weekly = try folders.text("dashboards/weekly.md")
    #expect(weekly.hasSuffix("period: week\npanels:\n  - {tracker: third-2, chart: number}\n---\n"))
  }

  /// A series' link is written as the tracker made from the template it names, in flow and block
  /// style, with the new tracker as the panel's; a series whose field its tracker lacks, scales
  /// its series cannot share and a link to its own template each leave their panel out.
  @Test func writesASeriesLinkAsTheTrackerMadeFromItsTemplate() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, ["second", "fourth"])
    #expect(try await library.useTemplate("test/second", params: [:]) == "second")
    #expect(try await use(library, "test/fourth") == "fourth")
    let text = try folders.text("dashboards/my-trackers.md")
    #expect(
      text.contains(
        "\npanels:\n"
          + "  - {tracker: fourth, chart: line, period: month, series: [value, {tracker: second, "
          + "label: Second}]}\n"
          + "  - tracker: fourth\n    chart: bars\n    series:\n      - rating\n"
          + "      - tracker: second\n        axis: right\n---\n"), "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
    let drawn = try #require(await library.dashboards().first { $0.name == "my-trackers" })
    #expect(
      drawn.panels.map { $0.series.map(\.tracker) } == [
        ["fourth", "second"], ["fourth", "second"],
      ])
    #expect(drawn.panels.allSatisfy { $0.problems.isEmpty && $0.drawn })
  }

  /// Using the template a series links, after the one whose panel holds the link, offers that
  /// panel drawing the newest tracker of each; using either alone offers neither.
  @Test func eitherSideOffersASeriesLink() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, ["second", "fourth"])
    #expect(try await use(library, "test/fourth") == "fourth")
    #expect(try panels(folders).isEmpty)
    #expect(try await use(library, "test/second") == "second")
    #expect(
      try panels(folders) == [
        "{tracker: second, chart: number}",
        "{tracker: fourth, chart: line, period: month, series: [value, {tracker: second, "
          + "label: Second}]}",
        "tracker: fourth",
      ])
    let text = try folders.text("dashboards/my-trackers.md")
    #expect(text.hasSuffix("      - tracker: second\n        axis: right\n---\n"), "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")

    let alone = try Folders()
    defer { alone.remove() }
    let other = try pack(alone, ["second", "fourth"])
    #expect(try await use(other, "test/second") == "second")
    #expect(try panels(alone) == ["{tracker: second, chart: number}"])
  }

  /// The newest tracker the folder keeps made from a template: the latest `created`, then the
  /// first by name, at any version; one archived by `true` or a date, kept on this Mac, sensitive
  /// or left out by the folder is passed over.
  @Test func resolvesToTheNewestTracker() throws {
    var serial = 0
    func tracker(_ name: String, _ created: String, _ more: String = "") -> [UInt8] {
      serial += 1
      let head =
        "---\nunicord: 1\ntype: tracker\nid: \"00000000-0000-4000-8000-0000000000\(10 + serial)\"\n"
      return Array(
        (head + "name: \(name)\ncreated: \(created)\ntemplate: test/second@2\n"
          + (more.contains("value:") ? "" : "value: {kind: check}\n") + more + "---\n").utf8)
    }
    var files = [
      "trackers/a.md": tracker("a", "2026-12-01"), "trackers/c.md": tracker("c", "2026-12-10"),
      "trackers/b.md": tracker("b", "2026-12-10"),
      "trackers/d.md": tracker("d", "2026-12-14", "archived: true\n"),
      "trackers/f.md": tracker("f", "2026-12-15", "archived: 2026-12-16\n"),
      "trackers/g.md": tracker("g", "2026-12-16", "sensitivity: sensitive\n"),
      "trackers/h.md": tracker("h", "2026-12-17", "sync: false\n"),
      "trackers/i.md": tracker("i", "2026-12-18", "title: [\n"),
      "local.nosync/trackers/k.md": tracker("k", "2026-12-19"),
      "trackers/c/2026-12.mac.md": tracker("e", "2026-12-20"),
    ]
    #expect(Links.newest(made: "test/second", in: FolderLoader.load(files)) == "b")
    files["trackers/j.md"] = tracker("j", "2026-12-11", "archived: false\n")
    #expect(Links.newest(made: "test/second", in: FolderLoader.load(files)) == "j")
    #expect(Links.newest(made: "test/first", in: FolderLoader.load(files)) == nil)
  }
}
