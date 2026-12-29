import UnicordFormat
import UnicordStore

/// Where a template's use writes the panels the template brings (`PLAN.md` §5.7): nowhere, after
/// the panels of a dashboard that exists, or in a new dashboard with a title.
public enum PanelsTarget: Sendable, Equatable {
  case none
  /// The dashboard saved under this name in `dashboards/`.
  case dashboard(String)
  /// A new dashboard with this title, named after it.
  case create(title: String)
}

extension BuiltIn {
  /// The panels this settled template brings, each as one item of a block list naming `tracker`,
  /// its dash at the start of its line: a flow mapping gains `tracker` first, a block mapping a
  /// first line `tracker: <slug>` with its other lines kept as written, indented under it.
  func panelItems(tracker: String) -> [String] {
    (frontmatter["panels"]?.items ?? []).compactMap { panel in
      let span = panel.span
      guard span.lowerBound >= 0, span.upperBound <= bytes.count else { return nil }
      let text = String(decoding: bytes[span], as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if text.hasPrefix("{") {
        let rest = text.dropFirst().trimmingCharacters(in: .whitespaces)
        return "- {tracker: \(tracker)" + (rest == "}" ? "}" : ", " + rest)
      }
      // The lines after the first keep their place against the first one's column.
      let column = bytes[..<span.lowerBound].reversed().prefix { $0 != UInt8(ascii: "\n") }.count
      let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
      let rest = lines.dropFirst().map { "  " + String($0.dropFirst(min(column, Self.lead($0)))) }
      return (["- tracker: \(tracker)", "  " + lines[0]] + rest).joined(separator: "\n")
    }
  }

  /// How many spaces a line starts with.
  static func lead(_ line: String) -> Int { line.prefix { $0 == " " }.count }
}

extension FolderLibrary {
  public func useTemplate(_ id: String, params: [String: String], panels: PanelsTarget)
    async throws(LibraryError) -> String
  {
    try await use(id, params: params, panels: panels)
  }

  /// Writes `items` into the panels of the dashboard `target` names, inside the use's batch: after
  /// the last panel of an existing one, or as a new dashboard. A dashboard whose panels are not a
  /// block list, or whose file does not read, is left as it is.
  func writePanels(
    _ items: [String], to target: PanelsTarget, taken: Set<String>, with write: ManagedWrite
  ) throws(StoreError) {
    guard !items.isEmpty else { return }
    switch target {
    case .none: return
    case .create(let title):
      var name = Self.dashboardName(title)
      var number = 1
      func free(_ name: String) throws(StoreError) -> Bool {
        if taken.contains(name) { return false }
        return try write.read("dashboards/\(name).md") == nil
      }
      while try !free(name) {
        number += 1
        name = Self.dashboardName(title) + "-\(number)"
      }
      let file =
        header("dashboard", name) + "title: " + Self.quoted(title) + "\npanels:\n"
        + Self.indented(items, by: "  ") + "\n---\n"
      try write.create("dashboards/\(name).md", Array(file.utf8))
    case .dashboard(let name):
      let path = "dashboards/\(name).md"
      guard let current = try write.read(path), Self.appended(items, to: current) != nil else {
        return
      }
      try write.replace(path) { (bytes) throws(StoreError) -> [UInt8] in
        Self.appended(items, to: bytes ?? []) ?? bytes ?? []
      }
    }
  }

  /// `bytes` with `items` after its last panel, or nil when its frontmatter does not read or its
  /// panels are written another way than a block list. A dashboard without panels gains them.
  static func appended(_ items: [String], to bytes: [UInt8]) -> [UInt8]? {
    let read = FileReader.read(bytes, file: "dashboards/d.md")
    guard let node = read.frontmatter, let bounds = read.frontmatterSpan else { return nil }
    let frontmatter = Value(node)
    guard let member = frontmatter.members?.first(where: { $0.key == "panels" }) else {
      // The frontmatter's last line ends before its closing marker.
      var end = bounds.upperBound
      if end > 0, bytes[end - 1] != UInt8(ascii: "\n") { end = bytes.count }
      let text = "panels:\n" + indented(items, by: "  ") + "\n"
      return Array(bytes[..<end]) + Array(text.utf8) + Array(bytes[end...])
    }
    guard let last = member.value.items?.last else { return nil }
    let start = member.value.span.lowerBound
    guard start < bytes.count, bytes[start] != UInt8(ascii: "[") else { return nil }
    // The column of the list's dash, from the line the first item starts on.
    let first = member.value.items?.first?.span.lowerBound ?? start
    let line = bytes[..<first].reversed().prefix { $0 != UInt8(ascii: "\n") }.reversed()
    let dash = line.prefix { $0 == UInt8(ascii: " ") }.count
    let indent = String(repeating: " ", count: dash)
    // After the line the last item ends on.
    var end = last.span.upperBound
    while end < bytes.count, bytes[end] != UInt8(ascii: "\n") { end += 1 }
    let text = "\n" + indented(items, by: indent)
    return Array(bytes[..<end]) + Array(text.utf8) + Array(bytes[end...])
  }

  /// `items`, every line of each led by `indent`, one after another.
  static func indented(_ items: [String], by indent: String) -> String {
    items.flatMap { $0.split(separator: "\n").map { indent + $0 } }.joined(separator: "\n")
  }

  /// A dashboard's name from its title: its words in lowercase, joined by hyphens.
  static func dashboardName(_ title: String) -> String {
    let words = title.lowercased().split { !($0.isLetter || $0.isNumber) }
    return words.isEmpty ? "dashboard" : words.joined(separator: "-")
  }

  /// A title as a double-quoted YAML scalar.
  static func quoted(_ text: String) -> String {
    "\"" + text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
  }
}
