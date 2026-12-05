import Foundation
import XCTest
@testable import SkipBuild

final class AndroidSwiftUIImportTests: XCTestCase {
    func testNativeMirrorIncludesScopedSwiftUIImports() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let target = root.appendingPathComponent("Sources/Consumer")
        let skip = target.appendingPathComponent("Skip")
        let dependency = root.appendingPathComponent("skip-fuse-ui")
        for directory in [skip, dependency] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let manifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", dependencies: [.package(path: "skip-fuse-ui")], targets: [
            .target(name: "Consumer", dependencies: [.product(name: "SkipFuseUI", package: "skip-fuse-ui")])
        ])
        """
        try manifest.write(to: root.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try "public let value = 1".write(to: target.appendingPathComponent("Consumer.swift"), atomically: true, encoding: .utf8)
        try "skip:\n  mode: 'native'\n".write(to: skip.appendingPathComponent("skip.yml"), atomically: true, encoding: .utf8)
        let output = root.appendingPathComponent("output/Consumer")
        _ = try await skipstone([
            "skipstone", "--project", target.path, "--skip-folder", skip.path,
            "--sourcehash", output.appendingPathComponent(".sourcehash").path,
            "--output-folder", output.appendingPathComponent("src/main").path,
            "--module-root", output.path, "--module", "Consumer:" + target.path,
            "--dependency", "SkipFuseUI:skip-fuse-ui:" + dependency.path
        ])
        let generated = try String(contentsOf: output.appendingPathComponent("src/main/swift/Package.swift"), encoding: .utf8)
        XCTAssertTrue(generated.contains(AndroidSwiftUIImports.marker))
        let targets = try dumpTargets(generated, android: true)
        XCTAssertTrue(String(describing: targets).contains("SkipCompatibilitySwiftUI"))
    }

    func testAndroidManifestScopesAliasesAndPreservesSettings() throws {
        let manifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", dependencies: [
            .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.19.5")
        ], targets: [
            .target(name: "Consumer", dependencies: [
                .product(name: "SkipFuseUI", package: "skip-fuse-ui", moduleAliases: ["Other": "Renamed"], condition: .when(platforms: [.android]))
            ], swiftSettings: [.define("EXISTING")]),
            .target(name: "ByName", dependencies: ["SkipFuseUI"]),
            .target(name: "Unrelated")
        ])
        """
        let targets = try dumpTargets(manifest + AndroidSwiftUIImports.packageAddendum, android: true)
        let product = try XCTUnwrap((targets[0]["dependencies"] as? [[String: Any]])?.first?["product"] as? [Any])
        XCTAssertEqual(product[2] as? [String: String], ["Other": "Renamed", "SwiftUI": "SkipCompatibilitySwiftUI"])
        XCTAssertEqual((product[3] as? [String: Any])?["platformNames"] as? [String], ["android"])
        let settings = try XCTUnwrap(targets[0]["settings"] as? [[String: Any]])
        XCTAssertEqual(settings.count, 1)
        XCTAssertTrue(String(describing: settings).contains("EXISTING"))
        let byName = try XCTUnwrap((targets[1]["dependencies"] as? [[String: Any]])?.first?["product"] as? [Any])
        XCTAssertEqual(byName[1] as? String, "skip-fuse-ui")
        XCTAssertEqual((targets[2]["settings"] as? [Any])?.count, 0)
        XCTAssertEqual(try dumpTargets(manifest, android: false) as NSArray,
                       try dumpTargets(manifest + AndroidSwiftUIImports.packageAddendum, android: false) as NSArray)
    }

    func testIndirectSwiftUIConsumerGetsIsolatedScratchDirectory() async throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let target = root.appendingPathComponent("Sources/Consumer")
        let skip = target.appendingPathComponent("Skip")
        let feature = root.appendingPathComponent("feature")
        let swiftUI = root.appendingPathComponent("skip-fuse-ui")
        for directory in [skip, feature, swiftUI] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        try """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", dependencies: [.package(path: "feature")], targets: [
            .target(name: "Consumer", dependencies: [.product(name: "Feature", package: "feature")])
        ])
        """.write(to: root.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try "public let value = 1".write(to: target.appendingPathComponent("Consumer.swift"), atomically: true, encoding: .utf8)
        try "skip:\n  mode: 'native'\n".write(to: skip.appendingPathComponent("skip.yml"), atomically: true, encoding: .utf8)
        let output = root.appendingPathComponent("output/Consumer")
        // SkipTranspile emits --dependency for recursiveTargetDependencies, including the
        // SkipFuseUI reached through Feature even though Consumer does not declare it.
        _ = try await skipstone([
            "skipstone", "--project", target.path, "--skip-folder", skip.path,
            "--sourcehash", output.appendingPathComponent(".sourcehash").path,
            "--output-folder", output.appendingPathComponent("src/main").path,
            "--module-root", output.path, "--module", "Consumer:" + target.path,
            "--dependency", "Feature:feature:" + feature.path,
            "--dependency", "SkipFuseUI:skip-fuse-ui:" + swiftUI.path
        ])
        let generatedPackage = output.appendingPathComponent("src/main/swift")
        let generated = try String(contentsOf: generatedPackage.appendingPathComponent("Package.swift"), encoding: .utf8)
        XCTAssertTrue(generated.contains(AndroidSwiftUIImports.marker))
        let legacy = output.appendingPathComponent("build/swift")
        XCTAssertEqual(AndroidSwiftUIImports.scratchPath(packagePath: generatedPackage.path, configuredPath: legacy.path), legacy.appendingPathComponent("swiftui-imports").path)
        let targets = try dumpTargets(generated, android: true)
        let dependencies = try XCTUnwrap(targets[0]["dependencies"] as? [[String: Any]])
        XCTAssertEqual(dependencies.count, 1)
        XCTAssertEqual((dependencies[0]["product"] as? [Any])?.first as? String, "Feature")
    }

    func testExistingSwiftUIAliasIsPreserved() throws {
        let manifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", dependencies: [
            .package(url: "https://github.com/skiptools/skip-fuse-ui.git", from: "1.19.5")
        ], targets: [
            .target(name: "Consumer", dependencies: [
                .product(name: "SkipFuseUI", package: "skip-fuse-ui", moduleAliases: ["SwiftUI": "CustomSwiftUI"])
            ])
        ])
        """
        let targets = try dumpTargets(manifest + AndroidSwiftUIImports.packageAddendum, android: true)
        let product = try XCTUnwrap((targets[0]["dependencies"] as? [[String: Any]])?.first?["product"] as? [Any])
        XCTAssertEqual(product[2] as? [String: String], ["SwiftUI": "CustomSwiftUI"])
        XCTAssertFalse(String(describing: targets).contains("SkipCompatibilitySwiftUI"))
    }

    func testByNameDependencyOnLocalTargetIsNotRewritten() throws {
        let manifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", targets: [
            .target(name: "SkipFuseUI"),
            .target(name: "Consumer", dependencies: ["SkipFuseUI"])
        ])
        """
        XCTAssertEqual(try dumpTargets(manifest, android: true) as NSArray,
                       try dumpTargets(manifest + AndroidSwiftUIImports.packageAddendum, android: true) as NSArray)
    }

    func testScratchDirectoryAvoidsLegacyModuleArtifacts() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let manifest = root.appendingPathComponent("Package.swift")
        try "// unrelated package".write(to: manifest, atomically: true, encoding: .utf8)
        XCTAssertNil(AndroidSwiftUIImports.scratchPath(packagePath: root.path, configuredPath: nil))
        XCTAssertEqual(AndroidSwiftUIImports.scratchPath(packagePath: root.path, configuredPath: "custom"), "custom")
        try AndroidSwiftUIImports.packageAddendum.write(to: manifest, atomically: true, encoding: .utf8)
        XCTAssertEqual(AndroidSwiftUIImports.scratchPath(packagePath: root.path, configuredPath: nil), root.appendingPathComponent(".build/swiftui-imports").path)
        XCTAssertEqual(AndroidSwiftUIImports.scratchPath(packagePath: root.path, configuredPath: root.appendingPathComponent("legacy").path), root.appendingPathComponent("legacy/swiftui-imports").path)
    }

    /// Opt in on a host with a matching Swift Android SDK: SKIP_TEST_ANDROID_SWIFTUI_IMPORTS=1 swift test --filter AndroidSwiftUIImportTests
    func testWarmAndroidBuildKeepsSwiftUIOutOfUnrelatedTargets() async throws {
        guard ProcessInfo.processInfo.environment["SKIP_TEST_ANDROID_SWIFTUI_IMPORTS"] == "1" else {
            throw XCTSkip("Requires an installed Swift Android SDK; set SKIP_TEST_ANDROID_SWIFTUI_IMPORTS=1")
        }
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        func write(_ path: String, _ contents: String) throws {
            let file = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try contents.write(to: file, atomically: true, encoding: .utf8)
        }
        try write("skip-fuse-ui/Package.swift", """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "skip-fuse-ui", products: [.library(name: "SkipFuseUI", type: .dynamic, targets: ["SkipFuseUI", "SwiftUI"])], targets: [.target(name: "SkipSwiftUI"), .target(name: "SwiftUI", dependencies: ["SkipSwiftUI"]), .target(name: "SkipFuseUI", dependencies: ["SkipSwiftUI"])])
        """)
        try write("skip-fuse-ui/Sources/SkipSwiftUI/View.swift", "public struct View: Sendable { public init() {} }")
        try write("skip-fuse-ui/Sources/SwiftUI/Exports.swift", "@_exported import SkipSwiftUI")
        try write("skip-fuse-ui/Sources/SkipFuseUI/Exports.swift", "@_exported import SkipSwiftUI")
        let featureManifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "feature", products: [.library(name: "Feature", targets: ["Feature"])], dependencies: [.package(path: "../skip-fuse-ui")], targets: [.target(name: "Feature", dependencies: [.product(name: "SkipFuseUI", package: "skip-fuse-ui")])])
        """
        try write("feature/Package.swift", featureManifest)
        try write("feature/Sources/Feature/Feature.swift", "import SwiftUI\npublic let featureView = SwiftUI.View()")
        let probe = """
        #if canImport(SwiftUI)
        #error("SwiftUI leaked into an unrelated target")
        #endif
        public let value = 1
        """
        try write("App/Sources/Unrelated/Probe.swift", probe)
        try write("App/Sources/App/App.swift", "import Unrelated\nimport Feature\nprivate let view = featureView")
        let appManifest = """
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "Example", products: [.library(name: "App", type: .dynamic, targets: ["App"])], dependencies: [.package(path: "../feature")], targets: [.target(name: "Unrelated"), .target(name: "App", dependencies: ["Unrelated", .product(name: "Feature", package: "feature")])])
        """
        try write("App/Package.swift", appManifest)
        #if arch(arm64)
        let arch = "aarch64"
        #else
        let arch = "x86_64"
        #endif
        let arguments = ["android", "build", "--package-path", root.appendingPathComponent("App").path,
                         "--scratch-path", root.appendingPathComponent("build").path, "--arch", arch]
        // Seed an actual legacy SwiftUI.swiftmodule, then upgrade without deleting build outputs.
        _ = try await skipstone(arguments + ["--target", "SwiftUI"])
        try write("App/Package.swift", appManifest + AndroidSwiftUIImports.packageAddendum)
        try write("feature/Package.swift", featureManifest + AndroidSwiftUIImports.packageAddendum)
        _ = try await skipstone(arguments + ["--product", "App"])
        // Force the unrelated target to compile after the compatibility module already exists.
        try write("App/Sources/Unrelated/Probe.swift", probe + "\npublic let second = 2")
        _ = try await skipstone(arguments + ["--product", "App"])
    }

    private func temporaryDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func dumpTargets(_ manifest: String, android: Bool) throws -> [[String: Any]] {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try manifest.write(to: root.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["swift", "package", "--package-path", root.path, "dump-package"]
        var environment = ProcessInfo.processInfo.environment
        environment["TARGET_OS_ANDROID"] = android ? "1" : nil
        process.environment = environment
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let diagnostics = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, String(decoding: diagnostics, as: UTF8.self))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(json["targets"] as? [[String: Any]])
    }
}
