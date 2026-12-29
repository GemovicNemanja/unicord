/// The rules of a tracker or collection definition that its schema cannot state: the field kinds
/// and their parameters, reserved names, children's depth, the limits, and the keys that depend on
/// others (`spec/format/fields.md`, `rows.md`, `tracker.md`, `actions.md`).
struct Definition {
  /// The parameters each kind takes, the Kinds table of `spec/format/fields.md`, some of them keys
  /// of the field spec every kind takes; `boolean` reads as `check`. The tests prove the table is
  /// that page's.
  static let kindParameters: [String: Set<String>] = [
    "check": ["labels"], "count": ["unit"], "quantity": ["unit", "dimension", "convert"],
    "duration": [], "scale": ["labels", "colors"],
    "choice": [
      "options", "ordered", "multiple", "open", "retired_options", "former_options", "colors",
      "state_of", "terminal",
    ],
    "text": ["max_length", "multiline"], "time": ["from_midday"], "date": ["approx"],
    "datetime": [], "range": ["of"], "position": ["unit", "levels", "of", "run_by", "backwards"],
    "geo": ["precision"], "link": ["to", "positional"], "list": ["of", "min_items", "max_items"],
    "file": ["accept", "max_bytes"],
    "map": ["keys", "value", "units", "unit_suffix", "labels", "key_aliases"], "tags": [],
  ]

  /// The keys of the field spec table of `spec/format/fields.md`, which every kind takes. Every other
  /// key of a field spec is a kind's parameter.
  static let specKeys: Set = [
    "kind", "label", "help", "required", "default", "presets", "direction", "display", "precision",
    "unit", "dimension", "convert", "min", "max", "step", "unit_keys", "units_from", "snapshot",
    "aggregate", "from", "retired", "former_names", "was", "sensitivity",
  ]

  /// The names reserved at the entry level (`spec/format/fields.md`, Field names): the metadata
  /// tokens, the universal fields, the key of an entry's long text, and the entry's own words.
  static let entryReserved: Set = [
    "by", "key", "src", "conf", "estimated", "rev", "updated", "ed", "approx", "deleted",
    "deleted_by", "reason", "owner", "who", "srcrev", "dur", "pause", "att", "text", "value",
    "entry",
    "parent", "item", "self", "it",
  ]
  /// The names reserved in a row.
  static let rowReserved: Set = [
    "src", "conf", "rev", "estimated", "entry", "parent", "self", "it",
  ]
  /// The names reserved for a child beyond those of its level.
  static let childReserved: Set = ["entries", "days", "partitions"]
  /// The names reserved in a collection: the item keys of `spec/format/item.schema.json`, and `it`.
  static let collectionReserved = Set(
    (SpecDocuments.documents["item.schema.json"]?["properties"]?.object ?? [:]).keys
  ).union(["it"])

  /// The kinds a map's values take (`spec/format/fields.md`, map).
  static let mapValueKinds: Set = ["quantity", "count", "duration", "scale", "check", "text"]

  /// The option sets `options: $<name>` takes: the file's own, then the registry's.
  let sets: [String: [String]]
  var found: [Finding] = []

  init(_ root: Value, registrySets: [String: [String]] = [:]) {
    var sets = registrySets
    for set in root["option_sets"]?.members ?? [] {
      sets[set.key] = set.value.items?.compactMap(\.string) ?? []
    }
    self.sets = sets
  }

  /// Children nested deeper than `child_levels`, each `schema_too_deep` at its `children` key. They
  /// are found before the schema is read, whose deepest child spec allows no `children`.
  static func tooDeep(_ level: Value, _ path: [String] = [], depth: Int = 0) -> [Finding] {
    guard let children = level["children"] else { return [] }
    let at = path + ["children"]
    guard depth < FormatLimits.value("child_levels") else {
      return [Finding(code: .schemaTooDeep, pointer: at, span: level.span(of: ["children"]))]
    }
    return (children.members ?? []).flatMap {
      tooDeep($0.value, at + [$0.key], depth: depth + 1)
    }
  }

