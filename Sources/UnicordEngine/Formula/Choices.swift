import UnicordFormat

/// A choice path as a union and `share_of_options` read it (`spec/engine/checklists.md`): the
/// options its definition declares, those retired, and the former words each option replaced.
struct ChoiceOptions: Sendable, Equatable {
  /// The path: `value` for the positional value, else a field.
  var path: String
  var multiple: Bool
  /// The options the definition lists, in its order, its own option set's included; nil for a set
  /// only `registry.md` holds, which this reader does not see.
  var declared: [String]?
  /// Each retired option with the first day a new value of it is refused.
  var retired: [String: Day]
  /// Each former word with the option it reads as.
  var former: [String: String]

  /// The choice a path names in a tracker definition; nil when it names no choice.
  init?(_ path: String, in definition: Value) {
    let spec = path == "value" ? definition["value"] : definition.at(["fields", path])
    guard let spec, spec["kind"]?.string == "choice" else { return nil }
    self.path = path
    multiple = spec["multiple"]?.bool == true
    var options = spec["options"]
    if let name = options?.string, name.hasPrefix("$") {
      options = definition.at(["option_sets", String(name.dropFirst())])
    }
    declared = options?.items?.compactMap(Self.word)
    var retired: [String: Day] = [:]
    for member in spec["retired_options"]?.members ?? [] {
      if let day = member.value.string.flatMap({ Day($0) }) { retired[member.key] = day }
    }
    self.retired = retired
    var former: [String: String] = [:]
    for member in spec["former_options"]?.members ?? [] {
      for old in member.value.items?.compactMap(Self.word) ?? [] { former[old] = member.key }
    }
    self.former = former
  }

  /// An option as YAML holds it: a word, or a number written as one (`"10"`).
  private static func word(_ value: Value) -> String? {
    value.string ?? value.number.map(TrackerRules.text)
  }

  /// The declared options a scope whose first day is `day` counts: those not retired by then.
  func counted(from day: Day) -> [String]? {
    declared?.filter { option in retired[option].map { $0 > day } ?? true }
  }

  /// The options one entry holds, each former word read as its option: none for an entry that
  /// holds only a status or `?`.
  func options(of reading: Reading) -> [String] {
    guard let line = reading.entry else { return [] }
    var written: [String]
    if path == "value" {
      written = line.words.filter { !$0.hasPrefix("[[") }
      // `partial` may stand before a value of the kind (`spec/format/fields.md`, Statuses).
      if written.first == "partial" { written.removeFirst() }
      if written.count == 1, Reading.statuses.contains(written[0]) || written[0] == "?" {
        return []
      }
    } else {
      written = line.field(path).map { [$0] } ?? []
    }
    return written.flatMap { EntryLine.split($0, at: ",") }.map(EntryLine.unquoted)
      .filter { !$0.isEmpty }.map { former[$0] ?? $0 }
  }

  /// The options the readings hold, each once: the declared ones in the definition's order, then
  /// the others in the order first written.
  func union(_ readings: [Reading]) -> [String] {
    var seen: [String] = []
    for reading in readings {
      for option in options(of: reading) where !seen.contains(option) { seen.append(option) }
    }
    let declared = (declared ?? []).filter(seen.contains)
    return declared + seen.filter { !declared.contains($0) }
  }
}

extension Formulas {
  /// A `multiple` choice read as a path: on an entry the options it holds, at a day or in a
  /// bucket the union over its entries, `null` when they hold none; uncertain at the `now` level
  /// outside a reducer. Nil when the name is no `multiple` choice.
  func union(_ name: String, _ scope: Scope) -> FormulaValue? {
    guard let choice = ChoiceOptions(name, in: rules.definition), choice.multiple else {
      return nil
    }
    let readings: [Reading]
    if let entry = scope.entry {
      readings = [entry]
    } else {
      switch scope.level {
      case .day(let day): readings = history.readings[day] ?? []
      case .period(let span):
        readings = history.readings.keys.filter(span.contains).sorted()
          .flatMap { history.readings[$0] ?? [] }
      case .now, .nowIn: return .uncertain
      }
    }
    let union = choice.union(readings)
    return union.isEmpty ? .null : .list(union.map(FormulaValue.text))
  }

  /// `share_of_options(x)`: the share of the choice's declared options, those not retired by the
  /// scope's first day, that the union of `x` over the entries the scope sees holds. With no
  /// option in the scope it is a reducer of nothing, as `sum` is; uncertain on one entry, for a set
  /// only `registry.md` holds and for anything but a choice.
  func shareOfOptions(_ argument: Expression, _ scope: Scope) -> FormulaValue {
    guard scope.entry == nil, case .name(let name) = argument,
      let choice = ChoiceOptions(name, in: rules.definition)
    else { return .uncertain }
    let (first, last, end) = bounds(scope, since: nil)
    guard let counted = choice.counted(from: first), !counted.isEmpty else { return .uncertain }
    var readings: [Reading] = []
    for day in history.readings.keys.filter({ $0 >= first && $0 <= last }).sorted() {
      for entry in history.readings[day] ?? [] {
        let at = entry.instant ?? boundary.window(of: day).start.milliseconds
        if let end, at > end { continue }
        readings.append(entry)
      }
    }
    let union = choice.union(readings)
    guard !union.isEmpty else { return empty(argument, scope, since: nil) }
    let held = counted.count(where: union.contains)
    return .number(Self.significant(Double(held) / Double(counted.count)), unit: nil)
  }
}
