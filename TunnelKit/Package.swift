// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TunnelKit",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "TunnelKit",
            targets: ["TunnelKit"]
        )
    ],
    targets: [
        .target(
            name: "TunnelKit"
        ),
        .testTarget(
            name: "TunnelKitTests",
            dependencies: ["TunnelKit"]
        )
    ]
)
