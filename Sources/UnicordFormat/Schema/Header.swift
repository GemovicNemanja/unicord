/// The header checks every file's frontmatter passes before its type's own schema
/// (`spec/format/conventions.md`, Frontmatter and The header; `spec/format/identity.md`).
enum Header {
  typealias Status = LoadedFile.Status

  struct Outcome {
    var findings: [Finding] = []
    var status = Status.kept
    /// The type the file names, once it is one the path takes.
    var type: String?
  }

  static let header = SchemaPlace(document: "header.schema.json", tokens: [])
  /// The types a `type` may name.
  static let types = Set(
    (SpecDocuments.schema(at: header.appending("$defs", "type"))?["enum"]?.array ?? [])
      .compactMap(\.string))
  /// The types whose files carry an identity.
  static let identityTypes: Set = ["tracker", "collection", "library", "dashboard", "template"]
  /// The keys every file may carry, which the header checks own.
  static let sharedKeys = ["aliases", "cssclasses", "tags", "metadata"]
  static let identityKeys = ["id", "name", "former_names"]

  /// The keys of a type's frontmatter that the header checks own.
  static func ownedKeys(of type: String) -> Set<String> {
    Set(["unicord", "type"] + sharedKeys + (identityTypes.contains(type) ? identityKeys : []))
  }

  /// Checks a frontmatter read at `path`, its bytes spanning `span`.
  static func check(_ frontmatter: Value, span: Range<Int>, path: String) -> Outcome {
    var outcome = Outcome()
    func stop(_ code: DiagnosticCode, _ pointer: [String], _ at: Range<Int>, _ status: Status)
      -> Outcome
    {
      outcome.findings.append(Finding(code: code, pointer: pointer, span: at))
      outcome.status = status
      return outcome
    }
    guard frontmatter.members != nil else {
      return stop(.frontmatterNotMapping, [], span, .leftOut)
    }
    guard let version = frontmatter["unicord"] else {
      return stop(.versionMissing, [], frontmatter.span, .leftOut)
    }
    guard version.kind == .integer(1) else {
      return stop(.versionUnsupported, ["unicord"], version.span, .readOnly)
    }
    guard let written = frontmatter["type"] else {
      return stop(.typeInvalid, [], frontmatter.span, .leftOut)
    }
    let expected = FolderLayout.classify(path).type
    guard let type = written.string, types.contains(type), type != "pack",
      expected.map({ $0 == type }) ?? true
    else { return stop(.typeInvalid, ["type"], written.span, .leftOut) }
    outcome.type = type
    for key in sharedKeys {
      guard let value = frontmatter[key] else { continue }
      let walk = SchemaWalk().check(value, header.appending("properties", key), [key])
      if !walk.isEmpty { outcome.findings.append(Finding(.fieldType, value, [key])) }
    }
    if identityTypes.contains(type) { outcome.findings += identity(frontmatter, &outcome.status) }
    return outcome
  }

  /// The identity members, checked together so every one that is wrong is reported.
  private static func identity(_ frontmatter: Value, _ status: inout Status) -> [Finding] {
    let definitions = header.appending("$defs")
    var found: [Finding] = []
    for (key, code) in [("id", DiagnosticCode.idInvalid), ("name", .nameInvalid)] {
      guard let value = frontmatter[key] else {
        found.append(Finding(code: code, pointer: [], span: frontmatter.span))
        continue
      }
      let shape = key == "id" ? "id" : "slug"
      if !conforms(value, definitions.appending(shape)) {
        found.append(Finding(code, value, [key]))
      }
    }
    if !found.isEmpty { status = .leftOut }
    guard let former = frontmatter["former_names"] else { return found }
    guard let names = former.items else {
      return found + [Finding(.fieldType, former, ["former_names"])]
    }
    for (index, name) in names.enumerated() where !conforms(name, definitions.appending("slug")) {
      found.append(Finding(.nameInvalid, name, ["former_names", String(index)]))
    }
    return found
  }

  /// Whether a value matches a header shape and, for a slug, is not one that is never a name.
  static func conforms(_ value: Value, _ place: SchemaPlace) -> Bool {
    SchemaWalk().check(value, place).isEmpty
      && !(place.tokens.last == "slug" && ReservedNames.neverSlugs.contains(value.string ?? ""))
  }
}
