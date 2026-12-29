extension Expression {
  /// Parses a formula by the grammar of `spec/format/expressions.md`. A quantity's unit resolves
  /// through `units`, the scopes in force where the formula is written. Static checks of names,
  /// functions and dimensions are not made here.
  public static func parse(_ text: String, units: UnitRegistry = .builtIn) throws(ExpressionError)
    -> Expression
  {
    var parser = ExpressionParser(Array(text), units: units)
    parser.spaces()
    let expression = try parser.or()
    parser.spaces()
    guard parser.atEnd else { throw parser.invalid() }
    return expression
  }
}

/// A recursive-descent reader over the formula's characters. Spaces matter where the grammar
/// writes them: around a binary `+` and `-`, and around the word operators.
struct ExpressionParser {
  private let text: [Character]
  private let units: UnitRegistry
  private var at = 0

  init(_ text: [Character], units: UnitRegistry) {
    self.text = text
    self.units = units
  }

  var atEnd: Bool { at >= text.count }

  func invalid(_ code: String = "formula_invalid") -> ExpressionError {
    ExpressionError(code: code, offset: at)
  }

  private func peek(_ offset: Int = 0) -> Character? {
    at + offset < text.count ? text[at + offset] : nil
  }

  /// Skips a run of spaces and says whether there was one.
  @discardableResult mutating func spaces() -> Bool {
    let start = at
    while peek() == " " { at += 1 }
    return at > start
  }

  private func starts(with literal: String, from index: Int? = nil) -> Bool {
    let from = index ?? at
    let chars = Array(literal)
    guard from + chars.count <= text.count else { return false }
    return Array(text[from..<from + chars.count]) == chars
  }

  /// A word operator at `at`, after spaces and followed by a space: ` and `, ` in `.
  private mutating func word(_ word: String) -> Bool {
    let start = at
    guard spaces(), starts(with: word + " ") else {
      at = start
      return false
    }
    at += word.count
    spaces()
    return true
  }

  private mutating func symbol(_ symbol: String) -> Bool {
    let start = at
    spaces()
    guard starts(with: symbol) else {
      at = start
      return false
    }
    at += symbol.count
    // A closing bracket keeps the spaces after it, which a binary `+` or `-` needs to see.
    if ![")", "]", "}"].contains(symbol) { spaces() }
    return true
  }

  private mutating func expect(_ symbol: String) throws(ExpressionError) {
    guard self.symbol(symbol) else { throw invalid() }
  }

  mutating func or() throws(ExpressionError) -> Expression {
    var left = try and()
    while word("or") { left = .binary(.or, left, try and()) }
    return left
  }

  private mutating func and() throws(ExpressionError) -> Expression {
    var left = try not()
    while word("and") { left = .binary(.and, left, try not()) }
    return left
  }

  private mutating func not() throws(ExpressionError) -> Expression {
    if starts(with: "not ") {
      at += 4
      spaces()
      return .not(try comparison())
    }
    return try comparison()
  }

  private mutating func comparison() throws(ExpressionError) -> Expression {
    let left = try add()
    guard let op = comparator() else { return left }
    let right = try add()
    if comparator() != nil { throw invalid() }
    return .binary(op, left, right)
  }

  private mutating func comparator() -> Expression.Operator? {
    for op in [
      Expression.Operator.equal, .notEqual, .lessOrEqual, .greaterOrEqual, .less, .greater,
    ]
    where symbol(op.rawValue) {
      return op
    }
    if word("in") { return .isIn }
    if word("contains") { return .contains }
    return nil
  }

  private mutating func add() throws(ExpressionError) -> Expression {
    var left = try multiply()
    while true {
      let start = at
      let before = spaces()
      guard let sign = peek(), sign == "+" || sign == "-" else {
        at = start
        return left
      }
      // A binary plus or minus takes a space on each side, since a slug holds hyphens.
      guard before, peek(1) == " " else { throw invalid() }
      at += 1
      spaces()
      left = .binary(sign == "+" ? .plus : .minus, left, try multiply())
    }
  }

  private mutating func multiply() throws(ExpressionError) -> Expression {
    var left = try unary()
    while true {
      if symbol("*") {
        left = .binary(.times, left, try unary())
      } else if symbol("/") {
        left = .binary(.divided, left, try unary())
      } else {
        return left
      }
    }
  }

  private mutating func unary() throws(ExpressionError) -> Expression {
    if peek() == "-" {
      at += 1
      return .negate(try power())
    }
    return try power()
  }

  private mutating func power() throws(ExpressionError) -> Expression {
    let base = try postfix()
    guard symbol("^") else { return base }
    return .binary(.power, base, try unary())
  }

  private mutating func postfix() throws(ExpressionError) -> Expression {
    var value = try primary()
    while true {
      if peek() == "." {
        at += 1
        value = .path(value, try name())
      } else if peek() == "[" {
        if case .tracker = value { throw invalid("tsel_invalid") }
        at += 1
        spaces()
        let predicate = try or()
        try expect("]")
        value = .filter(value, predicate)
      } else {
        return value
      }
    }
  }

