import KeelYAML
import Testing

@testable import UnicordFormat

// What the fixtures leave unstated about the first three stages: the edges of each byte rule, the
// split's edges, where each part lies when a later stage refuses, and that each file is read on its
// own (PLAN.md §12.2, I3, for files).
@Suite struct ReadTests {
  static func read(_ text: String, file: String = "a.md") -> FileRead {
    FileReader.read(Array(text.utf8), file: file)
  }

  static func codes(_ read: FileRead) -> [DiagnosticCode] { read.diagnostics.map(\.code) }

  // MARK: Bytes

  @Test func crlfAfterLFSpansBothBytesOfTheTerminator() throws {
    let read = Self.read("---\na: 1\r\n---\n")
    let mixed = try #require(read.diagnostics.first)
    #expect(mixed.code == .lineEndingsMixed)
    #expect(mixed.severity == .warning)
    #expect(mixed.span == 8..<10)
    #expect(mixed.fix == Fix(safety: .safe, edits: [Fix.Edit(span: 8..<9, text: "")]))
    #expect(read.frontmatter != nil)
  }

  @Test func onlyTheFirstDifferingTerminatorIsReported() {
    let read = Self.read("---\r\na: 1\nb: 2\r\nc: 3\n---\r\n")
    #expect(Self.codes(read) == [.lineEndingsMixed])
    #expect(read.diagnostics.first?.span == 9..<10)
    #expect(read.diagnostics.first?.fix?.edits.map(\.span) == [3..<4, 14..<15, 24..<25])
  }

  @Test func oneKindOfTerminatorThroughoutIsNotMixed() {
    #expect(Self.read("---\r\na: 1\r\n---\r\n").diagnostics.isEmpty)
    #expect(Self.read("---\na: 1\n---").diagnostics.isEmpty)
  }

  @Test(
    arguments: [
      ([0xC0, 0xAF], 0),  // an overlong form
      ([0xED, 0xA0, 0x80], 0),  // a surrogate
      ([0xF4, 0x90, 0x80, 0x80], 0),  // past U+10FFFF
      ([0x61, 0xE2, 0x82], 1),  // a sequence cut short by the end
      ([0x61, 0x80], 1),  // a lone continuation byte
      ([0x61, 0x0D], 1),  // a CR at the end
      ([0xF0, 0x90, 0x8D, 0x88, 0x00], 4),  // a NUL after a four-byte scalar
    ] as [([UInt8], Int)])
  func encodingProblemSpansItsFirstByte(_ tail: [UInt8], _ offset: Int) {
    let prefix = Array("---\na: 1\n---\n".utf8)
    let read = FileReader.read(prefix + tail, file: "a.md")
    #expect(Self.codes(read) == [.encodingInvalid])
    #expect(read.diagnostics.first?.span == (prefix.count + offset)..<(prefix.count + offset + 1))
    #expect(read.frontmatter == nil && read.frontmatterSpan == nil && read.body == nil)
  }

  @Test func wellFormedScalarsOfEveryLengthAreText() {
    let bytes: [UInt8] =
      Array("---\na: '".utf8) + [0xC3, 0xA9, 0xE2, 0x82, 0xAC, 0xF0, 0x90, 0x8D, 0x88]
      + Array("'\n---\n".utf8)
    let read = FileReader.read(bytes, file: "a.md")
    #expect(read.diagnostics.isEmpty)
    #expect(read.frontmatter != nil)
  }

  @Test func encodingProblemAloneIsReportedBesideAByteOrderMark() {
    let read = FileReader.read([0xEF, 0xBB, 0xBF] + Array("---\r\na\n\u{0}".utf8), file: "a.md")
    #expect(Self.codes(read) == [.encodingInvalid])
    #expect(read.diagnostics.first?.span == 10..<11)
  }

  @Test func byteOrderMarkLaterInTheFileIsAnOrdinaryCharacter() {
    let read = Self.read("---\na: '\u{FEFF}x'\n---\n")
    #expect(read.diagnostics.isEmpty)
  }

