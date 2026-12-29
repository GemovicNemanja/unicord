import Foundation
import UnicordService

// The one place the command line opens a data folder.
@Sendable func openLibrary(_ folder: URL) throws(LibraryError) -> any Library {
  try FolderLibrary.open(data: folder, templates: builtInTemplates())
}

/// The built-in templates: the app bundle's when this binary runs from inside Unicord.app
/// (`Contents/Helpers/unicord`), else `UNICORD_TEMPLATES`, else none.
func builtInTemplates(
  executable: URL? = Bundle.main.executableURL,
  environment: [String: String] = ProcessInfo.processInfo.environment
) -> URL? {
  if let executable, executable.deletingLastPathComponent().lastPathComponent == "Helpers" {
    let contents = executable.deletingLastPathComponent().deletingLastPathComponent()
    return contents.appending(path: "Resources/Templates", directoryHint: .isDirectory)
  }
  return environment["UNICORD_TEMPLATES"].map { URL(filePath: $0, directoryHint: .isDirectory) }
}
