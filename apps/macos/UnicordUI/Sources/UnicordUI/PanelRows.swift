import Foundation

/// What one tracker's Today row shows, already in words: the view decides nothing from it.
public struct TrackerRow: Identifiable, Equatable, Sendable {
  /// The tracker's name, which the library's calls take.
  public let id: String
  public let title: String
  public let icon: String?
  /// The colour the tracker's file names, which picks its data hue (`TrackerGlyph.hue`).
  public let color: String?
  /// Today's value in words; nil shows as missing, never as zero.
  public let value: String?
  /// The row's lines under its name (`TodayLines`): the goals' progress or today's value with any
  /// problems, then the streak when the tracker shows one.
  public let lines: [String]
  /// How far the goal shown first has come, from 0 to 1, drawn as the ring; nil draws a tile, as
  /// for a tracker without a goal or one whose goal judges a level.
  public let fraction: Double?
  /// Whether the tracker has a goal today, which the Today label counts.
  public let hasGoal: Bool
  /// Whether today's goal is met, which folds the row into the "done" line.
  public let done: Bool
  /// The tracker's place among the trackers, which picks its data hue.
  public let place: Int
  public let actions: [Action]
  public let sensitive: Bool

  /// A one-tap action.
  public struct Action: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
  }
}

/// A problem the library reports: the file and the message.
public struct ProblemLine: Identifiable, Equatable, Sendable {
  public let id: String
  public let path: String
  public let message: String
  /// The file in the data folder, which the row opens in the person's editor.
  public let file: URL?
}

/// The appearance the app draws in: the Mac's, or always light or dark.
public enum AppearanceChoice: String, CaseIterable, Sendable {
  case system
  case light
  case dark

  /// The word the Appearance switch shows.
  public var title: String {
    switch self {
    case .system: tr("System")
    case .light: tr("Light")
    case .dark: tr("Dark")
    }
  }
}

/// What the panel asks the app to do outside it, so tests and snapshots pass their own.
public struct MenuEffects {
  /// Shows the data folder in the Finder.
  public var openDataFolder: () -> Void
  /// Opens a file in the person's default editor.
  public var openFile: (URL) -> Void
  /// Puts words on the pasteboard.
  public var copy: (String) -> Void
  /// Draws the app in an appearance.
  public var setAppearance: (AppearanceChoice) -> Void
  /// Opens the Templates window.
  public var openTemplates: () -> Void
  /// Opens the quick-log panel.
  public var openQuickLog: () -> Void
  /// Quits the app.
  public var quit: () -> Void

  /// The effects, each defaulting to doing nothing.
  public init(
    openDataFolder: @escaping () -> Void = {}, openFile: @escaping (URL) -> Void = { _ in },
    copy: @escaping (String) -> Void = { _ in },
    setAppearance: @escaping (AppearanceChoice) -> Void = { _ in },
    openTemplates: @escaping () -> Void = {}, openQuickLog: @escaping () -> Void = {},
    quit: @escaping () -> Void = {}
  ) {
    self.openDataFolder = openDataFolder
    self.openFile = openFile
    self.copy = copy
    self.setAppearance = setAppearance
    self.openTemplates = openTemplates
    self.openQuickLog = openQuickLog
    self.quit = quit
  }
}

/// The outcome of the last write from a row, shown under it.
public struct WriteOutcome: Equatable, Sendable {
  public let text: String
  public let failed: Bool
}
