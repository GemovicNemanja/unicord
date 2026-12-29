import Foundation
import Synchronization
import Testing
import UnicordService

@testable import UnicordMCP
@testable import unicord

// Each command against a library in memory, opened for a disposable folder given with --data:
// what it prints with and without --json, and its exit status (spec/mcp/cli.md).
@Suite struct CLITests {
  // A disposable folder; no test lets the command line fall back to the home folder.
  static func folder() -> String {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("unicord-cli-\(UUID().uuidString)", isDirectory: true).path
  }

  final class Opened: Sendable {
    let folders = Mutex<[URL]>([])
  }

  // Runs a command line over `library`, and records the folder it opened.
  static func run(
    _ arguments: [String], library: any Library = MemoryLibrary.sample(), opened: Opened = Opened()
  ) async throws -> CLI.Run {
    let data = folder()
    guard let invocation = CLI.parse(["--data", data] + arguments) else {
      throw Unexpected("does not parse: \(arguments)")
    }
    let folder = CLI.folder(invocation.data, environment: [:], home: URL(fileURLWithPath: data))
    #expect(folder?.path == URL(fileURLWithPath: data).standardizedFileURL.path)
    return await CLI.run(invocation, folder: folder) { url in
      opened.folders.withLock { $0.append(url) }
      return library
    }
  }

  @Test func listPrintsTheToolsEnvelope() async throws {
    let library = MemoryLibrary.sample()
    let run = try await Self.run(["list", "--json"], library: library)
    #expect(run.status == 0)
    #expect(run.out == (await Operations(library: library).trackerList()).json + "\n")
    #expect(run.err.isEmpty)
    let text = try await Self.run(["list"])
    #expect(text.out.hasPrefix("water  Water · point · actions: glass\n"))
    #expect(!text.out.contains("journal"))
  }

  @Test func anEmptyFolderSaysSo() async throws {
    let empty = MemoryLibrary(folder: Self.folder(), trackers: [])
    #expect(try await Self.run(["list"], library: empty).out == "No trackers yet.\n")
    #expect(try await Self.run(["today"], library: empty).out == "No trackers yet.\n")
  }

