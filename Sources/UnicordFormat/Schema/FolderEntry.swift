/// One file of a data folder as stage 7 reads it: its frontmatter as written, the units stage 4
/// left out of it, and what stage 7 reports and leaves out. Every pointer is a path in the file as
/// written, so a unit left out never shifts another's pointer.
struct FolderEntry: Sendable {
  /// The path relative to the data folder.
  let path: String
  /// The type stage 4 accepted.
  let type: String?
  /// The frontmatter as written; nil when stage 4 left the file out or read it read-only.
  let written: Value?
  /// Every unit left out, by its pointer.
  var removed: Set<[String]>
  /// What stage 7 found.
  var findings: [Finding] = []
  /// Whether stage 7 left the whole file out.
  var leftOut = false

  init(path: String, type: String?, written: Value?, removed: Set<[String]> = []) {
    self.path = path
    self.type = type
    self.written = written
    self.removed = removed
  }

  /// Whether the file takes part in the checks still to run.
  var kept: Bool { written != nil && !leftOut }

  /// The file name without its folder and its `.md`.
  var basename: String {
    let last = path.split(separator: "/").last.map(String.init) ?? path
    return last.hasSuffix(".md") ? String(last.dropLast(3)) : last
  }

  /// The names of the folders above the file.
  var folders: [String] { path.split(separator: "/").dropLast().map(String.init) }

  /// The value at a pointer, nil when it is absent or left out.
  func at(_ pointer: [String]) -> Value? {
    guard !isRemoved(pointer) else { return nil }
    return written?.at(pointer)
  }

  func isRemoved(_ pointer: [String]) -> Bool {
    removed.contains { pointer.starts(with: $0) }
  }

  /// The members of the mapping at a pointer that are not left out.
  func members(at pointer: [String]) -> [Value.Member] {
    (at(pointer)?.members ?? []).filter { !isRemoved(pointer + [$0.key]) }
  }

  /// The items of the sequence at a pointer that are not left out, each with its index as written.
  func items(at pointer: [String]) -> [(index: Int, value: Value)] {
    (at(pointer)?.items ?? []).enumerated().filter { !isRemoved(pointer + [String($0.offset)]) }
      .map { ($0.offset, $0.element) }
  }

  var name: String? { at(["name"])?.string }

  /// The former names not left out, each with its pointer.
  var formerNames: [(pointer: [String], name: String)] {
    items(at: ["former_names"]).compactMap { item in
      item.value.string.map { (["former_names", String(item.index)], $0) }
    }
  }

  var aliases: [String] { items(at: ["aliases"]).compactMap(\.value.string) }

  /// Reports a finding at a pointer, located at the value there, and leaves out `unit` if given.
  mutating func report(
    _ code: DiagnosticCode, _ pointer: [String], fix: Fix? = nil, leavingOut unit: [String]? = nil
  ) {
    let span = written?.at(pointer)?.span ?? written?.span ?? 0..<0
    findings.append(Finding(code: code, pointer: pointer, span: span, fix: fix))
    if let unit { removed.insert(unit) }
  }

  /// Reports a finding that leaves out the file.
  mutating func leave(_ code: DiagnosticCode, _ pointer: [String]) {
    report(code, pointer)
    leftOut = true
  }

  /// The frontmatter without what stage 4 and stage 7 left out; nil when the file is left out.
  var result: Value? { leftOut ? nil : written?.removing(removed) }
}

/// Whether two names are the same, compared character for character as the bytes write them, never
/// by canonical equivalence (`spec/format/identity.md`, References).
func sameName(_ one: String, _ other: String) -> Bool {
  one.utf8.elementsEqual(other.utf8)
}
