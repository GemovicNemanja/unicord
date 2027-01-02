/// A log's body read as day headings and the entry lines under each (`spec/format/log.md`, The
/// body). Day notes, comments, stray text and row blocks are kept and not read; an entry's row block
/// is skipped with it.
public struct LogBody: Sendable {
  /// One entry line: its line number in the file, and what it reads as.
  public struct Entry: Sendable {
    public let line: Int
    public internal(set) var result: Result<EntryLine, EntryLineError>
  }

  /// One day heading and the entries under it.
  public struct Day: Sendable {
    /// The logical date, `yyyy-mm-dd`.
    public let date: String
    public let line: Int
    public internal(set) var entries: [Entry]
  }

  public internal(set) var days: [Day] = []
  /// What the body reports: lines that do not read, entries outside a day, entries without an id.
  public internal(set) var diagnostics: [Diagnostic] = []

  /// Reads the body of the log `bytes` at `file`; `body` is the range the frontmatter split found.
  /// A row block is skipped through its closing fence; one that never closes runs to the next
  /// date heading and leaves out the entry it is under as `entry_invalid` (`entries.md`, Rows).
  public static func parse(_ bytes: [UInt8], file: String, body: Range<Int>) -> LogBody {
    let source = SourceFile(bytes, file: file)
    var log = LogBody()
    var skippingDay = false
    var inComment = false
    // The index of the last line read as an entry, which owns a fence directly under it.
    var entryIndex: Int?
    let all = lines(bytes, in: body)
    var index = 0
    while index < all.count {
      let line = all[index]
      let text = line.text
      index += 1
      if inComment {
        if text.contains("-->") { inComment = false }
        continue
      }
      if text.hasPrefix("<!--") {
        inComment = !text.contains("-->")
        continue
      }
      if opens(line), !log.days.isEmpty {
        let block = fence(at: index - 1, in: all)
        if skippingDay {
          // Under a heading that is not read, a block is skipped with the rest of its day.
        } else if let owner = entryIndex, owner == index - 2 {
          if block.close == nil {
            let day = log.days.count - 1
            let last = log.days[day].entries.count - 1
            log.days[day].entries[last].result = .failure(.invalid("a row block left open"))
            log.diagnostics.append(source.diagnostic(.entryInvalid, span: all[owner].span))
          }
        } else {
          // Not directly under an entry line: kept and never read (`entries.md`, Rows).
          log.diagnostics.append(source.diagnostic(.blockOrphan, span: line.span))
        }
        index = block.next
        continue
      }
      if text.hasPrefix("## ") {
        if let date = heading(text) {
          log.days.append(Day(date: date, line: line.number, entries: []))
          skippingDay = false
        } else {
          log.diagnostics.append(source.diagnostic(.dayHeadingInvalid, span: line.span))
          skippingDay = true
        }
        continue
      }
      guard text.hasPrefix("- "), !skippingDay else { continue }
      guard !log.days.isEmpty else {
        log.diagnostics.append(source.diagnostic(.entryOutsideDay, span: line.span))
        continue
      }
      let result = Result { () throws(EntryLineError) in
        try EntryLine.parse(String(text.dropFirst(2)))
      }
      switch result {
      case .success(let entry) where entry.id == nil:
        log.diagnostics.append(source.diagnostic(.entryIdMissing, span: line.span))
      case .success: break
      case .failure(let error):
        log.diagnostics.append(source.diagnostic(error.diagnosticCode, span: line.span))
      }
      log.days[log.days.count - 1].entries.append(Entry(line: line.number, result: result))
      entryIndex = index - 1
    }
    return log
  }

