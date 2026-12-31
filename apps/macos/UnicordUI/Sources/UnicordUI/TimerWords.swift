import Foundation
import UnicordService

/// A running session timer in words ("Timer States", "Menu Stale Timer Question"): how long it
/// has run on its row's line and on its Stop button, and the question Needs you asks once it has
/// run past `timers.max_open_hours`. Durations read as the boards write them: "1 h 05 min" on a
/// line, "1h 05m" on a button.
struct TimerWords {
  let locale: Locale
  let calendar: Calendar

  /// The timer as of `now`; `kept` says the person answered that it still runs.
  func running(_ timer: RunningTimer, now: Date, kept: Bool) -> TrackerRow.Running {
    let milliseconds = Int((now.timeIntervalSince1970 * 1000).rounded(.down))
    let elapsed = timer.elapsed(at: milliseconds)
    let stale = timer.stale(at: milliseconds)
    let hours = String(elapsed / 3600)
    return TrackerRow.Running(
      entry: timer.id,
      line: stale && !kept ? tr("Running · needs a check") : tr("Running · \(line(elapsed))"),
      elapsed: button(elapsed, whole: stale), stale: stale,
      question: tr("Running for \(hours) h · still running?"),
      started: started(timer.started, now: now))
  }

  /// "1 h 05 min", or "25 min" under an hour.
  func line(_ seconds: Int) -> String {
    let (hours, minutes) = (seconds / 3600, seconds / 60 % 60)
    guard hours > 0 else { return tr("\(String(minutes)) min") }
    return tr("\(String(hours)) h \(Self.padded(minutes)) min")
  }

  /// "1h 05m", "12m", or with `whole` the hours alone, "16h".
  func button(_ seconds: Int, whole: Bool) -> String {
    let (hours, minutes) = (seconds / 3600, seconds / 60 % 60)
    guard hours > 0 else { return tr("\(String(minutes))m") }
    guard !whole, minutes > 0 else { return tr("\(String(hours))h") }
    return tr("\(String(hours))h \(Self.padded(minutes))m")
  }

  /// "Started 07:25" in the locale's clock, with the weekday when it started on another day.
  func started(_ milliseconds: Int, now: Date) -> String {
    let start = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
    var clock = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar)
      .hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits)
    clock.timeZone = calendar.timeZone
    let time = start.formatted(clock)
    guard !calendar.isDate(start, inSameDayAs: now) else { return tr("Started \(time)") }
    var day = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar)
      .weekday(.abbreviated)
    day.timeZone = calendar.timeZone
    let weekday = start.formatted(day)
    return tr("Started \(weekday) \(time)")
  }

  static func padded(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
}
