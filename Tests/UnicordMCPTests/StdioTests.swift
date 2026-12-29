import Foundation
import KeelJSONSchema
import KeelMCP
import Testing
import UnicordService

@testable import UnicordMCP

// The server over its stdio loop, as a host drives it: initialize, the tool list, one call.
@Suite struct StdioTests {
  // Serves `lines` from a file to a file on a thread of its own, the way `unicord mcp` serves
  // standard input from the main thread, and returns each line written back.
  static func serve(_ lines: [String], operations: Operations) async throws -> [[String: JSON]] {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("unicord-mcp-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("in")
    let output = folder.appendingPathComponent("out")
    try Data(lines.map { $0 + "\n" }.joined().utf8).write(to: input)
    FileManager.default.createFile(atPath: output.path, contents: nil)
    let reading = try FileHandle(forReadingFrom: input)
    let writing = try FileHandle(forWritingTo: output)
    let (from, to) = (reading.fileDescriptor, writing.fileDescriptor)
    let outcome = await withCheckedContinuation {
      (done: CheckedContinuation<MCPStdio.Outcome?, Never>) in
      Thread {
        guard var server = try? Server.make(operations, version: "0.0.0-test") else {
          done.resume(returning: nil)
          return
        }
        done.resume(returning: MCPStdio.run(&server, input: from, output: to))
      }.start()
    }
    try reading.close()
    try writing.close()
    #expect(outcome == .endOfInput)
    return try String(decoding: Data(contentsOf: output), as: UTF8.self)
      .split(separator: "\n").map { line in
        guard case .object(let members) = try JSON(parsing: Array(line.utf8)) else {
          throw Unexpected("not an object: \(line)")
        }
        return members
      }
  }

  @Test func initializeListAndCall() async throws {
    let library = MemoryLibrary.sample()
    let answers = try await Self.serve(
      [
        #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#,
        #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#,
        #"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#,
        #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"entry_record","arguments":{"entries":[{"tracker":"water","line":"2 glass"}]}}}"#,
      ], operations: Operations(library: library))
    #expect(answers.count == 3)

    guard case .object(let initialized)? = answers.first?["result"] else {
      throw Unexpected("no initialize result")
    }
    #expect(initialized["protocolVersion"] == .string("2025-11-25"))
    #expect(
      initialized["serverInfo"]
        == .object([
          "name": .string("unicord"), "title": .string("Unicord"), "version": .string("0.0.0-test"),
        ]))

    guard case .object(let listed)? = answers[1]["result"],
      case .array(let tools)? = listed["tools"]
    else { throw Unexpected("no tool list") }
    let names = tools.compactMap { tool -> String? in
      guard case .object(let members) = tool, case .string(let name)? = members["name"] else {
        return nil
      }
      return name
    }
    #expect(names == ["tracker_list", "today", "entry_record", "template_list", "template_use"])

    guard case .object(let called)? = answers[2]["result"],
      case .object(let content)? = called["structuredContent"]
    else { throw Unexpected("no call result") }
    #expect(called["isError"] == .bool(false))
    #expect(content["ok"] == .bool(true))
    #expect(library.logged.map(\.line) == ["2 glass"])
  }

  @Test func argumentsOutsideTheSchemaAreAFault() async throws {
    let answers = try await Self.serve(
      [
        #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#,
        #"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"entry_record","arguments":{"entries":[]}}}"#,
        #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"template_use","arguments":{"template":"none@1"}}}"#,
      ], operations: Operations(library: MemoryLibrary.sample()))
    guard case .object(let fault)? = answers[1]["error"] else { throw Unexpected("no fault") }
    #expect(fault["code"] == .integer(-32602))
    guard case .object(let called)? = answers[2]["result"] else { throw Unexpected("no result") }
    #expect(called["isError"] == .bool(true))
  }

  // A folder that does not open still gets a server, which answers each call with why.
  @Test func anUnavailableFolderAnswersEveryCall() async throws {
    let answers = try await Self.serve(
      [
        #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#,
        #"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"today","arguments":{}}}"#,
      ], operations: Operations(unavailable: .dataFolderUnavailable("")))
    guard case .object(let called)? = answers[1]["result"],
      case .object(let content)? = called["structuredContent"],
      case .object(let error)? = content["error"]
    else { throw Unexpected("no call result") }
    #expect(called["isError"] == .bool(true))
    #expect(error["code"] == .string("data_folder_unavailable"))
    #expect(error["details"] == .object(["reason": .string("missing")]))
  }
}
