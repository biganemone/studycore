// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "StudyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StudyCore", targets: ["StudyCore"]),
    ],
    targets: [
        .target(name: "StudyCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .testTarget(name: "StudyCoreTests", dependencies: ["StudyCore"], resources: [.copy("Fixtures")]),
    ]
)