  /// The bytes of the log with `content`, an entry line's content, appended under the heading of
  /// `date`: after the day's last line, or under a new heading at the end of the file. Every byte
  /// already there stays where it was; only the new line, and the heading and line ends it needs,
  /// are added.
  public static func appending(
    _ content: String, date: String, weekday: String, to bytes: [UInt8], body: Range<Int>,
    block: [UInt8] = []
  ) -> [UInt8] {
    let all = lines(bytes, in: body)
    // A file whose every line ends in CRLF gets CRLF (`conventions.md`, Bytes).
    let ends = bytes.indices.filter { bytes[$0] == UInt8(ascii: "\n") }
    let crlf = !ends.isEmpty && ends.allSatisfy { $0 > 0 && bytes[$0 - 1] == UInt8(ascii: "\r") }
    let eol: [UInt8] = crlf ? [0x0D, 0x0A] : [0x0A]
    let entry = Array(("- " + content).utf8) + eol + held(block, eol)
    // Headings and lines inside a row block are its content.
    let inside = fenced(all)
    guard
      let start = all.indices.first(where: { !inside.contains($0) && heading(all[$0].text) == date }
      )
    else {
      var added: [UInt8] = []
      if let last = bytes.last, last != UInt8(ascii: "\n") { added += eol }
      // One blank line before the new heading, unless the body already ends in one.
      if let last = all.last, !last.text.allSatisfy({ $0 == " " }) { added += eol }
      added += Array("## \(date) \(weekday)".utf8) + eol + eol + entry
      return bytes + added
    }
    let section = all.indices[(start + 1)...].prefix {
      inside.contains($0) || !all[$0].text.hasPrefix("## ")
    }
    let lastFilled = section.last { !all[$0].text.allSatisfy { $0 == " " } }
    var insert: [UInt8] = []
    let after: Line
    if let lastFilled {
      after = all[lastFilled]
    } else if let blank = section.first {
      after = all[blank]
    } else {
      after = all[start]
      insert += eol
    }
    // The last line of a file may have no line end; the new line then needs one before it.
    if bytes[..<after.end].last != UInt8(ascii: "\n") { insert = eol + insert }
    return Array(bytes[..<after.end]) + insert + entry + Array(bytes[after.end...])
  }

  /// The bytes of the log with `entry` filed under the heading of `date` as a writer files it
  /// (`log.md`, The written layout; `edits.md`): after the last entry of the day whose time is not
  /// later than its own, an untimed entry before every timed one, and a new heading in date order.
  /// Clocks order from `rollover`, in seconds after midnight, the start of the log's days. A
  /// moved entry brings `block`, its row block, which goes under it in this file's line ends, and
  /// `written`, its line's content as written, else its canonical text. Every byte already there
  /// stays where it was.
  public static func inserting(
    _ entry: EntryLine, date: String, weekday: String, rollover: Int, to bytes: [UInt8],
    body: Range<Int>, block: [UInt8] = [], written: String? = nil
  ) -> [UInt8] {
    let all = lines(bytes, in: body)
    let text = written ?? entry.text
    let ends = bytes.indices.filter { bytes[$0] == UInt8(ascii: "\n") }
    let crlf = !ends.isEmpty && ends.allSatisfy { $0 > 0 && bytes[$0 - 1] == UInt8(ascii: "\r") }
    let eol: [UInt8] = crlf ? [0x0D, 0x0A] : [0x0A]
    let line = Array(("- " + text).utf8) + eol + held(block, eol)
    let inside = fenced(all)
    let headings = all.indices.filter { !inside.contains($0) }.compactMap { index in
      heading(all[index].text).map { (index: index, date: $0) }
    }
    guard let start = headings.first(where: { $0.date == date })?.index else {
      // A new day goes before the first heading of a later date, else at the end.
      if let later = headings.first(where: { $0.date > date }).map({ all[$0.index] }) {
        let added = Array("## \(date) \(weekday)".utf8) + eol + eol + line + eol
        return Array(bytes[..<later.span.lowerBound]) + added
          + Array(bytes[later.span.lowerBound...])
      }
      return appending(
        text, date: date, weekday: weekday, to: bytes, body: body, block: block)
    }
    let section = all.indices[(start + 1)...].prefix {
      inside.contains($0) || !all[$0].text.hasPrefix("## ")
    }
    let own = order(entry.when, rollover: rollover)
    var after: Line?
    var before: Line?
    for index in section where !inside.contains(index) && all[index].text.hasPrefix("- ") {
      let candidate = all[index]
      if before == nil { before = candidate }
      let when = (try? EntryLine.parse(String(candidate.text.dropFirst(2))))?.when
      guard order(when, rollover: rollover) <= own else { continue }
      // An entry's row block, whole, and other indented lines go with it.
      var last = index
      if index + 1 < all.count, opens(all[index + 1]), inside.contains(index + 1) {
        last = fence(at: index + 1, in: all).next - 1
      }
      let held = all.indices[(last + 1)...].prefix {
        !inside.contains($0) && all[$0].text.hasPrefix(" ")
          && !all[$0].text.allSatisfy { $0 == " " }
      }
      last = held.last ?? last
      // A block left under no entry stays so: the new line goes after it, never over it.
      while last + 1 < all.count, opens(all[last + 1]), inside.contains(last + 1) {
        last = fence(at: last + 1, in: all).next - 1
      }
      after = all[last]
    }
    if let after {
      var insert: [UInt8] = []
      if bytes[..<after.end].last != UInt8(ascii: "\n") { insert = eol }
      return Array(bytes[..<after.end]) + insert + line + Array(bytes[after.end...])
    }
    if let before {
      return Array(bytes[..<before.span.lowerBound]) + line
        + Array(bytes[before.span.lowerBound...])
    }
    return appending(text, date: date, weekday: weekday, to: bytes, body: body, block: block)
  }

