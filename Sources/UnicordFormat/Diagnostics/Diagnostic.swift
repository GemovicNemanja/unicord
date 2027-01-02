/// One problem found in a file, in Keel's diagnostic shape (`spec/format/README.md`, Diagnostics):
/// its code, the severity and message the registry gives the code, the file it is in, the bytes it
/// spans with the line and column they start at, and a fix when the code has one.
public struct Diagnostic: Sendable, Hashable {
  /// What is wrong.
  public let code: DiagnosticCode
  /// What the problem does to the unit it names: the registry's severity for the code.
  public let severity: Severity
  /// The sentence for a person: the registry's message for the code.
  public let message: String
  /// The file, relative to the data folder.
  public let file: String
  /// Half-open byte offsets into the file's original bytes.
  public let span: Range<Int>
  /// The line the span starts on, counted from 1.
  public let line: Int
  /// The column the span starts at on its line, counted in Unicode scalar values from 1.
  public let column: Int
  /// Edits that fix the problem, when the code has a fix.
  public let fix: Fix?
  /// The JSON pointer to the key or value the problem is in, or to the mapping that lacks a
  /// required key (`""` for the top level), when it lies in structure that was read.
  public let pointer: String?

  /// A diagnostic whose severity and message come from the registry. The stages make each one
  /// through `SourceFile`, which locates its span.
  init(
    _ code: DiagnosticCode, file: String, span: Range<Int>, line: Int, column: Int, fix: Fix? = nil,
    pointer: String? = nil
  ) {
    let entry = DiagnosticRegistry.entry(code)
    self.code = code
    self.severity = entry.severity
    self.message = entry.message
    self.file = file
    self.span = span
    self.line = line
    self.column = column
    self.fix = fix
    self.pointer = pointer
  }
}

/// What a problem does to the unit a code names (Keel's meanings).
public enum Severity: String, Sendable, Hashable, Decodable {
  /// The unit is left out.
  case error
  /// The unit is kept and flagged.
  case warning
  /// The unit is kept, and the problem is shown only when asked.
  case info
}

/// Edits that fix a problem when applied together: spans of the original bytes that don't overlap.
public struct Fix: Sendable, Hashable {
  /// Whether the fix is applied without asking.
  public enum Safety: String, Sendable, Hashable {
    /// It changes nothing but the problem, so `unicord fmt` applies it.
    case safe
    /// It is applied only when the person or an agent asks.
    case offered
  }

  /// One replacement of original bytes.
  public struct Edit: Sendable, Hashable {
    /// The bytes replaced.
    public let span: Range<Int>
    /// The text that replaces them.
    public let text: String
  }

  /// Whether the fix is applied without asking.
  public let safety: Safety
  /// The edits, in file order.
  public let edits: [Edit]

  /// A safe fix that removes the bytes of each span.
  static func removing(_ spans: [Range<Int>]) -> Fix {
    Fix(safety: .safe, edits: spans.map { Edit(span: $0, text: "") })
  }
}

/// The codes the format reports, each named as the registry names it
/// (`spec/format/diagnostics.json`). A code joins this list with the stage that reports it.
public enum DiagnosticCode: String, Sendable, Hashable, CaseIterable {
  case basenameCollision = "basename_collision"
  case blockOrphan = "block_orphan"
  case bomPresent = "bom_present"
  case dayHeadingInvalid = "day_heading_invalid"
  case deviceFileMismatch = "device_file_mismatch"
  case encodingInvalid = "encoding_invalid"
  case entryIdInvalid = "entry_id_invalid"
  case entryIdMissing = "entry_id_missing"
  case entryInvalid = "entry_invalid"
  case entryOutsideDay = "entry_outside_day"
  case fieldReserved = "field_reserved"
  case fieldReservedNewer = "field_reserved_newer"
  case fieldType = "field_type"
  case fieldUnknown = "field_unknown"
  case fieldUnknownNewer = "field_unknown_newer"
  case frontmatterMissing = "frontmatter_missing"
  case frontmatterNotMapping = "frontmatter_not_mapping"
  case frontmatterTooLarge = "frontmatter_too_large"
  case frontmatterUnclosed = "frontmatter_unclosed"
  case idInvalid = "id_invalid"
  case identityConflict = "identity_conflict"
  case itemCollectionMismatch = "item_collection_mismatch"
  case itemFieldUndeclared = "item_field_undeclared"
  case itemUnitsNotAllowed = "item_units_not_allowed"
  case lineEndingsMixed = "line_endings_mixed"
  case linkAmbiguous = "link_ambiguous"
  case linkTargetWrong = "link_target_wrong"
  case linkUnresolved = "link_unresolved"
  case linkViaAlias = "link_via_alias"
  case linkViaFormerName = "link_via_former_name"
  case logFolderStale = "log_folder_stale"
  case logPathInvalid = "log_path_invalid"
  case nameConflict = "name_conflict"
  case nameInvalid = "name_invalid"
  case namePathMismatch = "name_path_mismatch"
  case parentCycle = "parent_cycle"
  case pathViaFormerName = "path_via_former_name"
  case schemaTooDeep = "schema_too_deep"
  case schemaTooLarge = "schema_too_large"
  case timeInvalid = "time_invalid"
  case typeInvalid = "type_invalid"
  case valueKindReservedForWhen = "value_kind_reserved_for_when"
  case versionMissing = "version_missing"
  case versionUnsupported = "version_unsupported"
  case yamlAmbiguousScalar = "yaml_ambiguous_scalar"
  case yamlDepthExceeded = "yaml_depth_exceeded"
  case yamlDuplicateKey = "yaml_duplicate_key"
  case yamlForbiddenFeature = "yaml_forbidden_feature"
  case yamlMultilineFlow = "yaml_multiline_flow"
  case yamlNull = "yaml_null"
  case yamlNumberForm = "yaml_number_form"
  case yamlNumberOutOfRange = "yaml_number_out_of_range"
  case yamlScalarMustQuote = "yaml_scalar_must_quote"
  case yamlSyntax = "yaml_syntax"
  case yamlTabIndent = "yaml_tab_indent"
}
