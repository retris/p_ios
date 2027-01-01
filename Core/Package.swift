// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Core",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "PharmacyCore", targets: ["PharmacyCore"])],
    targets: [
        .target(name: "PharmacyCore"),
        .testTarget(name: "PharmacyCoreTests", dependencies: ["PharmacyCore"], resources: [.copy("Fixtures")]),
    ]
)
