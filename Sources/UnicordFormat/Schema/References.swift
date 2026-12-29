/// The files a reference may resolve to, those the identity checks kept, and the steps that
/// resolve one (`spec/format/identity.md`, References).
struct References {
  /// How a reference matched its file.
  enum Step: Sendable, Hashable { case name, formerName, alias }

  enum Resolution: Sendable, Hashable {
    case resolved(file: Int, step: Step)
    case ambiguous
    case unresolved
  }

  private struct Target {
    let file: Int
    let type: String
  }

  private let targets: [Target]
  /// The targets each step matches, by the bytes of the name written, so a reference is found
  /// without passing over every file.
  private let byStep: [Step: [[UInt8]: [Int]]]

  init(_ files: [FolderEntry]) {
    var targets: [Target] = []
    var byStep: [Step: [[UInt8]: [Int]]] = [:]
    for index in files.indices {
      let file = files[index]
      guard file.kept, let type = file.type, Header.identityTypes.contains(type),
        let name = file.name
      else { continue }
      let target = targets.count
      targets.append(Target(file: index, type: type))
      let names: [(Step, [String])] = [
        (.name, [name]), (.formerName, file.formerNames.map(\.name)), (.alias, file.aliases),
      ]
      for (step, written) in names {
        for key in Set(written.map { Array($0.utf8) }) {
          byStep[step, default: [:]][key, default: []].append(target)
        }
      }
    }
    self.targets = targets
    self.byStep = byStep
  }

  /// Resolves `text` among the files of `types` that `accept` takes: each step that matches one
  /// file resolves it, one that matches more is ambiguous, one that matches none passes on.
  func resolve(
    _ text: String, types: Set<String>, accept: (Int) -> Bool = { _ in true }
  ) -> Resolution {
    let key = Array(text.utf8)
    for step in [Step.name, .formerName, .alias] {
      let found = (byStep[step]?[key] ?? []).map { targets[$0] }.filter {
        types.contains($0.type) && accept($0.file)
      }
      if found.count == 1 { return .resolved(file: found[0].file, step: step) }
      if found.count > 1 { return .ambiguous }
    }
    return .unresolved
  }
}
