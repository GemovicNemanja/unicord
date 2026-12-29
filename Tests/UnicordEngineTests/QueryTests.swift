import Testing
import UnicordFormat

@testable import UnicordEngine

/// Query panels (spec/engine/panels.md, Query panels): elements split into groups that fan out
/// over lists, each with its size, the group without a value last, and what is not computed left
/// undrawn.
@Suite struct QueryTests {
  static let scale = "value: {kind: scale, min: 1, max: 5}"

  @Test func entriesFanOutOverTheirTagsAndEachGroupKeepsItsSize() throws {
    let result = try PanelTests.result(
      Self.scale,
      [
        "2026-12-14": ["09:00 4 #walk #sun", "20:00 2"], "2026-12-15": ["09:00 3 #walk:2"],
        "2026-12-16": ["09:00 5 #work"],
      ],
      panel: """
        {tracker: t, source: entries, period: {rolling: "7d"}, group_by: {expr: "entry.tags"}, \
        columns: [{id: mood, field: value, stat: mean}, {id: days, field: value, \
        stat: distinct_days}], sort: "days desc"}
        """)
    #expect(result.panel.chart == .table && result.panel.drawn)
    let table = try #require(result.table)
    // Ties keep the order their groups first appear in; the untagged entry is its own group, last.
    #expect(table.rows.map(\.key) == ["walk", "sun", "work", Formulas.noGroup])
    #expect(table.rows.map(\.size) == [2, 1, 1, 1])
    #expect(table.rows.map(\.values) == [[3.5, 2], [4, 1], [5, 1], [2, 1]])
    #expect(table.multi && table.elements == 4 && !table.uncertain)
  }

  @Test func daysGroupByWeekdayAndCountOnlyWhatHolds() throws {
    let result = try PanelTests.result(
      "value: {kind: check}",
      ["2026-12-08": ["done"], "2026-12-14": ["done"], "2026-12-15": ["failed"]],
      panel: """
        {tracker: t, source: days, period: {rolling: "14d"}, chart: bars, \
        group_by: {expr: "weekday(it.date)"}, columns: [{id: done, field: value, stat: count}]}
        """)
    let table = try #require(result.table)
    // From the tracker's start on the 3rd through yesterday: today has no entry yet.
    #expect(table.elements == 13 && result.panel.chart == .bars)
    #expect(table.rows.map(\.key) == ["1", "2", "3", "4", "5", "6", "7"])
    #expect(table.rows[1].size == 2 && table.rows[1].values == [1])
    #expect(table.rows[0].values == [1] && table.rows[2].size == 1 && table.rows[2].values == [0])
    let cut = try PanelTests.result(
      "value: {kind: check}", ["2026-12-08": ["done"]],
      panel: """
        {tracker: t, source: days, period: {rolling: "14d"}, group_by: {expr: "weekday(it.date)"}, \
        columns: [{id: total, field: value, stat: count}], limit: 2}
        """)
    #expect(cut.table?.rows.map(\.key) == ["1", "2"])
  }

  @Test func whatAQueryDoesNotComputeIsNotDrawn() throws {
    for panel in [
      "{tracker: t, source: entries, columns: [{id: total, field: value, stat: count}], having: \"total > 1\"}",
      "{tracker: t, source: entries, columns: [{rank: true}]}",
      "{tracker: t, source: partitions, columns: [{id: total, field: value, stat: count}]}",
      "{tracker: t, source: entries, columns: [{id: total, field: value, stat: median}]}",
      "{tracker: t, columns: [{id: total, field: value, stat: count}]}",
    ] {
      let result = try PanelTests.result(Self.scale, ["2026-12-14": ["09:00 4"]], panel: panel)
      #expect(!result.panel.drawn && result.table == nil, "\(panel)")
    }
  }
}
