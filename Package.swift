// swift-tools-version:5.9

import PackageDescription

let package = Package(
    name: "macocr",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
    ],
    targets: [
        .target(name: "MacOCRLib", dependencies: [
            .product(name: "ArgumentParser", package: "swift-argument-parser"),
        ], path: "Sources/macocr"),
        .executableTarget(name: "macocr", dependencies: ["MacOCRLib"],
                          path: "Sources/macorcli"),
        .testTarget(name: "MacOCRTests", dependencies: ["MacOCRLib"],
                    resources: [.copy("Fixtures")]),
    ]
)
