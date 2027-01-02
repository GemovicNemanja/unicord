import Foundation
import KeelCharts
import KeelDesignConfig
import UnicordService

/// The dashboard the menu shows: its title and the panels drawn on the menu, already in words.
public struct MenuDashboard: Equatable, Sendable {
  public let name: String
  public let title: String
  public let cards: [PanelCard]

  /// The section's label: "Today · 5 panels".
  public var label: String {
    let count = cards.count
    return count == 1 ? tr("\(title) · 1 panel") : tr("\(title) · \(count) panels")
  }
}

/// One panel as the menu draws it, from what the service computed: the view decides nothing from
/// it. A tile sits two to a row; a wide panel takes the row.
public struct PanelCard: Identifiable, Equatable, Sendable {
  public let id: String
  public let tracker: String
  public let title: String
  /// The words after the title: the panel's label, or what its span is ("last 7 days").
  public let caption: String?
  public let icon: String?
  /// The colour the tracker's file names and its place among the trackers, which pick its hue.
  public let color: String?
  public let place: Int
  public let sensitive: Bool
  public let wide: Bool
  /// The words at the header's end, such as the goal or the streak; never a judgement colour.
  public let detail: String?
  /// The one sentence that says what the panel shows.
  public let summary: String
  public let content: Content

  /// What the panel draws.
  public enum Content: Equatable, Sendable {
    /// A value with its unit and the words after it.
    case number(value: String, unit: String?, caption: String?)
    /// Today's period of a goal as a track, or a ring: the value toward the target. The fill is
    /// the tracker's hue whatever the state, so a limit is never coloured as a judgement.
    /// A goal's period: the value, then "of 2,000 mL" beside it, what is left under it, and for a
    /// progress chart a bar under that.
    case goal(value: Double, target: Double, text: String, of: String, left: String?, ring: Bool)
    case bars(buckets: [KeelChartBucket], goal: KeelChartGoal?)
    /// Bars split by a field's values, largest group first.
    case stacked(buckets: [KeelStackedBucket], groups: [String])
    /// Bars beside the same period a year or a span earlier.
    case compared(buckets: [KeelGroupedBucket], series: [String])
    case line(
      points: [KeelChartBucket], trend: [Double?]?, goal: KeelChartGoal?,
      scale: ClosedRange<Double>?)
    case calendar(
      columns: [[KeelCalendarCell]], rows: [String], months: [KeelCalendarColumnLabel])
    case strip(days: [KeelCalendarCell], labels: [String])
    /// A query's groups as bars along one scale, a row each, with each group's words after it.
    case rows([KeelBarRow], scale: ClosedRange<Double>)
    /// A query's groups as a table: the column names, then a row of words per group.
    case table(header: [String], rows: [[String]])
  }
}

/// A panel's words and chart values from a `PanelToday`, in `locale`. Every number comes from the service; missing reads as a gap or "—", never as
/// zero, and an open period reads "so far".
struct PanelWords {
  let locale: Locale
  let calendar: Calendar

  /// The most weeks a calendar grid shows in the menu, a quarter's.
  static let menuWeeks = 13

  func card(_ panel: PanelToday, id: String, place: Int) -> PanelCard {
    let tile = ["number", "progress", "ring"].contains(panel.chart)
    let wide = panel.size.map { $0 != "s" } ?? !tile
    let content = self.content(panel)
    return PanelCard(
      id: id, tracker: panel.tracker, title: panel.title, caption: caption(panel),
      icon: panel.icon, color: panel.color, place: place, sensitive: panel.sensitive, wide: wide,
      detail: detail(panel), summary: summary(panel), content: content)
  }

  // MARK: - Words

  /// The panel's label, else its field's, else its span in words.
  func caption(_ panel: PanelToday) -> String? {
    if let label = panel.label { return label }
    if let field = panel.fieldLabel { return field }
    switch panel.period {
    case "rolling":
      let count = panel.days
      return tr("last \(count) days")
    case "day": return panel.chart == "number" ? nil : tr("Today")
    case "week": return tr("this week")
    case "month": return tr("this month")
    case "quarter": return tr("this quarter")
    case "year": return tr("this year")
    default: return nil
    }
  }

  /// The header's end: the goal drawn as a line, or the streak.
  func detail(_ panel: PanelToday) -> String? {
    if let streak = panel.streak, panel.chart != "number" {
      return TodayLines(locale: locale).streak(streak)
    }
    guard panel.line, let goal = panel.goal else { return nil }
    switch goal.comparator {
    case "at_most": return tr("at most \(amount(goal.target, panel))")
    case "between":
      let low = amount(goal.low, panel)
      return tr("goal \(low)–\(amount(goal.target, panel))")
    default: return tr("goal \(amount(goal.target, panel))")
    }
  }

