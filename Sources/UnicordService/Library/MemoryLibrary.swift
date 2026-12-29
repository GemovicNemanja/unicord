import Foundation
import Synchronization

/// A library held in memory, for previews and tests. It writes nothing to disk. A logged line
/// adds its leading number, or one when it has none, to the tracker's value for today.
public final class MemoryLibrary: Library {
  private struct State {
    var trackers: [TrackerToday]
    var problems: [ProblemSummary]
    var templates: [TemplateSummary]
    var dashboards: [DashboardToday]
    var panelsTargets: [PanelsTarget] = []
    var actionLines: [String: [String: String]]
    var logged: [LoggedEntry] = []
    var listeners: [UUID: AsyncStream<Void>.Continuation] = [:]
  }

  private let folder: String
  private let day: String
  private let state: Mutex<State>

  /// - Parameters:
  ///   - actionLines: the line each action writes, by tracker slug and then action id.
  ///   - day: the logical day logged entries are written under, as `yyyy-mm-dd`.
  public init(
    folder: String = "/memory", day: String = "2026-01-01", trackers: [TrackerToday] = [],
    problems: [ProblemSummary] = [], templates: [TemplateSummary] = [],
    dashboards: [DashboardToday] = [], actionLines: [String: [String: String]] = [:]
  ) {
    self.folder = folder
    self.day = day
    self.state = Mutex(
      State(
        trackers: trackers, problems: problems, templates: templates, dashboards: dashboards,
        actionLines: actionLines))
  }

  /// Every entry logged so far, oldest first.
  public var logged: [LoggedEntry] { state.withLock { $0.logged } }

  public func snapshot() async -> LibrarySnapshot {
    state.withLock { LibrarySnapshot(folder: folder, trackers: $0.trackers, problems: $0.problems) }
  }

  public func log(tracker: String, line: String) async throws(LibraryError) -> LoggedEntry {
    let text = line.trimmingCharacters(in: .whitespaces)
    guard !text.isEmpty else { throw .invalidArguments("line") }
    guard !text.contains(where: \.isNewline) else {
      throw .validationFailed("an entry is one line")
    }
    let entry = try state.withLock { (state) throws(LibraryError) -> LoggedEntry in
      guard let index = state.trackers.firstIndex(where: { $0.slug == tracker }) else {
        throw .notFound(tracker)
      }
      Self.add(text, to: &state.trackers[index])
      let entry = LoggedEntry(tracker: tracker, line: text, day: day)
      state.logged.append(entry)
      return entry
    }
    notify()
    return entry
  }

  public func perform(action: String, tracker: String) async throws(LibraryError) -> LoggedEntry {
    let line = try state.withLock { (state) throws(LibraryError) -> String in
      guard let found = state.trackers.first(where: { $0.slug == tracker }) else {
        throw .notFound(tracker)
      }
      guard found.actions.contains(where: { $0.id == action }) else { throw .notFound(action) }
      return state.actionLines[tracker]?[action] ?? "1"
    }
    return try await log(tracker: tracker, line: line)
  }

  public func templates() async -> [TemplateSummary] {
    state.withLock { $0.templates }
  }

  public func dashboards() async -> [DashboardToday] {
    state.withLock { $0.dashboards }
  }

  public func useTemplate(_ id: String, params: [String: String]) async throws(LibraryError)
    -> String
  {
    try await useTemplate(id, params: params, panels: .none)
  }

  /// Where each use asked for its template's panels, in order.
  public func panelsTargets() -> [PanelsTarget] {
    state.withLock { $0.panelsTargets }
  }

