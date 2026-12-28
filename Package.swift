// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WiFiChannelScanner",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "WiFiChannelScanner",
            targets: ["WiFiChannelScanner"]
        )
    ],
    targets: [
        .executableTarget(
            name: "WiFiChannelScanner",
            path: "Sources/WiFiChannelScanner",
            linkerSettings: [
                .linkedFramework("CoreWLAN"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
