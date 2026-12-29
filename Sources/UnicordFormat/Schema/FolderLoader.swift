/// Reads a whole data folder through stage 7: every file the layout parses through stage 4, the
/// registry's option sets given to every definition, then the checks across files.
public enum FolderLoader {
  /// The roles whose files are parsed, or refused with a code (`spec/format/layout.md`, Roles).
  static let parsedRoles: Set = [
    "registry", "tracker", "log", "collection", "item", "template", "dashboard", "device",
    "refused",
  ]

  /// Loads every file of `files`, each path relative to the data folder mapped to its bytes. A
  /// file the layout does not parse is not loaded. The files come back in the byte order of their
  /// paths.
  public static func load(_ files: [String: [UInt8]]) -> LoadedFolder {
    let paths = files.keys.filter { parsedRoles.contains(FolderLayout.classify($0).role) }
      .sorted { Array($0.utf8).lexicographicallyPrecedes(Array($1.utf8)) }
    var registrySets: [String: [String]] = [:]
    if let bytes = files["registry.md"] {
      let registry = FileLoader.bind(bytes, file: "registry.md").entry
      for set in registry.members(at: ["option_sets"]) {
        registrySets[set.key] = set.value.items?.compactMap(\.string) ?? []
      }
    }
    var loaded: [LoadedFile] = []
    var entries: [FolderEntry] = []
    for path in paths {
      let bound = FileLoader.bind(files[path] ?? [], file: path, registrySets: registrySets)
      loaded.append(bound.loaded)
      entries.append(bound.entry)
    }
    let checked = CrossFile.check(entries)
    let results = zip(loaded, checked).map { file, entry in
      file.adding(entry, bytes: files[file.path] ?? [])
    }
    return LoadedFolder(files: results)
  }
}

/// A data folder read through stage 7.
public struct LoadedFolder: Sendable {
  /// Every file the layout parses, in the byte order of their paths.
  public let files: [LoadedFile]

  /// The file at a path relative to the data folder.
  public subscript(path: String) -> LoadedFile? { files.first { $0.path == path } }
}

extension LoadedFile {
  /// The file with what stage 7 found and left out of it.
  func adding(_ entry: FolderEntry, bytes: [UInt8]) -> LoadedFile {
    guard !entry.findings.isEmpty || entry.leftOut || !entry.removed.isEmpty else { return self }
    let source = SourceFile(bytes, file: path)
    let firstLine = FrontmatterSplit.line(bytes, at: 0).content
    let found = SchemaBind.unique(entry.findings).map { finding in
      let whole = CrossFile.wholeFile.contains(finding.code)
      return source.diagnostic(
        finding.code, span: whole ? firstLine : finding.span,
        fix: finding.fix.map { Self.unquoted($0, bytes) },
        pointer: whole ? nil : pointerText(finding.pointer))
    }
    let status: Status = status == .kept && entry.result == nil ? .leftOut : status
    return LoadedFile(
      path: path, read: read, diagnostics: diagnostics + found, status: status, type: type,
      frontmatter: status == .kept ? entry.result : nil)
  }

  /// A fix whose edits replace a quoted scalar's text inside its quotes, so the file keeps its
  /// quoting.
  static func unquoted(_ fix: Fix, _ bytes: [UInt8]) -> Fix {
    let edits = fix.edits.map { edit -> Fix.Edit in
      let span = edit.span
      guard span.count >= 2, span.upperBound <= bytes.count,
        let first = bytes[safe: span.lowerBound],
        first == UInt8(ascii: "\"") || first == UInt8(ascii: "'"),
        bytes[span.upperBound - 1] == first
      else { return edit }
      return Fix.Edit(span: span.lowerBound + 1..<span.upperBound - 1, text: edit.text)
    }
    return Fix(safety: fix.safety, edits: edits)
  }
}

extension Array {
  fileprivate subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
