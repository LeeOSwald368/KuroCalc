// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KuroCalc",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "KuroCalc",
            path: "Sources/KuroCalc"
        )
    ]
)
