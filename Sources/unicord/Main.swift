import Foundation
import Synchronization
import UnicordMCP
import UnicordService

@main
enum Main {
  static func main() {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard let invocation = CLI.parse(arguments) else {
      FileHandle.standardError.write(Data((CLI.usage + "\n").utf8))
      exit(64)
    }
    let folder = CLI.folder(
      invocation.data, environment: ProcessInfo.processInfo.environment,
      home: FileManager.default.homeDirectoryForCurrentUser)
    if invocation.command == .mcp {
      // A folder that does not open still gets a server, which answers every call with why.
      exit(Server.serve(CLI.operations(folder, open: openLibrary), version: Version.marketing))
    }
    let done = DispatchSemaphore(value: 0)
    let slot = Slot()
    Task.detached {
      slot.store(await CLI.run(invocation, folder: folder, open: openLibrary))
      done.signal()
    }
    done.wait()
    let run = slot.load()
    FileHandle.standardOutput.write(Data(run.out.utf8))
    FileHandle.standardError.write(Data(run.err.utf8))
    exit(run.status)
  }
}

// The run the async task hands back to the main thread.
private final class Slot: Sendable {
  private let run = Mutex(CLI.Run(status: 70))

  func store(_ value: CLI.Run) { run.withLock { $0 = value } }
  func load() -> CLI.Run { run.withLock { $0 } }
}
