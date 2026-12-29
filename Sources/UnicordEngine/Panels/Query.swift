import UnicordFormat

/// A query panel's keys (`spec/format/dashboard.md`, Query panels): its source, grouping, columns,
/// order and limit. What `spec/engine/panels.md`, Query panels, does not compute reads as nil.
public struct Query: Sendable, Equatable {
  public enum Source: String, Sendable {
    case entries, days
  }

  /// How elements are split into groups: not at all, by a path, or by an expression.
  public enum Grouping: Sendable, Equatable {
    case none
    case path(String)
    case expression(Expression)
  }

  public enum Stat: String, Sendable {
    case count, sum, mean, min, max
    case distinctDays = "distinct_days"
  }

  /// One column: a stat of a path over each group's elements.
  public struct Column: Sendable, Equatable {
    public var id: String
    public var label: String?
    /// Nil for the primary.
    public var path: String?
    public var stat: Stat
  }

  public struct Order: Sendable, Equatable {
    public var id: String
    public var descending: Bool
  }

  public var source: Source
  public var grouping: Grouping
  public var columns: [Column]
  public var sort: [Order]
  public var limit: Int?

  /// The query a panel writes, or nil when it asks for what is not computed: another source,
  /// `having`, an expression or rank column, an unknown stat, or a path the tracker does not hold.
  init?(_ written: Value, rules: TrackerRules) {
    guard let word = written["source"]?.string, let source = Source(rawValue: word),
      written["having"] == nil
    else { return nil }
    self.source = source
    switch written["group_by"] {
    case nil: grouping = rules.partition.map(Grouping.path) ?? .none
    case let value? where value.string == "none": grouping = .none
    case let value?:
      if let path = value.string {
        guard Panel.holds(path, rules) else { return nil }
        grouping = .path(path)
      } else if let text = value["expr"]?.string,
        let expression = try? Expression.parse(text, units: rules.units.registry)
      {
        grouping = .expression(expression)
      } else {
        return nil
      }
    }
    var columns: [Column] = []
    for item in written["columns"]?.items ?? [] {
      let path = item["field"]?.string
      guard let stat = item["stat"]?.string.flatMap(Stat.init(rawValue:)),
        let id = item["id"]?.string ?? path, path.map({ Panel.holds($0, rules) }) ?? true
      else { return nil }
      columns.append(
        Column(id: id, label: item["label"]?.string, path: path == "value" ? nil : path, stat: stat)
      )
    }
    guard !columns.isEmpty else { return nil }
    self.columns = columns
    let orders = written["sort"].map {
      $0.items?.compactMap(\.string) ?? [$0.string].compactMap { $0 }
    }
    sort = []
    for order in orders ?? [] {
      let parts = order.split(separator: " ").map(String.init)
      guard parts.count == 2, columns.contains(where: { $0.id == parts[0] }),
        parts[1] == "asc" || parts[1] == "desc"
      else { return nil }
      sort.append(Order(id: parts[0], descending: parts[1] == "desc"))
    }
    limit = written["limit"]?.integer
  }
}

extension PanelResult {
  /// A query panel's result: one row per group, each with how many elements it holds and its
  /// value in each column.
  public struct Table: Sendable, Equatable {
    public struct Row: Sendable, Equatable {
      /// The group's value as text; `Formulas.noGroup` for the elements without one.
      public var key: String
      /// The entries or days the group holds, so a split always shows each group's size.
      public var size: Int
      public var values: [Double?]
    }

    public var rows: [Row]
    /// Each column's unit, nil for a count or a duration, and whether it is a duration in seconds.
    public var units: [String?]
    public var durations: [Bool]
    /// The entries or days the query read, each counted once.
    public var elements: Int
    /// An element can fall in several groups, so the groups do not add up to the whole.
    public var multi: Bool
    /// More groups than `groups_per_result` were found, and the rest are cut.
    public var cut: Bool
    /// Something this reader does not compute stands behind a value; nothing is shown.
    public var uncertain: Bool
  }
}

extension Formulas {
  /// A query over the days of `span` (`spec/engine/panels.md`, Query panels): its elements, which
  /// are the kept entries or the days that have begun, split into groups, each column a stat over
  /// a group's elements.
  func table(_ query: Query, filter: Predicate?, span: DaySpan) -> PanelResult.Table {
    let today = history.today
    let first = Swift.max(span.first, start)
    var elements: [(day: Day, entry: Reading?)] = []
    if first <= span.last {
      for offset in 0...first.days(to: span.last) {
        let day = first.adding(days: offset)
        let kept = (history.readings[day] ?? []).filter {
          filter?.holds($0, history.rules) ?? true
        }
        switch query.source {
        case .entries: elements += kept.map { (day, $0) }
        // Today counts once it has an entry, as a bucket's days do.
        case .days where day < today || (day == today && !kept.isEmpty): elements.append((day, nil))
        case .days: break
        }
      }
    }
    let reads = query.columns.map { column in
      (history.rules.judged(by: column.path), column.stat == .count || column.stat == .distinctDays)
    }
    var table = PanelResult.Table(
      rows: [], units: reads.map { $1 || $0.kind == .duration ? nil : $0.unit },
      durations: reads.map { !$1 && $0.kind == .duration }, elements: elements.count,
      multi: false, cut: false, uncertain: false)
    var order: [String] = []
    var members: [String: [(day: Day, entry: Reading?)]] = [:]
    for element in elements {
      guard let keys = keys(query.grouping, element.day, element.entry) else {
        table.uncertain = true
        return table
      }
      if keys.count > 1 { table.multi = true }
      for key in keys {
        if members[key] == nil { order.append(key) }
        members[key, default: []].append(element)
      }
    }
    if case .path(let path) = query.grouping,
      history.rules.definition.at(["fields", path, "multiple"])?.bool == true
    {
      table.multi = true
    }
    for key in order {
      let group = members[key] ?? []
      var values: [Double?] = []
      for column in query.columns {
        guard let value = stat(column, group) else {
          table.uncertain = true
          return table
        }
        values.append(value)
      }
      table.rows.append(PanelResult.Table.Row(key: key, size: group.count, values: values))
    }
    table.rows = sorted(table.rows, query)
    let most = Swift.min(query.limit ?? Int.max, FormatLimits.value("groups_per_result"))
    table.cut = table.rows.count > FormatLimits.value("groups_per_result")
    table.rows = Array(table.rows.prefix(most))
    return table
  }

