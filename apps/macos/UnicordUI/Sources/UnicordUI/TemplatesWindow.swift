import KeelCharts
import KeelDesign
import KeelDesignConfig
import SwiftUI

/// What the Templates window asks the app to do outside it, so tests and snapshots pass their own.
public struct TemplatesEffects {
  /// Puts words on the pasteboard.
  public var copy: (String) -> Void
  /// Closes the window.
  public var close: () -> Void

  /// The effects, each defaulting to doing nothing.
  public init(copy: @escaping (String) -> Void = { _ in }, close: @escaping () -> Void = {}) {
    self.copy = copy
    self.close = close
  }
}

/// The Templates window, as the "Templates V2" artboards draw it: the title bar; the top row with
/// the search, a chip for each pack, the count and Clear; then either the grid of cards, four
/// across, or the open template at full width. Solid, 1200 wide and 900 tall where the screen
/// has room; drawn whole, with nothing scrolling, where no bound is set, as images draw it.
public struct TemplatesWindow: View {
  @Bindable var model: TemplatesModel
  let effects: TemplatesEffects
  @FocusState private var searching: Bool
  @Environment(\.keelTokens) private var tokens
  @Environment(\.keelTallest) private var tallest

  /// The window over `model`; `effects` are the app's.
  public init(model: TemplatesModel, effects: TemplatesEffects) {
    self.model = model
    self.effects = effects
  }

