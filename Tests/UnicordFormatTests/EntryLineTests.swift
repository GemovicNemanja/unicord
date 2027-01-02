import Testing

@testable import UnicordFormat

@Suite struct EntryLineTests {
  @Test func readsEveryCommonPart() throws {
    let line = try EntryLine.parse(
      #"08:00 500 mL focus=deep place="the desk",b #work:2 // left early ^01m9w80p6rprfn73mt4hwxw259"#
    )
    #expect(line.when == .point(.init(hour: 8, minute: 0)))
    #expect(line.values == ["500", "mL"])
    #expect(line.field("focus") == "deep")
    #expect(line.fields[1].members == ["the desk", "b"])
    #expect(line.tags == ["#work:2"])
    #expect(line.note == "left early")
    #expect(line.id == "01m9w80p6rprfn73mt4hwxw259")
  }

  @Test func readsSpansChecksAndQuotedWords() throws {
    let span = try EntryLine.parse("22:40..06:50 dur=7h")
    #expect(span.when == .span(.init(hour: 22, minute: 40), .init(hour: 6, minute: 50)))
    #expect(try EntryLine.parse("18:00..").when == .span(.init(hour: 18, minute: 0), nil))
    let dated = try EntryLine.parse("2026-12-09T19:00:30+01:00 done")
    #expect(dated.when?.text == "2026-12-09T19:00:30+01:00")
    let pending = try EntryLine.parse(#"[ ] "two words" \"x\""#)
    #expect(pending.check == "[ ]")
    #expect(pending.values == ["two words", #"\"x\""#])
    #expect(try EntryLine.parse(#""a \"b\" c""#).values == [#"a "b" c"#])
    #expect(try EntryLine.parse("[[ana|Ana B]] met").words == ["[[ana|Ana B]]", "met"])
    #expect(try EntryLine.parse("see https://x.y/z //").note == "")
    #expect(try EntryLine.parse("120..140").when == nil)
  }

  @Test func refusesWhatBreaksItsRule() {
    #expect(throws: EntryLineError.timeInvalid) { try EntryLine.parse("25:00 done") }
    #expect(throws: EntryLineError.timeInvalid) { try EntryLine.parse("2026-02-30T10:00 x") }
    #expect(throws: EntryLineError.idInvalid) { try EntryLine.parse("done ^nope") }
    #expect(throws: EntryLineError.invalid("a quote left open")) { try EntryLine.parse(#""open"#) }
    #expect(throws: EntryLineError.invalid("a link left open")) { try EntryLine.parse("[[ana") }
    #expect(throws: EntryLineError.invalid("tombstone")) { try EntryLine.parse("~~done~~") }
    #expect(throws: EntryLineError.invalid("an empty entry")) { try EntryLine.parse("") }
    #expect(EntryLineError.idInvalid.code == "entry_id_invalid")
  }

  @Test func printsTheCanonicalOrder() throws {
    let line = try EntryLine.parse("07:05:00 #a 2 n=1 // x ^01m9w80p6rprfn73mt4hwxw259")
    #expect(line.text == "07:05 2 n=1 #a // x ^01m9w80p6rprfn73mt4hwxw259")
    #expect(try EntryLine.parse(line.text) == line)
  }

  @Test func mintsAndReadsIds() {
    var random = SplitMix(seed: 7)
    let id = ULID.make(milliseconds: 1_765_000_000_000, random: &random)
    #expect(ULID.isValid(id))
    #expect(ULID.milliseconds(of: id) == 1_765_000_000_000)
    #expect(ULID.milliseconds(of: "01m9w80p6rprfn73mt4hwxw259") != nil)
    #expect(!ULID.isValid("81m9w80p6rprfn73mt4hwxw259"))
    #expect(!ULID.isValid("01m9w80p6rprfn73mt4hwxw25i"))
  }

  @Test func readsALogBody() {
    let text = """
      ---
      x: 1
      ---
      - 07:00 early ^01m9w80p6rprfn73mt4hwxw259
      ## 2026-12-15 Tue

      - 08:00 500 mL ^01m9w80p6rprfn73mt4hwxw259
        ```yaml
        - not: an entry
        ```
      > a day note
      - by hand
      ## 2026-13-01

      - left out ^01m9w80p6rprfn73mt4hwxw259
      ## 2026-12-16
      - 25:00 bad
      """
    let bytes = Array(text.utf8)
    let body = 13..<bytes.count
    let log = LogBody.parse(bytes, file: "t.md", body: body)
    #expect(log.days.map(\.date) == ["2026-12-15", "2026-12-16"])
    #expect(log.days[0].entries.count == 2)
    #expect(log.days[0].entries[0].line == 7)
    #expect(
      log.diagnostics.map(\.code) == [
        .entryOutsideDay, .entryIdMissing, .dayHeadingInvalid, .timeInvalid,
      ])
  }

