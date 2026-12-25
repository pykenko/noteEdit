// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "noteEdit",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "noteEdit", path: "Sources/noteEdit")]
)
