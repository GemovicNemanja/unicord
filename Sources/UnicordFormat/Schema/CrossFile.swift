/// Stage 7, cross-file (`PLAN.md` §3.11): the identity checks, then every reference a file holds
/// resolved among the files they kept, each problem leaving out the unit that holds it
/// (`spec/format/identity.md`, `collection.md`, `dashboard.md`, `device.md`; `fields.md`, link).
struct CrossFile {
  var files: [FolderEntry]
  private(set) var references: References
  /// Each file's type and name once the identity checks ran, which nothing later changes, so a
  /// check that reads other files never copies them.
  let heads: [(type: String?, name: String?)]

  /// The codes reported on a file as a whole, at no member.
  static let wholeFile: Set<DiagnosticCode> = [.basenameCollision, .logFolderStale]

  /// The identity types a link may point at, for telling a target of another kind from none.
  static let anyTarget: Set = ["tracker", "collection", "library", "dashboard"]

  /// The files after stage 7, in the order given. The checks read the files sorted by path, and
  /// every definition's link targets before any item or panel reads its fields, so the result
  /// never depends on the order the files come in.
  static func check(_ files: [FolderEntry]) -> [FolderEntry] {
    let order = files.indices.sorted {
      files[$0].path.utf8.lexicographicallyPrecedes(files[$1].path.utf8)
    }
    var sorted = order.map { files[$0] }
    Identity.check(&sorted)
    var stage = CrossFile(
      files: sorted, references: References(sorted), heads: sorted.map { ($0.type, $0.name) })
    for index in stage.files.indices where stage.files[index].kept {
      if let type = stage.files[index].type, type == "tracker" || type == "collection" {
        stage.linkTargets(index)
      }
    }
    let collections = stage.itemCollections()
    for index in stage.files.indices where stage.files[index].kept {
      switch stage.files[index].type {
      case "library": stage.item(index, collections)
      case "dashboard": stage.dashboard(index)
      case "device": stage.device(index)
      default: break
      }
    }
    stage.parents()
    var result = files
    for (position, original) in order.enumerated() { result[original] = stage.files[position] }
    return result
  }

  // MARK: References

  /// Resolves the reference written at `pointer` in a file and reports what its resolution says,
  /// leaving out `unit` when it resolves to nothing. A name of a file outside `types` that
  /// `wrongTarget` takes is `link_target_wrong` instead of `link_unresolved`. `rewrite` writes the
  /// current name in the form the place takes, for the fix of a former name or an alias.
  @discardableResult
  mutating func resolve(
    _ file: Int, _ pointer: [String], text: String? = nil, types: Set<String>,
    accept: (Int) -> Bool = { _ in true }, wrongTarget: Set<String>? = nil, unit: [String],
    rewrite: (String) -> String = { $0 }
  ) -> Int? {
    guard let value = files[file].at(pointer), let written = text ?? value.string else {
      return nil
    }
    switch references.resolve(written, types: types, accept: accept) {
    case .resolved(let target, let step):
      if step != .name, let name = files[target].name {
        let fix = Fix(safety: .safe, edits: [Fix.Edit(span: value.span, text: rewrite(name))])
        let code: DiagnosticCode = step == .formerName ? .linkViaFormerName : .linkViaAlias
        files[file].report(code, pointer, fix: fix)
      }
      return target
    case .ambiguous:
      files[file].report(.linkAmbiguous, pointer, leavingOut: unit)
    case .unresolved:
      var code = DiagnosticCode.linkUnresolved
      if let wrongTarget, case .resolved = references.resolve(written, types: wrongTarget) {
        code = .linkTargetWrong
      }
      files[file].report(code, pointer, leavingOut: unit)
    }
    return nil
  }

  // MARK: Link fields

  /// Every link field's `to` in a definition, at every level.
  mutating func linkTargets(_ file: Int) {
    guard let type = files[file].type else { return }
    for (pointer, spec) in Self.fieldSpecs(files[file], at: []) {
      guard spec["kind"]?.string == "link" else { continue }
      let to = pointer + ["to"]
      let unit = SchemaBind.smallestUnit(to, type: type)
      if files[file].at(to)?.string != nil {
        target(file, to, unit: unit)
      } else {
        for item in files[file].items(at: to) {
          target(file, to + [String(item.index)], unit: unit)
        }
      }
    }
  }

  /// One target of `to`: a collection's name, `tracker` or `entry`, or one of them naming a
  /// tracker after a colon.
  private mutating func target(_ file: Int, _ pointer: [String], unit: [String]) {
    guard let text = files[file].at(pointer)?.string, text != "tracker", text != "entry" else {
      return
    }
    for prefix in ["tracker:", "entry:"] where text.hasPrefix(prefix) {
      resolve(
        file, pointer, text: String(text.dropFirst(prefix.count)), types: ["tracker"],
        wrongTarget: Self.anyTarget, unit: unit, rewrite: { prefix + $0 })
      return
    }
    resolve(file, pointer, types: ["collection"], wrongTarget: Self.anyTarget, unit: unit)
  }

