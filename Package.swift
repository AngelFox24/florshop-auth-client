// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "florshop-auth-client",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "FlorShopAuthClient",
            targets: ["FlorShopAuthClient"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/vapor/vapor.git", from: "4.115.0"),
        .package(url: "https://github.com/vapor/jwt.git", exact: "5.1.2"),
        .package(url: "https://github.com/AngelFox24/florshop-dtos.git", exact: "1.0.35")
    ],
    targets: [
        .target(
            name: "FlorShopAuthClient",
            dependencies: [
                .product(name: "Vapor", package: "vapor"),
                .product(name: "JWT", package: "jwt"),
                .product(name: "FlorShopDTOs", package: "florshop-dtos")
            ]
        ),
        .testTarget(
            name: "FlorShopAuthClientTests",
            dependencies: ["FlorShopAuthClient"]
        ),
    ]
)
