import AppKit
import KeelDesign
import SwiftUI
import UnicordUI

// The app's sources are this synchronized folder, so adding a file never edits the project. The
// app is a status item, its panel and the Templates window; everything they draw and decide lives
// in UnicordUI.
@main
struct UnicordApp: App {
  @State private var model: MenuModel
  @State private var horn: HornTimer
  private let effects: MenuEffects
  private let windows: TemplatesWindowHost

  init() {
    let files = FileManager.default
    let folder = DataFolder.resolve(
      arguments: ProcessInfo.processInfo.arguments, home: files.homeDirectoryForCurrentUser,
      workingDirectory: URL(filePath: files.currentDirectoryPath, directoryHint: .isDirectory))
    var failure: String?
    do {
      try DataFolder.ensureExists(folder)
    } catch {
      failure = error.localizedDescription
    }
    let templates = Bundle.main.resourceURL?.appending(
      path: "Templates", directoryHint: .isDirectory)
    let helper = Bundle.main.bundleURL.appending(path: "Contents/Helpers/unicord").path
    let library = LibraryFactory.library(folder: folder, templates: templates)
    let model = MenuModel(library: library, failure: failure, helper: helper)
    let horn = HornTimer()
    model.onTimers = { running in horn.follow(running: running) }
    model.start()
    _model = State(initialValue: model)
    _horn = State(initialValue: horn)
    let copy: (String) -> Void = { text in
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    }
    let windows = TemplatesWindowHost(library: library, folder: templates, copy: copy)
    self.windows = windows
    effects = MenuEffects(
      openDataFolder: { NSWorkspace.shared.activateFileViewerSelecting([folder]) },
      openFile: { NSWorkspace.shared.open($0) },
      copy: copy,
      setAppearance: { choice in
        switch choice {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
      },
      openTemplates: { windows.open() },
      quit: { NSApplication.shared.terminate(nil) })
  }

  var body: some Scene {
    MenuBarExtra {
      MenuPanel(model: model, effects: effects)
        .keelDesign()
        .background(MenuPanelWindow())
        .onDisappear { model.panelClosed() }
    } label: {
      Image(nsImage: horn.image)
        .accessibilityLabel(Text(verbatim: horn.label))
    }
    .menuBarExtraStyle(.window)
  }
}
