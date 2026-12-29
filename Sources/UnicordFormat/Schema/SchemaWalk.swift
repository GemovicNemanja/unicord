/// One problem a schema stage found, before it becomes a diagnostic: its code, where it is, and the
/// fix it offers.
struct Finding: Sendable, Hashable {
  let code: DiagnosticCode
  /// The pointer's tokens into the frontmatter.
  let pointer: [String]
  let span: Range<Int>
  var fix: Fix?

  /// Whether the finding only sets aside what a newer version wrote, so the unit holding it still
  /// matches its schema (`spec/format/conventions.md`, The closed schema in two tiers).
  var isNewer: Bool { code == .fieldUnknownNewer || code == .fieldReservedNewer }
}

/// Binds a frontmatter value to a compiled-in schema, the way the format reads its schemas: a key
/// a closed mapping does not allow is classified in two tiers against the keys allowed at its
/// place, and a value of the wrong shape is `field_type` where it stands, or at the mapping that
/// lacks a required key (`spec/format/conventions.md`; `spec/format/tracker.md`, Keys).
///
/// Every problem is reported, not only the first, so a file shows all of them at once. A `oneOf`
/// or `anyOf` reports inside the one branch its value's type can take, or at the value when no
/// branch or more than one could.
struct SchemaWalk {
  /// Keys of the top-level mapping the header checks own, so the walk neither checks nor requires
  /// them.
  var headerKeys: Set<String> = []

  func check(_ value: Value, _ place: SchemaPlace, _ pointer: [String] = []) -> [Finding] {
    guard let schema = SpecDocuments.schema(at: place)?.object else { return [] }
    // A value a newer version reserved here is set aside whatever the schema says of it, as a
    // reserved key is (`spec/format/versioning.md`, Compatible changes).
    if let text = value.string, ReservedNames.values[place]?.contains(text) == true {
      return [Finding(.fieldReservedNewer, value, pointer)]
    }
    var found: [Finding] = []
    if let reference = schema["$ref"]?.string {
      found += check(value, SpecDocuments.resolve(reference, from: place), pointer)
    }
    for index in (schema["allOf"]?.array ?? []).indices {
      found += check(value, place.appending("allOf", String(index)), pointer)
    }
    for keyword in ["oneOf", "anyOf"] {
      guard let branches = schema[keyword]?.array else { continue }
      let places = branches.indices.map { place.appending(keyword, String($0)) }
      found += choose(value, places, pointer, exactlyOne: keyword == "oneOf")
    }
    if schema["if"] != nil {
      let holds = matches(check(value, place.appending("if"), pointer))
      let branch = holds ? "then" : "else"
      if schema[branch] != nil { found += check(value, place.appending(branch), pointer) }
    }
    if schema["not"] != nil, matches(check(value, place.appending("not"), pointer)) {
      found.append(wrongShape(value, pointer))
    }
    if let types = schema["type"], !Self.types(of: types).contains(where: { Self.has(value, $0) }) {
      return found + [wrongShape(value, pointer)]
    }
    if let constant = schema["const"], !Self.same(value, constant) {
      found.append(wrongShape(value, pointer))
    }
    if let options = schema["enum"]?.array, !options.contains(where: { Self.same(value, $0) }) {
      found.append(wrongShape(value, pointer))
    }
    switch value.kind {
    case .string(let text): found += checkString(text, schema, value, pointer)
    case .integer, .number: found += checkNumber(value, schema, pointer)
    case .sequence(let items): found += checkSequence(items, schema, value, place, pointer)
    case .mapping(let members): found += checkMapping(members, schema, value, place, pointer)
    default: break
    }
    return found
  }

  /// Whether findings leave the value matching its schema: none but what a newer version wrote.
  func matches(_ found: [Finding]) -> Bool { found.allSatisfy(\.isNewer) }

  private func wrongShape(_ value: Value, _ pointer: [String]) -> Finding {
    Finding(.fieldType, value, pointer)
  }

  private func choose(
    _ value: Value, _ branches: [SchemaPlace], _ pointer: [String], exactlyOne: Bool
  ) -> [Finding] {
    let results = branches.map { check(value, $0, pointer) }
    let matching = results.indices.filter { matches(results[$0]) }
    if let first = matching.first, matching.count == 1 || !exactlyOne { return results[first] }
    if matching.isEmpty {
      let possible = branches.indices.filter { index in
        Self.impliedTypes(branches[index]).map { $0.contains { Self.has(value, $0) } } ?? true
      }
      if possible.count == 1, let only = possible.first { return results[only] }
    }
    return [wrongShape(value, pointer)]
  }

