import KeelDesign
import KeelDesignConfig
import SwiftUI

/// The open template at full width ("Template Detail"): the back chip with its pack, and its
/// header, fixed at the top; Setup and On your dashboard side by side below, each scrolling on
/// its own; and the footer, fixed at the bottom, with Customize with your agent and Use template.
/// Use template calls the library's `useTemplate`, as `template_use` does; Customize copies a
/// prompt naming the template and its file.
struct TemplateDetail: View {
  @Bindable var model: TemplatesModel
  let sheet: TemplateSheet
  let copy: (String) -> Void
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let template = sheet.template
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: tokens.space.s8) {
        Button {
          model.back()
        } label: {
          HStack(spacing: tokens.space.s4) {
            GlyphView(.chevronLeft, size: 14, color: Color(tokens.color.body))
            Text(verbatim: tr("All templates"))
              .keelType(.caption, weight: .medium)
              .foregroundStyle(Color(tokens.color.body))
          }
          .padding(.leading, tokens.space.s6)
          .padding(.trailing, tokens.space.s10)
          .frame(height: 28)
          .background(
            RoundedRectangle(cornerRadius: tokens.radius.md).fill(Color(tokens.color.inset))
          )
          .overlay(
            RoundedRectangle(cornerRadius: tokens.radius.md)
              .strokeBorder(Color(tokens.color.edge), lineWidth: 1)
          )
          .contentShape(Rectangle())
        }
        .buttonStyle(.wholeLabel)
        Text(verbatim: model.packLine(template))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
      }
      .padding(.horizontal, tokens.space.s24)
      .padding(.top, tokens.space.s16)
      HStack(spacing: tokens.space.s12) {
        TemplateTile(template: template, large: true)
        VStack(alignment: .leading, spacing: tokens.space.s2) {
          HStack(spacing: tokens.space.s8) {
            Text(verbatim: template.title)
              .keelType(.heading, weight: .semibold)
              .foregroundStyle(Color(tokens.color.ink))
              .accessibilityAddTraits(.isHeader)
            if model.openSensitive { PrivateMark() }
          }
          Text(verbatim: template.summary + " " + tr("\(template.packTitle) pack."))
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.muted))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.horizontal, tokens.space.s24)
      .padding(.top, tokens.space.s12)
      .padding(.bottom, tokens.space.s16)
      .frame(maxWidth: .infinity, alignment: .leading)
      .keelRule(.bottom)
      HStack(alignment: .top, spacing: 0) {
        Pane {
          VStack(alignment: .leading, spacing: tokens.space.s16) {
            heading(
              tr("Setup"), tr("Answer here, then use the template. You can change anything later."))
            TemplateSetup(model: model, sheet: sheet)
          }
          .frame(maxWidth: TemplatesModel.formWidth, alignment: .leading)
          .padding(.horizontal, tokens.space.s24)
          .padding(.vertical, tokens.space.s20)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        Pane { dashboard }
          .frame(width: TemplatesModel.dashboardWidth)
          .frame(maxHeight: .infinity, alignment: .top)
          .keelRule(.leading)
      }
      .frame(maxHeight: .infinity, alignment: .top)
      footer
    }
    .background(Color(tokens.color.surface))
  }

  private func heading(_ title: String, _ line: String) -> some View {
    VStack(alignment: .leading, spacing: tokens.space.s2) {
      Text(verbatim: title)
        .keelType(.body, weight: .semibold)
        .foregroundStyle(Color(tokens.color.ink))
        .accessibilityAddTraits(.isHeader)
      Text(verbatim: line)
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  /// On your dashboard: the menu's own head, Today row and panels, drawn by the menu's views from
  /// the template's preview, at the menu's width on the canvas fill.
  private var dashboard: some View {
    VStack(alignment: .leading, spacing: tokens.space.s12) {
      heading(
        tr("On your dashboard"),
        model.openSensitive
          ? tr("Private, so the menu hides it like this. Press the eye on a panel to show it.")
          : tr("How the menu shows it, with sample entries. Yours replace them."))
      if let menu = model.menu {
        MenuPreview(model: menu)
          .padding(tokens.space.s12)
          .background(
            RoundedRectangle(cornerRadius: tokens.radius.xl).fill(Color(tokens.color.canvas))
          )
          .keelTransition(.reveal)
      }
    }
    .padding(.horizontal, tokens.space.s24)
    .padding(.vertical, tokens.space.s20)
    .keelAnimates(.reveal, value: model.menu == nil)
  }

  /// The footer ("Detail Footer"): Customize with your agent over its hint, then Use template,
  /// over a rule, with the reason a use was refused above it.
  private var footer: some View {
    VStack(alignment: .leading, spacing: tokens.space.s12) {
      if let error = sheet.error {
        KeelNotice(error, tone: .danger, glyph: .warning).keelTransition(.reveal)
      }
      HStack(spacing: tokens.space.s16) {
        VStack(alignment: .leading, spacing: tokens.space.s2) {
          Button(
            sheet.promptCopied
              ? tr("Copied: paste it into your agent") : tr("Customize with your agent…")
          ) {
            if let prompt = model.customize() { copy(prompt) }
          }
          .buttonStyle(.keel(.quiet, glyph: sheet.promptCopied ? .check : .terminal))
          .keelAnimates(.state, value: sheet.promptCopied)
          .padding(.leading, -tokens.space.s8)
          Text(verbatim: tr("Copies a prompt for anything the options don’t cover."))
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .fixedSize()
        }
        Spacer(minLength: 0)
        Button(tr("Use template")) { model.add() }
          .buttonStyle(.keel(.primary))
          .keyboardShortcut(.defaultAction)
          .disabled(sheet.busy)
      }
    }
    .padding(.horizontal, tokens.space.s24)
    .padding(.vertical, tokens.space.s16)
    .keelRule(.top)
    .keelAnimates(.reveal, value: sheet.error)
  }
}

/// The menu as a template's preview draws it: its head, its Today section and its dashboard's
/// panels, with the menu's own views, on the menu panel's tint inside its corner and edge.
struct MenuPreview: View {
  let model: MenuModel
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: tokens.glass.menuPanel.radius, style: .continuous)
    let shadow = tokens.shadow.floating
    VStack(alignment: .leading, spacing: 0) {
      MenuHead(model: model)
      if !model.rows.isEmpty { TodaySection(model: model, ruled: false) }
      if let dashboard = model.dashboard, !dashboard.cards.isEmpty {
        DashboardSection(model: model, dashboard: dashboard, ruled: true)
      }
    }
    .frame(width: MenuModel.width)
    .keelGlass(.menuPanel)
    .clipShape(shape)
    .overlay(shape.strokeBorder(Color(tokens.color.edge), lineWidth: 1))
    .background {
      // The shadow falls from the panel's shape alone, so it never draws its content twice.
      shape.fill(Color(tokens.color.surface))
        .shadow(color: Color(shadow.color), radius: shadow.blur / 2, x: shadow.x, y: shadow.y)
    }
  }
}

