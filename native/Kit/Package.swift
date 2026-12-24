// swift-tools-version: 6.0
// The rules, stores and models of the native macOS app (Nibtree Native). No SwiftUI or AppKit in here, so it also
// compiles and tests on Linux.
import PackageDescription

let package = Package(
    name: "NibtreeKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NibtreeKit", targets: ["NibtreeKit"]),
    ],
    targets: [
        .target(name: "NibtreeKit"),
        .testTarget(name: "NibtreeKitTests", dependencies: ["NibtreeKit"]),
    ]
)
