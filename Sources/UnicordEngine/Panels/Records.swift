import UnicordFormat

extension PanelResult {
  /// One best a records panel lists (`spec/engine/panels.md`, Records): a record the tracker
  /// declares, one per group of it, or the best day of its primary, its longest streak or its
  /// longest gap.
  public struct Record: Sendable, Equatable {
    public enum Kind: String, Sendable {
      case declared
      case bestDay = "best_day"
      case longestStreak = "longest_streak"
      case longestGap = "longest_gap"
    }

    public var kind: Kind
    /// A declared record's `label`, else its path.
    public var label: String?
    /// The group a declared record with `group_by` keeps this record for.
    public var group: String?
    /// The best value: for a streak its units, for a gap its days. Nil when nothing set one yet.
    public var value: Double?
    /// The days of the entry, day, period, run or gap that holds the record.
    public var first: Day?
    public var last: Day?
    /// A streak's unit.
    public var per: Period?
    /// The run or gap reaches today, so it may still grow.
    public var open = false
    /// False for what this reader does not compute: a row-level record, `for_each`, a path the
    /// tracker does not hold, or a value it cannot read. Nothing is shown as its value.
    public var computed = true
    /// The value's unit, nil for a count of units or days; a duration is in seconds.
    public var unit: String?
    public var duration = false
  }
}

extension Formulas {
  /// The records over `span`: each the tracker declares, then the best day of its primary, its
  /// longest streak and its longest gap. Ties keep the earlier record.
  func records(span: DaySpan) -> [PanelResult.Record] {
    let today = history.today
    let first = Swift.max(span.first, start)
    let last = Swift.min(span.last, today)
    guard first <= last else { return [] }
    var records: [PanelResult.Record] = []
    for written in rules.definition["records"]?.items ?? [] {
      records += declared(written, from: first, through: last)
    }
    if let best = bestDay(from: first, through: last) { records.append(best) }
    // A streak of intervals has no days to count in a row, so it is left out, as Today leaves it.
    if let streak = streak(), !streak.interval {
      var record = PanelResult.Record(kind: .longestStreak, per: streak.unit)
      // The first longest run: a later one of the same length does not take the record.
      if let run = streak.runs.reduce(
        nil,
        { (best: StreakResult.Run?, run) in
          run.length > (best?.length ?? 0) ? run : best
        }), run.last >= first, run.first <= last
      {
        record.value = Double(run.length)
        (record.first, record.last) = (run.first, run.last)
        record.open = run == streak.runs.last && streak.current == run.length && streak.current > 0
      }
      records.append(record)
    }
    records.append(gap(from: first, through: last))
    return records
  }

  /// A declared record's rows: one, or one per group with `group_by`.
  private func declared(_ written: Value, from first: Day, through last: Day)
    -> [PanelResult.Record]
  {
    let path = written["of"]?.string ?? "value"
    let level = written["level"]?.string ?? "day"
    let groupBy = written["group_by"]?.string
    let filter = written["where"].map { $0.string.flatMap(Predicate.init) }
    let read = rules.judged(by: path)
    var record = PanelResult.Record(
      kind: .declared, label: written["label"]?.string ?? path,
      unit: read.kind == .duration ? nil : read.unit, duration: read.kind == .duration)
    let less = written["best"]?.string == "min"
    let computes =
      level != "row" && written["for_each"] == nil && Panel.holds(path, rules)
      && (groupBy == nil || (level == "entry" && groupBy.map { Panel.holds($0, rules) } == true))
      && filter != .some(nil)
    let unread = PanelResult.Record(kind: .declared, label: record.label, computed: false)
    guard computes else { return [unread] }
    let selection = Selection(path: path == "value" ? nil : path, filter: filter ?? nil)
    var order: [String] = []
    var bests: [String: PanelResult.Record] = [:]
    func offer(_ value: Double, _ key: String, _ from: Day, _ to: Day) {
      if bests[key] == nil { order.append(key) }
      if let held = bests[key]?.value, less ? value >= held : value <= held { return }
      var best = record
      best.group = groupBy == nil ? nil : key
      (best.value, best.first, best.last) = (value, from, to)
      bests[key] = best
    }
    if level == "entry" {
      for offset in 0...first.days(to: last) {
        let day = first.adding(days: offset)
        for reading in history.readings[day] ?? [] where keeps(selection, reading) {
          let scope = Scope(level: .day(day), depth: 1, entry: reading)
          switch evaluate(.name(path), scope) {
          case .number(let value, _):
            let key = groupBy.map { reading.value(of: $0, rules) ?? Self.noGroup } ?? ""
            offer(value, key, day, day)
          case .uncertain: return [unread]
          default: continue
          }
        }
      }
    } else {
      let period = Period(rawValue: level) ?? .day
      for bucket in buckets(selection, of: period, from: first, through: last) {
        guard !bucket.uncertain else { return [unread] }
        if let value = bucket.value { offer(value, "", bucket.first, bucket.last) }
      }
    }
    record.group = nil
    return order.isEmpty ? [record] : order.compactMap { bests[$0] }
  }

  /// The best day of the primary, the way its `direction` or the tracker's `polarity` says is
  /// better; nil when neither way is, or for a check, whose days are only done or not.
  private func bestDay(from first: Day, through last: Day) -> PanelResult.Record? {
    let polarity = rules.definition["polarity"]?.string ?? "build"
    let direction =
      rules.definition.at(["value", "direction"])?.string
      ?? ["build": "up", "limit": "down"][polarity] ?? "none"
    guard direction != "none", rules.kind != .check, rules.kind != .other else { return nil }
    var record = PanelResult.Record(
      kind: .bestDay, unit: rules.kind == .duration ? nil : rules.unit,
      duration: rules.kind == .duration)
    // A day whose value is uncertain sets no record.
    for bucket in buckets(Selection(), of: .day, from: first, through: last) {
      guard let value = bucket.value else { continue }
      if let held = record.value, direction == "down" ? value >= held : value <= held { continue }
      (record.value, record.first, record.last) = (value, bucket.first, bucket.last)
    }
    return record
  }

  /// The longest run of days without an entry after the first day with one; a run that reaches
  /// yesterday while today has none is open.
  private func gap(from first: Day, through last: Day) -> PanelResult.Record {
    var record = PanelResult.Record(kind: .longestGap)
    var since: Day?
    var seen = false
    func close(_ end: Day, open: Bool) {
      guard let start = since, start <= end else { return }
      let length = start.days(to: end) + 1
      guard length > Int(record.value ?? 0) else { return }
      (record.value, record.first, record.last, record.open) = (Double(length), start, end, open)
    }
    for offset in 0...first.days(to: last) {
      let day = first.adding(days: offset)
      if !(history.readings[day] ?? []).isEmpty {
        if seen { close(day.adding(days: -1), open: false) }
        (seen, since) = (true, nil)
      } else if seen, since == nil {
        since = day
      }
    }
    // Today without an entry is not yet missed; a span that ends earlier ends the gap with it.
    if since != nil {
      if last == history.today {
        close(last.adding(days: -1), open: true)
      } else {
        close(last, open: false)
      }
    }
    return record
  }
}
