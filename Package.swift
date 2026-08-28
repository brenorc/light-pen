// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LightPen",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "LightPen", path: "Sources/Pen")
    ]
)
