import Foundation
import KeelFiles
import UnicordFormat

/// Why a store operation changed nothing.
public enum StoreError: Error, Sendable, Equatable {
  /// Another process held the lock past the wait.
  case folderBusy
  /// The file changed between the read and the replace, twice.
  case overtaken(String)
  /// A file the write creates already exists.
  case exists(String)
  /// The new bytes would add an error the file did not have; the codes it would add.
  case invalid(String, [String])
  /// The data folder or the local folder is missing or cannot be read.
  case unavailable(String)
  /// This Mac has no device identity and the folder was written by a device, or its slug is
  /// another device's (`spec/store/local.md`, Device identity).
  case deviceUnknown
  /// A system call failed.
  case storage(String)
}

/// The managed write (`spec/store/write.md`): every change to a data file takes the lock, reads
/// the target, transforms it, validates the result and replaces the file atomically through
/// `KeelFiles`, the replace refusing when the bytes changed since the read. The journal, its
/// recovery and the index are not part of this writer.
public struct ManagedWrite: Sendable {
  public let data: URL
  public let local: URL
  let writer: AtomicWriter

  public init(data: URL, local: URL) throws(StoreError) {
    // A data folder reached through a link, as a linked `~/Unicord`, is written where it lives;
    // links inside the folder stay refused by `KeelFiles`.
    self.data = data.resolvingSymlinksInPath()
    self.local = local.resolvingSymlinksInPath()
    do {
      writer = try AtomicWriter(temporarySuffix: Self.temporarySuffix)
    } catch {
      throw .storage("\(error)")
    }
  }

  /// The end of the name of every temporary file the writer leaves while it writes.
  public static let temporarySuffix = ".unicord-write"

  /// Runs `body` while holding `locks/folder.lock` of the local folder, waiting at most `wait`
  /// for another holder (`write.md`, The lock).
  @discardableResult
  public func locked<T>(
    wait: Duration = .seconds(5), _ body: () throws(StoreError) -> T
  ) throws(StoreError) -> T {
    let folder = local.appending(path: "locks", directoryHint: .isDirectory)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    } catch {
      throw .unavailable(local.path)
    }
    // state: folder lock
    let file = folder.appending(path: "folder.lock")
    let deadline = ContinuousClock.now + wait
    while true {
      let held: FileLock?
      do {
        held = try FileLock.attempt(at: file)
      } catch {
        throw .storage("\(error)")
      }
      if let held {
        defer { held.release() }
        return try body()
      }
      guard ContinuousClock.now < deadline else { throw .folderBusy }
      usleep(20_000)
    }
  }

  /// Reads a file of the data folder, nil when nothing is there.
  public func read(_ path: String) throws(StoreError) -> [UInt8]? {
    try read(path, in: data)
  }

  /// Replaces `path` with what `change` makes of its bytes (nil when the file does not exist),
  /// once the result validates; call it inside `locked`. A write overtaken by another writer
  /// between the read and the replace starts again once, then fails (`write.md`, The retry rule).
  /// Returns the bytes written.
  @discardableResult
  public func replace(
    _ path: String, _ change: ([UInt8]?) throws(StoreError) -> [UInt8]
  ) throws(StoreError) -> [UInt8] {
    for _ in 0..<2 {
      let current = try read(path)
      let next = try change(current)
      try Self.validate(next, replacing: current, at: path)
      do {
        let target = try FileTarget(root: data, path: path)
        try writer.write(next, to: target, expecting: current.map { .holding($0) } ?? .absent)
        return next
      } catch {
        switch error {
        // Another writer changed or created the file since the read: read it again.
        case .conflict, .exists: continue
        case .rootUnavailable: throw .unavailable(data.path)
        // The path that was refused, never the system's error text (`spec/mcp`, storage_failed).
        default: throw .storage(path)
        }
      }
    }
    throw .overtaken(path)
  }

  /// Creates `path` with `bytes`, refusing when anything is there.
  public func create(_ path: String, _ bytes: [UInt8]) throws(StoreError) {
    try replace(path) { (current) throws(StoreError) -> [UInt8] in
      guard current == nil else { throw .exists(path) }
      return bytes
    }
  }

  /// Fails when the new bytes hold an error code the old ones did not: the file's own checks
  /// through the schema bind, and for a log its entry lines.
  static func validate(_ next: [UInt8], replacing current: [UInt8]?, at path: String)
    throws(StoreError)
  {
    let added = errors(next, path).subtracting(current.map { errors($0, path) } ?? [])
    if !added.isEmpty { throw .invalid(path, added.sorted()) }
  }

  static func errors(_ bytes: [UInt8], _ path: String) -> Set<String> {
    let loaded = FileLoader.load(bytes, file: path)
    var diagnostics = loaded.diagnostics
    if loaded.type == "log", let body = loaded.read.body {
      diagnostics += LogBody.parse(bytes, file: path, body: body).diagnostics
    }
    return Set(diagnostics.filter { $0.severity == .error }.map(\.code.rawValue))
  }

  func read(_ path: String, in root: URL) throws(StoreError) -> [UInt8]? {
    do {
      return try writer.read(FileTarget(root: root, path: path))
    } catch .rootUnavailable {
      throw .unavailable(root.path)
    } catch {
      throw .storage(path)
    }
  }

  /// Replaces a file of the local folder whole, under the lock the caller holds
  /// (`spec/store/local.md`, Writing local files).
  func writeLocal(_ path: String, _ bytes: [UInt8], replacing current: [UInt8]?)
    throws(StoreError)
  {
    do {
      let target = try FileTarget(root: local, path: path)
      try writer.write(bytes, to: target, expecting: current.map { .holding($0) } ?? .absent)
    } catch {
      throw .storage(local.appending(path: path).path)
    }
  }
}
