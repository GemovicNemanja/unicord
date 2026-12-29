import UnicordFormat

extension TrackerSchema {
  /// The schema a definition declares (`spec/format/tracker.md`, Schema keys; `fields.md`, The
  /// field spec), with the examples of the template it names.
  init(_ tracker: Value, examples: [String]) {
    let fields = (tracker["fields"]?.members ?? []).map { Self.field($0.key, $0.value) }
    self.init(
      value: tracker["value"].map { Self.field("value", $0) }, fields: fields,
      timing: tracker["timing"]?.string ?? "point", examples: examples)
  }

  static func field(_ name: String, _ spec: Value) -> Field {
    let options = spec["options"]?.items?.compactMap { $0.string ?? $0.number.map(Display.number) }
    var kind = spec["kind"]?.string ?? "text"
    if kind == "list", let of = spec["of"]?["kind"]?.string { kind = "list of " + of }
    return Field(
      name: name, kind: kind, unit: spec["unit"]?.string ?? spec["of"]?["unit"]?.string,
      min: spec["min"]?.number, max: spec["max"]?.number,
      options: options.flatMap { $0.isEmpty ? nil : $0 },
      required: spec["required"]?.bool == true)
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
