import Foundation
import UnicordFormat

/// The hue family a new tracker takes (`PLAN.md` §9.1, Ten hue families): one no tracker on its
/// dashboard uses, else the template's own; green and lime are kept apart while there is a choice.
enum FreeHue {
  /// The family a new tracker takes beside trackers whose colours are `used`: the template's own
  /// family `own` when it is free, else the first free one in `HueFamily`'s order. A free green
  /// is passed over while lime is used and another family is free, and the reverse. With every
  /// family used, `own`. A retired name reads as its family; a word the format does not know, as
  /// none.
  static func chosen(own: String?, used: [String?]) -> HueFamily? {
    let taken = Set(used.compactMap { $0.flatMap(HueFamily.of) })
    let free = HueFamily.allCases.filter { !taken.contains($0) }
    let apart = free.filter { hue in
      !(hue == .green && taken.contains(.lime)) && !(hue == .lime && taken.contains(.green))
    }
    let choice = apart.isEmpty ? free : apart
    let own = own.flatMap(HueFamily.of)
    if let own, choice.contains(own) { return own }
    return choice.first ?? own
  }

  /// The colour a definition's top-level `color` line writes, without quotes.
  static func written(in definition: String) -> String? {
    guard
      let line = definition.split(separator: "\n").first(where: { $0.hasPrefix("color:") })
    else { return nil }
    return line.dropFirst("color:".count).trimmingCharacters(in: .whitespaces)
      .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
  }

  /// A definition with its top-level `color` written as `hue`: the line replaced when it has
  /// one, else a line added after its `icon`, else after its `title`, else first.
  static func recoloured(_ definition: String, to hue: HueFamily) -> String {
    var lines = definition.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let line = "color: " + hue.rawValue
    if let index = lines.firstIndex(where: { $0.hasPrefix("color:") }) {
      lines[index] = line
    } else if let index = lines.firstIndex(where: { $0.hasPrefix("icon:") })
      ?? lines.firstIndex(where: { $0.hasPrefix("title:") })
    {
      lines.insert(line, at: index + 1)
    } else {
      lines.insert(line, at: 0)
    }
    return lines.joined(separator: "\n")
  }

  /// Every tracker a dashboard's panels name: each panel's `tracker`, its `trackers` and its
  /// series' `tracker`.
  static func trackers(in panels: [Value]) -> [String] {
    panels.flatMap { panel in
      [panel["tracker"]?.string].compactMap { $0 }
        + (panel["trackers"]?.items ?? []).compactMap(\.string)
        + (panel["series"]?.items ?? []).compactMap { $0["tracker"]?.string }
    }
  }
}

extension FolderLibrary {
  /// The colour of every tracker the new one joins, among `files`, the data folder's
  /// definitions: on a dashboard, the trackers its panels name with the panels the use writes,
  /// `items`; with no dashboard, every tracker that is not archived.
  func huesBeside(
    _ target: PanelsTarget, writing items: [String], in files: [String: [UInt8]]
  ) -> [String?] {
    var trackers: [String: Value] = [:]
    for (path, bytes) in files {
      let parts = path.split(separator: "/")
      let at = parts.first == "local.nosync" ? 1 : 0
      guard parts.count == at + 2, parts[at] == "trackers",
        let node = FileReader.read(bytes, file: path).frontmatter,
        let name = Value(node)["name"]?.string
      else { continue }
      trackers[name] = Value(node)
    }
    func panels(_ bytes: [UInt8], _ path: String) -> [Value] {
      FileReader.read(bytes, file: path).frontmatter.map { Value($0)["panels"]?.items ?? [] } ?? []
    }
    let written = panels(
      Array(("---\npanels:\n" + Self.indented(items, by: "  ") + "\n---\n").utf8),
      "dashboards/new.md")
    let names: [String]
    switch target {
    case .none:
      return trackers.values.filter { tracker in
        tracker["archived"]?.bool != true && tracker["archived"]?.string == nil
      }.map { $0["color"]?.string }
    case .create:
      names = FreeHue.trackers(in: written)
    case .dashboard(let name):
      let path = "dashboards/\(name).md"
      names = FreeHue.trackers(in: (files[path].map { panels($0, path) } ?? []) + written)
    }
    return Set(names).compactMap { trackers[$0] }.map { $0["color"]?.string }
  }
}
