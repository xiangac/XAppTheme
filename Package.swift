// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "XAppTheme",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "XAppTheme", targets: ["XAppTheme"]),
    ],
    dependencies: [
        .package(url: "https://github.com/muskspace0806-prog/ZWB_SwiftSVGAPlayer.git", from: "1.0.5"),
    ],
    targets: [
        .target(
            name: "XAppTheme",
            dependencies: [
                .product(name: "SwiftSVGAPlayer", package: "ZWB_SwiftSVGAPlayer"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
