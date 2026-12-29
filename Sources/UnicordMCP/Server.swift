import Dispatch
import KeelJSONSchema
import KeelMCP
import Synchronization
import UnicordService

/// The stdio MCP server `unicord mcp` runs: the tools of the first build, each bound to one of
/// the operations the command line calls.
public enum Server {
  /// The protocol revisions served (`PLAN.md` §8.1), newest first.
  static let handshakeRevisions = ["2025-11-25", "2025-06-18"]
  static let statelessRevisions = ["2026-07-28"]

  /// Serves `operations` on standard input and output until the input ends, and returns the exit
  /// status `spec/mcp/cli.md` gives: 0 when the input ends, 70 when the server stops otherwise.
  public static func serve(_ operations: Operations, version: String) -> Int32 {
    guard var server = try? make(operations, version: version) else { return 70 }
    switch MCPStdio.run(&server) {
    case .endOfInput, .outputClosed: return 0
    case .readFailed, .writeFailed: return 70
    }
  }

  static func make(_ operations: Operations, version: String) throws(MCPToolError) -> MCPServer {
    let configuration = MCPServerConfiguration(
      name: "unicord", title: "Unicord", version: version,
      handshakeRevisions: handshakeRevisions, statelessRevisions: statelessRevisions,
      cacheMilliseconds: 300_000, cacheScope: "private")
    return try MCPServer(configuration, tools: tools(operations), pageSize: nil)
  }

  static func tools(_ operations: Operations) throws(MCPToolError) -> [MCPTool] {
    let none = object([:])
    let read = MCPToolAnnotations(
      readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false)
    let write = MCPToolAnnotations(
      readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false)
    let text: JSON = .object(["type": .string("string"), "minLength": .integer(1)])
    let entry = object(["tracker": text, "line": text], required: ["tracker", "line"])
    let entries: JSON = .object([
      "type": .string("array"), "minItems": .integer(1),
      "maxItems": .integer(Operations.maxEntries), "items": entry,
    ])
    let params: JSON = .object([
      "type": .string("object"), "additionalProperties": .object(["type": .string("string")]),
    ])
    return [
      try tool(
        "tracker_list", "List trackers",
        "Lists the person's trackers: each one's name, which entry_record takes, its title, kind, actions, today's value and goal state, and its schema: the value and each field with kind, unit, range and options, the timing, and example lines. A value that cannot be computed is left out, never shown as zero.",
        none, read
      ) { _ in await operations.trackerList().envelope },
      try tool(
        "today", "Show today",
        "Today's value and goal state of every tracker, the short read for how today stands. A value that cannot be computed is left out, never shown as zero.",
        none, read
      ) { _ in await operations.today().envelope },
      try tool(
        "entry_record", "Record entries",
        "Records entries under today's heading; each gets its own outcome, created or invalid with its error. tracker is a name from tracker_list. line is one entry without the leading \"- \": an optional time first (14:30, or 09:00..10:15 for a session), then the value (3, 250 mL, done; a bare number is in the tracker's unit, and a unit is written after one space as tracker_list spells it), fields as name=value (quote a value with spaces: place=\"two words\", dist=\"10 km\"), tags as #tag, and a note last after //. Example: 14:30 2 #home // first try. A line without a time has none. A line the tracker cannot read or count is refused with validation_failed and its diagnostics; a created entry echoes its value, unit and counted, the number in the tracker's unit. Repeating a call writes its entries again.",
        object(["entries": entries], required: ["entries"]), write
      ) { arguments in
        guard case .array(let items)? = arguments["entries"] else { return [:] }
        let inputs = items.compactMap { item -> EntryInput? in
          guard case .object(let members) = item, case .string(let tracker)? = members["tracker"],
            case .string(let line)? = members["line"]
          else { return nil }
          return EntryInput(tracker: tracker, line: line)
        }
        return await operations.entryRecord(inputs).envelope
      },
      try tool(
        "template_list", "List templates",
        "Lists the built-in templates, each with its id, pack, name, summary and parameters, each parameter with its kind, unit, default and options; optional: true when it may be left empty, and ask_if when it is asked only while a condition on an earlier parameter holds. A preset follows its template with preset_of and its own id, which template_use takes, its values as the defaults. Check it before designing a tracker with the person.",
        none, read
      ) { _ in await operations.templateList().envelope },
      try tool(
        "template_use", "Use a template",
        "Creates a tracker from a template id of template_list, with params by name; a parameter without a default must be given. Returns the new tracker's name, or hidden: true for a private tracker. Each call creates another tracker.",
        object(["template": text, "params": params], required: ["template"]), write
      ) { arguments in
        guard case .string(let template)? = arguments["template"] else { return [:] }
        var values: [String: String] = [:]
        if case .object(let given)? = arguments["params"] {
          for (name, value) in given { if case .string(let value) = value { values[name] = value } }
        }
        return await operations.templateUse(template, params: values).envelope
      },
    ]
  }

  // The envelope every tool returns, bundled from spec/mcp/tools.schema.json.
  static let envelope: JSON = {
    guard let schema = try? JSON(parsing: PackageResources.tools_schema_json),
      let bundled = try? JSONSchemaBundler(documents: ["tools.schema.json": schema]).bundle(
        "tools.schema.json#/$defs/envelope")
    else { return .object(["type": .string("object")]) }
    return bundled
  }()

  static func object(_ properties: [String: JSON], required: [String] = []) -> JSON {
    var schema: [String: JSON] = [
      "type": .string("object"), "properties": .object(properties),
      "additionalProperties": .bool(false),
    ]
    if !required.isEmpty { schema["required"] = .array(required.map(JSON.string)) }
    return .object(schema)
  }

  static func tool(
    _ name: String, _ title: String, _ description: String, _ input: JSON,
    _ annotations: MCPToolAnnotations,
    _ run: @escaping @Sendable ([String: JSON]) async -> [String: JSON]
  ) throws(MCPToolError) -> MCPTool {
    try MCPTool(
      name: name, title: title, description: description, inputSchema: input,
      outputSchema: envelope, annotations: annotations
    ) { call in
      let arguments = call.arguments
      let content = wait { await run(arguments) } ?? [:]
      return result(content)
    }
  }

  // The tool result for an envelope; an envelope that does not hold `ok: true` is an error.
  static func result(_ content: [String: JSON]) -> MCPToolResult {
    let failed = content["ok"] != .bool(true)
    if let answer = try? MCPToolResult(structuredContent: content, isError: failed) {
      return answer
    }
    // Only a number JSON cannot hold refuses a result, and the envelope then holds none.
    return result(AnswerError("internal_error").envelope)
  }

  // The tool handler runs on the stdio loop's thread, which is never one of the concurrency
  // pool's, so waiting there for the library's async answer cannot starve the pool.
  static func wait<Value: Sendable>(_ work: @escaping @Sendable () async -> Value) -> Value? {
    let slot = Slot<Value>()
    let done = DispatchSemaphore(value: 0)
    Task.detached {
      let value = await work()
      slot.value.withLock { $0 = value }
      done.signal()
    }
    done.wait()
    return slot.value.withLock { $0 }
  }
}

private final class Slot<Value: Sendable>: Sendable {
  let value = Mutex<Value?>(nil)
}

extension AnswerError {
  var envelope: [String: JSON] { ["ok": .bool(false), "error": json] }
}
