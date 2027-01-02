/// How a key that its place does not allow is classified (`spec/format/conventions.md`, The closed
/// schema in two tiers).
public enum KeyClass: Sendable, Hashable {
  /// A key the place allows.
  case known
  /// A key reserved at the place for a later version: `field_reserved_newer`, ignored.
  case reserved
  /// A key within edit distance 2 of an allowed one: `field_unknown`, left out, with the closest.
  case typo(suggestion: String)
  /// Anything else: `field_unknown_newer`, ignored.
  case newer

  public static func of(_ key: String, allowed: [String], reserved: Set<String>) -> KeyClass {
    if allowed.contains(key) { return .known }
    if reserved.contains(key) { return .reserved }
    let scalars = Array(key.unicodeScalars)
    var best: (distance: Int, key: String)?
    for candidate in allowed {
      let distance = editDistance(scalars, Array(candidate.unicodeScalars), within: 2)
      guard distance <= 2 else { continue }
      if let current = best,
        distance > current.distance
          || (distance == current.distance
            && !candidate.utf8.lexicographicallyPrecedes(current.key.utf8))
      {
        continue
      }
      best = (distance, candidate)
    }
    return best.map { .typo(suggestion: $0.key) } ?? .newer
  }

  /// The Levenshtein distance over Unicode scalar values, or `limit + 1` once it is past `limit`.
  static func editDistance(
    _ first: [Unicode.Scalar], _ second: [Unicode.Scalar], within limit: Int
  ) -> Int {
    guard abs(first.count - second.count) <= limit else { return limit + 1 }
    var previous = Array(0...second.count)
    for (row, scalar) in first.enumerated() {
      var current = [row + 1] + Array(repeating: 0, count: second.count)
      for (column, other) in second.enumerated() {
        let substitution = previous[column] + (scalar == other ? 0 : 1)
        current[column + 1] = min(previous[column + 1] + 1, current[column] + 1, substitution)
      }
      previous = current
    }
    return min(previous[second.count], limit + 1)
  }
}

/// The names `spec/format/reserved.json` reserves, by kind, and the schema places each `key` and
/// `value` entry's place names.
enum ReservedNames {
  /// The schema places of each place `reserved.json` names in words. A place no file can hold,
  /// such as inside a reserved key, has none. The tests prove every `key` and `value` entry's place
  /// is listed here.
  static let places: [String: [SchemaPlace]] = {
    let tracker = SchemaPlace(document: "tracker.schema.json", tokens: [])
    let definitions = tracker.appending("$defs")
    let dashboard = SchemaPlace(document: "dashboard.schema.json", tokens: [])
    let freezes = definitions.appending("streak", "properties", "freezes", "oneOf")
    return [
      "a device file": [SchemaPlace(document: "device.schema.json", tokens: [])],
      "a tracker's child": ["child1", "child2", "child3"].map { definitions.appending($0) },
      "a tracker's goal version": [definitions.appending("goalVersion")],
      "a tracker's schedule version": [definitions.appending("scheduleVersion")],
      "a tracker's day": [tracker.appending("properties", "day")],
      "a tracker": [tracker],
      "a tracker's opening": [],
      "a tracker's streak freezes": [freezes.appending("0"), freezes.appending("1")],
      "a tracker's view": [definitions.appending("view")],
      "a field's display": [definitions.appending("display")],
      "a field": [definitions.appending("field")],
      "a snapshot": [definitions.appending("field", "properties", "snapshot")],
      "a rule": [definitions.appending("rule"), definitions.appending("alert")],
      "a period": [definitions.appending("period", "oneOf", "1")],
      "a dashboard panel": [dashboard.appending("$defs", "panel")],
      "a dashboard panel's series": [dashboard.appending("$defs", "series", "oneOf", "1")],
      "a dashboard or a dashboard panel": [dashboard, dashboard.appending("$defs", "panel")],
      "a dashboard panel's chart": [dashboard.appending("$defs", "panel", "properties", "chart")],
    ]
  }()

  /// Every entry of `reserved.json`: its name, kind, place and use.
  static let entries: [(name: String, kind: String, place: String, use: String)] =
    (SpecDocuments.documents["reserved.json"]?["names"]?.array ?? []).compactMap { entry in
      guard let name = entry["name"]?.string, let kind = entry["kind"]?.string,
        let place = entry["in"]?.string, let use = entry["use"]?.string
      else { return nil }
      return (name, kind, place, use)
    }

  /// The names of one kind reserved at each schema place.
  static func byPlace(kind: String) -> [SchemaPlace: Set<String>] {
    var names: [SchemaPlace: Set<String>] = [:]
    for entry in entries where entry.kind == kind {
      for place in places[entry.place] ?? [] { names[place, default: []].insert(entry.name) }
    }
    return names
  }

  /// The keys reserved at each schema place.
  static let keys = byPlace(kind: "key")
  /// The values reserved at each schema place.
  static let values = byPlace(kind: "value")
  /// The slugs that are never names.
  static let neverSlugs = Set(entries.filter { $0.kind == "slug" }.map(\.name))
  /// The types reserved for a later version.
  static let types = Set(entries.filter { $0.kind == "type" }.map(\.name))
}
