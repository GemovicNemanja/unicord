import KeelYAML

/// A frontmatter value as the schema stages bind it: the value `KeelYAML` read, with the span of
/// every node and key into the whole file, from which units a problem leaves out can be removed.
public struct Value: Sendable, Hashable {
  public enum Kind: Sendable, Hashable {
    case null
    case bool(Bool)
    case integer(Int)
    case number(Double)
    case string(String)
    case sequence([Value])
    case mapping([Member])
  }

  /// One entry of a mapping, in document order.
  public struct Member: Sendable, Hashable {
    public let key: String
    public let keySpan: Range<Int>
    public let value: Value

    /// The bytes from the key to the end of its value.
    var span: Range<Int> { keySpan.lowerBound..<max(keySpan.upperBound, value.span.upperBound) }
  }

  public let kind: Kind
  public let span: Range<Int>

  init(_ kind: Kind, span: Range<Int>) {
    self.kind = kind
    self.span = span
  }

  public init(_ node: YAMLNode) {
    span = node.span
    switch node.value {
    case .null: kind = .null
    case .bool(let value): kind = .bool(value)
    case .integer(let value): kind = .integer(value)
    case .number(let value): kind = .number(value)
    case .string(let value): kind = .string(value)
    case .sequence(let items): kind = .sequence(items.map(Value.init))
    case .mapping(let entries):
      kind = .mapping(
        entries.map { Member(key: $0.key, keySpan: $0.keySpan, value: Value($0.value)) })
    }
  }

  public var members: [Member]? {
    if case .mapping(let members) = kind { return members }
    return nil
  }

  public var items: [Value]? {
    if case .sequence(let items) = kind { return items }
    return nil
  }

  public var string: String? {
    if case .string(let text) = kind { return text }
    return nil
  }

  public var integer: Int? {
    if case .integer(let number) = kind { return number }
    return nil
  }

  /// Any number, whole or not.
  public var number: Double? {
    switch kind {
    case .integer(let number): Double(number)
    case .number(let number): number
    default: nil
    }
  }

  public var bool: Bool? {
    if case .bool(let value) = kind { return value }
    return nil
  }

  public subscript(key: String) -> Value? { members?.first { $0.key == key }?.value }

  /// The value at a pointer's tokens, or nil when nothing stands there.
  public func at(_ pointer: [String]) -> Value? {
    var value = self
    for token in pointer {
      if let members = value.members, let member = members.first(where: { $0.key == token }) {
        value = member.value
      } else if let items = value.items, let index = Int(token), items.indices.contains(index) {
        value = items[index]
      } else {
        return nil
      }
    }
    return value
  }

  /// The span of what a pointer names: a member from its key, so a key left out is located there.
  func span(of pointer: [String]) -> Range<Int> {
    guard let last = pointer.last, let parent = at(Array(pointer.dropLast())) else { return span }
    if let member = parent.members?.first(where: { $0.key == last }) { return member.span }
    return parent.at([last])?.span ?? parent.span
  }

  /// This value without what the pointers name, each counted in this value's own indexes.
  func removing(_ pointers: Set<[String]>) -> Value? {
    removing(pointers, at: [])
  }

  private func removing(_ pointers: Set<[String]>, at path: [String]) -> Value? {
    if pointers.contains(path) { return nil }
    guard
      pointers.contains(where: { $0.count > path.count && Array($0.prefix(path.count)) == path })
    else { return self }
    switch kind {
    case .mapping(let members):
      let kept = members.compactMap { member in
        member.value.removing(pointers, at: path + [member.key]).map {
          Member(key: member.key, keySpan: member.keySpan, value: $0)
        }
      }
      return Value(.mapping(kept), span: span)
    case .sequence(let items):
      let kept = items.enumerated().compactMap { $1.removing(pointers, at: path + [String($0)]) }
      return Value(.sequence(kept), span: span)
    default: return self
    }
  }
}

/// A JSON pointer's text (RFC 6901): each token after `/`, with `~` and `/` escaped.
func pointerText(_ tokens: [String]) -> String {
  tokens.map { token in
    "/"
      + token.map { character in
        character == "~" ? "~0" : character == "/" ? "~1" : String(character)
      }.joined()
  }.joined()
}
