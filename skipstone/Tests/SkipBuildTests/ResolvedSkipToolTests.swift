@testable import SkipBuild
import Foundation
import XCTest

/// `skip plugin` hands off to the `skip` that SwiftPM resolved for the package when it's a different release, so that
/// the Gradle plugin comes from the same release as the skipstone build plugin that transpiled the package.
final class ResolvedSkipToolTests: XCTestCase {
    var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    static let allHostTriples = ["arm64-apple-macosx", "x86_64-apple-macosx", "x86_64-unknown-linux-gnu", "aarch64-unknown-linux-gnu"]

    func testLoadsHostVariant() throws {
        let bundle = root.appendingPathComponent("skip.artifactbundle")
        try writeArtifactBundle(at: bundle, version: "1.2.3", variants: [
            ("other/skip", ["riscv64-unknown-linux-gnu"]),
            ("host/skip", Self.allHostTriples),
        ])
        XCTAssertEqual(ResolvedSkipTool.load(artifactBundle: bundle), ResolvedSkipTool(path: bundle.appendingPathComponent("host/skip").standardizedFileURL.path, version: "1.2.3"))
    }

    func testDoesNotLoadUnusableBundles() throws {
        let bundle = root.appendingPathComponent("skip.artifactbundle")
        XCTAssertNil(ResolvedSkipTool.load(artifactBundle: bundle), "missing bundle")

        try writeArtifactBundle(at: bundle, version: "1.2.3", variants: [("other/skip", ["riscv64-unknown-linux-gnu"])])
        XCTAssertNil(ResolvedSkipTool.load(artifactBundle: bundle), "no variant for this host")

        try writeArtifactBundle(at: bundle, version: "", variants: [("host/skip", Self.allHostTriples)])
        XCTAssertNil(ResolvedSkipTool.load(artifactBundle: bundle), "no version")

        try writeArtifactBundle(at: bundle, version: "1.2.3", variants: [("host/skip", Self.allHostTriples)], executable: false)
        XCTAssertNil(ResolvedSkipTool.load(artifactBundle: bundle), "not executable")
    }

    /// An Xcode build uses Xcode's package artifacts, and a command-line build uses the package's own `.build` folder,
    /// since the two can resolve different releases
    func testFindsArtifactsForBuildSystem() throws {
        let packageURL = root.appendingPathComponent("package")
        try writeArtifactBundle(at: packageURL.appendingPathComponent(".build/artifacts/skip/skip/skip.artifactbundle"), version: "1.0.0", variants: [("bin/skip", Self.allHostTriples)])
        let derivedDataURL = root.appendingPathComponent("DerivedData/Package-hash")
        try writeArtifactBundle(at: derivedDataURL.appendingPathComponent("SourcePackages/artifacts/skip/skip/skip.artifactbundle"), version: "2.0.0", variants: [("bin/skip", Self.allHostTriples)])

        XCTAssertEqual(ResolvedSkipTool.find(packagePath: packageURL.path, builtProductsDir: nil)?.version, "1.0.0")
        XCTAssertEqual(ResolvedSkipTool.find(packagePath: packageURL.path, builtProductsDir: derivedDataURL.appendingPathComponent("Build/Products/Debug-iphonesimulator").path)?.version, "2.0.0")
        XCTAssertNil(ResolvedSkipTool.find(packagePath: root.path, builtProductsDir: nil))
    }

    func testHandsOffOnlyToOtherReleases() throws {
        let packageURL = root.appendingPathComponent("package")
        let bundle = packageURL.appendingPathComponent(".build/artifacts/skip/skip/skip.artifactbundle")

        try writeArtifactBundle(at: bundle, version: skipVersion, variants: [("bin/skip", Self.allHostTriples)])
        XCTAssertNil(ResolvedSkipTool.forHandoff(packagePath: packageURL.path, builtProductsDir: nil, environment: [:]), "same release")

        try writeArtifactBundle(at: bundle, version: "0.0.1", variants: [("bin/skip", Self.allHostTriples)])
        XCTAssertEqual(ResolvedSkipTool.forHandoff(packagePath: packageURL.path, builtProductsDir: nil, environment: [:])?.version, "0.0.1")
        XCTAssertNil(ResolvedSkipTool.forHandoff(packagePath: packageURL.path, builtProductsDir: nil, environment: [ResolvedSkipTool.handoffEnvironmentKey: "1"]), "handoff turned off")
        XCTAssertNil(ResolvedSkipTool.forHandoff(packagePath: packageURL.path, builtProductsDir: nil, environment: ["SKIP_COMMAND_OVERRIDE": "/some/skip"]), "another skip transpiles")
    }

    // MARK: skip plugin

