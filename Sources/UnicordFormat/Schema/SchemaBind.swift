/// Stage 4, the schema bind (`PLAN.md` §3.11): a file's path classified by the layout, its header
/// checked, then its own keys bound to its type's schema and the rules the schema cannot state, each
/// problem leaving out the smallest unit that holds it (`spec/format/conventions.md`;
/// `spec/format/tracker.md`, Keys).
enum SchemaBind {
  /// The schema each type's frontmatter is bound to. A log's frontmatter is bound with its body.
  static let schemas: [String: String] = [
    "tracker": "tracker.schema.json", "collection": "collection.schema.json",
    "library": "item.schema.json", "registry": "registry.schema.json",
    "template": "template.schema.json", "dashboard": "dashboard.schema.json",
    "device": "device.schema.json",
  ]

  /// The codes that leave out exactly what their pointer names: a key a newer version wrote or a
  /// typo of one, an item past a limit, children nested too deep, and a former name that is not a
  /// name. Every other error leaves out the smallest unit holding its pointer.
  static let leavesOutItsPointer: Set<DiagnosticCode> = [
    .fieldUnknown, .fieldUnknownNewer, .fieldReservedNewer, .schemaTooLarge, .schemaTooDeep,
    .nameInvalid,
  ]

  /// Binds a file's own keys, those the header checks do not own, to its type: what is reported,
  /// and the value with every unit a problem leaves out removed; nil when nothing is left.
  ///
  /// Every pass reads the frontmatter as written, so limits count in the order the file writes
  /// things and every pointer is the path in the file (`spec/format/tracker.md`, Keys). A finding
  /// inside a unit an earlier pass already left out is not reported again, and the units are
  /// removed once, at the end.
  static func ownKeys(
    _ frontmatter: Value, type: String, registrySets: [String: [String]] = [:]
  ) -> (findings: [Finding], kept: Value?, removed: Set<[String]>) {
    guard let schema = schemas[type] else { return ([], frontmatter, []) }
    let definition = type == "tracker" || type == "collection"
    var findings: [Finding] = []
    var removed: Set<[String]> = []
    func apply(_ more: [Finding]) {
      let fresh = more.filter { finding in !removed.contains { finding.pointer.starts(with: $0) } }
      findings += fresh
      removed.formUnion(units(fresh, type: type))
    }
    if definition { apply(Definition.tooDeep(frontmatter)) }
    let walk = SchemaWalk(headerKeys: Header.ownedKeys(of: type))
    apply(walk.check(frontmatter, SchemaPlace(document: schema, tokens: [])))
    // The option sets a field takes are those the walk kept.
    let sets = frontmatter.removing(removed) ?? frontmatter
    if definition || type == "registry" {
      var limits = Definition(sets, registrySets: registrySets)
      limits.limits(frontmatter)
      apply(limits.found)
    }
    if definition {
      var rules = Definition(sets, registrySets: registrySets)
      rules.level(frontmatter, [], entry: type == "tracker", collection: type == "collection")
      if type == "tracker" { rules.trackerKeys(frontmatter) }
      apply(rules.found)
    }
    if type == "template" { apply(writesFindings(frontmatter)) }
    // Each example reads as a line of the new tracker's log; what it reports stays at the member.
    if type == "template" { findings += EntryLine.exampleFindings(frontmatter) }
    return (unique(findings), frontmatter.removing(removed), removed)
  }

  /// Where a template's `writes` is out of place: on a param that is not a choice with listed
  /// options, on a list's `of`, or naming a word its options do not list
  /// (`spec/format/template.md`, Params).
  static func writesFindings(_ template: Value) -> [Finding] {
    (template["params"]?.members ?? []).flatMap { param -> [Finding] in
      let spec = param.value
      let options = spec["kind"]?.string == "choice" ? spec["options"]?.items : nil
      var wrong = spec.at(["of", "writes"]).map { [(["of", "writes"], $0.span)] } ?? []
      if let writes = spec["writes"], options == nil { wrong.append((["writes"], writes.span)) }
      for word in spec["writes"]?.members ?? []
      where options?.contains(where: { $0.string == word.key }) == false {
        wrong.append((["writes", word.key], word.span))
      }
      return wrong.map { Finding(code: .fieldType, pointer: ["params", param.key] + $0, span: $1) }
    }
  }

  /// The value without what the findings leave out.
  static func leavingOut(_ findings: [Finding], of value: Value, type: String) -> Value? {
    value.removing(units(findings, type: type))
  }

  /// What the findings leave out: exactly its pointer for some codes, the smallest unit holding
  /// it for every other error, and nothing for a warning.
  static func units(_ findings: [Finding], type: String) -> Set<[String]> {
    var removed: Set<[String]> = []
    for finding in findings {
      if leavesOutItsPointer.contains(finding.code) {
        removed.insert(finding.pointer)
      } else if DiagnosticRegistry.entry(finding.code).severity == .error {
        removed.insert(smallestUnit(finding.pointer, type: type))
      }
    }
    return removed
  }

