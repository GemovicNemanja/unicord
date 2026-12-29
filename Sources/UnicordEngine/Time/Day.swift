/// A date of the proleptic Gregorian calendar, counted as days since 1970-01-01, so period maths is
/// integer maths and gives the same answer on every platform. Civil dates convert with the
/// public-domain days-from-civil algorithm, which needs no calendar object.
public struct Day: Hashable, Comparable, Sendable, CustomStringConvertible {
  /// Days since 1970-01-01, negative before it.
  public let number: Int

  public init(number: Int) {
    self.number = number
  }

  /// The date with this year, month and day of the month; nil when the month lacks the day.
  public init?(year: Int, month: Int, day: Int) {
    guard (1...12).contains(month), (1...Self.length(ofMonth: month, in: year)).contains(day)
    else { return nil }
    number = Self.daysFromCivil(year, month, day)
  }

  /// The date written `YYYY-MM-DD`.
  public init?(_ text: some StringProtocol) {
    let parts = text.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
      let year = Digits.value(parts[0]), let month = Digits.value(parts[1]),
      let day = Digits.value(parts[2])
    else { return nil }
    self.init(year: year, month: month, day: day)
  }

  /// The date in this year and month, which may lie outside 1 to 12 and moves the year when it
  /// does; a day the month lacks falls on the month's last day.
  public static func clamped(year: Int, month: Int, day: Int) -> Day {
    let index = year * 12 + (month - 1)
    let civilYear = floorDivide(index, 12)
    let civilMonth = index - civilYear * 12 + 1
    let last = length(ofMonth: civilMonth, in: civilYear)
    return Day(number: daysFromCivil(civilYear, civilMonth, min(max(day, 1), last)))
  }

  public var year: Int { civil.year }
  public var month: Int { civil.month }
  public var dayOfMonth: Int { civil.day }

  /// The ISO weekday; 1970-01-01 was a Thursday.
  public var weekday: Weekday {
    Weekday(rawValue: floorModulo(number + 3, 7) + 1) ?? .monday
  }

  public func adding(days: Int) -> Day {
    Day(number: number + days)
  }

  /// The days from this date to `other`, negative when `other` is earlier.
  public func days(to other: Day) -> Int {
    other.number - number
  }

  public static func < (lhs: Day, rhs: Day) -> Bool {
    lhs.number < rhs.number
  }

  public var description: String {
    let (year, month, day) = civil
    return Digits.padded(year, 4) + "-" + Digits.padded(month, 2) + "-" + Digits.padded(day, 2)
  }

  static func length(ofMonth month: Int, in year: Int) -> Int {
    switch month {
    case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
    case 4, 6, 9, 11: return 30
    default: return 31
    }
  }

  private var civil: (year: Int, month: Int, day: Int) {
    let shifted = number + 719_468
    let era = floorDivide(shifted, 146_097)
    let dayOfEra = shifted - era * 146_097
    let yearOfEra =
      (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
    let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
    let monthIndex = (5 * dayOfYear + 2) / 153
    let day = dayOfYear - (153 * monthIndex + 2) / 5 + 1
    let month = monthIndex < 10 ? monthIndex + 3 : monthIndex - 9
    return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, day)
  }

  private static func daysFromCivil(_ year: Int, _ month: Int, _ day: Int) -> Int {
    let marchYear = month <= 2 ? year - 1 : year
    let era = floorDivide(marchYear, 400)
    let yearOfEra = marchYear - era * 400
    let dayOfYear = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
    let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
    return era * 146_097 + dayOfEra - 719_468
  }
}

/// A day of the week, numbered as ISO 8601 numbers it: Monday 1 to Sunday 7.
public enum Weekday: Int, CaseIterable, Sendable {
  case monday = 1
  case tuesday
  case wednesday
  case thursday
  case friday
  case saturday
  case sunday

  /// The weekday a file writes as `mon` to `sun`, or a setting as `monday` to `sunday`.
  public init?(word: String) {
    guard
      let day = Self.allCases.first(where: {
        word == String(describing: $0) || word == String(describing: $0).prefix(3)
      })
    else { return nil }
    self = day
  }
}

/// The integer quotient rounded toward negative infinity, so dates before 1970 count correctly.
func floorDivide(_ value: Int, _ divisor: Int) -> Int {
  let quotient = value / divisor
  return value % divisor != 0 && (value < 0) != (divisor < 0) ? quotient - 1 : quotient
}

/// The remainder with the sign of the divisor.
func floorModulo(_ value: Int, _ divisor: Int) -> Int {
  value - floorDivide(value, divisor) * divisor
}

/// Fixed-width decimal digits, as dates and clocks are written.
enum Digits {
  static func value(_ text: some StringProtocol) -> Int? {
    guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
    return Int(text)
  }

  static func padded(_ value: Int, _ width: Int) -> String {
    let digits = String(abs(value))
    let sign = value < 0 ? "-" : ""
    return sign + String(repeating: "0", count: max(0, width - digits.count)) + digits
  }
}
