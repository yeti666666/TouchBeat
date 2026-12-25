// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "TouchBeat",
    platforms: [.macOS("14.2")],
    targets: [.executableTarget(name: "TouchBeat", path: "Sources", linkerSettings: [
        .linkedFramework("AppKit"), .linkedFramework("CoreAudio"), .linkedFramework("AVFoundation"),
        .linkedFramework("AudioToolbox"), .linkedFramework("Accelerate"), .linkedFramework("IOKit"),
        .linkedFramework("ServiceManagement")
    ])]
)
