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
    // A fence of another language under the line is not its row block, and is not taken.
    #expect(editing("- 21:00.. ^a\n  ```json\n  {}\n  ```\n") == nil)
  }

  @Test func theReaderEndsABlockAtItsOwnIndentOrTheNextHeading() {
    func ids(_ body: String) -> [String?] {
      let bytes = Array((Self.head + body).utf8)
      let range = "---\nx: 1\n---\n".utf8.count..<bytes.count
      return LogBody.parse(bytes, file: "log.md", body: range).days.flatMap(\.entries).map {
        try? $0.result.get().id
      }
    }
    let a = "01m9w80x1gc32nj3vjxvs95yam"
    let b = "01m9w80x1gc32nj3vjxvs95yan"
    #expect(
      ids("- 21:00 ^\(a)\n  ```yaml\n  text: |\n    ```\n  ```\n- 22:00 ^\(b)\n") == [a, b])
    #expect(
      ids("- 21:00 ^\(a)\n  ```yaml\n  text: open\n## 2026-12-15 Tue\n- 09:00 ^\(b)\n")
        == [a, b])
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
