import KeelFixtures
import KeelYAML

@testable import UnicordFormat

/// A read outcome as `spec/format/README.md` (Fixtures, The read outcome) writes it, and the
/// differences between it and a case's expectation.
enum ReadOutcome {
  /// What differs between a read and the outcome a case expects: diagnostics compared as a set by
  /// the members the case lists, the frontmatter as JSON, and the body's span. Every diagnostic,
  /// listed or reported, must be located, because matching by listed members alone would let a case
  /// that leaves out `line` and `column` pass.
  static func mismatches(_ read: FileRead, _ expected: JSONValue) -> [String] {
    var found: [String] = []
    let reported = read.diagnostics.map(json(of:))
    let listed = expected["diagnostics"]?.array ?? []
    for diagnostic in listed where !isLocated(diagnostic) {
      found.append("expected diagnostic lists no line and column from 1: \(diagnostic)")
    }
    for diagnostic in reported where !isLocated(diagnostic) {
      found.append("reported diagnostic has no line and column from 1: \(diagnostic)")
    }
    if reported.count != listed.count {
      found.append("reported \(reported.count) diagnostics, expected \(listed.count): \(reported)")
    }
    var unmatched = reported
    for diagnostic in listed {
      guard let members = diagnostic.object,
        let index = unmatched.firstIndex(where: { matches($0, members) })
      else {
        found.append("no reported diagnostic matches \(diagnostic); reported \(reported)")
        continue
      }
      unmatched.remove(at: index)
    }
    let frontmatter = read.frontmatter.map(json(of:))
    if frontmatter != expected["frontmatter"] {
      let wanted = String(describing: expected["frontmatter"])
      found.append("frontmatter \(String(describing: frontmatter)), expected \(wanted)")
    }
    let body = read.body.map(json(of:))
    if body != expected["body"] {
      found.append(
        "body \(String(describing: body)), expected \(String(describing: expected["body"]))")
    }
    return found
  }

  /// Whether a diagnostic as the manifests write it has a `line` and a `column`, each counted from
  /// 1 (`spec/format/README.md`, Diagnostics).
  static func isLocated(_ diagnostic: JSONValue) -> Bool {
    guard let line = diagnostic["line"]?.integer, let column = diagnostic["column"]?.integer else {
      return false
    }
    return line >= 1 && column >= 1
  }

  /// Whether a reported diagnostic holds every member a case lists, with the same value.
  static func matches(_ reported: JSONValue, _ members: [String: JSONValue]) -> Bool {
    members.allSatisfy { name, value in reported[name] == value }
  }

  /// A diagnostic as the manifests write it.
  static func json(of diagnostic: Diagnostic) -> JSONValue {
    var members: [String: JSONValue] = [
      "code": .string(diagnostic.code.rawValue), "severity": .string(diagnostic.severity.rawValue),
      "message": .string(diagnostic.message), "file": .string(diagnostic.file),
      "span": json(of: diagnostic.span), "line": .integer(diagnostic.line),
      "column": .integer(diagnostic.column),
    ]
    if let pointer = diagnostic.pointer { members["pointer"] = .string(pointer) }
    if let fix = diagnostic.fix {
      let edits = fix.edits.map { edit -> JSONValue in
        .object(["span": json(of: edit.span), "text": .string(edit.text)])
      }
      members["fix"] = .object(["safety": .string(fix.safety.rawValue), "edits": .array(edits)])
    }
    return .object(members)
  }

  /// A span as the manifests write it.
  static func json(of span: Range<Int>) -> JSONValue {
    .object(["start": .integer(span.lowerBound), "end": .integer(span.upperBound)])
  }

  /// A node's value as JSON: an integral number that fits `Int` is an integer, as `JSONValue`
  /// reads one, so numbers compare by value.
  static func json(of node: YAMLNode) -> JSONValue {
    switch node.value {
    case .null: return .null
    case .bool(let value): return .bool(value)
    case .integer(let value): return .integer(value)
    case .number(let value):
      if value == value.rounded(), let integer = Int(exactly: value) { return .integer(integer) }
      return .number(value)
    case .string(let value): return .string(value)
    case .sequence(let items): return .array(items.map(json(of:)))
    case .mapping(let entries):
      var members: [String: JSONValue] = [:]
      for entry in entries { members[entry.key] = json(of: entry.value) }
      return .object(members)
    }
  }
}

/// The value, or a failure naming what the case lacks.
func need<T>(_ value: T?, _ what: String = "a value the case needs") throws -> T {
  guard let value else { throw Unexpected("missing \(what)") }
  return value
}

/// A test's own failure, with what it found.
struct Unexpected: Error, CustomStringConvertible {
  let description: String
  init(_ description: String) { self.description = description }
}
