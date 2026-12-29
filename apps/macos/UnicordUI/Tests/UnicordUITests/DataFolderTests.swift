import Foundation
import Testing

@testable import UnicordUI

struct DataFolderTests {
  let home = URL(filePath: "/tmp/unicord-ui-home", directoryHint: .isDirectory)
  let here = URL(filePath: "/tmp/work", directoryHint: .isDirectory)

  @Test func defaultsToUnicordInHome() {
    let folder = DataFolder.resolve(arguments: ["Unicord"], home: home, workingDirectory: here)
    #expect(folder.path(percentEncoded: false) == "/tmp/unicord-ui-home/Unicord/")
  }

  @Test func argumentOverridesTheDefault() {
    let absolute = DataFolder.resolve(
      arguments: ["Unicord", "-UnicordDataFolder", "/tmp/data"], home: home,
      workingDirectory: here)
    #expect(absolute.path(percentEncoded: false) == "/tmp/data")
    let relative = DataFolder.resolve(
      arguments: ["Unicord", "-UnicordDataFolder", "data"], home: home, workingDirectory: here)
    #expect(relative.path(percentEncoded: false) == "/tmp/work/data")
  }

  @Test func aDanglingArgumentKeepsTheDefault() {
    let folder = DataFolder.resolve(
      arguments: ["Unicord", "-UnicordDataFolder"], home: home, workingDirectory: here)
    #expect(folder.path(percentEncoded: false) == "/tmp/unicord-ui-home/Unicord/")
  }

  @Test func ensureExistsCreatesAMissingFolderAndKeepsAnExistingOne() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "unicord-ui-\(UUID())")
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appending(path: "nested/data")
    try DataFolder.ensureExists(folder)
    let marker = folder.appending(path: "kept.md")
    try Data("kept".utf8).write(to: marker)
    try DataFolder.ensureExists(folder)
    #expect(FileManager.default.fileExists(atPath: marker.path(percentEncoded: false)))
  }
}
