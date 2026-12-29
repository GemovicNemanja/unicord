// swift-tools-version: 6.2
import PackageDescription

// The core of Unicord (PLAN.md §2.2). Every module keeps its rule files out of the build. On Linux
// the package holds only the pure modules and their tests; every other target uses Apple
// frameworks and joins only where Darwin is available, so the package resolves and builds on Linux.
// Keel is pinned to one tag (PLAN.md §2.9); every test target loads fixtures through KeelFixtures.

let rules = ["AGENTS.md", "CLAUDE.md"]
let fixtures: Target.Dependency = .product(name: "KeelFixtures", package: "keel")
let yaml: Target.Dependency = .product(name: "KeelYAML", package: "keel")
let formatSpec = [
  "diagnostics.json", "limits.json", "layout.json", "reserved.json", "header.schema.json",
  "tracker.schema.json", "log.schema.json", "collection.schema.json", "item.schema.json",
  "registry.schema.json", "template.schema.json", "pack.schema.json", "dashboard.schema.json",
  "device.schema.json", "units.json",
]
// The settings catalogue, one file per section of the settings file, compiled into the store from
// spec/settings/catalogue through the target's links.
let settingsCatalogue = [
  "agents", "app", "authoring", "backups", "data", "history", "judgement", "mcp", "menu_bar",
  "notifications", "privacy", "quick_log", "reminders", "review", "shortcuts", "time", "timers",
  "units", "widgets",
]

var products: [Product] = [
  .library(name: "UnicordFormat", targets: ["UnicordFormat"]),
  .library(name: "UnicordEngine", targets: ["UnicordEngine"]),
]

var targets: [Target] = [
  // The format's registries, its layout and reserved names, and the schemas its files are bound
  // to are compiled in from spec/format, which the target's links point at, so each has one home
  // and the pure module reads no file.
  .target(
    name: "UnicordFormat", dependencies: [yaml], exclude: rules,
    resources: formatSpec.map { .embedInCode($0) }),
  .target(name: "UnicordEngine", dependencies: ["UnicordFormat"], exclude: rules),
  .testTarget(name: "UnicordFormatTests", dependencies: ["UnicordFormat", yaml, fixtures]),
  .testTarget(name: "UnicordEngineTests", dependencies: ["UnicordEngine", fixtures]),
]

#if canImport(Darwin)
  let watch: Target.Dependency = .product(name: "KeelWatch", package: "keel")

  products += [
    .library(name: "UnicordStore", targets: ["UnicordStore"]),
    .library(name: "UnicordService", targets: ["UnicordService"]),
    .library(name: "UnicordMCP", targets: ["UnicordMCP"]),
    .executable(name: "unicord", targets: ["unicord"]),
    .executable(name: "unicord-eval", targets: ["unicord-eval"]),
  ]

  targets += [
    .target(
      name: "UnicordStore",
      dependencies: [
        "UnicordFormat", "UnicordEngine", .product(name: "KeelFiles", package: "keel"), watch,
        .product(name: "KeelSettings", package: "keel"), yaml,
      ],
      exclude: rules, resources: settingsCatalogue.map { .embedInCode("Catalogue/\($0).json") }),
    .target(
      name: "UnicordService",
      dependencies: [
        "UnicordFormat", "UnicordEngine", "UnicordStore",
        .product(name: "KeelSettings", package: "keel"),
      ],
      exclude: rules),
    // The error registry and the tool schemas are compiled in from spec/mcp through the target's
    // links, and the product version from apps/macos/Config, so each has one home.
    .target(
      name: "UnicordMCP",
      dependencies: [
        "UnicordService", .product(name: "KeelMCP", package: "keel"),
        .product(name: "KeelJSONSchema", package: "keel"), .product(name: "KeelText", package: "keel"),
      ],
      exclude: rules, resources: [.embedInCode("errors.json"), .embedInCode("tools.schema.json")]),
    .executableTarget(
      name: "unicord", dependencies: ["UnicordService", "UnicordMCP"], exclude: rules,
      resources: [.embedInCode("Version.xcconfig")]),
    .executableTarget(
      name: "unicord-eval",
      dependencies: ["UnicordFormat", "UnicordEngine", "UnicordMCP"],
      exclude: rules),
    .testTarget(
      name: "UnicordStoreTests",
      dependencies: ["UnicordStore", watch, fixtures, .product(name: "KeelSettings", package: "keel")]),
    .testTarget(name: "UnicordServiceTests", dependencies: ["UnicordService", fixtures]),
    .testTarget(
      name: "UnicordMCPTests",
      dependencies: [
        "UnicordMCP", fixtures, .product(name: "KeelMCP", package: "keel"),
        .product(name: "KeelJSONSchema", package: "keel"),
      ]),
    .testTarget(
      name: "unicordTests", dependencies: ["unicord", "UnicordMCP", "UnicordService", fixtures]),
    .testTarget(name: "unicord-evalTests", dependencies: ["unicord-eval", fixtures]),
  ]
#endif

let package = Package(
  name: "Unicord",
  platforms: [.macOS(.v26)],
  products: products,
  dependencies: [.package(url: "https://github.com/GemovicNemanja/keel.git", exact: "0.3.1")],
  targets: targets,
  swiftLanguageModes: [.v6]
)
