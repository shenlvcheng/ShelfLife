// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ShelfLifeCore",
    platforms: [.iOS(.v14), .macOS(.v11)],
    products: [.library(name: "ShelfLifeCore", targets: ["ShelfLifeCore"])],
    targets: [
        .target(name: "ShelfLifeCore"),
        .testTarget(name: "ShelfLifeCoreTests", dependencies: ["ShelfLifeCore"]),
    ]
)
