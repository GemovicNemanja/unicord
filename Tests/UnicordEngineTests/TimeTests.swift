import Foundation
import Testing

@testable import UnicordEngine

// What the time cases cannot state: the written forms the engine refuses, the calendar maths
// against Foundation's Gregorian calendar over a wide span, and the logical day's invariants over
// two years of offset changes in zones that shift by an hour, by 30 minutes and by none.
@Suite struct TimeTests {
  @Test func civilDatesMatchTheGregorianCalendar() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
    // Foundation's calendar turns Julian before October 1582; from 1583 on it is proleptic
    // Gregorian, as the engine is throughout.
    for number in stride(from: -140_000, through: 800_000, by: 997) {
      let day = Day(number: number)
      let date = Date(timeIntervalSince1970: TimeInterval(number) * 86_400)
      let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
      #expect(day.year == parts.year && day.month == parts.month && day.dayOfMonth == parts.day)
      // Foundation counts Sunday as 1; ISO counts Monday as 1.
      #expect(day.weekday.rawValue == ((parts.weekday ?? 0) + 5) % 7 + 1)
      #expect(Day(year: day.year, month: day.month, day: day.dayOfMonth) == day)
      #expect(Day(day.description) == day)
    }
  }

  @Test func datesAroundTheEpoch() throws {
    #expect(Day(year: 1970, month: 1, day: 1)?.number == 0)
    #expect(Day(year: 1969, month: 12, day: 31)?.number == -1)
    #expect(Day(year: 1969, month: 12, day: 31)?.weekday == .wednesday)
    #expect(Day("2028-02-29")?.description == "2028-02-29")
    #expect(Day.clamped(year: 2026, month: 14, day: 31).description == "2027-02-28")
    #expect(Day.clamped(year: 2026, month: -1, day: 31).description == "2025-11-30")
  }

  @Test(arguments: [
    "2026-02-29", "2026-13-01", "2026-00-10", "26-01-01", "2026-1-01", "2026-01-1x",
  ])
  func malformedDatesAreRefused(_ text: String) {
    #expect(Day(text) == nil)
  }

  @Test(arguments: ["24:00", "4:00", "04:60", "04:00:60", "04-00", "04:00:00:00", ""])
  func malformedClocksAreRefused(_ text: String) {
    #expect(ClockTime(text) == nil)
  }

  @Test(arguments: ["13-01", "00-10", "02-32", "2-29", "02/29"])
  func malformedYearStartsAreRefused(_ text: String) {
    #expect(MonthDay(text) == nil)
  }

  @Test func weekdaysReadBothWrittenForms() {
    #expect(Weekday(word: "mon") == .monday)
    #expect(Weekday(word: "sunday") == .sunday)
    #expect(Weekday(word: "Mon") == nil)
    #expect(Weekday(word: "mo") == nil)
  }

  @Test func refusedValues() throws {
    #expect(Zone(identifier: "Nowhere/Nothing") == nil)
    #expect(RollingWindow(days: 0) == nil)
    let day = try #require(Day("2026-12-18"))
    #expect(DaySpan(first: day, last: day.adding(days: -1)) == nil)
    #expect(PeriodCalendar(weekStart: .monday).span(of: .lifetime, containing: day) == nil)
  }

  @Test func spansCountTheirDaysAndZonesCompareByName() throws {
    let day = try #require(Day("2026-12-18"))
    #expect(DaySpan(first: day, last: day)?.count == 1)
    #expect(PeriodCalendar(weekStart: .monday).span(of: .month, containing: day)?.count == 31)
    #expect(Zone(identifier: "Europe/Belgrade") == Zone(identifier: "Europe/Belgrade"))
    #expect(Zone(identifier: "Europe/Belgrade") != Zone(identifier: "America/New_York"))
    #expect(Set([Zone(identifier: "Asia/Kolkata"), Zone(identifier: "Asia/Kolkata")]).count == 1)
  }

  @Test func aBucketBeforeItsOriginCountsNoDays() throws {
    let today = try #require(Day("2026-12-18"))
    let span = try #require(DaySpan(first: today.adding(days: -3), last: today.adding(days: 3)))
    let bucket = Bucket(span: span, today: today)
    #expect(bucket.countedDays(origin: today.adding(days: 1), todayHasData: true) == 0)
    #expect(bucket.countedDays(origin: today, todayHasData: false) == 0)
    #expect(bucket.countedDays(origin: today, todayHasData: true) == 1)
  }

  /// Every instant lies in the window of its own logical day, windows tile without gaps, and every
  /// day lasts between 22 and 26 hours, in zones with one-hour, 30-minute and no offset changes,
  /// with rollovers at midnight, inside the changes and after them.
  @Test(arguments: ["Europe/Belgrade", "America/New_York", "Australia/Lord_Howe", "Asia/Kolkata"])
  func everyInstantFallsInItsDaysWindow(_ name: String) throws {
    let zone = try #require(Zone(identifier: name))
    let start = try #require(Day("2026-01-01")).number * 86_400_000
    for rollover in ["00:00", "01:45", "02:15", "04:00"] {
      let boundary = DayBoundary(zone: zone, rollover: try #require(ClockTime(rollover)))
      for step in stride(from: 0, to: 730 * 24 * 60, by: 97) {
        let instant = Instant(milliseconds: start + step * 60_000)
        let day = boundary.day(containing: instant)
        let window = boundary.window(of: day)
        #expect(window.start <= instant && instant < window.end, "\(name) \(rollover) \(day)")
        #expect(window.end == boundary.window(of: day.adding(days: 1)).start)
        #expect((22 * 3_600_000...26 * 3_600_000).contains(window.milliseconds))
      }
    }
  }

  @Test func aZoneReadsTheWallClock() throws {
    let zone = try #require(Zone(identifier: "Australia/Lord_Howe"))
    let instant = Instant(milliseconds: 1_791_041_400_000)  // 2026-10-03T15:30:00Z
    let clock = zone.wallClock(at: instant)
    #expect(clock.day.description == "2026-10-04" && clock.time == ClockTime("02:30"))
    #expect(zone.offsetSeconds(at: instant) == 39_600)
    #expect(zone.offsetSeconds(at: Instant(milliseconds: instant.milliseconds - 1)) == 37_800)
  }
}