  /// The field specs of a definition at a level and below, by pointer: `value`, `fields`, each
  /// child's, and a list's `of`.
  static func fieldSpecs(_ file: FolderEntry, at level: [String]) -> [([String], Value)] {
    var specs: [([String], Value)] = []
    func add(_ pointer: [String]) {
      guard let spec = file.at(pointer) else { return }
      specs.append((pointer, spec))
      if spec["kind"]?.string == "list", file.at(pointer + ["of"]) != nil { add(pointer + ["of"]) }
    }
    if level.isEmpty, file.at(["value"]) != nil { add(["value"]) }
    for member in file.members(at: level + ["fields"]) { add(level + ["fields", member.key]) }
    for child in file.members(at: level + ["children"]) {
      specs += fieldSpecs(file, at: level + ["children", child.key])
    }
    return specs
  }

  // MARK: Items

  /// The collection each item names, once it resolves (`spec/format/collection.md`, Items).
  mutating func itemCollections() -> [Int: Int] {
    var collections: [Int: Int] = [:]
    for index in files.indices where files[index].kept && files[index].type == "library" {
      guard
        let collection = resolve(index, ["collection"], types: ["collection"], unit: ["collection"])
      else {
        if files[index].isRemoved(["collection"]) { files[index].leftOut = true }
        continue
      }
      collections[index] = collection
      let folder = files[index].folders.dropFirst().first
      if let name = files[collection].name, let folder, !sameName(folder, name) {
        files[index].report(.itemCollectionMismatch, ["collection"])
      }
    }
    references = References(files)
    return collections
  }

  /// An item's keys against its collection's fields, its units, and its link values.
  mutating func item(_ file: Int, _ collections: [Int: Int]) {
    guard let collection = collections[file] else { return }
    let owner = files[collection]
    let fields = owner.members(at: ["fields"])
    var known = Set(Self.itemKeys)
    for field in fields { known.insert(field.key) }
    for child in owner.members(at: ["children"]) { known.insert(child.key) }
    for spec in fields + owner.members(at: ["children"]) {
      for former in spec.value["former_names"]?.items ?? [] {
        if let name = former.string { known.insert(name) }
      }
    }
    for member in files[file].members(at: []) where !known.contains(member.key) {
      switch KeyClass.of(member.key, allowed: known.sorted(), reserved: []) {
      case .typo(let suggestion):
        let rename = Fix(
          safety: .offered, edits: [Fix.Edit(span: member.keySpan, text: suggestion)])
        files[file].report(.fieldUnknown, [member.key], fix: rename, leavingOut: [member.key])
      case .known, .reserved, .newer:
        files[file].report(.itemFieldUndeclared, [member.key], leavingOut: [member.key])
      }
    }
    if owner.at(["item_units"])?.kind != .bool(true) {
      for key in ["units", "convert"] where files[file].at([key]) != nil {
        files[file].report(.itemUnitsNotAllowed, [key], leavingOut: [key])
      }
    }
    for field in fields where field.value["kind"]?.string == "link" {
      linkValue(file, [field.key], spec: field.value, collections)
    }
  }

  /// The item keys, the same for every item (`spec/format/item.schema.json`).
  static let itemKeys: [String] =
    (SpecDocuments.documents["item.schema.json"]?["properties"]?.object ?? [:]).keys.sorted()

  /// A link value: a slug, or `slug#^<id>` for an entry, among the files its `to` takes.
  private mutating func linkValue(
    _ file: Int, _ pointer: [String], spec: Value, _ collections: [Int: Int]
  ) {
    guard let text = files[file].at(pointer)?.string else { return }
    let targets = (spec["to"]?.string.map { [$0] } ?? spec["to"]?.items?.compactMap(\.string)) ?? []
    var collectionNames: [String] = []
    var trackers: [String]? = []
    for target in targets {
      if target == "tracker" || target == "entry" {
        trackers = nil
      } else if let colon = target.firstIndex(of: ":") {
        trackers?.append(String(target[target.index(after: colon)...]))
      } else {
        collectionNames.append(target)
      }
    }
    let accepted = Set(
      collectionNames.compactMap { name -> Int? in
        guard case .resolved(let found, _) = references.resolve(name, types: ["collection"]) else {
          return nil
        }
        return found
      })
    let slug = text.components(separatedBy: "#^").first ?? text
    let suffix = String(text.dropFirst(slug.count))
    let heads = self.heads
    let accept = { (index: Int) -> Bool in
      switch heads[index].type {
      case "library": collections[index].map(accepted.contains) ?? false
      case "tracker":
        trackers.map { names in names.contains { sameName(heads[index].name ?? "", $0) } } ?? true
      default: false
      }
    }
    var types: Set<String> = collectionNames.isEmpty ? [] : ["library"]
    if trackers == nil || trackers?.isEmpty == false { types.insert("tracker") }
    resolve(
      file, pointer, text: slug, types: types, accept: accept, wrongTarget: Self.anyTarget,
      unit: pointer, rewrite: { $0 + suffix })
  }

