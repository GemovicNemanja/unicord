import Foundation

/// The format's diagnostics registry, `spec/format/diagnostics.json`, compiled into the module so
/// every severity and message has that one home.
enum DiagnosticRegistry {
  struct Entry: Sendable, Decodable {
    let code: String
    let severity: Severity
    let message: String
  }

  private struct Document: Decodable {
    let codes: [Entry]
  }

  /// Every entry, by code. The tests prove the compiled-in registry decodes and names every code
  /// the module reports.
  static let entries: [String: Entry] = {
    let document = try? JSONDecoder().decode(
      Document.self, from: Data(PackageResources.diagnostics_json))
    let codes = document?.codes ?? []
    return Dictionary(codes.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
  }()

  /// The entry for a code. A code the registry lacks reads as an error with the code for its
  /// message, so a broken registry leaves files out instead of passing them.
  static func entry(_ code: DiagnosticCode) -> Entry {
    entries[code.rawValue]
      ?? Entry(code: code.rawValue, severity: .error, message: code.rawValue)
  }

  /// The entry for a code of a stage that reports through its own type, as the entry bind does.
  static func entry(named code: String) -> Entry {
    entries[code] ?? Entry(code: code, severity: .error, message: code)
  }
}

/// The format's limits, `spec/format/limits.json`, compiled into the module.
public enum FormatLimits {
  private struct Document: Decodable {
    struct Limit: Decodable {
      let name: String
      let value: Int
    }

    let limits: [Limit]
  }

  /// Every limit's value, by name.
  static let values: [String: Int] = {
    let document = try? JSONDecoder().decode(
      Document.self, from: Data(PackageResources.limits_json))
    let limits = document?.limits ?? []
    return Dictionary(limits.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
  }()

  /// A limit's value. A limit the file lacks reads as 0, so a broken file refuses everything it
  /// bounds instead of lifting the bound.
  public static func value(_ name: String) -> Int {
    values[name] ?? 0
  }

  /// The most bytes a frontmatter holds.
  static var frontmatterBytes: Int { value("frontmatter_bytes") }
  /// The deepest nesting the YAML reader accepts in any document.
  static var yamlDepth: Int { value("yaml_depth") }
}
