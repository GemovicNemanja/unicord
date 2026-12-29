// The product version, read from apps/macos/Config/Version.xcconfig, compiled in through this
// folder's link (AGENTS.md §5).
enum Version {
  static let marketing: String = {
    let text = String(decoding: PackageResources.Version_xcconfig, as: UTF8.self)
    for line in text.split(whereSeparator: \.isNewline) {
      let parts = line.split(separator: "=", maxSplits: 1)
      guard parts.count == 2,
        parts[0].trimmingCharacters(in: .whitespaces) == "MARKETING_VERSION"
      else { continue }
      return parts[1].trimmingCharacters(in: .whitespaces)
    }
    return "unknown"
  }()
}
