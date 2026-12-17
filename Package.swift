// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Soda",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(name: "Soda", targets: ["Soda"]),
        .library(name: "SodaCore", targets: ["SodaCore"])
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
        .executableTarget(
            name: "Soda",
            dependencies: ["SodaCore"],
            resources: [
                .copy("Resources/mermaid.min.js")
            ]
        ),
        .testTarget(
            name: "SodaCoreTests",
            dependencies: ["SodaCore"]
        )
    ]
)
