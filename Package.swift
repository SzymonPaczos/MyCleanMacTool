// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "MyCleanMacTool",
  platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(name: "MyCleanMacTool"),
    .testTarget(
      name: "MyCleanMacToolTests", dependencies: ["MyCleanMacTool"],
      path: "tests/MyCleanMacToolTests"),
  ]
)
