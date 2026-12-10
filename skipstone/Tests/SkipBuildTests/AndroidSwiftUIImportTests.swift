import Foundation
import TSCBasic
import XCTest
@testable import SkipBuild

final class AndroidSwiftUIImportTests: XCTestCase {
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
            .target(name: "CustomAlias", dependencies: [
                .product(name: "SkipFuseUI", package: "skip-fuse-ui", moduleAliases: ["SwiftUI": "CustomSwiftUI"])
            ]),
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
        XCTAssertEqual(byName[2] as? [String: String], ["SwiftUI": "SkipCompatibilitySwiftUI"])
        let custom = try XCTUnwrap((targets[2]["dependencies"] as? [[String: Any]])?.first?["product"] as? [Any])
        XCTAssertEqual(custom[2] as? [String: String], ["SwiftUI": "CustomSwiftUI"])
        XCTAssertEqual((targets[3]["dependencies"] as? [Any])?.count, 0)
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

    /// `skip android test` builds the original package, so it must go through a mirror with the generated aliases.
    /// Builds on the host with a stand-in skip-fuse-ui: macOS has a real SwiftUI, so check module names, not canImport.
    func testOriginalPackageBuildsThroughAliasedMirror() throws {
        let root = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        func write(_ contents: String, _ path: String) throws {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try contents.write(to: url, atomically: true, encoding: .utf8)
        }
        try write("""
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "skip-fuse-ui", products: [.library(name: "SkipFuseUI", targets: ["SkipFuseUI", "SwiftUI"])],
            targets: [.target(name: "SkipFuseUI"), .target(name: "SwiftUI", dependencies: ["SkipFuseUI"])])
        """, "skip-fuse-ui/Package.swift")
        try write("public struct Text { public init(_ s: String) {} }", "skip-fuse-ui/Sources/SkipFuseUI/Text.swift")
        try write("@_exported import SkipFuseUI", "skip-fuse-ui/Sources/SwiftUI/SwiftUI.swift")
        // No products: SwiftPM applies aliases here only because a test target reaches Consumer.
        try write("""
        // swift-tools-version: 6.1
        import PackageDescription
        let package = Package(name: "App", dependencies: [.package(path: "../skip-fuse-ui")], targets: [
            .target(name: "Consumer", dependencies: [.product(name: "SkipFuseUI", package: "skip-fuse-ui")]),
            .target(name: "Other"),
            .testTarget(name: "ConsumerTests", dependencies: ["Consumer"]),
        ])
        """, "app/Package.swift")
        try write("import SwiftUI\nfunc make() { _ = Text(\"x\") }", "app/Sources/Consumer/Consumer.swift")
        try write("public let other = 1", "app/Sources/Other/Other.swift")
        try write("@testable import Consumer", "app/Tests/ConsumerTests/ConsumerTests.swift")

        let app = root.appendingPathComponent("app")
        let mirror = try XCTUnwrap(AndroidSwiftUIImports.mirrorPackage(packagePath: app.path))
        XCTAssertEqual(try AndroidSwiftUIImports.mirrorPackage(packagePath: mirror), nil, "the mirror already has the aliases")
        let scratch = try XCTUnwrap(AndroidSwiftUIImports.scratchPath(packagePath: app.path, configuredPath: nil))
        XCTAssertEqual(scratch, app.appendingPathComponent(".build/swiftui-imports").path)

        var environment = ProcessInfo.processInfo.environment
        environment["TARGET_OS_ANDROID"] = "1"
        func build() throws -> Set<String> {
            _ = try TSCBasic.Process.checkNonZeroExit(
                arguments: ["/usr/bin/env", "swift", "build", "--build-tests", "--package-path", mirror, "--scratch-path", scratch],
                environmentBlock: .init(environment))
            let modules = FileManager.default.enumerator(atPath: scratch)?.compactMap { $0 as? String }
                .filter { $0.hasSuffix(".swiftmodule") }.map { URL(fileURLWithPath: $0).lastPathComponent } ?? []
            return Set(modules)
        }
        var modules = try build()
        XCTAssertTrue(modules.contains("SkipCompatibilitySwiftUI.swiftmodule"), "\(modules)")
        XCTAssertFalse(modules.contains("SwiftUI.swiftmodule"), "\(modules)")
        // Recompiling an unrelated target after the compatibility module exists must not reintroduce the unaliased name.
        try write("public let other = 2", "app/Sources/Other/Other.swift")
        modules = try build()
        XCTAssertFalse(modules.contains("SwiftUI.swiftmodule"), "\(modules)")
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
        var environment = ProcessInfo.processInfo.environment
        environment["TARGET_OS_ANDROID"] = android ? "1" : nil
        let output = try TSCBasic.Process.checkNonZeroExit(
            arguments: ["/usr/bin/env", "swift", "package", "--package-path", root.path, "dump-package"],
            environmentBlock: .init(environment)
        )
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any])
        return try XCTUnwrap(json["targets"] as? [[String: Any]])
    }
}
