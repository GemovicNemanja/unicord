/// One problem binding an entry line to its tracker, with the registry's severity and message for
/// its code (`spec/format/diagnostics.json`), the part of the line it is in, and what to write
/// instead when one thing would do.
public struct EntryProblem: Sendable, Equatable {
  public let code: String
  public let severity: Severity
  public let message: String
  /// The part of the line as written, nil for the whole line.
  public let part: String?
  /// The text to write in place of `part`, when there is one.
  public let fix: String?

  /// A problem of `code`, with the registry's severity and message.
  public init(_ code: String, part: String? = nil, fix: String? = nil) {
    let entry = DiagnosticRegistry.entry(named: code)
    self.code = entry.code
    severity = entry.severity
    message = entry.message
    self.part = part
    self.fix = fix
  }

  /// Whether `spec/format/diagnostics.json` names `code`.
  public static func registered(_ code: String) -> Bool {
    DiagnosticRegistry.entries[code] != nil
  }
}

/// The positional value an entry holds, as bound.
public struct BoundValue: Sendable, Equatable {
  /// The number as written; nil for an entry without one.
  public var number: Double?
  /// The unit as the registry spells it, nil for a bare number in the tracker's unit.
  public var unit: String?
  /// The number in the tracker's unit; nil when it is missing or does not convert.
  public var counted: Double?
  /// The status word, when the value is one.
  public var status: String?

  public init(
    number: Double? = nil, unit: String? = nil, counted: Double? = nil, status: String? = nil
  ) {
    self.number = number
    self.unit = unit
    self.counted = counted
    self.status = status
  }
}

/// An entry line bound to its tracker: the line in canonical form, what binding it reported, and
/// its positional value.
public struct EntryBinding: Sendable, Equatable {
  public var line: EntryLine
  public var problems: [EntryProblem]
  public var value: BoundValue

  /// Whether a problem leaves the entry, or a part of it, out.
  public var refused: Bool { problems.contains { $0.severity == .error } }
}

/// Binds an entry line to a tracker's schema (`spec/format/tracker.md`, Binding a line to the
/// schema; `entries.md`, What the parts hold; `fields.md`, Kinds): the positional value by its
/// kind, every field by its spec, the tags, the time against the tracker's timing, and the line's
/// limits. Row blocks, links to their targets, rules and formulas are not checked here.
public enum EntryBind {
  static let statuses: Set = ["done", "partial", "failed", "skipped", "excused", "na"]
  static let universal = ["dur", "pause", "att"]
  static let metadata: Set = [
    "by", "key", "src", "conf", "estimated", "rev", "updated", "ed", "approx", "deleted",
    "deleted_by", "reason",
  ]
  static let reservedNewer: Set = ["who", "srcrev", "owner"]
  static let reservedNames: Set = ["value", "entry", "parent", "item", "self", "text", "it"]

  /// Binds `line` to `tracker`, a definition's frontmatter, with the units of `registry`, the
  /// frontmatter of `registry.md`, in scope after the tracker's; `day` is the entry's logical date,
  /// against which a required field's `from` is read.
  public static func bind(_ line: EntryLine, tracker: Value, registry: Value? = nil, day: String)
    -> EntryBinding
  {
    let units = UnitRegistry.builtIn.defining([tracker["units"], registry?["units"]])
    var binder = Binder(tracker: tracker, units: units, day: day, line: line)
    binder.run()
    return EntryBinding(line: binder.line, problems: binder.problems, value: binder.value)
  }
}

private struct Binder {
  let tracker: Value
  let units: UnitRegistry
  let day: String
  var line: EntryLine
  var problems: [EntryProblem] = []
  var value = BoundValue()

  init(tracker: Value, units: UnitRegistry, day: String, line: EntryLine) {
    self.tracker = tracker
    self.units = units
    self.day = day
    self.line = line
  }

