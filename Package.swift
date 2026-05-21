// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "MouseMapper",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MouseMapper", targets: ["MouseMapper"])
    ],
    targets: [
        .executableTarget(
            name: "MouseMapper",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
