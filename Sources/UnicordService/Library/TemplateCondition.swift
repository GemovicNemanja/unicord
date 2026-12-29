/// A template's condition on its params (`spec/format/template.md`, Switches): terms `{{p}}`,
/// `!{{p}}`, `{{p}} == word` or `{{p}} != word`, joined by `and` and `or` with one space on each
/// side, `and` binding more tightly, without parentheses.
public struct TemplateCondition: Sendable, Equatable {
  struct Term: Sendable, Equatable {
    let name: String
    let negated: Bool
    /// `==` or `!=` with the word compared, or nil for a yes-or-no test.
    let comparison: String?
    let word: String

    func holds(_ values: [String: String]) -> Bool {
      let value = values[name] ?? ""
      switch comparison {
      case "==": return value == word
      case "!=": return value != word
      default: return negated == (value.isEmpty || value == "false")
      }
    }
  }

  /// The terms joined by `and`, each group joined to the next by `or`.
  let groups: [[Term]]

  /// The param its first term names, under which the Templates window shows the param it asks.
  public var name: String { groups[0][0].name }
  /// Every param its terms name, in the order written.
  public var names: [String] { groups.flatMap { $0.map(\.name) } }

  /// The condition `text` writes, or nil for a text of another form. A word ends at the next
  /// space, so the word compared may itself be `and` or `or`.
  public init?(_ text: String) {
    let words = text.trimmingCharacters(in: .whitespaces)
      .split(separator: " ", omittingEmptySubsequences: false).map(String.init)
    var groups: [[Term]] = [[]]
    var index = 0
    while true {
      guard index < words.count, let term = Self.term(words, at: &index) else { return nil }
      groups[groups.count - 1].append(term)
      guard index < words.count else { break }
      switch words[index] {
      case "and": break
      case "or": groups.append([])
      default: return nil
      }
      index += 1
    }
    self.groups = groups
  }

  /// The term starting at `words[index]`, moving `index` past it.
  static func term(_ words: [String], at index: inout Int) -> Term? {
    var first = Substring(words[index])
    let negated = first.hasPrefix("!")
    if negated { first = first.dropFirst() }
    guard first.hasPrefix("{{"), first.hasSuffix("}}"), first.count > 4 else { return nil }
    let name = String(first.dropFirst(2).dropLast(2))
    guard !name.contains(where: { $0 == "{" || $0 == "}" }) else { return nil }
    index += 1
    guard !negated, index + 1 < words.count, ["==", "!="].contains(words[index]),
      !words[index + 1].isEmpty
    else { return Term(name: name, negated: negated, comparison: nil, word: "") }
    index += 2
    return Term(name: name, negated: false, comparison: words[index - 2], word: words[index - 1])
  }

  /// Whether it holds over `values` by param name, a name missing from them being empty.
  public func holds(_ values: [String: String]) -> Bool {
    groups.contains { $0.allSatisfy { $0.holds(values) } }
  }
}