  /// The bytes of the log with the entry line at line `number` written as `content`, its row
  /// block and every other byte left as they were; or with `content` nil, without that line and
  /// its row block, whose heading stays even with nothing left under it (`edits.md`). Each gives
  /// the block as it was, for a moved entry's new place; a rewrite leaves a block that never
  /// closes as it is and gives none. Nil when no entry line is there, and for a removal when the
  /// block never closes or the entry above would be left directly over a block under no entry,
  /// so no edit leaves part of a block behind or gives a block to an entry that is not its.
  public static func editing(
    entryAt number: Int, to content: String?, in bytes: [UInt8], body: Range<Int>
  ) -> (bytes: [UInt8], block: [UInt8])? {
    let all = lines(bytes, in: body)
    let index = all.firstIndex { $0.number == number }
    guard let index, all[index].text.hasPrefix("- ") else { return nil }
    let line = all[index]
    var end = line.end
    var last = index
    // A row block is a fence directly under the line, read through its closing fence as `parse`
    // reads it, blank lines included (`entries.md`, Rows).
    if index + 1 < all.count, opens(all[index + 1]) {
      let block = fence(at: index + 1, in: all)
      if let close = block.close {
        end = all[close].end
        last = close
      } else if content == nil {
        return nil
      }
    }
    // A removal never leaves the entry above it directly over a block that is under no entry.
    if content == nil, index > 0, all[index - 1].text.hasPrefix("- "),
      !fenced(all).contains(index - 1), last + 1 < all.count, opens(all[last + 1])
    {
      return nil
    }
    let block = Array(bytes[line.end..<end])
    let kept = content.map { Array(("- " + $0).utf8) + bytes[line.span.upperBound..<end] } ?? []
    return (Array(bytes[..<line.span.lowerBound]) + kept + bytes[end...], block)
  }

  /// Whether a line opens a row block: three backticks and `yaml`, indented zero to three
  /// spaces (`entries.md`, Rows).
  static func opens(_ line: Line) -> Bool {
    line.indent <= 3 && bare(line) == "```yaml"
  }

  /// A row block: the index of its opening fence's line, of its closing fence's, nil when it
  /// never closes, and of the first line after it.
  struct Fence {
    let open: Int
    let close: Int?
    let next: Int
  }

  /// The row block opening at `all[open]`. It closes at three backticks at the opening fence's
  /// indent, trailing spaces allowed; one that never closes runs to the next heading, any line
  /// that starts with `## ` (`entries.md`, Rows; `log.md`, The body).
  static func fence(at open: Int, in all: [Line]) -> Fence {
    let indent = all[open].indent
    var index = open + 1
    while index < all.count {
      if all[index].indent == indent, bare(all[index]) == "```" {
        return Fence(open: open, close: index, next: index + 1)
      }
      if all[index].text.hasPrefix("## ") { return Fence(open: open, close: nil, next: index) }
      index += 1
    }
    return Fence(open: open, close: nil, next: all.count)
  }

