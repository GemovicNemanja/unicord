extension GoalVersion {
  /// Whether the version is a limit that tapers (`spec/engine/goals.md`, Limits that taper): an
  /// `at_most` goal of a period shorter than the lifetime, with `start_value` and a later `by`.
  var tapers: Bool {
    guard case .atMost? = comparator, let by, startValue != nil else { return false }
    return period != .calendar(.lifetime) && from < by
  }
}

extension History {
  /// The limit a tapering version sets for the period `span`: the pace line from the start on the
  /// version's `from` to the target on `by`, read on the period's last day, and the target from
  /// `by` on. A count's limit is the whole number at or below the line, which judges every whole
  /// count as the line does. Nil when the start's unit does not convert.
  func tapered(
    _ target: Double, _ version: GoalVersion, _ span: DaySpan, judged: TrackerRules, whole: Bool
  ) -> GoalVersion.Comparator? {
    guard let by = version.by, var start = version.startValue else { return nil }
    if let unit = version.startUnit, let to = judged.unit, unit != to {
      guard let converted = judged.units.convert(start, from: unit, to: to) else { return nil }
      start = converted
    }
    let day = Swift.min(span.last, by)
    let share = Double(Swift.max(0, version.from.days(to: day))) / Double(version.from.days(to: by))
    let line = Formulas.significant(start + (target - start) * share)
    return .atMost(whole ? line.rounded(.down) : line)
  }
}
