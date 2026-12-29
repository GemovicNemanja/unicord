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

  /// A group's name: a weekday's, its field's label for the value, or the value as written; the
  /// group without a value is "None".
  func name(_ row: PanelToday.Table.Row, _ table: PanelToday.Table) -> String {
    if row.key == "(none)" { return tr("None") }
    if table.weekdays, let day = Int(row.key), (1...7).contains(day) {
      return calendar.shortWeekdaySymbols[day % 7]
    }
    let text = row.label ?? row.key
    return text.prefix(1).uppercased() + text.dropFirst()
  }

  /// One value in a column's unit; "—" when the group has none.
  func cell(_ value: Double?, _ column: PanelToday.Table.Column) -> String {
    guard let value else { return MenuModel.missing }
    let lines = TodayLines(locale: locale)
    if column.duration { return lines.span(value) }
    return column.unit.map { lines.number(value) + "\u{00A0}" + $0 } ?? lines.number(value)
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