  @Test func messagesSpeakToThePerson() {
    #expect(
      Text.forPerson("The data folder is not available. Tell the person to open Unicord.")
        == "The data folder is not available. Open Unicord.")
    #expect(
      Text.forPerson("Unicord could not write to the disk. Tell the person.")
        == "Unicord could not write to the disk.")
  }

  @Test func aRefusedLineSaysWhatToWrite() {
    let error = AnswerError(
      .validationFailed("x"), field: "/entries/0/line",
      diagnostics: [
        EntryDiagnostic(
          code: "value_unit_glued", message: "A space belongs between a number and its unit.",
          severity: .error, part: "250ml", fix: "250 mL")
      ])
    #expect(
      Text.refusal(error)
        == "Not written: A space belongs between a number and its unit. (250ml) Write 250 mL.\n")
  }

  @Test func todayShowsMissingAsADash() async throws {
    let library = MemoryLibrary.sample()
    let json = try await Self.run(["today", "--json"], library: library)
    #expect(json.out == (await Operations(library: library).today()).json + "\n")
    let text = try await Self.run(["today"])
    #expect(text.out.contains("water  3 glass · 8 glass a day: open · streak 4\n"))
    #expect(text.out.contains("stretch  — · Every day: open · streak 0\n"))
  }

  @Test func logWritesOneLine() async throws {
    let library = MemoryLibrary.sample()
    let opened = Opened()
    let run = try await Self.run(["log", "water", "2", "glass"], library: library, opened: opened)
    #expect(run.status == 0)
    #expect(run.out == "water 2026-01-01: 2 glass\n")
    #expect(library.logged.map(\.line) == ["2 glass"])
    #expect(opened.folders.withLock { $0.count } == 1)

    let quoted = try await Self.run(["--json", "log", "water 1 glass"], library: library)
    #expect(quoted.status == 0)
    #expect(quoted.out.contains(#""line":"1 glass","outcome":"created""#))
  }

  @Test func aRefusedEntryExitsWithTwo() async throws {
    let run = try await Self.run(["log", "journal", "hidden"])
    #expect(run.status == 2)
    #expect(run.out.isEmpty)
    #expect(run.err == "That name refers to nothing you can use.\n")
    let json = try await Self.run(["log", "--json", "nothing", "1"])
    #expect(json.status == 2)
    #expect(json.out.contains(#""outcome":"invalid""#))
  }

  @Test func templatesAndUse() async throws {
    let library = MemoryLibrary.sample()
    let list = try await Self.run(["templates", "--json"], library: library)
    #expect(list.out == (await Operations(library: library).templateList()).json + "\n")
    let text = try await Self.run(["templates"], library: library)
    #expect(
      text.out.contains("habits/water@1  Water · Glasses of water a day. · params: daily_goal=8\n"))

    let used = try await Self.run(["use", "habits/streak@1", "name=Read"], library: library)
    #expect(used.status == 0)
    #expect(used.out == "Created tracker daily-habit\n")

    let missing = try await Self.run(["use", "--json", "habits/streak@1"], library: library)
    #expect(missing.status == 1)
    #expect(missing.out.contains(#""code":"invalid_arguments""#))
    let said = try await Self.run(["use", "habits/streak@1"], library: library)
    #expect(said.err.hasSuffix(" The param is name.\n"))
  }

  @Test func aFolderThatDoesNotOpenExitsWithOne() async throws {
    let data = Self.folder()
    guard let invocation = CLI.parse(["list", "--json", "--data=\(data)"]) else {
      throw Unexpected("does not parse")
    }
    let run = await CLI.run(invocation, folder: URL(fileURLWithPath: data), open: openLibrary)
    #expect(run.status == 1)
    #expect(run.out.contains(#""code":"data_folder_unavailable""#))
  }

  @Test func theTemplatesAreTheBundlesInsideTheApp() {
    let helper = URL(fileURLWithPath: "/A/Unicord.app/Contents/Helpers/unicord")
    #expect(
      builtInTemplates(executable: helper, environment: [:])?.path
        == "/A/Unicord.app/Contents/Resources/Templates")
    let loose = URL(fileURLWithPath: "/A/bin/unicord")
    #expect(builtInTemplates(executable: loose, environment: [:]) == nil)
    #expect(
      builtInTemplates(executable: loose, environment: ["UNICORD_TEMPLATES": "/T"])?.path == "/T")
  }

  @Test func commandLinesThatDoNotParse() {
    let refused: [[String]] = [
      [], ["nothing"], ["list", "extra"], ["log", "water"], ["log"], ["use"], ["use", "t", "x"],
      ["list", "--unknown"], ["mcp", "--json"], ["--data"], ["--version", "list"],
      ["--data=", "list"], ["log", "water", " "], ["log", "water "],
    ]
    for arguments in refused { #expect(CLI.parse(arguments) == nil, "\(arguments)") }
    #expect(CLI.parse(["log", "a", "--", "--b"])?.command == .log(tracker: "a", line: "--b"))
    #expect(CLI.parse(["mcp", "--data", "/x"]) == CLI.Invocation(command: .mcp, data: "/x"))
  }

  @Test func theDataFolderResolves() {
    let home = URL(fileURLWithPath: Self.folder())
    let named = Self.folder()
    #expect(CLI.folder(nil, environment: ["UNICORD_DATA": named], home: home)?.path == named)
    #expect(
      CLI.folder(nil, environment: [:], home: home)?.path
        == home.appendingPathComponent("Unicord").path)
    // While UNICORD_LOCAL is set the home default is never tried (spec/store/local.md).
    let local = ["UNICORD_LOCAL": Self.folder()]
    #expect(CLI.folder(nil, environment: local, home: home) == nil)
    #expect(CLI.folder(named, environment: local, home: home)?.path == named)
  }

  @Test func versionComesFromTheXcconfig() async throws {
    let run = try await Self.run(["--version"])
    #expect(run.out.wholeMatch(of: /[0-9]+\.[0-9]+\.[0-9]+\n/) != nil)
    #expect(run.out == Version.marketing + "\n")
  }
}

extension CLITests {
  @Test func noFolderMeansMissing() async throws {
    guard let invocation = CLI.parse(["today", "--json"]) else { throw Unexpected("no parse") }
    let run = await CLI.run(invocation, folder: nil) { _ in MemoryLibrary.sample() }
    #expect(run.status == 1)
    #expect(run.out.contains(#""details":{"reason":"missing"}"#))
  }

  @Test func versionWithJSONIsOneDocument() async throws {
    let run = try await Self.run(["--version", "--json"])
    #expect(run.out == #"{"ok":true,"result":{"version":""# + Version.marketing + "\"}}\n")
  }
}

struct Unexpected: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}
