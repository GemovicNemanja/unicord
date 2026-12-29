import Foundation
import Testing
import UnicordService

@testable import UnicordUI

struct LibraryFactoryTests {
  static let root = FileManager.default.temporaryDirectory.appending(
    path: "unicord-ui-factory-\(UUID())", directoryHint: .isDirectory)

  @Test func aMissingFolderShowsAsUnreadable() async {
    let folder = Self.root.appending(path: "none", directoryHint: .isDirectory)
    let library = LibraryFactory.library(
      folder: folder, templates: nil, environment: ["UNICORD_LOCAL": Self.root.path],
      home: Self.root)
    let snapshot = await library.snapshot()
    #expect(snapshot.trackers.isEmpty)
    #expect(snapshot.problems.map(\.code) == ["data_folder_unavailable"])
  }

  @Test func aFolderOpensAsTheFolderLibrary() throws {
    let folder = Self.root.appending(path: "data", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: Self.root) }
    let library = LibraryFactory.library(
      folder: folder, templates: nil, environment: ["UNICORD_LOCAL": Self.root.path],
      home: Self.root)
    #expect(library is FolderLibrary)
    let refused = LibraryFactory.library(
      folder: folder, templates: nil, environment: ["UNICORD_LOCAL": "relative"], home: Self.root)
    #expect(!(refused is FolderLibrary))
  }
}
