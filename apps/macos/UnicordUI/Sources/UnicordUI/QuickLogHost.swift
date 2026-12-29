import AppKit
import KeelDesign
import KeelMacEdge
import SwiftUI
import UnicordService

/// The quick-log panel on the screen (`PLAN.md` §9.5, decision record 0013): a borderless,
/// non-activating panel that still becomes key, so it takes the person's typing while the app
/// they were in stays active. It floats over every Space and full-screen window near the top of
/// the screen with the pointer, and closes when it loses the keyboard, on Escape, and after a
/// line logs with Return. Its global shortcut goes through Keel's hot key follower.
@MainActor public final class QuickLogHost {
  /// The panel's state, kept across openings so a half-typed line is not lost to a stray click.
  public let model: QuickLogModel
  private var panel: QuickLogWindow?
  private let registrar: any HotKeyRegistering
  private lazy var hotKeys = HotKeyFollower(registrar: registrar) { [weak self] in self?.open() }
  private var resigning: NSObjectProtocol?

  /// A host over `library`, registering its shortcut through `registrar`: Carbon's hot key API in
  /// the app, a stand-in in tests.
  public init(library: any Library, registrar: any HotKeyRegistering = CarbonHotKey()) {
    model = QuickLogModel(library: library)
    self.registrar = registrar
  }

  /// Follows the `shortcuts.quick_log` setting's value: registers it, or clears the shortcut for
  /// `none` or no value. What the registration did, for the app to say once.
  @discardableResult
  public func follow(shortcut: String?) -> HotKeyFollowing {
    hotKeys.follow(shortcut.flatMap(QuickLogShortcut.hotKey))
  }

  /// Whether the panel is on the screen.
  public var isOpen: Bool { panel != nil }

  /// Reads the trackers again and shows the panel, on `tracker`'s form when one is named,
  /// closing the menu bar's panel first.
  public func open(tracker: String? = nil) {
    Task {
      await model.refresh()
      MenuBarPanel.close { [weak self] in self?.show(tracker: tracker) }
    }
  }

  private func show(tracker: String?) {
    if tracker != nil || panel == nil { model.open(tracker: tracker) }
    let content = QuickLogPanel(
      model: model, effects: QuickLogEffects(close: { [weak self] in self?.close() })
    )
    .keelDesign()
    let panel = self.panel ?? QuickLogWindow()
    let host = NSHostingView(rootView: content)
    host.sizingOptions = [.intrinsicContentSize]
    panel.contentView = host
    let screen =
      NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
      ?? NSScreen.main
    if let visible = screen?.visibleFrame {
      let size = host.fittingSize
      // A fifth of the way down, as the system's own search field sits; the top edge stays put
      // as the form grows.
      panel.setFrameTopLeftPoint(
        CGPoint(
          x: (visible.midX - size.width / 2).rounded(),
          y: (visible.maxY - visible.height / 5).rounded()))
    }
    panel.makeKeyAndOrderFront(nil)
    self.panel = panel
    resigning = NotificationCenter.default.addObserver(
      forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.close() }
    }
  }

  /// Closes the panel without writing.
  public func close() {
    if let resigning { NotificationCenter.default.removeObserver(resigning) }
    resigning = nil
    panel?.orderOut(nil)
    panel = nil
  }
}

/// A borderless, non-activating panel that can still become key, so it takes keys and text while
/// another app stays active; on every Space, beside full-screen windows, out of the window cycle.
final class QuickLogWindow: NSPanel {
  init() {
    super.init(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    isFloatingPanel = true
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    hidesOnDeactivate = false
    becomesKeyOnlyIfNeeded = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = true
    isReleasedWhenClosed = false
    animationBehavior = .none
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

/// The `shortcuts.quick_log` setting's written form (`spec/settings/settings.schema.json`): one to
/// four modifiers from `cmd`, `ctrl`, `option` and `shift`, then a letter, a digit, `f1` to `f20`
/// or `space`, joined by `+`; or `none`.
enum QuickLogShortcut {
  /// The shortcut `text` writes; nil for `none` and for a text of another form.
  static func hotKey(_ text: String) -> HotKey? {
    let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false)
      .map(String.init)
    guard parts.count >= 2, parts.count <= 5, let last = parts.last else { return nil }
    var modifiers: HotKey.Modifiers = []
    for part in parts.dropLast() {
      let modifier: HotKey.Modifiers
      switch part {
      case "cmd": modifier = .command
      case "ctrl": modifier = .control
      case "option": modifier = .option
      case "shift": modifier = .shift
      default: return nil
      }
      guard !modifiers.contains(modifier) else { return nil }
      modifiers.insert(modifier)
    }
    let key: HotKey.Key
    if last == "space" {
      key = .space
    } else if last.count == 1, let character = last.first, character.isLetter, character.isASCII {
      key = .letter(character)
    } else if last.count == 1, let digit = Int(last) {
      key = .digit(digit)
    } else if last.hasPrefix("f"), let number = Int(last.dropFirst()), (1...20).contains(number),
      String(number) == last.dropFirst()
    {
      key = .function(number)
    } else {
      return nil
    }
    return HotKey(key: key, modifiers: modifiers)
  }
}
