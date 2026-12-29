import Foundation
import Observation
import UnicordService

/// A template as the Templates window shows it, already in words.
public struct GalleryTemplate: Identifiable, Equatable, Sendable {
  /// The template's reference, such as `health/water@1`, which `useTemplate` takes.
  public let id: String
  public let title: String
  public let summary: String
  public let icon: String?
  /// The pack it belongs to, by its folder's name, and that pack's title.
  public let pack: String
  public let packTitle: String
  public let params: [GalleryParam]
  /// The amounts its tracker logs with one tap, as written in the file.
  public let presets: [String]
  /// Up to two lines it logs, as written in the file.
  public let examples: [String]
  /// Its place among every template, which picks its data hue when it names no colour.
  public let place: Int
  /// The colour its tracker takes, one of the format's eight, or nil.
  public var color: String? = nil
  /// For a preset, the template it starts from; nil for a template.
  public var presetOf: String? = nil
  /// Whether it brings panels for a dashboard.
  public var bringsPanels = false
}

/// One value a template asks for when it is used.
public struct GalleryParam: Identifiable, Equatable, Sendable {
  /// The parameter's name, which `useTemplate` takes.
  public let id: String
  public let label: String
  /// The default as written; nil when the person must give a value.
  public let defaultValue: String?
  /// The field kind the value is checked as, such as `quantity` or `time`.
  public let kind: String?
  /// The unit a bare number is in.
  public let unit: String?
  /// The values a choice takes, in order.
  public let options: [String]
  /// The template's one sentence explaining it.
  public var help: String? = nil
  /// The period of the goal it sets, such as `day`, when it is a goal's threshold.
  public var period: String? = nil
  /// Whether it may be left empty, which leaves out what it would fill.
  public var optional = false
  /// The words each option shows, in the order of `options`; empty to show the options as written.
  public var optionLabels: [String] = []
  /// The condition on an earlier value under which it is asked; nil when always.
  public var askIf: TemplateCondition? = nil

  /// The words `option` shows.
  public func label(of option: String) -> String {
    guard let index = options.firstIndex(of: option), index < optionLabels.count else {
      return option
    }
    return optionLabels[index]
  }

  /// Whether the template has no default for it and it may not be left empty.
  public var required: Bool { defaultValue == nil && !optional }
  /// Whether it is a yes-or-no, which the sheet shows as a switch under More options.
  public var isOption: Bool { ["check", "boolean"].contains(kind ?? "") }
}

extension GalleryTemplate {
  /// The values the sheet asks first: every one that is not a yes-or-no and is not asked under a
  /// switch.
  public var questions: [GalleryParam] {
    params.filter { !$0.isOption && underSwitch($0) == nil }
  }
  /// The yes-or-no values under More options, each a switch in a plain sentence.
  public var options: [GalleryParam] { params.filter(\.isOption) }

  /// The values asked under the switch `option`, in the template's order: each whose chain of
  /// conditions reaches `option` before any other switch.
  public func revealed(by option: GalleryParam) -> [GalleryParam] {
    params.filter { !$0.isOption && underSwitch($0)?.id == option.id }
  }

  /// The nearest switch a chain of conditions starting at `param` names, such as the switch a
  /// schedule's days are asked under; nil for a value asked under no switch.
  func underSwitch(_ param: GalleryParam) -> GalleryParam? {
    var current = param
    var seen: Set<String> = [param.id]
    while let name = current.askIf?.name, let next = params.first(where: { $0.id == name }),
      seen.insert(name).inserted
    {
      if next.isOption { return next }
      current = next
    }
    return nil
  }

  /// Each value's default as written, by name.
  public var defaults: [String: String] {
    Dictionary(params.compactMap { param in param.defaultValue.map { (param.id, $0) } }) { a, _ in a
    }
  }

