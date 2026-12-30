// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentPier",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.0.0"),
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", from: "1.2.0"),
    ],
    targets: [
        .executableTarget(
            name: "AgentPier",
            dependencies: ["SwiftTerm", .product(name: "WhisperKit", package: "argmax-oss-swift")],
            path: "Sources/AgentPier",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
