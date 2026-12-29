// swift-tools-version: 6.2
import Foundation
import PackageDescription

// The app's views and view models (apps/macos/AGENTS.md), built by the app target and tested here
// with nothing on screen. It reaches the core through UnicordService, the repository's root
// package, draws with Keel's design system and opens windows through Keel's window follower. A path dependency's identity is its folder's name,
// which differs between clones and worktrees, so it is read from where this manifest sits.

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let service: Target.Dependency = .product(
  name: "UnicordService", package: root.lastPathComponent.lowercased())
// The tests also call the operations MCP's tools run, to show the panel logs what an agent would.
let operations: Target.Dependency = .product(
  name: "UnicordMCP", package: root.lastPathComponent.lowercased())

let package = Package(
  name: "UnicordUI",
  defaultLocalization: "en",
  platforms: [.macOS(.v26)],
  products: [.library(name: "UnicordUI", targets: ["UnicordUI"])],
  dependencies: [
    .package(path: "../../.."),
    .package(url: "https://github.com/GemovicNemanja/keel.git", exact: "0.3.1"),
  ],
  targets: [
    .target(
      name: "UnicordUI",
      dependencies: [
        service, .product(name: "KeelCharts", package: "keel"),
        .product(name: "KeelDesign", package: "keel"),
        .product(name: "KeelDesignConfig", package: "keel"),
        .product(name: "KeelMacEdge", package: "keel"),
      ],
      resources: [.process("Resources")]),
    .testTarget(
      name: "UnicordUITests",
      dependencies: [
        "UnicordUI", service, operations, .product(name: "KeelSnapshots", package: "keel"),
      ]),
  ],
  swiftLanguageModes: [.v6]
)
