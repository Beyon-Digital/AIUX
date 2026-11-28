// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AIUXSwiftUI",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "AIUXSwiftUI", targets: ["AIUXSwiftUI"]),
        .library(name: "AIUXElements", targets: ["AIUXElements"]),
    ],
    targets: [
        .target(name: "AIUXElements"),
        .target(name: "AIUXSwiftUI", dependencies: ["AIUXElements"]),
        .testTarget(name: "AIUXSwiftUITests", dependencies: ["AIUXSwiftUI"]),
        .testTarget(name: "AIUXElementsTests", dependencies: ["AIUXElements"]),
    ],
    swiftLanguageModes: [.v5]
)
