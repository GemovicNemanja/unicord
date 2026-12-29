/// The identity checks across a folder's files (`spec/format/identity.md`), in the page's order: a
/// file left out by one takes no part in the next, holds no name and is resolved by no reference.
enum Identity {
  /// The name sets: trackers, collections, items and dashboards share one, and custom templates
  /// have one of their own.
  static func nameSet(of type: String?) -> Int? {
    switch type {
    case "tracker", "collection", "library", "dashboard": 0
    case "template": 1
    default: nil
    }
  }

  static func check(_ files: inout [FolderEntry]) {
    let identified = files.indices.filter {
      files[$0].kept && Header.identityTypes.contains(files[$0].type ?? "")
    }
    var byID: [String: [Int]] = [:]
    for index in identified {
      if let id = files[index].at(["id"])?.string { byID[id, default: []].append(index) }
    }
    for group in byID.values where group.count > 1 {
      for index in group { files[index].leave(.identityConflict, ["id"]) }
    }
    for index in identified where files[index].kept {
      if let name = files[index].name, !sameName(name, files[index].basename) {
        files[index].report(.namePathMismatch, ["name"])
      }
    }
    for set in [0, 1] {
      func members() -> [Int] {
        identified.filter { files[$0].kept && nameSet(of: files[$0].type) == set }
      }
      basenames(members(), &files)
      sharedNames(members(), &files)
      formerNamesReused(members(), &files)
      formerNameEntries(members(), &files)
    }
    logFolders(&files)
  }

  /// Two files with one file name: the one whose path sorts first by bytes keeps it.
  private static func basenames(_ members: [Int], _ files: inout [FolderEntry]) {
    var byBasename: [String: [Int]] = [:]
    for index in members { byBasename[files[index].basename, default: []].append(index) }
    for group in byBasename.values where group.count > 1 {
      let sorted = group.sorted {
        Array(files[$0].path.utf8).lexicographicallyPrecedes(Array(files[$1].path.utf8))
      }
      for index in sorted.dropFirst() { files[index].leave(.basenameCollision, []) }
    }
  }

  /// Two files with one name: the one named after it keeps it; when none is, none does.
  private static func sharedNames(_ members: [Int], _ files: inout [FolderEntry]) {
    var byName: [String: [Int]] = [:]
    for index in members {
      if let name = files[index].name { byName[name, default: []].append(index) }
    }
    for (name, group) in byName where group.count > 1 {
      let matching = group.filter { sameName(files[$0].basename, name) }
      for index in group where !(matching.count == 1 && matching[0] == index) {
        files[index].leave(.nameConflict, ["name"])
      }
    }
  }

  /// A name another file lists as a former name.
  private static func formerNamesReused(_ members: [Int], _ files: inout [FolderEntry]) {
    var listedBy: [String: Set<Int>] = [:]
    for index in members {
      for former in files[index].formerNames { listedBy[former.name, default: []].insert(index) }
    }
    for index in members {
      guard let name = files[index].name else { continue }
      if listedBy[name, default: []].contains(where: { $0 != index }) {
        files[index].leave(.nameConflict, ["name"])
      }
    }
  }

  /// A former name that is the file's own name or that another file lists too.
  private static func formerNameEntries(_ members: [Int], _ files: inout [FolderEntry]) {
    var listedBy: [String: Set<Int>] = [:]
    for index in members {
      for former in files[index].formerNames { listedBy[former.name, default: []].insert(index) }
    }
    for index in members {
      for former in files[index].formerNames {
        let own = files[index].name.map { sameName($0, former.name) } ?? false
        if own || listedBy[former.name, default: []].count > 1 {
          files[index].report(.nameConflict, former.pointer, leavingOut: former.pointer)
        }
      }
    }
  }

  /// A log whose folder is not its tracker's name (`spec/format/identity.md`, Logs and their
  /// folder).
  private static func logFolders(_ files: inout [FolderEntry]) {
    var trackers: [String: String] = [:]
    for file in files where file.kept && file.type == "tracker" {
      if let id = file.at(["id"])?.string, let name = file.name { trackers[id] = name }
    }
    for index in files.indices where files[index].kept && files[index].type == "log" {
      guard let id = files[index].at(["tracker"])?.string, let name = trackers[id],
        let folder = files[index].folders.last
      else { continue }
      if !sameName(folder, name) { files[index].report(.logFolderStale, []) }
    }
  }
}
