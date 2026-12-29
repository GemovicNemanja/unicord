import Foundation
import UnicordService

/// A Today row's lines in words, from what the service computed: how far each goal in force has
/// come, what is left or how far past a limit it is, and the streak when the tracker shows one.
/// Numbers read as `locale` writes them; a missing value reads "No entry yet", never zero.
struct TodayLines {
  let locale: Locale

  /// The row's lines: the first goal's progress, or today's value, with the problems; each other
  /// goal in force on a line of its own, named; then the streak.
  func lines(_ tracker: TrackerToday) -> [String] {
    var first: String
    var more: [String] = []
    let goals = tracker.goals.isEmpty ? tracker.goal.map { [$0] } ?? [] : tracker.goals
    if goals.count > 1 {
      let named = goals.map { tr("\(title($0.name)) · \(progress($0, compact: true))") }
      first = named[0]
      more = Array(named.dropFirst())
    } else if let goal = goals.first, Self.known(goal) {
      first = progress(goal, compact: false)
    } else if let goal = goals.first {
      // Without the goal's numbers, today's value stands beside the goal in words.
      first =
        (tracker.today.map { amount($0) } ?? tr("No entry yet")) + " · " + Self.goalWords(goal)
    } else {
      first = tracker.today.map { tr("\(amount($0)) today") } ?? tr("No entry yet")
    }
    let count = tracker.problemCount
    if count > 0 { first += " · " + (count == 1 ? tr("1 problem") : tr("\(count) problems")) }
    if let streak = tracker.streak { more.append(self.streak(streak)) }
    return [first] + more
  }

  /// One goal's progress: "1,250 of 2,000 mL · 750 mL left", "158 of 400 mg so far · 242 mg
  /// left", "2 of 5 days this week so far", or for a level "80.3 kg today · 2.3 kg above goal".
  /// What is left shows for a limit, and for a target over a day, as the "Menu Busy" artboard has
  /// it; `compact` leaves it out, but never how far past a limit the value is.
  func progress(_ goal: GoalToday, compact: Bool) -> String {
    guard Self.known(goal), let comparator = goal.comparator, let target = goal.target else {
      return Self.goalWords(goal)
    }
    guard let value = goal.value else {
      let bound =
        comparator == "at_most" ? tr("at most \(periodic(target, goal))") : periodic(target, goal)
      return tr("No entry yet · \(bound)")
    }
    if goal.level { return level(value, target, comparator) }
    var parts = [sentence(value, of: target, goal)]
    let left = goal.remaining.flatMap(\.number)
    if comparator == "at_most", let left, left < 0 {
      parts.append(tr("over by \(amount(goal.remaining, number: -left))"))
    } else if goal.state == .met, comparator == "at_least" {
      // A goal's state comes in words first.
      return tr("Goal met · \(parts[0])")
    } else if !compact, goal.measure == "value", let left,
      comparator == "at_most" || (left > 0 && goal.period == "day")
    {
      parts.append(tr("\(amount(goal.remaining, number: left)) left"))
    }
    return parts.joined(separator: " · ")
  }

  /// "1,250 of 2,000 mL", with the period when it is longer than a day and "so far" while a
  /// limit or a count of days or entries runs.
  func sentence(_ value: TodayValue, of target: TodayValue, _ goal: GoalToday) -> String {
    let have = number(value.number)
    let whole = target.number.flatMap { $0 == $0.rounded() && abs($0) < 1e9 ? Int($0) : nil }
    let of: String
    switch (goal.measure, whole) {
    case ("days", let count?): of = tr("\(have) of \(count) days")
    case ("entries", let count?): of = tr("\(have) of \(count) entries")
    default:
      of =
        value.unit == "s" || value.unit == nil
        ? tr("\(amount(value)) of \(amount(target))") : tr("\(have) of \(amount(target))")
    }
    let span: String =
      switch goal.period {
      case "week": tr("\(of) this week")
      case "month": tr("\(of) this month")
      case "year": tr("\(of) this year")
      default: of
      }
    let running = goal.state == .open && (goal.comparator == "at_most" || goal.measure != "value")
    return running ? tr("\(span) so far") : span
  }