  /// Uses a template as the folder library does; a new dashboard it asks for is listed with no
  /// panels, since this library computes none.
  public func useTemplate(_ id: String, params: [String: String], panels: PanelsTarget)
    async throws(LibraryError) -> String
  {
    let slug = try state.withLock { (state) throws(LibraryError) -> String in
      guard let template = state.templates.first(where: { $0.id == id }) else {
        throw .notFound(id)
      }
      for param in template.params where param.defaultValue == nil && params[param.name] == nil {
        throw .invalidArguments(param.name)
      }
      let base = Self.slug(template.name)
      var slug = base
      var suffix = 2
      while state.trackers.contains(where: { $0.slug == slug }) {
        slug = "\(base)-\(suffix)"
        suffix += 1
      }
      state.trackers.append(TrackerToday(slug: slug, name: template.name))
      state.panelsTargets.append(panels)
      if case .create(let title) = panels {
        state.dashboards.append(DashboardToday(name: Self.slug(title), title: title))
      }
      return slug
    }
    notify()
    return slug
  }

  public func changes() -> AsyncStream<Void> {
    let (stream, continuation) = AsyncStream.makeStream(
      of: Void.self, bufferingPolicy: .bufferingNewest(1))
    let key = UUID()
    state.withLock { $0.listeners[key] = continuation }
    continuation.onTermination = { [weak self] _ in
      self?.state.withLock { _ = $0.listeners.removeValue(forKey: key) }
    }
    return stream
  }

  private func notify() {
    let listeners = state.withLock { Array($0.listeners.values) }
    for listener in listeners { listener.yield() }
  }

  private static func add(_ line: String, to tracker: inout TrackerToday) {
    let lead = line.prefix { $0.isNumber || $0 == "." }
    let amount = Double(lead) ?? 1
    let total = (tracker.today?.number ?? 0) + amount
    let unit = tracker.today?.unit
    let number = total.formatted(.number.grouping(.never))
    tracker.today = TodayValue(
      text: unit.map { "\(number) \($0)" } ?? number, number: total, unit: unit)
  }

  private static func slug(_ name: String) -> String {
    let words = name.lowercased().split { !($0.isLetter || $0.isNumber) }
    return words.isEmpty ? "tracker" : words.joined(separator: "-")
  }
}

extension MemoryLibrary {
  /// A library with a few trackers and templates, for previews.
  public static func sample() -> MemoryLibrary {
    MemoryLibrary(
      folder: "/memory/sample", day: "2026-01-01",
      trackers: [
        TrackerToday(
          slug: "water", name: "Water", icon: "drop",
          today: TodayValue(text: "3 glass", number: 3, unit: "glass"),
          goal: GoalToday(label: "8 glass a day", fraction: 3.0 / 8.0, state: .open, streak: 4),
          actions: [ActionSummary(id: "glass", label: "+1 glass", oneTap: true)]),
        TrackerToday(
          slug: "focus", name: "Focus", icon: "timer", kind: .session,
          today: TodayValue(text: "1 h 30 min", number: 90, unit: "min"),
          goal: GoalToday(label: "2 h a day", fraction: 0.75, state: .open)),
        TrackerToday(
          slug: "stretch", name: "Stretch", icon: "checkmark",
          goal: GoalToday(label: "Every day", fraction: 0, state: .open, streak: 0),
          actions: [ActionSummary(id: "done", label: "Done", oneTap: true)]),
        TrackerToday(slug: "journal", name: "Journal", sensitive: true, problemCount: 1),
      ],
      problems: [
        ProblemSummary(
          path: "trackers/journal.md", code: "unknown_key",
          message: "This key is not part of the format.", severity: .warning)
      ],
      templates: [
        TemplateSummary(
          id: "habits/water@1", pack: "habits", name: "Water",
          summary: "Glasses of water a day.",
          params: [.init(name: "daily_goal", label: "Daily goal", defaultValue: "8")]),
        TemplateSummary(
          id: "habits/streak@1", pack: "habits", name: "Daily habit",
          summary: "Something done once a day.",
          params: [.init(name: "name", label: "Name")]),
      ],
      actionLines: ["water": ["glass": "1 glass"], "stretch": ["done": "done"]])
  }
}
