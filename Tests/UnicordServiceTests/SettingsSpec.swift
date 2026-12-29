import Foundation
import KeelFixtures

// The checks behind SettingsSpecTests: the hand-written settings template and JSON Schema in
// spec/settings agree with the catalogue, and every catalogue key names a test that honours it or
// waits in the named list of keys ahead of the code (spec/settings/README.md). The checks take
// values, so planted cases exercise each one without touching the repository.

extension JSONValue {
  /// Parses JSON text written inline in a test.
  static func parse(_ text: String) throws -> JSONValue {
    try JSONValue(parsing: Array(text.utf8), path: "inline JSON")
  }

  /// Any number, integral or not.
  var number: Double? {
    switch self {
    case .integer(let value): return Double(value)
    case .number(let value): return value
    default: return nil
    }
  }
}

/// One catalogue entry, with the members the checks read.
struct CatalogueEntry: Sendable {
  let key: String
  let settingClass: String
  let combine: String
  let type: JSONValue
  let defaultValue: JSONValue
  let stricter: JSONValue?
  let scopes: [String]
  let what: String
  let example: String
  let why: String
  let test: String

  var section: String { String(key.prefix { $0 != "." }) }
  var name: String { String(key.drop { $0 != "." }.dropFirst()) }
  var kind: String { type["kind"]?.string ?? "" }
}

/// Everything the checks compare, read from spec/settings and the test sources.
struct SettingsSpec: Sendable {
  /// Each catalogue file's section name and its parsed document.
  var catalogue: [(section: String, document: JSONValue)]
  var template: String
  var schema: JSONValue
  /// The keys the README's locale defaults table names.
  var localeKeys: Set<String>
  /// The names of every function declared in the test sources.
  var testNames: Set<String>
  /// The keys whose honouring code has not merged.
  var aheadOfCode: Set<String>

  /// The scopes a key may take, in the order the file looks them up; each but global has its
  /// section in the file and its definition in the schema.
  static let scopes = ["global", "tracker", "agent"]
  static let scopeSections = ["tracker": "trackers", "agent": "clients"]
  static let scopeDefinitions = ["tracker": "tracker-scope", "agent": "agent-scope"]
  static let scopeSentences = [
    "tracker": "You can also set it for one tracker, under trackers.",
    "agent": "You can also set it for one agent, under clients.",
    "tracker agent":
      "You can also set it for one tracker, under trackers, or for one agent, under clients.",
  ]
  static let protectedSentence =
    "Protected: a stricter value takes effect when you save; a looser one waits until you allow "
    + "it in Unicord."
  static let columns = 80

  func problems() -> [String] {
    var problems: [String] = []
    let entries = catalogueEntries(&problems)
    checkTemplate(entries, &problems)
    checkSchema(entries, &problems)
    checkTests(entries, &problems)
    return problems
  }

  // MARK: The catalogue

  func catalogueEntries(_ problems: inout [String]) -> [CatalogueEntry] {
    var entries: [CatalogueEntry] = []
    var seen: Set<String> = []
    for (section, document) in catalogue {
      let file = "catalogue/\(section).json"
      if document["formatVersion"]?.number != 1 {
        problems.append("\(file): formatVersion is not 1")
      }
      guard let keys = document["keys"]?.array else {
        problems.append("\(file): holds no keys array")
        continue
      }
      for (index, raw) in keys.enumerated() {
        guard let entry = Self.entry(raw) else {
          problems.append("\(file): entry \(index) lacks a member the checks read")
          continue
        }
        if entry.section != section || entry.key.split(separator: ".").count != 2 {
          problems.append("\(file): \(entry.key) is not <\(section)>.<name>")
        }
        if !seen.insert(entry.key).inserted {
          problems.append("\(file): \(entry.key) appears twice in the catalogue")
        }
        if !entry.scopes.contains("global")
          || entry.scopes.contains(where: { !Self.scopes.contains($0) })
        {
          problems.append(
            "\(file): \(entry.key) has scopes \(entry.scopes); use global, tracker, agent")
        }
        if !Self.value(entry.defaultValue, fits: entry.type) {
          problems.append("\(file): \(entry.key) has a default its type refuses")
        }
        if entry.combine == "strictest", entry.kind == "enum" {
          let values = entry.type["values"]?.array ?? []
          let ranked = entry.stricter?.array ?? []
          if ranked.count != values.count
            || Set(ranked.compactMap(\.string)) != Set(values.compactMap(\.string))
          {
            problems.append("\(file): \(entry.key) does not rank every value once in stricter")
          }
        }
        entries.append(entry)
      }
    }
    return entries
  }

