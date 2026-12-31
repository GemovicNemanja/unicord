/// One entry line split into its parts (`spec/format/entries.md`, The line): the content after
/// `- `, without its line ending. Row blocks, tombstones and pending entries are not read here: a
/// tombstone is refused, and a check is kept as written.
public struct EntryLine: Sendable, Equatable {
  /// A clock as written: an optional date, the hour, minute and second, and an optional offset.
  public struct Stamp: Sendable, Equatable {
    public var date: String?
    public var hour: Int
    public var minute: Int
    public var second: Int
    public var offset: String?

    public init(date: String? = nil, hour: Int, minute: Int, second: Int = 0, offset: String? = nil)
    {
      self.date = date
      self.hour = hour
      self.minute = minute
      self.second = second
      self.offset = offset
    }

    /// The canonical form: `HH:MM`, seconds only when not zero.
    public var text: String {
      let clock = pad(hour) + ":" + pad(minute) + (second == 0 ? "" : ":" + pad(second))
      return (date.map { $0 + "T" } ?? "") + clock + (offset ?? "")
    }
  }

  /// The entry's time: a point, or a span with either end possibly open.
  public enum When: Sendable, Equatable {
    case point(Stamp)
    case span(Stamp?, Stamp?)

    public var text: String {
      switch self {
      case .point(let stamp): stamp.text
      case .span(let start, let end): (start?.text ?? "") + ".." + (end?.text ?? "")
      }
    }
  }

  /// A named field, `name=value`, its value as written.
  public struct Field: Sendable, Equatable {
    public var name: String
    public var value: String

    public init(name: String, value: String) {
      self.name = name
      self.value = value
    }

    /// The value's list members, each unquoted.
    public var members: [String] { EntryLine.split(value, at: ",").map(EntryLine.unquoted) }
  }

  public var check: String?
  public var when: When?
  /// Value words and links, as written, in order.
  public var words: [String]
  public var fields: [Field]
  /// Tags as written, with their `#`.
  public var tags: [String]
  /// The note's text, nil when the line has none.
  public var note: String?
  public var id: String?

  public init(
    check: String? = nil, when: When? = nil, words: [String] = [], fields: [Field] = [],
    tags: [String] = [], note: String? = nil, id: String? = nil
  ) {
    self.check = check
    self.when = when
    self.words = words
    self.fields = fields
    self.tags = tags
    self.note = note
    self.id = id
  }

  /// The value words without quotes.
  public var values: [String] { words.map(Self.unquoted) }

  /// The value of the field with this name, unquoted.
  public func field(_ name: String) -> String? {
    fields.first { $0.name == name }.map { Self.unquoted($0.value) }
  }

  /// The canonical content: check, time, value words, fields, tags, note and id, one space apart.
  public var text: String {
    var parts: [String] = []
    if let check { parts.append(check) }
    if let when { parts.append(when.text) }
    parts += words
    parts += fields.map { $0.name + "=" + $0.value }
    parts += tags
    if let note { parts.append(note.isEmpty ? "//" : "// " + note) }
    if let id { parts.append("^" + id) }
    return parts.joined(separator: " ")
  }
}

/// Why an entry line does not read, each with its diagnostic code.
public enum EntryLineError: Error, Sendable, Equatable {
  case invalid(String)
  case idInvalid
  case timeInvalid

  public var code: String { diagnosticCode.rawValue }

  var diagnosticCode: DiagnosticCode {
    switch self {
    case .invalid: .entryInvalid
    case .idInvalid: .entryIdInvalid
    case .timeInvalid: .timeInvalid
    }
  }
}

extension EntryLine {
  /// Reads an entry line's content, the text after `- `.
  public static func parse(_ content: String) throws(EntryLineError) -> EntryLine {
    var rest = Substring(content)
    var line = EntryLine()
    let last = rest.lastIndex(of: " ").map { rest.index(after: $0) } ?? rest.startIndex
    if rest[last...].hasPrefix("^") {
      let id = String(rest[rest.index(after: last)...])
      guard ULID.isValid(id) else { throw .idInvalid }
      line.id = id
      rest = rest[..<last]
      while rest.last == " " { rest = rest.dropLast() }
    }
    if rest.hasPrefix("~~") { throw .invalid("tombstone") }
    for check in ["[ ]", "[x]", "[X]"] where rest.hasPrefix(check) {
      line.check = check
      rest = rest.dropFirst(check.count)
    }
    let parts = try tokens(rest)
    for (index, part) in parts.enumerated() {
      if part.hasPrefix("//") && (part.count == 2 || part.dropFirst(2).first == " ") {
        line.note = String(part.dropFirst(2).drop { $0 == " " })
        break
      }
      if index == 0, let when = try when(part) {
        line.when = when
      } else if part.hasPrefix("#") {
        line.tags.append(part)
      } else if let equals = fieldEquals(part) {
        let value = String(part[part.index(after: equals)...])
        guard !value.isEmpty else { throw .invalid("a field without a value") }
        line.fields.append(Field(name: String(part[..<equals]), value: value))
      } else {
        line.words.append(part)
      }
    }
    guard line.check != nil || line.when != nil || !parts.isEmpty || line.id != nil else {
      throw .invalid("an empty entry")
    }
    return line
  }

