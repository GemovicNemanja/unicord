import Foundation
import UnicordEngine
import UnicordFormat
import UnicordStore

/// A built-in template as its file holds it (`spec/format/template.md`).
struct BuiltIn {
  let pack: String
  let name: String
  let frontmatter: Value
  /// The whole file, which every span of `frontmatter` points into.
  let bytes: [UInt8]
  let text: String
  let body: String

  var id: String { "\(pack)/\(name)@\(frontmatter["version"]?.integer ?? 0)" }
  var of: String? { frontmatter["of"]?.string }

  /// Every template in the packs of `folder`, `<pack>/<name>.md`, by pack and name.
  static func all(in folder: URL?) -> [BuiltIn] {
    guard let folder else { return [] }
    let manager = FileManager.default
    let packs = ((try? manager.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    return packs.flatMap { pack -> [BuiltIn] in
      let names = (try? manager.contentsOfDirectory(atPath: folder.appending(path: pack).path))
      return (names ?? []).sorted().compactMap { file in
        guard file.hasSuffix(".md"), file != "pack.md",
          let data = manager.contents(atPath: folder.appending(path: "\(pack)/\(file)").path)
        else { return nil }
        return BuiltIn(pack: pack, file: file, bytes: Array(data))
      }
    }
  }

  init?(pack: String, file: String, bytes: [UInt8]) {
    let read = FileReader.read(bytes, file: "templates/\(file)")
    guard let node = read.frontmatter, let span = read.frontmatterSpan,
      read.diagnostics.allSatisfy({ $0.severity != .error })
    else { return nil }
    let frontmatter = Value(node)
    guard frontmatter["type"]?.string == "template", let name = frontmatter["name"]?.string
    else { return nil }
    self.frontmatter = frontmatter
    self.pack = pack
    self.name = name
    self.bytes = bytes
    text = String(decoding: bytes[span], as: UTF8.self)
    body = read.body.map { String(decoding: bytes[$0], as: UTF8.self) } ?? ""
  }

  var version: Int { frontmatter["version"]?.integer ?? 0 }

  /// The template's words for the gallery, its pack's from `pack`, the frontmatter of its
  /// `pack.md`.
  func summary(pack: Value? = nil) -> TemplateSummary {
    let tracker = frontmatter["tracker"]
    let goals = (tracker?["goals"]?.members ?? []).flatMap { $0.value.items ?? [] }
    let params = (frontmatter["params"]?.members ?? []).map { member in
      var param = TemplateSummary.Param(
        name: member.key, label: member.value["label"]?.string ?? member.key,
        defaultValue: member.value["default"].flatMap(Self.written),
        kind: member.value["kind"]?.string, unit: member.value["unit"]?.string)
      param.options = (member.value["options"]?.items ?? []).compactMap(Self.written)
      param.help = member.value["help"]?.string
      param.optional = member.value["required"]?.bool == false && param.defaultValue == nil
      // An option shows by its label, else by the text a use writes for it.
      let (labels, writes) = (member.value["labels"], member.value["writes"])
      if labels != nil || writes != nil {
        param.optionLabels =
          labels?.items?.compactMap(\.string)
          ?? param.options.map { labels?[$0]?.string ?? writes?[$0]?.string ?? $0 }
      }
      param.askIf = frontmatter.at(["ask_if", member.key])?.string
      // The period of the goal whose threshold is this value and nothing else.
      param.period =
        goals.first { goal in
          goal.members?.contains { $0.value.string == "{{\(member.key)}}" } == true
        }?["period"]?.string
      return param
    }
    var summary = TemplateSummary(
      id: id, pack: self.pack, name: frontmatter["title"]?.string ?? name,
      summary: frontmatter["summary"]?.string ?? "", params: params)
    (summary.icon, summary.color) = (frontmatter["icon"]?.string, tracker?["color"]?.string)
    (summary.packTitle, summary.packSummary) = (pack?["title"]?.string, pack?["summary"]?.string)
    summary.packIcon = pack?["icon"]?.string
    summary.panels = frontmatter["panels"]?.items?.count ?? 0
    // What one tap logs: each action's label, with its value when that is an amount; with no
    // actions, the value's presets.
    summary.presets = (tracker?["actions"]?.items ?? []).compactMap { action in
      let value = action["value"].flatMap(Self.written) ?? ""
      return action["label"]?.string.map {
        value.contains(where: \.isNumber) ? "\($0) · \(value)" : $0
      }
    }
    if summary.presets.isEmpty {
      summary.presets = (tracker?["value"]?["presets"]?.items ?? []).compactMap(\.string)
    }
    return summary
  }

  /// The template's presets, each an entry of its own after `summary`, named `<id>#<preset>`,
  /// with its words and its values in place of the defaults (`spec/format/template.md`, Presets).
  func presets(of summary: TemplateSummary) -> [TemplateSummary] {
    (frontmatter["presets"]?.members ?? []).compactMap { preset in
      guard let title = preset.value["title"]?.string else { return nil }
      var entry = summary
      entry.id = "\(summary.id)#\(preset.key)"
      entry.presetOf = summary.id
      entry.name = title
      entry.summary = preset.value["summary"]?.string ?? summary.summary
      entry.icon = preset.value["icon"]?.string ?? summary.icon
      for value in preset.value["params"]?.members ?? [] {
        guard let index = entry.params.firstIndex(where: { $0.name == value.key }) else {
          return nil
        }
        entry.params[index].defaultValue = Self.written(value.value)
      }
      return entry
    }
  }

  /// The frontmatter of a pack's `pack.md`, or nil when it has none that reads.
  static func pack(_ pack: String, in folder: URL?) -> Value? {
    guard let file = folder?.appending(path: "\(pack)/pack.md"),
      let data = FileManager.default.contents(atPath: file.path),
      let node = FileReader.read(Array(data), file: "templates/pack.md").frontmatter
    else { return nil }
    return Value(node)
  }

  static func written(_ value: Value) -> String? {
    value.number.map(Display.number) ?? value.string ?? value.bool.map { $0 ? "true" : "false" }
  }

  /// The definition under `key`, its lines unindented, with every `{{param}}` bound: a string
  /// that is one reference takes the value as a literal of its kind, a longer one its text.
  func definition(_ key: String, values: [String: String]) throws(LibraryError) -> String {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    guard
      let start = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == key + ":" })
    else { throw .validationFailed("\(id): no \(key)") }
    let block = lines[(start + 1)...].prefix { $0.isEmpty || $0.hasPrefix("  ") }
      .map { $0.dropFirst(min(2, $0.count)) }.joined(separator: "\n")
    return try bind(block, values: values)
  }

