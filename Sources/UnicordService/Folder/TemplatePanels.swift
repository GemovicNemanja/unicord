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
  /// first line `tracker: <slug>` with its other lines kept as written, indented under it; a panel
  /// with `trackers` takes it as the first of them instead. Each link to another template in
  /// `trackers` or a series' `tracker` is written as the tracker `resolve` gives for it, and a
  /// panel with a link it gives none for is left out (`spec/format/template.md`, Links to other
  /// templates). With `naming`, only the panels with a link to that template are given. Every
  /// `{{param}}` is bound from `values` as in the definition, settling having left out each panel
  /// that refers to an empty param: a panel that does not bind refuses the use, or with
  /// `leavingOut` is left out.
  func panelItems(
    tracker: String, values: [String: String], naming: String? = nil, leavingOut: Bool = false,
    resolve: (String) -> String? = { _ in nil }
  ) throws(LibraryError) -> [(item: String, linked: Bool)] {
    var items: [(item: String, linked: Bool)] = []
    for panel in frontmatter["panels"]?.items ?? [] {
      do throws(LibraryError) {
        let item = try panelItem(
          panel, tracker: tracker, values: values, naming: naming, resolve: resolve)
        if let item { items.append(item) }
      } catch {
        if !leavingOut { throw error }
      }
    }
    return items
  }

  /// One panel as `panelItems` writes it, or nil when it is left out.
  private func panelItem(
    _ panel: Value, tracker: String, values: [String: String], naming: String?,
    resolve: (String) -> String?
  ) throws(LibraryError) -> (item: String, linked: Bool)? {
    let span = panel.span
    guard span.lowerBound >= 0, span.upperBound <= bytes.count else { return nil }
    var edits: [(range: Range<Int>, text: String)] = []
    var links: [String] = []
    let listed = panel.members?.first { $0.key == "trackers" }
    if let listed {
      var names = [tracker]
      for item in listed.value.items ?? [] {
        guard let link = Self.link(item) else {
          names.append(String(decoding: bytes[item.span], as: UTF8.self))
          continue
        }
        links.append(link)
        guard let name = resolve(link) else { return nil }
        names.append(name)
      }
      edits.append((valueRange(listed), " [" + names.joined(separator: ", ") + "]"))
    }
    guard let series = seriesLinks(panel, resolve: resolve) else { return nil }
    edits += series.edits
    links += series.links
    if let naming, !links.contains(naming) { return nil }
    var written = Array(bytes[span])
    for edit in edits.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
      let range =
        (edit.range.lowerBound - span.lowerBound)..<(edit.range.upperBound - span.lowerBound)
      written.replaceSubrange(range, with: Array(edit.text.utf8))
    }
    let text = try bind(String(decoding: written, as: UTF8.self), values: values)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let lead = listed == nil ? "tracker: \(tracker)" : nil
    if text.hasPrefix("{") {
      let rest = text.dropFirst().trimmingCharacters(in: .whitespaces)
      guard let lead else { return ("- " + text, !links.isEmpty) }
      return ("- {" + lead + (rest == "}" ? "}" : ", " + rest), !links.isEmpty)
    }
    // The lines after the first keep their place against the first one's column.
    let column = bytes[..<span.lowerBound].reversed().prefix { $0 != UInt8(ascii: "\n") }.count
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let rest = lines.dropFirst().map { "  " + String($0.dropFirst(min(column, Self.lead($0)))) }
    let first = lead.map { ["- " + $0, "  " + lines[0]] } ?? ["- " + lines[0]]
    return ((first + rest).joined(separator: "\n"), !links.isEmpty)
  }

  /// The template a link names, `{template: <pack>/<name>}` or `{template: <name>}`.
  static func link(_ value: Value) -> String? {
    guard value.members?.count == 1 else { return nil }
    return value["template"]?.string
  }

  /// The bytes of a member's value with the colon before it, leaving its key and what follows.
  func valueRange(_ member: Value.Member) -> Range<Int> {
    let colon = bytes[member.keySpan.upperBound...].firstIndex(of: UInt8(ascii: ":"))
    let start = (colon ?? member.keySpan.upperBound) + 1
    var end = max(start, member.value.span.upperBound)
    while end > start, [UInt8(ascii: " "), UInt8(ascii: "\n")].contains(bytes[end - 1]) {
      end -= 1
    }
    return start..<end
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
