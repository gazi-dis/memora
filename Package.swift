// swift-tools-version: 5.8
import PackageDescription

let package = Package(
    name: "Memora",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Memora", targets: ["Memora"])
    ],
    targets: [
        .executableTarget(
            name: "Memora",
            path: "Sources/Memora",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        )
    ]
)
