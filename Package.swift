// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Caffinator",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Caffinator",
            path: "Sources/Caffinator"
        )
    ]
)
