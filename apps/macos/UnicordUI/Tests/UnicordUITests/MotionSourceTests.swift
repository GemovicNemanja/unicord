import Foundation
import Testing

/// Every animation in the menu names one of Keel's motion tokens, through Keel's `keel…`
/// modifiers: no source here names a spring, a curve, a duration or `withAnimation`, or an
/// `.animation(`, `.transition(` or `.contentTransition(` of its own. The model publishes whole
/// states, so it animates nothing: one animation round a state would move every colour and word.
struct MotionSourceTests {
  static func sources() throws -> [(name: String, text: String)] {
    let folder = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../Sources/UnicordUI").standardizedFileURL
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".swift") }.sorted()
    return try names.map {
      ($0, try String(contentsOf: folder.appending(path: $0), encoding: .utf8))
    }
  }

  @Test func everyAnimationNamesAKeelMotionToken() throws {
    let forbidden = try NSRegularExpression(
      pattern: [
        #"withAnimation\s*\("#, #"(?<![A-Za-z])Spring\("#, #"\.spring\("#, #"\.easeIn"#,
        #"\.easeOut"#, #"\.linear\("#, #"\.bouncy"#, #"\.snappy"#, #"\.smooth\b"#,
        #"repeatForever"#, #"\.interactiveSpring"#,
        #"\.(animation|transition|contentTransition)\("#,
      ].joined(separator: "|"))
    let sources = try Self.sources()
    #expect(sources.contains { $0.name == "MenuPanel.swift" })
    for (name, text) in sources {
      for (number, line) in text.components(separatedBy: .newlines).enumerated() {
        let range = NSRange(line.startIndex..., in: line)
        #expect(
          forbidden.firstMatch(in: line, range: range) == nil,
          "\(name):\(number + 1) names a Keel motion token instead: \(line)")
      }
    }
  }

  @Test func theModelPublishesNoStateInAnAnimation() throws {
    let model = try #require(try Self.sources().first { $0.name == "MenuModel.swift" })
    #expect(!model.text.contains("Animation"))
    #expect(!model.text.contains("keelAnimates"))
  }

  /// The menu leaves the system's panel material in place: Keel lays its tint over it.
  @Test func nothingClearsTheMenuBarPanelsMaterial() throws {
    for (name, text) in try Self.sources() {
      #expect(!text.contains("NSVisualEffectView"), "\(name)")
      #expect(!text.contains("maskImage"), "\(name)")
    }
  }
}