  /// The groups an element falls in: the path's value, each member of a list or of the entry's
  /// tags, or the expression's value; nil when one is uncertain.
  private func keys(_ grouping: Query.Grouping, _ day: Day, _ entry: Reading?) -> [String]? {
    let scope = Scope(level: .day(day), depth: 1, entry: entry)
    switch grouping {
    case .none: return [""]
    case .path(let path):
      if let entry {
        guard let written = entry.value(of: path, history.rules) else { return [Self.noGroup] }
        let multiple = history.rules.definition.at(["fields", path, "multiple"])?.bool == true
        return multiple ? EntryLine.split(written, at: ",").map(EntryLine.unquoted) : [written]
      }
      return key(evaluate(.name(path), scope)).map { [$0] }
    case .expression(.path(.name(let base), "tags")) where base == "entry" || base == "self":
      // A tag's intensity after `:` is not part of the group.
      let tags = (entry?.entry?.tags ?? []).map {
        String($0.drop { $0 == "#" }.prefix { $0 != ":" })
      }
      return tags.isEmpty ? [Self.noGroup] : Array(Set(tags)).sorted()
    case .expression(let expression):
      return key(evaluate(expression, scope)).map { [$0] }
    }
  }

  private func key(_ value: FormulaValue) -> String? {
    switch value {
    case .number(let number, _): Reading.text(number)
    case .text(let text): text
    case .bool(let flag): flag ? "true" : "false"
    case .date(let day): day.description
    case .null: Self.noGroup
    default: nil
    }
  }

  /// A column's stat over a group's elements: `count` counts the values, a check's only where it
  /// holds, and `distinct_days` the days with a value. Nil when a value is uncertain.
  private func stat(_ column: Query.Column, _ group: [(day: Day, entry: Reading?)]) -> Double?? {
    var numbers: [Double] = []
    var days: Set<Day> = []
    var counted = 0
    for (day, entry) in group {
      let scope = Scope(level: .day(day), depth: 1, entry: entry)
      switch evaluate(.name(column.path ?? "value"), scope) {
      case .number(let value, _):
        numbers.append(value)
        days.insert(day)
        counted += 1
      case .bool(let flag):
        numbers.append(flag ? 1 : 0)
        days.insert(day)
        counted += flag ? 1 : 0
      case .null: continue
      case .uncertain: return nil
      default:
        days.insert(day)
        counted += 1
      }
    }
    switch column.stat {
    case .count: return .some(Double(counted))
    case .distinctDays: return .some(Double(days.count))
    case .sum: return .some(numbers.isEmpty ? nil : numbers.reduce(0, +))
    case .mean: return .some(numbers.isEmpty ? nil : numbers.reduce(0, +) / Double(numbers.count))
    case .min: return .some(numbers.min())
    case .max: return .some(numbers.max())
    }
  }

  /// The rows in the query's order, missing values last; without one, numeric groups in their
  /// order and others by size, most first. The group without a value always comes last.
  private func sorted(_ rows: [PanelResult.Table.Row], _ query: Query) -> [PanelResult.Table.Row] {
    let numeric = rows.allSatisfy { $0.key == Self.noGroup || Double($0.key) != nil }
    func before(_ a: PanelResult.Table.Row, _ b: PanelResult.Table.Row) -> Bool {
      if (a.key == Self.noGroup) != (b.key == Self.noGroup) { return b.key == Self.noGroup }
      for order in query.sort {
        guard let index = query.columns.firstIndex(where: { $0.id == order.id }) else { continue }
        switch (a.values[index], b.values[index]) {
        case (let x?, let y?) where x != y: return order.descending ? x > y : x < y
        case (.some, nil): return true
        case (nil, .some): return false
        default: continue
        }
      }
      guard query.sort.isEmpty else { return false }
      if numeric, let x = Double(a.key), let y = Double(b.key) { return x < y }
      return a.size > b.size
    }
    // Stable: equal rows keep the order their groups first appear in.
    return rows.enumerated().sorted {
      before($0.element, $1.element) || (!before($1.element, $0.element) && $0.offset < $1.offset)
    }
    .map(\.element)
  }
}
