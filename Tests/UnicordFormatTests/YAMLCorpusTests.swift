import Foundation
import KeelFixtures
import KeelYAML
import Testing

@testable import UnicordFormat

// Keel's strict YAML corpus (spec/yaml/ in the Keel checkout this package pins), every case read
// with the format's profile and walked through its option maps by that profile's switches. A case
// Unicord fails is a bug here, never an edit to Keel's corpus (spec/format/yaml.md).
@Suite struct YAMLCorpusTests {
  static func manifest(_ group: String) throws -> Manifest {
    try SpecFolder.keel().manifest(area: "yaml", group: group)
  }

  @Test(arguments: try manifest("bytes").cases)
  func bytes(_ item: Case) throws { try Self.run(item, group: "bytes") }

  @Test(arguments: try manifest("structure").cases)
  func structure(_ item: Case) throws { try Self.run(item, group: "structure") }

  @Test(arguments: try manifest("scalars").cases)
  func scalars(_ item: Case) throws { try Self.run(item, group: "scalars") }

  @Test(arguments: try manifest("multi-line").cases)
  func multiLine(_ item: Case) throws { try Self.run(item, group: "multi-line") }

  // The corpus groups this suite runs are every corpus manifest Keel's yaml README names.
  @Test func everyCorpusGroupRuns() throws {
    let readme = try SpecFolder.keel().text("yaml/README.md")
    for group in ["bytes", "structure", "scalars", "multi-line"] {
      #expect(readme.contains("`fixtures/\(group).json`"))
    }
  }

  // The format's profile is Keel's profile file of the name spec/format/yaml.md gives.
  @Test func profileIsKeelsProfileFile() throws {
    let page = try SpecFolder.enclosing().text("format/yaml.md")
    #expect(page.contains("Keel's [`\(Self.profileName)`]"))
    #expect(FormatYAML.profile == (try Self.profile(Self.rules())))
  }

  static let profileName = "one-line-with-dates"

  /// Reads a case with its own nesting limit, as the corpus says, and checks the outcome the
  /// format's profile chooses (Keel's spec/yaml/README.md, The corpus).
  static func run(_ item: Case, group: String) throws {
    let bytes = try item.inputBytes()
    let (outcome, path) = try walk(item, rules: rules())
    let reader = YAMLReader(profile: FormatYAML.profile, maxDepth: item["maxDepth"]?.integer ?? 8)
    let root: YAMLNode
    do {
      root = try reader.read(bytes)
    } catch {
      #expect(.string(error.kind.rawValue) == outcome["error"]?["kind"], "refused as \(error)")
      #expect(ReadOutcome.json(of: error.span) == outcome["error"]?["span"], "\(error.kind)")
      return
    }
    guard outcome["value"] != nil else {
      Issue.record("read \(root.value), expected \(outcome)")
      return
    }
    let value = try exactValue(item, group: group, path: path)
    #expect(value.matches(root), "read \(root.value)")
    for expected in outcome["nodes"]?.array ?? [] {
      let pointer = expected["pointer"]?.string ?? ""
      guard let found = node(root, at: pointer) else {
        Issue.record("no node at \(pointer)")
        continue
      }
      #expect(kind(found.node) == expected["kind"]?.string, "kind at \(pointer)")
      #expect(ReadOutcome.json(of: found.node.span) == expected["span"], "span at \(pointer)")
      if let keySpan = expected["keySpan"] {
        #expect(found.keySpan.map(ReadOutcome.json(of:)) == keySpan, "key span at \(pointer)")
      }
    }
  }

  /// The outcome the profile's options choose through the option maps the case names in `by`, and
  /// the options taken.
  static func walk(_ item: Case, rules: [String: String]) throws -> (JSONValue, [String]) {
    var current = try need(item.expected, "expected")
    var path: [String] = []
    for name in item["by"]?.array ?? [] {
      if current["value"] != nil || current["error"] != nil { break }
      let option = try need(name.string.flatMap { rules[$0] }, "an option for \(name)")
      current = try need(current[option], "the \(option) outcome of \(name)")
      path.append(option)
    }
    guard current["value"] != nil || current["error"] != nil else {
      throw Unexpected("\(item.name) has no outcome under \(profileName)")
    }
    return (current, path)
  }

  /// The expected value at the end of `path`, read from the manifest's bytes exactly, since
  /// Foundation's decoder merges member names that differ only in normalization.
  static func exactValue(_ item: Case, group: String, path: [String]) throws -> ExactJSON {
    let document = try ExactJSON(parsing: SpecFolder.keel().bytes("yaml/fixtures/\(group).json"))
    var current = try need(
      document["cases"]?.array?.first { $0["name"]?.isString(item.name) ?? false }?["expected"],
      "the case \(item.name) in \(group)")
    for option in path { current = try need(current[option], "the \(option) outcome") }
    return try need(current["value"], "the expected value")
  }

  /// The switches of Keel's profile file, as it writes them.
  static func rules() throws -> [String: String] {
    let document = try SpecFolder.keel().json("yaml/profiles/\(profileName).json")
    #expect(document["name"]?.string == profileName)
    let rules = try need(document["rules"]?.object, "the profile's rules")
    return try rules.mapValues { try need($0.string, "an option") }
  }

  /// A profile from a file's switches, every switch set to one of its options.
  static func profile(_ rules: [String: String]) throws -> YAMLProfile {
    func option<T: RawRepresentable>(_ name: String) throws -> T where T.RawValue == String {
      try need(rules[name].flatMap(T.init(rawValue:)), "the switch \(name)")
    }
    let switches = try SpecFolder.keel().json("yaml/profile.schema.json")["$defs"]?["switch"]
    try enumMatches(Array(rules.keys), switches?["enum"] ?? .null)
    return YAMLProfile(
      byteOrderMark: try option("byte-order-mark"), null: try option("null"),
      exponents: try option("exponents"), plainDates: try option("plain-dates"),
      flowPlainColon: try option("flow-plain-colon"), multiLineFlow: try option("multi-line-flow"),
      multiLineScalars: try option("multi-line-scalars"),
      foldedScalars: try option("folded-scalars"), keepChomping: try option("keep-chomping"),
      errorKinds: try option("error-kinds"))
  }

  /// The node at an RFC 6901 pointer, with the key span of the entry it is the value of.
  static func node(_ root: YAMLNode, at pointer: String) -> (node: YAMLNode, keySpan: Range<Int>?)?
  {
    var current = root
    var keySpan: Range<Int>?
    for token in pointer.split(separator: "/", omittingEmptySubsequences: false).dropFirst() {
      let name = token.replacingOccurrences(of: "~1", with: "/")
        .replacingOccurrences(of: "~0", with: "~")
      switch current.value {
      case .sequence(let items):
        guard let index = Int(name), items.indices.contains(index) else { return nil }
        current = items[index]
        keySpan = nil
      case .mapping(let entries):
        guard
          let entry = entries.first(where: {
            $0.key.unicodeScalars.elementsEqual(name.unicodeScalars)
          })
        else { return nil }
        current = entry.value
        keySpan = entry.keySpan
      default: return nil
      }
    }
    return (current, keySpan)
  }

  /// The corpus's name for a node's kind.
  static func kind(_ node: YAMLNode) -> String {
    switch node.value {
    case .null: "null"
    case .bool: "boolean"
    case .integer: "integer"
    case .number: "number"
    case .string: "string"
    case .sequence: "sequence"
    case .mapping: "mapping"
    }
  }
}
