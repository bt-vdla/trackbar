// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Trackbar",
    platforms: [.macOS(.v26)],   // real liquid glass starts at 26
    targets: [.executableTarget(name: "Trackbar", path: "Sources/Trackbar")],
    swiftLanguageModes: [.v5]
)
