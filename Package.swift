// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ak820-pro-macos",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AK820Kit", targets: ["AK820Kit"]),
        .executable(name: "ak820", targets: ["ak820"]),
        .executable(name: "AK820App", targets: ["AK820App"]),
    ],
    targets: [
        .target(name: "AK820Kit"),
        .executableTarget(name: "ak820", dependencies: ["AK820Kit"]),
        .executableTarget(name: "AK820App", dependencies: ["AK820Kit"], resources: [.copy("Resources/oficial.gif")]),
        .testTarget(name: "AK820KitTests", dependencies: ["AK820Kit"]),
        .testTarget(name: "AK820AppTests", dependencies: ["AK820App", "AK820Kit"]),
    ]
)
