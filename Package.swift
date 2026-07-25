// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "ocrbeaver-3000",
    platforms: [
        .iOS("27.0"),
        .macOS("27.0")
    ],
    products: [
        .library(name: "OCRBeaver", targets: ["OCRBeaver"]),
        .executable(name: "ocrbeaver", targets: ["ocrbeaver"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", exact: "1.8.2")
    ],
    targets: [
        .target(
            name: "OCRBeaver",
            path: "ocrbeaver.swiftpm",
            exclude: ["App.swift", "Package.swift", "Store.swift", "View.swift"],
            sources: ["Format.swift", "Model.swift", "Ocr.swift", "Pdf.swift"]
        ),
        .executableTarget(
            name: "ocrbeaver",
            dependencies: [
                "OCRBeaver",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            path: "Sources/ocrbeaver"
        ),
        .testTarget(
            name: "Tests",
            dependencies: ["OCRBeaver"],
            path: "Tests",
            resources: [.copy("Fixtures")]
        )
    ]
)
