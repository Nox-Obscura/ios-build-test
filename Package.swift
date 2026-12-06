// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NativeLab",
    platforms: [.iOS(.v17)],
    products: [.library(name: "NativeLab", targets: ["NativeLab"])],
    targets: [.target(name: "NativeLab", path: "Sources")]
)
