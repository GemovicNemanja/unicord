import Foundation

/// The folder layout, `spec/format/layout.json`, compiled into the module: the role every path of a
/// data folder takes (`spec/format/layout.md`).
enum FolderLayout {
  /// What a path is.
  struct Entry: Sendable, Hashable {
    /// The role of the first pattern the path matches; `ignored` when none does.
    let role: String
    /// The `type` a parsed file must name.
    let type: String?
    /// The code a refused path reports.
    let code: String?
  }

  private struct Pattern: Sendable {
    let segments: [Segment]
    let entry: Entry
  }

  private enum Segment: Sendable {
    /// `**`: any number of whole names, none included.
    case any
    /// One name, matched in full.
    case name(NSRegularExpression)
  }

  private static let patterns: [Pattern] = {
    let layout = SpecDocuments.documents["layout.json"]
    var placeholders: [String: String] = [:]
    for (name, value) in layout?["placeholders"]?.object ?? [:] {
      placeholders[name] = value.string
    }
    return (layout?["paths"]?.array ?? []).compactMap { path in
      guard let text = path["pattern"]?.string, let role = path["role"]?.string else { return nil }
      let segments = text.split(separator: "/").map { segment -> Segment? in
        segment == "**"
          ? .any : SpecDocuments.regex(expression(String(segment), placeholders)).map(Segment.name)
      }
      guard segments.allSatisfy({ $0 != nil }) else { return nil }
      let entry = Entry(role: role, type: path["type"]?.string, code: path["code"]?.string)
      return Pattern(segments: segments.compactMap { $0 }, entry: entry)
    }
  }()

  /// The entry of a path relative to the data folder, with `/` between names.
  static func classify(_ path: String) -> Entry {
    let names = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
    for pattern in patterns where matches(pattern.segments[...], names[...]) {
      return pattern.entry
    }
    return Entry(role: "ignored", type: nil, code: nil)
  }

  private static func matches(_ segments: ArraySlice<Segment>, _ names: ArraySlice<String>) -> Bool
  {
    guard let segment = segments.first else { return names.isEmpty }
    switch segment {
    case .any:
      return names.indices.contains { matches(segments.dropFirst(), names[$0...]) }
        || matches(segments.dropFirst(), names[names.endIndex...])
    case .name(let regex):
      guard let name = names.first, regex.matchesWhole(name) else { return false }
      return matches(segments.dropFirst(), names.dropFirst())
    }
  }

  /// One segment as a regular expression: literal characters, `*` for one or more characters other
  /// than `/`, and each `<name>` as its placeholder's expression.
  private static func expression(_ segment: String, _ placeholders: [String: String]) -> String {
    var expression = ""
    var rest = Substring(segment)
    while let character = rest.first {
      if character == "<", let close = rest.firstIndex(of: ">"),
        let placeholder = placeholders[String(rest[rest.index(after: rest.startIndex)..<close])]
      {
        expression += "(?:\(placeholder))"
        rest = rest[rest.index(after: close)...]
        continue
      }
      if character == "*" {
        expression += "[^/]+"
      } else if character.isLetter || character.isNumber {
        expression.append(character)
      } else {
        expression += "\\" + String(character)
      }
      rest = rest.dropFirst()
    }
    return expression
  }
}
