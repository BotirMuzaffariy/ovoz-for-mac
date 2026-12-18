// swift-tools-version: 6.0
import PackageDescription

// The Rust library is built separately: see build.sh.
let package = Package(
    name: "ovoz",
    platforms: [.macOS(.v14)],
    targets: [
        .systemLibrary(name: "CTinyASR"),
        .target(
            name: "OvozCore",
            dependencies: ["CTinyASR"],
            linkerSettings: [.unsafeFlags(["../tinyasr/target/release/libtinyasr.a"])]
        ),
        .executableTarget(name: "ovoz-cli", dependencies: ["OvozCore"]),
        .executableTarget(name: "Ovoz", dependencies: ["OvozCore"]),
        .testTarget(name: "OvozCoreTests", dependencies: ["OvozCore"]),
    ],
    swiftLanguageModes: [.v5]
)