  /// The values asked with `values` typed, by name: in the template's order, each whose condition
  /// holds once every value not asked is empty, as a use settles them
  /// (`spec/format/template.md`, Asked only when).
  public func asked(_ values: [String: String]) -> Set<String> {
    var settled: [String: String] = [:]
    var asked: Set<String> = []
    for param in params {
      if let condition = param.askIf, !condition.holds(settled) { continue }
      asked.insert(param.id)
      settled[param.id] = values[param.id]?.trimmingCharacters(in: .whitespaces)
    }
    return asked
  }
  /// The template's file among the built-in packs, `<pack>/<name>.md`, from its reference.
  public var file: String {
    let name = id.split(separator: "/").last.map { String($0.prefix { $0 != "@" }) } ?? id
    return "\(pack)/\(name).md"
  }
}

/// One pack of templates, in the library's order.
public struct GalleryPack: Identifiable, Equatable, Sendable {
  public let id: String
  public let title: String
  public let summary: String?
  public let icon: String?
  public let templates: [GalleryTemplate]
}

/// What the open template's setup holds: the template, the value typed for each parameter, and
/// how the last try went.
public struct TemplateSheet: Equatable, Sendable {
  public let template: GalleryTemplate
  public var values: [String: String]
  public var panelsTo: String?
  public var error: String?
  public var busy = false
  /// Whether More options is open.
  public var moreOpen = false
  /// Whether the customise prompt was copied since the template opened.
  public var promptCopied = false
  /// Whether the panels the template brings are added to a dashboard, and to which one, by name;
  /// nil makes a new one.
  public var addsPanels = true
}

/// A dashboard a template's panels can be added to.
public struct DashboardChoice: Identifiable, Equatable, Sendable {
  public let id: String
  public let title: String
}

/// The Templates window's state over one library: the packs and templates `template_list` lists,
/// in its order; the pack chips and the search that filter the grid; the template open in place of
/// the grid, with its setup and its preview; and each card's preview. Using a template calls the
/// library's `useTemplate`, as `template_use` and `unicord template use` do. Every preview comes
/// from the previewer, never from the person's folder. Views only draw what it holds.
@MainActor @Observable public final class TemplatesModel {
  /// The window's width in points, as the "Templates V2" artboards draw it.
  public static let width: CGFloat = 1200
  /// The shortest the window is, and how tall it opens when the screen has room.
  static let minHeight: CGFloat = 720
  public static let height: CGFloat = 900
  /// How many cards share a row of the grid.
  static let columns = 4
  /// The search field's width.
  static let searchWidth: CGFloat = 260
  /// The widest the setup form grows, and the width of the dashboard pane beside it.
  static let formWidth: CGFloat = 600
  static let dashboardWidth: CGFloat = 440
  /// The column of the setup's labels.
  static let labelWidth: CGFloat = 96
  /// The width of a field for a number.
  static let numberFieldWidth: CGFloat = 80
  /// How many days of example lines a template's preview is logged over: a month, which its
  /// longest daily panel shows.
  static let previewDays = 30

  public private(set) var packs: [GalleryPack] = []
  /// Every preset, which the setup of its template offers as a place to start.
  public private(set) var presets: [GalleryTemplate] = []
  /// The words in the search field; changing them returns to the grid.
  public var query = "" {
    didSet { if query != oldValue { back() } }
  }
  /// The packs whose chips are on; none on shows every pack.
  public private(set) var chosenPacks: Set<String> = []
  /// The template open in place of the grid, with what is typed for it; nil shows the grid.
  public private(set) var sheet: TemplateSheet?
  /// The dashboards in the folder, the menu's first, which a template's panels can go to.
  public private(set) var dashboards: [DashboardChoice] = []
  /// The last tracker added from the window, in words, until the next action.
  public private(set) var added: String?
  /// Each template's preview at its defaults, by reference, which its card draws.
  public private(set) var cards: [String: TemplatePreview] = [:]
  /// The open template's preview as the menu draws it, recomputed as its answers change.
  public private(set) var menu: MenuModel?

