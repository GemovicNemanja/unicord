import UnicordEngine
import UnicordFormat

/// What a use refuses before it writes anything, beyond each value's own check (`TemplateParam`;
/// `spec/format/template.md`, Params): a text bound into an expression, where it would read as
/// code rather than as the text it is, or holding a brace inside a text with `{…}` holes; and two
/// ends of a `between` that the values given reverse. Each is refused with `invalidArguments`
/// naming the param.
extension BuiltIn {
  /// The keys whose string value is an expression: every property `tracker.schema.json` and
  /// `dashboard.schema.json` type as `$defs/expression` or `$defs/dayPredicate`, and the string
  /// form of `$defs/where`. A goal's `between` is a pair of targets; a segment panel's is one
  /// expression, so only a `between` that is a string is one.
  static let expressionKeys: Set<String> = [
    "between", "due", "expr", "formula", "having", "of", "open_while", "satisfied", "scale",
    "unless", "valid", "value_of", "weight", "when", "where", "while",
  ]

  /// The keys whose members' string values are expressions: `computed` (a tracker's, a child's
  /// and a collection's), `metrics` and `define`, each also written as a map with `formula`.
  static let formulaMapKeys: Set<String> = ["computed", "define", "metrics"]

  /// The keys whose text holds `{…}` holes read as expressions: a rule's `say`, a `format`, and a
  /// label (`spec/format/expressions.md`).
  static let holeKeys: Set<String> = ["format", "label", "say"]

  /// Refuses `values` where this settled template would write one unsafely: in its tracker, its
  /// registry, its collection and items, and its panels only when the use writes them.
  func refuseUnsafe(_ values: [String: String], writingPanels: Bool) throws(LibraryError) {
    let keys = ["tracker", "registry", "collection", "items"] + (writingPanels ? ["panels"] : [])
    for key in keys {
      if let value = frontmatter[key] { try check(value, key: key, under: nil, values) }
    }
  }

  private func check(
    _ value: Value, key: String?, under parent: String?, _ values: [String: String]
  ) throws(LibraryError) {
    if let text = value.string {
      let expression =
        text.hasPrefix("= ") || parent.map(Self.formulaMapKeys.contains) == true
        || key.map(Self.expressionKeys.contains) == true
      let holes = key.map(Self.holeKeys.contains) == true
      for name in Self.references(text) where isText(name) {
        guard let value = values[name] else { continue }
        if expression || (holes && written(name, value).contains(where: { "{}".contains($0) })) {
          throw .invalidArguments(name)
        }
      }
      return
    }
    for member in value.members ?? [] {
      if member.key == "between", let ends = member.value.items, ends.count == 2 {
        try ordered(ends, values)
      }
      try check(member.value, key: member.key, under: key, values)
    }
    for item in value.items ?? [] {
      // A list's items stand where the list does, but a goal's `between` holds two targets.
      try check(item, key: key == "between" ? nil : key, under: parent, values)
    }
  }

  /// Refuses two ends the values give that compare reversed: each end a number or a quantity,
  /// bound from its references, the two converted to one unit. An end that reads as neither, or
  /// two that do not convert, are left to the tracker's own checks.
  private func ordered(_ ends: [Value], _ values: [String: String]) throws(LibraryError) {
    let names = ends.flatMap { $0.string.map(Self.references) ?? [] }
    guard let name = names.last, names.allSatisfy({ values[$0] != nil }) else { return }
    let read = ends.map { end -> (number: Double, unit: String?)? in
      if let number = end.number { return (number, nil) }
      guard let text = end.string, let bound = try? bind(text, values: values, raw: true) else {
        return nil
      }
      if let number = Reading.decimal(bound) { return (number, nil) }
      let parts = bound.split(separator: " ").map(String.init)
      guard parts.count == 2, let number = Reading.decimal(parts[0]) else { return nil }
      return (number, parts[1])
    }
    guard let low = read[0], let high = read[1], (low.unit == nil) == (high.unit == nil) else {
      return
    }
    var lower = low.number
    if let from = low.unit, let to = high.unit, from != to {
      guard let converted = UnitRegistry.builtIn.convert(low.number, from: from, to: to) else {
        return
      }
      lower = converted
    }
    if lower > high.number { throw .invalidArguments(name) }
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
