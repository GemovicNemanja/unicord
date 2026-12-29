import Foundation
import KeelFixtures
import Testing

// Unicord's spec manifests load through KeelFixtures, the shared fixture loader, read in place from
// the repository's spec/ folder (spec/README.md, How tests load fixtures). The byte-level manifest
// runs as one parameterised case each; a missing or empty manifest is refused, never read as no
// cases.
@Suite struct FixtureLoaderTests {
  static func bytesManifest() throws -> Manifest {
    try SpecFolder.enclosing().manifest(area: "format", group: "bytes")
  }

  @Test(arguments: try bytesManifest().cases)
  func eachByteCaseBuildsItsInput(_ item: Case) throws {
    let bytes = try item.inputBytes()
    let expected = try #require(item.expected)
    for span in Self.spans(in: expected) {
      #expect(0 <= span.start && span.start <= span.end && span.end <= bytes.count)
    }
  }

  @Test func missingManifestIsRefused() throws {
    let scratch = try Scratch()
    let refusal = thrown {
      try SpecFolder(url: scratch.url).manifest(area: "format", group: "absent")
    }
    guard case .read = refusal else {
      Issue.record("expected a read refusal, got \(String(describing: refusal))")
      return
    }
  }

  @Test func emptyManifestIsRefused() throws {
    let scratch = try Scratch()
    try scratch.write("format/fixtures/empty.json", #"{ "formatVersion": 1, "cases": [] }"#)
    let manifest = scratch.url.appendingPathComponent("format/fixtures/empty.json")
    let refusal = thrown {
      try SpecFolder(url: scratch.url).manifest(area: "format", group: "empty")
    }
    #expect(refusal == .noCases(path: manifest.path))
  }

  @Test func spansAreFoundAtAnyDepth() throws {
    let outcome = try JSONValue(
      parsing: Array(
        #"{"body": {"start": 1, "end": 2}, "diagnostics": [{"span": {"start": 3, "end": 4}}]}"#.utf8
      ),
      path: "inline JSON")
    #expect(Self.spans(in: outcome).map(\.start).sorted() == [1, 3])
  }

  /// Every span in an expected outcome: each object with an integer `start` and `end`.
  static func spans(in value: JSONValue) -> [(start: Int, end: Int)] {
    switch value {
    case .object(let members):
      var found: [(start: Int, end: Int)] = []
      if let start = members["start"]?.integer, let end = members["end"]?.integer {
        found.append((start, end))
      }
      return found + members.values.flatMap(spans(in:))
    case .array(let elements): return elements.flatMap(spans(in:))
    default: return []
    }
  }
}

/// A unique folder under the temporary directory, removed when the test is done with it. A
/// malformed manifest is built here, never in spec/.
final class Scratch {
  let url: URL

  init() throws {
    url = FileManager.default.temporaryDirectory
      .appendingPathComponent("unicord-fixtures-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  }

  deinit { try? FileManager.default.removeItem(at: url) }

  /// Writes text at a path relative to the folder, creating the folders above it.
  func write(_ relative: String, _ text: String) throws {
    let file = url.appendingPathComponent(relative)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
  }
}

/// The `FixtureError` that `body` throws, or nil when it throws nothing or another error.
func thrown<T>(_ body: () throws -> T) -> FixtureError? {
  do {
    _ = try body()
    return nil
  } catch {
    return error as? FixtureError
  }
}
