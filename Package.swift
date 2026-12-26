// swift-tools-version:5.9
import PackageDescription

var dependencies: [Package.Dependency] = []
var targets: [Target] = [
    .target(name: "BeakyCore"),
    .testTarget(name: "BeakyCoreTests", dependencies: ["BeakyCore"], exclude: ["Saved"]),
]
#if os(macOS)
// The only outside code in Beaky. One exact version, so a build never picks up something nobody looked at.
dependencies.append(.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1"))
targets.append(.executableTarget(name: "Beaky", dependencies: ["BeakyCore", .product(name: "Sparkle", package: "Sparkle")], linkerSettings: [
    .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path/../Frameworks"]),
]))
// A sandboxed command line tool must carry its own identifier, so its Info.plist goes inside the binary.
targets.append(.executableTarget(name: "BeakyTray", dependencies: ["BeakyCore"], linkerSettings: [
    .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", "scripts/Tray-Info.plist"]),
]))
#endif

let package = Package(name: "Beaky", platforms: [.macOS(.v14)], dependencies: dependencies, targets: targets)
