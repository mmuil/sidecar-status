// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SidecarStatus",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "sidecar-status", targets: ["SidecarStatus"]),
    ],
    targets: [
        // Detection logic: finds Sidecar's connection and works out which link it uses.
        .target(name: "SidecarCore"),
        // The menu bar app.
        .executableTarget(name: "SidecarStatus", dependencies: ["SidecarCore"]),
        .testTarget(name: "SidecarCoreTests", dependencies: ["SidecarCore"]),
    ]
)