  // MARK: The split

  @Test func missingFrontmatterAfterAByteOrderMarkSpansTheLineAfterIt() {
    let marked = FileReader.read([0xEF, 0xBB, 0xBF] + Array("Notes\r\n".utf8), file: "a.md")
    #expect(Self.codes(marked) == [.bomPresent, .frontmatterMissing])
    #expect(marked.diagnostics.last?.span == 3..<8)
    let alone = FileReader.read([0xEF, 0xBB, 0xBF], file: "a.md")
    #expect(alone.diagnostics.last?.span == 3..<3)
  }

  @Test func openingLineAloneIsUnclosed() {
    for text in ["---", "---\n", "---\r\n"] {
      let read = Self.read(text)
      #expect(Self.codes(read) == [.frontmatterUnclosed], "\(text.debugDescription)")
      #expect(read.diagnostics.first?.span == 0..<3)
      #expect(read.body == nil)
    }
  }

  @Test func emptyFrontmatterIsNullAndSpansZeroBytes() {
    let read = Self.read("---\n---\nBody\n")
    #expect(read.diagnostics.isEmpty)
    #expect(read.frontmatter?.value == .null)
    #expect(read.frontmatterSpan == 4..<4)
    #expect(read.body == 8..<13)
  }

  @Test func crlfClosingLineCloses() {
    let read = Self.read("---\r\na: 1\r\n---\r\nBody")
    #expect(read.frontmatterSpan == 5..<11)
    #expect(read.body == 16..<20)
  }

  @Test func frontmatterPastTheLimitIsNotReadButTheBodyIsFound() {
    let limit = FormatLimits.frontmatterBytes
    let text = "---\n" + String(repeating: "#", count: limit) + "\n---\nBody\n"
    let read = Self.read(text)
    #expect(Self.codes(read) == [.frontmatterTooLarge])
    #expect(read.diagnostics.first?.span == 4..<(limit + 5))
    #expect(read.frontmatter == nil && read.frontmatterSpan == nil)
    #expect(read.body == (limit + 9)..<(limit + 14))
  }

  // MARK: The YAML

  @Test func refusalKeepsWhereTheFrontmatterAndBodyLie() {
    let read = Self.read("---\na: 1\na: 2\n---\nBody\n")
    #expect(Self.codes(read) == [.yamlDuplicateKey])
    #expect(read.frontmatter == nil)
    #expect(read.frontmatterSpan == 4..<14)
    #expect(read.body == 18..<23)
  }

