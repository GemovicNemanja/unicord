import Foundation
import KeelSettings
import UnicordEngine
import UnicordStore

extension SettingsRead {
  /// The value in force of a preference about `tracker` on behalf of `agent`
  /// (`spec/settings/README.md`, Combining scopes): `trackers.<tracker>`, then `clients.<agent>`,
  /// then the global line, then the default, each counting only for a key that takes it. Nil for a
  /// key the catalogue lacks and for a protected key, whose value in force is the protected flow's.
  func value(_ name: String, tracker: String? = nil, agent: String? = nil) -> SettingValue? {
    guard let key = Self.catalogue?[name], key.keyClass == .preference else { return nil }
    let scopes = [tracker.map(Scope.tracker), agent.map(Scope.agent), .global].compactMap { $0 }
    let groups =
      key.combine == .smallest ? [["agent"], ["global"]] : [["tracker", "agent", "global"]]
    return key.value(in: groups) { scope in
      scopes.first { $0.name == scope }.flatMap { values[$0]?[name] }
    }
  }

  /// The text or enum value in force, as `value(_:tracker:agent:)` gives it.
  func word(_ name: String, tracker: String? = nil) -> String? {
    if case .text(let text)? = value(name, tracker: tracker) { text } else { nil }
  }

  /// `time.day_starts_at`: where a day starts for a tracker that writes no `day.rollover`.
  var dayStartsAt: ClockTime {
    word("time.day_starts_at").flatMap { ClockTime($0) } ?? TrackerRules.defaultRollover
  }

  /// `timers.max_open_hours` in force for one tracker: after how many hours its running timer is
  /// stale.
  func maxOpenHours(for tracker: String) -> Int {
    if case .integer(let hours)? = value("timers.max_open_hours", tracker: tracker) { return hours }
    return OpenSession.defaultMaxOpenHours
  }

  /// The `judgement.*` rules in force for one tracker, its own file's keys beating each, and
  /// `time.week_starts_on`, which its goals, streaks and panels take when none writes
  /// `week_start`.
  func judgement(for tracker: String) -> JudgementSettings {
    let rule = { (name: String) in word("judgement." + name, tracker: tracker) ?? "" }
    var settings = JudgementSettings.defaults
    settings.firstPartialPeriod =
      .init(rawValue: rule("first_partial_period")) ?? settings.firstPartialPeriod
    settings.prorateExcused = .init(rawValue: rule("prorate_excused")) ?? settings.prorateExcused
    settings.backfillsInStreaks =
      .init(rawValue: rule("backfills_in_streaks")) ?? settings.backfillsInStreaks
    settings.weekStartsOn =
      word("time.week_starts_on").flatMap { Weekday(word: $0) } ?? settings.weekStartsOn
    return settings
  }
}

extension FolderLibrary {
  /// The settings file read again after the last read this library made, which stands for what
  /// the new read refuses (`spec/settings/README.md`, Reading a file). A data folder that is not
  /// there reads no file and changes nothing.
  func settings() -> SettingsRead {
    let last = state.withLock { $0.settings }
    guard FileManager.default.fileExists(atPath: data.path) else { return last ?? SettingsRead() }
    let read = SettingsRead.read(folder: data, after: last)
    state.withLock { $0.settings = read }
    return read
  }
}
