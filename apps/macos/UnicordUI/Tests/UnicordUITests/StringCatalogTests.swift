import Foundation
import Testing

/// Every sentence a person reads lives in the String Catalog, with the typographic apostrophe.
struct StringCatalogTests {
  let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "Sources/UnicordUI")

  func catalogKeys() throws -> Set<String> {
    let data = try Data(contentsOf: sources.appending(path: "Resources/Localizable.xcstrings"))
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let strings = try #require(object?["strings"] as? [String: Any])
    return Set(strings.keys)
  }

  /// The catalog key of each `tr("…")` in the sources, the sentence on the call's line or the
  /// next: an interpolation reads `%@`, or `%lld`
  /// when it interpolates an integer, which the sources always name `count`.
  func usedKeys() throws -> Set<String> {
    var keys = Set<String>()
    let files = try FileManager.default.contentsOfDirectory(
      at: sources, includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "swift" }
    let call = /tr\(\s*"((?:[^"\\]|\\.)*)"\s*\)/
    let interpolation = /\\\(([^()]*(?:\([^()]*\))?[^()]*)\)/
    for file in files {
      let text = try String(contentsOf: file, encoding: .utf8)
      for match in text.matches(of: call) {
        let key = String(match.1).replacing(interpolation) { inner in
          inner.1 == "count" ? "%lld" : "%@"
        }
        keys.insert(key)
      }
    }
    return keys
  }

  @Test func everySentenceIsInTheCatalog() throws {
    let missing = try usedKeys().subtracting(try catalogKeys())
    #expect(missing.isEmpty, "not in the catalog: \(missing.sorted())")
  }

  @Test func theCatalogHoldsOnlyUsedSentences() throws {
    let unused = try catalogKeys().subtracting(try usedKeys())
    #expect(unused.isEmpty, "unused in the catalog: \(unused.sorted())")
  }

  @Test func noSentenceUsesAStraightApostrophe() throws {
    #expect(try catalogKeys().allSatisfy { !$0.contains("'") })
  }
}
