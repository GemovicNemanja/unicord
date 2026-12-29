import KeelJSONSchema
import UnicordService

/// One entry to record: the tracker's name and the line, in the entry grammar without `- `.
public struct EntryInput: Sendable, Equatable {
  public let tracker: String
  public let line: String

  public init(tracker: String, line: String) {
    self.tracker = tracker
    self.line = line
  }
}

/// One recorded entry's own outcome: what was written, or why it was not.
public struct EntryOutcome: Sendable, Equatable {
  public let tracker: String
  public let written: LoggedEntry?
  public let error: AnswerError?
}

/// The operations the command line and the MCP tools share, over one library. A sensitive tracker
/// is hidden: it is left out of every list, and naming it is refused as unknown (`PLAN.md` §7.4).
public struct Operations: Sendable {
  /// The most entries one `entry_record` call carries (`PLAN.md` §8.5).
  public static let maxEntries = 50

  let library: (any Library)?
  let failure: LibraryError

  public init(library: any Library) {
    self.library = library
    failure = .dataFolderUnavailable("")
  }

  /// Operations over a folder that did not open: every call answers with `failure`.
  public init(unavailable failure: LibraryError) {
    library = nil
    self.failure = failure
  }

  /// The answer of `--version --json`: the product version as the result.
  public static func version(_ version: String) -> Answer<String> {
    Answer(version, result: ["version": .string(version)])
  }

  func visible(_ library: any Library) async -> [TrackerToday] {
    await library.snapshot().trackers.filter { !$0.sensitive }
  }

  /// Every tracker the caller can see, with its actions, problems and today's numbers.
  public func trackerList() async -> Answer<[TrackerToday]> {
    guard let library else { return Answer(AnswerError(failure)) }
    let trackers = await visible(library)
    return Answer(trackers, result: ["trackers": .array(trackers.map { Self.row($0, full: true) })])
  }

  /// Today's value and goal state of every tracker the caller can see.
  public func today() async -> Answer<[TrackerToday]> {
    guard let library else { return Answer(AnswerError(failure)) }
    let trackers = await visible(library)
    return Answer(
      trackers, result: ["trackers": .array(trackers.map { Self.row($0, full: false) })])
  }

  /// Appends each entry under today's heading of its tracker; each gets its own outcome, so one
  /// bad entry never blocks the rest.
  public func entryRecord(_ entries: [EntryInput]) async -> Answer<[EntryOutcome]> {
    guard !entries.isEmpty else {
      return Answer(AnswerError("invalid_arguments", field: "/entries"))
    }
    guard entries.count <= Self.maxEntries else {
      return Answer(AnswerError("batch_too_large", details: ["max": .integer(Self.maxEntries)]))
    }
    guard let library else { return Answer(AnswerError(failure)) }
    let names = Set(await visible(library).map(\.slug))
    var outcomes: [EntryOutcome] = []
    for (index, entry) in entries.enumerated() {
      guard names.contains(entry.tracker) else {
        let error = AnswerError("reference_unknown", field: "/entries/\(index)/tracker")
        outcomes.append(EntryOutcome(tracker: entry.tracker, written: nil, error: error))
        continue
      }
      switch await library.record(tracker: entry.tracker, line: entry.line) {
      case .written(let written):
        outcomes.append(EntryOutcome(tracker: entry.tracker, written: written, error: nil))
      case .refused(let error, let diagnostics):
        let field = "/entries/\(index)/" + (error.code == "not_found" ? "tracker" : "line")
        let refused = AnswerError(
          error, unknown: "reference_unknown", field: field, diagnostics: diagnostics)
        outcomes.append(EntryOutcome(tracker: entry.tracker, written: nil, error: refused))
      }
    }
    return Answer(outcomes, result: ["results": .array(outcomes.map(Self.row))])
  }

  /// The built-in templates.
  public func templateList() async -> Answer<[TemplateSummary]> {
    guard let library else { return Answer(AnswerError(failure)) }
    let templates = await library.templates()
    return Answer(templates, result: ["templates": .array(templates.map(Self.row))])
  }

