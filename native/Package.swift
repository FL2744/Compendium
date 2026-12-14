// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "CompendiumNative", platforms: [.macOS(.v15)], targets: [.executableTarget(name: "Compendium", path: "Sources"), .testTarget(name: "CredentialTests", dependencies: ["Compendium"], path: "NativeTests")], swiftLanguageModes: [.v5])
