import Foundation
import KeelCharts
import UnicordService

/// A query panel's groups in words: each group named as its field labels it, every count shown
/// with the size of its group, so a split always says how many entries or days stand behind it.
extension PanelWords {
  func query(_ table: PanelToday.Table, chart: String) -> PanelCard.Content {
    let names = table.rows.map { name($0, table) }
    guard chart == "bars", let column = table.columns.first else {
      let header = [table.group ?? ""] + table.columns.map { $0.label ?? $0.id }
      let rows = zip(names, table.rows).map { name, row in
        [name] + zip(table.columns, row.values).map { cell($1, $0) }
      }
      return .table(header: header, rows: rows)
    }
    let counts = column.stat == "count" || column.stat == "distinct_days"
    let lines = TodayLines(locale: locale)
    // Days counted in each group fill toward the group's days; anything else toward the largest.
    let share = counts && table.source == "days"
    let highest = table.rows.compactMap { $0.values.first ?? nil }.max() ?? 0
    let rows = zip(names, table.rows).map { name, row in
      let value = row.values.first ?? nil
      let detail: String
      if share, let value {
        let percent = (value / Double(max(row.size, 1))).formatted(
          .percent.precision(.fractionLength(0)).locale(locale))
        detail = tr("\(percent) · \(lines.number(value)) of \(String(row.size))")
      } else {
        detail = cell(value, column)
      }
      return KeelBarRow(
        name: name, value: share ? value.map { $0 / Double(max(row.size, 1)) } : value,
        detail: detail, hue: .violet)
    }
    return .rows(rows, scale: 0...(share ? 1 : max(highest, 1)))
  }

  /// A group's name: a weekday's, its field's label for the value, or the value as a name
  /// (`first_thing` reads "First thing"); the group without a value is "None".
  func name(_ row: PanelToday.Table.Row, _ table: PanelToday.Table) -> String {
    if row.key == "(none)" { return tr("None") }
    if table.weekdays, let day = Int(row.key), (1...7).contains(day) {
      return calendar.shortWeekdaySymbols[day % 7]
    }
    guard let label = row.label else { return OptionWords.name(row.key) }
    return label.prefix(1).uppercased() + label.dropFirst()
  }

  /// One value in a column's unit; "—" when the group has none.
  func cell(_ value: Double?, _ column: PanelToday.Table.Column) -> String {
    guard let value else { return MenuModel.missing }
    let lines = TodayLines(locale: locale)
    if column.duration { return lines.span(value) }
    return column.unit.map { lines.number(value) + "\u{00A0}" + UnitWords.word($0) }
      ?? lines.number(value)
  }

  /// The query's sentence: how many entries or days it read, saying when one counts in several
  /// groups or when groups were cut.
  func summary(_ table: PanelToday.Table) -> String {
    let count = table.elements
    guard count > 0 else { return tr("No entries yet") }
    var sentence =
      table.source == "days"
      ? tr("Over \(count) days") : tr("From \(count) entries")
    if table.multi { sentence += " · " + tr("one entry can count in several groups") }
    if table.cut { sentence += " · " + tr("only the first groups are shown") }
    return sentence
  }
}

/// A records panel in words: each record's name, its best and when it was set. A record the
/// engine does not compute says so, and one nothing has set yet says that; neither shows a value.
extension PanelWords {
  func records(_ records: [PanelToday.Record]) -> PanelCard.Content {
    let lines = TodayLines(locale: locale)
    let rows = records.map { record -> [String] in
      let name: String =
        switch record.kind {
        case "best_day": tr("Best day")
        case "longest_streak": tr("Longest streak")
        case "longest_gap": tr("Longest gap")
        default:
          [record.label, record.group.map(OptionWords.name)]
            .compactMap { $0 }.joined(separator: " · ")
        }
      guard record.computed else { return [name, tr("Not computed"), ""] }
      guard let value = record.value else { return [name, tr("None yet"), ""] }
      let count = Int(value)
      var best: String =
        switch (record.kind, record.per) {
        case ("longest_streak", "week"): tr("\(count) weeks in a row")
        case ("longest_streak", "month"): tr("\(count) months in a row")
        case ("longest_streak", _): tr("\(count) days in a row")
        case ("longest_gap", _): tr("\(count) days")
        default:
          record.duration
            ? lines.span(value)
            : record.unit.map { lines.number(value) + "\u{00A0}" + UnitWords.word($0) }
              ?? lines.number(value)
        }
      if record.open { best = tr("\(best) so far") }
      return [name, best, when(record.first, record.last)]
    }
    return .table(header: [tr("Record"), tr("Best"), tr("When")], rows: rows)
  }

  /// The day a record was set, or its first and last day.
  func when(_ first: String?, _ last: String?) -> String {
    let style = Date.FormatStyle(locale: locale, calendar: calendar).day().month()
    guard let start = first.flatMap(date) else { return "" }
    guard let end = last.flatMap(date), last != first else { return start.formatted(style) }
    // The locale's own short range, "26 Nov – 3 Dec", so it fits the table's narrow column.
    return Date.IntervalFormatStyle(locale: locale, calendar: calendar).day().month()
      .format(start..<end)
  }

  /// The records' sentence: the days they were read over, saying when some are not computed.
  func summary(records: [PanelToday.Record], days count: Int) -> String {
    var sentence = tr("Over \(count) days")
    if records.contains(where: { !$0.computed }) {
      sentence += " · " + tr("some records are not computed")
    }
    return sentence
  }
}
