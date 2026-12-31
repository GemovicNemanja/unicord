import UnicordEngine
import UnicordFormat

extension FolderLibrary {
  public func dashboards() async -> [DashboardToday] {
    let now = clock()
    let view = read(now: now)
    return view.dashboards.map { frontmatter in
      DashboardToday(
        name: frontmatter["name"]?.string ?? "",
        title: frontmatter["title"]?.string
          ?? frontmatter["name"]?.string ?? "",
        icon: frontmatter["icon"]?.string, order: frontmatter["order"]?.integer,
        panels: (frontmatter["panels"]?.items ?? []).map { written in
          panel(written, period: frontmatter["period"], view: view, now: now)
        })
    }.sorted { ($0.order ?? .max, $0.name) < ($1.order ?? .max, $1.name) }
  }

  /// One panel computed for the tracker it names, or its first series' or first of `trackers`;
  /// a tracker left out for its problems draws none.
  func panel(_ written: Value, period: Value?, view: FolderView, now: Int) -> PanelToday {
    let several = written["series"]?.items?.compactMap { $0["tracker"]?.string } ?? []
    let listed = written["trackers"]?.items?.compactMap(\.string) ?? []
    let name = written["tracker"]?.string ?? several.first ?? listed.first ?? ""
    guard let tracker = view.tracker(named: name) else {
      let stub = view.leftOut.first { $0.slug == name }
      var panel = PanelToday(
        tracker: name, title: stub?.name ?? name, chart: written["chart"]?.string ?? "number",
        first: "", last: "", sensitive: stub?.sensitive ?? false)
      (panel.drawn, panel.problems) = (false, ["link_unresolved"])
      return panel
    }
    let rules = tracker.rules
    let formulas = self.formulas(tracker, now: now)
    // Each other tracker a series reads, by the name written; one the folder does not keep is
    // left for the engine to name.
    var others: [String: TrackerFile] = [:]
    for other in Set(several + listed) where other != name {
      others[other] = view.tracker(named: other)
    }
    let result = formulas.panel(
      Panel(
        written, dashboardPeriod: period, rules: rules,
        trackers: others.mapValues(\.rules).merging([name: rules]) { $1 }),
      trackers: others.mapValues { self.formulas($0, now: now) })
    let resolved = result.panel
    let frontmatter = tracker.frontmatter
    var panel = PanelToday(
      tracker: tracker.slug, title: frontmatter["title"]?.string ?? tracker.slug,
      chart: resolved.chart.rawValue, period: Self.word(resolved.span), days: result.span.count,
      first: result.span.first.description, last: result.span.last.description,
      sensitive: frontmatter["sensitivity"]?.string == "sensitive")
    panel.icon = frontmatter["icon"]?.string
    panel.color = frontmatter["color"]?.string
    (panel.label, panel.size, panel.surfaces) = (resolved.label, resolved.size, resolved.surfaces)
    (panel.show, panel.field, panel.bucket) =
      (resolved.show, resolved.selection.path, resolved.bucket?.rawValue)
    let path = resolved.selection.path
    let declared = rules.metrics.first { $0.name == path }
    panel.fieldLabel =
      declared?.label ?? path.flatMap { frontmatter.at(["fields", $0, "label"])?.string }
    (panel.unit, panel.duration) = (result.unit, result.duration)
    panel.countsDays = resolved.selection.stat == .distinctDays
    panel.marks = result.marks
    panel.session = rules.session
    let field =
      path.flatMap { frontmatter.at(["fields", $0]) } ?? (path == nil ? frontmatter["value"] : nil)
    if field?["kind"]?.string == "scale", let low = field?["min"]?.number,
      let high = field?["max"]?.number, low < high
    {
      panel.scale = low...high
    }
    panel.buckets = result.cells.map(Self.bucket)
    panel.value = result.whole.value
    (panel.daysWithData, panel.daysCounted) = (result.whole.daysWithData, result.whole.days)
    panel.uncertain = result.whole.uncertain || result.metric == .uncertain
    if var value = result.metric, let declared {
      // A quantity of time, such as minutes a formula multiplies by, shows as a duration.
      if case .number(let number, let unit?) = value, unit != "s",
        let seconds = rules.units.convert(number, from: unit, to: "s")
      {
        value = .number(seconds, unit: "s")
      }
      panel.text = Display.formula(value, declared, zone)
      panel.unit = panel.text?.unit
      if case .number(let seconds, "s") = value {
        (panel.duration, panel.value, panel.unit) = (true, seconds, nil)
      }
    }
    if let comparator = result.goal?.comparator ?? result.line, let goal = resolved.goal {
      let (low, target): (Double?, Double) =
        switch comparator {
        case .atLeast(let value), .atMost(let value), .exactly(let value): (nil, value)
        case .between(let low, let high): (low, high)
        }
      panel.goal = PanelToday.Goal(
        name: goal, comparator: Display.comparator(comparator) ?? "", target: target, low: low,
        value: result.goal?.value, remaining: result.goal?.remaining,
        state: result.goal?.state.rawValue, ends: result.goal?.last.description)
    }
    panel.line = result.line != nil
    (panel.trend, panel.compare) = (result.trend, result.compare)
    panel.groups = result.groups.map { PanelToday.Group(name: $0.name, values: $0.values) }
    if let query = resolved.query, let table = result.table {
      panel.table = Self.table(query, table, frontmatter)
      panel.uncertain = panel.uncertain || table.uncertain
    }
    panel.records = result.records?.map { record in
      var mapped = PanelToday.Record(
        kind: record.kind.rawValue, label: record.label, group: record.group, value: record.value)
      (mapped.first, mapped.last) = (record.first?.description, record.last?.description)
      (mapped.per, mapped.open, mapped.computed) = (
        record.per?.rawValue, record.open, record.computed
      )
      (mapped.unit, mapped.duration) = (record.unit, record.duration)
      return mapped
    }
    panel.streak = result.streak.flatMap { $0.interval ? nil : $0 }.map {
      StreakToday(
        current: $0.current, best: $0.longest, unit: $0.unit.rawValue, runs: $0.runs.count)
    }
    panel.summary = Self.summary(result.summary)
    panel.series = result.series.map { item in
      let file = others[item.series.tracker] ?? tracker
      var series = PanelToday.Series(
        tracker: file.slug, title: file.frontmatter["title"]?.string ?? file.slug,
        chart: item.series.chart.rawValue, axis: item.series.axis.rawValue)
      (series.color, series.label, series.field) =
        (file.frontmatter["color"]?.string, item.series.label, item.series.selection.path)
      (series.unit, series.duration) = (item.unit, item.duration)
      series.buckets = item.cells.map(Self.bucket)
      (series.trend, series.compare) = (item.trend, item.compare)
      series.summary = Self.summary(item.summary)
      return series
    }
    panel.sensitive =
      panel.sensitive
      || panel.series.contains {
        view.tracker(named: $0.tracker)?.frontmatter["sensitivity"]?.string == "sensitive"
      }
    if let pace = result.pace {
      panel.pace = PanelToday.Pace(
        expected: pace.expected, elapsed: pace.elapsed, days: pace.days,
        difference: pace.difference)
    }
    (panel.problems, panel.drawn) = (resolved.problems, resolved.drawn)
    return panel
  }

