@testable import SkipBuild
import Foundation
import XCTest

final class ExportCommandTests: XCTestCase {
    /// An exported project must build with the same Skip Gradle plugins as a normal Skip build, not a stand-in that
    /// can drift from them (see https://github.com/skiptools/skip/issues/805).
    func testExportVendorsSkipGradlePlugins() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let projectURL = root.appendingPathComponent("project")
        let exportRoot = root.appendingPathComponent("export")

        try write("""
        pluginManagement {
            val skipPluginResult = providers.exec {
                commandLine("/bin/sh", "-c", "skip plugin --prebuild")
            }
        }
        """, to: projectURL.appendingPathComponent("Android/settings.gradle.kts"))
        try write("android.useAndroidX=true\n", to: projectURL.appendingPathComponent("Android/gradle.properties"))
        try write("plugins { id(\"skip-build-plugin\") }\n", to: projectURL.appendingPathComponent("Android/app/build.gradle.kts"))
        // the app's own buildSrc must be left alone
        try write("// user's buildSrc\n", to: projectURL.appendingPathComponent("Android/buildSrc/build.gradle.kts"))
        try write("PRODUCT_NAME = SomeApp\n", to: projectURL.appendingPathComponent("Skip.env"))
        try write("""
        rootProject.name = "some.app"
        include(":SomeApp")
        project(":SomeApp").projectDir = file("SomeApp")
        """, to: exportRoot.appendingPathComponent("settings.gradle.kts"))

        try ExportCommand.extendExportWithAndroidScaffold(projectURL: projectURL, exportRoot: exportRoot)

        let androidRoot = exportRoot.appendingPathComponent("Android")
        let pluginRoot = exportRoot.appendingPathComponent("skip-gradle")
        for file in skipGradlePluginBuildFiles {
            XCTAssertEqual(try read(pluginRoot.appendingPathComponent(file.path)), file.contents, file.path)
        }

        // Project repositories would override settings-level mirrors for the included build.
        let pluginSettings = try read(pluginRoot.appendingPathComponent("settings.gradle.kts"))
        XCTAssertTrue(pluginSettings.contains("""
        dependencyResolutionManagement {
            repositories {
                google()
                mavenCentral()
            }
        }
        """))
        XCTAssertFalse(try read(pluginRoot.appendingPathComponent("build.gradle.kts")).contains("repositories {"))

        let settings = try read(androidRoot.appendingPathComponent("settings.gradle.kts"))
        XCTAssertFalse(settings.contains("skip plugin"), "exported settings must not need the Skip CLI")
        XCTAssertTrue(settings.contains("project(\":SomeApp\").projectDir = file(\"../SomeApp\")"))
        XCTAssertTrue(settings.contains("include(\":app\")"))
        XCTAssertTrue(settings.contains("includeBuild(\"../skip-gradle\")"))

        XCTAssertEqual(try read(androidRoot.appendingPathComponent("buildSrc/build.gradle.kts")), "// user's buildSrc\n")
        XCTAssertEqual(try read(exportRoot.appendingPathComponent("Skip.env")), "PRODUCT_NAME = SomeApp\n")

        // the app's own Android/skip-gradle, if any, is left alone
        try write("// user's skip-gradle\n", to: projectURL.appendingPathComponent("Android/skip-gradle/build.gradle.kts"))
        try ExportCommand.extendExportWithAndroidScaffold(projectURL: projectURL, exportRoot: exportRoot)
        XCTAssertEqual(try read(androidRoot.appendingPathComponent("skip-gradle/build.gradle.kts")), "// user's skip-gradle\n")
    }

    private func write(_ contents: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: url, atomically: false, encoding: .utf8)
    }

    private func read(_ url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }
}
