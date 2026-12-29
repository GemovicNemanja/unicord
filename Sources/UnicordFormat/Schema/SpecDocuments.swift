import Foundation

/// A value of one of the spec files compiled into the module.
enum SpecJSON: Sendable, Hashable, Decodable {
  case null
  case bool(Bool)
  case integer(Int)
  case number(Double)
  case string(String)
  case array([SpecJSON])
  case object([String: SpecJSON])

  init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    if container.decodeNil() {
      self = .null
    } else if let value = try? container.decode(Bool.self) {
      self = .bool(value)
    } else if let value = try? container.decode(Int.self) {
      self = .integer(value)
    } else if let value = try? container.decode(Double.self) {
      self = .number(value)
    } else if let value = try? container.decode(String.self) {
      self = .string(value)
    } else if let value = try? container.decode([SpecJSON].self) {
      self = .array(value)
    } else {
      self = .object(try container.decode([String: SpecJSON].self))
    }
  }

  subscript(key: String) -> SpecJSON? {
    if case .object(let members) = self { return members[key] }
    return nil
  }

  var object: [String: SpecJSON]? {
    if case .object(let members) = self { return members }
    return nil
  }

  var array: [SpecJSON]? {
    if case .array(let items) = self { return items }
    return nil
  }

  var string: String? {
    if case .string(let text) = self { return text }
    return nil
  }

  var integer: Int? {
    if case .integer(let number) = self { return number }
    return nil
  }

  /// The value at JSON pointer tokens.
  func at(_ tokens: [String]) -> SpecJSON? {
    var value: SpecJSON? = self
    for token in tokens {
      if let index = Int(token), let items = value?.array {
        value = items.indices.contains(index) ? items[index] : nil
      } else {
        value = value?[token]
      }
    }
    return value
  }
}

/// Where a schema stands: a compiled-in document and the pointer tokens inside it. Its text, such
/// as `tracker.schema.json#/$defs/field`, names the place a key is classified at.
struct SchemaPlace: Sendable, Hashable, CustomStringConvertible {
  let document: String
  let tokens: [String]

  var description: String { document + "#" + pointerText(tokens) }

  func appending(_ more: String...) -> SchemaPlace {
    SchemaPlace(document: document, tokens: tokens + more)
  }
}

/// The spec files the schema stages read, compiled in from `spec/format` so each keeps one home.
enum SpecDocuments {
  /// Every document by its file name. A file that does not decode is absent, which the tests
  /// refuse, so a broken file can never be read as an empty schema.
  static let documents: [String: SpecJSON] = {
    let files: [(String, [UInt8])] = [
      ("layout.json", PackageResources.layout_json),
      ("reserved.json", PackageResources.reserved_json),
      ("header.schema.json", PackageResources.header_schema_json),
      ("tracker.schema.json", PackageResources.tracker_schema_json),
      ("log.schema.json", PackageResources.log_schema_json),
      ("collection.schema.json", PackageResources.collection_schema_json),
      ("item.schema.json", PackageResources.item_schema_json),
      ("registry.schema.json", PackageResources.registry_schema_json),
      ("template.schema.json", PackageResources.template_schema_json),
      ("pack.schema.json", PackageResources.pack_schema_json),
      ("dashboard.schema.json", PackageResources.dashboard_schema_json),
      ("device.schema.json", PackageResources.device_schema_json),
    ]
    var documents: [String: SpecJSON] = [:]
    for (name, bytes) in files {
      documents[name] = try? JSONDecoder().decode(SpecJSON.self, from: Data(bytes))
    }
    return documents
  }()

  /// The schema at a place, nil when nothing stands there.
  static func schema(at place: SchemaPlace) -> SpecJSON? {
    documents[place.document]?.at(place.tokens)
  }

  /// The place a `$ref` names, read relative to the document holding it.
  static func resolve(_ reference: String, from place: SchemaPlace) -> SchemaPlace {
    let parts = reference.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
    let document = parts[0].isEmpty ? place.document : String(parts[0])
    let pointer = parts.count > 1 ? String(parts[1]) : ""
    let tokens = pointer.split(separator: "/").map {
      String($0).replacing("~1", with: "/").replacing("~0", with: "~")
    }
    return SchemaPlace(document: document, tokens: tokens)
  }

  /// Every pattern the schemas hold, compiled once. A pattern that does not compile is absent and
  /// matches nothing, which the tests refuse.
  static let patterns: [String: NSRegularExpression] = {
    var texts: Set<String> = []
    func collect(_ value: SpecJSON) {
      switch value {
      case .object(let members):
        for (key, member) in members {
          if key == "pattern", let text = member.string {
            texts.insert(text)
          } else {
            collect(member)
          }
        }
      case .array(let items): items.forEach(collect)
      default: break
      }
    }
    documents.filter { $0.key.hasSuffix(".schema.json") }.values.forEach(collect)
    var compiled: [String: NSRegularExpression] = [:]
    for text in texts { compiled[text] = regex(text) }
    return compiled
  }()

  /// Whether a string matches a schema pattern anywhere, as JSON Schema's `pattern` does.
  static func matches(_ text: String, pattern: String) -> Bool {
    guard let regex = patterns[pattern] ?? self.regex(pattern) else { return false }
    return regex.matches(text)
  }

  /// ECMA-262's white space and line terminators, which its `\s` matches.
  static let ecmaSpace =
    "\\t\\n\\x{0B}\\f\\r \\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{2028}\\x{2029}\\x{202F}"
    + "\\x{205F}\\x{3000}\\x{FEFF}"

  /// A pattern compiled with ICU, rewritten so each construct ICU reads otherwise means what it
  /// does in ECMA-262, as JSON Schema's patterns are read: an unescaped `$` outside a class is
  /// `\z`, the end of the text; an unescaped `.` outside a class matches all but the four line
  /// terminators; `\s` is ECMA-262's white space. Nil when it does not compile.
  static func regex(_ pattern: String) -> NSRegularExpression? {
    var rewritten = ""
    var escaped = false
    var inClass = false
    for character in pattern {
      if escaped {
        escaped = false
        if character == "s" {
          rewritten.removeLast()
          rewritten += inClass ? ecmaSpace : "[" + ecmaSpace + "]"
          continue
        }
      } else if character == "\\" {
        escaped = true
      } else if inClass {
        inClass = character != "]"
      } else if character == "[" {
        inClass = true
      } else if character == "$" {
        rewritten += "\\z"
        continue
      } else if character == "." {
        rewritten += "[^\\n\\r\\x{2028}\\x{2029}]"
        continue
      }
      rewritten.append(character)
    }
    return try? NSRegularExpression(pattern: rewritten)
  }
}

extension NSRegularExpression {
  /// Whether the expression matches anywhere in the text.
  func matches(_ text: String) -> Bool {
    firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
  }

  /// Whether the expression matches the whole text.
  func matchesWhole(_ text: String) -> Bool {
    let whole = NSRange(text.startIndex..., in: text)
    return firstMatch(in: text, options: [.anchored], range: whole)?.range == whole
  }
}