  @Test(arguments: [
    ("## 2026-12-15 Tue\n\n- a\n", "## 2026-12-15 Tue\n\n- a\n- new\n"),
    ("## 2026-12-15 Tue\n\n- a", "## 2026-12-15 Tue\n\n- a\n- new\n"),
    (
      "## 2026-12-15 Tue\n\n- a\n\n## 2026-12-16\n",
      "## 2026-12-15 Tue\n\n- a\n- new\n\n## 2026-12-16\n"
    ),
    ("## 2026-12-15 Tue\n\n", "## 2026-12-15 Tue\n\n- new\n"),
    ("## 2026-12-15 Tue", "## 2026-12-15 Tue\n\n- new\n"),
    ("", "## 2026-12-15 Tue\n\n- new\n"),
    ("## 2026-12-14 Mon\n\n- a\n", "## 2026-12-14 Mon\n\n- a\n\n## 2026-12-15 Tue\n\n- new\n"),
    ("## 2026-12-14 Mon\n\n- a", "## 2026-12-14 Mon\n\n- a\n\n## 2026-12-15 Tue\n\n- new\n"),
    // A day left empty by a moved entry keeps its one blank line.
    ("## 2026-12-14 Mon\n\n", "## 2026-12-14 Mon\n\n## 2026-12-15 Tue\n\n- new\n"),
  ])
  func appendsOnlyTheBytesItAdds(body: String, expected: String) {
    let head = "---\nx: 1\n---\n"
    let bytes = Array((head + body).utf8)
    let out = LogBody.appending(
      "new", date: "2026-12-15", weekday: "Tue", to: bytes, body: head.utf8.count..<bytes.count)
    #expect(String(decoding: out, as: UTF8.self) == head + expected)
  }

  @Test(arguments: [
    ("## 2026-12-15 Tue\r\n\r\n- a\r\n", "## 2026-12-15 Tue\r\n\r\n- a\r\n- new\r\n"),
    (
      "## 2026-12-14 Mon\r\n\r\n- a\r\n",
      "## 2026-12-14 Mon\r\n\r\n- a\r\n\r\n## 2026-12-15 Tue\r\n\r\n- new\r\n"
    ),
  ])
  func appendsCRLFToACRLFFile(body: String, expected: String) {
    let head = "---\r\nx: 1\r\n---\r\n"
    let bytes = Array((head + body).utf8)
    let out = LogBody.appending(
      "new", date: "2026-12-15", weekday: "Tue", to: bytes, body: head.utf8.count..<bytes.count)
    #expect(out == Array((head + expected).utf8))
  }

