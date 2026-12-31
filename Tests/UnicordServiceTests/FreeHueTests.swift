import Foundation
import Testing
import UnicordFormat
import UnicordStore

@testable import UnicordService

/// The hue family a template's use writes (`PLAN.md` §9.1, Ten hue families): one no tracker on
/// the dashboard uses, else the template's own, with green and lime kept apart while there is a
/// choice, over a test pack written beside each data folder.
@Suite struct FreeHueTests {
  /// A tracker template named `name` whose tracker writes `color` (none for nil), with one panel.
  static func template(_ name: String, color: String?, params: String = "") -> String {
    "---\nunicord: 1\ntype: template\nname: \(name)\ntitle: \(name.capitalized)\n"
      + "summary: A count.\nicon: grid\nversion: 1\npack: hues\nof: tracker\n" + params
      + "tracker:\n  title: \(name.capitalized)\n  icon: grid\n"
      + (color.map { "  color: \($0)\n" } ?? "") + "  value: {kind: count}\n"
      + "panels:\n  - {chart: number, period: day}\n---\nOne line each time.\n"
  }

  static let templates: [String: String] = [
    "pack.md":
      "---\nunicord: 1\ntype: pack\ntitle: Hues\nsummary: For the tests.\nicon: grid\n---\n",
    "sky.md": template("sky", color: "sky"),
    "green.md": template("green", color: "green"),
    "old.md": template("old", color: "purple"),
    "bare.md": template("bare", color: nil),
    "painted.md": template(
      "painted", color: "\"{{hue}}\"",
      params: "params:\n  hue: {kind: choice, options: [sky, lime], default: sky, label: Hue}\n"),
  ]

  func library(_ folders: Folders) throws -> FolderLibrary {
    let root = folders.root.appending(path: "templates")
    for (file, text) in Self.templates {
      try write(root.appending(path: "hues/\(file)"), text)
    }
    return try TemplateUseTests().library(folders, templates: root)
  }

  func write(_ url: URL, _ text: String) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  /// A tracker named `name` in `colour`, written by hand.
  func tracker(_ folders: Folders, _ name: String, _ colour: String, archived: Bool = false)
    throws
  {
    try write(
      folders.data.appending(path: "trackers/\(name).md"),
      "---\nunicord: 1\ntype: tracker\nid: \"\(UUID().uuidString.lowercased())\"\nname: \(name)\n"
        + "title: \(name)\ncolor: \(colour)\n" + (archived ? "archived: true\n" : "")
        + "value: {kind: count}\n---\n")
  }

  /// A dashboard `home` with one panel for each of `trackers`.
  func dashboard(_ folders: Folders, _ trackers: [String]) throws {
    try write(
      folders.data.appending(path: "dashboards/home.md"),
      "---\nunicord: 1\ntype: dashboard\nid: \"\(UUID().uuidString.lowercased())\"\nname: home\n"
        + "title: Home\npanels:\n"
        + trackers.map { "  - {tracker: \($0), chart: number, period: day}\n" }.joined()
        + "---\n")
  }

  func colour(_ folders: Folders, _ slug: String) throws -> String? {
    FreeHue.written(in: try folders.text("trackers/\(slug).md"))
  }

  @Test func choosesTheTemplatesFamilyWhenFreeElseTheFirstFree() {
    #expect(FreeHue.chosen(own: "sky", used: ["blue", nil]) == .sky)
    #expect(FreeHue.chosen(own: "sky", used: ["sky", "blue"]) == .indigo)
    // A retired name reads as its family, beside the tracker and on the template.
    #expect(FreeHue.chosen(own: "purple", used: ["violet", "gray", "sky"]) == .indigo)
    #expect(FreeHue.chosen(own: "orange", used: []) == .fuchsia)
    #expect(FreeHue.chosen(own: nil, used: ["sky"]) == .blue)
  }