  static func entry(_ raw: JSONValue) -> CatalogueEntry? {
    guard let key = raw["key"]?.string, let settingClass = raw["class"]?.string,
      let combine = raw["combine"]?.string, let type = raw["type"], type["kind"]?.string != nil,
      let defaultValue = raw["default"], let scopes = raw["scopes"]?.array,
      let comment = raw["comment"], let what = comment["what"]?.string,
      let example = comment["example"]?.string, let why = comment["why"]?.string,
      let test = raw["test"]?.string
    else { return nil }
    return CatalogueEntry(
      key: key, settingClass: settingClass, combine: combine, type: type,
      defaultValue: defaultValue,
      stricter: raw["stricter"], scopes: scopes.compactMap(\.string), what: what, example: example,
      why: why, test: test)
  }

  /// Whether a value satisfies a catalogue type: its kind, bounds, length, pattern and values.
  static func value(_ value: JSONValue, fits type: JSONValue) -> Bool {
    switch type["kind"]?.string {
    case "boolean":
      return value.bool != nil
    case "integer", "number":
      guard let number = value.number else { return false }
      if type["kind"]?.string == "integer", number.rounded() != number { return false }
      if let minimum = type["minimum"]?.number, number < minimum { return false }
      if let maximum = type["maximum"]?.number, number > maximum { return false }
      return true
    case "text":
      guard let text = value.string else { return false }
      if let maxLength = type["maxLength"]?.number, Double(text.unicodeScalars.count) > maxLength {
        return false
      }
      if let pattern = type["pattern"]?.string, !matches(text, pattern) { return false }
      return true
    case "enum":
      return value.string.map { (type["values"]?.array ?? []).contains(.string($0)) } ?? false
    case "list":
      guard let items = value.array, let itemType = type["items"] else { return false }
      if let maxItems = type["maxItems"]?.number, Double(items.count) > maxItems { return false }
      return items.allSatisfy { Self.value($0, fits: itemType) }
    default:
      return false
    }
  }

  // MARK: The template

  struct TemplateKey {
    let section: String
    let name: String
    let value: String
    let comment: [String]
  }

  func checkTemplate(_ entries: [CatalogueEntry], _ problems: inout [String]) {
    var sections: [String] = []
    var keys: [TemplateKey] = []
    var section: String?
    var comment: [String] = []
    var lines = template.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    if lines.last == "" {
      lines.removeLast()
    } else {
      problems.append("unicord.yaml: does not end with a line break")
    }
    for (index, line) in lines.enumerated() {
      let at = "unicord.yaml:\(index + 1)"
      if line.unicodeScalars.count > Self.columns {
        problems.append("\(at): over \(Self.columns) columns")
      }
      if line.isEmpty || line.hasPrefix("#") {
        comment = []
      } else if let name = Self.captures(line, "^([a-z][a-z0-9_]*):$")?.first {
        sections.append(name)
        section = name
        comment = []
      } else if section != nil, line.hasPrefix("  # ") {
        comment.append(String(line.dropFirst(4)))
      } else if let section, let parts = Self.captures(line, "^  ([a-z][a-z0-9_]*): (.+)$") {
        keys.append(
          TemplateKey(section: section, name: parts[0], value: parts[1], comment: comment))
        comment = []
      } else {
        problems.append("\(at): not a section, a key or a comment block line")
      }
    }

    let catalogueSections = entries.map(\.section).uniqued()
    for name in sections.duplicates() {
      problems.append("unicord.yaml: the section \(name) appears twice")
    }
    for name in sections where !catalogueSections.contains(name) {
      problems.append("unicord.yaml: the section \(name) has no catalogue file")
    }
    for name in catalogueSections where !sections.contains(name) {
      problems.append("unicord.yaml: the section \(name) is missing")
    }
    for name in catalogueSections {
      let written = keys.filter { $0.section == name }.map(\.name)
      let catalogued = entries.filter { $0.section == name }.map(\.name)
      if written != catalogued {
        problems.append(
          "unicord.yaml: \(name) writes \(written), the catalogue holds \(catalogued) in that order"
        )
      }
    }
    for entry in entries {
      guard let line = keys.first(where: { $0.section == entry.section && $0.name == entry.name })
      else { continue }
      let value = Self.yamlText(entry.defaultValue, entry.type)
      if line.value != value {
        problems.append(
          "unicord.yaml: \(entry.key) is \(line.value), its default writes as \(value)")
      }
      let expected = commentBlock(entry, value: value)
      if line.comment.joined(separator: " ") != expected {
        problems.append(
          "unicord.yaml: the comment above \(entry.key) is not its catalogue block: \(expected)")
      }
    }
  }

