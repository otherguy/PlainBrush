// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BrushKit",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [.library(name: "BrushKit", targets: ["BrushKit"])],
    targets: [
        .target(name: "BrushKit"),
        .testTarget(name: "BrushKitTests", dependencies: ["BrushKit"])
    ]
)
