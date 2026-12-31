extension History {
  /// A goal version's value when its `field` names a metric (`spec/engine/checklists.md`, A goal
  /// on a day metric): a day metric's value on the period's one day, with its unit as the judged
  /// rules'. Nil when the field names no metric. Uncertain for a metric of another level, a period
  /// longer than a day, another measure, a `where` or `for`, a partitioned tracker, a value that is
  /// not a number, and without the boundary and instant `Formulas` gives.
  func metricMeasure(_ version: GoalVersion, _ span: DaySpan) -> (
    value: Reduced, judged: TrackerRules
  )? {
    guard let field = version.field,
      let metric = rules.metrics.first(where: { $0.name == field })
    else { return nil }
    var judged = rules.judged(by: field)
    let uncertain = (Reduced(number: nil, uncertain: true), judged)
    guard metric.level == .day, span.count == 1, version.measure == .value,
      version.filter == nil, version.partitions == nil, rules.partition == nil,
      !version.unsupported, let boundary, let now
    else { return uncertain }
    switch Formulas(history: self, boundary: boundary, now: now).metric(field, on: span.first) {
    case .number(let value, let unit):
      judged.unit = unit
      return (Reduced(number: value), judged)
    case .null: return (Reduced(number: nil), judged)
    default: return uncertain
    }
  }
}