  @Test func rewritesRemovesAndMovesOneEntryWithItsBlock() throws {
    let head = "---\nx: 1\n---\n"
    let body =
      "## 2026-12-14 Mon\n\n- 21:00.. ^a\n  ```yaml\n  text: kept\n  ```\n- 22:00 1 ^b\n"
    let bytes = Array((head + body).utf8)
    let range = head.utf8.count..<bytes.count
    let removedBlock = Array("  ```yaml\n  text: kept\n  ```\n".utf8)
    let rewritten = try #require(
      LogBody.editing(entryAt: 6, to: "21:00..22:00 ^a", in: bytes, body: range))
    #expect(rewritten.block == removedBlock)
    #expect(
      String(decoding: rewritten.bytes, as: UTF8.self)
        == head + body.replacing("- 21:00.. ^a", with: "- 21:00..22:00 ^a"))
    // Only an entry line is rewritten or removed.
    #expect(LogBody.editing(entryAt: 4, to: "x", in: bytes, body: range) == nil)
    #expect(LogBody.editing(entryAt: 7, to: nil, in: bytes, body: range) == nil)

    let removed = try #require(LogBody.editing(entryAt: 6, to: nil, in: bytes, body: range))
    #expect(
      String(decoding: removed.bytes, as: UTF8.self) == head + "## 2026-12-14 Mon\n\n- 22:00 1 ^b\n"
    )
    #expect(String(decoding: removed.block, as: UTF8.self) == "  ```yaml\n  text: kept\n  ```\n")
    let moved = LogBody.inserting(
      EntryLine(
        when: .span(.init(date: "2026-12-14", hour: 21, minute: 0), .init(hour: 7, minute: 0)),
        id: "a"), date: "2026-12-15", weekday: "Tue",
      rollover: 4 * 3600, to: removed.bytes,
      body: head.utf8.count..<removed.bytes.count, block: removed.block)
    #expect(
      String(decoding: moved, as: UTF8.self)
        == head + "## 2026-12-14 Mon\n\n- 22:00 1 ^b\n\n## 2026-12-15 Tue\n\n"
        + "- 2026-12-14T21:00..07:00 ^a\n  ```yaml\n  text: kept\n  ```\n")
  }
}

/// An entry's row block read through its closing fence (`entries.md`, Rows) when an edit
/// rewrites, removes or moves the entry, in the line ends of the file it moves to.
struct EntryBlockEditTests {
  static let head = "---\nx: 1\n---\n## 2026-12-14 Mon\n\n"

  func editing(_ body: String, at number: Int = 6, to content: String? = nil)
    -> (bytes: String, block: String)?
  {
    let bytes = Array((Self.head + body).utf8)
    let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
    return LogBody.editing(entryAt: number, to: content, in: bytes, body: range).map {
      (String(decoding: $0.bytes, as: UTF8.self), String(decoding: $0.block, as: UTF8.self))
    }
  }

  @Test(arguments: [
    // A blank line inside the fence, as a literal text of two paragraphs writes.
    "  ```yaml\n  text: |\n    one\n\n    two\n  ```\n",
    // A fence at indent 0.
    "```yaml\ntext: kept\n```\n",
    // Line ends of CRLF.
    "  ```yaml\r\n  text: kept\r\n  ```\r\n",
    // Three backticks deeper inside a literal text close nothing; a closing fence may end in
    // spaces.
    "  ```yaml\n  text: |\n    ```\n    more\n  ```  \n",
  ])
  func aBlockGoesWholeWithItsEntry(block: String) throws {
    let after = "- 22:00 1 ^b\n"
    let removed = try #require(editing("- 21:00.. ^a\n" + block + after))
    #expect(removed.block == block)
    #expect(removed.bytes == Self.head + after)
    let rewritten = try #require(editing("- 21:00.. ^a\n" + block + after, to: "21:00..22:00 ^a"))
    #expect(rewritten.bytes == Self.head + "- 21:00..22:00 ^a\n" + block + after)
  }

  @Test func aBlockThatNeverClosesIsNotRemovedButItsLineIsRewritten() throws {
    let body = "- 21:00.. ^a\n  ```yaml\n  text: open\n- 22:00 1 ^b\n"
    #expect(editing(body) == nil)
    let rewritten = try #require(editing(body, to: "21:00..22:00 ^a"))
    #expect(rewritten.bytes == Self.head + body.replacing("21:00.. ", with: "21:00..22:00 "))
    #expect(rewritten.block == "")
    // An entry without a block takes nothing under it.
    #expect(editing("- 21:00.. ^a\n- 22:00 1 ^b\n")?.block == "")
  }