  mutating func report(_ code: String, _ part: String? = nil, fix: String? = nil) {
    problems.append(EntryProblem(code, part: part, fix: fix))
  }

  mutating func run() {
    time()
    positional()
    fields()
    tags()
    limits()
  }

  // MARK: The time

  mutating func time() {
    let session = tracker["timing"]?.string == "session"
    guard case .span(let start, let end) = line.when else { return }
    if !session {
      if start == nil || end == nil {
        report("timer_on_point", line.when?.text)
      } else {
        report("session_on_point", line.when?.text)
      }
    } else if start != nil, end != nil, line.field("dur") != nil {
      report("value_conflict", "dur=" + (line.field("dur") ?? ""))
    }
  }

  // MARK: The positional value

  mutating func positional() {
    let links = line.words.filter { $0.hasPrefix("[[") }
    var words = line.words.filter { !$0.hasPrefix("[[") }
    let spec = tracker["value"]
    if !links.isEmpty { positionalLinks(links) }
    // The canonical order puts the positional link before the value words.
    line.words = links + words
    guard !words.isEmpty else {
      if spec?["required"]?.bool == true { report("field_missing", "value") }
      return
    }
    let values = words.map(EntryLine.unquoted)
    if values == ["?"] { return }
    if values.count == 1, ["complete", "incomplete"].contains(values[0]), line.when == nil,
      !(spec.map { options($0).contains(values[0]) } ?? false)
    {
      if tracker.at(["day", "completeness"])?.bool != true {
        report("day_mark_not_enabled", values[0])
      }
      return
    }
    if let status = values.first(where: { EntryBind.statuses.contains($0) }) {
      value.status = status
      if values.count == 1 { return }
      guard status == "partial", values.first == "partial" else {
        report("value_conflict", words.joined(separator: " "))
        return
      }
      words.removeFirst()
    }
    guard let spec else {
      report("entry_value_unparsed", words.joined(separator: " "))
      return
    }
    var read = KindReader(spec: spec, units: units, named: false)
    let taken = read.read(words)
    problems += read.problems
    value.number = read.number
    value.unit = read.unit
    value.counted = read.counted
    let prefix = line.words.count - words.count
    for (index, word) in read.rewritten { line.words[prefix + index] = word }
    if taken < words.count {
      report("entry_value_unparsed", words[taken...].joined(separator: " "))
    }
  }

  mutating func positionalLinks(_ links: [String]) {
    let linkFields = (tracker["fields"]?.members ?? []).filter {
      $0.value["kind"]?.string == "link"
    }
    let positional = linkFields.filter { $0.value["positional"]?.bool == true }
    guard positional.count == 1 || linkFields.count <= 1 else {
      report("link_field_ambiguous", links[0])
      return
    }
    if links.count > 1 { report("field_twice", links[1]) }
    let name = (positional.first ?? linkFields.first)?.key
    if let name, line.fields.contains(where: { $0.name == name }) {
      report("field_twice", name)
    }
  }

  func options(_ spec: Value) -> [String] {
    (spec["options"]?.items ?? []).compactMap { $0.string ?? $0.number.map(Self.text) }
  }

  static func text(_ number: Double) -> String {
    number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
  }

  // MARK: Fields

