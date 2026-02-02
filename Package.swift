// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FlashcardApp",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "FlashcardApp",
            path: "FlashcardApp"
        )
    ]
)