  @Test func fallsBackToTheTemplatesFamilyWhenEveryOneIsUsed() {
    #expect(FreeHue.chosen(own: "green", used: HueFamily.allCases.map(\.rawValue)) == .green)
    #expect(
      FreeHue.chosen(own: "purple", used: HueFamily.allCases.map(\.rawValue) + ["red"]) == .violet)
    #expect(FreeHue.chosen(own: nil, used: HueFamily.allCases.map(\.rawValue)) == nil)
  }

  @Test func keepsGreenAndLimeApartWhileThereIsAChoice() {
    let others = HueFamily.allCases.map(\.rawValue).filter {
      !["green", "lime", "cyan"].contains($0)
    }
    #expect(FreeHue.chosen(own: "green", used: ["lime"]) == .sky)
    #expect(FreeHue.chosen(own: "lime", used: ["green", "sky"]) == .blue)
    #expect(FreeHue.chosen(own: "yellow", used: ["green"]) == .sky)
    #expect(FreeHue.chosen(own: "green", used: others + ["lime"]) == .cyan)
    // With no other family free, the one left is taken.
    #expect(FreeHue.chosen(own: "green", used: others + ["lime", "cyan"]) == .green)
    #expect(FreeHue.chosen(own: "sky", used: others + ["green", "cyan"]) == .lime)
  }

  @Test func recoloursTheDefinitionsColourLine() {
    #expect(
      FreeHue.recoloured("title: A\ncolor: sky\nicon: x", to: .teal)
        == "title: A\ncolor: teal\nicon: x")
    #expect(
      FreeHue.recoloured("title: A\nicon: x\nvalue: {}", to: .teal)
        == "title: A\nicon: x\ncolor: teal\nvalue: {}")
    #expect(
      FreeHue.recoloured("title: A\nvalue: {}", to: .teal) == "title: A\ncolor: teal\nvalue: {}")
    #expect(FreeHue.written(in: "title: A\ncolor: \"lime\"\n") == "lime")
  }

  /// On a dashboard, only the trackers its panels name count; the template's own family is kept
  /// when they leave it free.
  @Test func aUseOnADashboardTakesAFamilyItsTrackersLeaveFree() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "sky")
    try tracker(folders, "b", "blue")
    try tracker(folders, "elsewhere", "indigo")
    try dashboard(folders, ["a", "b"])
    let library = try library(folders)
    let slug = try await library.useTemplate("hues/sky", params: [:], panels: .dashboard("home"))
    #expect(try colour(folders, slug) == "indigo")
    let next = try await library.useTemplate("hues/green", params: [:], panels: .dashboard("home"))
    #expect(try colour(folders, next) == "green")
    // A new dashboard holds only the new tracker, so the template's family is free.
    let own = try await library.useTemplate(
      "hues/sky", params: [:], panels: .create(title: "Other"))
    #expect(try colour(folders, own) == "sky")
  }

  /// With no dashboard, every tracker that is not archived counts.
  @Test func aUseWithoutADashboardAvoidsEveryTracker() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "sky")
    try tracker(folders, "b", "blue")
    try tracker(folders, "gone", "indigo", archived: true)
    let library = try library(folders)
    #expect(try colour(folders, try await library.useTemplate("hues/sky", params: [:])) == "indigo")
    // A retired name on the template is written as its family.
    #expect(try colour(folders, try await library.useTemplate("hues/old", params: [:])) == "violet")
  }

  @Test func aFullDashboardFallsBackToTheTemplatesFamily() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    for family in HueFamily.allCases.map(\.rawValue) { try tracker(folders, "t-\(family)", family) }
    let library = try library(folders)
    #expect(
      try colour(folders, try await library.useTemplate("hues/green", params: [:])) == "green")
    #expect(try colour(folders, try await library.useTemplate("hues/old", params: [:])) == "violet")
    // A template without a colour has none to fall back to.
    #expect(try colour(folders, try await library.useTemplate("hues/bare", params: [:])) == nil)
  }

  @Test func aUseKeepsGreenAndLimeApart() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "lime")
    let library = try library(folders)
    #expect(try colour(folders, try await library.useTemplate("hues/green", params: [:])) == "sky")
  }

  /// A tracker whose template writes no colour still takes a free family.
  @Test func aTemplateWithoutAColourTakesAFreeFamily() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "sky")
    let library = try library(folders)
    let slug = try await library.useTemplate("hues/bare", params: [:])
    #expect(try folders.text("trackers/\(slug).md").contains("\nicon: grid\ncolor: blue\n"))
  }

  /// A colour the person gives through a param is kept, taken or not; one left to its default is
  /// a starting point like any other.
  @Test func aColourThePersonSetIsKept() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "lime")
    let library = try library(folders)
    let given = try await library.useTemplate("hues/painted", params: ["hue": "lime"])
    #expect(try colour(folders, given) == "lime")
    let left = try await library.useTemplate("hues/painted", params: [:])
    #expect(try colour(folders, left) == "sky")
    let again = try await library.useTemplate("hues/painted", params: [:])
    #expect(try colour(folders, again) == "blue")
  }

  /// The family is written in the tracker file the use's one batch creates: no tracker already
  /// there changes, so undoing the batch removes the tracker with its colour.
  @Test func theFamilyIsWrittenInTheUsesBatchAlone() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try tracker(folders, "a", "sky")
    try dashboard(folders, ["a"])
    let before = try folders.text("trackers/a.md")
    let library = try library(folders)
    let slug = try await library.useTemplate("hues/sky", params: [:], panels: .dashboard("home"))
    #expect(try folders.text("trackers/a.md") == before)
    #expect(try colour(folders, slug) == "blue")
    let files = try FileManager.default.contentsOfDirectory(
      atPath: folders.data.appending(path: "trackers").path)
    #expect(files.sorted() == ["a.md", "\(slug).md"])
    #expect(try folders.text("dashboards/home.md").contains("{tracker: \(slug), chart: number"))
  }
}
