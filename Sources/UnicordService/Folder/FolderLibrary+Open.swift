import Foundation

extension FolderLibrary {
  /// The library a Unicord process opens over `data`, which must be a folder: the local folder
  /// resolved from `environment` and `home`, the system's zone, clock and random source.
  public static func open(
    data: URL, templates: URL?,
    environment: [String: String] = ProcessInfo.processInfo.environment,
    home: URL = FileManager.default.homeDirectoryForCurrentUser
  ) throws(LibraryError) -> FolderLibrary {
    var isFolder: ObjCBool = false
    guard FileManager.default.fileExists(atPath: data.path, isDirectory: &isFolder),
      isFolder.boolValue
    else { throw .dataFolderUnavailable(data.path) }
    return try FolderLibrary(
      data: data, local: try localFolder(environment: environment, home: home),
      templates: templates, zone: TimeZone.current.identifier,
      clock: { Int((Date().timeIntervalSince1970 * 1000).rounded(.down)) },
      random: SystemRandomNumberGenerator())
  }

  /// The local folder (`spec/store/local.md`, The local folder): `UNICORD_LOCAL` when it is set,
  /// which must be an absolute path to an existing folder, else the app's folder in Application
  /// Support, which the first write creates.
  public static func localFolder(environment: [String: String], home: URL) throws(LibraryError)
    -> URL
  {
    guard let given = environment["UNICORD_LOCAL"] else {
      return home.appending(
        path: "Library/Application Support/dev.unicord.app", directoryHint: .isDirectory)
    }
    var isFolder: ObjCBool = false
    guard given.hasPrefix("/"),
      FileManager.default.fileExists(atPath: given, isDirectory: &isFolder), isFolder.boolValue
    else { throw .storageFailed("UNICORD_LOCAL: \(given)") }
    return URL(filePath: given, directoryHint: .isDirectory)
  }
}