  @ObservationIgnored private let library: any Library
  @ObservationIgnored private let folder: URL?
  @ObservationIgnored private let locale: Locale
  @ObservationIgnored private let timeZone: TimeZone
  @ObservationIgnored private let now: @Sendable () -> Date
  @ObservationIgnored private let previewer: (@Sendable (PreviewRequest) async -> TemplatePreview?)?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var previewing: Task<Void, Never>?
  @ObservationIgnored public private(set) var pending: [Task<Void, Never>] = []

  /// A model over `library`, whose built-in templates are the packs in `folder`, writing and
  /// reading numbers as `locale` does; `preview` computes what a template would show, with no
  /// previews when nil.
  public init(
    library: any Library, folder: URL? = nil, locale: Locale = .autoupdatingCurrent,
    timeZone: TimeZone = .autoupdatingCurrent, now: @escaping @Sendable () -> Date = { Date() },
    preview: (@Sendable (PreviewRequest) async -> TemplatePreview?)? = nil
  ) {
    self.library = library
    self.folder = folder
    self.locale = locale
    self.timeZone = timeZone
    self.now = now
    self.previewer = preview
  }

  /// Reads the templates again, keeping the chips and the open template while they still exist,
  /// and starts the preview of each card that has none.
  public func refresh() async {
    let summaries = await library.templates()
    dashboards = await library.dashboards().map { DashboardChoice(id: $0.name, title: $0.title) }
    packs = Self.packs(summaries)
    presets = Self.presets(summaries, in: packs)
    chosenPacks.formIntersection(packs.map(\.id))
    if let open = sheet?.template.id, !(templates + presets).contains(where: { $0.id == open }) {
      back()
    }
    guard let previewer else { return }
    let requests = templates.filter { cards[$0.id] == nil }.map { template in
      PreviewRequest(
        template: template.id, params: Self.params(template, template.defaults, standIns: true),
        lines: template.examples, days: 7, week: true)
    }
    guard !requests.isEmpty else { return }
    pending.append(
      Task { [weak self] in
        let found = await withTaskGroup(of: (String, TemplatePreview?).self) { group in
          for request in requests { group.addTask { (request.template, await previewer(request)) } }
          var found: [String: TemplatePreview] = [:]
          for await (id, preview) in group { found[id] = preview }
          return found
        }
        self?.cards.merge(found) { _, new in new }
      })
  }

  /// Every template, pack after pack.
  public var templates: [GalleryTemplate] { packs.flatMap(\.templates) }

  /// The templates the grid shows: those of the packs whose chips are on, or of every pack, that
  /// match the search by title, summary or pack, ignoring case and accents.
  public var shown: [GalleryTemplate] {
    let words = query.trimmingCharacters(in: .whitespaces)
    return templates.filter { template in
      (chosenPacks.isEmpty || chosenPacks.contains(template.pack))
        && (words.isEmpty
          || [template.title, template.summary, template.packTitle].contains {
            $0.range(of: words, options: [.caseInsensitive, .diacriticInsensitive]) != nil
          })
    }
  }

  /// Whether a chip or the search narrows the grid, so Clear has something to clear.
  public var filtered: Bool {
    !chosenPacks.isEmpty || !query.trimmingCharacters(in: .whitespaces).isEmpty
  }

  /// The count in the top row: "7 of 11 templates" while filtered, else "11 templates".
  public var countLine: String {
    guard filtered else { return Self.templateWords(templates.count) }
    let count = shown.count
    let total = String(templates.count)
    return tr("\(count) of \(total) templates")
  }

  static func templateWords(_ count: Int) -> String {
    count == 1 ? tr("1 template") : tr("\(count) templates")
  }

  /// Turns the chip of the pack `id` on or off, and returns to the grid.
  public func togglePack(_ id: String) {
    if chosenPacks.remove(id) == nil { chosenPacks.insert(id) }
    back()
  }

  /// Turns every chip off and empties the search.
  public func clear() {
    chosenPacks = []
    query = ""
    back()
  }