  private func checkString(
    _ text: String, _ schema: [String: SpecJSON], _ value: Value, _ pointer: [String]
  ) -> [Finding] {
    var found: [Finding] = []
    if let pattern = schema["pattern"]?.string, !SpecDocuments.matches(text, pattern: pattern) {
      found.append(wrongShape(value, pointer))
    }
    if let least = schema["minLength"]?.integer, text.unicodeScalars.count < least {
      found.append(wrongShape(value, pointer))
    }
    return found
  }

  private func checkNumber(
    _ value: Value, _ schema: [String: SpecJSON], _ pointer: [String]
  ) -> [Finding] {
    guard let number = Self.number(value) else { return [] }
    let bounds: [(String, (Double, Double) -> Bool)] = [
      ("minimum", { $0 >= $1 }), ("maximum", { $0 <= $1 }), ("exclusiveMinimum", { $0 > $1 }),
    ]
    let broken = bounds.contains { keyword, holds in
      schema[keyword].flatMap(Self.number).map { !holds(number, $0) } ?? false
    }
    return broken ? [wrongShape(value, pointer)] : []
  }

  private func checkSequence(
    _ items: [Value], _ schema: [String: SpecJSON], _ value: Value, _ place: SchemaPlace,
    _ pointer: [String]
  ) -> [Finding] {
    var found: [Finding] = []
    let least = schema["minItems"]?.integer ?? 0
    let most = schema["maxItems"]?.integer ?? Int.max
    let repeated =
      schema["uniqueItems"] == .bool(true) && Set(items.map(Self.plain)).count < items.count
    if items.count < least || items.count > most || repeated {
      found.append(wrongShape(value, pointer))
    }
    if schema["items"] != nil {
      for (index, item) in items.enumerated() {
        found += check(item, place.appending("items"), pointer + [String(index)])
      }
    }
    return found
  }

  private func checkMapping(
    _ members: [Value.Member], _ schema: [String: SpecJSON], _ value: Value, _ place: SchemaPlace,
    _ pointer: [String]
  ) -> [Finding] {
    var found: [Finding] = []
    let skipped = pointer.isEmpty ? headerKeys : []
    let keys = Set(members.map(\.key))
    let required = (schema["required"]?.array ?? []).compactMap(\.string)
    let count = members.count
    if required.contains(where: { !keys.contains($0) && !skipped.contains($0) })
      || count < (schema["minProperties"]?.integer ?? 0)
      || count > (schema["maxProperties"]?.integer ?? Int.max)
    {
      found.append(wrongShape(value, pointer))
    }
    let properties = schema["properties"]?.object ?? [:]
    let names = schema["propertyNames"].map { _ in place.appending("propertyNames") }
    let closedNames = names.flatMap(Self.closedSet)
    let closed: [String]? =
      closedNames ?? (schema["additionalProperties"] == .bool(false) ? Array(properties.keys) : nil)
    for member in members where !skipped.contains(member.key) {
      let at = pointer + [member.key]
      if let closed, let finding = classify(member, at, allowed: closed, place: place) {
        found.append(finding)
        continue
      }
      if let names, closedNames == nil {
        let key = Value(.string(member.key), span: member.keySpan)
        if !matches(check(key, names, at)) {
          found.append(Finding(code: .fieldType, pointer: at, span: member.span))
          continue
        }
      }
      if properties[member.key] != nil {
        found += check(member.value, place.appending("properties", member.key), at)
      } else if let additional = schema["additionalProperties"], additional.object != nil {
        found += check(member.value, place.appending("additionalProperties"), at)
      }
    }
    return found
  }

  /// The finding for a key a closed mapping does not allow, nil for one it allows.
  private func classify(
    _ member: Value.Member, _ pointer: [String], allowed: [String], place: SchemaPlace
  ) -> Finding? {
    let reserved = ReservedNames.keys[place] ?? []
    switch KeyClass.of(member.key, allowed: allowed, reserved: reserved) {
    case .known: return nil
    case .reserved:
      return Finding(code: .fieldReservedNewer, pointer: pointer, span: member.keySpan)
    case .newer: return Finding(code: .fieldUnknownNewer, pointer: pointer, span: member.keySpan)
    case .typo(let suggestion):
      let rename = Fix(safety: .offered, edits: [Fix.Edit(span: member.keySpan, text: suggestion)])
      return Finding(code: .fieldUnknown, pointer: pointer, span: member.keySpan, fix: rename)
    }
  }

