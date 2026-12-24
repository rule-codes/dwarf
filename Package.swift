// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "dwarf",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "DWARF", targets: ["DWARF"]),
        .library(name: "DWARF Test Support", targets: ["DWARF Test Support"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"])
    ],
    targets: [
        .target(
            name: "DWARF",
            dependencies: [
                .product(name: "Product Macro", package: "product")
            ]
        ),
        .target(
            name: "DWARF Test Support",
            dependencies: [.target(name: "DWARF")],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "DWARF Tests",
            dependencies: [
                .target(name: "DWARF"),
                .target(name: "DWARF Test Support"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
