// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Soda",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(name: "Soda", targets: ["Soda"]),
        .library(name: "SodaCore", targets: ["SodaCore"]),
        .library(name: "SodaUI", targets: ["SodaUI"])
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.5.0")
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
        .executableTarget(
            name: "Soda",
            dependencies: ["SodaCore", "SodaUI"]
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