  /// The one sentence the panel's chart carries: how often its goal was met, else the average
  /// over the buckets with an entry, else what is still missing.
  func summary(_ panel: PanelToday) -> String {
    if let table = panel.table { return summary(table) }
    if let records = panel.records { return summary(records: records, days: panel.days) }
    let summary = panel.summary
    let unit = panel.bucket ?? panel.period
    if let streak = panel.streak, panel.chart == "number" {
      return TodayLines(locale: locale).streak(streak)
    }
    if summary.judged > 0 {
      let met = String(summary.met)
      let judged = String(summary.judged)
      return switch unit {
      case "week": tr("Goal met in \(met) of \(judged) weeks")
      case "month": tr("Goal met in \(met) of \(judged) months")
      default: tr("Goal met on \(met) of \(judged) days")
      }
    }
    if panel.chart == "number" || panel.chart == "progress" || panel.chart == "ring" {
      return headline(panel).map { tr("\(panel.title) · \($0)") } ?? tr("No entry yet")
    }
    guard summary.withData > 0 else { return tr("No entries yet") }
    let with = String(summary.withData)
    let closed = String(summary.closed)
    if panel.countsDays || panel.marks {
      // A day done or not has no average worth saying: how many days have an entry is.
      return switch unit {
      case "week": tr("Entries in \(with) of \(closed) weeks")
      case "month": tr("Entries in \(with) of \(closed) months")
      default: tr("Entries on \(with) of \(closed) days")
      }
    }
    let mean = amount(summary.mean, panel)
    return switch unit {
    case "week": tr("Average \(mean) a week · \(with) of \(closed) weeks")
    case "month": tr("Average \(mean) a month · \(with) of \(closed) months")
    default: tr("Average \(mean) · \(with) of \(closed) days")
    }
  }

  /// A tile's value in words with its unit, or nil when it is missing.
  func headline(_ panel: PanelToday) -> String? {
    if let text = panel.text { return UnitWords.amounts(in: text.text) }
    if let streak = panel.streak { return String(streak.current) }
    guard let value = panel.goal?.value ?? panel.value else { return nil }
    return amount(value, panel)
  }

  /// A value with its unit as the locale writes it: a duration in hours and minutes; "—" when
  /// it is missing.
  func amount(_ value: Double?, _ panel: PanelToday) -> String {
    guard let value else { return MenuModel.missing }
    let lines = TodayLines(locale: locale)
    if panel.duration { return lines.amount(TodayValue(text: "", number: value, unit: "s")) }
    return panel.unit.map { lines.number(value) + "\u{00A0}" + UnitWords.word($0) }
      ?? lines.number(value)
  }

  // MARK: - Charts

  func content(_ panel: PanelToday) -> PanelCard.Content {
    if let table = panel.table { return query(table, chart: panel.chart) }
    if let records = panel.records { return self.records(records) }
    switch panel.chart {
    case "progress", "ring":
      if let goal = panel.goal, let value = goal.value {
        let (of, left) = progress(goal, panel)
        return .goal(
          value: value, target: goal.target,
          text: amount(value, panel).split(separator: "\u{00A0}")
            .first.map(String.init) ?? "",
          of: of, left: left, ring: panel.chart == "ring")
      }
      return number(panel)
    case "bars":
      if !panel.groups.isEmpty { return stacked(panel) }
      if !panel.compare.isEmpty { return compared(panel) }
      return .bars(buckets: buckets(panel), goal: panel.line ? goal(panel) : nil)
    case "line":
      return .line(
        points: buckets(panel), trend: panel.trend.isEmpty ? nil : panel.trend,
        goal: panel.line ? goal(panel) : nil, scale: panel.scale)
    case "heatmap": return calendarGrid(panel)
    case "strip":
      return .strip(
        days: panel.buckets.map { cell($0, panel) },
        labels: panel.buckets.map { weekday($0.first) })
    default: return number(panel)
    }
  }