  // MARK: Limits

  /// Every item past a limit, at its own place, counted in the order the file writes them
  /// (`spec/format/tracker.md`, Keys; `spec/format/limits.json`).
  mutating func limits(_ root: Value) {
    var perTracker = 0
    countFields(root, [], top: true, &perTracker)
    bound(root["define"]?.members?.map(\.key), ["define"], "defines_per_file", root)
    bound(root["goals"]?.members?.map(\.key), ["goals"], "goals_per_tracker", root)
    for goal in root["goals"]?.members ?? [] {
      bound(goal.value.items.map(Self.indexes), ["goals", goal.key], "versions_per_goal", root)
    }
    bound(root["actions"]?.items.map(Self.indexes), ["actions"], "actions_per_tracker", root)
    for (index, action) in (root["actions"]?.items ?? []).enumerated() {
      let entries = action["entries"]?.items.map(Self.indexes)
      bound(entries, ["actions", String(index), "entries"], "entries_per_action", root)
    }
    var rules = 0
    for member in root.members ?? [] where ["rules", "alerts"].contains(member.key) {
      for (index, _) in (member.value.items ?? []).enumerated() {
        rules += 1
        if rules > FormatLimits.value("rules_per_tracker") {
          report(.schemaTooLarge, [member.key, String(index)], root)
        }
      }
      forEach(member.value, [member.key], "instances_per_rule", root)
    }
    bound(root["records"]?.items.map(Self.indexes), ["records"], "records_per_tracker", root)
    forEach(root["records"], ["records"], "values_per_record", root)
  }

  private static func indexes(_ items: [Value]) -> [String] { items.indices.map(String.init) }

  /// Reports each name or index past a limit's value.
  private mutating func bound(_ names: [String]?, _ path: [String], _ limit: String, _ root: Value)
  {
    for name in (names ?? []).dropFirst(FormatLimits.value(limit)) {
      report(.schemaTooLarge, path + [name], root)
    }
  }

  /// Bounds the values each item's `for_each` lists.
  private mutating func forEach(_ list: Value?, _ path: [String], _ limit: String, _ root: Value) {
    for (index, item) in (list?.items ?? []).enumerated() {
      for member in item["for_each"]?.members ?? [] where member.key != "where" {
        let at = path + [String(index), "for_each", member.key]
        bound(member.value.items.map(Self.indexes), at, limit, root)
      }
    }
  }

  /// Counts the fields of a level, then of its children where they are written: `value`, `fields`
  /// and `computed` toward the level and the tracker, `metrics` toward the tracker alone.
  private mutating func countFields(
    _ level: Value, _ path: [String], top: Bool, _ perTracker: inout Int
  ) {
    var perLevel = 0
    for member in level.members ?? [] {
      let at = path + [member.key]
      switch member.key {
      case "value" where top: count(at, toLevel: true, &perLevel, &perTracker, level)
      case "fields", "computed":
        for field in member.value.members ?? [] {
          count(at + [field.key], toLevel: true, &perLevel, &perTracker, level, path)
        }
      case "metrics" where top:
        for metric in member.value.members ?? [] {
          count(at + [metric.key], toLevel: false, &perLevel, &perTracker, level, path)
        }
      case "children":
        for child in member.value.members ?? [] {
          countFields(child.value, at + [child.key], top: false, &perTracker)
        }
      default: break
      }
    }
  }

  private mutating func count(
    _ at: [String], toLevel: Bool, _ perLevel: inout Int, _ perTracker: inout Int, _ level: Value,
    _ levelPath: [String] = []
  ) {
    let past =
      (toLevel && perLevel >= FormatLimits.value("fields_per_level"))
      || perTracker >= FormatLimits.value("fields_per_tracker")
    if past {
      let span = level.span(of: Array(at.dropFirst(levelPath.count)))
      found.append(Finding(code: .schemaTooLarge, pointer: at, span: span))
      return
    }
    if toLevel { perLevel += 1 }
    perTracker += 1
  }