  /// `text` with every `{{param}}` bound. `raw` binds text already read from YAML, such as a
  /// label the gallery shows: each reference takes its written text as it is, never escaped.
  func bind(_ text: String, values: [String: String], raw: Bool = false) throws(LibraryError)
    -> String
  {
    var result = ""
    var rest = Substring(text)
    while let open = rest.firstRange(of: "{{") {
      guard let close = rest[open.upperBound...].firstRange(of: "}}") else { break }
      var name = String(rest[open.upperBound..<close.lowerBound])
      // A reference `holes` marked stands in a text whose `{…}` are expressions, so each brace
      // its text holds is written `{{`, which reads as a brace (`spec/format/expressions.md`).
      let hole = name.hasSuffix(Self.holeMark)
      if hole { name.removeLast(Self.holeMark.count) }
      guard let value = values[name] else { throw .validationFailed("template_param_unknown") }
      let text = hole ? written(name, value).replacing("{", with: "{{") : written(name, value)
      let before = rest[..<open.lowerBound]
      if raw {
        result += before + text
        rest = rest[close.upperBound...]
      } else if before.hasSuffix("\""), rest[close.upperBound...].hasPrefix("\"") {
        result +=
          before.dropLast() + (hole ? "\"" + Self.escaped(text) + "\"" : literal(name, value))
        rest = rest[rest.index(after: close.upperBound)...]
      } else {
        // Inside a double-quoted scalar the text is escaped, inside a single-quoted one its
        // quotes doubled; anywhere else it must read as the plain text it is, or the use is
        // refused rather than write YAML that means otherwise.
        let line = (result + before).split(separator: "\n", omittingEmptySubsequences: false).last
        switch Self.quoting(line ?? "") {
        case .double: result += before + Self.escaped(text)
        case .single: result += before + text.replacing("'", with: "''")
        case .plain:
          guard Self.plain(text) else { throw .invalidArguments(name) }
          result += before + text
        }
        rest = rest[close.upperBound...]
      }
    }
    return result + rest
  }

