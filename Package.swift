// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PaintScopeCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "PaintScopeCore", targets: ["PaintScopeCore"])
    ],
    targets: [
        .target(name: "PaintScopeCore"),
        .testTarget(name: "PaintScopeCoreTests", dependencies: ["PaintScopeCore"])
    ],
    swiftLanguageVersions: [.v5]
)
