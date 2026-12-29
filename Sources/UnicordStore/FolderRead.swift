import Foundation
import KeelWatch
import Synchronization
import UnicordFormat

/// Reads a whole data folder: the bytes of every Markdown file below it, and each file loaded.
public enum FolderRead {
  /// The bytes of every `.md` file below `root`, by its path relative to `root`; hidden files and
  /// folders and the writer's temporary files are skipped. Throws when `root` is no folder. Only
  /// the files whose relative path `including` accepts are read, so a caller that needs a few
  /// files of a large folder lists the rest without opening them.
  public static func files(_ root: URL, including: (String) -> Bool = { _ in true })
    throws(StoreError) -> [String: [UInt8]]
  {
    var isFolder: ObjCBool = false
    guard FileManager.default.fileExists(atPath: root.path, isDirectory: &isFolder),
      isFolder.boolValue
    else { throw .unavailable(root.path) }
    let base = root.standardizedFileURL.resolvingSymlinksInPath().path + "/"
    guard
      let walk = FileManager.default.enumerator(
        at: root.resolvingSymlinksInPath(), includingPropertiesForKeys: [.isRegularFileKey],
        options: [.skipsHiddenFiles])
    else { throw .unavailable(root.path) }
    var files: [String: [UInt8]] = [:]
    for case let url as URL in walk {
      let path = url.standardizedFileURL.resolvingSymlinksInPath().path
      guard path.hasPrefix(base), path.hasSuffix(".md"),
        including(String(path.dropFirst(base.count))),
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
        let data = FileManager.default.contents(atPath: path)
      else { continue }
      files[String(path.dropFirst(base.count))] = Array(data)
    }
    return files
  }

  /// Loads the folder through the parser's checks across files.
  public static func load(_ files: [String: [UInt8]]) -> [LoadedFile] {
    FolderLoader.load(files).files
  }
}

/// Watches a data folder and calls back once each burst of changes is over, through `KeelWatch`.
public final class FolderWatch: Sendable {
  /// Where the watch's events come from: FSEvents, or a source a test triggers by hand.
  public struct Source: Sendable {
    let events: any WatchEventSource
    let scheduler: any WatchScheduler
    let debounce: Debounce

    public static let fsEvents = Source(
      events: FSEventSource(), scheduler: DispatchWatchScheduler(), debounce: .standard)

    /// A source whose events `trigger` sends, delivered without a debounce.
    public static func manual() -> (source: Source, trigger: @Sendable (String) -> Void) {
      let manual = ManualSource()
      let source = Source(
        events: manual, scheduler: DispatchWatchScheduler(),
        debounce: Debounce(quiet: .zero, longest: .zero))
      return (source, { manual.send($0) })
    }
  }

  private let watcher: Watcher

  /// Watches `folder` from `start()` on; `onChange` runs after each burst, on the watcher's queue.
  public init(folder: URL, source: Source = .fsEvents, onChange: @escaping @Sendable () -> Void) {
    let path = folder.standardizedFileURL.resolvingSymlinksInPath().path
    watcher = Watcher(
      paths: [path], latency: .milliseconds(100), debounce: source.debounce,
      source: source.events, scheduler: source.scheduler,
      isRelevant: { !$0.hasSuffix(ManagedWrite.temporarySuffix) },
      reconcile: { _ in onChange() })
  }

  public func start() { watcher.start() }
  public func stop() { watcher.stop() }
}

/// An event source that delivers what a test sends.
private final class ManualSource: WatchEventSource {
  private struct Stream: WatchStream {
    func stop() {}
  }

  private let deliver = Mutex<(@Sendable ([WatchEvent]) -> Void)?>(nil)

  func start(
    paths: [String], latency: Duration, deliver: @escaping @Sendable ([WatchEvent]) -> Void
  ) throws(WatchError) -> any WatchStream {
    self.deliver.withLock { $0 = deliver }
    return Stream()
  }

  func send(_ path: String) {
    let deliver = self.deliver.withLock { $0 }
    deliver?([WatchEvent(path: path, flags: [])])
  }
}
