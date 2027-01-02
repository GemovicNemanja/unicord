import Foundation
import Synchronization
import UnicordService

/// What the Templates window asks to see of a template before it is used: the template, the
/// values asked, its own example lines, how many days of them, the dashboard its panels go to,
/// and whether each of the last seven days is wanted.
public struct PreviewRequest: Sendable, Equatable {
  public var template: String
  public var params: [String: String]
  public var lines: [String]
  public var days: Int
  /// The title of the dashboard its panels are added to; nil adds none.
  public var dashboard: String?
  public var week = false
}

/// A template as it would stand once used and logged with its own example lines: its tracker
/// today, its panels on a dashboard, and its value on each of the last seven days, nil for a day
/// with no entry. The engine computes every number; nothing here is read from the person's
/// folder.
public struct TemplatePreview: Sendable, Equatable {
  public var trackers: [TrackerToday]
  public var dashboards: [DashboardToday]
  public var week: [Double?] = []

  /// Whether the template's tracker is sensitive, which the window says as Private.
  public var sensitive: Bool { trackers.contains(where: \.sensitive) }
}

/// Computes previews in a disposable folder under `scratch`, removed before it
/// returns: the template used through the library, its example lines logged on earlier days with
/// gaps, and the folder read as of now. It never opens the person's data folder.
public struct TemplatePreviewer: Sendable {
  let templates: URL?
  let zone: TimeZone
  let now: @Sendable () -> Date
  let scratch: URL

  /// A previewer over the packs in `templates`, reading days in `zone` as of `now`, with its
  /// disposable folders under `scratch`.
  public init(
    templates: URL?, zone: TimeZone = .autoupdatingCurrent,
    now: @escaping @Sendable () -> Date = { Date() },
    scratch: URL = FileManager.default.temporaryDirectory
  ) {
    self.templates = templates
    self.zone = zone
    self.now = now
    self.scratch = scratch
  }

  /// The days back with no entry, so a chart shows its gaps.
  static func gap(_ back: Int) -> Bool { back % 7 == 4 || back % 10 == 1 }
  /// How many lines are logged on a day back, so the days differ.
  static func count(_ back: Int) -> Int { [3, 2, 4, 3, 1, 4, 2][back % 7] }

  /// The clock a `Mutex` holds, which the disposable library reads.
  final class Clock: Sendable {
    let milliseconds = Mutex(0)
    func set(_ date: Date) { milliseconds.withLock { $0 = Int(date.timeIntervalSince1970 * 1000) } }
    var value: Int { milliseconds.withLock { $0 } }
  }

  /// The preview `request` asks for, or nil when the template cannot be used with its values or
  /// the request was cancelled.
  public func preview(_ request: PreviewRequest) async -> TemplatePreview? {
    let files = FileManager.default
    let root = scratch.appending(
      path: "unicord-preview-\(UUID())", directoryHint: .isDirectory)
    defer { try? files.removeItem(at: root) }
    let clock = Clock()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let now = now()
    let today = calendar.startOfDay(for: now)
    // A past day's lines are written late in its evening, so each reads as that day's.
    func evening(_ back: Int) -> Date {
      back == 0 ? now : today.addingTimeInterval(Double(-back) * 86_400 + 84_600)
    }
    do {
      for folder in ["data", "local"] {
        try files.createDirectory(
          at: root.appending(path: folder), withIntermediateDirectories: true)
      }
      let library = try FolderLibrary(
        data: root.appending(path: "data"), local: root.appending(path: "local"),
        templates: templates, zone: zone.identifier, clock: { clock.value },
        random: SystemRandomNumberGenerator())
      clock.set(today.addingTimeInterval(Double(-request.days) * 86_400))
      let slug = try await library.useTemplate(
        request.template, params: request.params,
        panels: request.dashboard.map { .create(title: $0) } ?? .none)
      for back in (0..<request.days).reversed() where !Self.gap(back) && !request.lines.isEmpty {
        guard !Task.isCancelled else { return nil }
        clock.set(evening(back))
        for slot in 0..<Self.count(back) {
          // A line a switch that is off would refuse gives way to the next one.
          for offset in 0..<request.lines.count {
            let line = request.lines[(back + slot + offset) % request.lines.count]
            if case .written = await library.record(tracker: slug, line: line) { break }
          }
        }
      }
      var week: [Double?] = []
      if request.week {
        for back in (0..<7).reversed() {
          clock.set(evening(back))
          let tracker = await library.snapshot().trackers.first { $0.slug == slug }
          week.append(tracker?.today.map { $0.number ?? 1 })
        }
      }
      clock.set(now)
      let trackers = await library.snapshot().trackers
      return TemplatePreview(trackers: trackers, dashboards: await library.dashboards(), week: week)
    } catch {
      return nil
    }
  }
}
