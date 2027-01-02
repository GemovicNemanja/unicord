import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// Using a built-in template (`spec/format/template.md`, Using a template; `registry.md`, Writers).
@Suite struct TemplateUseTests {
  func library(_ folders: Folders) throws -> FolderLibrary {
    try library(folders, templates: FolderLibraryTests.templates)
  }

  /// A library over the test pack, `DemoPack`, written beside the data folder.
  func demo(_ folders: Folders) throws -> FolderLibrary {
    try library(folders, templates: try DemoPack.write(under: folders.root))
  }

  func library(_ folders: Folders, templates: URL?) throws -> FolderLibrary {
    try FolderLibrary(
      data: folders.data, local: folders.local, templates: templates,
      zone: "Europe/Belgrade", clock: { FolderLibraryTests.now }, random: Seeded(),
      watch: FolderWatch.Source.manual().source)
  }

  func exists(_ folders: Folders, _ path: String) -> Bool {
    FileManager.default.fileExists(atPath: folders.data.appending(path: path).path)
  }

  func write(_ folders: Folders, _ path: String, _ text: String) throws {
    let url = folders.data.appending(path: path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  @Test func writesTheCollectionItsItemsAndTheRegistry() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try demo(folders)
    #expect(try await library.useTemplate("demo/reading@1", params: [:]) == "reading")
    let books = try folders.text("library/books.md")
    #expect(books.contains("\n---\nOne item per book, with its `length` in pages"))
    let item = try folders.text("library/books/example-book.md")
    #expect(item.hasPrefix("---\nunicord: 1\ntype: library\ncollection: books\nid: \""))
    #expect(
      item.hasSuffix(
        "\"\nname: example-book\ntitle: Example book\nauthor: A. Writer\nformat: print\n"
          + "length: \"320 page\"\n---\n"))
    #expect(
      try folders.text("registry.md")
        == "---\nunicord: 1\ntype: registry\nunits:\n  page: {dimension: count, label: page}\n---\n"
    )
    let snapshot = await library.snapshot()
    let codes = snapshot.problems.map(\.code)
    #expect(!codes.contains("link_unresolved") && !codes.contains("unit_unknown"), "\(codes)")