  /// The words beside the back chip: the template's pack and how many templates it holds.
  public func packLine(_ template: GalleryTemplate) -> String {
    let count = packs.first { $0.id == template.pack }?.templates.count ?? 0
    return "\(template.packTitle) · \(Self.templateWords(count))"
  }

  /// The prompt "Customize with your agent" puts on the pasteboard: the template by its
  /// reference and its file, and never a tracker's name or anything logged.
  public func customizePrompt(_ template: GalleryTemplate) -> String {
    let file = folder?.appending(path: template.file).path ?? template.file
    return tr(
      "Make me a Unicord tracker from the built-in template \(template.id), the file \(file). Ask me what to change first, then create it with Unicord’s tools."
    )
  }

  /// The customise prompt of the open template, marked copied, for the window to put on the
  /// pasteboard.
  public func customize() -> String? {
    guard let template = sheet?.template else { return nil }
    sheet?.promptCopied = true
    return customizePrompt(template)
  }

  /// The presets the setup of `template` offers: its own, or for a preset its template's.
  public func presets(of template: GalleryTemplate) -> [GalleryTemplate] {
    let base = template.presetOf ?? template.id
    return presets.filter { $0.presetOf == base }
  }

  /// Opens `id`, a template or a preset, in place of the grid: each value prefilled with its
  /// default and each switch with no default off, More options closed, and its preview started.
  public func open(_ id: String) {
    guard let template = (templates + presets).first(where: { $0.id == id }) else { return }
    added = nil
    menu = nil
    sheet = TemplateSheet(
      template: template,
      values: Dictionary(
        uniqueKeysWithValues: template.params.map { param in
          (
            param.id,
            param.defaultValue.map { shown($0, kind: param.kind) }
              ?? (param.isOption ? "false" : "")
          )
        }),
      panelsTo: dashboards.first { $0.id == Self.ownDashboard }?.id ?? dashboards.first?.id)
    repreview()
  }

  /// Returns to the grid; nothing typed is kept.
  public func back() {
    guard sheet != nil else { return }
    sheet = nil
    menu = nil
    generation += 1
    previewing?.cancel()
  }

  /// The name of the dashboard a template's panels go to by default, made the first time.
  static let ownDashboard = "my-trackers"

  /// The words for where the panels go: the chosen dashboard's title, or the title a new one
  /// takes.
  public var panelsTitle: String {
    dashboards.first { $0.id == sheet?.panelsTo }?.title ?? tr("My trackers")
  }

  /// Whether the dashboard the panels go to is made by the use.
  public var panelsMakeDashboard: Bool { sheet?.panelsTo == nil }

  /// Turns adding the template's panels on or off.
  public func togglePanels() {
    sheet?.addsPanels.toggle()
    repreview()
  }

  /// Adds the template's panels to the dashboard named `name`.
  public func addPanels(to name: String) {
    guard dashboards.contains(where: { $0.id == name }) else { return }
    sheet?.panelsTo = name
  }

  /// Where a use writes the template's panels: nowhere when it brings none or the switch is off,
  /// else the chosen dashboard, else a new one, "My trackers".
  var panelsTarget: PanelsTarget {
    guard let sheet, sheet.template.bringsPanels, sheet.addsPanels else { return .none }
    return sheet.panelsTo.map { .dashboard($0) } ?? .create(title: tr("My trackers"))
  }

  /// A default as the setup shows it: a number in the person's own way, "2,000", anything else as
  /// the file writes it.
  func shown(_ value: String, kind: String?) -> String {
    guard Self.numbers.contains(kind ?? ""), let number = Double(value) else { return value }
    return number.formatted(.number.locale(locale))
  }

