import Foundation
import UnicordEngine
import UnicordFormat
import UnicordStore

/// One entry of a template's `registry`: the key it sits under, its name, and its text as the
/// template writes it, unindented (`spec/format/registry.md`, Writers).
struct RegistryEntry: Equatable {
  let key: String
  let name: String
  let text: String
}

extension BuiltIn {
  /// The registry keys a use merges, in the order a new registry writes them.
  static let registryKeys = ["units", "convert", "option_sets", "define"]

  /// A reference with a version, or `<pack>/<name>` alone for the newest version of it.
  static func resolve(_ reference: String, among all: [BuiltIn]) -> BuiltIn? {
    if let exact = all.first(where: { $0.id == reference }) { return exact }
    guard !reference.contains("@") else { return nil }
    return all.filter { "\($0.pack)/\($0.name)" == reference }.max { $0.version < $1.version }
  }

  /// A member as the template writes it, from its key to the end of its value, with the
  /// indentation of its continuation lines taken relative to its key.
  func written(_ member: Value.Member) -> String {
    let start = member.keySpan.lowerBound
    let end = max(member.value.span.upperBound, member.keySpan.upperBound)
    let lineStart = bytes[..<start].lastIndex(of: UInt8(ascii: "\n")).map { $0 + 1 } ?? 0
    let column = start - lineStart
    let text = String(decoding: bytes[start..<end], as: UTF8.self)
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    return lines.enumerated().map { index, line in
      index == 0
        ? String(line) : String(line.dropFirst(min(column, line.prefix { $0 == " " }.count)))
    }.joined(separator: "\n")
  }

  /// The `registry` entries this template writes, each bound with `values`.
  func registry(values: [String: String]) throws(LibraryError) -> [RegistryEntry] {
    var entries: [RegistryEntry] = []
    for key in Self.registryKeys {
      for member in frontmatter.at(["registry", key])?.members ?? [] {
        entries.append(
          RegistryEntry(key: key, name: member.key, text: try bind(written(member), values: values))
        )
      }
    }
    return entries
  }

  /// The items of a collection template: each one's name and its lines after the name, bound.
  func items(values: [String: String]) throws(LibraryError) -> [(name: String, lines: String)] {
    var items: [(name: String, lines: String)] = []
    for item in frontmatter["items"]?.items ?? [] {
      guard let members = item.members, let name = item["name"]?.string else { continue }
      var lines = ""
      for member in members where member.key != "name" {
        lines += try bind(written(member), values: values) + "\n"
      }
      items.append((name, lines))
    }
    return items
  }

  /// A definition's top-level `title` with ` 2`, ` 3` and so on added when a tracker already has
  /// it, the first number that makes it new (`spec/format/template.md`, Using a template).
  static func retitled(_ definition: String, taking titles: Set<String>) -> String {
    var lines = definition.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    guard let index = lines.firstIndex(where: { $0.hasPrefix("title: ") }) else {
      return definition
    }
    var value = String(lines[index].dropFirst("title: ".count))
    while value.last == " " { value.removeLast() }
    let quoted = value.count >= 2 && value.first == value.last && "\"'".contains(value.first ?? " ")
    let title = quoted ? String(value.dropFirst().dropLast()) : value
    guard titles.contains(title) else { return definition }
    var number = 2
    while titles.contains("\(title) \(number)") { number += 1 }
    if quoted {
      value.insert(contentsOf: " \(number)", at: value.index(before: value.endIndex))
    } else {
      value += " \(number)"
    }
    lines[index] = "title: " + value
    return lines.joined(separator: "\n")
  }

