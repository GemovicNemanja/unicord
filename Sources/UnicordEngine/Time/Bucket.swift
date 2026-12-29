/// Where a bucket stands against today.
public enum BucketState: String, Sendable {
  /// It ended before today.
  case closed
  /// It holds today.
  case open
  /// It starts after today.
  case future
}

/// One bucket of a period or a rolling window, with its bookkeeping against today.
public struct Bucket: Hashable, Sendable {
  public let span: DaySpan
  public let state: BucketState
  /// The last day that has begun: the earlier of the bucket's end and today. A future bucket has
  /// none.
  public let elapsedEnd: Day?

  public init(span: DaySpan, today: Day) {
    self.span = span
    if span.last < today {
      state = .closed
      elapsedEnd = span.last
    } else if span.first <= today {
      state = .open
      elapsedEnd = today
    } else {
      state = .future
      elapsedEnd = nil
    }
  }

  /// The days the bucket counts in a denominator: its elapsed days from the later of its start and
  /// the origin, the first day of what it measures. Days before the origin are in no denominator,
  /// and today counts only once it has data, so a morning with nothing logged never lowers a mean.
  public func countedDays(origin: Day, todayHasData: Bool) -> Int {
    guard let elapsedEnd else { return 0 }
    let first = max(span.first, origin)
    guard first <= elapsedEnd else { return 0 }
    let days = first.days(to: elapsedEnd) + 1
    return state == .open && !todayHasData ? days - 1 : days
  }

  /// Whether this is the first, partial period of something that starts on `from`: the bucket holds
  /// `from`, and `from` is after its first day.
  public func isFirstPartial(from: Day) -> Bool {
    span.contains(from) && from > span.first
  }
}

extension PeriodCalendar {
  /// The buckets of a period that hold a day of a range, in time order, each whole: a bucket keeps
  /// its own start and end where the range cuts it. The lifetime is one bucket, from the origin to
  /// the range's last day, and none when the origin is after the range.
  public func buckets(of period: Period, covering range: DaySpan, origin: Day, today: Day)
    -> [Bucket]
  {
    guard period != .lifetime else {
      return DaySpan(first: origin, last: range.last).map { [Bucket(span: $0, today: today)] } ?? []
    }
    var buckets: [Bucket] = []
    var day = range.first
    while day <= range.last, let span = span(of: period, containing: day) {
      buckets.append(Bucket(span: span, today: today))
      day = span.last.adding(days: 1)
    }
    return buckets
  }
}

/// A window of the last N days, today included: `last_7_days`, `last_30_days` and
/// `rolling_days: N`.
public struct RollingWindow: Hashable, Sendable {
  public let days: Int

  public static let last7Days = RollingWindow(validDays: 7)
  public static let last30Days = RollingWindow(validDays: 30)

  /// Nil for fewer than one day.
  public init?(days: Int) {
    guard days >= 1 else { return nil }
    self.init(validDays: days)
  }

  /// The window as it stands today: an open bucket ending today.
  public func bucket(today: Day) -> Bucket {
    Bucket(span: DaySpan(ordered: today.adding(days: 1 - days), today), today: today)
  }

  private init(validDays days: Int) {
    self.days = days
  }
}
