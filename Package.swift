// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Moler",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Moler", targets: ["Moler"])
    ],
    targets: [
        .executableTarget(
            name: "Moler",
            path: "Sources/Moler"
        ),
        .testTarget(name: "MolerTests", dependencies: ["Moler"])
    ]
)