  /// `registry.md` with every entry it lacks added and every other byte kept, or nil when
  /// nothing is added. An entry whose name the registry holds is kept as the registry has it. A
  /// registry whose frontmatter does not read is left alone.
  static func merged(_ given: [RegistryEntry], into current: [UInt8]?) -> [UInt8]? {
    var entries: [RegistryEntry] = []
    for entry in given
    where !entries.contains(where: { $0.key == entry.key && $0.name == entry.name }) {
      entries.append(entry)
    }
    guard !entries.isEmpty else { return nil }
    var keys: [String] = []
    for entry in entries where !keys.contains(entry.key) { keys.append(entry.key) }
    func block(_ key: String, _ list: [RegistryEntry], indent: String) -> String {
      list.map { entry in
        entry.text.split(separator: "\n", omittingEmptySubsequences: false)
          .map { indent + $0 }.joined(separator: "\n") + "\n"
      }.joined()
    }
    guard let current else {
      var text = "---\nunicord: 1\ntype: registry\n"
      for key in keys {
        text += key + ":\n" + block(key, entries.filter { $0.key == key }, indent: "  ")
      }
      return Array((text + "---\n").utf8)
    }
    let read = FileReader.read(current, file: "registry.md")
    guard let node = read.frontmatter, let span = read.frontmatterSpan else { return nil }
    let frontmatter = Value(node)
    guard frontmatter.members != nil || frontmatter.kind == .null else { return nil }
    var insertions: [(offset: Int, text: String)] = []
    var appended = ""
    for key in keys {
      let existing = frontmatter[key]
      let names = Set(existing?.members?.map(\.key) ?? [])
      let missing = entries.filter { $0.key == key && !names.contains($0.name) }
      guard !missing.isEmpty else { continue }
      guard let existing else {
        appended += key + ":\n" + block(key, missing, indent: "  ")
        continue
      }
      guard let members = existing.members else { continue }
      if current[existing.span.lowerBound] == UInt8(ascii: "{") {
        let close = existing.span.upperBound - 1
        let inline = missing.map(\.text)
        guard current[close] == UInt8(ascii: "}"),
          !current[existing.span].contains(UInt8(ascii: "\n")),
          !inline.contains(where: { $0.contains("\n") })
        else { continue }
        insertions.append((close, (members.isEmpty ? "" : ", ") + inline.joined(separator: ", ")))
      } else {
        let first = members.first?.keySpan.lowerBound ?? existing.span.lowerBound
        let lineStart = current[..<first].lastIndex(of: UInt8(ascii: "\n")).map { $0 + 1 } ?? 0
        let indent = String(repeating: " ", count: first - lineStart)
        let last = existing.span.upperBound - 1
        let end =
          current[last...].firstIndex(of: UInt8(ascii: "\n")).map { $0 + 1 } ?? span.upperBound
        insertions.append((end, block(key, missing, indent: indent)))
      }
    }
    if !appended.isEmpty {
      let ends = span.isEmpty || current[span.upperBound - 1] == UInt8(ascii: "\n")
      insertions.append((span.upperBound, (ends ? "" : "\n") + appended))
    }
    guard !insertions.isEmpty else { return nil }
    var bytes = current
    for insertion in insertions.enumerated().sorted(by: {
      $0.element.offset != $1.element.offset
        ? $0.element.offset > $1.element.offset : $0.offset > $1.offset
    }) {
      bytes.insert(contentsOf: Array(insertion.element.text.utf8), at: insertion.element.offset)
    }
    return bytes
  }
}

extension FolderLibrary {
  public func templates() async -> [TemplateSummary] {
    // The gallery's order (`spec/format/template.md`): packs by their `order`, then by folder;
    // each pack's templates by title.
    let all = BuiltIn.all(in: templateFolder).filter { $0.of == "tracker" }
    let packs = Dictionary(all.map { ($0.pack, BuiltIn.pack($0.pack, in: templateFolder)) }) {
      a, _ in a
    }
    let order = { (s: TemplateSummary) in
      (packs[s.pack]??["order"]?.integer ?? .max, s.pack, s.name.lowercased())
    }
    let today = DayBoundary(zone: zone, rollover: settings().dayStartsAt)
      .day(containing: Instant(milliseconds: clock())).description
    // The linked panels other templates offer each one, against the folder as it is now.
    let folder = (try? definitionFiles()).map(FolderLoader.load)
    let sorted = all.map { template in
      var summary = template.summary(pack: packs[template.pack] ?? nil)
      if let folder {
        summary.panels +=
          Links(all: all, folder: folder, used: template.reference, slug: "", today: today)
          .offered().count
      }
      summary.examples = examples(template.id)
      for index in summary.params.indices
      where ["{{today}}", "{{created}}"].contains(summary.params[index].defaultValue) {
        summary.params[index].defaultValue = today
      }
      // What one tap logs, as the defaults settle the switches; without a value a label
      // needs, as the file writes it.
      if let taps = (try? template.values([:], preset: nil, today: today, requiring: false))
        .flatMap(template.oneTap)
      {
        summary.presets = taps
      }
      return (summary, template)
    }.sorted { order($0.0) < order($1.0) }
    // Each template's presets follow it, in the order its file writes them.
    return sorted.flatMap { summary, template in
      [summary]
        + template.presets(of: summary).map { entry in
          var entry = entry
          let preset = template.frontmatter.at([
            "presets", String(entry.id.split(separator: "#")[1]),
          ])
          if let taps = (try? template.values([:], preset: preset, today: today, requiring: false))
            .flatMap(
              template.oneTap)
          {
            entry.presets = taps
          }
          return entry
        }
    }
  }

