import UnicordEngine
import UnicordFormat
import UnicordStore

extension BuiltIn {
  /// How a link names this template, `<pack>/<name>` (`spec/format/template.md`, `requires`).
  var reference: String { "\(pack)/\(name)" }

  /// The params a use with `values` asks that have neither a value nor a default, and may not be
  /// left empty: a panel that names one is left out whole. A param not asked is empty, and cuts
  /// only what it would fill (`spec/format/template.md`, Asked only when).
  func unbound(_ values: [String: String]) throws(LibraryError) -> Set<String> {
    let declared = frontmatter["params"]?.members ?? []
    let asked = try askedIf(declared)
    return Set(
      declared.filter { param in
        values[param.key] == nil && param.value["required"]?.bool != false
          && asked[param.key].map { $0.holds(values) } != false
      }.map(\.key))
  }
}

/// What links resolve against in one use (`spec/format/template.md`, Links to other templates):
/// the built-in templates, the folder's definitions as they load, the template used and the name
/// of its new tracker.
struct Links {
  let all: [BuiltIn]
  let folder: LoadedFolder
  let used: String
  let slug: String
  let today: String

  /// The tracker a link in a panel of the template `own` draws: none for a link of another form
  /// than `<pack>/<name>`, to no tracker template or to `own`; the new tracker for the template
  /// used; else the newest tracker made from it.
  func resolve(_ link: String, from own: String) -> String? {
    guard !link.contains("@"), let target = BuiltIn.resolve(link, among: all),
      target.of == "tracker", target.reference != own
    else { return nil }
    return target.reference == used ? slug : Self.newest(made: target.reference, in: folder)
  }

  /// The panels of every other tracker template that name the template used, each settled by its
  /// defaults with every optional param empty and drawing the newest tracker made from it. A
  /// panel that refers to a param with neither a value nor a default is left out, never written
  /// without what the param would fill.
  func offered() -> [(item: String, linked: Bool)] {
    let references = Set(all.filter { $0.of == "tracker" }.map(\.reference)).sorted()
    return references.filter { $0 != used }.flatMap { reference -> [(item: String, linked: Bool)] in
      guard let other = BuiltIn.resolve(reference, among: all),
        let theirs = Self.newest(made: reference, in: folder),
        let values = try? other.values([:], preset: nil, today: today, requiring: false)
      else { return [] }
      guard let unbound = try? other.unbound(values),
        let settled = try? other.settled(values, unbound: unbound)
      else { return [] }
      let items = try? settled.panelItems(
        tracker: theirs, values: values, naming: used, leavingOut: true
      ) { resolve($0, from: reference) }
      return items ?? []
    }
  }

  /// The newest tracker the folder keeps whose `template` names `reference`, at any version: the
  /// one with the latest `created`, then the first by name. An archived tracker (`true` or a
  /// date) is passed over, and so, as the safer reading, is one kept on this Mac (in
  /// `local.nosync/` or with `sync: false`) or sensitive, since a dashboard naming it syncs.
  static func newest(made reference: String, in folder: LoadedFolder) -> String? {
    var found: [(created: String, name: String)] = []
    for file in folder.files where file.type == "tracker" && file.status == .kept {
      let parts = file.path.split(separator: "/")
      guard parts.count == 2, parts[0] == "trackers", let tracker = file.frontmatter,
        let made = tracker["template"]?.string, let name = tracker["name"]?.string,
        made.split(separator: "@", maxSplits: 1).first.map(String.init) == reference,
        tracker["archived"]?.bool != true, tracker["archived"]?.string == nil,
        tracker["sync"]?.bool != false, tracker["sensitivity"]?.string != "sensitive"
      else { continue }
      found.append((tracker["created"]?.string ?? "", name))
    }
    return found.min { ($1.created, $0.name) < ($0.created, $1.name) }?.name
  }
}

extension FolderLibrary {
  /// The data folder's files without the logs: definitions are all a link is resolved and a
  /// panel checked against.
  func definitionFiles() throws(StoreError) -> [String: [UInt8]] {
    try FolderRead.files(data) { path in
      let parts = path.split(separator: "/")
      let at = parts.first == "local.nosync" ? 1 : 0
      return parts.count <= at + 1 || parts[at] != "trackers" || parts.count == at + 2
    }
  }

