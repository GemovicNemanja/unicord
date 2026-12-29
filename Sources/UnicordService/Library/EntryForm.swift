import UnicordEngine
import UnicordFormat

/// An entry line read into the parts a form shows, and written back from them (`PLAN.md` §9.5, Or
/// type one line): the time, the positional link and value, each named field, the tags and the
/// note. It reads with the format's own line grammar (`spec/format/entries.md`, The line); a value
/// word the tracker's value cannot take becomes part of the note. What it writes is a line the
/// library's `record` takes, so a form logs exactly what `record`, and `entry_record`, would log of
/// that line: the managed write binds and prints it.
public struct EntryForm: Sendable, Equatable {
  /// A named field: its name and its value as a person reads it, a single quoted value unquoted.
  public struct Field: Sendable, Equatable {
    public var name: String
    public var value: String

    public init(name: String, value: String) {
      self.name = name
      self.value = value
    }
  }

  /// The pending or confirmed mark, as written.
  public var check: String?
  /// The time as written: a clock, a span, or a date and a clock.
  public var when: String?
  /// Whole links written as positional values, as written.
  public var links: [String]
  /// The positional value as a person reads it: `500 mL`, `1h30m`, `4`, `done`, unquoted text.
  public var value: String?
  public var fields: [Field]
  /// Tags as written, each with its `#`.
  public var tags: [String]
  public var note: String?

  public init(
    check: String? = nil, when: String? = nil, links: [String] = [], value: String? = nil,
    fields: [Field] = [], tags: [String] = [], note: String? = nil
  ) {
    self.check = check
    self.when = when
    self.links = links
    self.value = value
    self.fields = fields
    self.tags = tags
    self.note = note
  }

  /// The words every tracker takes as its positional value, whatever its kind.
  static let statuses: Set = ["done", "partial", "failed", "skipped", "excused", "na", "?"]
  /// The kinds whose value may be a number followed by its unit.
  static let measured: Set = ["quantity", "count", "range", "position"]

  /// `line` read for a tracker of `schema`; nil when the line does not read, as while a quote is
  /// still open. Without a schema every value word is kept as the value.
  public static func read(_ line: String, schema: TrackerSchema?) -> EntryForm? {
    var text = Substring(line.trimmingCharacters(in: .whitespaces))
    if text.hasPrefix("- ") { text = text.dropFirst(2) }
    guard !text.isEmpty else { return EntryForm() }
    guard let parsed = try? EntryLine.parse(String(text)), parsed.id == nil else { return nil }
    var form = EntryForm(
      check: parsed.check, when: parsed.when?.text,
      links: parsed.words.filter { $0.hasPrefix("[[") }, tags: parsed.tags, note: parsed.note)
    form.fields = parsed.fields.map { field in
      Field(
        name: field.name,
        value: field.members.count == 1 ? EntryLine.unquoted(field.value) : field.value)
    }
    let words = parsed.words.filter { !$0.hasPrefix("[[") }
    let (value, rest) = place(words, schema: schema)
    form.value = value
    if !rest.isEmpty {
      let extra = rest.map(EntryLine.unquoted).joined(separator: " ")
      form.note = form.note.map { $0.isEmpty ? extra : extra + " " + $0 } ?? extra
    }
    return form
  }

  /// The words the positional value takes, as a person reads them, and the words it cannot.
  static func place(_ words: [String], schema: TrackerSchema?) -> (String?, [String]) {
    guard let first = words.first else { return (nil, []) }
    guard let schema else { return (words.map(EntryLine.unquoted).joined(separator: " "), []) }
    guard let spec = schema.value else {
      return statuses.contains(first) ? (first, Array(words.dropFirst())) : (nil, words)
    }
    if spec.kind == "text", !statuses.contains(first) {
      return (words.map(EntryLine.unquoted).joined(separator: " "), [])
    }
    if measured.contains(spec.kind), words.count > 1, !statuses.contains(first),
      spec.unit == words[1] || UnitRegistry.builtIn.resolve(words[1]) != nil
    {
      return (first + " " + words[1], Array(words.dropFirst(2)))
    }
    return (EntryLine.unquoted(first), Array(words.dropFirst()))
  }

  /// The value of the field `name`, or the positional value for `value`.
  public func field(_ name: String) -> String? {
    name == "value" ? value : fields.first { $0.name == name }?.value
  }

  /// Gives the field `name`, or the positional value for `value`, the text `value`; an empty text
  /// leaves it out, since a missing value is no field at all.
  public mutating func set(_ name: String, to value: String) {
    let given = value.trimmingCharacters(in: .whitespaces)
    if name == "value" {
      self.value = given.isEmpty ? nil : given
    } else if given.isEmpty {
      fields.removeAll { $0.name == name }
    } else if let index = fields.firstIndex(where: { $0.name == name }) {
      fields[index].value = given
    } else {
      fields.append(Field(name: name, value: given))
    }
  }

  /// The line, in the entry grammar without `- `: the check, the time, the links, the value, the
  /// fields in the order `schema` declares them and then any other, the tags and the note.
  public func line(schema: TrackerSchema?) -> String {
    var parts: [String] = []
    if let check { parts.append(check) }
    if let when, !when.isEmpty { parts.append(when) }
    parts += links
    if let value, !value.isEmpty {
      let kind = schema?.value?.kind
      if kind == "text" && !Self.statuses.contains(value) {
        parts.append(Self.quoted(value))
      } else if kind == nil || Self.measured.contains(kind ?? "") || kind == "duration" {
        parts += value.split(separator: " ").map(String.init)
      } else {
        parts.append(Self.quoted(value))
      }
    }
    let order = (schema?.fields ?? []).map(\.name)
    let sorted = fields.enumerated().sorted { first, second in
      let a = order.firstIndex(of: first.element.name) ?? order.count
      let b = order.firstIndex(of: second.element.name) ?? order.count
      return (a, first.offset) < (b, second.offset)
    }
    parts += sorted.map { $0.element.name + "=" + Self.quoted($0.element.value) }
    parts += tags.map { $0.hasPrefix("#") ? $0 : "#" + $0 }
    if let note, !note.isEmpty { parts.append("// " + note) }
    return parts.joined(separator: " ")
  }

  /// A value as a line writes it: quoted, with its quotes and backslashes escaped, when it holds
  /// a space or a quote, or would start a link or a note.
  /// The instants, in milliseconds, the form's span covers when filed under `day` (`yyyy-mm-dd`)
  /// in `zone` with the day starting at `rollover` (`HH:MM`, midnight when nil), as the engine
  /// reads it: an open end runs to `now`. Nil when the form holds no span with a start.
  public func span(day: String, zone: String, rollover: String?, now: Int) -> Range<Int>? {
    guard let when, let read = try? EntryLine.parse(when), let day = Day(day),
      let zone = Zone(identifier: zone),
      let start = rollover.map({ ClockTime($0) }) ?? ClockTime(hour: 0, minute: 0)
    else { return nil }
    return Reading.span(
      read.when, day: day, boundary: DayBoundary(zone: zone, rollover: start),
      now: Instant(milliseconds: now))
  }

  public static func quoted(_ text: String) -> String {
    guard text.contains(" ") || text.contains("\"") || text.hasPrefix("//") else { return text }
    let escaped = text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"")
    return "\"" + escaped + "\""
  }
}