  public func useTemplate(_ id: String, params: [String: String]) async throws(LibraryError)
    -> String
  {
    try await use(id, params: params, panels: .none)
  }

  /// A use of the template `id` in one managed batch, writing the panels it brings to `panels`.
  func use(_ id: String, params: [String: String], panels: PanelsTarget) async throws(LibraryError)
    -> String
  {
    let all = BuiltIn.all(in: templateFolder)
    // A preset is `<template>#<preset>`: the template with the preset's values as its defaults.
    let parts = id.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
      .map(String.init)
    guard let first = parts.first, !parts.contains(where: \.isEmpty),
      let found = BuiltIn.resolve(first, among: all), found.of == "tracker"
    else { throw .notFound(id) }
    let preset = parts.count == 2 ? found.frontmatter.at(["presets", parts[1]]) : nil
    if parts.count == 2, preset == nil { throw .notFound(id) }
    let declared = found.frontmatter["params"]?.members ?? []
    if let unknown = params.keys.sorted().first(where: { name in
      !declared.contains { $0.key == name }
    }) {
      throw .invalidArguments(unknown)
    }
    let today = DayBoundary(zone: zone, rollover: settings().dayStartsAt)
      .day(containing: Instant(milliseconds: clock())).description
    let values = try found.values(params, preset: preset, today: today)
    let template = try found.settled(values).checked(
      values, writingPanels: panels != .none, params: found.frontmatter["params"])
    let definition = try template.definition("tracker", values: values)
    // Its own panels bind before anything is written, each link standing for a tracker, so a
    // panel that does not bind refuses the use with its own error.
    if panels != .none {
      _ = try template.panelItems(tracker: template.name, values: values) { _ in template.name }
    }
    var registry = try template.registry(values: values)
    var collections: [(name: String, file: String, items: [(name: String, lines: String)])] = []
    for reference in template.frontmatter["requires"]?.items?.compactMap(\.string) ?? [] {
      // A tracker template a use requires is not created with it; only collections are.
      guard let unsettled = all.first(where: { "\($0.pack)/\($0.name)" == reference }),
        unsettled.of == "collection"
      else { continue }
      // The values are the template used's, so its params say their kinds.
      let required = try unsettled.settled(values).checked(
        values, writingPanels: false, params: found.frontmatter["params"])
      let text = try required.definition("collection", values: values)
      collections.append(
        (
          required.name, header("collection", required.name) + text + "\n---\n" + required.body,
          try required.items(values: values)
        ))
      registry += try required.registry(values: values)
    }
    let slug = try batch { (write) throws(StoreError) -> String in
      let taken = try takenNames()
      var slug = template.name
      var number = 1
      while taken.contains(slug) {
        number += 1
        slug = "\(template.name)-\(number)"
      }
      // Every file is made before the first write, so a failure leaves the folder unchanged.
      var created: [(path: String, bytes: [UInt8])] = []
      for collection in collections {
        // An existing collection is used as it is: its items are the person's.
        let path = "library/\(collection.name).md"
        guard try write.read(path) == nil else { continue }
        created.append((path, Array(collection.file.utf8)))
        for item in collection.items where !taken.contains(item.name) {
          let itemPath = "library/\(collection.name)/\(item.name).md"
          guard try write.read(itemPath) == nil else { continue }
          let text =
            "---\nunicord: 1\ntype: library\ncollection: \(collection.name)\nid: \"\(uuid())\"\n"
            + "name: \(item.name)\n" + item.lines + "---\n"
          created.append((itemPath, Array(text.utf8)))
        }
      }
      let merged = BuiltIn.merged(registry, into: try write.read("registry.md"))
      let titled = BuiltIn.retitled(definition, taking: try trackerTitles())
      let head = header("tracker", slug) + "created: \(today)\ntemplate: \(template.id)\n"
      let trackerPath = "trackers/\(slug).md"
      var adding = Dictionary(created.map { ($0.path, $0.bytes) }) { a, _ in a }
      adding[trackerPath] = Array((head + titled + "\n---\n" + template.body).utf8)
      if let merged { adding["registry.md"] = merged }
      let items =
        panels == .none
        ? []
        : try self.panels(
          of: template, slug: slug, values: values, adding: adding, to: panels,
          taken: taken.union([slug] + created.map { Self.name(of: $0.path) }), among: all,
          today: today)
      // A colour the person gave through a param is theirs; any other is only a starting point.
      let written = template.frontmatter.at(["tracker", "color"])?.string
      let given = written.map { text in params.keys.contains { text.contains("{{\($0)}}") } }
      let hue =
        given == true
        ? nil
        : FreeHue.chosen(
          own: FreeHue.written(in: titled),
          used: huesBeside(panels, writing: items, in: try definitionFiles()))
      let file =
        head + (hue.map { FreeHue.recoloured(titled, to: $0) } ?? titled) + "\n---\n"
        + template.body
      for (path, bytes) in created { try write.create(path, bytes) }
      if merged != nil {
        try write.replace("registry.md") { (current) throws(StoreError) -> [UInt8] in
          BuiltIn.merged(registry, into: current) ?? current ?? []
        }
      }
      try write.create(trackerPath, Array(file.utf8))
      try writePanels(items, to: panels, taken: taken.union([slug]), with: write)
      return slug
    }
    notify()
    return slug
  }

}

