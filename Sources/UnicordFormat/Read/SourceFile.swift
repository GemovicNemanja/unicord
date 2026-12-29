/// One file's bytes as the stages read them, with where each line starts, so every diagnostic
/// carries the line and column its span starts at (`spec/format/README.md`, Diagnostics).
struct SourceFile {
  /// The whole file.
  let bytes: [UInt8]
  /// The file, relative to the data folder.
  let file: String
  /// The offset each line starts at, in order. A line ends at each LF, and the first line starts
  /// at the file's first byte, so a byte-order mark is its first scalar.
  private let lineStarts: [Int]

  init(_ bytes: [UInt8], file: String) {
    self.bytes = bytes
    self.file = file
    var starts = [0]
    for (index, byte) in bytes.enumerated() where byte == ByteCheck.lineFeed {
      starts.append(index + 1)
    }
    lineStarts = starts
  }

  /// The line of `offset`, counted from 1, and its column on that line, counted in Unicode scalar
  /// values from 1.
  ///
  /// Called with offsets no later than the file's first encoding problem, so the bytes before
  /// each are UTF-8, and a scalar is counted at each byte that is not a continuation byte. An
  /// offset outside the file is located at its nearer end, so every diagnostic still carries a line
  /// and a column and a stage's wrong span can never trap.
  func location(of offset: Int) -> (line: Int, column: Int) {
    let offset = min(max(offset, 0), bytes.count)
    var low = 0
    var high = lineStarts.count
    while low < high {
      let middle = (low + high) / 2
      if lineStarts[middle] <= offset { low = middle + 1 } else { high = middle }
    }
    let line = max(low, 1)
    let start = lineStarts[line - 1]
    let scalars = bytes[start..<offset].reduce(0) { $1 & 0xC0 == 0x80 ? $0 : $0 + 1 }
    return (line, scalars + 1)
  }

  /// A diagnostic in this file, located at the start of its span.
  func diagnostic(
    _ code: DiagnosticCode, span: Range<Int>, fix: Fix? = nil, pointer: String? = nil
  ) -> Diagnostic {
    let location = location(of: span.lowerBound)
    return Diagnostic(
      code, file: file, span: span, line: location.line, column: location.column, fix: fix,
      pointer: pointer)
  }
}
