// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Pen",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Pen", path: "Sources/Pen")
    ]
)
