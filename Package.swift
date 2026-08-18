// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GatewayDNS",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "GatewayDNSCore", targets: ["GatewayDNSCore"]),
    ],
    targets: [
        .target(name: "GatewayDNSCore"),
        .testTarget(
            name: "GatewayDNSCoreTests",
            dependencies: ["GatewayDNSCore"]
        ),
    ]
)