  private mutating func report(_ code: DiagnosticCode, _ pointer: [String], _ root: Value) {
    found.append(Finding(code: code, pointer: pointer, span: root.span(of: pointer)))
  }

  // MARK: Fields and children

  /// Checks every field spec and child of a level, then the children's levels.
  mutating func level(_ level: Value, _ path: [String], entry: Bool, collection: Bool = false) {
    let reserved =
      collection ? Self.collectionReserved : entry ? Self.entryReserved : Self.rowReserved
    let fields = level["fields"]?.members ?? []
    if entry, let value = level["value"] {
      field(value, path + ["value"], entry: true, level: fields, root: level)
      if Self.kind(of: value) == "range", let end = value["of"].map(Self.kind),
        end == "time" || end == "datetime"
      {
        report(.valueKindReservedForWhen, path + ["value"], level, relativeTo: path)
      }
    }
    for member in fields {
      let at = path + ["fields", member.key]
      if reserved.contains(member.key) {
        report(.fieldReserved, at, level, relativeTo: path)
        continue
      }
      field(member.value, at, entry: entry, level: fields, root: level, base: path)
    }
    for member in level["computed"]?.members ?? [] where reserved.contains(member.key) {
      report(.fieldReserved, path + ["computed", member.key], level, relativeTo: path)
    }
    let children = level["children"]?.members ?? []
    conflicts(fields, path + ["fields"], level, path)
    conflicts(children, path + ["children"], level, path)
    for child in children {
      let at = path + ["children", child.key]
      if reserved.union(Self.childReserved).contains(child.key) {
        report(.fieldReserved, at, level, relativeTo: path)
        continue
      }
      if let rows = child.value["max_rows"]?.integer, rows > FormatLimits.value("rows_max") {
        report(.fieldType, at + ["max_rows"], level, relativeTo: path)
        continue
      }
      self.level(child.value, at, entry: false)
    }
  }

  /// A name that a field or child of the same level lists as a former name is `name_conflict`
  /// where it is given again (`spec/format/evolution.md`, Former names).
  private mutating func conflicts(
    _ members: [Value.Member], _ path: [String], _ level: Value, _ levelPath: [String]
  ) {
    var formerOwner: [String: String] = [:]
    for member in members {
      for former in member.value["former_names"]?.items?.compactMap(\.string) ?? [] {
        formerOwner[former] = formerOwner[former] ?? member.key
      }
    }
    for member in members where formerOwner[member.key].map({ $0 != member.key }) ?? false {
      report(.nameConflict, path + [member.key], level, relativeTo: levelPath)
    }
  }

  /// Checks one field spec: the parameters its kind takes, where its kind may stand, its nested
  /// specs, option sets, lifecycles and limits.
  private mutating func field(
    _ spec: Value, _ path: [String], entry: Bool, level: [Value.Member], root: Value,
    base: [String] = []
  ) {
    let kind = Self.kind(of: spec)
    let taken = Self.kindParameters[kind] ?? []
    func wrong(_ more: [String]) { report(.fieldType, path + more, root, relativeTo: base) }
    for member in spec.members ?? []
    where !Self.specKeys.contains(member.key) && !taken.contains(member.key) {
      wrong([member.key])
    }
    if kind == "tags", !entry { wrong([]) }
    let ofKind = spec["of"].map(Self.kind)
    if kind == "list", ofKind == "list" || ofKind == "map" { wrong(["of"]) }
    if kind == "list", let most = spec["max_items"]?.integer,
      most > FormatLimits.value("list_items_max")
    {
      wrong(["max_items"])
    }
    if kind == "map", let value = spec["value"], !Self.mapValueKinds.contains(Self.kind(of: value))
    {
      wrong(["value"])
    }
    for nested in ["of", "value"] where taken.contains(nested) {
      guard let inner = spec[nested], inner.members != nil else { continue }
      field(inner, path + [nested], entry: false, level: [], root: root, base: base)
    }
    var options = spec["options"]?.items?.compactMap(\.string)
    for key in ["options", "keys"] where taken.contains(key) {
      guard let name = spec[key]?.string, name.hasPrefix("$") else { continue }
      let set = sets[String(name.dropFirst())]
      if set == nil { wrong([key]) } else if key == "options" { options = set }
    }
    if kind == "choice" { Self.lifecycle(spec, level, options: options).forEach(wrong) }
  }

