// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SessionComposer",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", from: "1.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "SessionComposer",
            dependencies: ["SwiftTerm"],
            path: "Sources/SessionComposer",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