  /// The indices of the lines inside row blocks, fences included, and inside comments, from
  /// `<!--` through `-->`, which no heading or entry is read from; a block opens, as `parse`
  /// reads it, outside a comment and after the first day.
  static func fenced(_ all: [Line]) -> Set<Int> {
    var inside: Set<Int> = []
    var index = 0
    var headed = false
    var inComment = false
    while index < all.count {
      let text = all[index].text
      if inComment {
        inside.insert(index)
        inComment = !text.contains("-->")
      } else if text.hasPrefix("<!--") {
        inside.insert(index)
        inComment = !text.contains("-->")
      } else if headed, opens(all[index]) {
        let block = fence(at: index, in: all)
        inside.formUnion(index..<block.next)
        index = block.next
        continue
      }
      headed = headed || (!inComment && heading(text) != nil)
      index += 1
    }
    return inside
  }

  /// A line's text without its indent and trailing spaces.
  static func bare(_ line: Line) -> Substring {
    var text = line.text.dropFirst(line.indent)
    while text.last == " " { text = text.dropLast() }
    return text
  }

  /// A moved block in the line ends of the file it moves to, ending in one.
  private static func held(_ block: [UInt8], _ eol: [UInt8]) -> [UInt8] {
    var out: [UInt8] = []
    for (index, byte) in block.enumerated() {
      if byte == 0x0D, block.dropFirst(index + 1).first == 0x0A { continue }
      out += byte == 0x0A ? eol : [byte]
    }
    return block.isEmpty || block.last == 0x0A ? out : out + eol
  }

  /// Where a time orders among a day's entries: untimed first, then by seconds after the rollover;
  /// a span by its start, else its end.
  static func order(_ when: EntryLine.When?, rollover: Int) -> Int {
    let stamp: EntryLine.Stamp?
    switch when {
    case .point(let point): stamp = point
    case .span(let start, let end): stamp = start ?? end
    case nil: stamp = nil
    }
    guard let stamp else { return -1 }
    let seconds = stamp.hour * 3600 + stamp.minute * 60 + stamp.second
    return (seconds - rollover + 86_400) % 86_400
  }

  /// The date a heading line names, nil when it is not a heading of the form.
  static func heading(_ text: String) -> String? {
    guard text.hasPrefix("## ") else { return nil }
    let parts = text.dropFirst(3).split(separator: " ", omittingEmptySubsequences: false)
    guard let date = parts.first.map(String.init), EntryLine.validDate(date) else { return nil }
    let weekdays: Set<Substring> = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    switch parts.count {
    case 1: return date
    case 2 where weekdays.contains(parts[1]): return date
    default: return nil
    }
  }

  /// One line of the body: its text without its ending, its span without the ending, the offset
  /// after its ending, its number in the file and its leading spaces.
  struct Line {
    let text: String
    let span: Range<Int>
    let end: Int
    let number: Int
    var indent: Int { text.prefix { $0 == " " }.count }
  }

  static func lines(_ bytes: [UInt8], in body: Range<Int>) -> [Line] {
    var number = 1 + bytes[..<body.lowerBound].count { $0 == UInt8(ascii: "\n") }
    var result: [Line] = []
    var start = body.lowerBound
    while start < body.upperBound {
      let newline = bytes[start..<body.upperBound].firstIndex(of: UInt8(ascii: "\n"))
      var stop = newline ?? body.upperBound
      let end = newline.map { $0 + 1 } ?? body.upperBound
      if stop > start, bytes[stop - 1] == UInt8(ascii: "\r") { stop -= 1 }
      let text = String(decoding: bytes[start..<stop], as: UTF8.self)
      result.append(Line(text: text, span: start..<stop, end: end, number: number))
      number += 1
      start = end
    }
    return result
  }
}
