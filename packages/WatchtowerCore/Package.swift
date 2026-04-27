// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WatchtowerCore",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "WatchtowerCore",
            targets: ["WatchtowerCore"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "WatchtowerCore",
            dependencies: [],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "WatchtowerCoreTests",
            dependencies: ["WatchtowerCore"]
        )
    ]
)