  @Test func aBlockEndsAtTheNextHeadingAndTakesNothingAfterIt() {
    // It never closes before the heading, so the next day's closed block is not its.
    let body =
      "- 21:00.. ^a\n  ```yaml\n  text: open\n\n## 2026-12-15 Tue\n\n- 09:00 1 ^b\n"
      + "  ```yaml\n  text: b\n  ```\n"
    #expect(editing(body) == nil)
    // A closing fence at another indent closes nothing.
    #expect(editing("- 21:00.. ^a\n  ```yaml\n  text: x\n```\n- 22:00 1 ^b\n") == nil)
    // A fence of another language under the line is not its row block, and stays.
    let json = "  ```json\n  {}\n  ```\n"
    #expect(editing("- 21:00.. ^a\n" + json)?.bytes == Self.head + json)
    #expect(editing("- 21:00.. ^a\n" + json)?.block == "")
  }

  func read(_ body: String) -> LogBody {
    let bytes = Array((Self.head + body).utf8)
    return LogBody.parse(bytes, file: "log.md", body: "---\nx: 1\n---\n".utf8.count..<bytes.count)
  }

  func ids(_ body: String) -> [String?] {
    read(body).days.flatMap(\.entries).map { try? $0.result.get().id }
  }

  static let a = "01m9w80x1gc32nj3vjxvs95yam"
  static let b = "01m9w80x1gc32nj3vjxvs95yan"

  @Test func theReaderEndsABlockAtItsOwnFence() {
    let (a, b) = (Self.a, Self.b)
    #expect(ids("- 21:00 ^\(a)\n  ```yaml\n  text: |\n    ```\n  ```\n- 22:00 ^\(b)\n") == [a, b])
    // A fence closes at three backticks at its own indent, trailing spaces allowed.
    #expect(ids("- 21:00 ^\(a)\n```yaml\ntext: x\n```  \n- 22:00 ^\(b)\n") == [a, b])
    // Every line that starts with `## ` is a heading (`log.md`, The body), so it ends a block
    // that has not closed, whose entry is left out; the fence after it is stray text.
    let heading = "- 21:00 ^\(a)\n  ```yaml\n  text: |\n## 2026-12-15 Tue\n  ```\n- 22:00 ^\(b)\n"
    #expect(ids(heading) == [nil, b])
    #expect(read(heading).days.map(\.date) == ["2026-12-14", "2026-12-15"])
    let notes = "- 21:00 ^\(a)\n  ```yaml\n## notes\n  ```\n"
    #expect(read(notes).diagnostics.map(\.code) == [.entryInvalid, .dayHeadingInvalid])
  }

  @Test(arguments: [
    // A closing fence at another indent closes nothing, so it runs to the end of the file.
    "- 21:00 ^01m9w80x1gc32nj3vjxvs95yam\n  ```yaml\n  text: x\n```\n- 22:00 ^b\n",
    // It runs to the end of the file.
    "- 21:00 ^01m9w80x1gc32nj3vjxvs95yam\n  ```yaml\n  text: open\n",
  ])
  func aBlockThatNeverClosesLeavesItsEntryOutAndSaysSo(body: String) throws {
    let log = read(body)
    let entries = log.days.flatMap(\.entries)
    #expect(entries.count == 1)
    #expect(throws: EntryLineError.self) { try entries[0].result.get() }
    #expect(log.diagnostics.map(\.code) == [.entryInvalid])
    #expect(log.diagnostics.first?.line == 6)
  }

  @Test func aBlockUnderNoEntryIsAnOrphan() {
    // Closed or not, a block with no entry line directly over it is kept and never read.
    let open = read("- 21:00 ^\(Self.a)\n\n  ```yaml\n  text: x\n")
    #expect(open.diagnostics.map(\.code) == [.blockOrphan])
    #expect(open.diagnostics.first?.line == 8)
    #expect(ids("- 21:00 ^\(Self.a)\n\n  ```yaml\n  text: x\n") == [Self.a])
    let closed = read("day note\n  ```yaml\n  text: x\n  ```\n- 22:00 ^\(Self.b)\n")
    #expect(closed.diagnostics.map(\.code) == [.blockOrphan])
    #expect(closed.days.flatMap(\.entries).count == 1)
  }