    func testPluginHandsOffToResolvedSkip() async throws {
        let (packageURL, pluginRefURL, logURL) = try pluginFixture(resolvedVersion: "0.0.1", exitCode: 0, writesPlugin: true)
        _ = try await skipstone(["plugin", "--no-prebuild", "--package-path", packageURL.path, "--plugin-ref", pluginRefURL.path])

        XCTAssertEqual(try String(contentsOf: logURL, encoding: .utf8), """
        plugin
        --no-prebuild
        --package-path
        \(packageURL.path)
        --plugin-ref
        \(pluginRefURL.path)
        SKIP_PLUGIN_NO_HANDOFF=1

        """)
        XCTAssertEqual(try String(contentsOf: pluginRefURL, encoding: .utf8), resolvedPluginBuildURL.path, "this skip must not write its own plugin")
    }

    func testPluginFallsBackWhenResolvedSkipFails() async throws {
        let (packageURL, pluginRefURL, logURL) = try pluginFixture(resolvedVersion: "0.0.1", exitCode: 1, writesPlugin: true)
        _ = try await skipstone(["plugin", "--no-prebuild", "--package-path", packageURL.path, "--plugin-ref", pluginRefURL.path])

        XCTAssertTrue(FileManager.default.fileExists(atPath: logURL.path), "resolved skip should have been tried")
        try assertBuiltInPlugin(pluginRefURL: pluginRefURL)
    }

    func testPluginFallsBackWhenResolvedSkipWritesNoPlugin() async throws {
        let (packageURL, pluginRefURL, logURL) = try pluginFixture(resolvedVersion: "0.0.1", exitCode: 0, writesPlugin: false)
        _ = try await skipstone(["plugin", "--no-prebuild", "--package-path", packageURL.path, "--plugin-ref", pluginRefURL.path])

        XCTAssertTrue(FileManager.default.fileExists(atPath: logURL.path), "resolved skip should have been tried")
        try assertBuiltInPlugin(pluginRefURL: pluginRefURL)
    }

    func testPluginDoesNotHandOffToSameRelease() async throws {
        let (packageURL, pluginRefURL, logURL) = try pluginFixture(resolvedVersion: skipVersion, exitCode: 0, writesPlugin: true)
        _ = try await skipstone(["plugin", "--no-prebuild", "--package-path", packageURL.path, "--plugin-ref", pluginRefURL.path])

        XCTAssertFalse(FileManager.default.fileExists(atPath: logURL.path), "resolved skip should not have been run")
        try assertBuiltInPlugin(pluginRefURL: pluginRefURL)
    }

    // MARK: skip export

    func testExportUsesResolvedSkipGradlePlugin() async throws {
        let (exportRoot, resolvedSkip, command) = try exportFixture(script: """
        #!/bin/sh
        test "$SKIP_PLUGIN_NO_HANDOFF" = 1 || exit 2
        \(Self.writePluginBuildScript(to: "$DERIVED_SOURCES_DIR/skip-gradle"))
        """)
        let (_, messages) = try await runValidator { out in
            try await command.exportSkipGradlePluginBuild(from: resolvedSkip, exportRoot: exportRoot, out: out)
        }

        XCTAssertEqual(messages.map(\.status), [.pass])
        let pluginBuildURL = exportRoot.appendingPathComponent("skip-gradle")
        let pluginURL = pluginBuildURL.appendingPathComponent("src/main/kotlin/SkipGradlePlugins.kt")
        for pluginFile in skipGradlePluginBuildFiles {
            XCTAssertEqual(try String(contentsOf: pluginBuildURL.appendingPathComponent(pluginFile.path), encoding: .utf8), "resolved \(pluginFile.path)")
        }
        XCTAssertTrue(FileManager.default.isWritableFile(atPath: pluginURL.path), "exported files should be editable")
    }

    func testExportKeepsBuiltInPluginWhenResolvedSkipFails() async throws {
        try await assertExportKeepsBuiltInPlugin(script: "#!/bin/sh\nexit 1\n")
    }

    func testExportKeepsBuiltInPluginWhenResolvedSkipWritesIncompletePlugin() async throws {
        try await assertExportKeepsBuiltInPlugin(script: """
        #!/bin/sh
        mkdir -p "$DERIVED_SOURCES_DIR/skip-gradle"
        printf 'resolved' > "$DERIVED_SOURCES_DIR/skip-gradle/settings.gradle.kts"
        """)
    }

    func assertExportKeepsBuiltInPlugin(script: String, file: StaticString = #filePath, line: UInt = #line) async throws {
        let (exportRoot, resolvedSkip, command) = try exportFixture(script: script)
        let (_, messages) = try await runValidator { out in
            try await command.exportSkipGradlePluginBuild(from: resolvedSkip, exportRoot: exportRoot, out: out)
        }

        XCTAssertEqual(messages.last?.status, .warn, file: file, line: line)
        for pluginFile in skipGradlePluginBuildFiles {
            XCTAssertEqual(try String(contentsOf: exportRoot.appendingPathComponent("skip-gradle").appendingPathComponent(pluginFile.path), encoding: .utf8), pluginFile.contents, pluginFile.path, file: file, line: line)
        }
    }

