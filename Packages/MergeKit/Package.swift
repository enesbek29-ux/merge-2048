// swift-tools-version: 6.0
//
// MergeKit — MERGE 2048'in bütün oyun ve özellik kodu.
//
// Bağımlılık kuralları (mimari dokümanı, bölüm 2):
//   • MergeCore hiçbir hedefe bağlı değildir.
//   • Her motor (…Engine) yalnızca MergeCore'a bağlıdır. Motorlar birbirini import edemez.
//   • Ortak servisler (Persistence, DesignSystem, GameShell) hiçbir motoru bilmez.
//   • Her Feature yalnızca kendi motoruna + ortak servislere bağlıdır.
//
// Linux'ta (CI / komut satırı testleri) yalnızca Apple çerçevesi gerektirmeyen
// hedefler derlenir: MergeCore, motorlar ve Persistence'ın dosya tabanlı kısmı.

import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
]

// MARK: - Her platformda derlenen hedefler

var products: [Product] = [
    .library(name: "MergeCore", targets: ["MergeCore"]),
    .library(name: "ClassicEngine", targets: ["ClassicEngine"]),
    .library(name: "ConnectEngine", targets: ["ConnectEngine"]),
    .library(name: "DropEngine", targets: ["DropEngine"]),
    .library(name: "Persistence", targets: ["Persistence"]),
]

var targets: [Target] = [
    .target(name: "MergeCore", swiftSettings: swiftSettings),
    .target(name: "ClassicEngine", dependencies: ["MergeCore"], swiftSettings: swiftSettings),
    .target(name: "ConnectEngine", dependencies: ["MergeCore"], swiftSettings: swiftSettings),
    .target(name: "DropEngine", dependencies: ["MergeCore"], swiftSettings: swiftSettings),
    .target(name: "Persistence", dependencies: ["MergeCore"], swiftSettings: swiftSettings),

    .testTarget(name: "MergeCoreTests", dependencies: ["MergeCore"], swiftSettings: swiftSettings),
    .testTarget(name: "ClassicEngineTests", dependencies: ["ClassicEngine"], swiftSettings: swiftSettings),
    .testTarget(name: "ConnectEngineTests", dependencies: ["ConnectEngine"], swiftSettings: swiftSettings),
    .testTarget(name: "DropEngineTests", dependencies: ["DropEngine"], swiftSettings: swiftSettings),
    .testTarget(name: "PersistenceTests", dependencies: ["Persistence"], swiftSettings: swiftSettings),
]

// MARK: - Yalnızca Apple platformlarında derlenen hedefler (SwiftUI / SwiftData)

#if !os(Linux)
products += [
    .library(name: "DesignSystem", targets: ["DesignSystem"]),
    .library(name: "GameShell", targets: ["GameShell"]),
    .library(name: "ClassicFeature", targets: ["ClassicFeature"]),
    .library(name: "ConnectFeature", targets: ["ConnectFeature"]),
    .library(name: "DropFeature", targets: ["DropFeature"]),
]

targets += [
    .target(name: "DesignSystem", dependencies: ["MergeCore"], swiftSettings: swiftSettings),
    .target(
        name: "GameShell",
        dependencies: ["MergeCore", "DesignSystem", "Persistence"],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "ClassicFeature",
        dependencies: ["ClassicEngine", "GameShell", "DesignSystem", "Persistence", "MergeCore"],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "ConnectFeature",
        dependencies: ["ConnectEngine", "GameShell", "DesignSystem", "Persistence", "MergeCore"],
        swiftSettings: swiftSettings
    ),
    .target(
        name: "DropFeature",
        dependencies: ["DropEngine", "GameShell", "DesignSystem", "Persistence", "MergeCore"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "DropFeatureTests",
        dependencies: ["DropFeature", "DropEngine", "Persistence"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "ConnectFeatureTests",
        dependencies: ["ConnectFeature", "ConnectEngine", "Persistence"],
        swiftSettings: swiftSettings
    ),
    .testTarget(
        name: "ClassicFeatureTests",
        dependencies: ["ClassicFeature", "ClassicEngine", "Persistence"],
        swiftSettings: swiftSettings
    ),
]
#endif

let package = Package(
    name: "MergeKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: products,
    targets: targets,
    swiftLanguageModes: [.v6]
)