  /// The comment block's text with its line breaks taken out.
  func commentBlock(_ entry: CatalogueEntry, value: String) -> String {
    var parts = [entry.what]
    let scopes = Self.scopes.filter { $0 != "global" && entry.scopes.contains($0) }
    if !scopes.isEmpty, let sentence = Self.scopeSentences[scopes.joined(separator: " ")] {
      parts.append(sentence)
    }
    parts.append("Example: \(entry.example)")
    if localeKeys.contains(entry.key) {
      parts.append(
        "Default from your Mac's region when this file was made (\(value)): \(entry.why)")
    } else {
      parts.append("Default \(value): \(entry.why)")
    }
    if entry.settingClass == "protected" {
      parts.append(Self.protectedSentence)
    }
    return parts.joined(separator: " ")
  }

  /// A value as the template writes it (spec/settings/README.md, the file's values).
  static func yamlText(_ value: JSONValue, _ type: JSONValue) -> String {
    switch value {
    case .bool(let flag):
      return flag ? "true" : "false"
    case .integer(let number):
      return String(number)
    case .number(let number):
      return number.rounded() == number ? String(Int(number)) : String(number)
    case .string(let text):
      if type["kind"]?.string == "enum" || matches(text, "^[a-z][a-z0-9_-]*$") { return text }
      return "\"\(text)\""
    case .array(let items):
      let itemType = type["items"] ?? .null
      return "[" + items.map { yamlText($0, itemType) }.joined(separator: ", ") + "]"
    case .null, .object:
      return "?"
    }
  }

  // MARK: The schema

  func checkSchema(_ entries: [CatalogueEntry], _ problems: inout [String]) {
    let properties = schema["properties"]?.object ?? [:]
    let definitions = schema["$defs"]?.object ?? [:]
    let sections = entries.map(\.section).uniqued()
    let scopeSections = Array(Self.scopeSections.values)

    let expectedProperties = Set(sections + scopeSections)
    if Set(properties.keys) != expectedProperties {
      problems.append(
        "settings.schema.json: properties are \(properties.keys.sorted()), the catalogue gives \(expectedProperties.sorted())"
      )
    }
    for section in sections
    where properties[section] != Self.sectionSchema(entries.filter { $0.section == section }) {
      problems.append(
        "settings.schema.json: properties/\(section) does not list its catalogue keys")
    }
    for (scope, sectionName) in Self.scopeSections {
      let reference = JSONValue.object([
        "$ref": .string("#/$defs/\(Self.scopeDefinitions[scope] ?? "")")
      ])
      if properties[sectionName]?["type"] != .string("object")
        || properties[sectionName]?["additionalProperties"] != reference
      {
        problems.append(
          "settings.schema.json: properties/\(sectionName) is not a map of \(reference)")
      }
    }

    var expectedDefinitions: [String: JSONValue] = [:]
    for entry in entries {
      expectedDefinitions[entry.key] = Self.definition(entry)
    }
    for (scope, name) in Self.scopeDefinitions {
      let scoped = entries.filter { $0.scopes.contains(scope) }
      var members: [String: JSONValue] = [:]
      for section in scoped.map(\.section).uniqued() {
        members[section] = Self.sectionSchema(scoped.filter { $0.section == section })
      }
      expectedDefinitions[name] = .object([
        "type": .string("object"), "additionalProperties": .bool(false),
        "properties": .object(members),
      ])
    }
    if Set(definitions.keys) != Set(expectedDefinitions.keys) {
      problems.append(
        "settings.schema.json: $defs are \(definitions.keys.sorted()), the catalogue gives \(expectedDefinitions.keys.sorted())"
      )
    }
    for (name, expected) in expectedDefinitions.sorted(by: { $0.key < $1.key })
    where definitions[name] != nil && definitions[name] != expected {
      problems.append("settings.schema.json: $defs/\(name) differs from what the catalogue gives")
    }
  }

