/// Where one tracker's logical days start: a zone and the rollover, the time of day at which each
/// day begins. A day held by a log uses the `tz` and `rollover` the log carries; a day with no log
/// yet uses what a write at that moment would copy into a new one.
public struct DayBoundary: Hashable, Sendable {
  public let zone: Zone
  public let rollover: ClockTime

  public init(zone: Zone, rollover: ClockTime) {
    self.zone = zone
    self.rollover = rollover
  }

  /// The rollover a new log takes: the tracker's own `day.rollover`, else `time.day_starts_at`.
  public static func rollover(tracker: ClockTime?, settings: TimeSettings) -> ClockTime {
    tracker ?? settings.dayStartsAt
  }

  /// Today for one tracker: the logical day holding the clock's instant, in the zone
  /// `time.logical_day_zone` names. Each tracker has its own today, since rollovers differ.
  public static func today(
    at now: Instant, device: Zone, home: Zone?, rollover: ClockTime, settings: TimeSettings
  ) -> Day {
    let zone = settings.logicalDayZone.zone(device: device, home: home)
    return DayBoundary(zone: zone, rollover: rollover).day(containing: now)
  }

  /// The instants a logical day runs between: from the day at the rollover to the next day at
  /// the rollover. A rollover inside a gap starts the day at the first instant after the gap, and
  /// one inside an overlap at the earlier instant, so a day lasts 23, 24 or 25 hours, or half an
  /// hour less or more where the zone shifts by 30 minutes.
  public func window(of day: Day) -> DayWindow {
    DayWindow(start: start(of: day), end: start(of: day.adding(days: 1)))
  }

  /// The logical day whose window holds an instant.
  public func day(containing instant: Instant) -> Day {
    let clock = zone.wallClock(at: instant)
    var day = clock.time < rollover ? clock.day.adding(days: -1) : clock.day
    // A boundary moved by a gap or an overlap can put the instant one day either side of the
    // reading on the clock face; two steps cover every zone.
    for _ in 0..<2 {
      if instant < start(of: day) {
        day = day.adding(days: -1)
      } else if instant >= start(of: day.adding(days: 1)) {
        day = day.adding(days: 1)
      }
    }
    return day
  }

  /// The instant a clock written under a day's heading names. The clock falls on that date when it
  /// is not earlier than the rollover, else on the next date; it is read in its own offset when it
  /// carries one, else in the zone.
  public func resolve(_ clock: ClockTime, offsetSeconds: Int?, under day: Day)
    -> WallClockResolution
  {
    let date = clock < rollover ? day.adding(days: 1) : day
    guard let offsetSeconds else { return zone.resolve(date, clock) }
    return .exact(Instant(day: date, time: clock, offsetSeconds: offsetSeconds))
  }

  private func start(of day: Day) -> Instant {
    zone.resolve(day, rollover).settled
  }
}

/// A logical day's span of instants: from `start`, inclusive, to `end`, exclusive.
public struct DayWindow: Hashable, Sendable {
  public let start: Instant
  public let end: Instant

  public var milliseconds: Int { end.milliseconds - start.milliseconds }
}

/// Which zone decides today and the date a new entry is filed under (`time.logical_day_zone`).
public enum LogicalDayZone: String, CaseIterable, Sendable {
  /// The zone the device is in.
  case whereYouAre = "where_you_are"
  /// The zone written into the tracker's log when it was started.
  case homeZone = "home_zone"

  /// The zone today follows. A tracker with no log yet has no home zone and follows the device,
  /// as its first log will.
  public func zone(device: Zone, home: Zone?) -> Zone {
    switch self {
    case .whereYouAre: return device
    case .homeZone: return home ?? device
    }
  }
}

/// The settings the engine's time rules read, with values resolved by the settings reader.
public struct TimeSettings: Hashable, Sendable {
  /// `time.day_starts_at`.
  public var dayStartsAt: ClockTime
  /// `time.week_starts_on`.
  public var weekStartsOn: Weekday
  /// `time.logical_day_zone`.
  public var logicalDayZone: LogicalDayZone

  public init(dayStartsAt: ClockTime, weekStartsOn: Weekday, logicalDayZone: LogicalDayZone) {
    self.dayStartsAt = dayStartsAt
    self.weekStartsOn = weekStartsOn
    self.logicalDayZone = logicalDayZone
  }
}
