// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LLMBridge",
    platforms: [
        .iOS("26.0"),
        .macOS("26.0"),
        .visionOS("26.0"),
    ],
    products: [
        .library(
            name: "LLMBridge",
            targets: ["LLMBridge"]
        ),
        .executable(
            name: "llmbridge-demo",
            targets: ["LLMBridgeDemo"]
        ),
    ],
    targets: [
        .target(
            name: "LLMBridge",
            path: "Sources/LLMBridge"
        ),
        .executableTarget(
            name: "LLMBridgeDemo",
            dependencies: ["LLMBridge"],
            path: "Sources/LLMBridgeDemo"
        ),
        .testTarget(
            name: "LLMBridgeTests",
            dependencies: ["LLMBridge"],
            path: "Tests/LLMBridgeTests"
        ),
    ]
)