extension BuiltIn {
  /// The values a use binds, by param name, with `created` and `today`: each param asked, in
  /// order, takes the value given, else the preset's, else its default, checked against its spec;
  /// one not asked, or optional and left empty, has none (`spec/format/template.md`, Params,
  /// Asked only when and Presets).
  /// For the gallery's words, `requiring: false` leaves a param the person must give empty.
  func values(
    _ given: [String: String], preset: Value?, today: String, requiring: Bool = true
  ) throws(LibraryError) -> [String: String] {
    let declared = frontmatter["params"]?.members ?? []
    var values = ["created": today, "today": today]
    let asked = try askedIf(declared)
    // A quantity param converts through the units the template defines for its tracker and its
    // registry, so a goal may be given in a unit of its own (`8 glass`).
    let units = UnitRegistry.builtIn.defining([
      frontmatter.at(["tracker", "units"]), frontmatter.at(["registry", "units"]),
    ])
    for param in declared {
      if let condition = asked[param.key], !condition.holds(values) { continue }
      // A date param's default may be the day of use.
      let fallback = (preset?.at(["params", param.key]) ?? param.value["default"])
        .flatMap(BuiltIn.written).map { ["{{today}}", "{{created}}"].contains($0) ? today : $0 }
      guard let value = given[param.key] ?? fallback else {
        guard param.value["required"]?.bool == false || !requiring else {
          throw .invalidArguments(param.key)
        }
        continue
      }
      // A dimensionless quantity is read in the tracker value's unit, as its earlier params bind it.
      let valueUnit = frontmatter.at(["tracker", "value", "unit"])?.string.flatMap {
        try? bind($0, values: values, raw: true)
      }
      values[param.key] = try TemplateParam.checked(
        value, name: param.key, spec: param.value, units: units, valueUnit: valueUnit)
    }
    return values
  }

  /// What one tap logs on the tracker a use with `values` writes, as the gallery shows it; nil
  /// when a value its words need is missing, such as a name the person must give.
  func oneTap(_ values: [String: String]) -> [String]? {
    guard let settled = try? settled(values) else { return nil }
    let tracker = settled.frontmatter["tracker"]
    let actions = (tracker?["actions"]?.items ?? []).compactMap { action -> String? in
      let value = action["value"].flatMap(Self.written) ?? ""
      // The label and value are read from YAML already, so they bind as the text they are.
      guard
        let label = action["label"]?.string.flatMap({
          try? settled.bind($0, values: values, raw: true)
        }),
        let value = try? settled.bind(value, values: values, raw: true)
      else { return nil }
      return value.contains(where: \.isNumber) ? "\(label) · \(value)" : label
    }
    return actions.isEmpty
      ? (tracker?["value"]?["presets"]?.items ?? []).compactMap(\.string) : actions
  }

