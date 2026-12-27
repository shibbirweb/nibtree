// swift-tools-version: 6.0
// The Swift version of the UI library (ui/web): the same components with the same names (an `N` before each, so
// they never clash with SwiftUI's own), built only on the design tokens that `bun run ui:tokens` writes into
// Sources/NibtreeTokens. The native app (Nibtree Native) is composed from these components.
import PackageDescription

// The colors of code need no macOS, so Linux builds and tests them, and only them.
let codeTargets: [Target] = [
    .target(name: "NibtreeCode"),
    // The samples are read by their paths: some of them are Swift and C++ files.
    .testTarget(name: "NibtreeCodeTests", dependencies: ["NibtreeCode"], exclude: ["Offers.json", "Samples"]),
]

#if os(Linux)
let products: [Product] = [.library(name: "NibtreeCode", targets: ["NibtreeCode"])]
let targets = codeTargets
#else
let products: [Product] = [
    .library(name: "NibtreeUI", targets: ["NibtreeUI"]),
    .library(name: "NibtreeTokens", targets: ["NibtreeTokens"]),
    .executable(name: "NibtreeShowcase", targets: ["NibtreeShowcase"]),
]
let targets: [Target] = codeTargets + [
    .target(name: "NibtreeTokens"),
    .target(name: "NibtreeUI", dependencies: ["NibtreeCode", "NibtreeTokens"]),
    .executableTarget(name: "NibtreeShowcase", dependencies: ["NibtreeUI", "NibtreeTokens"]),
    .testTarget(name: "NibtreeUITests", dependencies: ["NibtreeCode", "NibtreeUI", "NibtreeTokens"]),
]
#endif

let package = Package(name: "NibtreeUI", platforms: [.macOS(.v14)], products: products, targets: targets)