// The tests the settings catalogue names for the time keys the engine gives meaning to
// (spec/settings/catalogue/time.json).
@Suite struct TimeSettingsTests {
  static let belgrade = Zone(identifier: "Europe/Belgrade")
  static let newYork = Zone(identifier: "America/New_York")

  static func settings(_ start: String, _ week: Weekday = .monday, _ zone: LogicalDayZone)
    throws -> TimeSettings
  {
    TimeSettings(
      dayStartsAt: try #require(ClockTime(start)), weekStartsOn: week, logicalDayZone: zone)
  }

  @Test func timeDayStartsAtIsHonoured() throws {
    let zone = try #require(Self.belgrade)
    // 2026-12-19T03:30:00+01:00
    let now = Instant(milliseconds: 1_797_647_400_000)
    for (start, today) in [("04:00", "2026-12-18"), ("03:00", "2026-12-19")] {
      let settings = try Self.settings(start, .monday, .whereYouAre)
      let rollover = DayBoundary.rollover(tracker: nil, settings: settings)
      let day = DayBoundary.today(
        at: now, device: zone, home: nil, rollover: rollover, settings: settings)
      #expect(day.description == today)
    }
    let settings = try Self.settings("03:00", .monday, .whereYouAre)
    #expect(
      DayBoundary.rollover(tracker: ClockTime("05:00"), settings: settings) == ClockTime("05:00"))
  }

  @Test func aWeekStartsOnTheWeekStartInForce() throws {
    let day = try #require(Day("2026-12-18"))
    for (week, first) in [
      (Weekday.monday, "2026-12-14"), (.sunday, "2026-12-13"), (.friday, "2026-12-18"),
    ] {
      let settings = try Self.settings("04:00", week, .whereYouAre)
      let calendar = PeriodCalendar(weekStart: nil, yearStart: nil, settings: settings)
      #expect(calendar.span(of: .week, containing: day)?.first.description == first)
    }
    let settings = try Self.settings("04:00", .sunday, .whereYouAre)
    let own = PeriodCalendar(weekStart: .saturday, yearStart: nil, settings: settings)
    #expect(own.span(of: .week, containing: day)?.first.description == "2026-12-12")
  }

  @Test func timeLogicalDayZoneIsHonoured() throws {
    let device = try #require(Self.newYork)
    let home = try #require(Self.belgrade)
    // 2026-12-18T23:40:00-05:00, already the 19th at home
    let now = Instant(milliseconds: 1_797_655_200_000)
    let rollover = try #require(ClockTime("04:00"))
    for (choice, today) in [(LogicalDayZone.whereYouAre, "2026-12-18"), (.homeZone, "2026-12-19")] {
      let settings = try Self.settings("04:00", .monday, choice)
      let day = DayBoundary.today(
        at: now, device: device, home: home, rollover: rollover, settings: settings)
      #expect(day.description == today)
    }
    #expect(LogicalDayZone.homeZone.zone(device: device, home: nil) == device)
  }
}
