import KeelYAML

/// Reads one data file's bytes through the first three parser stages (`PLAN.md` §3.11): the bytes,
/// the split of the frontmatter from the body, and the frontmatter read as YAML
/// (`spec/format/conventions.md`, Bytes and Frontmatter; `spec/format/yaml.md`).
///
/// Each file is read on its own from its bytes alone, so one file's problems never reach another,
/// and a file with problems still gives a read with its diagnostics, never a thrown error.
public enum FileReader {
  /// Reads `bytes`, the whole file at `file`, a path relative to the data folder.
  public static func read(_ bytes: [UInt8], file: String) -> FileRead {
    let source = SourceFile(bytes, file: file)
    let checked = ByteCheck.check(source)
    guard checked.isText else { return FileRead(diagnostics: checked.diagnostics) }
    var diagnostics = checked.diagnostics
    let start = checked.hasByteOrderMark ? ByteCheck.byteOrderMark.count : 0
    let split = FrontmatterSplit.split(source, from: start, limit: FormatLimits.frontmatterBytes)
    if let problem = split.diagnostic { diagnostics.append(problem) }
    guard let bounds = split.frontmatter else {
      return FileRead(diagnostics: diagnostics, body: split.body)
    }
    switch FormatYAML.read(source, in: bounds) {
    case .success(let frontmatter):
      return FileRead(
        diagnostics: diagnostics, frontmatter: frontmatter, frontmatterSpan: bounds,
        body: split.body)
    case .failure(let refusal):
      diagnostics.append(refusal.diagnostic)
      return FileRead(diagnostics: diagnostics, frontmatterSpan: bounds, body: split.body)
    }
  }
}

/// What reading a file's bytes gives (`spec/format/README.md`, Fixtures, The read outcome).
public struct FileRead: Sendable, Equatable {
  /// Every problem the stages found, in the order they found them.
  public let diagnostics: [Diagnostic]
  /// The frontmatter's value, with the span of every node into the whole file; nil when a problem
  /// stops the read. A frontmatter of comments alone, or none, is null.
  public let frontmatter: YAMLNode?
  /// The frontmatter's bytes between its delimiter lines, when it is within its limit.
  public let frontmatterSpan: Range<Int>?
  /// The body's bytes, when the split finds both delimiter lines.
  public let body: Range<Int>?

  init(
    diagnostics: [Diagnostic], frontmatter: YAMLNode? = nil, frontmatterSpan: Range<Int>? = nil,
    body: Range<Int>? = nil
  ) {
    self.diagnostics = diagnostics
    self.frontmatter = frontmatter
    self.frontmatterSpan = frontmatterSpan
    self.body = body
  }
}
