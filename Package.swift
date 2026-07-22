// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MembershipKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "MembershipKit", targets: ["MembershipKit"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/RevenueCat/purchases-ios-spm.git",
            exact: "5.78.0"
        )
    ],
    targets: [
        .target(
            name: "MembershipKit",
            dependencies: [
                .product(name: "RevenueCat", package: "purchases-ios-spm")
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "MembershipKitTests",
            dependencies: ["MembershipKit"]
        )
    ]
)
