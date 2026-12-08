// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "com.stevendecock.cordova.lytics",
    platforms: [.iOS(.v14)],
    products: [
        .library(name: "com.stevendecock.cordova.lytics", targets: ["CordovaLytics"])
    ],
    dependencies: [
        .package(url: "https://github.com/apache/cordova-ios.git", branch: "master"),
        .package(url: "https://github.com/lytics/ios-sdk.git", exact: "0.0.1"),
        .package(url: "https://github.com/Flight-School/AnyCodable.git", from: "0.6.7")
    ],
    targets: [
        .target(
            name: "CordovaLytics",
            dependencies: [
                .product(name: "Cordova", package: "cordova-ios"),
                .product(name: "Lytics", package: "ios-sdk"),
                .product(name: "AnyCodable", package: "anycodable")
            ],
            path: "src/ios"
        )
    ]
)