  mutating func fields() {
    let declared = tracker["fields"]?.members ?? []
    var seen: Set<String> = []
    var former: [String: String] = [:]
    for member in declared {
      for name in member.value["former_names"]?.items?.compactMap(\.string) ?? [] {
        former[name] = member.key
      }
    }
    for (index, field) in line.fields.enumerated() {
      let written = field.name
      if !seen.insert(written).inserted {
        report("field_twice", written + "=" + field.value)
        continue
      }
      let parts = written.split(separator: ".", maxSplits: 1).map(String.init)
      var base = parts[0]
      let key = parts.count > 1 ? parts[1] : nil
      if declared.first(where: { $0.key == base }) == nil, let current = former[base] {
        report("field_via_former_name", written)
        base = current
      }
      if let spec = declared.first(where: { $0.key == base })?.value {
        bindField(spec, index: index, key: key)
      } else if EntryBind.universal.contains(base), key == nil {
        universal(base, field)
      } else if EntryBind.metadata.contains(base) {
        metadataToken(base, field)
      } else if EntryBind.reservedNewer.contains(base) {
        report("field_reserved_newer", written)
      } else if EntryBind.reservedNames.contains(base) {
        report("field_reserved", written)
      } else {
        let allowed = declared.map(\.key) + EntryBind.universal
        switch KeyClass.of(base, allowed: allowed, reserved: []) {
        case .typo(let suggestion): report("field_unknown", written, fix: suggestion)
        default: report("field_unknown_newer", written)
        }
      }
    }
    // A required field is missing on an entry dated on or after its `from`.
    for member in declared where member.value["required"]?.bool == true {
      if let from = member.value["from"]?.string, from > day { continue }
      let present =
        line.fields.contains { $0.name.split(separator: ".").first.map(String.init) == member.key }
        || (member.value["kind"]?.string == "link" && line.words.contains { $0.hasPrefix("[[") })
      if !present { report("field_missing", member.key) }
    }
    order(declared.map(\.key))
  }

