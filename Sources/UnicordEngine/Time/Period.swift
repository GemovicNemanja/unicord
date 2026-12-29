/// The periods goals, streaks and series group days into.
public enum Period: String, CaseIterable, Sendable {
  case day
  case week
  case month
  case quarter
  case year
  case lifetime
}

/// A month and day of the month, written `MM-DD`, at which a year starts.
public struct MonthDay: Hashable, Sendable {
  public let month: Int
  public let day: Int

  /// 1 January, the year start when a file writes none.
  public static let januaryFirst = MonthDay(validMonth: 1, day: 1)

  /// A month and a day from 1 to 31, as a file may write it; a year whose month lacks the day
  /// starts on the month's last day.
  public init?(month: Int, day: Int) {
    guard (1...12).contains(month), (1...31).contains(day) else { return nil }
    self.init(validMonth: month, day: day)
  }

  public init?(_ text: some StringProtocol) {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 2, parts.allSatisfy({ $0.count == 2 }),
      let month = Digits.value(parts[0]), let day = Digits.value(parts[1])
    else { return nil }
    self.init(month: month, day: day)
  }

  private init(validMonth month: Int, day: Int) {
    self.month = month
    self.day = day
  }
}

/// A run of whole days, both ends included.
public struct DaySpan: Hashable, Sendable {
  public let first: Day
  public let last: Day

  /// Nil when `last` is before `first`.
  public init?(first: Day, last: Day) {
    guard first <= last else { return nil }
    self.first = first
    self.last = last
  }

  public var count: Int { first.days(to: last) + 1 }

  public func contains(_ day: Day) -> Bool {
    first <= day && day <= last
  }
}

/// How one file's calendar groups days: the weekday its weeks start on and the day its years
/// start on. Neither changes the calendar a formula reads, and changing either re-buckets history,
/// because a bucket is a view of the calendar, not data.
public struct PeriodCalendar: Hashable, Sendable {
  public let weekStart: Weekday
  public let yearStart: MonthDay

  public init(weekStart: Weekday, yearStart: MonthDay = .januaryFirst) {
    self.weekStart = weekStart
    self.yearStart = yearStart
  }

  /// The calendar of a file that may write its own `week_start` and `year_start`; a goal's or a
  /// panel's beats its tracker's, and `time.week_starts_on` applies when none is written.
  public init(weekStart: Weekday?, yearStart: MonthDay?, settings: TimeSettings) {
    self.init(weekStart: weekStart ?? settings.weekStartsOn, yearStart: yearStart ?? .januaryFirst)
  }

  /// The days of the period that holds a day; nil for `lifetime`, which has no calendar span.
  public func span(of period: Period, containing day: Day) -> DaySpan? {
    switch period {
    case .day:
      return DaySpan(ordered: day, day)
    case .week:
      let first = day.adding(days: -floorModulo(day.weekday.rawValue - weekStart.rawValue, 7))
      return DaySpan(ordered: first, first.adding(days: 6))
    case .month:
      return run(of: 1, from: day.year, day.month, dayOfMonth: 1, containing: day)
    case .quarter:
      let year = startYear(containing: day)
      return run(of: 3, from: year, yearStart.month, dayOfMonth: yearStart.day, containing: day)
    case .year:
      let year = startYear(containing: day)
      return run(of: 12, from: year, yearStart.month, dayOfMonth: yearStart.day, containing: day)
    case .lifetime:
      return nil
    }
  }

  /// The calendar year in which the year holding a day starts.
  private func startYear(containing day: Day) -> Int {
    let start = Day.clamped(year: day.year, month: yearStart.month, day: yearStart.day)
    return day < start ? day.year - 1 : day.year
  }

  /// The run of `months` months that holds a day, the runs counted from a year and month on one
  /// day of the month; a run whose month is shorter starts on that month's last day.
  private func run(
    of months: Int, from year: Int, _ month: Int, dayOfMonth: Int, containing day: Day
  ) -> DaySpan {
    func start(_ index: Int) -> Day {
      Day.clamped(year: year, month: month + index * months, day: dayOfMonth)
    }
    var index = 0
    while start(index + 1) <= day { index += 1 }
    return DaySpan(ordered: start(index), start(index + 1).adding(days: -1))
  }
}

extension DaySpan {
  /// A span whose ends are known to be in order.
  init(ordered first: Day, _ last: Day) {
    self.first = first
    self.last = last
  }
}