  @Test func aFenceInsideACommentOpensNothing() throws {
    let body = "- 21:00 ^\(Self.a)\n<!--\n```yaml\n-->\n"
    let bytes = Array((Self.head + body).utf8)
    let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
    let appended = LogBody.appending(
      "22:00 ^\(Self.b)", date: "2026-12-14", weekday: "Mon", to: bytes, body: range)
    #expect(String(decoding: appended, as: UTF8.self) == Self.head + body + "- 22:00 ^\(Self.b)\n")
    #expect(read(body + "- 22:00 ^\(Self.b)\n").days.flatMap(\.entries).count == 2)
  }

  @Test func aBlockThatNeverClosesEndsAtTheNextDateHeading() {
    let body =
      "- 21:00 ^\(Self.a)\n  ```yaml\n  text: open\n## 2026-12-15 Tue\n- 09:00 ^\(Self.b)\n"
    #expect(ids(body) == [nil, Self.b])
    #expect(read(body).diagnostics.map(\.code) == [.entryInvalid])
  }

  @Test func aNewEntryNeverLandsInsideABlock() throws {
    // A block with a blank line inside, a fence at column 0 and lines that read like an entry
    // and, but for their indent, a heading.
    let block = "```yaml\n- 23:00 looks like one\n\n  ## not at the start\n```\n"
    let body = "- 21:00 ^\(Self.a)\n" + block
    let bytes = Array((Self.head + body).utf8)
    let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
    let entry = try EntryLine.parse("22:00 ^\(Self.b)")
    let inserted = LogBody.inserting(
      entry, date: "2026-12-14", weekday: "Mon", rollover: 4 * 3600, to: bytes, body: range)
    #expect(String(decoding: inserted, as: UTF8.self) == Self.head + body + "- 22:00 ^\(Self.b)\n")
    let early = try EntryLine.parse("20:00 ^\(Self.b)")
    let before = LogBody.inserting(
      early, date: "2026-12-14", weekday: "Mon", rollover: 4 * 3600, to: bytes, body: range)
    #expect(String(decoding: before, as: UTF8.self) == Self.head + "- 20:00 ^\(Self.b)\n" + body)
    let appended = LogBody.appending(
      "22:00", date: "2026-12-14", weekday: "Mon", to: bytes, body: range)
    #expect(String(decoding: appended, as: UTF8.self) == Self.head + body + "- 22:00\n")
  }