  mutating func bindField(_ spec: Value, index: Int, key: String?) {
    let field = line.fields[index]
    let part = field.name + "=" + field.value
    let kind = spec["kind"]?.string
    if kind == "map" {
      guard let key else {
        report("field_type", part)
        return
      }
      let keyForm =
        key.first.map { $0.isASCII && $0.isLowercase } == true
        && key.count <= 64
        && key.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "_") }
      guard keyForm else {
        report("field_type", part)
        return
      }
      if case .sequence(let listed) = spec["keys"]?.kind,
        !listed.contains(where: { $0.string == key })
      {
        report("field_unknown", part)
        return
      }
      guard let inner = spec["value"] else { return }
      readNamed(inner, field: field, part: part, index: index)
      return
    }
    guard key == nil else {
      report("field_type", part)
      return
    }
    readNamed(spec, field: field, part: part, index: index)
  }

  mutating func readNamed(_ spec: Value, field: EntryLine.Field, part: String, index: Int) {
    let raw = field.value
    let quoted = raw.hasPrefix("\"")
    let text = EntryLine.unquoted(raw)
    var read = KindReader(spec: spec, units: units, named: true)
    let words: [String]
    switch spec["kind"]?.string {
    case "quantity", "count":
      words = quoted ? text.split(separator: " ").map(String.init) : [text]
    default: words = [raw]
    }
    let taken = read.read(words)
    for problem in read.problems {
      problems.append(EntryProblem(problem.code, part: part, fix: problem.fix.map(namedFix)))
    }
    if let rewritten = read.rewritten[1], words.count == 2, taken == 2 {
      line.fields[index].value = "\"" + words[0] + " " + rewritten + "\""
    }
    if taken < words.count { report("entry_value_unparsed", part) }

    func namedFix(_ fix: String) -> String {
      field.name + "=" + (fix.contains(" ") ? "\"" + fix + "\"" : fix)
    }
  }

  mutating func universal(_ name: String, _ field: EntryLine.Field) {
    let part = field.name + "=" + field.value
    switch name {
    case "dur":
      if Written.duration(field.value) == nil {
        report(
          field.value.contains(":") ? "duration_colon_form" : "field_type", part)
      }
    case "pause":
      for member in field.members {
        let ends = member.split(separator: ".", omittingEmptySubsequences: false)
        let clocks = member.components(separatedBy: "..")
        guard clocks.count == 2, ends.count >= 3,
          clocks.allSatisfy({ $0.isEmpty || Written.clock($0) })
        else {
          report("field_type", part)
          return
        }
      }
    default: break
    }
  }

  mutating func metadataToken(_ name: String, _ field: EntryLine.Field) {
    let value = EntryLine.unquoted(field.value)
    let part = field.name + "=" + field.value
    switch name {
    case "conf":
      if !["high", "medium", "low"].contains(value) { report("field_type", part) }
    case "approx":
      if !["year", "month", "week"].contains(value) { report("field_type", part) }
    case "rev":
      if Int(value).map({ $0 < 1 }) ?? true { report("field_type", part) }
    default: break
    }
  }

  /// The canonical order of fields: the tracker's in definition order, then `dur`, `pause`, `att`,
  /// then the metadata tokens in provenance.md's order; any other keeps its place after them.
  mutating func order(_ declared: [String]) {
    let tokens = [
      "by", "key", "src", "conf", "estimated", "rev", "approx", "updated", "ed", "deleted",
      "deleted_by", "reason",
    ]
    let ranks = declared + EntryBind.universal + tokens
    func rank(_ field: EntryLine.Field) -> Int {
      let base = String(field.name.split(separator: ".").first ?? "")
      return ranks.firstIndex(of: base) ?? ranks.count
    }
    let indexed = line.fields.enumerated().map { ($0.offset, $0.element) }
    line.fields = indexed.sorted { (rank($0.1), $0.0) < (rank($1.1), $1.0) }.map(\.1)
  }

  // MARK: Tags

  mutating func tags() {
    let declared = tracker["entry_tags"]
    let open = declared?["open"]?.bool ?? true
    let listed = Set(
      (declared?["groups"]?.members ?? []).flatMap { $0.value.items?.compactMap(\.string) ?? [] })
    let bounds = declared?["intensity"]
    for tag in line.tags {
      var body = tag.dropFirst()
      var intensity: Substring?
      if let colon = body.firstIndex(of: ":") {
        intensity = body[body.index(after: colon)...]
        body = body[..<colon]
      }
      let words = body.split(separator: "/", omittingEmptySubsequences: false)
      guard !words.isEmpty, words.allSatisfy(Self.tagWord),
        intensity.map({ Double($0) != nil }) ?? true
      else {
        let lowered = tag.lowercased()
        let fix = lowered != tag && Self.validTag(lowered) ? lowered : nil
        report("tag_invalid", tag, fix: fix)
        continue
      }
      if !open, !listed.contains(String(body)) {
        report("tag_unknown", tag)
        continue
      }
      if let intensity, let number = Double(intensity) {
        let low = bounds?["min"]?.number
        let high = bounds?["max"]?.number
        if low == nil || high == nil || number < (low ?? 0) || number > (high ?? 0) {
          report("value_out_of_range", tag)
        }
      }
    }
    if let note = line.note, note.contains(where: { $0 == "#" }) {
      let words = note.split(separator: " ")
      if words.contains(where: { $0.hasPrefix("#") && $0.count > 1 && Self.tagWord($0.dropFirst()) }
      ) {
        report("tag_in_note")
      }
    }
  }

  static func tagWord(_ word: Substring) -> Bool {
    guard let first = word.unicodeScalars.first, word.unicodeScalars.count <= 32,
      Self.lowerOrDigit(first)
    else { return false }
    return word.unicodeScalars.allSatisfy { lowerOrDigit($0) || $0 == "_" || $0 == "-" }
  }

  static func validTag(_ tag: String) -> Bool {
    var body = tag.dropFirst()
    if let colon = body.firstIndex(of: ":") { body = body[..<colon] }
    let words = body.split(separator: "/", omittingEmptySubsequences: false)
    return tag.hasPrefix("#") && !words.isEmpty && words.allSatisfy(tagWord)
  }

  static func lowerOrDigit(_ scalar: Unicode.Scalar) -> Bool {
    ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar)
  }

  // MARK: Limits

  mutating func limits() {
    // The line as written: `- `, its content and the ` ^<id>` a writer adds.
    let bytes = 2 + line.text.utf8.count + (line.id == nil ? 28 : 0)
    if bytes > FormatLimits.value("line_bytes") { report("line_too_long") }
    if let note = line.note, note.unicodeScalars.count > FormatLimits.value("note_chars") {
      report("note_too_long")
    }
  }
}