  /// A level against its goal: "80.3 kg today", then how far above or below the goal it is, or
  /// "within goal".
  func level(_ value: TodayValue, _ target: TodayValue, _ comparator: String) -> String {
    let today = tr("\(amount(value)) today")
    guard let have = value.number, let bound = target.number else { return today }
    let gap = have - bound
    let words: String
    if comparator != "at_least", gap > 0 {
      words = tr("\(amount(value, number: gap)) above goal")
    } else if comparator != "at_most", gap < 0 {
      words = tr("\(amount(value, number: -gap)) below goal")
    } else {
      words = tr("within goal")
    }
    return today + " · " + words
  }

  /// A target with its period: "2,000 mL a day", "5 days a week".
  func periodic(_ target: TodayValue, _ goal: GoalToday) -> String {
    let count = target.number.map { Int($0.rounded()) } ?? 0
    let amount: String =
      switch goal.measure {
      case "days": tr("\(count) days")
      case "entries": tr("\(count) entries")
      default: amount(target)
      }
    return switch goal.period {
    case "day": tr("\(amount) a day")
    case "week": tr("\(amount) a week")
    case "month": tr("\(amount) a month")
    case "year": tr("\(amount) a year")
    default: amount
    }
  }

  /// The streak in the design's words: "26 days in a row", with the best run when it is longer.
  func streak(_ streak: StreakToday) -> String {
    let count = streak.current
    let run: String =
      switch streak.unit {
      case "week": tr("\(count) weeks in a row")
      case "month": tr("\(count) months in a row")
      default: tr("\(count) days in a row")
      }
    guard streak.best > streak.current else { return run }
    return run + " · " + tr("best \(String(streak.best))")
  }

  /// A goal's name as a title: its first letter capitalised, underscores read as spaces.
  func title(_ name: String) -> String {
    let words = name.replacing("_", with: " ")
    return words.prefix(1).uppercased() + words.dropFirst()
  }

  /// A value as the locale writes it: a duration in hours and minutes, or a number with its unit;
  /// a value that is not a number reads as its own words.
  func amount(_ value: TodayValue?, number: Double? = nil) -> String {
    guard let value, let number = number ?? value.number,
      number != value.number || value.unit != nil || Double(value.text) != nil
    else { return value?.text ?? "" }
    if value.unit == "s" {
      return Duration.seconds(number.rounded()).formatted(
        .units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2)
          .locale(locale))
    }
    // A unit stays on the line of its number.
    return value.unit.map { self.number(number) + "\u{00A0}" + $0 } ?? self.number(number)
  }

  /// A duration that may run to days, to the minute once it reaches one, as the locale writes
  /// it: "28d", "25m", "40s".
  func span(_ seconds: Double) -> String {
    let minutes = seconds >= 60
    let whole = minutes ? (seconds / 60).rounded() * 60 : seconds.rounded()
    let allowed: Set<Duration.UnitsFormatStyle.Unit> =
      minutes ? [.days, .hours, .minutes] : [.seconds]
    return Duration.seconds(whole).formatted(
      .units(allowed: allowed, width: .narrow, maximumUnitCount: 2).locale(locale))
  }

  /// A number as the locale writes it, with at most two decimals.
  func number(_ value: Double?) -> String {
    guard let value else { return MenuModel.missing }
    return value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
  }

  /// Whether the service judged the goal with numbers: how it compares, its target, and a state
  /// other than uncertain.
  static func known(_ goal: GoalToday) -> Bool {
    goal.comparator != nil && goal.target != nil && goal.state != .uncertain
  }

  /// A goal's state, the word first, for a goal whose numbers are not known: "Goal met · ≥ 8
  /// glass / day".
  static func goalWords(_ goal: GoalToday) -> String {
    switch goal.state {
    case .met: tr("Goal met · \(goal.label)")
    case .open: goal.label
    case .missed: tr("Missed · \(goal.label)")
    case .uncertain: tr("No data · \(goal.label)")
    }
  }
}
