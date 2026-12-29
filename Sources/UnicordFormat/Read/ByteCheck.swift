/// Stage 1, the bytes (`spec/format/conventions.md`, Bytes): the encoding, the byte-order mark and
/// the line endings.
struct ByteCheck {
  /// What the bytes say about the file.
  struct Outcome {
    /// Every problem the stage reports, in offset order.
    var diagnostics: [Diagnostic] = []
    /// Whether the file is text at all; when it isn't, no later stage runs.
    var isText = true
    /// Whether the file starts with a byte-order mark.
    var hasByteOrderMark = false
  }

  static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
  static let lineFeed: UInt8 = 0x0A
  static let carriageReturn: UInt8 = 0x0D

  /// Checks a file's bytes. An encoding problem is the only thing reported about a file that is
  /// not text: the one at the lowest offset.
  static func check(_ source: SourceFile) -> Outcome {
    var outcome = Outcome()
    if let offset = encodingProblem(source.bytes) {
      outcome.isText = false
      outcome.diagnostics = [source.diagnostic(.encodingInvalid, span: offset..<(offset + 1))]
      return outcome
    }
    if source.bytes.starts(with: byteOrderMark) {
      outcome.hasByteOrderMark = true
      outcome.diagnostics.append(
        source.diagnostic(
          .bomPresent, span: 0..<byteOrderMark.count, fix: .removing([0..<byteOrderMark.count])))
    }
    if let mixed = mixedLineEnding(source) { outcome.diagnostics.append(mixed) }
    return outcome
  }

  /// The offset of the first byte that is not UTF-8 (RFC 3629), a NUL, or a CR not followed by LF.
  /// The standard library's parser judges the UTF-8: an ill-formed sequence is reported at its
  /// first byte.
  static func encodingProblem(_ bytes: [UInt8]) -> Int? {
    var parser = Unicode.UTF8.ForwardParser()
    var iterator = bytes.makeIterator()
    var offset = 0
    while true {
      switch parser.parseScalar(from: &iterator) {
      case .emptyInput: return nil
      case .error: return offset
      case .valid(let scalar):
        if scalar.count == 1, let byte = scalar.first {
          if byte == 0 { return offset }
          if byte == carriageReturn, offset + 1 >= bytes.count || bytes[offset + 1] != lineFeed {
            return offset
          }
        }
        offset += scalar.count
      }
    }
  }

  /// `line_endings_mixed` when the file's lines end with both LF and CRLF, spanning the first
  /// terminator that differs from the first one, with the safe fix that removes every CR before
  /// an LF. Called only on text, where every CR stands before an LF.
  static func mixedLineEnding(_ source: SourceFile) -> Diagnostic? {
    let bytes = source.bytes
    var first: Bool?
    var differing: Range<Int>?
    var carriageReturns: [Range<Int>] = []
    for (index, byte) in bytes.enumerated() where byte == lineFeed {
      let crlf = index > 0 && bytes[index - 1] == carriageReturn
      if crlf { carriageReturns.append((index - 1)..<index) }
      guard let kind = first else {
        first = crlf
        continue
      }
      if differing == nil, crlf != kind { differing = (crlf ? index - 1 : index)..<(index + 1) }
    }
    guard let span = differing else { return nil }
    return source.diagnostic(.lineEndingsMixed, span: span, fix: .removing(carriageReturns))
  }
}
