// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AutoClick",
    platforms: [.macOS(.v26)],
    targets: [.executableTarget(name: "AutoClick")],
    swiftLanguageModes: [.v5]
)
