/// Stage 2, the split of the frontmatter from the body (`spec/format/conventions.md`,
/// Frontmatter): delimiter lines that are exactly `---`, and the frontmatter's size.
struct FrontmatterSplit {
  /// Where the parts lie, as far as the stage finds them.
  struct Outcome {
    /// The problem that stops the split, or the frontmatter's being too large.
    var diagnostic: Diagnostic?
    /// The frontmatter's bytes, between the delimiter lines, when it may be read.
    var frontmatter: Range<Int>?
    /// The body, after the closing line's terminator, when both delimiters are found.
    var body: Range<Int>?
  }

  private static let delimiter = Array("---".utf8)

  /// Splits text that starts at `start`, past a byte-order mark when there is one.
  static func split(_ source: SourceFile, from start: Int, limit: Int) -> Outcome {
    let bytes = source.bytes
    let opening = line(bytes, at: start)
    guard bytes[opening.content].elementsEqual(delimiter) else {
      return Outcome(diagnostic: source.diagnostic(.frontmatterMissing, span: opening.content))
    }
    var next = opening.next
    while next < bytes.count {
      let closing = line(bytes, at: next)
      if bytes[closing.content].elementsEqual(delimiter) {
        let frontmatter = opening.next..<next
        let body = closing.next..<bytes.count
        guard frontmatter.count <= limit else {
          let large = source.diagnostic(.frontmatterTooLarge, span: frontmatter)
          return Outcome(diagnostic: large, body: body)
        }
        return Outcome(frontmatter: frontmatter, body: body)
      }
      next = closing.next
    }
    let unclosed = source.diagnostic(.frontmatterUnclosed, span: opening.content)
    return Outcome(diagnostic: unclosed)
  }

  /// The line starting at `start`: its content without the terminator, and where the next line
  /// starts. On text every CR stands before an LF, so a terminator is LF or CRLF.
  static func line(_ bytes: [UInt8], at start: Int) -> (content: Range<Int>, next: Int) {
    guard let feed = bytes[start...].firstIndex(of: ByteCheck.lineFeed) else {
      return (start..<bytes.count, bytes.count)
    }
    let end = feed > start && bytes[feed - 1] == ByteCheck.carriageReturn ? feed - 1 : feed
    return (start..<end, feed + 1)
  }
}