  @Test func readValueSpansCountFromTheFileStart() throws {
    let read = Self.read("\u{FEFF}---\nname: x\n---\n")
    guard case .mapping(let entries) = try #require(read.frontmatter).value else {
      Issue.record("expected a mapping")
      return
    }
    #expect(entries.first?.keySpan == 7..<11)
    #expect(entries.first?.value.span == 13..<14)
  }

  // The top-level mapping is level 1, so a value under it nests one level fewer than the limit.
  @Test func nestingDeeperThanTheLimitIsRefused() {
    let levels = FormatLimits.yamlDepth - 1
    let nested = String(repeating: "[", count: levels) + "1" + String(repeating: "]", count: levels)
    #expect(Self.read("---\na: \(nested)\n---\n").diagnostics.isEmpty)
    let deeper = "[" + nested + "]"
    #expect(Self.codes(Self.read("---\na: \(deeper)\n---\n")) == [.yamlDepthExceeded])
  }

  @Test(arguments: YAMLErrorKind.allCases)
  func everyKindMapsToAYAMLOrEncodingCode(_ kind: YAMLErrorKind) {
    let code = FormatYAML.code(for: kind)
    #expect(code.rawValue.hasPrefix("yaml_") || kind == .encoding)
    #expect(SourceFile([], file: "a.md").diagnostic(code, span: 0..<0).severity == .error)
  }

  // MARK: Location

  // A byte-order mark, a CRLF line, two- and three-byte scalars, an empty line and a last line
  // without a terminator: offsets 0 to 2 are the mark, which is line 1's first scalar, 5 and 6
  // the CRLF, 7 and 9 the scalars.
  @Test(
    arguments: [
      (0, 1, 1), (3, 1, 2), (4, 1, 3), (5, 1, 4), (6, 1, 5), (7, 2, 1), (9, 2, 2), (12, 2, 3),
      (13, 3, 1), (14, 4, 1), (15, 4, 2),
    ] as [(Int, Int, Int)])
  func offsetIsALineAndAColumnInScalars(_ offset: Int, _ line: Int, _ column: Int) {
    let source = SourceFile(Array("\u{FEFF}ab\r\n\u{E9}\u{20AC}\n\nz".utf8), file: "a.md")
    #expect(source.location(of: offset) == (line, column))
  }

  @Test func lineOneStartsAtTheFileStart() {
    #expect(SourceFile(Array("ab\n".utf8), file: "a.md").location(of: 1) == (1, 2))
    #expect(SourceFile(Array("a\n".utf8), file: "a.md").location(of: 2) == (2, 1))
    #expect(SourceFile([], file: "a.md").location(of: 0) == (1, 1))
  }

  @Test func offsetOutsideTheFileIsLocatedAtItsNearerEnd() {
    let source = SourceFile(Array("ab\n\u{E9}".utf8), file: "a.md")
    #expect(source.location(of: 5) == (2, 2))
    #expect(source.location(of: 6) == (2, 2))
    #expect(source.location(of: Int.max) == (2, 2))
    #expect(source.location(of: -1) == (1, 1))
    #expect(SourceFile([], file: "a.md").location(of: 1) == (1, 1))
    #expect(source.diagnostic(.encodingInvalid, span: 9..<12).column == 2)
  }

  @Test func everyStageLocatesItsDiagnosticAtItsSpanStart() throws {
    let refused = try #require(Self.read("---\r\na: 1\r\nb: yes\r\n---\r\n").diagnostics.first)
    #expect(refused.code == .yamlAmbiguousScalar)
    #expect((refused.span.lowerBound, refused.line, refused.column) == (14, 3, 4))
    let large = "---\n" + String(repeating: "#", count: FormatLimits.frontmatterBytes) + "\n---\n"
    let tooLarge = try #require(Self.read(large).diagnostics.first)
    #expect((tooLarge.code, tooLarge.line, tooLarge.column) == (.frontmatterTooLarge, 2, 1))
    let mixed = try #require(Self.read("---\na: '\u{E9}'\r\n---\n").diagnostics.first)
    #expect((mixed.code, mixed.line, mixed.column) == (.lineEndingsMixed, 2, 7))
  }

  // MARK: Per-file isolation

  // One invalid file never hides another: each read depends on its own bytes alone, every file
  // gives a read with its own diagnostics, and an invalid file is reported, never dropped.
  @Test func eachFileIsReadOnItsOwn() {
    let files: [(String, [UInt8])] = [
      ("valid.md", Array("---\nunicord: 1\ntype: registry\n---\nBody\n".utf8)),
      ("binary.md", [0x2D, 0x2D, 0x2D, 0x0A, 0xFF, 0x0A]),
      ("unclosed.md", Array("---\na: 1\n".utf8)),
      ("refused.md", Array("---\na: yes\n---\n".utf8)),
      ("also-valid.md", Array("---\r\nb: 2\r\n---\r\n".utf8)),
    ]
    let alone = files.map { FileReader.read($0.1, file: $0.0) }
    let together = files.reversed().map { FileReader.read($0.1, file: $0.0) }.reversed()
    #expect(Array(together) == alone)
    #expect(alone.map { $0.diagnostics.count } == [0, 1, 1, 1, 0])
    for (read, file) in zip(alone, files) {
      #expect(read.diagnostics.allSatisfy { $0.file == file.0 })
    }
    #expect(alone[0].frontmatter != nil && alone[4].frontmatter != nil)
  }
}