  @Test func aCommentedOutHeadingOrEntryIsNeverWrittenUnder() throws {
    let body = "- 21:00 ^\(Self.a)\n<!--\n## 2026-12-15 Tue\n- 09:00 hidden\n-->\n"
    let bytes = Array((Self.head + body).utf8)
    let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
    let new = "\n## 2026-12-15 Tue\n\n- 10:00\n"
    let appended = LogBody.appending(
      "10:00", date: "2026-12-15", weekday: "Tue", to: bytes, body: range)
    #expect(String(decoding: appended, as: UTF8.self) == Self.head + body + new)
    let inserted = LogBody.inserting(
      try EntryLine.parse("10:00"), date: "2026-12-15", weekday: "Tue", rollover: 4 * 3600,
      to: bytes, body: range)
    #expect(String(decoding: inserted, as: UTF8.self) == Self.head + body + new)
    // A commented-out entry is no place to file after: the new line goes after the entry read.
    let late = LogBody.inserting(
      try EntryLine.parse("22:00 ^\(Self.b)"), date: "2026-12-14", weekday: "Mon",
      rollover: 4 * 3600, to: bytes, body: range)
    #expect(
      String(decoding: late, as: UTF8.self)
        == Self.head + "- 21:00 ^\(Self.a)\n- 22:00 ^\(Self.b)\n"
        + body.dropFirst("- 21:00 ^\(Self.a)\n".count))
  }

  @Test func aBlockUnderNoEntryIsNeverTakenOver() throws {
    let orphan = "  ```yaml\n  text: orphan\n  ```\n"
    // Filed after an entry whose held line sits over an orphan block, the new line goes after it.
    let held = "- 21:00 ^\(Self.a)\n  held note\n" + orphan
    let bytes = Array((Self.head + held).utf8)
    let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
    #expect(read(held).diagnostics.map(\.code) == [.blockOrphan])
    let inserted = LogBody.inserting(
      try EntryLine.parse("22:00 ^\(Self.b)"), date: "2026-12-14", weekday: "Mon",
      rollover: 4 * 3600, to: bytes, body: range)
    let text = String(decoding: inserted, as: UTF8.self)
    #expect(text == Self.head + held + "- 22:00 ^\(Self.b)\n")
    #expect(read(String(text.dropFirst(Self.head.count))).diagnostics.map(\.code) == [.blockOrphan])
    // After an entry's own block, an orphan directly under it is skipped the same way.
    let owned = "- 21:00 ^\(Self.a)\n  ```yaml\n  text: x\n  ```\n" + orphan
    let after = LogBody.inserting(
      try EntryLine.parse("22:00 ^\(Self.b)"), date: "2026-12-14", weekday: "Mon",
      rollover: 4 * 3600, to: Array((Self.head + owned).utf8),
      body: "---\nx: 1\n---\n".utf8.count..<(Self.head + owned).utf8.count)
    #expect(String(decoding: after, as: UTF8.self) == Self.head + owned + "- 22:00 ^\(Self.b)\n")
    // Taking out a line whose block has an orphan under it would hand the orphan to the entry
    // above: refused. With no entry above, the removal goes ahead.
    let removal = "- 20:00 ^\(Self.b)\n" + owned
    #expect(editing(removal, at: 7) == nil)
    #expect(editing(removal, at: 7, to: "21:00..22:00 ^\(Self.a)") != nil)
    #expect(editing(owned, at: 6)?.bytes == Self.head + orphan)
    // A commented-out line that reads like an entry is no entry to hand the orphan to.
    let commented = "<!-- a note\n- x -->\n" + owned
    #expect(editing(commented, at: 8)?.bytes == Self.head + "<!-- a note\n- x -->\n" + orphan)
  }

  @Test func aBlockUnderAHeadingNotReadIsSkippedWithItsDay() {
    for block in ["```yaml\ntext: x\n```\n", "```yaml\ntext: x\n"] {
      let body =
        "- 21:00 ^\(Self.a)\n## not a day\n- 22:00 x\n" + block
        + "## 2026-12-15 Tue\n- 09:00 ^\(Self.b)\n"
      #expect(read(body).diagnostics.map(\.code) == [.dayHeadingInvalid])
      #expect(ids(body) == [Self.a, Self.b])
    }
  }

  @Test(arguments: [
    ("  ```yaml\r\n  text: kept\r\n  ```\r\n", "", "\n"),
    ("  ```yaml\n  text: kept\n  ```", "\r", "\r\n"),
  ])
  func aMovedBlockTakesTheLineEndsOfItsNewFile(block: String, cr: String, eol: String) throws {
    let text = "---\(cr)\nx: 1\(cr)\n---\(cr)\n"
    let bytes = Array(text.utf8)
    let entry = try EntryLine.parse("21:00..22:00 ^01m9w80x1gc32nj3vjxvs95yam")
    let out = LogBody.inserting(
      entry, date: "2026-12-15", weekday: "Tue", rollover: 4 * 3600, to: bytes,
      body: bytes.count..<bytes.count, block: Array(block.utf8),
      written: "21:00..22:00  ^01m9w80x1gc32nj3vjxvs95yam")
    #expect(
      String(decoding: out, as: UTF8.self)
        == text + "## 2026-12-15 Tue\(eol)\(eol)- 21:00..22:00  ^01m9w80x1gc32nj3vjxvs95yam\(eol)"
        + "  ```yaml\(eol)  text: kept\(eol)  ```\(eol)")
  }
}

/// A seeded generator, so ids minted in tests are the same on every run.
struct SplitMix: RandomNumberGenerator {
  var state: UInt64
  init(seed: UInt64) { state = seed }
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
