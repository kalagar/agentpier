// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gorge",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.0.0"),
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", from: "1.2.0"),
    ],
    targets: [
        .executableTarget(
            name: "Gorge",
            dependencies: ["SwiftTerm", .product(name: "WhisperKit", package: "argmax-oss-swift")],
            path: "Sources/Gorge",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
