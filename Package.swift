// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Lanes",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Lanes", path: "Sources/Lanes")
    ]
)