/// Reads one value by its field's kind (`spec/format/fields.md`, Kinds), from the words of a line:
/// how many words it takes, the number it holds and in which unit, and what it reports.
private struct KindReader {
  let spec: Value
  let units: UnitRegistry
  let named: Bool
  var problems: [EntryProblem] = []
  var number: Double?
  var unit: String?
  var counted: Double?
  /// Words to write in another spelling, by their index among the words read.
  var rewritten: [Int: String] = [:]

  init(spec: Value, units: UnitRegistry, named: Bool) {
    self.spec = spec
    self.units = units
    self.named = named
  }

  mutating func report(_ code: String, _ part: String?, fix: String? = nil) {
    problems.append(EntryProblem(code, part: part, fix: fix))
  }

  /// Reads the value from the first of `words` and returns how many words it took.
  mutating func read(_ words: [String]) -> Int {
    guard let first = words.first else { return 0 }
    switch spec["kind"]?.string ?? "" {
    case "quantity": return quantity(words)
    case "count": return count(words)
    case "duration":
      let text = EntryLine.unquoted(first)
      if let seconds = Written.duration(text) {
        number = seconds
        counted = seconds
        bounds(seconds, first, duration: true)
      } else {
        report(text.contains(":") ? "duration_colon_form" : "field_type", first)
      }
      return 1
    case "scale": return scale(first)
    case "check":
      let text = EntryLine.unquoted(first)
      if text == "true" || text == "false" {
        number = text == "true" ? 1 : 0
        counted = number
      } else {
        report("field_type", first)
      }
      return 1
    case "choice": return choice(first)
    case "text":
      let text = EntryLine.unquoted(first)
      if let most = spec["max_length"]?.integer, text.unicodeScalars.count > most {
        report("value_out_of_range", first)
      }
      return 1
    case "position": return position(words)
    case "range": return range(words)
    case "date":
      date(EntryLine.unquoted(first), first)
      return 1
    case "time":
      if !Written.clock(EntryLine.unquoted(first)) { report("field_type", first) }
      return 1
    case "link":
      if !(first.hasPrefix("[[") && first.hasSuffix("]]")) { report("field_type", first) }
      return 1
    case "list": return list(first)
    case "geo":
      let parts = EntryLine.unquoted(first).split(separator: ",").map { Written.number(String($0)) }
      let numbers = parts.compactMap { $0 }
      let valid =
        (2...3).contains(parts.count) && numbers.count == parts.count
        && abs(numbers[0]) <= 90 && abs(numbers[1]) <= 180 && (numbers.count == 2 || numbers[2] > 0)
      if !valid { report("field_type", first) }
      return 1
    default: return 1
    }
  }

  /// A number in the written form of conventions.md, Written forms, reporting what keeps it from
  /// being one; nil when it is none.
  mutating func numeral(_ word: String) -> Double? {
    switch Written.numeral(word) {
    case .number(let value): return value
    case .locale:
      report("number_locale", word)
    case .tooLarge:
      report("yaml_number_out_of_range", word)
    case .none:
      if let glued = Written.glued(word) {
        let canonical = units.resolve(glued.unit)?.id ?? units.suggestion(glued.unit) ?? glued.unit
        report("value_unit_glued", word, fix: glued.number + " " + canonical)
      } else {
        report("field_type", word)
      }
    }
    return nil
  }

