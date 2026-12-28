// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DoggoBlocker",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DoggoBlocker", targets: ["DoggoBlocker"])
    ],
    targets: [
        .executableTarget(
            name: "DoggoBlocker",
            path: "Sources/DoggoBlocker",
            resources: [.copy("Resources/Breeds")],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
            ]),
        .testTarget(name: "DoggoBlockerTests", dependencies: ["DoggoBlocker"]),
    ]
)
