// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotepadPPMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "iNotepad++", targets: ["NotepadPPMac"])
    ],
    targets: [
        .executableTarget(
            name: "NotepadPPMac",
            path: "Sources/NotepadPPMac",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
