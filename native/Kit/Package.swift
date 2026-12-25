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
        // The Rust core's C interface. native/scripts/core.sh builds the library and prints where it is, so every
        // `swift build` and `swift test` needs its flags. The system libraries are the ones rustc lists for it.
        .target(
            name: "CNibtree",
            linkerSettings: [
                .linkedLibrary("nibtree_native"),
                .linkedLibrary("z"),
                .linkedLibrary("ssl", .when(platforms: [.linux])),
                .linkedLibrary("crypto", .when(platforms: [.linux])),
                .linkedLibrary("gcc_s", .when(platforms: [.linux])),
                .linkedLibrary("m", .when(platforms: [.linux])),
                .linkedFramework("AppKit", .when(platforms: [.macOS])),
                .linkedFramework("CoreFoundation", .when(platforms: [.macOS])),
                .linkedFramework("CoreServices", .when(platforms: [.macOS])),
                .linkedFramework("Foundation", .when(platforms: [.macOS])),
                .linkedFramework("Security", .when(platforms: [.macOS])),
                .linkedLibrary("iconv", .when(platforms: [.macOS])),
                .linkedLibrary("objc", .when(platforms: [.macOS])),
            ]),
        .target(name: "NibtreeKit", dependencies: ["CNibtree"]),
        // The fixtures are read by their path: the current app's tests read them too.
        .testTarget(name: "NibtreeKitTests", dependencies: ["NibtreeKit"], exclude: ["Fixtures"]),
    ]
)