  private mutating func primary() throws(ExpressionError) -> Expression {
    guard let next = peek() else { throw invalid() }
    if next.isASCII, next.isNumber { return try number() }
    switch next {
    case "'": return try string()
    case "@": return try tracker()
    case "(":
      at += 1
      spaces()
      let inner = try or()
      try expect(")")
      return inner
    case "[":
      at += 1
      let items = try sequence(until: "]") { (parser: inout Self) throws(ExpressionError) in
        try parser.or()
      }
      return .list(items)
    case "{":
      at += 1
      let members = try sequence(until: "}") {
        (parser: inout Self) throws(ExpressionError) -> Expression.Member in
        let key = try parser.name()
        try parser.expect(":")
        return Expression.Member(key: key, value: try parser.or())
      }
      guard Set(members.map(\.key)).count == members.count else { throw invalid() }
      return .map(members)
    default:
      let name = try name()
      switch name {
      case "true": return .bool(true)
      case "false": return .bool(false)
      case "null": return .null
      default: break
      }
      guard !Expression.words.contains(name) else { throw invalid() }
      guard peek() == "(" else { return .name(name) }
      at += 1
      let arguments = try sequence(until: ")") {
        (parser: inout Self) throws(ExpressionError) -> Expression.Argument in
        try parser.argument()
      }
      return .call(name, arguments)
    }
  }

  /// A keyword argument `name: expr`, or a positional one.
  private mutating func argument() throws(ExpressionError) -> Expression.Argument {
    let start = at
    if let label = try? name(), peek() == ":" {
      at += 1
      spaces()
      return Expression.Argument(label: label, value: try or())
    }
    at = start
    return Expression.Argument(label: nil, value: try or())
  }

  private mutating func sequence<Item>(
    until close: Character, _ item: (inout Self) throws(ExpressionError) -> Item
  ) throws(ExpressionError) -> [Item] {
    spaces()
    var items: [Item] = []
    if peek() == close {
      at += 1
      return items
    }
    while true {
      items.append(try item(&self))
      if symbol(",") { continue }
      try expect(String(close))
      return items
    }
  }

  mutating func name() throws(ExpressionError) -> String {
    guard let first = peek(), first.isASCII, first.isLowercase else { throw invalid() }
    var name = ""
    while let char = peek(), char.isASCII, char.isLowercase || char.isNumber || char == "_" {
      name.append(char)
      at += 1
    }
    return name
  }

  private mutating func number() throws(ExpressionError) -> Expression {
    var digits = ""
    while let char = peek(), char.isASCII, char.isNumber {
      digits.append(char)
      at += 1
    }
    if peek() == ".", let next = peek(1), next.isASCII, next.isNumber {
      digits.append(".")
      at += 1
      while let char = peek(), char.isASCII, char.isNumber {
        digits.append(char)
        at += 1
      }
    }
    // A letter right after the digits is neither a number nor a quantity: `1e3`, `1h30m`.
    if let char = peek(), char.isLetter || char == "_" { throw invalid() }
    if let unit = unit() { return .quantity(digits, unit: unit) }
    return .number(digits)
  }

  /// After a number and a space, the longest run without a space that resolves as a unit; `in`
  /// followed by `[`, a name or `@` is the membership operator instead.
  private mutating func unit() -> String? {
    var index = at
    guard index < text.count, text[index] == " " else { return nil }
    while index < text.count, text[index] == " " { index += 1 }
    var end = index
    while end < text.count, !" ,)]}".contains(text[end]) { end += 1 }
    guard end > index else { return nil }
    let run = String(text[index..<end])
    if run == "in" {
      var after = end
      while after < text.count, text[after] == " " { after += 1 }
      if after < text.count, text[after] == "[" || text[after] == "@" || text[after].isLowercase {
        return nil
      }
    }
    guard !["*", "/", "^"].contains(run.first), units.resolve(run) != nil else { return nil }
    at = end
    return run
  }

  private mutating func string() throws(ExpressionError) -> Expression {
    at += 1
    var value = ""
    while let char = peek() {
      at += 1
      guard char == "'" else {
        value.append(char)
        continue
      }
      guard peek() == "'" else { return .text(value) }
      value.append("'")
      at += 1
    }
    throw invalid()
  }

  private mutating func tracker() throws(ExpressionError) -> Expression {
    at += 1
    var slug = ""
    while let char = peek(), char.isASCII, char.isLowercase || char.isNumber || char == "-" {
      slug.append(char)
      at += 1
    }
    guard !slug.isEmpty else { throw invalid() }
    guard peek() == "[" else { return .tracker(slug, partition: nil) }
    at += 1
    spaces()
    if starts(with: "all") {
      at += 3
      guard symbol("]") else { throw invalid("tsel_invalid") }
      return .tracker(slug, partition: .all)
    }
    guard starts(with: "for:") else { throw invalid("tsel_invalid") }
    at += 4
    spaces()
    let key = try or()
    guard symbol("]") else { throw invalid("tsel_invalid") }
    return .tracker(slug, partition: .matching(key))
  }
}