  /// The panels a use of `template` writes to `target` beside its new tracker `slug`, with
  /// `adding` the files the use writes before them (`spec/format/template.md`, Links to other
  /// templates): its own, each link resolved, then the linked panels other templates offer. A
  /// linked panel the folder would not keep against the trackers it then names, under the target
  /// dashboard's `period`, is left out. `taken` holds every name a new file may not take, and
  /// `values` are the use's, which the template's own panels bind.
  func panels(
    of template: BuiltIn, slug: String, values: [String: String], adding: [String: [UInt8]],
    to target: PanelsTarget, taken: Set<String>, among all: [BuiltIn], today: String
  ) throws(StoreError) -> [String] {
    var files = try definitionFiles()
    let links = Links(
      all: all, folder: FolderLoader.load(files), used: template.reference, slug: slug,
      today: today)
    // The use bound these panels before its batch and refused it if one did not bind; links
    // name trackers here, which no value binds, so each binds as it did then.
    let own =
      (try? template.panelItems(tracker: slug, values: values, leavingOut: true) {
        links.resolve($0, from: template.reference)
      }) ?? []
    let items = own + links.offered()
    files.merge(adding) { _, new in new }
    var period: String?
    if case .dashboard(let name) = target, let bytes = files["dashboards/\(name).md"],
      let node = FileReader.read(bytes, file: "dashboards/\(name).md").frontmatter,
      let member = Value(node).members?.first(where: { $0.key == "period" })
    {
      period = String(
        decoding: bytes[member.keySpan.lowerBound..<member.value.span.upperBound], as: UTF8.self)
    }
    return items.filter {
      !$0.linked || Self.kept($0.item, period: period, in: files, taken: taken)
    }
    .map(\.item)
  }

  /// Whether the folder of `files` keeps a dashboard holding `item` alone, under `period`, with
  /// that panel in it, and the panel's keys agree with each tracker of its `trackers`, as a
  /// panel's `field` and `goal` name what each of its trackers holds, and with each series'
  /// tracker, on scales they can share (`spec/format/dashboard.md`, Panels and Series). The probe
  /// takes a name and an id no file holds, and is never written.
  static func kept(
    _ item: String, period: String?, in files: [String: [UInt8]], taken: Set<String>
  ) -> Bool {
    var name = "template-panel"
    var number = 1
    while taken.contains(name) || files["dashboards/\(name).md"] != nil {
      number += 1
      name = "template-panel-\(number)"
    }
    let texts = files.values.map { String(decoding: $0, as: UTF8.self) }
    var serial = 0
    var id: String {
      let hex = String(serial, radix: 16)
      return "00000000-0000-4000-8000-" + String(repeating: "0", count: 12 - hex.count) + hex
    }
    while texts.contains(where: { $0.contains(id) }) { serial += 1 }
    let path = "dashboards/\(name).md"
    var probe = files
    probe[path] = Array(
      ("---\nunicord: 1\ntype: dashboard\nid: \"\(id)\"\nname: \(name)\n"
        + (period.map { $0 + "\n" } ?? "") + "panels:\n" + indented([item], by: "  ") + "\n---\n")
        .utf8)
    let loaded = FolderLoader.load(probe)
    guard let dashboard = loaded[path]?.frontmatter,
      let panels = dashboard["panels"]?.items, panels.count == 1
    else { return false }
    let registry = loaded["registry.md"]?.frontmatter
    let panel = panels[0]
    let listed = panel["trackers"]?.items?.compactMap(\.string) ?? []
    let names =
      [panel["tracker"]?.string].compactMap { $0 } + listed
      + (panel["series"]?.items ?? []).compactMap { $0["tracker"]?.string }
    var rules: [String: TrackerRules] = [:]
    for name in names where rules[name] == nil {
      guard
        let tracker = loaded.files.first(where: {
          $0.type == "tracker" && $0.status == .kept && $0.frontmatter?["name"]?.string == name
        })?.frontmatter
      else { return false }
      rules[name] = TrackerRules(tracker, registry: registry)
    }
    guard let first = names.first.flatMap({ rules[$0] }) else { return false }
    // Each series read against its own tracker, and each of `trackers` holding the panel's
    // `field` and `goal` itself.
    let leavingOut: Set = ["panel_invalid", "panel_axis_mismatch", "link_unresolved"]
    let checked =
      [Panel(panel, dashboardPeriod: dashboard["period"], rules: first, trackers: rules)]
      + listed.compactMap { rules[$0] }.map {
        Panel(panel, dashboardPeriod: dashboard["period"], rules: $0)
      }
    return checked.allSatisfy { leavingOut.isDisjoint(with: $0.problems) }
  }
}

extension BuiltIn {
  /// The edits that write each link in `panel`'s series, `tracker: {template: <pack>/<name>}`, as
  /// the tracker `resolve` gives for it, with the templates they name; nil when `resolve` gives
  /// none for one, which leaves the panel out (`spec/format/template.md`, Links to other
  /// templates; `spec/format/dashboard.md`, Series). A series' tracker written by name is kept.
  func seriesLinks(_ panel: Value, resolve: (String) -> String?)
    -> (edits: [(range: Range<Int>, text: String)], links: [String])?
  {
    var edits: [(range: Range<Int>, text: String)] = []
    var links: [String] = []
    for item in panel["series"]?.items ?? [] {
      guard let member = item.members?.first(where: { $0.key == "tracker" }),
        let link = Self.link(member.value)
      else { continue }
      guard let name = resolve(link) else { return nil }
      links.append(link)
      edits.append((valueRange(member), " " + name))
    }
    return (edits, links)
  }
}
