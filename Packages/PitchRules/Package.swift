// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PitchRules",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PitchRules", targets: ["PitchRules"])
    ],
    targets: [
        .target(
            name: "PitchRules",
            resources: [.copy("Rules")]
        ),
        .testTarget(
            name: "PitchRulesTests",
            dependencies: ["PitchRules"]
        )
    ]
)
