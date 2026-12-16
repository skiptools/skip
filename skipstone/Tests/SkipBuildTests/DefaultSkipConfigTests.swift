@testable import SkipBuild
import Foundation
import Universal
import XCTest

final class DefaultSkipConfigTests: XCTestCase {
    func config(_ yaml: String) throws -> SkipConfig {
        try YAML.parse(Data(yaml.utf8)).json().decode()
    }

    /// Merges the module configs and Skip's built-in defaults the way `SkipstoneCommand.loadSkipConfig` does, and generates the settings and build Gradle.
    func gradle(_ yamls: [String]) throws -> (settings: String, build: String) {
        var json: JSON = [:]
        for layer in try DefaultSkipConfig.layers(for: yamls.map(config)) {
            json = try json.merged(with: layer.json())
        }
        var merged: SkipConfig = try json.decode()
        merged.build?.removeContent(withExports: true)
        merged.settings?.removeContent(withExports: true)
        return ((merged.settings ?? .init()).generate(), (merged.build ?? .init()).generate())
    }

    /// The effective entries of a version catalog: for each `version`/`library`/`plugin` alias, the first registration, which is the one Gradle uses.
    func catalog(_ name: String, in settings: String) -> [String: String] {
        var entries: [String: String] = [:]
        var depth = 0
        var inCatalog = false
        for rawLine in settings.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line == #"create("\#(name)") {"# {
                inCatalog = true
                depth = 0
            } else if inCatalog && line.hasSuffix(" {") {
                depth += 1
            } else if inCatalog && line == "}" {
                if depth == 0 { inCatalog = false } else { depth -= 1 }
            } else if inCatalog, let quote = line.firstIndex(of: "\"") {
                let kind = line[..<quote] // e.g. `version(`
                let alias = line[line.index(after: quote)...].prefix(while: { $0 != "\"" })
                let key = "\(kind)\(alias)"
                if entries[key] == nil {
                    entries[key] = line
                }
            }
        }
        return entries
    }

    /// The defaults define every catalog alias that Skip's app template (`skip init`) and Gradle plugin (`skip plugin`, `skip export`) refer to.
    func testDefaultsDefineAliasesUsedBySkip() throws {
        let libs = catalog("libs", in: try gradle([Self.skipUnitYAML]).settings)
        for key in [
            "version(jvm",
            "version(android-sdk-min",
            "version(android-sdk-compile",
            "version(android-sdk-compilePlatform",
            "plugin(android-library",
            "plugin(android-application",
            "plugin(kotlin-compose",
        ] {
            XCTAssertNotNil(libs[key], "missing \(key)")
        }
    }

    /// The defaults add test libraries only in test scopes. SkipUnit, which merges in the defaults, is only a test dependency of each module, so a test library in a main scope would leak into every module and app.
    func testDefaultsKeepTestLibrariesOutOfMainScopes() throws {
        let build = try gradle([Self.skipUnitYAML]).build
        let lines = build.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) })
        let mainScopeLines = lines.filter({ line in ["api(", "implementation(", "compileOnly(", "runtimeOnly("].contains(where: { line.hasPrefix($0) }) })
        XCTAssertFalse(mainScopeLines.isEmpty)
        for line in mainScopeLines {
            XCTAssertFalse(line.contains("testLibs."), "test library in a main scope: \(line)")
        }
        // the libraries that used to be api dependencies are still available to both kinds of tests
        for scope in ["testImplementation", "androidTestImplementation"] {
            for alias in ["testLibs.androidx.test.runner", "testLibs.kotlinx.coroutines.test"] {
                XCTAssertTrue(lines.contains("\(scope)(\(alias))"), "missing \(scope)(\(alias))")
            }
        }
        // transpiled code uses @androidx.annotation.Keep
        XCTAssertTrue(mainScopeLines.contains(where: { $0.hasPrefix(#"implementation("androidx.annotation:annotation:"#) }))
    }

    /// The defaults define the test libraries that SkipUnit and transpiled tests use, and configure the Robolectric runner for them, so SkipUnit's skip.yml only adds its dependencies on them.
    func testDefaultsDefineTestEnvironment() throws {
        let (settings, build) = try gradle([Self.skipUnitYAML])
        let testLibs = catalog("testLibs", in: settings)
        for key in [
            "library(kotlin-test",
            "library(kotlin-test-junit",
            "version(test-parameter-injector",
            "library(test-parameter-injector",
            "library(kotlinx-coroutines-test",
            "library(androidx-test-ext-junit",
            "library(robolectric",
        ] {
            XCTAssertNotNil(testLibs[key], "missing \(key)")
        }
        XCTAssertTrue(build.contains(#"systemProperties.put("android.junit.runner", "org.robolectric.RobolectricTestParameterInjector")"#))
    }

    /// The built-in defaults are inserted just before the config that sets `gradleDefaults: true` (SkipUnit's), and only then.
    func testDefaultsInsertedBeforeOptingInConfig() throws {
        let skipUnit = try config(Self.skipUnitYAML)
        let library = try config(Self.uiYAML)
        XCTAssertEqual(skipUnit.gradleDefaults, true)
        XCTAssertNil(library.gradleDefaults)

        let layers = try DefaultSkipConfig.layers(for: [library, skipUnit, library])
        XCTAssertEqual(layers.count, 4)
        XCTAssertNotNil(layers[1].build, "the built-in defaults come just before SkipUnit's config")
        XCTAssertNil(layers[1].gradleDefaults)
        XCTAssertEqual(layers[2].gradleDefaults, true)
    }

    /// Without a config that sets `gradleDefaults: true` (as with skip-unit 1.9.0 and earlier, which ship the defaults themselves), nothing is added.
    func testNoDefaultsWithoutOptIn() throws {
        let configs = [try config(Self.uiYAML), try config(Self.leafYAML)]
        XCTAssertEqual(try DefaultSkipConfig.layers(for: configs).count, configs.count)
        XCTAssertFalse(try gradle([Self.uiYAML, Self.leafYAML]).build.contains("alias(libs.plugins.android.library)"))
    }

    /// The leaf module's catalog entries win over the defaults, and an override of the integer `android-sdk-compile` alias still applies.
    func testLeafOverridesWin() throws {
        let settings = try gradle([Self.skipUnitYAML, Self.leafYAML]).settings
        let libs = catalog("libs", in: settings)
        XCTAssertEqual(libs[#"version(android-sdk-compile"#], #"version("android-sdk-compile", "36")"#)
        XCTAssertEqual(libs[#"version(android-gradle-plugin"#], #"version("android-gradle-plugin", "9.2.0")"#)
        XCTAssertEqual(catalog("testLibs", in: settings)[#"version(robolectric"#], #"version("robolectric", "4.17")"#)
    }

    /// A library merged after SkipUnit can `remove:` a default line by its exact text, as skip-sql does for `android-sdk-min`.
    func testLibraryRemovesDefaultLine() throws {
        let settings = try gradle([Self.skipUnitYAML, Self.sqlYAML]).settings
        XCTAssertEqual(catalog("libs", in: settings)[#"version(android-sdk-min"#], #"version("android-sdk-min", "24")"#)
        XCTAssertFalse(settings.contains(#"version("android-sdk-min", "28")"#))
    }

    /// The defaults take SkipUnit's place in the depth-first merge order, so a library merged before SkipUnit doesn't override them, just as it couldn't override the copy in skip-unit 1.9.0 and earlier.
    func testLibraryMergedBeforeSkipUnitDoesNotOverrideDefaults() throws {
        let settings = try gradle([Self.sqlYAML, Self.skipUnitYAML]).settings
        XCTAssertEqual(catalog("libs", in: settings)[#"version(android-sdk-min"#], #"version("android-sdk-min", "28")"#)
    }

    /// The `android { }` block keeps `compileSdk` ahead of the line that sets `compileSdkMinor`, which assigning `compileSdk` resets.
    func testCompileSdkMinorFollowsCompileSdk() throws {
        let build = try gradle([Self.skipUnitYAML]).build
        let compileSdk = try XCTUnwrap(build.range(of: "compileSdk = libs.versions.android.sdk.compile.get().toInt()"))
        let compileSdkMinor = try XCTUnwrap(build.range(of: "compileSdkMinor = it[1].toInt()"))
        XCTAssertLessThan(compileSdk.lowerBound, compileSdkMinor.lowerBound)
    }

    static let skipUnitYAML = """
    gradleDefaults: true
    """

    static let uiYAML = """
    settings:
      contents:
        - block: 'dependencyResolutionManagement'
          contents:
            - block: 'versionCatalogs'
              contents:
                - block: 'create("libs")'
                  contents:
                    - 'version("coil", "3.4.0")'
    build:
      contents:
        - block: 'plugins'
          contents:
            - 'alias(libs.plugins.kotlin.compose)'
    """

    static let sqlYAML = """
    settings:
      contents:
        - block: 'dependencyResolutionManagement'
          contents:
            - block: 'versionCatalogs'
              contents:
                - block: 'create("libs")'
                  remove: ['version("android-sdk-min", "28")']
                  contents:
                    - 'version("android-sdk-min", "24")'
    """

    static let leafYAML = """
    settings:
      contents:
        - block: 'dependencyResolutionManagement'
          contents:
            - block: 'versionCatalogs'
              contents:
                - block: 'create("libs")'
                  contents:
                    - 'version("android-sdk-compile", "36")'
                    - 'version("android-gradle-plugin", "9.2.0")'
                - block: 'create("testLibs")'
                  contents:
                    - 'version("robolectric", "4.17")'
    """
}
