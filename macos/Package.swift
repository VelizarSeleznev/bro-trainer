// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "BroTrainerCore",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "BroTrainerCore", targets: ["BroTrainerCore"]),
        .library(name: "BroTrainerAppSupport", targets: ["BroTrainerAppSupport"]),
        .executable(name: "BroTrainerApp", targets: ["BroTrainerApp"]),
    ],
    targets: [
        .target(name: "BroTrainerCore"),
        .target(name: "BroTrainerAppSupport", dependencies: ["BroTrainerCore"]),
        .executableTarget(
            name: "BroTrainerApp",
            dependencies: ["BroTrainerCore", "BroTrainerAppSupport"],
            path: "AppScaffold"
        ),
        .testTarget(name: "BroTrainerCoreTests", dependencies: ["BroTrainerCore"]),
        .testTarget(name: "BroTrainerAppSupportTests", dependencies: ["BroTrainerAppSupport", "BroTrainerCore"]),
    ]
)