  public var body: some View {
    VStack(spacing: 0) {
      KeelTitleBar(tr("Templates"), leading: { KeelWindowControls() }, trailing: { EmptyView() })
      filters
      Group {
        if let sheet = model.sheet {
          TemplateDetail(model: model, sheet: sheet, copy: effects.copy)
            .id(sheet.template.id)
        } else {
          Pane { grid }
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
    }
    .frame(
      minHeight: TemplatesModel.minHeight, idealHeight: tallest.map { _ in TemplatesModel.height },
      alignment: .top
    )
    .background(Color(tokens.color.canvas))
    .keelCanvas(width: TemplatesModel.width)
    .background { keys }
  }

  /// Escape returns to the grid, then empties the search, then closes the window; ⌘F finds.
  private var keys: some View {
    ZStack {
      Button("") {
        if !model.escape() { effects.close() }
      }
      .keyboardShortcut(.cancelAction)
      Button("") { searching = true }
        .keyboardShortcut("f", modifiers: .command)
    }
    .opacity(0)
    .accessibilityHidden(true)
  }

  // MARK: Top row

  /// The top row ("Filter Bar"): the search, a chip for each pack with its count, then the count
  /// of what shows and Clear while anything narrows it.
  private var filters: some View {
    HStack(spacing: tokens.space.s12) {
      TemplateSearchField(query: $model.query, focused: $searching)
        .frame(width: TemplatesModel.searchWidth)
      HStack(spacing: tokens.space.s8) {
        ForEach(model.packs) { pack in
          PackChip(
            title: pack.title, count: pack.templates.count,
            isOn: model.chosenPacks.contains(pack.id)
          ) { model.togglePack(pack.id) }
        }
      }
      Spacer(minLength: 0)
      Text(verbatim: model.countLine)
        .keelType(.caption)
        .monospacedDigit()
        .foregroundStyle(Color(tokens.color.muted))
        .fixedSize()
      if model.filtered {
        Button(tr("Clear")) { model.clear() }
          .buttonStyle(.keel(.secondary, size: .small))
      }
    }
    .padding(.horizontal, tokens.space.s20)
    .padding(.vertical, tokens.space.s12)
    .background(Color(tokens.color.surface))
    .keelRule(.bottom)
  }

  // MARK: Grid

  private var grid: some View {
    VStack(alignment: .leading, spacing: tokens.space.s16) {
      if let added = model.added {
        KeelNotice(added, tone: .ok, glyph: .circleCheck).keelTransition(.reveal)
      }
      let shown = model.shown
      if shown.isEmpty {
        KeelNotice(noMatch, glyph: .infoCircle)
      } else {
        Grid(horizontalSpacing: tokens.space.s16, verticalSpacing: tokens.space.s16) {
          ForEach(Self.rows(shown), id: \.first?.id) { row in
            GridRow {
              ForEach(row) { template in
                TemplateCard(template: template, preview: model.cards[template.id]) {
                  model.open(template.id)
                }
              }
              ForEach(row.count..<TemplatesModel.columns, id: \.self) { _ in
                Color.clear.gridCellUnsizedAxes([.vertical])
              }
            }
          }
        }
        .fixedSize(horizontal: false, vertical: true)
        Text(verbatim: tr("Pick a template to see its setup and how it looks on your dashboard."))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
      }
    }
    .keelAnimates(.reveal, value: model.added)
    .padding(.horizontal, tokens.space.s20)
    .padding(.top, tokens.space.s16)
    .padding(.bottom, tokens.space.s24)
  }

  /// The cards in rows of the grid's width.
  static func rows(_ templates: [GalleryTemplate]) -> [[GalleryTemplate]] {
    stride(from: 0, to: templates.count, by: TemplatesModel.columns).map {
      Array(templates[$0..<min($0 + TemplatesModel.columns, templates.count)])
    }
  }

  private var noMatch: String {
    let query = model.query.trimmingCharacters(in: .whitespaces)
    return query.isEmpty ? tr("No templates found.") : tr("No template matches “\(query)”.")
  }
}

/// A part of the window that scrolls on its own, with the system's scroller, keeping its own
/// place; drawn whole where no bound is set, as images draw it, since offscreen drawing leaves a
/// scroll view's content out.
struct Pane<Content: View>: View {
  @ViewBuilder let content: Content
  @Environment(\.keelTallest) private var tallest

  var body: some View {
    let laid = content.frame(maxWidth: .infinity, alignment: .topLeading)
    if tallest == nil {
      laid
    } else {
      ScrollView(.vertical) { laid }
        .scrollBounceBehavior(.basedOnSize)
    }
  }
}

/// A pack's chip ("Pack Filter Chips"): its title and count in a pill, on the inset fill
/// inside the edge; on, a check before them, on the surface inside the action's ring.
struct PackChip: View {
  let title: String
  let count: Int
  let isOn: Bool
  let action: () -> Void
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
    Button(action: action) {
      HStack(spacing: tokens.space.s6) {
        if isOn { GlyphView(.check, size: 14, color: Color(tokens.color.ink)) }
        Text(verbatim: title)
          .keelType(.caption, weight: isOn ? .semibold : .medium)
          .foregroundStyle(Color(isOn ? tokens.color.ink : tokens.color.body))
        Text(verbatim: String(count))
          .keelType(.caption)
          .monospacedDigit()
          .foregroundStyle(Color(tokens.color.muted))
      }
      .fixedSize()
      .padding(.leading, isOn ? tokens.space.s8 : tokens.space.s12)
      .padding(.trailing, tokens.space.s12)
      .frame(height: 28)
      .background(shape.fill(Color(isOn ? tokens.color.surface : tokens.color.inset)))
      .overlay(
        shape.strokeBorder(
          Color(isOn ? tokens.color.action : tokens.color.edge), lineWidth: isOn ? 1.5 : 1)
      )
      .contentShape(shape)
    }
    .buttonStyle(.wholeLabel)
    .accessibilityLabel(Text(verbatim: "\(title), \(count)"))
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}

/// The search field ("Search Field"): the canvas's magnifier, the words, and ⌘F at its end, in a
/// field's chrome.
struct TemplateSearchField: View {
  @Binding var query: String
  var focused: FocusState<Bool>.Binding
  @Environment(\.keelTokens) private var tokens

  /// The canvas's magnifier, which Keel's glyph set does not have.
  static let magnifier = GlyphDrawing(
    grid: 16,
    parts: [
      .fill(
        "M 10 7 a 3 3 0 1 0 -6 0 a 3 3 0 0 0 6 0 m 1 0 a 3.98 3.98 0 0 1 -0.842 2.451 "
          + "l 2.696 2.695 a 0.5 0.5 0 1 1 -0.707 0.707 L 9.45 10.159 A 4 4 0 1 1 11 7")
    ])

  var body: some View {
    HStack(spacing: tokens.space.s8) {
      GlyphView(Self.magnifier, size: 16, color: Color(tokens.color.muted))
      TextField(tr("Search templates"), text: $query)
        .textFieldStyle(.plain)
        .keelType(.body)
        .foregroundStyle(Color(tokens.color.ink))
        .focused(focused)
      Text(verbatim: "⌘F")
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
    }
    .keelFieldChrome()
  }
}

/// A template's tile: its glyph in the surface role on its data hue; 32 points at the medium
/// radius on a card, 40 at the large radius in the open template's header.
struct TemplateTile: View {
  let template: GalleryTemplate
  var large = false
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: large ? tokens.radius.lg : tokens.radius.md)
        .fill(Color(tokens.data.hue(template.hue(tokens))))
      GlyphView(
        TrackerGlyph.glyph(template.icon), size: large ? 20 : 16,
        color: Color(tokens.color.surface))
    }
    .frame(width: large ? 40 : 32, height: large ? 40 : 32)
    .accessibilityHidden(true)
  }
}

