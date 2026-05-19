// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Dropover",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "Dropover",
            path: "Sources/Dropover"
        ),
        .testTarget(
            name: "DropoverTests",
            dependencies: ["Dropover"],
            path: "Tests/DropoverTests"
        )
    ]
)