  /// What `markingHoles` adds to a reference's name, a suffix no param name can hold.
  static let holeMark = "|hole"

  enum Quoting { case plain, single, double }

  /// The scalar the end of `line` is inside: a double-quoted one, whose `\` escapes, a
  /// single-quoted one, whose `''` is a quote, or none. A quote opens a scalar only where one
  /// starts: after the indentation or a leading `- `, after `: `, or inside a flow collection
  /// after `[`, `{` or `,` and any spaces; one inside a plain scalar, as in `Don't`, is a
  /// character of it.
  static func quoting(_ line: Substring) -> Quoting {
    var inside = Quoting.plain
    var starts = true
    var dashStarts = false
    var depth = 0
    var previous: Character = " "
    let characters = Array(line)
    var index = 0
    while index < characters.count {
      let character = characters[index]
      switch (inside, character) {
      case (.double, "\\"): index += 1
      case (.double, "\""): inside = .plain
      case (.single, "'"):
        if index + 1 < characters.count, characters[index + 1] == "'" {
          index += 1
        } else {
          inside = .plain
        }
      case (.plain, "\""), (.plain, "'"):
        if starts { inside = character == "\"" ? .double : .single }
        starts = false
      case (.plain, " "):
        starts =
          starts || previous == ":" || (previous == "-" && dashStarts)
          || (previous == "," && depth > 0)
      case (.plain, "-"):
        dashStarts = starts
        starts = false
      case (.plain, "["), (.plain, "{"):
        if starts || depth > 0 {
          depth += 1
          starts = true
        } else {
          starts = false
        }
      case (.plain, "]"), (.plain, "}"):
        depth = max(0, depth - 1)
        starts = false
      case (.plain, ","): starts = depth > 0
      case (.plain, _): starts = false
      default: break
      }
      previous = character
      index += 1
    }
    return inside
  }

  /// Whether `text` reads as itself in a plain scalar of a flow mapping: no indicator, comment or
  /// mapping that would change it.
  static func plain(_ text: String) -> Bool {
    text.allSatisfy { $0.isLetter || $0.isNumber || " ._%/+-:".contains($0) }
      && !text.contains(": ") && !text.hasSuffix(":")
  }

  /// A param's value as a YAML literal of its kind: a number, a yes-or-no or a date bare, a list
  /// as a flow sequence of its members' literals, anything else quoted.
  func literal(_ name: String, _ value: String) -> String {
    let spec = frontmatter.at(["params", name])
    guard spec?["kind"]?.string == "list" else {
      return Self.literal(spec?["kind"]?.string, writtenText(name, value))
    }
    let kind = spec?["of"]?["kind"]?.string
    let members = TemplateParam.members(value) ?? []
    return "[" + members.map { Self.literal(kind, $0) }.joined(separator: ", ") + "]"
  }

  static func literal(_ kind: String?, _ value: String) -> String {
    let numeric = ["count", "quantity", "scale"].contains(kind ?? "") && Double(value) != nil
    let flag = ["check", "boolean"].contains(kind ?? "") && (value == "true" || value == "false")
    if numeric || flag || ((kind == "date" || kind == nil) && Day(value) != nil) { return value }
    return "\"" + escaped(value) + "\""
  }

  /// A param's value as text inside a longer string: a list's members separated by `, `.
  func written(_ name: String, _ value: String) -> String {
    guard frontmatter.at(["params", name, "kind"])?.string == "list" else {
      return writtenText(name, value)
    }
    return (TemplateParam.members(value) ?? [value]).joined(separator: ", ")
  }

  /// The text a use writes for a param's value: for a choice, the text its `writes` gives the
  /// option, else the option itself (`spec/format/template.md`, Params).
  func writtenText(_ name: String, _ value: String) -> String {
    guard frontmatter.at(["params", name, "kind"])?.string == "choice" else { return value }
    return frontmatter.at(["params", name, "writes", value])?.string ?? value
  }

  static func escaped(_ text: String) -> String {
    text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"")
  }
}
