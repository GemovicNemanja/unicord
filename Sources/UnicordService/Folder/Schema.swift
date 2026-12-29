import UnicordFormat

extension TrackerSchema {
  /// The schema a definition declares (`spec/format/tracker.md`, Schema keys; `fields.md`, The
  /// field spec), with the examples of the template it names, its quantities' units read with
  /// its own and `registry`'s in scope.
  init(_ tracker: Value, examples: [String], registry: Value?) {
    let units = UnitRegistry.builtIn.defining([tracker["units"], registry?["units"]])
    let fields = (tracker["fields"]?.members ?? []).map { Self.field($0.key, $0.value, units) }
    let quickLog = (tracker["quick_log"]?.items ?? []).compactMap(\.string)
    self.init(
      value: tracker["value"].map { Self.field("value", $0, units) }, fields: fields,
      timing: tracker["timing"]?.string ?? "point", examples: examples, quickLog: quickLog)
    if let tags = tracker["entry_tags"] { tagsOpen = tags["open"]?.bool ?? true }
    rollover = tracker["day"]?["rollover"]?.string
  }

  static func field(_ name: String, _ spec: Value, _ registry: UnitRegistry) -> Field {
    let options = spec["options"]?.items?.compactMap { $0.string ?? $0.number.map(Display.number) }
    var kind = spec["kind"]?.string ?? "text"
    if kind == "list", let of = spec["of"]?["kind"]?.string { kind = "list of " + of }
    func words(_ key: String) -> [String] {
      (spec[key]?.items ?? []).compactMap { $0.string ?? $0.number.map(Display.number) }
    }
    let unit = spec["unit"]?.string ?? spec["of"]?["unit"]?.string
    var field = Field(
      name: name, kind: kind, unit: unit, min: spec["min"]?.number, max: spec["max"]?.number,
      options: options.flatMap { $0.isEmpty ? nil : $0 },
      required: spec["required"]?.bool == true, label: spec["label"]?.string,
      labels: words("labels"), presets: words("presets"),
      multiple: spec["multiple"]?.bool == true)
    if kind == "quantity", let unit { field.units = registry.units(like: unit) }
    return field
  }
}

extension FolderLibrary {
  /// The example lines of every built-in tracker template, by the reference a definition records
  /// in `template`, read once: the built-in templates never change while the app runs.
  func examples(_ reference: String?) -> [String] {
    guard let reference else { return [] }
    let all = state.withLock { state -> [String: [String]] in
      if let cached = state.examples { return cached }
      var examples: [String: [String]] = [:]
      for template in BuiltIn.all(in: templateFolder) where template.of == "tracker" {
        let lines = (template.frontmatter["examples"]?.items ?? []).compactMap { example in
          example.string?.split(separator: "\n").first.map { line in
            line.hasPrefix("- ") ? String(line.dropFirst(2)) : String(line)
          }
        }
        examples[template.id] = Array(lines.prefix(2))
      }
      state.examples = examples
      return examples
    }
    return all[reference] ?? []
  }
}