  static func sectionSchema(_ entries: [CatalogueEntry]) -> JSONValue {
    var members: [String: JSONValue] = [:]
    for entry in entries {
      members[entry.name] = .object(["$ref": .string("#/$defs/\(entry.key)")])
    }
    return .object([
      "type": .string("object"), "additionalProperties": .bool(false),
      "properties": .object(members),
    ])
  }

  static func definition(_ entry: CatalogueEntry) -> JSONValue {
    var members = typeSchema(entry.type)
    members["description"] = .string(entry.what)
    members["default"] = schemaValue(entry.defaultValue, entry.type)
    return .object(members)
  }

  /// The JSON Schema keywords a catalogue type gives, as an editor reads the YAML.
  static func typeSchema(_ type: JSONValue) -> [String: JSONValue] {
    var members: [String: JSONValue] = [:]
    switch type["kind"]?.string {
    case "boolean":
      members["type"] = .string("boolean")
    case "integer", "number":
      members["type"] = type["kind"]
      members["minimum"] = type["minimum"]
      members["maximum"] = type["maximum"]
    case "text":
      members["type"] = .string("string")
      members["maxLength"] = type["maxLength"]
      members["pattern"] = type["pattern"]
    case "enum":
      members["enum"] = .array((type["values"]?.array ?? []).map { schemaValue($0, type) })
    case "list":
      members["type"] = .string("array")
      members["items"] = .object(typeSchema(type["items"] ?? .null))
      members["maxItems"] = type["maxItems"]
    default:
      break
    }
    return members
  }

  /// An enum value written in digits is a number to an editor, as the template writes it bare.
  static func schemaValue(_ value: JSONValue, _ type: JSONValue) -> JSONValue {
    switch (type["kind"]?.string, value) {
    case ("enum", .string(let text))
    where !text.isEmpty && text.allSatisfy(\.isASCII) && text.allSatisfy(\.isNumber):
      return .integer(Int(text) ?? 0)
    case ("list", .array(let items)):
      return .array(items.map { schemaValue($0, type["items"] ?? .null) })
    default:
      return value
    }
  }

  // MARK: Honouring tests

  func checkTests(_ entries: [CatalogueEntry], _ problems: inout [String]) {
    for entry in entries {
      let exists = testNames.contains(entry.test)
      let waiting = aheadOfCode.contains(entry.key)
      if exists && waiting {
        problems.append(
          "\(entry.key): its test \(entry.test) exists; remove the key from settingsKeysAheadOfCode"
        )
      } else if !exists && !waiting {
        problems.append(
          "\(entry.key): no test named \(entry.test) exists; write it, or list the key in settingsKeysAheadOfCode"
        )
      }
    }
    let keys = Set(entries.map(\.key))
    for key in aheadOfCode.sorted() where !keys.contains(key) {
      problems.append("settingsKeysAheadOfCode names \(key), which the catalogue does not hold")
    }
  }

  // MARK: Text

  static func matches(_ text: String, _ pattern: String) -> Bool {
    captures(text, pattern) != nil
  }

  /// The capture groups of the first match, or nil when the pattern does not match.
  static func captures(_ text: String, _ pattern: String) -> [String]? {
    guard let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    else { return nil }
    return (1..<match.numberOfRanges).map { group in
      Range(match.range(at: group), in: text).map { String(text[$0]) } ?? ""
    }
  }
}

extension Array where Element: Hashable {
  /// The elements in their first order, each once.
  func uniqued() -> [Element] {
    var seen: Set<Element> = []
    return filter { seen.insert($0).inserted }
  }

  /// The elements that appear more than once, each once.
  func duplicates() -> [Element] {
    var seen: Set<Element> = []
    return filter { !seen.insert($0).inserted }.uniqued()
  }
}