/// Setup ("Setup Column"): a row for each value the template asks for, with its unit; what you'll
/// log; Private on a sensitive template; More options, its yes-or-no values as switches in plain
/// sentences, closed until opened; then what shows in the menu and the Panels switch.
struct TemplateSetup: View {
  @Bindable var model: TemplatesModel
  let sheet: TemplateSheet
  @FocusState private var focused: String?
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let template = sheet.template
    VStack(alignment: .leading, spacing: tokens.space.s16) {
      ForEach(template.questions.filter { asked.contains($0.id) }) { param in
        row(param.label, note: param.optional ? tr("Optional") : nil, alignment: .top) {
          VStack(alignment: .leading, spacing: tokens.space.s8) {
            field(param)
            if param.id == template.questions.first?.id { starts(template) }
          }
        }
      }
      if model.openSensitive {
        row(tr("Private"), alignment: .top) {
          HStack(alignment: .top, spacing: tokens.space.s8) {
            GlyphView(.eyeOff, size: 16, color: Color(tokens.color.muted)).padding(.top, 2)
            Text(
              verbatim: tr(
                "Always. Its values stay hidden in the menu until you show them, and never reach widgets, notifications or agents."
              )
            )
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.body))
            .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      if !template.presets.isEmpty || !template.examples.isEmpty {
        row(tr("What you’ll log"), alignment: .top) { logs(template) }
      }
      if !template.options.isEmpty {
        more(template)
      }
      Rectangle().fill(Color(tokens.color.edge)).frame(height: 1)
      if let menu = model.menu, let line = Self.menuLine(menu, sensitive: model.openSensitive) {
        row(tr("In the menu"), alignment: .top) {
          Text(verbatim: line)
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.body))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      if template.bringsPanels {
        row(tr("Panels"), alignment: .top) { panels }
      }
    }
    .keelAnimates(.reveal, value: sheet.moreOpen)
    .keelAnimates(.reveal, value: asked)
    .onAppear { focused = template.questions.first?.id }
  }

  /// The values asked with what is typed now: one asked only when an earlier value says so shows
  /// only while it does.
  private var asked: Set<String> { sheet.template.asked(sheet.values) }