  /// A number tile: the value and its unit apart, with "so far" while its period runs.
  func number(_ panel: PanelToday) -> PanelCard.Content {
    // A day of sessions is no running total: each session is whole once it is written, so last
    // night's sleep is not "so far" though the day it is filed under runs on.
    let open =
      panel.buckets.last?.state == "open" && panel.period != "rolling"
      && !(panel.session && panel.period == "day")
    if let text = panel.text {
      // A metric states its own value as of now, so it is never "so far".
      let lines = TodayLines(locale: locale)
      guard let number = text.number, panel.duration || (text.unit != nil && text.unit != "s")
      else { return .number(value: text.text, unit: nil, caption: nil) }
      if panel.duration { return .number(value: lines.span(number), unit: nil, caption: nil) }
      return .number(
        value: lines.number(number), unit: text.unit.map(UnitWords.word), caption: nil)
    }
    if let streak = panel.streak {
      let best = streak.best > streak.current ? tr("best \(String(streak.best))") : nil
      let one = streak.current == 1
      let run: String =
        switch streak.unit {
        case "week": one ? tr("week in a row") : tr("weeks in a row")
        case "month": one ? tr("month in a row") : tr("months in a row")
        default: one ? tr("day in a row") : tr("days in a row")
        }
      return .number(
        value: String(streak.current), unit: nil,
        caption: best.map { run + " · " + $0 } ?? run)
    }
    guard let value = panel.value else {
      return .number(
        value: MenuModel.missing, unit: nil,
        caption: panel.daysWithData == 0 ? tr("No entry yet") : nil)
    }
    let lines = TodayLines(locale: locale)
    let soFar = open ? tr("so far") : nil
    if panel.duration { return .number(value: amount(value, panel), unit: nil, caption: soFar) }
    return .number(
      value: lines.number(value),
      unit: panel.unit.map(UnitWords.word) ?? (panel.countsDays ? tr("days") : nil),
      caption: soFar)
  }

  /// A goal's period in words: "of 2,000 mL · 750 mL to go", "of 400 mg so far · 242 mg left",
  /// "of 2 so far · over by 1".
  func progress(_ goal: PanelToday.Goal, _ panel: PanelToday) -> (of: String, left: String?) {
    let target = amount(goal.target, panel)
    let limit = goal.comparator == "at_most"
    let of = limit ? tr("of \(target) so far") : tr("of \(target)")
    guard let left = goal.remaining else { return (of, nil) }
    if limit, left < 0 { return (of, tr("over by \(amount(-left, panel))")) }
    if limit { return (of, tr("\(amount(left, panel)) left")) }
    return (of, left > 0 ? tr("\(amount(left, panel)) to go") : tr("Goal met"))
  }

  /// The goal drawn over the buckets.
  func goal(_ panel: PanelToday) -> KeelChartGoal? {
    guard let goal = panel.goal else { return nil }
    switch goal.comparator {
    case "at_most": return .atMost(goal.target)
    case "between": return .band(min(goal.low ?? goal.target, goal.target)...goal.target)
    default: return .atLeast(goal.target)
    }
  }

  func buckets(_ panel: PanelToday) -> [KeelChartBucket] {
    let count = panel.buckets.count
    return panel.buckets.enumerated().map { index, bucket in
      KeelChartBucket(
        label: label(bucket, index: index, count: count, panel: panel),
        value: bucket.state == "future" ? nil : bucket.value, isOpen: bucket.state == "open",
        isMarked: bucket.state == "open", spokenLabel: spoken(bucket, panel))
    }
  }

  func stacked(_ panel: PanelToday) -> PanelCard.Content {
    let count = panel.buckets.count
    let buckets = panel.buckets.enumerated().map { index, bucket in
      let parts = panel.groups.map { $0.values.count > index ? $0.values[index] : nil }
      return KeelStackedBucket(
        label: label(bucket, index: index, count: count, panel: panel),
        parts: parts.allSatisfy { $0 == nil } ? nil : parts.map { $0 ?? 0 },
        isOpen: bucket.state == "open", isMarked: bucket.state == "open",
        spokenLabel: spoken(bucket, panel))
    }
    return .stacked(
      buckets: buckets,
      groups: panel.groups.map { $0.name == "(none)" ? tr("Other") : OptionWords.name($0.name) })
  }

  func compared(_ panel: PanelToday) -> PanelCard.Content {
    let count = panel.buckets.count
    let buckets = panel.buckets.enumerated().map { index, bucket in
      KeelGroupedBucket(
        label: label(bucket, index: index, count: count, panel: panel),
        values: [
          panel.compare.count > index ? panel.compare[index] : nil,
          bucket.state == "future" ? nil : bucket.value,
        ],
        isOpen: bucket.state == "open", isMarked: bucket.state == "open",
        spokenLabel: spoken(bucket, panel))
    }
    return .compared(buckets: buckets, series: [tr("Earlier"), tr("Now")])
  }

