import Testing

@testable import UnicordFormat

// What the cross-file fixtures leave unstated: a folder read from its bytes, the units stage 7
// leaves out, where its diagnostics stand and the fixes they offer.
@Suite struct FolderLoaderTests {
  static let ids = (1...9).map { "\"00000000-0000-4000-8000-00000000000\($0)\"" }

  static func file(_ type: String, _ id: Int, _ name: String, _ keys: String = "") -> [UInt8] {
    Array("---\nunicord: 1\ntype: \(type)\nid: \(ids[id - 1])\nname: \(name)\n\(keys)---\n".utf8)
  }

  static func text(_ bytes: [UInt8], _ span: Range<Int>) -> String {
    String(decoding: bytes[span], as: UTF8.self)
  }

  static func codes(_ file: LoadedFile?) -> [String] {
    (file?.diagnostics ?? []).map { "\($0.code.rawValue) \($0.pointer ?? "-")" }
  }

  @Test func registryOptionSetsReachEveryDefinition() {
    let folder = FolderLoader.load([
      "registry.md": Array(
        "---\nunicord: 1\ntype: registry\noption_sets:\n  levels: [low, high]\n---\n".utf8),
      "trackers/alpha.md": Self.file(
        "tracker", 1, "alpha", "fields:\n  level:\n    kind: choice\n    options: $levels\n"),
      "README.md": Array("Notes.\n".utf8),
      "reviews/one.md": Array("Notes.\n".utf8),
    ])
    #expect(folder.files.map(\.path) == ["registry.md", "trackers/alpha.md"])
    #expect(folder.files.allSatisfy { $0.diagnostics.isEmpty && $0.status == .kept })
  }

