// swift-tools-version: 6.4

import AppleProductTypes
import PackageDescription

let package = Package(
    name: "ocrbeaver-3000",
    platforms: [
        .iOS("27.0")
    ],
    products: [
        .iOSApplication(
            name: "ocrbeaver-3000",
            targets: ["App"],
            bundleIdentifier: "berlin.amort.ocrbeaver3000",
            teamIdentifier: "",
            displayVersion: "3000.1",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .magnifyingglass),
            accentColor: .presetColor(.orange),
            supportedDeviceFamilies: [.pad],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeLeft,
                .landscapeRight
            ]
        )
    ],
    targets: [
        .executableTarget(name: "App", path: ".")
    ]
)