  /// What the template's row in the menu holds, from its preview: its one-tap buttons, or a Log
  /// menu when there are more than two, as the menu draws them; on a sensitive one, that what is
  /// logged stays hidden.
  static func menuLine(_ menu: MenuModel, sensitive: Bool) -> String? {
    guard let row = menu.rows.first else { return nil }
    let titles = row.actions.map(\.title)
    let line =
      switch titles.count {
      case 0: tr("A row under Today.")
      case 1: tr("A row under Today, with a \(titles[0]) button.")
      case 2: tr("A row under Today, with a \(titles[0]) and a \(titles[1]) button.")
      default: tr("A row under Today, with a Log menu for each thing you log in one tap.")
      }
    return sensitive ? line + " " + tr("The name shows; what you logged stays hidden.") : line
  }

  /// "Or start from" and a chip for each preset ("Preset Chips"), which opens the preset.
  @ViewBuilder private func starts(_ template: GalleryTemplate) -> some View {
    let presets = model.presets(of: template)
    if !presets.isEmpty {
      KeelFlowLayout(spacing: tokens.space.s6) {
        Text(verbatim: tr("Or start from"))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
          .fixedSize()
        ForEach(presets) { preset in
          Button(preset.title) { model.open(preset.id) }
            .buttonStyle(.keel(preset.id == template.id ? .primary : .secondary, size: .small))
        }
      }
    }
  }

