import KeelCharts
import KeelDesign
import KeelDesignConfig
import SwiftUI

/// The dashboard's panels in the menu ("Menu Busy" and "Menu First Dashboard"): under the
/// dashboard's label, tiles two to a row and wider panels across it, each on a card. A sensitive
/// tracker's panel shows its name and the eye, and draws nothing of its values until shown.
struct DashboardSection: View {
  @Bindable var model: MenuModel
  let dashboard: MenuDashboard
  let ruled: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    MenuSection(ruled: ruled) {
      MenuSectionLabel(dashboard.label)
      VStack(spacing: tokens.space.s8) {
        ForEach(Self.rows(dashboard.cards), id: \.first?.id) { row in
          HStack(alignment: .top, spacing: tokens.space.s8) {
            ForEach(row) { card in
              PanelCardView(model: model, card: card)
            }
            if row.count == 1, row[0].wide == false { Color.clear.frame(maxWidth: .infinity) }
          }
        }
      }
      .padding(.horizontal, tokens.space.s4)
      .padding(.bottom, tokens.space.s4)
    }
  }

  /// The cards in rows: two tiles side by side, a wide panel alone.
  static func rows(_ cards: [PanelCard]) -> [[PanelCard]] {
    var rows: [[PanelCard]] = []
    for card in cards {
      if !card.wide, let last = rows.last, last.count == 1, !last[0].wide {
        rows[rows.count - 1].append(card)
      } else {
        rows.append([card])
      }
    }
    return rows
  }
}