  mutating func quantity(_ words: [String]) -> Int {
    var word = EntryLine.unquoted(words[0])
    if word.hasPrefix("<") || word.hasPrefix(">") { word.removeFirst() }
    guard let value = numeral(word) else { return 1 }
    number = value
    var taken = 1
    let fieldUnit = spec["unit"]?.string.flatMap { units.resolve($0) }
    var converted: Double? = value
    if words.count > 1, !words[1].hasPrefix("@") {
      taken = 2
      let written = words[1]
      guard let resolved = units.resolve(written) else {
        let suggestion = units.suggestion(written)
        report("unit_unknown", written, fix: suggestion.map { Written.text(value) + " " + $0 })
        return taken
      }
      unit = resolved.id
      if resolved.alias || resolved.id != written {
        rewritten[1] = resolved.id
        report("unit_alias", written, fix: resolved.id)
      }
      var rate: Double?
      if words.count > 2, words[2].hasPrefix("@") {
        taken = 3
        rate = Written.number(String(words[2].dropFirst()))
        if rate == nil { report("field_type", words[2]) }
        if !resolved.variable { report("rate_redundant", words[2]) }
      }
      if let fieldUnit {
        converted =
          units.convert(value, from: resolved, to: fieldUnit)
          ?? declared(value, resolved, fieldUnit)
        if converted == nil, resolved.variable, fieldUnit.variable {
          converted = rate.map { value * $0 }
          if rate == nil { report("rate_missing", written) }
        } else if converted == nil, !severalDimensions {
          let code =
            resolved.dimension == fieldUnit.dimension
            ? "convert_missing" : "unit_dimension_mismatch"
          report(code, written, fix: fieldUnit.id)
          return taken
        }
      }
    } else if words.count > 1, words[1].hasPrefix("@") {
      report("rate_redundant", words[1])
      taken = 2
    }
    counted = converted
    if let converted { bounds(converted, words[0], duration: false) }
    return taken
  }

  /// Whether the field takes values of several dimensions, `dimension: [mass, count]`, whose
  /// values outside its unit's are kept and not converted.
  var severalDimensions: Bool { (spec["dimension"]?.items?.count ?? 0) > 1 }

  /// A conversion the field declares, `convert: {"1 mmol/L": "18.016 mg/dL"}`, from `source` to
  /// `target` in either direction.
  func declared(_ value: Double, _ source: UnitRegistry.Unit, _ target: UnitRegistry.Unit)
    -> Double?
  {
    for member in spec["convert"]?.members ?? [] {
      guard let left = UnitRegistry.quantity(member.key),
        let right = member.value.string.flatMap(UnitRegistry.quantity),
        let from = units.resolve(left.unit), let to = units.resolve(right.unit)
      else { continue }
      if from.dimension == source.dimension, to.dimension == target.dimension,
        let start = units.convert(value, from: source, to: from),
        let end = units.convert(start * right.number / left.number, from: to, to: target)
      {
        return end
      }
      if to.dimension == source.dimension, from.dimension == target.dimension,
        let start = units.convert(value, from: source, to: to),
        let end = units.convert(start * left.number / right.number, from: from, to: target)
      {
        return end
      }
    }
    return nil
  }

  mutating func count(_ words: [String]) -> Int {
    let word = EntryLine.unquoted(words[0])
    guard let value = numeral(word) else { return 1 }
    guard value == value.rounded(), !word.contains(".") else {
      report("field_type", words[0])
      return 1
    }
    number = value
    counted = value
    var taken = 1
    if words.count > 1, let declared = spec["unit"]?.string {
      let resolved = units.resolve(words[1])
      if words[1] == declared || resolved?.id == declared {
        taken = 2
        unit = declared
      }
    }
    bounds(value, words[0], duration: false)
    return taken
  }