  /// A typed value as `useTemplate` reads it: a number written the person's way, "2,000", as the
  /// format writes it, "2000"; anything else, such as an amount with its unit, as typed.
  func typed(_ value: String, kind: String?) -> String {
    // A list's members are written as option words: "Back pain" is `back_pain`.
    if kind == "list" {
      return value.split(separator: ",").map {
        $0.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(
          of: " ", with: "_")
      }.joined(separator: ",")
    }
    // A word, such as a unit, keeps the value as typed: the number parser would drop it.
    guard Self.numbers.contains(kind ?? ""), !value.contains(where: \.isLetter),
      let number = try? Double(value, format: .number.locale(locale))
    else { return value }
    return number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
  }

  /// The kinds whose value is a bare number, which the setup groups as the person's numbers are.
  static let numbers: Set<String> = ["quantity", "count", "scale"]

  /// Opens or closes More options.
  public func toggleMore() { sheet?.moreOpen.toggle() }

  /// Turns the yes-or-no `param` on or off.
  public func toggle(_ param: String) {
    guard let sheet else { return }
    set(param, to: sheet.values[param] == "true" ? "false" : "true")
  }

  /// Types `value` for the parameter `param`, and recomputes the preview.
  public func set(_ param: String, to value: String) {
    guard sheet?.values[param] != value else { return }
    sheet?.values[param] = value
    repreview()
  }

  /// Escape: returns to the grid, then empties the search, and says whether it did either. With
  /// neither the window closes.
  public func escape() -> Bool {
    if sheet != nil {
      back()
    } else if !query.isEmpty {
      query = ""
    } else {
      return false
    }
    return true
  }

  /// The values a use sends: each asked value typed, in the format's way; a value left empty
  /// keeps the template's default. With `standIns`, a value the person must give and has not
  /// yet is the template's title, so a preview can be drawn before it is typed.
  static func params(_ template: GalleryTemplate, _ values: [String: String], standIns: Bool)
    -> [String: String]
  {
    var params: [String: String] = [:]
    let asked = template.asked(values)
    for param in template.params where asked.contains(param.id) {
      let value = (values[param.id] ?? "").trimmingCharacters(in: .whitespaces)
      if !value.isEmpty {
        params[param.id] = value
      } else if standIns, param.required {
        params[param.id] = template.title
      }
    }
    return params
  }

  /// The values the open template sends, each typed as `useTemplate` reads it.
  func typedParams(_ sheet: TemplateSheet, standIns: Bool) -> [String: String] {
    var params: [String: String] = [:]
    for (name, value) in Self.params(sheet.template, sheet.values, standIns: standIns) {
      params[name] = typed(value, kind: sheet.template.params.first { $0.id == name }?.kind)
    }
    return params
  }

  /// Starts computing the open template's preview with what is typed now; a newer one replaces
  /// it, and one that cannot be drawn keeps the last that could.
  func repreview() {
    guard let sheet, let previewer else { return }
    generation += 1
    let mark = generation
    let request = PreviewRequest(
      template: sheet.template.id, params: typedParams(sheet, standIns: true),
      lines: sheet.template.examples, days: Self.previewDays,
      dashboard: panelsTarget == .none ? nil : panelsTitle)
    let (now, timeZone, locale) = (now, timeZone, locale)
    previewing?.cancel()
    let task = Task { [weak self] in
      guard let preview = await previewer(request), self?.generation == mark else { return }
      let menu = MenuModel(
        library: MemoryLibrary(trackers: preview.trackers, dashboards: preview.dashboards),
        now: now, timeZone: timeZone, locale: locale)
      await menu.refresh()
      guard let self, generation == mark else { return }
      // What was shown stays shown while the answers change.
      for tracker in self.menu?.revealed ?? [] where !menu.revealed.contains(tracker) {
        menu.toggleReveal(tracker)
      }
      self.menu = menu
    }
    previewing = task
    pending.append(task)
  }

  /// Whether the open template's tracker is sensitive, as its preview says.
  public var openSensitive: Bool {
    guard let id = sheet?.template.id else { return false }
    return (menu?.rows.contains(where: \.sensitive) ?? false) || cards[id]?.sensitive == true
  }

