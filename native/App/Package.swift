// swift-tools-version: 6.0
// The native macOS app (Nibtree Native): its screens, composed only of ui/swift components, and the program.
import PackageDescription

let package = Package(
    name: "NibtreeNative",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NibtreeScreens", targets: ["NibtreeScreens"]),
        .executable(name: "NibtreeNative", targets: ["NibtreeNative"]),
    ],
    dependencies: [
        .package(path: "../Kit"),
        // A package used by path is known by its folder's name, so its products come from "swift".
        .package(path: "../../ui/swift"),
    ],
    targets: [
        .target(
            name: "NibtreeScreens",
            dependencies: [
                .product(name: "NibtreeKit", package: "Kit"),
                .product(name: "NibtreeUI", package: "swift"),
                .product(name: "NibtreeTokens", package: "swift"),
            ]),
        .executableTarget(
            name: "NibtreeNative",
            dependencies: [
                "NibtreeScreens",
                .product(name: "NibtreeKit", package: "Kit"),
                .product(name: "NibtreeUI", package: "swift"),
            ]),
        .testTarget(name: "NibtreeScreensTests", dependencies: ["NibtreeScreens"]),
    ]
)
