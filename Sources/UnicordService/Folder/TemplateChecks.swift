import UnicordEngine
import UnicordFormat

/// What a use refuses before it writes anything, beyond each value's own check (`TemplateParam`;
/// `spec/format/template.md`, Params, On use): a text bound into an expression, where it would
/// read as code rather than as the text it is, or bound whole where a target or a schedule's
/// parameter would read it as a formula; and two ends of a `between` that the values given
/// reverse. Each is refused with `invalidArguments` naming the param. A text bound into a text
/// with `{…}` holes is marked, so binding writes each brace it holds as `{{`.
extension BuiltIn {
  /// The properties whose string value is an expression: every property `tracker.schema.json`
  /// and `dashboard.schema.json` type as `$defs/expression` or `$defs/dayPredicate`, and the
  /// string form of `$defs/where`. A goal's `between` is a pair of targets; a segment panel's is
  /// one expression, so only a `between` that is a string is one.
  static let expressionKeys: Set<String> = [
    "between", "due", "expr", "formula", "having", "of", "open_while", "satisfied", "scale",
    "unless", "valid", "value_of", "weight", "when", "where", "while",
  ]

  /// The properties whose members each name a formula, written as its string or as a map with
  /// `formula`: `computed` (a tracker's, a child's and a collection's), `metrics` and `define`.
  static let formulaMapKeys: Set<String> = ["computed", "define", "metrics"]

  /// The properties whose members are names, not properties: each member's value is what the
  /// name holds (the schemas' maps by name).
  static let namedMapKeys: Set<String> = formulaMapKeys.union([
    "children", "colors", "convert", "fields", "former_options", "goals", "groups", "items",
    "key_aliases", "labels", "map", "retired_options", "schedules", "successors", "units",
    "writes",
  ])

  /// The properties whose string is a target or a schedule's parameter, where a string that
  /// starts with `=` is an expression (`spec/format/judgement.md`). A panel mark's `value` is one
  /// too.
  static let targetKeys: Set<String> = [
    "after_last", "after_last_days", "at_least", "at_most", "between", "count", "days_meeting",
    "due_window_days", "every_days", "exactly", "lead", "start_value", "warn_at", "window_minutes",
  ]

  /// Refuses `values` where this settled template would write one unsafely, in its tracker, its
  /// registry, its collection and items, and its panels only when the use writes them, and
  /// returns it with each reference in a text with holes marked. `params` declares the values'
  /// kinds: the params of the template used, whose values these are.
  func checked(_ values: [String: String], writingPanels: Bool, params: Value?)
    throws(LibraryError) -> BuiltIn
  {
    var walk = Walk(template: self, values: values, params: params)
    let keys = ["tracker", "registry", "collection", "items"] + (writingPanels ? ["panels"] : [])
    for key in keys {
      guard let value = frontmatter[key] else { continue }
      try walk.check(value, at: key == "items" ? .named("items") : .property(key, under: nil))
    }
    let holes = walk.holes
    guard !holes.isEmpty else { return self }
    var marked = bytes
    for span in holes.sorted(by: { $0.lowerBound > $1.lowerBound }) {
      let text = String(decoding: marked[span], as: UTF8.self)
      let names = Self.references(text).filter { walk.isText($0) }
      var rewritten = text
      for name in Set(names) {
        rewritten = rewritten.replacing("{{\(name)}}", with: "{{\(name)\(Self.holeMark)}}")
      }
      marked.replaceSubrange(span, with: Array(rewritten.utf8))
    }
    guard let template = BuiltIn(pack: pack, file: "\(name).md", bytes: marked) else {
      throw .validationFailed("\(id): its holes leave a file that does not read")
    }
    return template
  }

  /// Where a value stands: under a property, with the property above it, or as what a name in a
  /// map by name holds.
  enum Position {
    case property(String, under: String?)
    case named(String)
  }

  struct Walk {
    let template: BuiltIn
    let values: [String: String]
    let params: Value?
    var holes: [Range<Int>] = []

    mutating func check(_ value: Value, at position: Position) throws(LibraryError) {
      if let text = value.string {
        try string(text, span: value.span, at: position)
        return
      }
      for member in value.members ?? [] where member.key == "between" {
        if let ends = member.value.items, ends.count == 2 { try ordered(ends) }
      }
      switch position {
      case .property(let key, _) where BuiltIn.namedMapKeys.contains(key):
        for member in value.members ?? [] { try check(member.value, at: .named(key)) }
      case .property(let key, _):
        for member in value.members ?? [] {
          try check(member.value, at: .property(member.key, under: key))
        }
      case .named(let map):
        // What a name holds is its definition, whose members are properties; an item's are
        // the values of its fields, which hold no expression.
        let under = map == "items" ? "items" : nil
        for member in value.members ?? [] {
          try check(
            member.value, at: under == nil ? .property(member.key, under: map) : .named(map))
        }
      }
      for item in value.items ?? [] {
        // A list's items stand where the list does, but a goal's `between` holds two targets.
        if case .property("between", let under) = position {
          try check(item, at: .property("target", under: under))
        } else {
          try check(item, at: position)
        }
      }
    }

    private mutating func string(_ text: String, span: Range<Int>, at position: Position)
      throws(LibraryError)
    {
      var expression = text.hasPrefix("= ")
      var holed = false
      var target = false
      switch position {
      case .property(let key, let under):
        expression = expression || BuiltIn.expressionKeys.contains(key)
        holed = key == "say" || key == "format" || (key == "label" && under == "on_each")
        target =
          key == "target" || BuiltIn.targetKeys.contains(key)
          || (key == "value" && under == "marks")
      case .named(let map):
        expression = expression || BuiltIn.formulaMapKeys.contains(map)
      }
      let names = BuiltIn.references(text).filter { isText($0) && values[$0] != nil }
      guard !names.isEmpty else { return }
      if expression { throw .invalidArguments(names[0]) }
      // A text bound whole where a target stands would read as a formula if it starts with `=`.
      let whole =
        text.hasPrefix("{{") && text.hasSuffix("}}") && names.count == 1
        && text == "{{\(names[0])}}"
      if target, whole,
        template.written(names[0], values[names[0]] ?? "").trimmingCharacters(in: .whitespaces)
          .hasPrefix("=")
      {
        throw .invalidArguments(names[0])
      }
      if holed { holes.append(span) }
    }

    /// Refuses two ends the values give that compare reversed: each end a number or a quantity,
    /// bound from its references, the two converted to one unit. An end that reads as neither,
    /// or two that do not convert, are left to the tracker's own checks.
    private func ordered(_ ends: [Value]) throws(LibraryError) {
      let names = ends.flatMap { $0.string.map(BuiltIn.references) ?? [] }
      guard let name = names.last, names.allSatisfy({ values[$0] != nil }) else { return }
      let read = ends.map { end -> (number: Double, unit: String?)? in
        if let number = end.number { return (number, nil) }
        guard let text = end.string,
          let bound = try? template.bind(text, values: values, raw: true)
        else { return nil }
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

    /// Whether a param's values are free text, as the template whose values these are declares
    /// it: a `text` param, or a list of them.
    func isText(_ name: String) -> Bool {
      guard let spec = (params ?? template.frontmatter["params"])?[name] else { return false }
      let kind = spec["kind"]?.string ?? "text"
      let member = spec.at(["of", "kind"])?.string ?? "text"
      return kind == "text" || (kind == "list" && member == "text")
    }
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