  /// Adds the open template as a tracker with what was typed. On success the grid shows again
  /// and says what was added; on failure the template stays open with the reason.
  public func add() {
    guard var sheet, !sheet.busy else { return }
    let params = typedParams(sheet, standIns: false)
    sheet.busy = true
    sheet.error = nil
    self.sheet = sheet
    let template = sheet.template
    let library = library
    let panels = panelsTarget
    pending.append(
      Task { [weak self] in
        do throws(LibraryError) {
          _ = try await library.useTemplate(template.id, params: params, panels: panels)
          guard let self else { return }
          self.back()
          self.added =
            panels == .none
            ? tr("Added \(template.title). It’s in Today in the menu.")
            : tr("Added \(template.title). It’s in Today in the menu, with its charts.")
          await self.refresh()
        } catch {
          guard let self else { return }
          self.sheet?.busy = false
          self.sheet?.error = Self.message(error, template: template)
        }
      })
  }

  /// Waits until every write and preview started from the window has finished.
  public func settle() async {
    while let next = pending.first {
      await next.value
      pending.removeFirst()
    }
  }

  // MARK: - Words

  /// Why adding failed, naming a value the sheet asks for by its label, as the sheet shows it.
  static func message(_ error: LibraryError, template: GalleryTemplate) -> String {
    if case .invalidArguments(let name) = error,
      let param = template.params.first(where: { $0.id == name })
    {
      return MenuModel.message(.invalidArguments(param.label))
    }
    return MenuModel.message(error)
  }

  /// The packs of the templates `summaries` lists, each template with its place among them;
  /// presets are left to `presets(_:)`.
  static func packs(_ summaries: [TemplateSummary]) -> [GalleryPack] {
    var order: [String] = []
    var byPack: [String: [GalleryTemplate]] = [:]
    var first: [String: TemplateSummary] = [:]
    for (place, summary) in summaries.filter({ $0.presetOf == nil }).enumerated() {
      if byPack[summary.pack] == nil {
        order.append(summary.pack)
        first[summary.pack] = summary
      }
      byPack[summary.pack, default: []].append(template(summary, place: place))
    }
    return order.map { id in
      GalleryPack(
        id: id, title: first[id]?.packTitle ?? packTitle(id), summary: first[id]?.packSummary,
        icon: first[id]?.packIcon, templates: byPack[id] ?? [])
    }
  }

  /// The presets `summaries` lists, each at its template's place, so it takes its hue.
  static func presets(_ summaries: [TemplateSummary], in packs: [GalleryPack]) -> [GalleryTemplate]
  {
    let templates = packs.flatMap(\.templates)
    return summaries.compactMap { summary in
      guard let base = summary.presetOf, let template = templates.first(where: { $0.id == base })
      else { return nil }
      return Self.template(summary, place: template.place)
    }
  }

  static func template(_ summary: TemplateSummary, place: Int) -> GalleryTemplate {
    GalleryTemplate(
      id: summary.id, title: summary.name, summary: summary.summary, icon: summary.icon,
      pack: summary.pack, packTitle: summary.packTitle ?? packTitle(summary.pack),
      params: summary.params.map {
        GalleryParam(
          id: $0.name, label: $0.label, defaultValue: $0.defaultValue, kind: $0.kind,
          unit: $0.unit, options: $0.options, help: $0.help, period: $0.period,
          optional: $0.optional, optionLabels: $0.optionLabels,
          askIf: $0.askIf.flatMap(TemplateCondition.init))
      },
      presets: summary.presets, examples: summary.examples, place: place,
      color: summary.color, presetOf: summary.presetOf, bringsPanels: summary.panels > 0)
  }

  /// A pack's folder name as a title, for a pack with no `pack.md`: "learning-and-work" reads
  /// "Learning and work".
  static func packTitle(_ pack: String) -> String {
    let words = pack.replacingOccurrences(of: "-", with: " ")
    return words.prefix(1).uppercased() + words.dropFirst()
  }
}