    // A second use reuses the collection, copies no item into it and adds no registry entry twice.
    try FileManager.default.removeItem(
      at: folders.data.appending(path: "library/books/example-book.md"))
    #expect(try await library.useTemplate("demo/reading@1", params: [:]) == "reading-2")
    #expect(!exists(folders, "library/books/example-book.md"))
    #expect(try folders.text("registry.md").components(separatedBy: "page:").count == 2)
  }

  @Test func mergesIntoARegistryAlreadyThere() async throws {
    for (written, expected) in [
      (
        "units:\n  glass: \"250 mL\"\n",
        "units:\n  glass: \"250 mL\"\n  page: {dimension: count, label: page}\n"
      ),
      (
        "units: {glass: \"250 mL\"}\n",
        "units: {glass: \"250 mL\", page: {dimension: count, label: page}}\n"
      ),
      (
        "option_sets:\n  sizes: [s, m]\n",
        "option_sets:\n  sizes: [s, m]\nunits:\n  page: {dimension: count, label: page}\n"
      ),
      (
        "units:\n  page: {dimension: count, label: page}\n",
        "units:\n  page: {dimension: count, label: page}\n"
      ),
    ] {
      let folders = try Folders()
      defer { folders.remove() }
      let head = "---\nunicord: 1\ntype: registry\n"
      try write(folders, "registry.md", head + written + "---\nShared units.\n")
      _ = try await demo(folders).useTemplate("demo/reading@1", params: [:])
      #expect(try folders.text("registry.md") == head + expected + "---\nShared units.\n")
    }
  }

  @Test func keepsAnExistingCollectionAsItIs() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let collection = """
      ---
      unicord: 1
      type: collection
      id: "0b3c6f0e-6b8a-4c55-9a51-3e0f4e8c2d11"
      name: vehicles
      title: My cars
      ---

      """
    try write(folders, "library/vehicles.md", collection)
    let library = try demo(folders)
    #expect(try await library.useTemplate("demo/fuel@1", params: ["currency": "EUR"]) == "fuel")
    #expect(try folders.text("library/vehicles.md") == collection)
    #expect(!exists(folders, "library/vehicles/first-vehicle.md"))
  }

  @Test func refusesParamsItCannotUse() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let builtIn = try library(folders)
    let demo = try demo(folders)
    let long = String(repeating: "a", count: 61)
    let refused: [(FolderLibrary, String, [String: String], String)] = [
      (builtIn, "health/water@4", ["nope": "1"], "nope"),
      (builtIn, "health/water@4", ["daily_goal": "2 kg"], "daily_goal"),
      (builtIn, "health/water@4", ["daily_goal": "2000 mL 3"], "daily_goal"),
      (builtIn, "health/water@4", ["daily_goal": "0"], "daily_goal"),
      (builtIn, "habits/daily-habit@7", [:], "name"),
      (
        builtIn, "habits/daily-habit@7",
        ["name": "Read", "repeats": "days_a_week", "days_per_week": "2.5"], "days_per_week"
      ),
      (
        builtIn, "habits/daily-habit@7",
        ["name": "Read", "repeats": "days_a_week", "days_per_week": "0"], "days_per_week"
      ),
      (
        builtIn, "habits/daily-habit@7",
        ["name": "Read", "repeats": "days_a_week", "days_per_week": "8"], "days_per_week"
      ),
      (builtIn, "health/exercise@4", ["weekly_goal": "long"], "weekly_goal"),
      (builtIn, "health/caffeine-and-alcohol@5", ["alcohol_limit": "1.5"], "alcohol_limit"),
      (builtIn, "habits/quit-or-cut-down@5", [:], "what"),
      (builtIn, "health/weight@5", ["unit": "stone"], "unit"),
      (builtIn, "health/medication@4", [:], "medicine"),
      (builtIn, "health/medication@4", ["medicine": long], "medicine"),
      (demo, "demo/fuel@1", [:], "currency"),
      (demo, "demo/fuel@1", ["currency": "EURO"], "currency"),
      (demo, "demo/fuel@1", ["currency": "EUR", "odometer_unit": "parsec"], "odometer_unit"),
      (demo, "demo/service@1", [:], "currency"),
      (demo, "demo/service@1", ["currency": "EUR", "every_distance": "10000"], "every_distance"),
      (demo, "demo/service@1", ["currency": "EUR", "reminder": "25:00"], "reminder"),
    ]
    for (library, template, params, param) in refused {
      await #expect(throws: LibraryError.invalidArguments(param), "\(template) \(params)") {
        try await library.useTemplate(template, params: params)
      }
    }
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.data.path).isEmpty)
  }

  @Test func takesQuantitiesWithTheirUnitAndItsOwnDefaults() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    #expect(
      try await library.useTemplate("health/water@4", params: ["daily_goal": "1500 mL"])
        == "water")
    #expect(try folders.text("trackers/water.md").contains("at_least: 1500}"))
    // A unit that converts is taken in the param's unit.
    #expect(
      try await library.useTemplate("health/water@4", params: ["daily_goal": "2 L"])
        == "water-2")
    #expect(try folders.text("trackers/water-2.md").contains("at_least: 2000}"))
    // A param given only a dimension keeps the quantity whole, its own default too.
    let demo = try demo(folders)
    #expect(try await demo.useTemplate("demo/service@1", params: ["currency": "EUR"]) == "service")
    #expect(try folders.text("trackers/service.md").contains("every: \"10000 km\""))
    #expect(
      try await demo.useTemplate(
        "demo/service@1", params: ["currency": "EUR", "every_distance": "8000 mi"])
        == "service-2")
    #expect(try folders.text("trackers/service-2.md").contains("every: \"8000 mi\""))
  }

  @Test func resolvesTheNewestVersionAndTitlesEachUse() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    #expect(try await library.useTemplate("health/water", params: [:]) == "water")
    #expect(try folders.text("trackers/water.md").contains("template: health/water@4\n"))
    #expect(try await library.useTemplate("health/water@4", params: [:]) == "water-2")
    let names = await library.snapshot().trackers.map { "\($0.slug)=\($0.name)" }.sorted()
    #expect(names == ["water-2=Water 2", "water=Water"])
    await #expect(throws: LibraryError.notFound("health/water@9")) {
      try await library.useTemplate("health/water@9", params: [:])
    }
  }

  @Test func treatsALogFolderOrAnotherFileAsATakenName() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    try write(folders, "trackers/water/2026-11.mac-old.md", "old\n")
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "trackers/water-2"), withIntermediateDirectories: true)
    try write(folders, "library/water-3.md", "---\nunicord: 1\ntype: collection\n---\n")
    let library = try library(folders)
    #expect(try await library.useTemplate("health/water@4", params: [:]) == "water-4")
    // No tracker is titled Water, so the title is kept.
    #expect(try folders.text("trackers/water-4.md").contains("\ntitle: Water\n"))
  }
}