  /// Where a choice's lifecycle keys are wrong: `state_of` names a link field of its level, and
  /// `terminal` needs it and lists options.
  static func lifecycle(_ spec: Value, _ level: [Value.Member], options: [String]?) -> [[String]] {
    var wrong: [[String]] = []
    if let target = spec["state_of"]?.string,
      level.first(where: { $0.key == target }).map({ kind(of: $0.value) }) != "link"
    {
      wrong.append(["state_of"])
    }
    guard let terminal = spec["terminal"]?.items else { return wrong }
    guard spec["state_of"] != nil else { return wrong + [["terminal"]] }
    for (index, word) in terminal.enumerated()
    where options.map({ !$0.contains(word.string ?? "") }) ?? false {
      wrong.append(["terminal", String(index)])
    }
    return wrong
  }

  private mutating func report(
    _ code: DiagnosticCode, _ pointer: [String], _ level: Value, relativeTo base: [String]
  ) {
    let span = level.span(of: Array(pointer.dropFirst(base.count)))
    found.append(Finding(code: code, pointer: pointer, span: span))
  }

  /// A field spec's kind, `boolean` read as `check`.
  static func kind(of spec: Value) -> String {
    let kind = spec["kind"]?.string ?? ""
    return kind == "boolean" ? "check" : kind
  }

  // MARK: Keys that depend on others

  /// The tracker keys whose shape depends on another key (`spec/format/tracker.md`, Schema keys and
  /// Roles; `spec/format/actions.md`, Keys).
  mutating func trackerKeys(_ root: Value) {
    let session = root["timing"]?.string == "session"
    if root["exclusive"] != nil, !session { report(.fieldType, ["exclusive"], root) }
    for (index, action) in (root["actions"]?.items ?? []).enumerated() {
      if action["start"] != nil, !session {
        report(.fieldType, ["actions", String(index), "start"], root)
      }
      if action["toggle"]?.kind == .bool(true), !Self.writesOneToggle(action, root) {
        report(.fieldType, ["actions", String(index), "toggle"], root)
      }
    }
    if let primary = root["primary"]?.string, let spec = Self.field(at: primary, in: root),
      Self.kind(of: spec) == "map"
    {
      report(.fieldType, ["primary"], root)
    }
  }

  /// Whether an action writes one check, or one option of a choice with `multiple`.
  static func writesOneToggle(_ action: Value, _ root: Value) -> Bool {
    let fields = action["fields"]?.members ?? []
    let written: [(spec: Value?, value: Value)] =
      (action["value"].map { [(root["value"], $0)] } ?? [])
      + fields.map { (field(at: $0.key, in: root), $0.value) }
    guard written.count == 1, action["children"] == nil, let only = written.first,
      let spec = only.spec
    else { return false }
    let kind = kind(of: spec)
    return kind == "check"
      || (kind == "choice" && spec["multiple"]?.kind == .bool(true) && only.value.string != nil)
  }

  /// The field spec a path names, through children's fields; nil when it names no field spec.
  static func field(at path: String, in root: Value) -> Value? {
    var level = root
    var names = path.split(separator: ".").map(String.init)[...]
    var top = true
    while let name = names.popFirst() {
      if top, name == "value", let value = root["value"] { return names.isEmpty ? value : nil }
      top = false
      if let spec = level["fields"]?[name] { return names.isEmpty ? spec : nil }
      guard let child = level["children"]?[name] else { return nil }
      level = child
    }
    return nil
  }
}
