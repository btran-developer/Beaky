// swift-tools-version:5.9
import PackageDescription

// `scripts/build.sh --test` makes a copy for tests with real agents. It has names of its own, so it can't meet the Beaky that you use.
let forTests = Context.environment["BEAKY_TEST"] != nil
let names: [SwiftSetting] = forTests ? [.define("BEAKY_TEST")] : []

var dependencies: [Package.Dependency] = []
var targets: [Target] = [
    .target(name: "BeakyCore", swiftSettings: names),
    .testTarget(name: "BeakyCoreTests", dependencies: ["BeakyCore"], exclude: ["Saved"]),
]
#if os(macOS)
// The only outside code in Beaky. This is version 2.11.1, named by its commit, so a build can never pick up anything else.
dependencies.append(.package(url: "https://github.com/sparkle-project/Sparkle", revision: "7653e0fd5fedeac1951de8059ca891396f8b808c"))
targets.append(.executableTarget(name: "Beaky", dependencies: ["BeakyCore", .product(name: "Sparkle", package: "Sparkle")], swiftSettings: names, linkerSettings: [
    .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path/../Frameworks"]),
]))
// A sandboxed command line tool must carry its own identifier, so its Info.plist goes inside the binary.
targets.append(.executableTarget(name: "BeakyTray", dependencies: ["BeakyCore"], linkerSettings: [
    .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", forTests ? ".build-test/Tray-Info.plist" : "scripts/Tray-Info.plist"]),
]))
#endif

let package = Package(name: "Beaky", platforms: [.macOS(.v14)], dependencies: dependencies, targets: targets)