  /// A tracker's formulas as of `now`, on its own days and judged by its settings.
  func formulas(_ tracker: TrackerFile, now: Int) -> Formulas {
    let history = History(
      rules: tracker.rules, readings: tracker.readings, today: today(tracker, now: now),
      settings: tracker.judgement)
    let boundary = DayBoundary(zone: zone, rollover: tracker.rollover)
    return Formulas(history: history, boundary: boundary, now: Instant(milliseconds: now))
  }

  static func bucket(_ cell: PanelResult.Cell) -> PanelToday.Bucket {
    PanelToday.Bucket(
      first: cell.bucket.first.description, last: cell.bucket.last.description,
      state: cell.bucket.state.rawValue, value: cell.bucket.value, days: cell.bucket.days,
      daysWithData: cell.bucket.daysWithData, goal: cell.goal?.rawValue, mark: cell.mark)
  }

  static func summary(_ computed: PanelResult.Summary) -> PanelToday.Summary {
    var summary = PanelToday.Summary()
    (summary.closed, summary.withData) = (computed.closed, computed.withData)
    (summary.mean, summary.met, summary.judged) = (computed.mean, computed.met, computed.judged)
    (summary.highest, summary.first, summary.last) =
      (computed.highest, computed.first, computed.last)
    return summary
  }

  /// A span as `PanelToday.period` words it.
  static func word(_ span: Panel.Span) -> String {
    switch span {
    case .period(let period): period.rawValue
    case .rolling: "rolling"
    case .dates: "dates"
    case .cycle: "cycle"
    }
  }

  /// A query's rows as `PanelToday.Table` gives them, each value labelled as its field declares.
  static func table(_ query: Query, _ table: PanelResult.Table, _ tracker: Value)
    -> PanelToday.Table
  {
    let columns = query.columns.enumerated().map { index, column in
      PanelToday.Table.Column(
        id: column.id, label: column.label, stat: column.stat.rawValue, unit: table.units[index],
        duration: table.durations[index])
    }
    var path: String?
    if case .path(let grouped) = query.grouping { path = grouped }
    let field =
      path == nil || path == "value" ? tracker["value"] : tracker.at(["fields", path ?? ""])
    let labels = field?["labels"]?.items?.compactMap { $0.string } ?? []
    let low = field?["min"]?.number ?? 0
    var weekdays = false
    if case .expression(.call("weekday", _)) = query.grouping { weekdays = true }
    return PanelToday.Table(
      source: query.source.rawValue, group: field?["label"]?.string, columns: columns,
      rows: table.rows.map { row in
        // A scale's labels name its values from its lowest.
        let index = Double(row.key).map { Int($0 - low) }
        let label = index.flatMap { labels.indices.contains($0) ? labels[$0] : nil }
        return PanelToday.Table.Row(key: row.key, label: label, size: row.size, values: row.values)
      }, elements: table.elements, multi: table.multi, cut: table.cut, weekdays: weekdays)
  }
}