  mutating func scale(_ word: String) -> Int {
    let text = EntryLine.unquoted(word)
    let low = spec["min"]?.number
    var value: Double?
    if case .number = Written.numeral(text) {
      value = numeral(text)
    } else if let labels = spec["labels"]?.items?.compactMap(\.string),
      let index = labels.firstIndex(of: text)
    {
      value = (low ?? 1) + Double(index) * (spec["step"]?.number ?? 1)
      report("scale_label_used", word)
    } else if let labels = spec["labels"], labels["low"]?.string == text {
      value = low
      report("scale_label_used", word)
    } else if let labels = spec["labels"], labels["high"]?.string == text {
      value = spec["max"]?.number
      report("scale_label_used", word)
    } else {
      _ = numeral(text)
    }
    guard let value else { return 1 }
    number = value
    counted = value
    bounds(value, word, duration: false)
    return 1
  }

  mutating func choice(_ word: String) -> Int {
    let text = EntryLine.unquoted(word)
    let written = spec["multiple"]?.bool == true ? EntryLine.split(text, at: ",") : [text]
    let options = (spec["options"]?.items ?? []).compactMap {
      $0.string ?? $0.number.map(Binder.text)
    }
    let fromSet = spec["options"]?.string != nil
    for option in written.map(EntryLine.unquoted) {
      if spec["open"]?.bool == true || fromSet {
        if !Written.optionWord(option) { report("field_type", word) }
      } else if !options.contains(option) {
        report("option_unknown", word)
      }
    }
    return 1
  }

  mutating func position(_ words: [String]) -> Int {
    let text = EntryLine.unquoted(words[0])
    var taken = 1
    if words.count > 1, let declared = spec["unit"]?.string, words[1] == declared {
      taken = 2
      unit = declared
    }
    if spec["levels"] != nil { return taken }
    let ends = text.components(separatedBy: "..")
    guard (1...2).contains(ends.count), ends.last?.isEmpty == false else {
      report("field_type", words[0])
      return taken
    }
    let numbers = ends.map { $0.isEmpty ? nil : numeral($0) }
    guard numbers.enumerated().allSatisfy({ $0.element != nil || ends[$0.offset].isEmpty }) else {
      return taken
    }
    if ends.count == 2, let from = numbers[0], let to = numbers[1] {
      number = to - from
      counted = to - from
    }
    return taken
  }

  mutating func range(_ words: [String]) -> Int {
    let text = EntryLine.unquoted(words[0])
    let ends = text.components(separatedBy: "..")
    guard ends.count == 2, !ends[0].isEmpty, !ends[1].isEmpty else {
      report("field_type", words[0])
      return 1
    }
    if ends.allSatisfy(Written.clock) { return 1 }
    guard let low = numeral(ends[0]), let high = numeral(ends[1]) else { return 1 }
    if low > high { report("range_inverted", words[0]) }
    number = (low + high) / 2
    counted = number
    if words.count > 1, units.resolve(words[1]) != nil { return 2 }
    return 1
  }

  mutating func date(_ text: String, _ word: String) {
    let approx = spec["approx"]?.string == "allowed"
    let parts = text.split(separator: "-")
    let valid =
      EntryLine.validDate(text)
      || (approx && parts.count <= 2 && parts.first?.count == 4
        && parts.allSatisfy { $0.allSatisfy(\.isNumber) })
    guard valid, let year = parts.first.flatMap({ Int($0) }) else {
      report("field_type", word)
      return
    }
    if year < 1900 || year > 2199 { report("date_out_of_range", word) }
  }

  mutating func list(_ word: String) -> Int {
    let members = EntryLine.split(word, at: ",")
    let most = spec["max_items"]?.integer ?? FormatLimits.value("list_items_default")
    if members.count > most { report("list_too_long", word) }
    guard let of = spec["of"] else { return 1 }
    var inner = KindReader(spec: of, units: units, named: true)
    for member in members { _ = inner.read([member]) }
    problems += inner.problems
    return 1
  }

