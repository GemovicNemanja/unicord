/// A formula as parsed (`spec/format/expressions.md`, Grammar). Numbers and quantities keep the
/// decimal they spell, so evaluation reads what the file wrote.
public indirect enum Expression: Sendable, Equatable {
  case number(String)
  case quantity(String, unit: String)
  /// A string literal, without its quotes, a doubled quote read as one.
  case text(String)
  case bool(Bool)
  case null
  case name(String)
  /// `@slug` or `@self`, with the partition its brackets choose.
  case tracker(String, partition: Partition?)
  case list([Expression])
  case map([Member])
  case call(String, [Argument])
  case negate(Expression)
  case not(Expression)
  case binary(Operator, Expression, Expression)
  /// `.name` after a value: a path step, or a projection of a collection.
  case path(Expression, String)
  /// `[pred]` after a collection.
  case filter(Expression, Expression)

  public enum Partition: Sendable, Equatable {
    case all
    case matching(Expression)
  }

  public struct Member: Sendable, Equatable {
    public let key: String
    public let value: Expression
  }

  /// A call's argument: positional, or a keyword argument with its label.
  public struct Argument: Sendable, Equatable {
    public let label: String?
    public let value: Expression
  }

  public enum Operator: String, Sendable, CaseIterable {
    case or
    case and
    case equal = "=="
    case notEqual = "!="
    case less = "<"
    case lessOrEqual = "<="
    case greater = ">"
    case greaterOrEqual = ">="
    case isIn = "in"
    case contains
    case plus = "+"
    case minus = "-"
    case times = "*"
    case divided = "/"
    case power = "^"
  }

  /// The words that are never names.
  public static let words: Set<String> = [
    "and", "or", "not", "in", "contains", "true", "false", "null",
  ]

  /// The expression fully bracketed, as the format's expression fixtures show it:
  /// `(+ 1 (* 2 3))`, `(q 2 h)`, `(ema value (: alpha 0.1))`.
  public var bracketed: String {
    switch self {
    case .number(let text): return text
    case .quantity(let number, let unit): return "(q \(number) \(unit))"
    case .text(let text): return "'" + text.replacingOccurrences(of: "'", with: "''") + "'"
    case .bool(let value): return value ? "true" : "false"
    case .null: return "null"
    case .name(let name): return name
    case .tracker(let slug, nil): return "@" + slug
    case .tracker(let slug, .all?): return "(@ \(slug) all)"
    case .tracker(let slug, .matching(let key)?): return "(@ \(slug) (for \(key.bracketed)))"
    case .list(let items):
      return "(" + (["list"] + items.map(\.bracketed)).joined(separator: " ") + ")"
    case .map(let members):
      return "("
        + (["map"] + members.map { "(: \($0.key) \($0.value.bracketed))" })
        .joined(separator: " ") + ")"
    case .call(let name, let arguments):
      let parts = arguments.map { argument in
        argument.label.map { "(: \($0) \(argument.value.bracketed))" } ?? argument.value.bracketed
      }
      return "(" + ([name] + parts).joined(separator: " ") + ")"
    case .negate(let operand): return "(neg \(operand.bracketed))"
    case .not(let operand): return "(not \(operand.bracketed))"
    case .binary(let op, let left, let right):
      return "(\(op.rawValue) \(left.bracketed) \(right.bracketed))"
    case .path(let base, let name): return "(. \(base.bracketed) \(name))"
    case .filter(let base, let predicate): return "([] \(base.bracketed) \(predicate.bracketed))"
    }
  }
}

/// Why a formula does not parse: the diagnostic code (`formula_invalid` or `tsel_invalid`) and
/// the character offset where reading stopped.
public struct ExpressionError: Error, Sendable, Equatable {
  public let code: String
  public let offset: Int
}