  /// The parts of a line: split at runs of spaces outside quotes and links; a note runs to the end.
  /// Each part is its characters as written.
  public static func tokens(_ text: Substring) throws(EntryLineError) -> [String] {
    var parts: [String] = []
    var current = ""
    var index = text.startIndex
    func flush() {
      if !current.isEmpty { parts.append(current) }
      current = ""
    }
    while index < text.endIndex {
      let character = text[index]
      let starts = current.isEmpty || current.last == "=" || current.last == ","
      if character == " " {
        flush()
        index = text.index(after: index)
      } else if current.isEmpty, text[index...].hasPrefix("//"),
        text[index...].dropFirst(2).first.map({ $0 == " " }) ?? true
      {
        parts.append(String(text[index...]).trimmingTrailingSpaces())
        return parts
      } else if starts, character == "\"" {
        var end = text.index(after: index)
        while end < text.endIndex, text[end] != "\"" {
          if text[end] == "\\" { end = text.index(after: end) }
          if end < text.endIndex { end = text.index(after: end) }
        }
        guard end < text.endIndex else { throw .invalid("a quote left open") }
        current += text[index...end]
        index = text.index(after: end)
      } else if starts, text[index...].hasPrefix("[[") {
        guard let close = text[index...].firstRange(of: "]]") else {
          throw .invalid("a link left open")
        }
        current += text[index..<close.upperBound]
        index = close.upperBound
      } else {
        current.append(character)
        index = text.index(after: index)
      }
    }
    flush()
    return parts
  }

  /// The `=` that makes a part a field: outside quotes and links, after a name.
  static func fieldEquals(_ part: String) -> String.Index? {
    guard let first = part.first, first.isLetter, !part.hasPrefix("[[") else { return nil }
    guard let equals = part.firstIndex(of: "=") else { return nil }
    let name = part[..<equals]
    let allowed = name.allSatisfy { $0.isLetter || $0.isNumber || "_.-".contains($0) }
    return allowed ? equals : nil
  }

  /// The part as a time when it has a time's form; nil when it has not.
  static func when(_ part: String) throws(EntryLineError) -> When? {
    let shape = part.allSatisfy { $0.isASCII && ($0.isNumber || "-:T.+Z".contains($0)) }
    guard shape, part.contains(":") else { return nil }
    guard let range = part.firstRange(of: "..") else { return .point(try stamp(part)) }
    let start = part[..<range.lowerBound]
    let end = part[range.upperBound...]
    guard !(start.isEmpty && end.isEmpty) else { throw .timeInvalid }
    return .span(
      start.isEmpty ? nil : try stamp(start), end.isEmpty ? nil : try stamp(end))
  }

  static func stamp(_ text: some StringProtocol) throws(EntryLineError) -> Stamp {
    var clock = Substring(text)
    var date: String?
    if let t = clock.firstIndex(of: "T") {
      date = String(clock[..<t])
      clock = clock[clock.index(after: t)...]
      guard let written = date, validDate(written) else { throw .timeInvalid }
    }
    var offset: String?
    if clock.hasSuffix("Z") {
      offset = "Z"
      clock = clock.dropLast()
    } else if let sign = clock.lastIndex(where: { $0 == "+" || $0 == "-" }) {
      offset = String(clock[sign...])
      clock = clock[..<sign]
      guard offset?.count == 6 else { throw .timeInvalid }
    }
    let numbers = clock.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
    guard (2...3).contains(numbers.count), let hour = numbers[0], let minute = numbers[1],
      (0...23).contains(hour), (0...59).contains(minute), clock.split(separator: ":")[1].count == 2
    else { throw .timeInvalid }
    let second = numbers.count == 3 ? numbers[2] : 0
    guard let second, (0...59).contains(second) else { throw .timeInvalid }
    return Stamp(date: date, hour: hour, minute: minute, second: second, offset: offset)
  }

  static func validDate(_ text: String) -> Bool {
    let parts = text.split(separator: "-").map { Int($0) }
    guard parts.count == 3, text.count == 10, let year = parts[0], let month = parts[1],
      let day = parts[2], (1...12).contains(month), day >= 1
    else { return false }
    let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
    let lengths = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    return day <= lengths[month - 1]
  }

  /// A word without its quotes and escapes; a bare word as it is.
  public static func unquoted(_ word: String) -> String {
    guard word.count >= 2, word.hasPrefix("\""), word.hasSuffix("\"") else { return word }
    var result = ""
    var escaped = false
    for character in word.dropFirst().dropLast() {
      if escaped || character != "\\" {
        result.append(character)
        escaped = false
      } else {
        escaped = true
      }
    }
    return result
  }

  /// Splits at a separator outside quotes and links.
  public static func split(_ text: String, at separator: Character) -> [String] {
    var parts: [String] = []
    var current = ""
    var quoted = false
    var depth = 0
    for character in text {
      if character == "\"" { quoted.toggle() }
      if !quoted && character == "[" { depth += 1 }
      if !quoted && character == "]" { depth = max(0, depth - 1) }
      if character == separator && !quoted && depth == 0 {
        parts.append(current)
        current = ""
      } else {
        current.append(character)
      }
    }
    parts.append(current)
    return parts
  }
}

private func pad(_ number: Int) -> String {
  number < 10 ? "0\(number)" : "\(number)"
}

extension String {
  fileprivate func trimmingTrailingSpaces() -> String {
    var text = self
    while text.last == " " { text.removeLast() }
    return text
  }
}

extension EntryLine {
  /// What a template's examples report, each read as an entry line (`spec/format/template.md`,
  /// The definition). Row blocks under an example are not read.
  static func exampleFindings(_ template: Value) -> [Finding] {
    let examples: [Value] = template["examples"].flatMap(\.items) ?? []
    return examples.enumerated().compactMap { index, example -> Finding? in
      guard let text = example.string?.split(separator: "\n").first else { return nil }
      let content = text.hasPrefix("- ") ? text.dropFirst(2) : text[...]
      do throws(EntryLineError) {
        _ = try parse(String(content))
        return nil
      } catch {
        return Finding(
          code: error.diagnosticCode, pointer: ["examples", String(index)], span: example.span)
      }
    }
  }
}