  /// The smallest unit holding a pointer: the key at the top level; in a definition the field
  /// inside `fields`, the child inside `children` and the rule inside a child's `rules` at every
  /// level, the goal inside `goals` and the version inside a goal, the version inside `schedule`,
  /// and the item inside `actions`, `rules`, `alerts` and `records`; in the registry the one unit,
  /// set or define; in a dashboard the panel (`spec/format/tracker.md`, Keys;
  /// `spec/format/registry.md`, Keys; `spec/format/dashboard.md`, Keys).
  static func smallestUnit(_ pointer: [String], type: String) -> [String] {
    guard let first = pointer.first else { return [] }
    var unit = [first]
    switch type {
    case "tracker", "collection":
      if ["schedule", "actions", "rules", "alerts", "records"].contains(first), pointer.count > 1 {
        unit = Array(pointer.prefix(2))
      }
      if first == "goals", pointer.count > 1 { unit = Array(pointer.prefix(3)) }
      var start = 0
      while start + 1 < pointer.count {
        let key = pointer[start]
        guard key == "fields" || key == "children" || (key == "rules" && start > 0) else { break }
        unit = Array(pointer.prefix(start + 2))
        guard key == "children" else { break }
        start += 2
      }
    case "registry" where ["units", "option_sets", "define"].contains(first) && pointer.count > 1:
      unit = Array(pointer.prefix(2))
    case "dashboard" where first == "panels" && pointer.count > 1:
      unit = Array(pointer.prefix(2))
    default: break
    }
    return unit
  }

  /// Findings in the order found, each once.
  static func unique(_ findings: [Finding]) -> [Finding] {
    var seen: Set<Finding> = []
    return findings.filter { seen.insert($0).inserted }
  }
}

/// Reads a data file through stage 4: its bytes, frontmatter and YAML, then the schema bind.
public enum FileLoader {
  /// Loads `bytes`, the whole file at `file`, a path relative to the data folder. `registrySets`
  /// are the option sets of the folder's `registry.md`, which a definition's `options: $<name>`
  /// takes after its own.
  public static func load(
    _ bytes: [UInt8], file: String, registrySets: [String: [String]] = [:]
  ) -> LoadedFile {
    bind(bytes, file: file, registrySets: registrySets).loaded
  }

  /// A file through stage 4, with its frontmatter as written and the units left out of it, which
  /// stage 7 reads.
  static func bind(
    _ bytes: [UInt8], file: String, registrySets: [String: [String]] = [:]
  ) -> (loaded: LoadedFile, entry: FolderEntry) {
    let read = FileReader.read(bytes, file: file)
    let source = SourceFile(bytes, file: file)
    let layout = FolderLayout.classify(file)
    func leftOut(_ diagnostics: [Diagnostic]) -> (loaded: LoadedFile, entry: FolderEntry) {
      let loaded = LoadedFile(path: file, read: read, diagnostics: diagnostics, status: .leftOut)
      return (loaded, FolderEntry(path: file, type: nil, written: nil))
    }
    if layout.role == "refused", let code = layout.code.flatMap(DiagnosticCode.init(rawValue:)) {
      let firstLine = FrontmatterSplit.line(bytes, at: 0).content
      return leftOut(read.diagnostics + [source.diagnostic(code, span: firstLine)])
    }
    let readFailed = read.diagnostics.contains { $0.severity == .error }
    guard let node = read.frontmatter, let span = read.frontmatterSpan, !readFailed else {
      return leftOut(read.diagnostics)
    }
    let frontmatter = Value(node)
    let bound = SchemaBind.file(frontmatter, span: span, path: file, registrySets: registrySets)
    let diagnostics = bound.findings.map {
      source.diagnostic($0.code, span: $0.span, fix: $0.fix, pointer: pointerText($0.pointer))
    }
    let loaded = LoadedFile(
      path: file, read: read, diagnostics: read.diagnostics + diagnostics, status: bound.status,
      type: bound.type, frontmatter: bound.kept)
    let entry = FolderEntry(
      path: file, type: bound.type, written: bound.status == .kept ? frontmatter : nil,
      removed: bound.removed)
    return (loaded, entry)
  }
}

extension SchemaBind {
  /// What stage 4 makes of a file's frontmatter, `span` its bytes: the header checked, then its
  /// own keys bound. `removed` holds every unit left out, as pointers into the frontmatter as
  /// written, which `kept` is without them.
  static func file(
    _ frontmatter: Value, span: Range<Int>, path: String, registrySets: [String: [String]] = [:]
  ) -> Bound {
    let header = Header.check(frontmatter, span: span, path: path)
    var bound = Bound(findings: header.findings, status: header.status, type: header.type)
    guard header.status == .kept, let type = header.type else { return bound }
    let headerUnits = units(header.findings, type: type)
    let own = frontmatter.removing(headerUnits).map {
      ownKeys($0, type: type, registrySets: registrySets)
    }
    bound.findings = unique(header.findings + (own?.findings ?? []))
    bound.kept = own?.kept
    bound.removed = headerUnits.union(own?.removed ?? [])
    if bound.kept == nil { bound.status = .leftOut }
    return bound
  }

  /// A frontmatter through stage 4.
  struct Bound {
    var findings: [Finding]
    var status: LoadedFile.Status
    var type: String?
    var kept: Value?
    var removed: Set<[String]> = []
  }
}

/// A data file read through stage 4.
public struct LoadedFile: Sendable {
  /// What a reader does with the file.
  public enum Status: Sendable, Hashable {
    /// It is read, without the units its problems leave out.
    case kept
    /// It is left out, and listed with its diagnostics.
    case leftOut
    /// Its format version is one this reader does not support: shown read-only, never written
    /// and never interpreted (`spec/format/versioning.md`).
    case readOnly
  }

  /// The path relative to the data folder.
  public let path: String
  /// Stages 1 to 3.
  public let read: FileRead
  /// Every problem the stages found: those of the read, then the schema bind's.
  public let diagnostics: [Diagnostic]
  public let status: Status
  /// The type the file names, once the header accepts it.
  public let type: String?
  /// The frontmatter without the units its problems leave out.
  public let frontmatter: Value?

  init(
    path: String, read: FileRead, diagnostics: [Diagnostic], status: Status, type: String? = nil,
    frontmatter: Value? = nil
  ) {
    self.path = path
    self.read = read
    self.diagnostics = diagnostics
    self.status = status
    self.type = type
    self.frontmatter = frontmatter
  }
}