  /// The Panels option ("Panels Row"): a switch, "Add its charts to" with the dashboard to add
  /// them to, and under it how many panels it brings and whether the dashboard is made.
  private var panels: some View {
    HStack(alignment: .top, spacing: tokens.space.s12) {
      KeelSwitchButton(isOn: sheet.addsPanels, label: tr("Add its charts to")) {
        model.togglePanels()
      }
      .padding(.top, 2)
      VStack(alignment: .leading, spacing: tokens.space.s4) {
        HStack(spacing: tokens.space.s8) {
          Text(verbatim: tr("Add its charts to"))
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.body))
            .fixedSize()
          KeelSelect(model.panelsTitle, name: tr("Dashboard"), size: .small) {
            ForEach(model.dashboards) { dashboard in
              Button(dashboard.title) { model.addPanels(to: dashboard.id) }
            }
          }
          .fixedSize()
          .disabled(!sheet.addsPanels || model.dashboards.count < 2)
        }
        if let line = panelsLine {
          Text(verbatim: line)
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }

  /// How many panels the preview draws, that the dashboard is made the first time when it does
  /// not exist, and on a sensitive template that they stay hidden until shown.
  private var panelsLine: String? {
    var parts: [String] = []
    if sheet.addsPanels, let count = model.menu?.dashboard?.cards.count {
      parts.append(count == 1 ? tr("1 panel.") : tr("\(count) panels."))
    }
    if model.panelsMakeDashboard {
      parts.append(tr("\(model.panelsTitle) is made the first time."))
    }
    if model.openSensitive { parts.append(tr("Hidden until you show them.")) }
    return parts.isEmpty ? nil : parts.joined(separator: " ")
  }

  /// More options ("More Options Row"): a chevron, its name and what it holds, which opens the
  /// switches below it ("Option Switches"), each a sentence over its hint.
  @ViewBuilder private func more(_ template: GalleryTemplate) -> some View {
    let options = template.options.filter { asked.contains($0.id) }
    VStack(alignment: .leading, spacing: tokens.space.s12) {
      Button {
        model.toggleMore()
      } label: {
        HStack(spacing: tokens.space.s6) {
          GlyphView(
            sheet.moreOpen ? .chevronDown : .chevronRight, size: 14,
            color: Color(tokens.color.muted))
          Text(verbatim: tr("More options"))
            .keelType(.body, weight: .medium)
            .foregroundStyle(Color(tokens.color.ink))
            .fixedSize()
          Text(verbatim: "· " + Self.moreLine(options, values: sheet.values, open: sheet.moreOpen))
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .lineLimit(1)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.wholeLabel)
      .accessibilityLabel(tr("More options"))
      .accessibilityValue(sheet.moreOpen ? tr("Open") : tr("Closed"))
      if sheet.moreOpen {
        VStack(alignment: .leading, spacing: tokens.space.s12) {
          ForEach(options) { option in
            VStack(alignment: .leading, spacing: tokens.space.s8) {
              HStack(alignment: .top, spacing: tokens.space.s12) {
                KeelSwitchButton(
                  isOn: sheet.values[option.id] == "true", label: option.label, hint: option.help
                ) { model.toggle(option.id) }
                .padding(.top, 1)
                VStack(alignment: .leading, spacing: tokens.space.s2) {
                  Text(verbatim: option.label)
                    .keelType(.body)
                    .foregroundStyle(Color(tokens.color.ink))
                    .fixedSize(horizontal: false, vertical: true)
                  if let help = option.help {
                    Text(verbatim: help)
                      .keelType(.caption)
                      .foregroundStyle(Color(tokens.color.muted))
                      .fixedSize(horizontal: false, vertical: true)
                  }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
              // What the switch reveals, such as a schedule's days, while it is on.
              ForEach(template.revealed(by: option).filter { asked.contains($0.id) }) { param in
                row(param.label, note: param.optional ? tr("Optional") : nil) { field(param) }
                  .padding(.leading, tokens.space.s24 + tokens.space.s20)
                  .keelTransition(.reveal)
              }
            }
          }
        }
        .padding(.leading, tokens.space.s20)
        .keelTransition(.reveal)
      }
    }
  }

  /// What More options holds, beside its name: "Turn on only what you need" while open; closed,
  /// the one switch and whether it is on, or how many there are and how many are on.
  static func moreLine(_ options: [GalleryParam], values: [String: String], open: Bool) -> String {
    if open { return tr("Turn on only what you need") }
    let on = options.filter { values[$0.id] == "true" }.count
    if options.count == 1, let option = options.first {
      return on == 1 ? tr("\(option.label), on") : tr("\(option.label), off")
    }
    let count = options.count
    return on == 0 ? tr("\(count) switches, all off") : tr("\(String(on)) of \(count) on")
  }

  /// A row of the form: its label in the muted role in its column, the control beside it.
  private func row<Control: View>(
    _ label: String, note: String? = nil, alignment: VerticalAlignment = .center,
    @ViewBuilder control: () -> Control
  ) -> some View {
    HStack(alignment: note == nil ? alignment : .top, spacing: tokens.space.s12) {
      VStack(alignment: .leading, spacing: tokens.space.s2) {
        Text(verbatim: label)
          .keelType(.body)
          .foregroundStyle(Color(tokens.color.muted))
          .fixedSize(horizontal: false, vertical: true)
        if let note {
          Text(verbatim: note)
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
        }
      }
      .frame(width: TemplatesModel.labelWidth, alignment: .leading)
      control()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  /// A value's control: a segmented switch for a choice; a narrow field with the unit after it
  /// for a number; otherwise a field across the row, marked Required when there is no default.
  @ViewBuilder private func field(_ param: GalleryParam) -> some View {
    let value = Binding(
      get: { sheet.values[param.id] ?? "" }, set: { model.set(param.id, to: $0) })
    if param.kind == "choice", !param.options.isEmpty {
      KeelSegmentedSwitch(
        param.label, selection: value, options: param.options, title: { param.label(of: $0) }
      )
      .fixedSize()
    } else if Self.numeric.contains(param.kind ?? "") {
      HStack(spacing: tokens.space.s8) {
        input(param, value: value)
          .frame(width: TemplatesModel.numberFieldWidth)
        if let unit = Self.suffix(param) {
          Text(verbatim: unit)
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.body))
            .fixedSize()
        }
      }
    } else {
      input(param, value: value)
    }
  }

  /// What follows a number's field: its unit in words, and the period of the goal it sets ("mL a
  /// day", "fl oz a day").
  static func suffix(_ param: GalleryParam) -> String? {
    switch (param.unit.map(UnitWords.word), param.period) {
    case (let unit?, "day"): tr("\(unit) a day")
    case (let unit?, "week"): tr("\(unit) a week")
    case (let unit?, "month"): tr("\(unit) a month")
    case (let unit?, "year"): tr("\(unit) a year")
    case (nil, "day"): tr("a day")
    case (nil, "week"): tr("a week")
    case (nil, "month"): tr("a month")
    case (nil, "year"): tr("a year")
    case (let unit, _): unit
    }
  }

  /// The kinds whose value is one number, a span written as one or a time of day, which take a
  /// narrow field.
  static let numeric: Set<String> = ["quantity", "count", "number", "duration", "time"]

  private func input(_ param: GalleryParam, value: Binding<String>) -> some View {
    TextField(param.required ? tr("Required") : param.optional ? tr("None") : "", text: value)
      .textFieldStyle(.plain)
      .keelType(.body)
      .monospacedDigit()
      .foregroundStyle(Color(tokens.color.ink))
      .focused($focused, equals: param.id)
      .onSubmit { model.add() }
      .keelFieldChrome()
      .accessibilityLabel(param.label)
  }

  /// What the tracker logs: its one-tap amounts, or the lines it writes.
  @ViewBuilder private func logs(_ template: GalleryTemplate) -> some View {
    if template.presets.isEmpty {
      ExampleLines(lines: template.examples)
    } else {
      KeelFlowLayout(spacing: tokens.space.s6) {
        ForEach(template.presetChips, id: \.self) { TemplateChip(text: $0) }
      }
    }
  }
}
