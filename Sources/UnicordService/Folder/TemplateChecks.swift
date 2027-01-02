import UnicordFormat

/// What a use refuses before it writes anything, beyond each value's own check (`TemplateParam`):
/// a text that would be written into an expression, where it would read as code rather than as
/// the text it is, and a goal's `between` whose two ends the values given reverse. Each is refused
/// with `invalidArguments` naming the param.
extension BuiltIn {
  /// The keys whose strings are expressions, and whose mappings hold them (`define`, `where`).
  static let expressionKeys: Set<String> = ["formula", "where", "expr", "having", "define"]

  /// Refuses `values` where this settled template would write one unsafely.
  func refuseUnsafe(_ values: [String: String]) throws(LibraryError) {
    for key in ["tracker", "panels"] {
      if let value = frontmatter[key] { try check(value, expression: false, values) }
    }
  }

  private func check(_ value: Value, expression: Bool, _ values: [String: String])
    throws(LibraryError)
  {
    if let text = value.string {
      guard expression || text.hasPrefix("= ") else { return }
      for name in Self.references(text) where values[name] != nil && isText(name) {
        throw .invalidArguments(name)
      }
      return
    }
    for member in value.members ?? [] {
      if member.key == "between", let ends = member.value.items, ends.count == 2 {
        try ordered(ends, values)
      }
      let inside = expression || Self.expressionKeys.contains(member.key)
      try check(member.value, expression: inside, values)
    }
    for item in value.items ?? [] { try check(item, expression: expression, values) }
  }

  /// Refuses two ends that are each one reference when the values given put the low one above
  /// the high one.
  private func ordered(_ ends: [Value], _ values: [String: String]) throws(LibraryError) {
    let texts = ends.compactMap(\.string)
    let names = texts.map(Self.references)
    guard texts.count == 2, names.allSatisfy({ $0.count == 1 }),
      texts.allSatisfy({ $0.hasPrefix("{{") && $0.hasSuffix("}}") }),
      let low = values[names[0][0]].flatMap(Double.init),
      let high = values[names[1][0]].flatMap(Double.init), low > high
    else { return }
    throw .invalidArguments(names[1][0])
  }

  /// Whether a param's values are free text: a `text` param, or a list of them.
  private func isText(_ name: String) -> Bool {
    guard let spec = frontmatter.at(["params", name]) else { return false }
    let kind = spec["kind"]?.string ?? "text"
    let member = spec.at(["of", "kind"])?.string ?? "text"
    return kind == "text" || (kind == "list" && member == "text")
  }

  /// The names `text` refers to as `{{name}}`, in order.
  static func references(_ text: String) -> [String] {
    var names: [String] = []
    var rest = Substring(text)
    while let open = rest.firstRange(of: "{{"),
      let close = rest[open.upperBound...].firstRange(of: "}}")
    {
      names.append(String(rest[open.upperBound..<close.lowerBound]))
      rest = rest[close.upperBound...]
    }
    return names
  }
}
