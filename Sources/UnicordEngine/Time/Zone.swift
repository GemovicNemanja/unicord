import Foundation

/// A moment in time: milliseconds since 1970-01-01T00:00:00Z, whatever zone it was written in.
public struct Instant: Hashable, Comparable, Sendable {
  public let milliseconds: Int

  public init(milliseconds: Int) {
    self.milliseconds = milliseconds
  }

  /// The instant a date and a time of day name in a fixed offset east of UTC, in seconds.
  public init(day: Day, time: ClockTime, offsetSeconds: Int) {
    milliseconds = ((day.number * 86_400) + time.seconds - offsetSeconds) * 1000
  }

  public static func < (lhs: Instant, rhs: Instant) -> Bool {
    lhs.milliseconds < rhs.milliseconds
  }
}

/// A time of day on a clock face, from 00:00:00 to 23:59:59.
public struct ClockTime: Hashable, Comparable, Sendable {
  /// Seconds since midnight.
  public let seconds: Int

  public init?(hour: Int, minute: Int, second: Int = 0) {
    guard (0...23).contains(hour), (0...59).contains(minute), (0...59).contains(second) else {
      return nil
    }
    seconds = hour * 3600 + minute * 60 + second
  }

  /// The time written `HH:MM` or `HH:MM:SS`.
  public init?(_ text: some StringProtocol) {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard (2...3).contains(parts.count), parts.allSatisfy({ $0.count == 2 }),
      let hour = Digits.value(parts[0]), let minute = Digits.value(parts[1])
    else { return nil }
    var second = 0
    if parts.count == 3 {
      guard let value = Digits.value(parts[2]) else { return nil }
      second = value
    }
    self.init(hour: hour, minute: minute, second: second)
  }

  public static func < (lhs: ClockTime, rhs: ClockTime) -> Bool {
    lhs.seconds < rhs.seconds
  }
}

/// What a date and a time of day name in a zone. Where the zone's offset changes, a wall-clock time
/// can name no instant (inside a gap, when clocks go forward) or two (inside an overlap, when they
/// go back).
public enum WallClockResolution: Hashable, Sendable {
  case exact(Instant)
  case ambiguous(earlier: Instant, later: Instant)
  /// Inside a gap; `next` is the first instant after it.
  case nonexistent(next: Instant)

  /// The instant a day boundary takes: the earlier one in an overlap, the first after a gap.
  public var settled: Instant {
    switch self {
    case .exact(let instant): return instant
    case .ambiguous(let earlier, _): return earlier
    case .nonexistent(let next): return next
    }
  }
}

/// A named IANA time zone. The engine never reads the device's zone: every zone is passed in by
/// name, so a result does not depend on the machine that computes it.
public struct Zone: Hashable, Sendable {
  public let identifier: String
  private let rules: TimeZone

  public init?(identifier: String) {
    guard let rules = TimeZone(identifier: identifier) else { return nil }
    self.identifier = identifier
    self.rules = rules
  }

  public static func == (lhs: Zone, rhs: Zone) -> Bool {
    lhs.identifier == rhs.identifier
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(identifier)
  }

  /// The zone's offset east of UTC at an instant, in seconds.
  public func offsetSeconds(at instant: Instant) -> Int {
    offset(atSecond: floorDivide(instant.milliseconds, 1000))
  }

  /// The date and time of day a clock in this zone shows at an instant, to the second.
  public func wallClock(at instant: Instant) -> (day: Day, time: ClockTime) {
    let local = floorDivide(instant.milliseconds, 1000) + offsetSeconds(at: instant)
    let day = Day(number: floorDivide(local, 86_400))
    return (day, ClockTime(secondsSinceMidnight: floorModulo(local, 86_400)))
  }

  /// The instants a date and time of day name in this zone.
  public func resolve(_ day: Day, _ time: ClockTime) -> WallClockResolution {
    let local = day.number * 86_400 + time.seconds
    // Every real offset lies within 14 hours of UTC, so the offsets in force a day either side of
    // the local reading include the one or two that can apply; a zone changes its offset at most
    // once in that span.
    let before = offset(atSecond: local - 86_400)
    let after = offset(atSecond: local + 86_400)
    let candidates = Set([before, after, offset(atSecond: local)])
    let found = candidates.map { local - $0 }.filter { offset(atSecond: $0) == local - $0 }.sorted()
    if let earlier = found.first, let later = found.last {
      let first = Instant(milliseconds: earlier * 1000)
      return earlier == later
        ? .exact(first) : .ambiguous(earlier: first, later: Instant(milliseconds: later * 1000))
    }
    return .nonexistent(next: Instant(milliseconds: transition(after: local - after) * 1000))
  }

  /// The first second at or after `start` whose offset differs from the offset at `start`: the end
  /// of the gap a reading falls in.
  private func transition(after start: Int) -> Int {
    let initial = offset(atSecond: start)
    var low = start
    var high = start + 86_400
    while low < high {
      let middle = low + (high - low) / 2
      if offset(atSecond: middle) == initial { low = middle + 1 } else { high = middle }
    }
    return low
  }

  private func offset(atSecond second: Int) -> Int {
    rules.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(second)))
  }
}

extension ClockTime {
  /// A time already known to lie within the day.
  init(secondsSinceMidnight: Int) {
    seconds = secondsSinceMidnight
  }
}
