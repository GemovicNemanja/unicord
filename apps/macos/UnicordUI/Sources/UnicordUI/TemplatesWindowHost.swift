import AppKit
import KeelDesign
import KeelMacEdge
import SwiftUI
import UnicordService

/// The app's windows, through Keel's window follower: the Templates window, opened from the menu
/// and closed by its close button or Escape. The follower places it, keeps it no taller than its
/// bound and brings it forward; this only says what it shows and when it closes.
@MainActor public final class TemplatesWindowHost {
  /// The Templates window's surface.
  static let surface = "templates"
  /// The tallest the window grows, the room it leaves on a low screen, and how far a second
  /// window steps from it: a 40 point title bar.
  static let bounds = WindowBounds(tallest: TemplatesModel.height, margin: 20, cascade: 40)

  /// The window's state, kept across openings so the open template, the chips and the search
  /// stay.
  public let model: TemplatesModel
  private let follower = WindowFollower(
    surfaces: [WindowSurface(key: surface)], bounds: bounds)
  private let copy: (String) -> Void

  /// A host over `library`, whose built-in templates are the packs in `folder`, previewed in
  /// disposable folders, and whose copy buttons call `copy`.
  public init(library: any Library, folder: URL?, copy: @escaping (String) -> Void) {
    let previewer = TemplatePreviewer(templates: folder)
    model = TemplatesModel(
      library: library, folder: folder, preview: { await previewer.preview($0) })
    self.copy = copy
  }

  /// Reads the templates again and opens the window, or brings it forward with the keyboard,
  /// closing the menu bar's panel once it is in front.
  public func open() {
    Task {
      await model.refresh()
      MenuBarPanel.close { follower.follow(snapshot(raised: [Self.surface])) }
    }
  }

  /// Closes the window.
  public func close() {
    follower.follow(WindowSnapshot(closed: [Self.surface]))
  }

  private func snapshot(raised: [String]) -> WindowSnapshot {
    let effects = TemplatesEffects(copy: copy, close: { [weak self] in self?.close() })
    let content = TemplatesWindow(model: model, effects: effects)
      .environment(\.keelTallest, Self.bounds.tallest)
      .keelDesign()
    return WindowSnapshot(
      views: [
        Self.surface: WindowView(
          title: tr("Templates"), content: AnyView(content),
          close: { [weak self] in self?.close() })
      ],
      raised: raised)
  }
}

/// Hands the menu bar's panel to `MenuBarPanel` as the menu moves into it, so a row that opens a
/// window can close the panel the way the menu bar does.
public struct MenuPanelWindow: NSViewRepresentable {
  /// The reporter.
  public init() {}
  public func makeNSView(context: Context) -> PanelWindowView { PanelWindowView() }
  public func updateNSView(_ view: PanelWindowView, context: Context) {}
}

/// The view that reports the window it moves into.
public final class PanelWindowView: NSView {
  override public func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if let window { MenuBarPanel.shown = window }
  }
}