  /// Each item's `parent`, an item of any collection, and the loops parents make
  /// (`spec/format/collection.md`, Items).
  mutating func parents() {
    var parent: [Int: Int] = [:]
    for index in files.indices where files[index].kept && files[index].type == "library" {
      if let found = resolve(index, ["parent"], types: ["library"], unit: ["parent"]) {
        parent[index] = found
      }
    }
    // Each item has one parent, so one walk from each item not yet reached finds every loop, and
    // marks what it passes so no item is walked twice.
    var inLoop: Set<Int> = []
    var done: Set<Int> = []
    for start in parent.keys.sorted() where !done.contains(start) {
      var path: [Int] = []
      var onPath: [Int: Int] = [:]
      var current: Int? = start
      while let node = current, !done.contains(node) {
        if let at = onPath[node] {
          inLoop.formUnion(path[at...])
          break
        }
        onPath[node] = path.count
        path.append(node)
        current = parent[node]
      }
      done.formUnion(path)
    }
    for index in inLoop.sorted() {
      files[index].report(.parentCycle, ["parent"], leavingOut: ["parent"])
    }
  }

  // MARK: Dashboards

  /// Each panel's trackers and each of its series' trackers, and its `field` and each series'
  /// path under a former name (`spec/format/dashboard.md`, Checks). A series' path is a path of
  /// its own tracker, else of the panel's.
  mutating func dashboard(_ file: Int) {
    for panel in files[file].items(at: ["panels"]) {
      let at = ["panels", String(panel.index)]
      let named = files[file].at(at + ["tracker"]) == nil ? [] : [at + ["tracker"]]
      let pointers =
        named
        + files[file].items(at: at + ["trackers"]).map {
          at + ["trackers", String($0.index)]
        }
      let trackers = pointers.compactMap { resolve(file, $0, types: ["tracker"], unit: at) }
      // Each path with the trackers it reads; the panel's `field` is read by every series that
      // writes no path of its own.
      var paths: [([String], [Int])] = [(at + ["field"], trackers)]
      for item in files[file].items(at: at + ["series"]) {
        let pointer = at + ["series", String(item.index)]
        var own = trackers
        if files[file].at(pointer + ["tracker"]) != nil {
          guard let found = resolve(file, pointer + ["tracker"], types: ["tracker"], unit: at)
          else { continue }
          own = [found]
        }
        let path = item.value.string != nil ? pointer : pointer + ["field"]
        if files[file].at(path) != nil { paths.append((path, own)) } else { paths[0].1 += own }
      }
      guard !files[file].isRemoved(at) else { continue }
      for (pointer, readers) in paths { formerPath(file, pointer, readers) }
    }
  }

  /// The path at `pointer` under a former name of the first of `trackers` that has one.
  private mutating func formerPath(_ file: Int, _ pointer: [String], _ trackers: [Int]) {
    guard let path = files[file].at(pointer)?.string else { return }
    for tracker in trackers {
      guard let current = Self.currentPath(path, in: files[tracker]), current != path else {
        continue
      }
      let span = files[file].at(pointer)?.span ?? 0..<0
      let fix = Fix(safety: .safe, edits: [Fix.Edit(span: span, text: current)])
      files[file].report(.pathViaFormerName, pointer, fix: fix)
      return
    }
  }

  /// A path of a tracker with each name written under a former name replaced by the current one;
  /// nil when a name is neither. Names past a field are its value's, and are kept as written.
  static func currentPath(_ path: String, in tracker: FolderEntry) -> String? {
    var level: [String]? = []
    var names: [String] = []
    for segment in path.split(separator: ".", omittingEmptySubsequences: false).map(String.init) {
      guard let at = level else {
        names.append(segment)
        continue
      }
      let groups = ["fields", "computed"] + (at.isEmpty ? ["metrics"] : []) + ["children"]
      let members = groups.flatMap { group in tracker.members(at: at + [group]).map { (group, $0) }
      }
      let found =
        members.first { sameName($0.1.key, segment) }
        ?? members.first { member in
          (member.1.value["former_names"]?.items ?? []).contains { $0.string == segment }
        }
      guard let (group, member) = found else {
        guard at.isEmpty, segment == "value" else { return nil }
        names.append(segment)
        level = nil
        continue
      }
      names.append(member.key)
      level = group == "children" ? at + ["children", member.key] : nil
    }
    return names.joined(separator: ".")
  }

  // MARK: Devices

  /// The device slug a device file is named by (`spec/format/layout.json`, placeholders).
  static let deviceSlug = SpecDocuments.regex(
    "^"
      + ((SpecDocuments.documents["layout.json"]?["placeholders"]?["device"]?.string) ?? "$^")
      + "$")

  /// A device file whose `device` is not the slug it is named by (`spec/format/device.md`).
  mutating func device(_ file: Int) {
    let slug = files[file].basename
    let named = Self.deviceSlug?.matchesWhole(slug) ?? false
    if !named || files[file].at(["device"])?.string.map({ sameName($0, slug) }) != true {
      files[file].report(.deviceFileMismatch, ["device"])
    }
  }
}
