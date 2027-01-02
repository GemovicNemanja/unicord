import AppKit
import KeelDesign
import KeelDesignConfig
import SwiftUI

/// The panel the status item opens, as the "Menu Empty" and "Menu Busy" artboards draw it: glass,
/// 368 wide and at most 720 tall, its body scrolling past that. The head holds the brand and the
/// date; the body holds Needs you, then either Get started, with no trackers, or Today, then the
/// panels of the dashboard the menu shows, once one exists; the foot
/// holds the command rows and the Appearance switch. "Templates" opens the Templates window.
///
/// It moves as Keel's motion tokens say (`spec/design/README.md` section 7.5 in Keel): a section or
/// row that comes or goes on `list`, the log field and a notice dropping in on `reveal`, counts
/// rolling on `state`. The panel opening, hover and the appearance flipping never animate.
public struct MenuPanel: View {
  @Bindable var model: MenuModel
  let effects: MenuEffects
  let tallest: CGFloat
  @Environment(\.keelTokens) private var tokens

  /// The panel over `model`; `effects` are the app's, so tests and snapshots pass their own.
  /// `tallest` is how tall it grows before its body scrolls: the menu's height, or for an image
  /// of a whole dashboard, as the tall artboards draw one, no limit.
  public init(model: MenuModel, effects: MenuEffects, tallest: CGFloat = MenuModel.maxHeight) {
    self.model = model
    self.effects = effects
    self.tallest = tallest
  }

  public var body: some View {
    MenuStack(tallest: tallest) {
      head
      ViewThatFits(in: .vertical) {
        content
        ScrollView { content }.scrollBounceBehavior(.basedOnSize)
      }
      foot
    }
    .frame(width: MenuModel.width)
    .keelGlass(.menuPanel)
    .background { escapeKey }
  }

  /// Escape closes the innermost open part; with none open the menu bar closes the panel.
  @ViewBuilder private var escapeKey: some View {
    if model.hasOpenPart {
      Button {
        _ = model.escape()
      } label: {
        Color.clear.frame(width: 0, height: 0)
      }
      .buttonStyle(.plain)
      .keyboardShortcut(.cancelAction)
      .accessibilityHidden(true)
    }
  }

  // MARK: Head

  private var head: some View { MenuHead(model: model) }

  // MARK: Body

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) { today }
  }

  /// What the Today body holds, by its parts: a part that comes or goes animates on `list`.
  struct Parts: Equatable {
    let failure: Bool
    let problems: [String]
    let empty: Bool
    let panels: [String]
  }

  private var parts: Parts {
    Parts(
      failure: model.failure != nil,
      problems: model.staleTimers.map(\.id) + model.problems.map(\.id), empty: model.rows.isEmpty,
      panels: model.dashboard?.cards.map(\.id) ?? [])
  }

  private var today: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let failure = model.failure {
        KeelNotice(failure, tone: .danger, glyph: .warning)
          .padding(.horizontal, tokens.space.s16)
          .padding(.top, tokens.space.s16)
          .padding(.bottom, tokens.space.s12)
          .keelTransition(.reveal)
      }
      if model.needsYou {
        NeedsYouSection(model: model, effects: effects, ruled: model.failure != nil)
          .keelTransition(.list)
      }
      if model.rows.isEmpty {
        // A folder that could not be read, or whose files are all invalid, is not an empty one.
        if model.failure == nil, model.problems.isEmpty {
          GetStartedSection(model: model, effects: effects, ruled: false)
            .keelTransition(.list)
        }
      } else {
        TodaySection(model: model, ruled: model.failure != nil || model.needsYou)
          .keelTransition(.list)
      }
      if let dashboard = model.dashboard, !dashboard.cards.isEmpty {
        DashboardSection(model: model, dashboard: dashboard, ruled: true)
          .keelTransition(.list)
      }
    }
    .keelAnimates(.list, value: parts)
  }

  // MARK: Foot

  private var foot: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !model.rows.isEmpty {
        MenuCommandRow(tr("Log an entry"), glyph: MenuGlyph.plus, shortcut: "l") {
          model.toggleLog()
        }
        .keelTransition(.list)
        if model.logOpen { LogField(model: model).keelTransition(.reveal) }
      }
      MenuCommandRow(
        tr("Templates"), glyph: KeelGlyph.grid.drawing(size: 18), shortcut: "t",
        action: effects.openTemplates)
      MenuCommandRow(
        tr("Open data folder"), glyph: KeelGlyph.folder.drawing(size: 18),
        action: effects.openDataFolder)
      AppearanceRow(model: model, effects: effects)
      if let settings = model.settingsFile {
        MenuCommandRow(
          tr("Settings"), glyph: KeelGlyph.settings.drawing(size: 18), shortcut: ","
        ) { effects.openFile(settings) }
      }
      MenuCommandRow(
        tr("Quit Unicord"), glyph: KeelGlyph.logOut.drawing(size: 18), shortcut: "q",
        action: effects.quit)
    }
    .padding(tokens.space.s8)
    .overlay(alignment: .top) { MenuRule() }
    .keelAnimates(.list, value: model.rows.isEmpty)
    .keelAnimates(.reveal, value: model.logOpen)
  }
}

/// The panel's head, body and foot, top to bottom: as tall as the three while that is no taller
/// than `tallest`, and otherwise `tallest`, the body alone giving way, so the head and the foot
/// stay where they are while the body scrolls.
struct MenuStack: Layout {
  let tallest: CGFloat

  func heights(width: CGFloat?, subviews: Subviews) -> [CGFloat] {
    var heights = subviews.map {
      $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }
    guard heights.count == 3 else { return heights }
    heights[1] = min(heights[1], max(0, tallest - heights[0] - heights[2]))
    return heights
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
    return CGSize(width: width, height: heights(width: width, subviews: subviews).reduce(0, +))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var top = bounds.minY
    for (subview, height) in zip(subviews, heights(width: bounds.width, subviews: subviews)) {
      subview.place(
        at: CGPoint(x: bounds.minX, y: top), anchor: .topLeading,
        proposal: ProposedViewSize(width: bounds.width, height: height))
      top += height
    }
  }
}

/// The panel's head: the brand and the date, over a rule.
struct MenuHead: View {
  let model: MenuModel
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(spacing: tokens.space.s8) {
      BrandLockup()
      Spacer(minLength: 0)
      Text(verbatim: model.dateLine)
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
    }
    .padding(.horizontal, tokens.space.s16)
    .padding(.top, tokens.space.s12 + tokens.space.s2)
    .padding(.bottom, tokens.space.s12)
    .overlay(alignment: .bottom) { MenuRule() }
  }
}
