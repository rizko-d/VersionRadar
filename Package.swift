// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VersionRadar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "VersionRadar", targets: ["VersionRadar"])
    ],
    targets: [
        .executableTarget(
            name: "VersionRadar",
            path: "Sources/VersionRadar"
        )
    ]
)
