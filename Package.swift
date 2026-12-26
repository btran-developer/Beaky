// swift-tools-version:5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "BeakyCore"),
    .testTarget(name: "BeakyCoreTests", dependencies: ["BeakyCore"], exclude: ["Saved"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Beaky", dependencies: ["BeakyCore"]))
// A sandboxed command line tool must carry its own identifier, so its Info.plist goes inside the binary.
targets.append(.executableTarget(name: "BeakyTray", dependencies: ["BeakyCore"], linkerSettings: [
    .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", "scripts/Tray-Info.plist"]),
]))
#endif

let package = Package(name: "Beaky", platforms: [.macOS(.v14)], targets: targets)
