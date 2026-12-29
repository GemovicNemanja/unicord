import Foundation

/// Where the app reads and writes the person's files: `~/Unicord`, unless the launch arguments name
/// another folder with `-UnicordDataFolder <path>`, as development builds, tests and snapshots do.
public enum DataFolder {
  /// The launch argument that names a data folder.
  public static let argument = "-UnicordDataFolder"

  /// The folder the arguments name, else `Unicord` in `home`. A relative path is taken from
  /// `workingDirectory`; the shell has already expanded `~`.
  public static func resolve(arguments: [String], home: URL, workingDirectory: URL) -> URL {
    if let at = arguments.firstIndex(of: argument), arguments.indices.contains(at + 1) {
      let path = arguments[at + 1]
      if path.hasPrefix("/") { return URL(filePath: path).standardizedFileURL }
      return workingDirectory.appending(path: path).standardizedFileURL
    }
    return home.appending(path: "Unicord", directoryHint: .isDirectory)
  }

  /// Creates the folder, and any folder above it, when it is not there; leaves one that is
  /// untouched.
  public static func ensureExists(_ folder: URL, fileManager: FileManager = .default) throws {
    try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
  }
}