extension GalleryTemplate {
  /// The data hue its colour names, else its hue by place.
  func hue(_ tokens: DesignTokens) -> DataHue {
    let order = tokens.data.hueOrder
    return TrackerGlyph.hue(color) ?? (order.isEmpty ? .slate : order[place % order.count])
  }
}

/// "Private" with the closed eye ("Private Mark"), on a sensitive template.
struct PrivateMark: View {
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(spacing: tokens.space.s4) {
      GlyphView(.eyeOff, size: 14, color: Color(tokens.color.muted))
      Text(verbatim: tr("Private"))
        .keelType(.caption, weight: .medium)
        .foregroundStyle(Color(tokens.color.muted))
    }
    .fixedSize()
  }
}

/// A word in a box ("Log Example Chip"): the caption role at medium weight in the ink, figures of
/// one width, on the inset fill inside the edge at the small radius.
struct TemplateChip: View {
  let text: String
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: tokens.radius.sm)
    Text(verbatim: text)
      .keelType(.caption, weight: .medium)
      .monospacedDigit()
      .foregroundStyle(Color(tokens.color.ink))
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, tokens.space.s8)
      .padding(.vertical, tokens.space.s2)
      .background(shape.fill(Color(tokens.color.inset)))
      .overlay(shape.strokeBorder(Color(tokens.color.edge), lineWidth: 1))
  }
}

extension GalleryTemplate {
  /// What one tap logs, a bare amount with a plus, "+250 mL", a named one as it is, "Glass · 250 mL",
  /// each unit in words.
  var presetChips: [String] {
    presets.map { (Self.amount($0) ? "+" + $0 : $0) }.map(UnitWords.amounts(in:))
  }
  /// Whether a one-tap value is a bare amount, such as `250 mL`, not a named one.
  static func amount(_ preset: String) -> Bool { preset.first?.isNumber == true }
}

/// A template's card ("Template Card"): its tile, title and Private on a sensitive one, its
/// summary, and its last seven days logged with its own example lines in its hue, a day with no
/// entry an empty dashed slot; blurred on a sensitive one. On the surface inside the edge at the
/// large radius.
struct TemplateCard: View {
  let template: GalleryTemplate
  let preview: TemplatePreview?
  let action: () -> Void
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: tokens.radius.lg)
    let sensitive = preview?.sensitive == true
    Button(action: action) {
      VStack(alignment: .leading, spacing: tokens.space.s12) {
        HStack(spacing: tokens.space.s10) {
          TemplateTile(template: template)
          Text(verbatim: template.title)
            .keelType(.body, weight: .semibold)
            .foregroundStyle(Color(tokens.color.ink))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          if sensitive { PrivateMark() }
        }
        Text(verbatim: template.summary)
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxHeight: .infinity, alignment: .topLeading)
        KeelInsetPanel {
          Group {
            if let week = preview?.week, !week.isEmpty {
              KeelBarChart(
                buckets: week.enumerated().map {
                  KeelChartBucket(label: "", value: $0.element, spokenLabel: String($0.offset))
                },
                hue: template.hue(tokens),
                words: KeelChartWords(
                  title: template.title, summary: tr("Sample entries over seven days"),
                  categoryAxis: tr("Day"), valueAxis: template.title, noEntry: tr("No entry"),
                  soFar: tr("so far"), value: { String($0) }))
            } else {
              Color.clear
            }
          }
          .blur(radius: sensitive ? 5 : 0)
          .opacity(sensitive ? 0.4 : 1)
          .padding(.horizontal, tokens.space.s12)
          .padding(.vertical, tokens.space.s8)
          .frame(height: 72)
        }
        .accessibilityHidden(sensitive)
      }
      .padding(tokens.space.s16)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(shape.fill(Color(tokens.color.surface)))
      .overlay(shape.strokeBorder(Color(tokens.color.edge), lineWidth: 1))
      .contentShape(shape)
    }
    .buttonStyle(.wholeLabel)
    .accessibilityElement(children: .combine)
  }
}

/// Lines as a log holds them, each led by "- ", in the mono role on the inset fill inside the
/// edge.
struct ExampleLines: View {
  let lines: [String]
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    KeelInsetPanel {
      VStack(alignment: .leading, spacing: tokens.space.s4) {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          Text(verbatim: "- " + line)
            .keelType(.mono)
            .foregroundStyle(Color(tokens.color.body))
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.horizontal, tokens.space.s12)
      .padding(.vertical, tokens.space.s8)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
