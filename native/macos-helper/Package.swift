// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "slhelper",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "slhelper"),
    ]
)