extension TemplateUseTests {
  @Test func everyBuiltInTemplateUsesWithItsDefaults() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try library(folders)
    // A tracker template whose file does not read is left out of the list; none may be.
    let root = try #require(FolderLibraryTests.templates)
    let manager = FileManager.default
    var trackerFiles: [String] = []
    for pack in try manager.contentsOfDirectory(atPath: root.path) {
      for file in (try? manager.contentsOfDirectory(atPath: root.appending(path: pack).path)) ?? []
      where file.hasSuffix(".md") && file != "pack.md" {
        let text = try String(contentsOf: root.appending(path: "\(pack)/\(file)"), encoding: .utf8)
        if text.contains("\nof: tracker\n") { trackerFiles.append("\(pack)/\(file.dropLast(3))") }
      }
    }
    let listed = await library.templates()
    #expect(
      listed.filter { $0.presetOf == nil }.map { String($0.id.prefix { $0 != "@" }) }.sorted()
        == trackerFiles.sorted(), "\(listed.map(\.id))")
    // Each is used with its defaults, with every switch turned the other way and every optional
    // param given, and with each option of each choice with every switch turned; each preset
    // with its own values, and with every switch turned from them. A preset's choices take the
    // same options as its template's, so their variants are its template's.
    for template in listed {
      let needed = template.params.filter { $0.defaultValue == nil && !$0.optional }
      let base = Dictionary(uniqueKeysWithValues: needed.map { ($0.name, "EUR") })
      var variants = [base]
      var turned = base
      for param in template.params {
        if param.kind == "check" {
          turned[param.name] = param.defaultValue == "true" ? "false" : "true"
        }
        if param.optional { turned[param.name] = Self.sample(param) }
      }
      variants.append(turned)
      for param in template.params where param.kind == "choice" && template.presetOf == nil {
        for option in param.options {
          variants.append(base.merging([param.name: option]) { $1 })
          variants.append(turned.merging([param.name: option]) { $1 })
        }
      }
      for params in variants {
        do {
          _ = try await library.useTemplate(template.id, params: params)
        } catch .invalidArguments(let name) where turned[name] == "70" {
          // A quantity given only a dimension needs its unit: a currency's is a code.
          _ = try await library.useTemplate(
            template.id, params: params.merging([name: "8 EUR"]) { $1 })
        }
      }
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map { "\($0.path) \($0.code)" })")
    // No switch or reference is left in what was written.
    for file in try FileManager.default.contentsOfDirectory(
      atPath: folders.data.appending(path: "trackers").path) where file.hasSuffix(".md")
    {
      let text = try folders.text("trackers/\(file)")
      #expect(!text.contains("only_if") && !text.contains("{{"), "\(file)")
    }
  }

  /// A value an optional param of the built-ins takes.
  static func sample(_ param: TemplateSummary.Param) -> String {
    switch param.kind {
    case "quantity": "70"
    case "count": "3"
    case "date": "2026-12-01"
    case "time": "07:30"
    default: "something"
    }
  }
}

extension TemplateUseTests {
  @Test func takesAGoalInTheTrackersOwnUnitAndCountsInIt() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try demo(folders)
    let slug = try await library.useTemplate("demo/glasses@1", params: ["daily_goal": "8 glass"])
    #expect(try folders.text("trackers/\(slug).md").contains("at_least: 2000}"))
    _ = try await library.log(tracker: slug, line: "07:48 1 glass")
    _ = try await library.log(tracker: slug, line: "12:30 500 mL")
    let tracker = try #require(await library.snapshot().trackers.first { $0.slug == slug })
    #expect(tracker.today == TodayValue(text: "750 mL", number: 750, unit: "mL"))
    #expect(tracker.goal?.state == .open && tracker.goal?.remaining?.text == "1250 mL")
    await #expect(throws: LibraryError.invalidArguments("daily_goal")) {
      try await library.useTemplate("demo/glasses@1", params: ["daily_goal": "8 cup"])
    }
  }
}

extension TemplateUseTests {
  /// A choice param's `writes` on use (`spec/format/template.md`, Params), over the case
  /// `choice-writes-its-text` of `spec/format/fixtures/templates.json`: the option is given and
  /// compared, and its text is written.
  @Test(arguments: [
    ([:], "mg/dL", false), (["unit": "mg_dl"], "mg/dL", false),
    (["unit": "mmol_l"], "mmol/L", true),
  ])
  func aChoiceWritesTheTextItNames(
    _ params: [String: String], _ unit: String, _ precise: Bool
  ) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateLinkTests().library(folders, case: "choice-writes-its-text")
    let slug = try await library.useTemplate("custom/level", params: params)
    let text = try folders.text("trackers/\(slug).md")
    #expect(text.contains("unit: \"\(unit)\"") && text.contains("help: \"In \(unit).\""), "\(text)")
    #expect(!text.contains("mg_dl") && !text.contains("mmol_l") && !text.contains("{{"), "\(text)")
    #expect(text.contains("display: {precision: 1}") == precise, "\(text)")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func aChoiceIsGivenItsOptionAndShowsItsText() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateLinkTests().library(folders, case: "choice-writes-its-text")
    await #expect(throws: LibraryError.invalidArguments("unit")) {
      try await library.useTemplate("custom/level", params: ["unit": "mg/dL"])
    }
    let summary = try #require(await library.templates().first { $0.id == "custom/level@1" })
    let unit = try #require(summary.params.first { $0.name == "unit" })
    #expect(unit.options == ["mg_dl", "mmol_l"] && unit.defaultValue == "mg_dl")
    #expect(unit.optionLabels == ["mg/dL", "mmol/L"])
  }
}
