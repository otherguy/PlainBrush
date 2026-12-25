// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SonicareProbe",
    platforms: [.macOS(.v26)],
    dependencies: [.package(path: "../Packages/BrushKit")],
    targets: [
        .executableTarget(name: "SonicareProbe", dependencies: ["BrushKit"])
    ]
)