/// One panel on its card: the tracker's glyph in its hue, its name and caption, the words at the
/// header's end, the chart, and the sentence that says what it shows.
struct PanelCardView: View {
  @Bindable var model: MenuModel
  let card: PanelCard
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let hidden = card.sensitive && !model.revealed.contains(card.tracker)
    VStack(alignment: .leading, spacing: tokens.space.s8) {
      header(hidden: hidden)
      if hidden {
        Text(verbatim: tr("Hidden · sensitive"))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
      } else {
        chart
        if card.wide {
          Text(verbatim: card.summary)
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .padding(tokens.space.s12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: tokens.radius.lg).fill(Color(tokens.color.surface)))
    .overlay(
      RoundedRectangle(cornerRadius: tokens.radius.lg)
        .strokeBorder(Color(tokens.color.edge), lineWidth: 1)
    )
    .accessibilityElement(children: .contain)
    .accessibilityLabel(card.title)
  }

  private var hue: DataHue {
    let order = tokens.data.hueOrder
    return card.sensitive
      ? .slate
      : TrackerGlyph.hue(card.color) ?? (order.isEmpty ? .slate : order[card.place % order.count])
  }

  private func header(hidden: Bool) -> some View {
    HStack(spacing: tokens.space.s6) {
      TrackerIcon(name: card.icon, size: 14, color: Color(tokens.data.hue(hue)))
      Text(verbatim: card.caption.map { tr("\(card.title) · \($0)") } ?? card.title)
        .keelType(.section, weight: .medium)
        .foregroundStyle(Color(tokens.color.body))
        .lineLimit(card.wide ? 1 : 2)
        .fixedSize(horizontal: false, vertical: !card.wide)
      Spacer(minLength: 0)
      if let detail = card.detail, !hidden, card.wide {
        Text(verbatim: detail)
          .keelType(.section)
          .foregroundStyle(Color(tokens.color.muted))
          .monospacedDigit()
          .lineLimit(1)
          .fixedSize()
      }
      if card.sensitive {
        KeelIconButton(
          hidden ? .eye : .eyeOff, label: hidden ? tr("Show values") : tr("Hide values")
        ) { model.toggleReveal(card.tracker) }
      }
    }
  }

  private var words: KeelChartWords {
    KeelChartWords(
      title: card.title, summary: card.summary, categoryAxis: tr("Day"),
      valueAxis: card.caption ?? card.title, noEntry: tr("No entry"), soFar: tr("so far"),
      value: { String($0) })
  }

  @ViewBuilder private var chart: some View {
    switch card.content {
    case .number(let value, let unit, let caption):
      reading(value, unit: unit, caption: caption)
    case .goal(let value, let target, let text, let of, let left, _):
      VStack(alignment: .leading, spacing: tokens.space.s8) {
        VStack(alignment: .leading, spacing: tokens.space.s2) {
          HStack(alignment: .firstTextBaseline, spacing: tokens.space.s4) {
            Text(verbatim: text)
              .keelType(.metric, weight: .semibold)
              .monospacedDigit()
              .foregroundStyle(Color(tokens.color.ink))
              .keelNumber(text)
            Text(verbatim: of)
              .keelType(.caption)
              .foregroundStyle(Color(tokens.color.muted))
              .monospacedDigit()
              .lineLimit(1)
              .minimumScaleFactor(0.8)
          }
          if let left {
            Text(verbatim: left)
              .keelType(.caption)
              .foregroundStyle(Color(tokens.color.muted))
              .monospacedDigit()
          }
        }
        // A ring's tile is set as the canvas's metric tile is, with no ring; a bar fills with what
        // is used, in the tracker's hue, never coloured as a judgement.
        if !ringed {
          KeelGoalBar(
            value: value, goal: target, hue: hue, title: card.title, summary: card.summary)
        }
      }
    case .bars(let buckets, let goal):
      KeelBarChart(buckets: buckets, goal: goal, hue: hue, words: words)
        .frame(height: 72)
    case .stacked(let buckets, let groups):
      VStack(alignment: .leading, spacing: tokens.space.s6) {
        let categories = groups.enumerated().map {
          KeelChartCategory(name: $1, hue: hue, step: max(0, 4 - $0))
        }
        KeelStackedBarChart(buckets: buckets, categories: categories, words: words)
          .frame(height: 72)
        KeelChartLegend(categories.map { KeelChartLegendItem(.step(hue, $0.step ?? 4), $0.name) })
      }
    case .compared(let buckets, let series):
      VStack(alignment: .leading, spacing: tokens.space.s6) {
        let categories = [
          KeelChartCategory(name: series[0], hue: hue, step: 1),
          KeelChartCategory(name: series[1], hue: hue),
        ]
        KeelGroupedBarChart(buckets: buckets, series: categories, words: words)
          .frame(height: 72)
        KeelChartLegend([
          KeelChartLegendItem(.step(hue, 1), series[0]), KeelChartLegendItem(.full(hue), series[1]),
        ])
      }
    case .line(let points, let trend, let goal, let scale):
      // A scale spans its own range with its ends and middle marked, as the rating boards draw
      // it; a trend crosses the days with no entry dotted, so it reads as one line.
      KeelLineChart(
        points: points, trend: trend, goal: goal, ticks: scale.map(Self.ticks) ?? [],
        domain: scale, gaps: trend == nil ? .broken : .dotted, hue: hue, words: words
      )
      .frame(height: 72)
    case .calendar(let columns, let rows, let months):
      KeelCalendarGrid(
        columns: columns, rowLabels: rows, columnLabels: months, cell: 16, gap: 3, hue: hue,
        words: words)
    case .strip(let days, let labels):
      KeelDayRow(days: days, labels: labels, hue: hue, words: words)
    case .rows(let rows, let scale):
      KeelBarRows(
        rows: rows.map {
          var row = $0
          row.hue = hue
          return row
        }, scale: scale, layout: .inline, words: words)
    case .table(let header, let rows):
      table(header, rows)
    }
  }

  /// A query's table: the column names in the caption role over Keel's table, then a row a
  /// group, its name first and its numbers after it, right-aligned under their names.
  private func table(_ header: [String], _ rows: [[String]]) -> some View {
    VStack(alignment: .leading, spacing: tokens.space.s6) {
      tableRow(header, role: .caption, first: \.muted, rest: \.muted)
      KeelTable(Array(rows.enumerated()), id: \.offset) { _, row in
        tableRow(row, role: .body, first: \.ink, rest: \.body).padding(.vertical, tokens.space.s8)
      }
    }
  }

  private func tableRow(
    _ words: [String], role: TypeRole, first: KeyPath<ColorRoles, DesignColor>,
    rest: KeyPath<ColorRoles, DesignColor>
  ) -> some View {
    HStack(spacing: tokens.space.s12) {
      ForEach(Array(words.enumerated()), id: \.offset) { index, word in
        Text(verbatim: word)
          .keelType(role)
          .monospacedDigit()
          .foregroundStyle(Color(tokens.color[keyPath: index == 0 ? first : rest]))
          // A word too long for its column wraps rather than losing its end.
          .lineLimit(2)
          .multilineTextAlignment(index == 0 ? .leading : .trailing)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : .trailing)
      }
    }
    .padding(.horizontal, tokens.space.s16)
  }

  /// Whether the card's goal is drawn as a ring, at its header's end.
  private var ringed: Bool {
    if case .goal(_, _, _, _, _, true) = card.content { return true }
    return false
  }

  /// A scale's ticks: its ends and, when whole, its middle.
  static func ticks(_ scale: ClosedRange<Double>) -> [KeelChartTick] {
    let middle = (scale.lowerBound + scale.upperBound) / 2
    let marks =
      middle == middle.rounded()
      ? [scale.lowerBound, middle, scale.upperBound]
      : [scale.lowerBound, scale.upperBound]
    return marks.map { KeelChartTick(value: $0, label: String(Int($0))) }
  }

  private func reading(_ value: String, unit: String?, caption: String?) -> some View {
    VStack(alignment: .leading, spacing: tokens.space.s2) {
      HStack(alignment: .firstTextBaseline, spacing: tokens.space.s4) {
        Text(verbatim: value)
          .keelType(.metric, weight: .semibold)
          .monospacedDigit()
          .foregroundStyle(Color(tokens.color.ink))
          .keelNumber(value)
        if let unit {
          Text(verbatim: unit).keelType(.caption).foregroundStyle(Color(tokens.color.muted))
        }
      }
      if let caption {
        Text(verbatim: caption)
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
          .monospacedDigit()
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}
