import Foundation
import KeelFixtures
import Testing

// The worked sample folder (spec/format/README.md, samples.json) is the library's case folders
// merged into one data folder, so it keeps the library's bytes: every library file is in it at its
// path below the case folder, and each worked file that comes from the library equals it byte for
// byte, or equals it once exactly one `template:` line is taken out of its frontmatter. The label's
// value is not checked here; any value passes. The files only the worked folder holds are named in
// `extras`, and any other file there fails.
@Suite struct WorkedSampleTests {
  /// The files of the worked folder that no library case holds.
  static let extras = [
    "dashboards/today.md",
    "devices/mac-7f3a.md",
    "templates/evening-check.md",
    "trackers/evening-check.md",
    "trackers/evening-check/2026-12.mac-7f3a.md",
  ]

  /// Paths that more than one library case holds with different bytes. The worked folder holds one
  /// copy, so each path names the case it is taken from, and the other cases' copies are not
  /// compared with it. A path leaves once its cases' copies agree.
  static let sharedPathSources = ["library/foods.md": "meals"]

  /// Finder's folder records, which git ignores and Finder may write into any folder.
  static let ignored: Set = [".DS_Store"]

  @Test func everyLibraryFileIsInTheWorkedFolder() throws {
    let worked = Set(try Self.workedFiles().keys)
    var missing: [String] = []
    for (folder, files) in try Self.libraryFiles() {
      for path in files.keys.sorted() where !worked.contains(path) {
        missing.append("\(folder)/\(path)")
      }
    }
    #expect(missing.sorted() == [])
  }

  @Test func everyLibraryCaseFolderIsInTheManifest() throws {
    let spec = try SpecFolder.enclosing()
    let stored = try FileManager.default.contentsOfDirectory(
      atPath: spec.path("format/fixtures/files/library").path
    ).filter { !Self.ignored.contains($0) }
    let listed = try Self.libraryFiles().map(\.folder)
    #expect(stored.sorted() == listed.sorted())
  }

  @Test func everyWorkedFileFromTheLibraryEqualsIt() throws {
    let worked = try Self.workedFiles()
    var drifted: [String] = []
    for (folder, files) in try Self.libraryFiles() {
      for (path, bytes) in files.sorted(by: { $0.key < $1.key }) {
        if let source = Self.sharedPathSources[path], source != folder { continue }
        guard let copy = worked[path] else { continue }
        if !Self.matches(worked: copy, library: bytes) { drifted.append("\(folder)/\(path)") }
      }
    }
    #expect(drifted == [])
  }

  @Test func sharedPathsWithDifferentCopiesNameTheirSource() throws {
    var copies: [String: [String: [UInt8]]] = [:]
    for (folder, files) in try Self.libraryFiles() {
      for (path, bytes) in files { copies[path, default: [:]][folder] = bytes }
    }
    let differing = copies.filter { Set($0.value.values).count > 1 }
    #expect(differing.keys.sorted() == Self.sharedPathSources.keys.sorted())
    for (path, source) in Self.sharedPathSources {
      #expect(differing[path]?[source] != nil, "\(source) holds \(path)")
    }
  }

  @Test func onlyTheListedExtrasAreNotFromTheLibrary() throws {
    let fromLibrary = Set(try Self.libraryFiles().flatMap(\.files.keys))
    let others = try Self.workedFiles().keys.filter { !fromLibrary.contains($0) }
    #expect(others.sorted() == Self.extras)
  }