  // A fix rewrites the text inside a quoted scalar, so the file keeps its quoting.
  @Test func formerNameFixKeepsTheQuotes() throws {
    let dashboard = Self.file(
      "dashboard", 2, "today", "panels:\n  - tracker: \"old-alpha\"\n  - tracker: first\n")
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file(
        "tracker", 1, "alpha",
        "former_names: [old-alpha]\naliases: [first]\nvalue:\n  kind: count\n"),
      "dashboards/today.md": dashboard,
    ])
    let today = try #require(folder["dashboards/today.md"])
    #expect(
      Self.codes(today) == [
        "link_via_former_name /panels/0/tracker", "link_via_alias /panels/1/tracker",
      ])
    let former = try #require(today.diagnostics.first?.fix)
    #expect(former.safety == .safe && former.edits.map(\.text) == ["alpha"])
    #expect(Self.text(dashboard, try #require(former.edits.first?.span)) == "old-alpha")
    #expect(today.diagnostics.first?.line == 7)
    let alias = try #require(today.diagnostics.last?.fix)
    #expect(Self.text(dashboard, try #require(alias.edits.first?.span)) == "first")
    #expect(today.status == .kept && today.frontmatter?["panels"]?.items?.count == 2)
  }

  // A problem of the whole file stands at its first line, at no member, and leaves it out.
  @Test func basenameCollisionStandsAtTheFirstLine() throws {
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", "value:\n  kind: count\n"),
      "dashboards/alpha.md": Self.file("dashboard", 2, "alpha"),
    ])
    let tracker = try #require(folder["trackers/alpha.md"])
    #expect(tracker.diagnostics.map(\.code) == [.basenameCollision])
    #expect(tracker.diagnostics.first?.pointer == nil && tracker.diagnostics.first?.span == 0..<3)
    #expect(tracker.status == .leftOut && tracker.frontmatter == nil)
    #expect(folder["dashboards/alpha.md"]?.status == .kept)
  }

  @Test func oneIDTwiceLeavesBothOut() {
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", "value:\n  kind: count\n"),
      "trackers/beta.md": Self.file("tracker", 1, "beta", "value:\n  kind: count\n"),
    ])
    #expect(folder.files.allSatisfy { $0.status == .leftOut })
    #expect(folder.files.map(Self.codes) == [["identity_conflict /id"], ["identity_conflict /id"]])
  }

  // A former name stage 4 left out keeps its place, so a later entry's pointer is its own.
  @Test func formerNamePointersAreThePathsAsWritten() throws {
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file(
        "tracker", 1, "alpha", "former_names: [Bad, gamma, older]\nvalue:\n  kind: count\n"),
      "trackers/beta.md": Self.file(
        "tracker", 2, "beta", "former_names: [gamma]\nvalue:\n  kind: count\n"),
    ])
    #expect(
      Self.codes(folder["trackers/alpha.md"]) == [
        "name_invalid /former_names/0", "name_conflict /former_names/1",
      ])
    #expect(Self.codes(folder["trackers/beta.md"]) == ["name_conflict /former_names/0"])
    let kept = folder["trackers/alpha.md"]?.frontmatter?["former_names"]?.items?.map(\.string)
    #expect(kept == ["older"])
  }

  @Test func logInAFolderOfAnOldName() throws {
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file(
        "tracker", 1, "alpha", "former_names: [old-alpha]\nvalue:\n  kind: count\n"),
      "trackers/old-alpha/2026-12.mac-7f3a.md": Array(
        "---\nunicord: 1\ntype: log\ntracker: \(Self.ids[0])\n---\n".utf8),
    ])
    let log = try #require(folder["trackers/old-alpha/2026-12.mac-7f3a.md"])
    #expect(log.diagnostics.map(\.code) == [.logFolderStale])
    #expect(log.diagnostics.first?.pointer == nil && log.diagnostics.first?.severity == .info)
    #expect(log.status == .kept)
  }

  @Test func itemChecksLeaveOutOnlyTheirKeys() throws {
    let folder = FolderLoader.load([
      "library/things.md": Self.file(
        "collection", 1, "things",
        "fields:\n  maker:\n    kind: text\n  origin:\n    kind: link\n    to: [places]\n"),
      "library/places.md": Self.file("collection", 2, "places"),
      "library/places/home.md": Self.file(
        "library", 3, "home", "collection: places\naliases: [base]\n"),
      "library/places/first.md": Self.file(
        "library", 4, "first",
        "collection: things\nmakr: A\nshade: red\norigin: base\nparent: second\nunits:\n  box: \"2 count\"\n"
      ),
      "library/things/second.md": Self.file(
        "library", 5, "second", "collection: things\nparent: first\n"),
    ])
    let first = try #require(folder["library/places/first.md"])
    #expect(
      Self.codes(first) == [
        "item_collection_mismatch /collection", "field_unknown /makr",
        "item_field_undeclared /shade", "item_units_not_allowed /units", "link_via_alias /origin",
        "parent_cycle /parent",
      ])
    #expect(
      first.diagnostics.first { $0.code == .fieldUnknown }?.fix?.edits.map(\.text) == ["maker"])
    let kept = try #require(first.frontmatter)
    #expect(kept["makr"] == nil && kept["shade"] == nil && kept["units"] == nil)
    #expect(kept["parent"] == nil && kept["origin"]?.string == "base")
    #expect(first.status == .kept)
    #expect(Self.codes(folder["library/things/second.md"]) == ["parent_cycle /parent"])
  }

  @Test func itemOfNoCollectionIsLeftOut() {
    let folder = FolderLoader.load([
      "library/gadgets/odd.md": Self.file("library", 1, "odd", "collection: gadgets\n")
    ])
    #expect(Self.codes(folder["library/gadgets/odd.md"]) == ["link_unresolved /collection"])
    #expect(folder["library/gadgets/odd.md"]?.status == .leftOut)
  }

  @Test func linkTargetsAtEveryLevel() throws {
    let tracker = """
      fields:
        a:
          kind: link
          to: [places, "tracker:beta", entry, "entry:old-beta", nowhere]
        b:
          kind: list
          of:
            kind: link
            to: beta
      children:
        sets:
          fields:
            c:
              kind: link
              to: tracker
      value:
        kind: count

      """
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", tracker),
      "trackers/beta.md": Self.file(
        "tracker", 2, "beta", "former_names: [old-beta]\nvalue:\n  kind: count\n"),
      "library/places.md": Self.file("collection", 3, "places"),
    ])
    let alpha = try #require(folder["trackers/alpha.md"])
    #expect(
      Self.codes(alpha) == [
        "link_via_former_name /fields/a/to/3", "link_unresolved /fields/a/to/4",
        "link_target_wrong /fields/b/of/to",
      ])
    #expect(alpha.diagnostics.first?.fix?.edits.map(\.text) == ["entry:beta"])
    let kept = try #require(alpha.frontmatter)
    #expect(kept["fields"]?["a"] == nil && kept["fields"]?["b"] == nil)
    #expect(kept["children"]?["sets"]?["fields"]?["c"] != nil)
  }

  @Test func panelPathUnderAFormerName() throws {
    let tracker = """
      value:
        kind: count
      fields:
        size:
          kind: count
          former_names: [bulk]
      children:
        sets:
          former_names: [rounds]
          fields:
            reps:
              kind: count

      """
    let dashboard = Self.file(
      "dashboard", 2, "today",
      "panels:\n  - tracker: alpha\n    field: bulk\n  - tracker: alpha\n    field: rounds.reps\n  - tracker: alpha\n    field: size\n"
    )
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", tracker),
      "dashboards/today.md": dashboard,
    ])
    let today = try #require(folder["dashboards/today.md"])
    #expect(
      Self.codes(today) == [
        "path_via_former_name /panels/0/field", "path_via_former_name /panels/1/field",
      ])
    #expect(today.diagnostics.map { $0.fix?.edits.first?.text } == ["size", "sets.reps"])
  }

  // A series reads its own tracker, else the panel's: each tracker resolves, a former name with
  // its fix, and each path is checked against the tracker it reads.
  @Test func seriesResolveTheirTrackersAndPaths() throws {
    let alpha =
      "value:\n  kind: count\nfields:\n  size:\n    kind: count\n    former_names: [bulk]\n"
    let beta =
      "former_names: [old-beta]\nvalue:\n  kind: count\nfields:\n  load:\n    kind: count\n    former_names: [weight]\n"
    let panels = """
      panels:
        - tracker: alpha
          series: [bulk, {tracker: old-beta, field: weight}, {tracker: beta, stat: max}]
        - series: [{tracker: alpha}, {tracker: beta}]
          field: weight
        - tracker: alpha
          series: [size, {tracker: gone}]

      """
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", alpha),
      "trackers/beta.md": Self.file("tracker", 3, "beta", beta),
      "dashboards/today.md": Self.file("dashboard", 2, "today", panels),
    ])
    let today = try #require(folder["dashboards/today.md"])
    #expect(
      Self.codes(today) == [
        "link_via_former_name /panels/0/series/1/tracker",
        "path_via_former_name /panels/0/series/0", "path_via_former_name /panels/0/series/1/field",
        "path_via_former_name /panels/1/field", "link_unresolved /panels/2/series/1/tracker",
      ])
    #expect(
      today.diagnostics.map { $0.fix?.edits.first?.text } == ["beta", "size", "load", "load", nil])
    #expect(today.frontmatter?["panels"]?.items?.count == 2)
  }

  // Dashboards sort before trackers, yet a panel reads a tracker's fields only once the tracker's
  // link targets are checked.
  @Test func panelReadsFieldsAfterTheirLinkTargets() {
    let tracker =
      "value:\n  kind: count\nfields:\n  place:\n    kind: link\n    to: nowhere\n    former_names: [spot]\n"
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file("tracker", 1, "alpha", tracker),
      "dashboards/today.md": Self.file(
        "dashboard", 2, "today", "panels:\n  - tracker: alpha\n    field: spot\n"),
    ])
    #expect(Self.codes(folder["trackers/alpha.md"]) == ["link_unresolved /fields/place/to"])
    #expect(Self.codes(folder["dashboards/today.md"]).isEmpty)
  }

  // Every item resolves its references and walks its parents once, so a chain thousands deep,
  // ending in a loop of two, reads in linear time.
  @Test(.timeLimit(.minutes(1))) func deepParentChainReadsInLinearTime() {
    let count = 5_000
    var files: [String: [UInt8]] = ["library/things.md": Self.file("collection", 1, "things")]
    for number in 1...count {
      let digits = String(number + 1)
      let id =
        "00000000-0000-4000-8000-" + String(repeating: "0", count: 12 - digits.count) + digits
      let parent = number < count ? number + 1 : count - 1
      files["library/things/i\(number).md"] = Array(
        "---\nunicord: 1\ntype: library\nid: \"\(id)\"\nname: i\(number)\ncollection: things\nparent: i\(parent)\n---\n"
          .utf8)
    }
    let folder = FolderLoader.load(files)
    #expect(folder.files.count == count + 1)
    let reported = folder.files.filter { !$0.diagnostics.isEmpty }
    #expect(reported.map(\.path) == ["library/things/i4999.md", "library/things/i5000.md"])
    #expect(reported.allSatisfy { Self.codes($0) == ["parent_cycle /parent"] })
  }

  @Test(arguments: [
    ("devices/mac-7f3a.md", "mac-7f3a", false), ("devices/mac-7f3a.md", "mac-0b1c", true),
    ("devices/notes.md", "mac-7f3a", true),
  ])
  func deviceFileNamesItsDevice(_ path: String, _ device: String, _ mismatch: Bool) {
    let text =
      "---\nunicord: 1\ntype: device\ndevice: \(device)\nwrites_format: 1\ncreated: 2026-12-14T09:12:03.120Z\n---\n"
    let folder = FolderLoader.load([path: Array(text.utf8)])
    #expect(Self.codes(folder[path]) == (mismatch ? ["device_file_mismatch /device"] : []))
  }

  @Test func referenceOfTwoFilesIsAmbiguous() {
    let folder = FolderLoader.load([
      "trackers/alpha.md": Self.file(
        "tracker", 1, "alpha", "aliases: [shared]\nvalue:\n  kind: count\n"),
      "trackers/beta.md": Self.file(
        "tracker", 2, "beta", "aliases: [shared]\nvalue:\n  kind: count\n"),
      "dashboards/today.md": Self.file("dashboard", 3, "today", "panels:\n  - tracker: shared\n"),
    ])
    #expect(Self.codes(folder["dashboards/today.md"]) == ["link_ambiguous /panels/0/tracker"])
    #expect(folder["dashboards/today.md"]?.frontmatter?["panels"]?.items?.isEmpty == true)
  }
}
