// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Soda",
    platforms: [
        .macOS(.v26),
        .iOS(.v26)
    ],
    products: [
        .library(name: "SodaCore", targets: ["SodaCore"]),
        .library(name: "SodaUI", targets: ["SodaUI"])
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.5.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")
    ],
    targets: [
        .target(
            name: "SodaCore",
            dependencies: [
                .product(name: "Markdown", package: "swift-markdown")
            ]
        ),
        .target(
            name: "SodaUI",
            dependencies: ["SodaCore"],
            resources: [
                .copy("Resources/mermaid.min.js")
            ]
        ),
        .testTarget(
            name: "SodaCoreTests",
            dependencies: ["SodaCore"]
        ),
        .testTarget(
            name: "SodaUITests",
            dependencies: ["SodaCore", "SodaUI"]
        )
    ]
)