  @Test func theLabelIsTheOnlyDifferenceAllowed() {
    let library = "---\nunicord: 1\nname: a\n---\nBody.\n"
    let labelled = "---\nunicord: 1\nname: a\ntemplate: pack/a@1\n---\nBody.\n"
    #expect(Self.matches(worked: Self.bytes(library), library: Self.bytes(library)))
    #expect(Self.matches(worked: Self.bytes(labelled), library: Self.bytes(library)))
    #expect(
      Self.matches(
        worked: Self.bytes("---\ntemplate: any-label\nunicord: 1\nname: a\n---\nBody.\n"),
        library: Self.bytes(library)))
    let refused = [
      "---\nunicord: 1\nname: a\ntemplate: pack/a@1\ntemplate: pack/b@1\n---\nBody.\n",
      "---\nunicord: 1\nname: a\n---\ntemplate: pack/a@1\nBody.\n",
      "---\nunicord: 1\nname: a\ntemplate: \n---\nBody.\n",
      "---\nunicord: 1\nname: a\n  template: pack/a@1\n---\nBody.\n",
      "---\nunicord: 1\nname: b\ntemplate: pack/a@1\n---\nBody.\n",
      "---\nunicord: 1\nname: a\ntemplate: pack/a@1\n---\nBody!\n",
      "---\nunicord: 1\nname: a\n---\nBody.",
      "unicord: 1\nname: a\ntemplate: pack/a@1\nBody.\n",
    ]
    for text in refused {
      #expect(!Self.matches(worked: Self.bytes(text), library: Self.bytes(library)), "\(text)")
    }
  }

  /// Whether a worked file is its library file, or is it with exactly one line added inside the
  /// frontmatter, between the opening `---` line and the next `---` line, that reads `template: `
  /// followed by a value of at least one byte and no space.
  static func matches(worked: [UInt8], library: [UInt8]) -> Bool {
    if worked == library { return true }
    let lines = worked.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
    guard lines.first.map(Array.init) == Self.bytes("---") else { return false }
    guard let close = lines.dropFirst().firstIndex(where: { Array($0) == Self.bytes("---") })
    else { return false }
    let prefix = Self.bytes("template: ")
    let labels = lines[1..<close].indices.filter { index in
      let line = Array(lines[index])
      guard line.starts(with: prefix), line.count > prefix.count else { return false }
      return !line[prefix.count...].contains(UInt8(ascii: " "))
    }
    guard labels.count == 1, let label = labels.first else { return false }
    var kept = lines
    kept.remove(at: label)
    return Array(kept.joined(separator: [UInt8(ascii: "\n")])) == library
  }

  static func bytes(_ text: String) -> [UInt8] { Array(text.utf8) }

  /// Each library case's folder name and its files' bytes, by path below the case folder.
  static func libraryFiles() throws -> [(folder: String, files: [String: [UInt8]])] {
    let spec = try SpecFolder.enclosing()
    let manifest = try spec.manifest(area: "format", group: "library")
    return try manifest.cases.map { item in
      let folder = try need(item["folder"]?.string, "a folder")
      let name = try need(folder.split(separator: "/").last.map(String.init), "a folder name")
      return (name, try Self.files(under: spec.path("format/fixtures/\(folder)")))
    }
  }

  /// The worked folder's files' bytes, by path, from the `samples.json` case named `worked`.
  static func workedFiles() throws -> [String: [UInt8]] {
    let spec = try SpecFolder.enclosing()
    let manifest = try spec.manifest(area: "format", group: "samples")
    let item = try need(manifest.cases.first { $0.name == "worked" }, "the worked case")
    let folder = try need(item["folder"]?.string, "a folder")
    return try Self.files(under: spec.path("format/fixtures/\(folder)"))
  }

  /// Every regular file under a folder but those `ignored` names, by path below it.
  static func files(under root: URL) throws -> [String: [UInt8]] {
    var found: [String: [UInt8]] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
      let url = root.appendingPathComponent(path)
      var folder: ObjCBool = false
      guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder),
        !folder.boolValue, !Self.ignored.contains(url.lastPathComponent)
      else { continue }
      found[path] = [UInt8](try Data(contentsOf: url))
    }
    guard !found.isEmpty else { throw Unexpected("no files under \(root.path)") }
    return found
  }
}