  /// `min`, `max` and `step` of the field, in its unit; durations may be written as durations.
  mutating func bounds(_ value: Double, _ word: String, duration: Bool) {
    func bound(_ key: String) -> Double? {
      guard let written = spec[key] else { return nil }
      if let number = written.number { return number }
      if duration, let text = written.string { return Written.duration(text) }
      return written.string.flatMap { UnitRegistry.quantity($0) }.flatMap { quantity in
        guard let unit = spec["unit"]?.string else { return nil }
        return units.convert(quantity.number, from: quantity.unit, to: unit)
      }
    }
    let low = bound("min")
    if let low, value < low { report("value_out_of_range", word) }
    if let high = bound("max"), value > high { report("value_out_of_range", word) }
    if let step = bound("step"), step > 0 {
      let steps = (value - (low ?? 0)) / step
      if abs(steps - steps.rounded()) > 1e-9 { report("value_out_of_range", word) }
    }
  }
}

/// The written forms of `spec/format/conventions.md`, Written forms.
enum Written {
  enum Numeral {
    case number(Double)
    case locale
    case tooLarge
  }

  /// The largest integer a double holds exactly (`yaml.md`, numbers).
  static let largest = 9_007_199_254_740_992.0

  /// A number: an optional `-`, digits, and optionally a point and digits; no `+`, exponent or
  /// separator. Nil when the word is no number at all.
  static func numeral(_ word: String) -> Numeral? {
    var digits = Substring(word)
    if digits.first == "-" { digits = digits.dropFirst() }
    if digits.contains(","), digits.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ",") }) {
      return .locale
    }
    let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...2).contains(parts.count),
      parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { ("0"..."9").contains($0) } })
    else { return nil }
    guard let value = Double(word), value.isFinite, abs(value) <= largest else { return .tooLarge }
    return .number(value)
  }

  static func number(_ word: String) -> Double? {
    if case .number(let value) = numeral(word) { return value }
    return nil
  }

  /// A number with a unit glued to it, `250mL`: the number's text and the unit's.
  static func glued(_ word: String) -> (number: String, unit: String)? {
    let digits = word.prefix { $0.isNumber || $0 == "." || $0 == "-" }
    let unit = word.dropFirst(digits.count)
    guard !digits.isEmpty, !unit.isEmpty, number(String(digits)) != nil,
      let first = unit.first, !first.isNumber, first != ".", first != "+", first != "-"
    else { return nil }
    return (String(digits), String(unit))
  }

  /// A duration: one to four components in the order d, h, m, s, each digits and its letter.
  static func duration(_ text: String) -> Double? {
    var total = 0.0
    var digits = ""
    var order = 0
    for character in text {
      if character.isASCII, character.isNumber {
        digits.append(character)
        continue
      }
      guard let rank = ["d", "h", "m", "s"].firstIndex(of: String(character)), rank >= order,
        let amount = Double(digits), !digits.isEmpty
      else { return nil }
      order = rank + 1
      total += amount * [86_400, 3_600, 60, 1][rank]
      digits = ""
    }
    return order > 0 && digits.isEmpty && total.isFinite ? total : nil
  }

  /// A clock, `HH:MM` or `HH:MM:SS`.
  static func clock(_ text: String) -> Bool {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard (2...3).contains(parts.count), parts.allSatisfy({ $0.count == 2 }),
      let hour = Int(parts[0]), let minute = Int(parts[1]), (0...23).contains(hour),
      (0...59).contains(minute)
    else { return false }
    return parts.count == 2 || Int(parts[2]).map { (0...59).contains($0) } == true
  }

  /// An option word (`fields.md`, choice).
  static func optionWord(_ word: String) -> Bool {
    let scalars = word.unicodeScalars
    guard let first = scalars.first, scalars.count <= 32,
      ("a"..."z").contains(first) || ("0"..."9").contains(first), !word.contains("..")
    else { return false }
    return scalars.allSatisfy {
      ("a"..."z").contains($0) || ("0"..."9").contains($0) || "_+./-".unicodeScalars.contains($0)
    }
  }

  /// A number as written: whole numbers without a point.
  static func text(_ number: Double) -> String { Binder.text(number) }
}
