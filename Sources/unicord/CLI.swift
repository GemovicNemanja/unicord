import Foundation
import UnicordMCP
import UnicordService

/// The command line (`PLAN.md` §8.8): each command calls the operation its MCP tool calls, prints
/// its envelope with `--json`, and exits with the status `spec/mcp/cli.md` gives.
struct CLI {
  /// Opens the library over a data folder.
  typealias Opener = @Sendable (URL) throws(LibraryError) -> any Library

  static let usage = """
    usage: unicord [--data <folder>] [--json] <command>
      list                          the trackers, with their actions
      today                         today's value and goal of each tracker
      log <tracker> <line…>         append an entry line under today
      templates                     the built-in templates
      use <template> [name=value…]  create a tracker from a template
      mcp                           serve MCP on standard input and output
      --version                     print the version
    """

  enum Command: Equatable {
    case list, today, templates, mcp, version, help
    case log(tracker: String, line: String)
    case use(template: String, params: [String: String])
  }

  struct Invocation: Equatable {
    var command: Command
    var json = false
    var data: String?
  }

  /// What a run printed and its exit status.
  struct Run: Equatable {
    var status: Int32
    var out = ""
    var err = ""
  }

  /// Reads the command line, or returns nil when it does not parse.
  static func parse(_ arguments: [String]) -> Invocation? {
    var json = false
    var data: String?
    var words: [String] = []
    var rest = arguments[...]
    var version = false
    var help = false
    while let argument = rest.popFirst() {
      switch argument {
      case "--json": json = true
      case "--version": version = true
      case "--help", "-h": help = true
      case "--data":
        guard let folder = rest.popFirst(), !folder.isEmpty else { return nil }
        data = folder
      case "--":
        words += rest
        rest = []
      default:
        if argument.hasPrefix("--data=") {
          guard argument.count > "--data=".count else { return nil }
          data = String(argument.dropFirst("--data=".count))
        } else if argument.hasPrefix("--") {
          return nil
        } else {
          words.append(argument)
        }
      }
    }
    if help { return Invocation(command: .help, json: json, data: data) }
    if version {
      return words.isEmpty ? Invocation(command: .version, json: json, data: data) : nil
    }
    guard let name = words.first else { return nil }
    let operands = Array(words.dropFirst())
    let command: Command
    switch name {
    case "list" where operands.isEmpty: command = .list
    case "today" where operands.isEmpty: command = .today
    case "templates" where operands.isEmpty: command = .templates
    case "mcp" where operands.isEmpty && !json: command = .mcp
    case "log":
      // `log <tracker> <line…>`, or the whole line in one argument led by the tracker.
      let parts = operands.count == 1 ? Self.split(operands[0]) : operands
      let line = parts.dropFirst().joined(separator: " ")
      guard parts.count >= 2, line.contains(where: { !$0.isWhitespace }) else { return nil }
      command = .log(tracker: parts[0], line: line)
    case "use":
      guard let template = operands.first else { return nil }
      var params: [String: String] = [:]
      for pair in operands.dropFirst() {
        guard let equals = pair.firstIndex(of: "="), equals != pair.startIndex else { return nil }
        params[String(pair[..<equals])] = String(pair[pair.index(after: equals)...])
      }
      command = .use(template: template, params: params)
    default: return nil
    }
    return Invocation(command: command, json: json, data: data)
  }

  // The tracker and the line of a single-argument `log`.
  static func split(_ text: String) -> [String] {
    let trimmed = text.drop { $0 == " " }
    guard let space = trimmed.firstIndex(of: " ") else { return [String(trimmed)] }
    return [String(trimmed[..<space]), String(trimmed[space...].drop { $0 == " " })]
  }

  /// The data folder: `--data`, else `UNICORD_DATA`, else `Unicord` in the home folder, which
  /// is never tried while `UNICORD_LOCAL` is set: then nil, a missing folder
  /// (`spec/store/local.md`, Resolution).
  static func folder(_ given: String?, environment: [String: String], home: URL) -> URL? {
    if let given, !given.isEmpty { return URL(fileURLWithPath: given).standardizedFileURL }
    if let named = environment["UNICORD_DATA"], !named.isEmpty {
      return URL(fileURLWithPath: named).standardizedFileURL
    }
    guard environment["UNICORD_LOCAL"] == nil else { return nil }
    return home.appendingPathComponent("Unicord", isDirectory: true)
  }

  /// The operations over the folder, or over its failure when it does not open.
  static func operations(_ folder: URL?, open: Opener) -> Operations {
    guard let folder else { return Operations(unavailable: .dataFolderUnavailable("")) }
    do {
      return Operations(library: try open(folder))
    } catch {
      return Operations(unavailable: error)
    }
  }

  /// Runs every command but `mcp`, which `main` serves on its own thread.
  static func run(_ invocation: Invocation, folder: URL?, open: Opener) async -> Run {
    switch invocation.command {
    case .help: return Run(status: 0, err: usage + "\n")
    case .version:
      return finish(Operations.version(Version.marketing), json: invocation.json) { "\($0)\n" }
    case .mcp: return Run(status: 64, err: usage + "\n")
    default: break
    }
    let operations = Self.operations(folder, open: open)
    switch invocation.command {
    case .list:
      return finish(await operations.trackerList(), json: invocation.json) { trackers in
        trackers.isEmpty ? Text.none : trackers.map(Text.listRow).joined()
      }
    case .today:
      return finish(await operations.today(), json: invocation.json) { trackers in
        trackers.isEmpty ? Text.none : trackers.map(Text.todayRow).joined()
      }
    case .log(let tracker, let line):
      let answer = await operations.entryRecord([EntryInput(tracker: tracker, line: line)])
      let refused = answer.value?.compactMap(\.error) ?? []
      var run = finish(answer, json: invocation.json, attention: !refused.isEmpty) { outcomes in
        outcomes.compactMap(\.written).map(Text.logged).joined()
      }
      if !invocation.json { run.err += refused.map(Text.refusal).joined() }
      return run
    case .templates:
      return finish(await operations.templateList(), json: invocation.json) { templates in
        templates.map(Text.templateRow).joined()
      }
    case .use(let template, let params):
      return finish(
        await operations.templateUse(template, params: params), json: invocation.json
      ) { name in name.map { "Created tracker \($0)\n" } ?? "Created a sensitive tracker\n" }
    case .help, .version, .mcp:
      return Run(status: 64, err: usage + "\n")
    }
  }

  // The output and exit status of an answer (spec/mcp/cli.md, Exit status).
  static func finish<Value>(
    _ answer: Answer<Value>, json: Bool, attention: Bool = false, text: (Value) -> String
  ) -> Run {
    var run = Run(status: 0)
    if let error = answer.error {
      run.status = error.code == "internal_error" ? 70 : error.retryable ? 75 : 1
      if !json { run.err = Text.failure(error) }
    } else if attention {
      run.status = 2
    }
    if json {
      run.out = answer.json + "\n"
    } else if let value = answer.value {
      run.out = text(value)
    }
    return run
  }
}
