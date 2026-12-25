// swift-tools-version:5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "BeakyCore"),
    .testTarget(name: "BeakyCoreTests", dependencies: ["BeakyCore"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Beaky", dependencies: ["BeakyCore"]))
#endif

let package = Package(name: "Beaky", platforms: [.macOS(.v14)], targets: targets)
