// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "RedirectIntegration",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(
            name: "swift-secure-authentication",
            path: "../.."
        )
    ],
    targets: [
        .executableTarget(
            name: "RedirectIntegration",
            dependencies: [
                .product(
                    name: "SwiftSecureAuthentication",
                    package: "swift-secure-authentication"
                )
            ]
        )
    ]
)