import Foundation
import KeelFiles
import Testing

@testable import UnicordStore

/// A data folder and a local folder under a unique temporary folder, removed by `remove()`.
struct TemporaryFolders {
  let root: URL
  let data: URL
  let local: URL

  init() throws {
    root = FileManager.default.temporaryDirectory.appending(path: "unicord-store-\(UUID())")
    data = root.appending(path: "data")
    local = root.appending(path: "local")
    for folder in [data, local] {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
  }

  func write(_ path: String, _ text: String) throws {
    let url = data.appending(path: path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
  }

  func text(_ path: String) throws -> String {
    try String(contentsOf: data.appending(path: path), encoding: .utf8)
  }

  func remove() { try? FileManager.default.removeItem(at: root) }
}

struct Counter: RandomNumberGenerator {
  var state: UInt64 = 0
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    return state
  }
}

@Suite struct ManagedWriteTests {
  let tracker = """
    ---
    unicord: 1
    type: tracker
    id: "708ee581-1e7b-47b7-b667-118d25a330b9"
    name: t
    created: 2026-12-01
    ---

    """

  @Test func createsAndReplacesAndRefusesOverwrite() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    try write.locked { () throws(StoreError) in
      try write.create("trackers/t.md", Array(tracker.utf8))
    }
    #expect(try folders.text("trackers/t.md") == tracker)
    #expect(throws: StoreError.exists("trackers/t.md")) {
      try write.locked { () throws(StoreError) in try write.create("trackers/t.md", []) }
    }
    try write.locked { () throws(StoreError) in
      try write.replace("trackers/t.md") {
        Array(String(decoding: $0 ?? [], as: UTF8.self).utf8) + Array("x\n".utf8)
      }
    }
    #expect(try folders.text("trackers/t.md") == tracker + "x\n")
  }

  @Test func refusesANewErrorAndKeepsAnOldOne() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    #expect(throws: StoreError.invalid("trackers/t.md", ["frontmatter_missing"])) {
      try write.locked { () throws(StoreError) in
        try write.create("trackers/t.md", Array("no".utf8))
      }
    }
    #expect(
      !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers/t.md").path))
    try folders.write("trackers/u.md", "broken")
    try write.locked { () throws(StoreError) in
      try write.replace("trackers/u.md") { _ in Array("still broken".utf8) }
    }
  }

  @Test func aWriteOvertakenTwiceFails() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    try folders.write("trackers/t.md", tracker)
    var calls = 0
    #expect(throws: StoreError.overtaken("trackers/t.md")) {
      try write.locked { () throws(StoreError) in
        try write.replace("trackers/t.md") { current in
          calls += 1
          // Another writer changes the file between this write's read and its replace.
          try? folders.write("trackers/t.md", tracker + "\(calls)\n")
          return (current ?? []) + Array("mine\n".utf8)
        }
      }
    }
    #expect(calls == 2)
    #expect(try folders.text("trackers/t.md") == tracker + "2\n")
  }

  @Test func aHeldLockMakesTheFolderBusy() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    try write.locked { () throws(StoreError) in
      #expect(throws: StoreError.folderBusy) {
        let other = try FileLock.attempt(at: folders.local.appending(path: "locks/folder.lock"))
        #expect(other == nil)
        try write.locked(wait: .zero) { () throws(StoreError) in }
      }
    }
  }

  @Test func mintsTheDeviceOnceAndCreatesItsFile() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    var random = Counter()
    let now = 1_765_900_000_123
    let first = try write.locked { () throws(StoreError) in
      try DeviceIdentity.current(write, now: now, random: &random)
    }
    #expect(first.device.range(of: "^mac-[0-9a-f]{4}$", options: .regularExpression) != nil)
    #expect(first.created == "2025-12-16T15:46:40.123Z")
    let file = try folders.text("devices/\(first.device).md")
    #expect(file.contains("created: \(first.created)\n"))
    var again = try write.locked { () throws(StoreError) in
      try DeviceIdentity.current(write, now: now + 5, random: &random)
    }
    #expect(again == first)
    try write.locked { () throws(StoreError) in try again.raise(to: now, write) }
    let stored = try Data(contentsOf: folders.local.appending(path: "device.json"))
    #expect(try JSONDecoder().decode(DeviceIdentity.self, from: stored).highWaterMs == now)
  }

  @Test func refusesAFolderAnotherDeviceWrote() throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    let write = try ManagedWrite(data: folders.data, local: folders.local)
    try folders.write("devices/mac-7f3a.md", "---\ncreated: 2026-06-01T08:00:00.000Z\n---\n")
    var random = Counter()
    #expect(throws: StoreError.deviceUnknown) {
      try write.locked { () throws(StoreError) in
        try DeviceIdentity.current(write, now: 0, random: &random)
      }
    }
    #expect(
      !FileManager.default.fileExists(atPath: folders.local.appending(path: "device.json").path))
  }

  @Test func readsTheFolderAndWatchesIt() async throws {
    let folders = try TemporaryFolders()
    defer { folders.remove() }
    try folders.write("trackers/t.md", tracker)
    try folders.write(".hidden/x.md", "x")
    try folders.write("notes.txt", "x")
    let files = try FolderRead.files(folders.data)
    #expect(Array(files.keys) == ["trackers/t.md"])
    #expect(FolderRead.load(files).first?.type == "tracker")
    #expect(throws: StoreError.unavailable(folders.root.appending(path: "none").path)) {
      try FolderRead.files(folders.root.appending(path: "none"))
    }
    let (source, trigger) = FolderWatch.Source.manual()
    let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
    let watch = FolderWatch(folder: folders.data, source: source) { continuation.yield() }
    watch.start()
    defer { watch.stop() }
    trigger(folders.data.resolvingSymlinksInPath().path + "/trackers")
    var iterator = stream.makeAsyncIterator()
    #expect(await iterator.next() != nil)
  }
}