  /// The names a `propertyNames` schema allows when it is a closed set: an `enum`, directly or
  /// through `$ref`.
  static func closedSet(_ place: SchemaPlace) -> [String]? {
    guard let schema = SpecDocuments.schema(at: place) else { return nil }
    if let options = schema["enum"]?.array { return options.compactMap(\.string) }
    return schema["$ref"]?.string.flatMap { closedSet(SpecDocuments.resolve($0, from: place)) }
  }

  /// The JSON types a schema's values can have, nil when any.
  static func impliedTypes(_ place: SchemaPlace) -> Set<String>? {
    guard let schema = SpecDocuments.schema(at: place) else { return nil }
    if let types = schema["type"] { return Set(Self.types(of: types)) }
    if let constant = schema["const"] { return [typeName(constant)] }
    if let options = schema["enum"]?.array { return Set(options.map(typeName)) }
    if let reference = schema["$ref"]?.string {
      return impliedTypes(SpecDocuments.resolve(reference, from: place))
    }
    for keyword in ["oneOf", "anyOf"] {
      guard let branches = schema[keyword]?.array else { continue }
      var union: Set<String> = []
      for index in branches.indices {
        guard let types = impliedTypes(place.appending(keyword, String(index))) else { return nil }
        union.formUnion(types)
      }
      return union
    }
    return nil
  }

  static func types(of keyword: SpecJSON) -> [String] {
    keyword.string.map { [$0] } ?? (keyword.array ?? []).compactMap(\.string)
  }

  static func typeName(_ value: SpecJSON) -> String {
    switch value {
    case .null: "null"
    case .bool: "boolean"
    case .integer: "integer"
    case .number: "number"
    case .string: "string"
    case .array: "array"
    case .object: "object"
    }
  }

  /// Whether a value is of a JSON type. A YAML decimal is never an integer, as a whole number in
  /// the format is written without a point (`spec/format/fields.md`, count).
  static func has(_ value: Value, _ type: String) -> Bool {
    switch (value.kind, type) {
    case (.null, "null"), (.bool, "boolean"), (.integer, "integer"), (.integer, "number"),
      (.number, "number"), (.string, "string"), (.sequence, "array"), (.mapping, "object"):
      true
    default: false
    }
  }

  static func number(_ value: Value) -> Double? {
    switch value.kind {
    case .integer(let number): Double(number)
    case .number(let number): number
    default: nil
    }
  }

  static func number(_ value: SpecJSON) -> Double? {
    switch value {
    case .integer(let number): Double(number)
    case .number(let number): number
    default: nil
    }
  }

  /// JSON Schema's equality: numbers by value, everything else by structure.
  static func same(_ value: Value, _ constant: SpecJSON) -> Bool {
    switch (value.kind, constant) {
    case (.null, .null): return true
    case (.bool(let left), .bool(let right)): return left == right
    case (.string(let left), .string(let right)): return left == right
    case (.integer, _), (.number, _): return number(value).map { $0 == number(constant) } ?? false
    case (.sequence(let items), .array(let others)):
      return items.count == others.count && zip(items, others).allSatisfy { same($0, $1) }
    case (.mapping(let members), .object(let others)):
      return members.count == others.count
        && members.allSatisfy { member in others[member.key].map { same(member.value, $0) } ?? false
        }
    default: return false
    }
  }

  /// A value without its spans, so equal values written in different places compare equal.
  /// A value as JSON Schema compares it: without its place, a mapping's members in key order, and
  /// a whole number one number however it is written, so `1` and `1.0` are the same item.
  static func plain(_ value: Value) -> Value {
    switch value.kind {
    case .sequence(let items): return Value(.sequence(items.map(plain)), span: 0..<0)
    case .mapping(let members):
      let sorted = members.sorted { Array($0.key.utf8).lexicographicallyPrecedes($1.key.utf8) }
      return Value(
        .mapping(sorted.map { Value.Member(key: $0.key, keySpan: 0..<0, value: plain($0.value)) }),
        span: 0..<0)
    case .number(let number):
      if number.rounded() == number, let whole = Int(exactly: number) {
        return Value(.integer(whole), span: 0..<0)
      }
      return Value(value.kind, span: 0..<0)
    default: return Value(value.kind, span: 0..<0)
    }
  }
}

extension Finding {
  init(_ code: DiagnosticCode, _ value: Value, _ pointer: [String]) {
    self.init(code: code, pointer: pointer, span: value.span)
  }
}
