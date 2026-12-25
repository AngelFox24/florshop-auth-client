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
        .package(path: "../florshop-dtos")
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
