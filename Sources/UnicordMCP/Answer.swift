import Foundation
import KeelJSONSchema
import KeelText
import UnicordService

/// A refused call: its code from `spec/mcp/errors.json`, with that code's message and
/// `retryable`.
public struct AnswerError: Sendable, Equatable, Error {
  public let code: String
  public let message: String
  public let retryable: Bool
  /// A JSON pointer into the call's arguments, at the argument the error is about.
  public let field: String?
  let details: [String: JSON]?
  /// The format diagnostics behind a refused write, in Keel's diagnostic shape.
  public let diagnostics: [EntryDiagnostic]

  init(
    _ code: String, field: String? = nil, details: [String: JSON]? = nil,
    diagnostics: [EntryDiagnostic] = []
  ) {
    let entry = ErrorRegistry.entry(code)
    self.code = entry.code
    message = entry.message
    retryable = entry.retryable
    self.field = field
    self.details = details
    self.diagnostics = diagnostics
  }

  /// The error a library failure maps to, with the details its code requires.
  init(
    _ failure: LibraryError, unknown: String = "not_found", field: String? = nil,
    diagnostics: [EntryDiagnostic] = []
  ) {
    switch failure {
    case .notFound: self.init(unknown, field: field)
    case .validationFailed where !diagnostics.isEmpty:
      self.init(failure.code, field: field, diagnostics: diagnostics)
    case .dataFolderUnavailable(let why):
      // A folder whose devices are known but not this Mac's is device_unknown (local.md).
      let reason = why == "device_unknown" ? "device_unknown" : "missing"
      self.init(failure.code, details: ["reason": .string(reason)])
    case .storageFailed(let path):
      self.init(
        failure.code,
        details: ["reason": .string("io"), "path": .string(path.isEmpty ? "." : path)])
    case .invalidArguments, .validationFailed, .nameUnavailable, .folderBusy, .writeOvertaken:
      self.init(failure.code, field: field)
    }
  }

  var json: JSON {
    var members: [String: JSON] = [
      "code": .string(code), "message": .string(message), "retryable": .bool(retryable),
    ]
    if let field { members["field"] = .string(field) }
    if let details { members["details"] = .object(details) }
    if !diagnostics.isEmpty { members["diagnostics"] = .array(diagnostics.map(Self.json)) }
    return .object(members)
  }

  static func json(_ diagnostic: EntryDiagnostic) -> JSON {
    var members: [String: JSON] = [
      "code": .string(diagnostic.code), "message": .string(diagnostic.message),
      "severity": .string(diagnostic.severity.rawValue),
    ]
    if let part = diagnostic.part { members["part"] = .text(part) }
    if let fix = diagnostic.fix { members["fix"] = .text(fix) }
    return .object(members)
  }
}

/// What an operation returns: its typed value or its error, and the envelope (`PLAN.md` §8.4)
/// that `--json` prints and the matching tool returns as `structuredContent`.
public struct Answer<Value: Sendable>: Sendable {
  public let value: Value?
  public let error: AnswerError?
  let envelope: [String: JSON]

  init(_ value: Value, result: [String: JSON]) {
    self.value = value
    error = nil
    envelope = ["ok": .bool(true), "result": .object(result)]
  }

  init(_ error: AnswerError) {
    value = nil
    self.error = error
    envelope = ["ok": .bool(false), "error": error.json]
  }

  /// The envelope as one line of compact JSON with its members sorted.
  public var json: String { JSON.object(envelope).compact }
}

extension JSON {
  // Compact JSON with sorted members, the bytes the stdio loop writes for the same value.
  var compact: String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
  }

  // Text from files, made inert (PLAN.md §8.4).
  static func text(_ value: String) -> JSON { .string(InertText.escape(value)) }

  // A number, or nil for one JSON cannot hold, so that member is left out.
  static func finite(_ value: Double?) -> JSON? {
    guard let value, value.isFinite else { return nil }
    return value == value.rounded() && abs(value) < 1e15 ? .integer(Int(value)) : .number(value)
  }
}

// The error registry, compiled in from spec/mcp/errors.json through this folder's link.
enum ErrorRegistry {
  struct Entry {
    let code: String
    let message: String
    let retryable: Bool
  }

  static let entries: [String: Entry] = {
    guard case .object(let root)? = try? JSON(parsing: PackageResources.errors_json),
      case .array(let codes)? = root["codes"]
    else { return [:] }
    var entries: [String: Entry] = [:]
    for case .object(let item) in codes {
      guard case .string(let code)? = item["code"], case .string(let message)? = item["message"],
        case .bool(let retryable)? = item["retryable"]
      else { continue }
      entries[code] = Entry(code: code, message: message, retryable: retryable)
    }
    return entries
  }()

  // The registry's entry for `code`, or internal_error's for a code it does not hold.
  static func entry(_ code: String) -> Entry {
    entries[code] ?? entries["internal_error"]
      ?? Entry(code: "internal_error", message: "internal_error", retryable: false)
  }
}
