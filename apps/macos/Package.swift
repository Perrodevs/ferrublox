// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FerruBlox",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "FerruBlox", targets: ["FerruBlox"])
    ],
    targets: [
        .target(
            name: "FerruPlatform",
            linkerSettings: [.linkedLibrary("ferrublox_ffi")]
        ),
        .executableTarget(name: "FerruBlox", dependencies: ["FerruPlatform"]),
        .testTarget(name: "FerruPlatformTests", dependencies: ["FerruPlatform"]),
        .testTarget(name: "FerruBloxTests", dependencies: ["FerruBlox", "FerruPlatform"])
    ]
)