  /// Every param a use asks only when a condition holds, by name: each condition must read and
  /// every param it names be declared before it (`spec/format/template.md`, Asked only when).
  func askedIf(_ declared: [Value.Member]) throws(LibraryError) -> [String: TemplateCondition] {
    var asked: [String: TemplateCondition] = [:]
    for member in frontmatter["ask_if"]?.members ?? [] {
      guard let index = declared.firstIndex(where: { $0.key == member.key }) else {
        throw .validationFailed("template_param_unknown")
      }
      guard let condition = member.value.string.flatMap(TemplateCondition.init) else {
        throw .validationFailed("template_condition_invalid")
      }
      for name in condition.names where !declared[..<index].contains(where: { $0.key == name }) {
        let known = condition.names.allSatisfy { name in declared.contains { $0.key == name } }
        throw .validationFailed(known ? "template_condition_invalid" : "template_param_unknown")
      }
      asked[member.key] = condition
    }
    return asked
  }
}

extension FolderLibrary {
  /// Every name a new file may not take: the file names and names of definitions, their former
  /// names, and the folder of every tracker's logs, so a new tracker never takes an old log
  /// folder (`spec/format/identity.md`, Names).
  func takenNames() throws(StoreError) -> Set<String> {
    var taken: Set<String> = []
    for (path, bytes) in try FolderRead.files(data) {
      let parts = path.split(separator: "/").map(String.init)
      guard let top = parts.first, ["trackers", "library", "dashboards"].contains(top),
        parts.count >= 2
      else { continue }
      if top == "trackers" { taken.insert(String(parts[1].dropLast(parts.count == 2 ? 3 : 0))) }
      if let file = parts.last, file.hasSuffix(".md") { taken.insert(String(file.dropLast(3))) }
      guard let node = FileReader.read(bytes, file: path).frontmatter else { continue }
      let frontmatter = Value(node)
      if let name = frontmatter["name"]?.string { taken.insert(name) }
      for former in frontmatter["former_names"]?.items ?? [] {
        if let name = former.string { taken.insert(name) }
      }
    }
    let folders =
      (try? FileManager.default.contentsOfDirectory(
        atPath: data.appending(path: "trackers").path)) ?? []
    taken.formUnion(folders.map { $0.hasSuffix(".md") ? String($0.dropLast(3)) : $0 })
    return taken
  }

  /// The title of every tracker in the folder whose file reads.
  func trackerTitles() throws(StoreError) -> Set<String> {
    var titles: Set<String> = []
    for (path, bytes) in try FolderRead.files(data) where path.hasPrefix("trackers/") {
      guard path.split(separator: "/").count == 2,
        let node = FileReader.read(bytes, file: path).frontmatter,
        let title = Value(node)["title"]?.string
      else { continue }
      titles.insert(title)
    }
    return titles
  }

  /// A file's name: the last part of its path without `.md`.
  static func name(of path: String) -> String {
    String((path.split(separator: "/").last ?? "").dropLast(3))
  }

  /// The keys a use writes before the definition: the header, a minted id and the name.
  func header(_ type: String, _ name: String) -> String {
    "---\nunicord: 1\ntype: \(type)\nid: \"\(uuid())\"\nname: \(name)\n"
  }

  /// A new lowercase UUID version 4 from the injected source (`spec/format/identity.md`).
  func uuid() -> String {
    var bytes = random { generator in
      (0..<16).map { _ in UInt8.random(in: 0...255, using: &generator) }
    }
    bytes[6] = (bytes[6] & 0x0F) | 0x40
    bytes[8] = (bytes[8] & 0x3F) | 0x80
    let hex = bytes.map { $0 < 16 ? "0" + String($0, radix: 16) : String($0, radix: 16) }
    return [0..<4, 4..<6, 6..<8, 8..<10, 10..<16].map { hex[$0].joined() }.joined(separator: "-")
  }
}