  /// Creates a tracker from a template, and returns the new tracker's name, or nil when the
  /// tracker is sensitive, which the caller cannot see (`PLAN.md` §7.4).
  public func templateUse(_ template: String, params: [String: String]) async -> Answer<String?> {
    guard let library else { return Answer(AnswerError(failure)) }
    do {
      let name = try await library.useTemplate(template, params: params)
      guard await visible(library).contains(where: { $0.slug == name }) else {
        // The tracker is private: say it was made, never what it is (PLAN.md §7.4).
        return Answer(
          nil,
          result: [
            "hidden": .bool(true),
            "note": .string("The tracker was created. It is private, so agents can't see it."),
          ])
      }
      return Answer(name, result: ["tracker": .text(name)])
    } catch {
      let field: String
      if case .invalidArguments(let param) = error {
        field = "/params/\(param)"
      } else {
        field = "/template"
      }
      return Answer(AnswerError(error, field: field))
    }
  }

  static func row(_ tracker: TrackerToday, full: Bool) -> JSON {
    var row: [String: JSON] = ["name": .text(tracker.slug), "title": .text(tracker.name)]
    if let today = tracker.today {
      var value: [String: JSON] = ["text": .text(today.text)]
      value["number"] = .finite(today.number)
      if let unit = today.unit { value["unit"] = .text(unit) }
      row["today"] = .object(value)
    }
    if let goal = tracker.goal {
      var state: [String: JSON] = [
        "label": .text(goal.label), "state": .string(goal.state.rawValue),
      ]
      state["fraction"] = .finite(goal.fraction)
      if let streak = goal.streak { state["streak"] = .integer(streak) }
      row["goal"] = .object(state)
    }
    guard full else { return .object(row) }
    row["kind"] = .string(tracker.kind.rawValue)
    if !tracker.actions.isEmpty {
      row["actions"] = .array(
        tracker.actions.map { .object(["id": .text($0.id), "label": .text($0.label)]) })
    }
    if tracker.problemCount > 0 { row["problems"] = .integer(tracker.problemCount) }
    if tracker.leftOut { row["left_out"] = .bool(true) }
    if let schema = tracker.schema { row["schema"] = Self.row(schema) }
    return .object(row)
  }

  /// A tracker's schema for an agent: the value, the fields in order, the timing and examples.
  static func row(_ schema: TrackerSchema) -> JSON {
    func field(_ field: TrackerSchema.Field) -> JSON {
      var row: [String: JSON] = ["name": .text(field.name), "kind": .text(field.kind)]
      if let unit = field.unit { row["unit"] = .text(unit) }
      row["min"] = .finite(field.min)
      row["max"] = .finite(field.max)
      if let options = field.options { row["options"] = .array(options.map(JSON.text)) }
      if field.required { row["required"] = .bool(true) }
      return .object(row)
    }
    var row: [String: JSON] = ["timing": .string(schema.timing)]
    if let value = schema.value { row["value"] = field(value) }
    if !schema.fields.isEmpty { row["fields"] = .array(schema.fields.map(field)) }
    if !schema.examples.isEmpty { row["examples"] = .array(schema.examples.map(JSON.text)) }
    return .object(row)
  }

  static func row(_ outcome: EntryOutcome) -> JSON {
    var row: [String: JSON] = ["tracker": .text(outcome.tracker)]
    if let written = outcome.written {
      row["outcome"] = .string("created")
      row["line"] = .text(written.line)
      row["day"] = .string(written.day)
      if let value = written.value {
        row["value"] = .finite(value.number)
        if let unit = value.unit { row["unit"] = .text(unit) }
        row["counted"] = .finite(value.counted)
        if let status = value.status { row["status"] = .string(status) }
      }
      if !written.warnings.isEmpty {
        row["warnings"] = .array(written.warnings.map(AnswerError.json))
      }
    } else {
      row["outcome"] = .string("invalid")
      if let error = outcome.error { row["error"] = error.json }
    }
    return .object(row)
  }

  static func row(_ template: TemplateSummary) -> JSON {
    var row: [String: JSON] = [
      "id": .text(template.id), "pack": .text(template.pack), "name": .text(template.name),
      "summary": .text(template.summary),
    ]
    if !template.params.isEmpty {
      row["params"] = .array(
        template.params.map { param in
          var item: [String: JSON] = ["name": .text(param.name), "label": .text(param.label)]
          if let value = param.defaultValue { item["default"] = .text(value) }
          if let kind = param.kind { item["kind"] = .text(kind) }
          if let unit = param.unit { item["unit"] = .text(unit) }
          if !param.options.isEmpty { item["options"] = .array(param.options.map { .text($0) }) }
          if param.optional { item["optional"] = .bool(true) }
          if let condition = param.askIf { item["ask_if"] = .text(condition) }
          return .object(item)
        })
    }
    if let base = template.presetOf { row["preset_of"] = .text(base) }
    return .object(row)
  }
}