    func testMakeFilesWritable() throws {
        let fileURL = root.appendingPathComponent("skip-gradle/src/main/kotlin/SkipGradlePlugins.kt")
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "plugin".write(to: fileURL, atomically: false, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: fileURL.path)

        try ExportCommand.makeFilesWritable(in: root.appendingPathComponent("skip-gradle"))
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: fileURL.path)[.posixPermissions] as? Int, 0o644)
    }

    // MARK: Helpers

    var resolvedPluginBuildURL: URL { root.appendingPathComponent("resolved-skip-gradle") }

    /// Shell commands that write a read-only plugin build to the given folder
    static func writePluginBuildScript(to folder: String) -> String {
        skipGradlePluginBuildFiles.map { file in
            """
            mkdir -p "$(dirname "\(folder)/\(file.path)")"
            printf 'resolved \(file.path)' > "\(folder)/\(file.path)"
            chmod 444 "\(folder)/\(file.path)"
            """
        }.joined(separator: "\n")
    }

    /// A package whose resolved `skip` is a script that logs its arguments and handoff environment, optionally writes a
    /// plugin build and its reference, and exits with the given code
    func pluginFixture(resolvedVersion: String, exitCode: Int, writesPlugin: Bool) throws -> (packageURL: URL, pluginRefURL: URL, logURL: URL) {
        let env = ProcessInfo.processInfo.environment
        for key in ["BUILT_PRODUCTS_DIR", "DERIVED_SOURCES_DIR", "SKIP_COMMAND_OVERRIDE", ResolvedSkipTool.handoffEnvironmentKey] where env[key] != nil {
            throw XCTSkip("\(key) in the test environment changes how skip plugin works")
        }

        let packageURL = root.appendingPathComponent("package")
        let pluginRefURL = root.appendingPathComponent("plugin-ref.txt")
        let logURL = root.appendingPathComponent("resolved-skip.log")
        try "".write(to: pluginRefURL, atomically: false, encoding: .utf8)
        try writeArtifactBundle(at: packageURL.appendingPathComponent(".build/artifacts/skip/skip/skip.artifactbundle"), version: resolvedVersion, variants: [("bin/skip", Self.allHostTriples)], script: """
        #!/bin/sh
        printf '%s\\n' "$@" > '\(logURL.path)'
        echo "SKIP_PLUGIN_NO_HANDOFF=$SKIP_PLUGIN_NO_HANDOFF" >> '\(logURL.path)'
        \(writesPlugin ? Self.writePluginBuildScript(to: resolvedPluginBuildURL.path) : "")
        \(writesPlugin ? "printf '\(resolvedPluginBuildURL.path)' > '\(pluginRefURL.path)'" : "")
        exit \(exitCode)
        """)
        return (packageURL, pluginRefURL, logURL)
    }

    /// An export folder holding this `skip`'s plugin build, and a resolved `skip` that runs the given script
    func exportFixture(script: String) throws -> (exportRoot: URL, resolvedSkip: ResolvedSkipTool, command: ExportCommand) {
        let exportRoot = root.appendingPathComponent("export")
        try ExportCommand.writeStandaloneSkipGradlePluginBuild(exportRoot: exportRoot)
        let bundle = root.appendingPathComponent("skip.artifactbundle")
        try writeArtifactBundle(at: bundle, version: "0.0.1", variants: [("bin/skip", Self.allHostTriples)], script: script)
        let resolvedSkip = try XCTUnwrap(ResolvedSkipTool.load(artifactBundle: bundle))
        let command = try ExportCommand.parse(["--project", root.path])
        return (exportRoot, resolvedSkip, command)
    }

    func assertBuiltInPlugin(pluginRefURL: URL, file: StaticString = #filePath, line: UInt = #line) throws {
        let pluginBuildURL = URL(fileURLWithPath: try String(contentsOf: pluginRefURL, encoding: .utf8), isDirectory: true)
        for pluginFile in skipGradlePluginBuildFiles {
            XCTAssertEqual(try String(contentsOf: pluginBuildURL.appendingPathComponent(pluginFile.path), encoding: .utf8), pluginFile.contents, pluginFile.path, file: file, line: line)
        }
    }

    func writeArtifactBundle(at bundle: URL, version: String, variants: [(path: String, triples: [String])], executable: Bool = true, script: String = "#!/bin/sh\n") throws {
        let fm = FileManager.default
        try? fm.removeItem(at: bundle)
        try fm.createDirectory(at: bundle, withIntermediateDirectories: true)
        let variantsJSON = variants.map { variant in
            "{ \"path\": \"\(variant.path)\", \"supportedTriples\": [\(variant.triples.map({ "\"\($0)\"" }).joined(separator: ", "))] }"
        }.joined(separator: ", ")
        try """
        {
            "schemaVersion": "1.0",
            "artifacts": {
                "skip": { "type": "executable", "version": "\(version)", "variants": [\(variantsJSON)] }
            }
        }
        """.write(to: bundle.appendingPathComponent("info.json"), atomically: false, encoding: .utf8)
        for variant in variants {
            let toolURL = bundle.appendingPathComponent(variant.path)
            try fm.createDirectory(at: toolURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try script.write(to: toolURL, atomically: false, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: executable ? 0o755 : 0o644], ofItemAtPath: toolURL.path)
        }
    }
}
