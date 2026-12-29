import Foundation
import KeelFixtures
import KeelSettings
import Testing
import UnicordFormat

@testable import UnicordStore

/// Reading the settings file (`spec/settings/README.md`, Reading a file): the cases of
/// `spec/settings/fixtures/settings-read.json`, and what a case cannot state about the file on disk.
@Suite struct SettingsReadTests {
  static let manifest = try? SpecFolder.enclosing().manifest(
    area: "settings", group: "settings-read")

  @Test func everyCaseReadsAsExpected() throws {
    let manifest = try #require(Self.manifest)
    try manifest.checkCases { item in
      let last = item["after"]?.string.map { SettingsRead.read(Array($0.utf8), after: nil) }
      let read = SettingsRead.read(try item.inputBytes(), after: last)
      let expected = item.expected
      guard Self.json(read.values) == expected?["values"] else {
        throw Mismatch.values("\(Self.json(read.values))")
      }
      let problems = JSONValue.array(
        read.problems.map { problem in
          var object: [String: JSONValue] = ["code": .string(problem.code)]
          object["part"] = problem.part.map(JSONValue.string)
          object["fix"] = problem.fix.map(JSONValue.string)
          return .object(object)
        })
      guard problems == expected?["problems"] else { throw Mismatch.problems("\(problems)") }
    }
  }

  @Test func theCatalogueCompiledInIsTheSpecs() throws {
    let catalogue = try #require(SettingsRead.catalogue)
    let folder = try SpecFolder.enclosing().path("settings/catalogue")
    let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    var keys: [String] = []
    for file in files where file.hasSuffix(".json") {
      let data = try Data(contentsOf: folder.appending(path: file))
      keys += try SettingsCatalogue(json: data).keys.map(\.name)
    }
    #expect(catalogue.keys.map(\.name).sorted() == keys.sorted())
  }

  @Test func theTemplateReadsWithoutAProblem() throws {
    let bytes = try SpecFolder.enclosing().bytes("settings/unicord.yaml")
    let read = SettingsRead.read(bytes, after: nil)
    #expect(read.problems.isEmpty)
    let catalogue = try #require(SettingsRead.catalogue)
    let global = read.values[.global] ?? [:]
    // Every key the template writes states its default, apart from those setup pins.
    let pinned = ["time.week_starts_on", "units.system", "units.energy"]
    for key in catalogue.keys where global[key.name] != nil && !pinned.contains(key.name) {
      #expect(global[key.name] == key.defaultValue, "\(key.name)")
    }
    #expect(global["time.day_starts_at"] == .text("04:00"))
  }

  @Test func readsTheFileAtTheFoldersRoot() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    #expect(SettingsRead.read(folder: folders.data, after: nil) == SettingsRead())
    try folders.write(SettingsRead.file, "reminders:\n  enabled: true\n")
    let good = SettingsRead.read(folder: folders.data, after: nil)
    #expect(good.values[.global]?["reminders.enabled"] == .boolean(true) && good.problems.isEmpty)

    // A file larger than the limit is refused whole, before it is read.
    let large = String(repeating: "# a comment line of settings\n", count: 10_000)
    try folders.write(SettingsRead.file, "reminders:\n  enabled: false\n" + large)
    let refused = SettingsRead.read(folder: folders.data, after: good)
    #expect(refused.values == good.values)
    #expect(refused.problems.map(\.code) == ["settings_file_invalid"])
    #expect(refused.problems.first?.severity == .error)

    // So is a folder in the file's place.
    try FileManager.default.removeItem(at: folders.data.appending(path: SettingsRead.file))
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: SettingsRead.file), withIntermediateDirectories: false)
    #expect(SettingsRead.read(folder: folders.data, after: good).values == good.values)
  }

  /// Every `settings_*` code of the format's registry has a case here, and every code a case
  /// expects is registered, so its severity and message are the registry's.
  @Test func everySettingsCodeHasACase() throws {
    let spec = try SpecFolder.enclosing()
    let registered = (try spec.json("format/diagnostics.json")["codes"]?.array ?? [])
      .compactMap { $0["code"]?.string }.filter { $0.hasPrefix("settings_") }
    let expected = try #require(Self.manifest).cases.flatMap { item in
      (item.expected?["problems"]?.array ?? []).compactMap { $0["code"]?.string }
    }
    #expect(!registered.isEmpty && Set(expected) == Set(registered))
    for code in registered { #expect(EntryProblem(code).message != code, "\(code)") }
  }

  /// The values as the cases write them: by scope, then by key.
  static func json(_ values: [SettingsRead.Scope: [String: SettingValue]]) -> JSONValue {
    var global: [String: JSONValue] = [:]
    var trackers: [String: JSONValue] = [:]
    var clients: [String: JSONValue] = [:]
    for (scope, keys) in values {
      let object = JSONValue.object(keys.mapValues(json))
      switch scope {
      case .global: global = keys.mapValues(json)
      case .tracker(let name): trackers[name] = object
      case .agent(let name): clients[name] = object
      }
    }
    var result: [String: JSONValue] = [:]
    if !global.isEmpty { result["global"] = .object(global) }
    if !trackers.isEmpty { result["trackers"] = .object(trackers) }
    if !clients.isEmpty { result["clients"] = .object(clients) }
    return .object(result)
  }

  static func json(_ value: SettingValue) -> JSONValue {
    switch value {
    case .boolean(let flag): .bool(flag)
    case .integer(let number): .integer(number)
    case .number(let number): .number(number)
    case .text(let text): .string(text)
    case .list(let items): .array(items.map(JSONValue.string))
    }
  }

  enum Mismatch: Error {
    case values(String)
    case problems(String)
  }
}
