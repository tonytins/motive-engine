// swift-tools-version: 6.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "MotiveEngineExamples",
    platforms: [.macOS(.v10_15)],
    products: [
        .executable(name: "NewbieHouse", targets: ["NewbieHouse"]),
    ],
    dependencies: [
        // The engine this example demonstrates, from the repository root.
        .package(name: "MotiveEngine", path: ".."),
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.0"),
    ],
    targets: [
        .executableTarget(
            name: "NewbieHouse",
            dependencies: [
                .product(name: "MotiveEngine", package: "MotiveEngine"),
                .product(name: "MotiveEngineSWAF", package: "MotiveEngine"),
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "NewbieHouse",
            resources: [
                .copy("lot.xml"),
                .copy("swaf.xml"),
                .copy("Content"),
            ],
        ),
        .testTarget(
            name: "NewbieHouseTests",
            dependencies: ["NewbieHouse"],
        ),
    ],
    swiftLanguageModes: [.v6],
)
