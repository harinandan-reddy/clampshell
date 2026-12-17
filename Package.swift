// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "clampshell",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "clampshell",
            path: "Sources/clampshell",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("CoreGraphics"),
            ]
        )
    ]
)
