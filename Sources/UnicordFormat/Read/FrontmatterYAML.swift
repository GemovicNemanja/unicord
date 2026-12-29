import KeelYAML

/// Stage 3, reading a YAML document through Keel's strict reader under the format's profile
/// (`spec/format/yaml.md`), each refusal mapped to the format's code with Keel's span.
public enum FormatYAML {
  /// Keel's `one-line-with-dates` profile, which `spec/format/yaml.md` names. The tests prove it
  /// equals Keel's profile file.
  static let profile = YAMLProfile(
    byteOrderMark: .skip, null: .refuse, exponents: .refuse, plainDates: .accept,
    flowPlainColon: .refuse, multiLineFlow: .refuse, multiLineScalars: .refuse,
    foldedScalars: .refuse, keepChomping: .refuse, errorKinds: .split)

  /// The reader every document of a data folder is read with: the format's profile, nested at
  /// most `yaml_depth` levels (`spec/format/limits.json`).
  public static var reader: YAMLReader {
    YAMLReader(profile: profile, maxDepth: FormatLimits.yamlDepth)
  }

  /// The format's code for each of Keel's error kinds (`spec/format/yaml.md`, Codes).
  static func code(for kind: YAMLErrorKind) -> DiagnosticCode {
    switch kind {
    case .encoding: .encodingInvalid
    case .syntax: .yamlSyntax
    case .forbiddenFeature: .yamlForbiddenFeature
    case .duplicateKey: .yamlDuplicateKey
    case .depthExceeded: .yamlDepthExceeded
    case .ambiguousScalar: .yamlAmbiguousScalar
    case .numberOutOfRange: .yamlNumberOutOfRange
    case .null: .yamlNull
    case .multiline: .yamlMultilineFlow
    case .tabIndent: .yamlTabIndent
    case .numberForm: .yamlNumberForm
    case .mustQuote: .yamlScalarMustQuote
    }
  }

  /// Reads the document in `bounds` of the file: its value with spans into the whole file, or the
  /// refusal as a diagnostic.
  static func read(_ source: SourceFile, in bounds: Range<Int>) -> Result<YAMLNode, YAMLRefusal> {
    do {
      return .success(try reader.read(source.bytes, in: bounds))
    } catch {
      let diagnostic = source.diagnostic(code(for: error.kind), span: error.span)
      return .failure(YAMLRefusal(diagnostic: diagnostic))
    }
  }
}

/// A YAML document the reader refused, with the diagnostic that says why.
struct YAMLRefusal: Error, Sendable, Hashable {
  /// The refusal, under the format's code.
  let diagnostic: Diagnostic
}
