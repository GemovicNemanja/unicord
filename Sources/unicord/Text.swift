import Foundation
import UnicordMCP
import UnicordService

// The text a person reads without --json; its form is no contract (spec/mcp/cli.md, Output).
enum Text {
  static let none = "No trackers yet.\n"

  static func listRow(_ tracker: TrackerToday) -> String {
    var parts = [tracker.name, tracker.kind.rawValue]
    if !tracker.actions.isEmpty {
      parts.append("actions: " + tracker.actions.map(\.id).joined(separator: ", "))
    }
    if tracker.leftOut { parts.append("not read") }
    if tracker.problemCount > 0 {
      parts.append(tracker.problemCount == 1 ? "1 problem" : "\(tracker.problemCount) problems")
    }
    return "\(tracker.slug)  " + parts.joined(separator: " · ") + "\n"
  }

  static func todayRow(_ tracker: TrackerToday) -> String {
    var parts = [tracker.today?.text ?? "—"]
    if let goal = tracker.goal {
      parts.append("\(goal.label): \(goal.state.rawValue)")
      if let streak = goal.streak { parts.append("streak \(streak)") }
    }
    return "\(tracker.slug)  " + parts.joined(separator: " · ") + "\n"
  }

  static func logged(_ entry: LoggedEntry) -> String {
    "\(entry.tracker) \(entry.day): \(entry.line)\n"
  }

  /// A refused entry for a person: each diagnostic's message, the part it is about and its fix,
  /// else the error's message.
  /// A failed command's error as a person reads it, naming the template param it is about.
  static func failure(_ error: AnswerError) -> String {
    var text = forPerson(error.message)
    if let field = error.field, field.hasPrefix("/params/") {
      text += " The param is \(field.dropFirst("/params/".count))."
    }
    return text + "\n"
  }

  static func refusal(_ error: AnswerError) -> String {
    guard !error.diagnostics.isEmpty else { return error.message + "\n" }
    return error.diagnostics.map { diagnostic in
      var text = diagnostic.message
      if let part = diagnostic.part { text += " (\(part))" }
      if let fix = diagnostic.fix { text += " Write \(fix)." }
      return "Not written: " + text + "\n"
    }.joined()
  }

  /// An error's message as a person reads it: what the registry tells an agent to tell the
  /// person, said to the person.
  static func forPerson(_ message: String) -> String {
    if let range = message.range(of: " Tell the person to ") {
      let rest = message[range.upperBound...]
      return message[..<range.lowerBound] + " " + rest.prefix(1).uppercased() + rest.dropFirst()
    }
    return message.replacingOccurrences(of: " Tell the person.", with: "")
  }

  static func templateRow(_ template: TemplateSummary) -> String {
    var parts = [template.name, template.summary]
    if !template.params.isEmpty {
      let params = template.params.map { param in
        param.defaultValue.map { "\(param.name)=\($0)" } ?? param.name
      }
      parts.append("params: " + params.joined(separator: ", "))
    }
    return "\(template.id)  " + parts.joined(separator: " · ") + "\n"
  }
}
