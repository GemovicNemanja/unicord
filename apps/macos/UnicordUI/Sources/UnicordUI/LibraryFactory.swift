import Foundation
import UnicordService

/// Makes the library the app reads: the data folder, with the built-in templates the bundle
/// carries, written under the local folder's lock and device identity. A folder that does not
/// open shows as unreadable rather than as an empty one, which would read as a folder with no
/// trackers.
public enum LibraryFactory {
  /// The library over `folder`, offering the template packs in `templates`; `environment` and
  /// `home` resolve the local folder (`spec/store/local.md`).
  public static func library(
    folder: URL, templates: URL?,
    environment: [String: String] = ProcessInfo.processInfo.environment,
    home: URL = FileManager.default.homeDirectoryForCurrentUser
  ) -> any Library {
    do {
      return try FolderLibrary.open(
        data: folder, templates: templates, environment: environment, home: home)
    } catch {
      return MemoryLibrary(
        folder: folder.path(percentEncoded: false),
        problems: [
          ProblemSummary(
            path: folder.path(percentEncoded: false), code: error.code,
            message: tr("This build cannot read the data folder."), severity: .error)
        ])
    }
  }
}