  /// Days in weeks, the last `menuWeeks` of the span, each week from the panel's week start: each
  /// day a mark's shape or a step of the value against the span's highest, gaps outlined.
  func calendarGrid(_ panel: PanelToday) -> PanelCard.Content {
    let shown = Array(panel.buckets.suffix(Self.menuWeeks * 7))
    guard let first = shown.first.flatMap({ date($0.first) }) else {
      return .calendar(columns: [], rows: [], months: [])
    }
    // The grid starts on the week's first day, the days before the span drawn as outside. The
    // service numbers weekdays from Monday, 1, and `Calendar` from Sunday, 1.
    let weekStart = panel.weekStart % 7 + 1
    let lead = (calendar.component(.weekday, from: first) - weekStart + 7) % 7
    let highest = shown.compactMap(\.value).max() ?? 0
    let cells =
      Array(
        repeating: KeelCalendarCell(state: .outside, spokenLabel: "", stateWord: ""), count: lead)
      + shown.map { cell($0, panel, highest: highest) }
    let columns = stride(from: 0, to: cells.count, by: 7).map {
      Array(cells[$0..<min($0 + 7, cells.count)])
    }
    var months: [KeelCalendarColumnLabel] = []
    var last = -1
    for (column, start) in stride(from: 0, to: cells.count, by: 7).enumerated() {
      let day = max(start - lead, 0)
      guard day < shown.count, let date = date(shown[day].first) else { continue }
      let month = calendar.component(.month, from: date)
      if month != last, calendar.component(.day, from: date) <= 7 || column == 0 {
        months.append(KeelCalendarColumnLabel(column: column, text: monthName(date)))
      }
      last = month
    }
    let symbols = calendar.veryShortWeekdaySymbols
    let rows = (0..<7).map { symbols[(weekStart - 1 + $0) % 7] }
    return .calendar(columns: columns, rows: rows, months: months)
  }

  /// One day as a calendar cell: its mark's shape for a day marked done or not, else its value's
  /// step against `highest`; a day with no entry outlined, one before the tracker's start not
  /// drawn, one still to come inset.
  func cell(_ bucket: PanelToday.Bucket, _ panel: PanelToday, highest: Double = 0)
    -> KeelCalendarCell
  {
    let open = bucket.state == "open"
    let spoken = spoken(bucket, panel)
    let state: KeelCalendarCell.State
    let word: String
    switch (bucket.state, bucket.mark, bucket.value) {
    case ("future", _, _): (state, word) = (.ahead, tr("Still to come"))
    case (_, "done", _), (_, "partial", _): (state, word) = (.done, tr("Done"))
    case (_, "skipped", _), (_, "excused", _): (state, word) = (.skipped, tr("Skipped"))
    case (_, "na", _): (state, word) = (.notDue, tr("Not due"))
    case (_, "failed", _), (_, "missed", _): (state, word) = (.notDone, tr("Not done"))
    case (_, _, let value?) where highest > 0:
      let step = min(4, max(0, Int((value / highest * 4).rounded(.up))))
      (state, word) = (.level(step), amount(value, panel))
    case (_, _, .some): (state, word) = (.level(0), amount(bucket.value, panel))
    case _ where bucket.days == 0 && !open: (state, word) = (.outside, "")
    default: (state, word) = (.noEntry, tr("No entry"))
    }
    return KeelCalendarCell(state: state, isOpen: open, spokenLabel: spoken, stateWord: word)
  }

  // MARK: - Dates

  func date(_ text: String) -> Date? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }

  /// A bucket's words under the axis: a weekday's initial for a week of days, else a date at
  /// every few buckets, ending with the last.
  func label(_ bucket: PanelToday.Bucket, index: Int, count: Int, panel: PanelToday) -> String {
    guard let date = date(bucket.first) else { return "" }
    switch panel.bucket {
    case "day" where count <= 7: return weekday(bucket.first)
    case "month": return monthName(date)
    default:
      let every = max(1, count / 4)
      guard (count - 1 - index) % every == 0 else { return "" }
      return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).day().month())
    }
  }

  func weekday(_ text: String) -> String {
    guard let date = date(text) else { return "" }
    return calendar.veryShortWeekdaySymbols[calendar.component(.weekday, from: date) - 1]
  }

  func monthName(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).month(.abbreviated))
  }

  /// A bucket's name for VoiceOver: its first day, and its last for a longer bucket.
  func spoken(_ bucket: PanelToday.Bucket, _ panel: PanelToday) -> String {
    let style = Date.FormatStyle(locale: locale, calendar: calendar).weekday(.wide).day().month(
      .wide)
    guard let first = date(bucket.first) else { return bucket.first }
    guard bucket.first != bucket.last, let last = date(bucket.last) else {
      return first.formatted(style)
    }
    let short = Date.FormatStyle(locale: locale, calendar: calendar).day().month(.wide)
    return tr("\(first.formatted(short)) to \(last.formatted(short))")
  }
}
