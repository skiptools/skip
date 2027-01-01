import Foundation
import ArgumentParser
import SkipSyntax
import TSCBasic

/// The `skip plugin` command will generate the Skip plugin code and output the path to the plugin.
/// It is means to be run from an app's settings.gradle.kts to ensure that the plugin is always available.
@available(macOS 13, iOS 16, tvOS 16, watchOS 8, *)
struct PluginCommand: MessageCommand, ToolOptionsCommand {
    static var configuration = CommandConfiguration(
        commandName: "plugin",
        abstract: "Set up the Skip gradle plugin",
        shouldDisplay: false)

    @OptionGroup(title: "Output Options")
    var outputOptions: OutputOptions

    @Flag(inversion: .prefixedNo, help: ArgumentHelp("Build the Swift project before returning the plugin"))
    var prebuild: Bool = true

    @OptionGroup(title: "Tool Options")
    var toolOptions: ToolOptions

    @Option(help: ArgumentHelp("Swift package path", valueName: "package-path"))
    var packagePath: String?

    @Option(help: ArgumentHelp("Plugin output path reference", valueName: "plugin-reference"))
    var pluginRef: String?

    @Option(help: ArgumentHelp("Path to the Swift SDK for prebuild", valueName: "sdk-path"))
    var sdkPath: String?

    @Option(help: ArgumentHelp("Name of the Swift SDK for prebuild", valueName: "sdk-name"))
    var sdkName = "iphoneos"

    @Option(help: ArgumentHelp("Name of the build triple for prebuild", valueName: "triple"))
    var buildTriple = "arm64-apple-ios"

    struct PluginOutput : StringMessageEncodable {
        let line: String
        func message(term: Term) -> String? {
            //line
            term.cyan(line)
        }
    }

    func performCommand(with out: MessageQueue) async throws {
        let env = ProcessInfo.processInfo.environment
        let builtProductsDir = env["BUILT_PRODUCTS_DIR"]

        let isXcodeBuild = builtProductsDir != nil
        if !isXcodeBuild && self.prebuild == true {
            // when building from a non-Xcode environment, we need to manually perform a pre-build of the project
            var sdkPath = self.sdkPath
            if sdkPath == nil {
                // auto-discover the sdk path, like
                // /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS18.4.sdk
                sdkPath = try await launchTool("xcrun", arguments: ["--sdk", self.sdkName, "--show-sdk-path"]).readOutput().stdout
            }

            var prebuildCommand = ["swift", "build", "--triple", self.buildTriple]
            if let sdkPath = sdkPath {
                prebuildCommand += ["--sdk", sdkPath]
            }
            if let packagePath = packagePath {
                prebuildCommand += ["--package-path", packagePath]
            }
            // see HostSwiftBuild for why the environment is set here

            try outputOptions.writeOutput(PluginOutput(line: "running pre-build command: \(prebuildCommand.joined(separator: " "))"), error: false)
            let buildOutput = try await launchTool("xcrun", arguments: prebuildCommand, env: ProcessInfo.processInfo.environment.merging(HostSwiftBuild.environment, uniquingKeysWith: { $1 }))

            for try await element in buildOutput {
                try outputOptions.writeOutput(PluginOutput(line: element.line), error: element.err)
            }
        }

        // The Gradle plugin needs to come from the same Skip release as the skipstone build plugin that transpiled the
        // package, but this `skip` (typically Homebrew's, found on the PATH) can be a different release than the one
        // that SwiftPM resolved for the package. When it is, the resolved `skip` writes the plugin instead.
        if let resolvedSkip = ResolvedSkipTool.forHandoff(packagePath: packagePath, builtProductsDir: builtProductsDir, environment: env),
           try await handOff(to: resolvedSkip) {
            return
        }

        /// Figure out where to save the plugin itself; from an Xcode build, it will go somewhere like:
        /// `/Users/marc/Library/Developer/Xcode/DerivedData/Skip-Everything-aqywrhrzhkbvfseiqgxuufbdwdft/Build/Intermediates.noindex/HelloSkip.build/Debug-iphonesimulator/HelloSkip.build/DerivedSources/skip-gradle`
        /// and from the command-line, it will go in the project's `.build/Android/skip-gradle/`
        func installSkipGradlePlugin() throws -> AbsolutePath {
            /**
             ```
             .build/Android/skip-gradle
             ├── build.gradle.kts
             ├── settings.gradle.kts
             └── src
                 └── main
                     └── kotlin
                         └── SkipGradlePlugins.kt
             ```
             */
            let basePath = try pluginBuildPath(environment: env)

            for file in skipGradlePluginBuildFiles {
                let filePath = try AbsolutePath(validating: file.path, relativeTo: basePath)
                try localFileSystem.createDirectory(filePath.parentDirectory, recursive: true)
                try writeChanges(to: filePath, contents: file.contents)
            }

            return basePath
        }

        let basePath = try installSkipGradlePlugin()
        // the command just outputs the path where the plugin was setup; this will be read by the settings.gradle.kts script so it can include the plugin with `includeBuild(pluginPath.readText())`
        if let pluginRef = pluginRef {
            let skipRefPath = try AbsolutePath(validating: pluginRef)
            try writeChanges(to: skipRefPath, contents: basePath.pathString, makeReadOnly: false)
        }
    }

    /// The `skip-gradle` folder that `skip plugin` writes the plugin build to
    func pluginBuildPath(environment env: [String: String]) throws -> AbsolutePath {
        let pluginOutputBasePath = env["DERIVED_SOURCES_DIR"] ?? packagePath?.appending("/.build/Android") ?? env["TMPDIR"] ?? NSTemporaryDirectory()
        return try AbsolutePath(validating: pluginOutputBasePath + "/skip-gradle")
    }

    /// Runs `skip plugin` with the given resolved `skip` to write the Gradle plugin, returning false (to fall back to
    /// this `skip`'s own plugin) when it fails, such as when the resolved `skip` predates the `skip plugin` command.
    func handOff(to resolvedSkip: ResolvedSkipTool) async throws -> Bool {
        try outputOptions.writeOutput(PluginOutput(line: "skip \(skipVersion): using the Gradle plugin from skip \(resolvedSkip.version), which this package resolved: \(resolvedSkip.path)"), error: false)

        var arguments = ["plugin", "--no-prebuild"]
        if let packagePath = packagePath {
            arguments += ["--package-path", packagePath]
        }
        if let pluginRef = pluginRef {
            arguments += ["--plugin-ref", pluginRef]
        }

        do {
            let output = try await launchTool(resolvedSkip.path, arguments: arguments, env: [ResolvedSkipTool.handoffEnvironmentKey: "1"], onExit: { result in
                // without SkipDriveExternal, ProcessResult is Void, and launchTool always throws
                #if canImport(SkipDriveExternal)
                guard case .terminated(0) = result.exitStatus else {
                    throw ResolvedSkipTool.HandoffError(errorDescription: "skip \(resolvedSkip.version) exited with \(result.exitStatus)")
                }
                #endif
            })
            for try await element in output {
                try outputOptions.writeOutput(PluginOutput(line: element.line), error: element.err)
            }

            // make sure that the resolved `skip` wrote the plugin build that the app's settings.gradle.kts will include
            let pluginBuildPath: AbsolutePath
            if let pluginRef = pluginRef {
                pluginBuildPath = try AbsolutePath(validating: String(contentsOfFile: pluginRef, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))
            } else {
                pluginBuildPath = try self.pluginBuildPath(environment: ProcessInfo.processInfo.environment)
            }
            try ResolvedSkipTool.checkPluginBuild(at: pluginBuildPath.asURL)
            return true
        } catch {
            try outputOptions.writeOutput(PluginOutput(line: "warning: skip \(resolvedSkip.version) could not write the Gradle plugin, so using the one from skip \(skipVersion) instead: \(error.localizedDescription)"), error: true)
            return false
        }
    }


    func writeChanges(to path: AbsolutePath, contents: String, makeReadOnly: Bool = true) throws {
        try localFileSystem.writeChanges(path: path, makeReadOnly: makeReadOnly, bytes: ByteString(encodingAsUTF8: contents))
    }

    /// Prints the given message to the standard error stream
    func printerr(_ msg: String) {
        try? FileHandle.standardError.write(contentsOf: Data((msg + "\n").utf8))
    }
}

/// The `skip` executable that SwiftPM resolved for a package, from the `skip` binary target of the skip package. It's
/// the same release as the skipstone build plugin that transpiles the package.
struct ResolvedSkipTool: Equatable {
    /// The path to the `skip` executable
    let path: String
    /// The Skip release, from the artifact bundle's `info.json`
    let version: String

    /// Set in the environment of a `skip plugin` that was handed off to, so that it doesn't try to hand off again.
    /// Setting it also turns off the handoff, e.g. to try out the Gradle plugin of a local `skip` build.
    static let handoffEnvironmentKey = "SKIP_PLUGIN_NO_HANDOFF"

    struct HandoffError: LocalizedError {
        let errorDescription: String?
    }

    /// The resolved `skip` that should write the Gradle plugin in place of this one: the package's resolved `skip`
    /// when it is a different release than this `skip`, unless the handoff is turned off.
    ///
    /// `SKIP_COMMAND_OVERRIDE` also turns off the handoff, since the build plugins then transpile with that `skip`
    /// rather than the resolved one (see Plugins/SkipPlugin/SkipPlugin.swift).
    static func forHandoff(packagePath: String?, builtProductsDir: String?, environment: [String: String]) -> ResolvedSkipTool? {
        if environment[handoffEnvironmentKey] != nil || environment["SKIP_COMMAND_OVERRIDE"] != nil {
            return nil
        }
        guard let resolvedSkip = find(packagePath: packagePath, builtProductsDir: builtProductsDir),
              resolvedSkip.version != skipVersion else {
            return nil
        }
        return resolvedSkip
    }

    /// Locates the resolved `skip` in Xcode's package artifacts for an Xcode build, where `BUILT_PRODUCTS_DIR` is set,
    /// and otherwise in the package's `.build/artifacts` folder. The two can hold different releases, so an Xcode build
    /// never uses the `.build` one, and vice versa.
    ///
    /// Returns nil when there is no artifact bundle, such as when the skip package is built from source with `SKIPLOCAL`.
    static func find(packagePath: String?, builtProductsDir: String?) -> ResolvedSkipTool? {
        let artifactsFolder: URL
        if let builtProductsDir = builtProductsDir {
            // BUILT_PRODUCTS_DIR is DerivedData/Project-hash/Build/Products/Debug-iphonesimulator, and the package
            // artifacts are in DerivedData/Project-hash/SourcePackages/artifacts (also see the "Run skip gradle" phase)
            artifactsFolder = URL(fileURLWithPath: builtProductsDir, isDirectory: true)
                .appendingPathComponent("../../../SourcePackages/artifacts", isDirectory: true)
                .standardizedFileURL
        } else {
            artifactsFolder = URL(fileURLWithPath: packagePath ?? ".", isDirectory: true)
                .appendingPathComponent(".build/artifacts", isDirectory: true)
        }
        // artifacts/<package identity>/<binary target name>/<artifact bundle>
        let artifactBundle = artifactsFolder.appendingPathComponent("skip/skip/skip.artifactbundle", isDirectory: true)
        return load(artifactBundle: artifactBundle)
    }

    /// Throws unless the given folder holds a Gradle plugin build: the files that every release of `skip plugin` writes
    static func checkPluginBuild(at pluginBuildURL: URL) throws {
        for file in skipGradlePluginBuildFiles {
            let fileURL = pluginBuildURL.appendingPathComponent(file.path)
            if !FileManager.default.fileExists(atPath: fileURL.path) {
                throw HandoffError(errorDescription: "the Gradle plugin build is missing \(fileURL.path)")
            }
        }
    }

    /// Loads the `skip` executable for this host from the given artifact bundle
    static func load(artifactBundle: URL) -> ResolvedSkipTool? {
        struct ArtifactBundleInfo: Decodable {
            let artifacts: [String: Artifact]

            struct Artifact: Decodable {
                let version: String
                let variants: [Variant]
            }

            struct Variant: Decodable {
                let path: String
                let supportedTriples: [String]?
            }
        }

        guard let infoData = try? Data(contentsOf: artifactBundle.appendingPathComponent("info.json")),
              let info = try? JSONDecoder().decode(ArtifactBundleInfo.self, from: infoData),
              let artifact = info.artifacts["skip"],
              !artifact.version.isEmpty else {
            return nil
        }

        #if os(macOS)
        let hostOS = "-apple-macosx"
        #else
        let hostOS = "-linux"
        #endif
        #if arch(arm64)
        let hostArchs = ["arm64", "aarch64"]
        #else
        let hostArchs = ["x86_64"]
        #endif
        func supportsHost(_ triple: String) -> Bool {
            triple.contains(hostOS) && hostArchs.contains(where: { triple.hasPrefix($0 + "-") })
        }

        for variant in artifact.variants where variant.supportedTriples?.contains(where: supportsHost) == true {
            let path = artifactBundle.appendingPathComponent(variant.path).standardizedFileURL.path
            if FileManager.default.isExecutableFile(atPath: path) {
                return ResolvedSkipTool(path: path, version: artifact.version)
            }
        }
        return nil
    }
}

/// The files of the `skip-gradle` included build, which provides the `skip-plugin` settings plugin and the
/// `skip-build-plugin` project plugin, as paths relative to the build's root.
///
/// `skip plugin` writes these files for normal builds, and `skip export` vendors the same files into the exported
/// project, so that exported projects can't drift from normal builds
/// (see https://github.com/skiptools/skip/issues/805). Both hand off to the package's resolved `skip` when it's a
/// different release (see `ResolvedSkipTool`), so these files are only used when this `skip` is the resolved release.
let skipGradlePluginBuildFiles: [(path: String, contents: String)] = [
    ("settings.gradle.kts", settingsGradleContent()),
    ("build.gradle.kts", buildGradleContent()),
    ("src/main/kotlin/SkipGradlePlugins.kt", skipGradlePluginContent()),
]

private func settingsGradleContent() -> String {
"""
pluginManagement {
    repositories {
        gradlePluginPortal()
        mavenCentral()
        google()
    }
}

dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
    }
}

"""
}

private func buildGradleContent() -> String {
"""
plugins {
    `kotlin-dsl`
    `java-gradle-plugin`
}

gradlePlugin {
    plugins {
        create("skip-plugin") {
            id = "skip-plugin"
            implementationClass = "SkipSettingsPlugin"
        }
        create("skip-build-plugin") {
            id = "skip-build-plugin"
            implementationClass = "SkipBuildPlugin"
        }
    }
}

dependencies {
    compileOnly("com.android.tools.build:gradle:8.12.0")
}

"""
}

/// `SkipGradlePlugins.kt`
private func skipGradlePluginContent() -> String {
"""
import org.gradle.api.Action
import org.gradle.api.GradleException
import org.gradle.api.Plugin
import org.gradle.api.Project
import org.gradle.api.initialization.Settings
import org.gradle.api.logging.Logger
import org.gradle.api.logging.Logging
import org.gradle.api.artifacts.VersionCatalogsExtension
import org.gradle.api.plugins.ExtensionAware
import org.gradle.api.provider.Property
import org.gradle.kotlin.dsl.apply
import org.gradle.kotlin.dsl.create
import org.gradle.kotlin.dsl.withGroovyBuilder
import org.gradle.process.ExecOperations
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileReader
import java.nio.charset.Charset
import java.util.*
import javax.inject.Inject

// the Skip.env configuration for a Skip app, with shared constants for Xcode and gradle
val skipEnvFilename = "Skip.env"

interface SkipBuildExtension {
    val appName: Property<String>
}

class SkipBuildPlugin @Inject constructor(private val os: ExecOperations) : Plugin<Project> {
    private var project: Project? = null

    override fun apply(project: Project) {
        val logger: Logger = project.logger
        fun info(message: String) = logger.info(message)

        // output in the standard Gradle warning format, which skip will parse and convert into an Xcode warning
        fun warn(message: String, path: String = "", line: Int = 0, column: Int = 0) = logger.warn("w: file://${path}:${line}:${column} ${message}")

        // output in the standard Gradle error format, which skip will parse and convert into an Xcode error
        fun error(message: String, path: String = "", line: Int = 0, column: Int = 0): Exception {
            logger.error("e: file://${path}:${line}:${column} ${message}")
            return RuntimeException(message)
        }

        fun findLine(startingWith: String, path: String): Int? {
            val file = java.io.File(path)
            if (!file.exists()) {
                throw IllegalArgumentException("File at path $path does not exist")
            }

            file.useLines { lines ->
                lines.forEachIndexed { index, line ->
                    if (line.trim().startsWith(startingWith)) {
                        return index + 1 // Line numbers start from 1
                    }
                }
            }

            return null
        }

        val buildFilePath = project.buildFile.absolutePath

        var validationFailures = 0

        // Try to add the compose compiler plugin if it does not exist in the project as part of the Kotlin 2 migration of existing projects
        // https://www.jetbrains.com/help/kotlin-multiplatform-dev/compose-compiler.html#migrating-a-compose-multiplatform-project
        // https://android-developers.googleblog.com/2024/04/jetpack-compose-compiler-moving-to-kotlin-repository.html
        if (!project.plugins.hasPlugin("org.jetbrains.kotlin.plugin.compose")) {
            // project.plugins.apply("org.jetbrains.kotlin.plugin.compose") // doesn't work: "Plugin with id 'org.jetbrains.kotlin.plugin.compose' not found"
            error("Manual upgrade required for Android/app/build.gradle.kts: add line to plugins block: alias(libs.plugins.kotlin.compose) Details: https://skip.dev/docs/kotlin2-migration/", path = buildFilePath, line = findLine(startingWith = "plugins {", path = buildFilePath) ?: 0)
            validationFailures += 1
        }

        // scan for android / composeOptions / kotlinCompilerExtensionVersion and raise an error
        val androidExtension = project.extensions.findByName("android") as? ExtensionAware
        if (androidExtension != null) {
            val composeOptions = androidExtension.extensions.findByName("composeOptions")
            if (composeOptions != null) {
                // always null…
            }
        }

        val kotlinCompilerExtensionVersionLine = findLine(startingWith = "kotlinCompilerExtensionVersion =", path = buildFilePath)
        if (kotlinCompilerExtensionVersionLine != null) {
            error("Manual upgrade required for Android/app/build.gradle.kts: remove the line kotlinCompilerExtensionVersion = … Details: https://skip.dev/docs/kotlin2-migration/", path = buildFilePath, line = kotlinCompilerExtensionVersionLine)
            validationFailures += 1
        }

        if (findLine(startingWith = "jvmTarget = ", path = buildFilePath) == null) {
            error("Manual upgrade required for Android/app/build.gradle.kts: android block should contain a kotlin compilerOptions block with the line: jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.fromTarget(libs.versions.jvm.get().toString()) Details: https://skip.dev/docs/kotlin2-migration/", path = buildFilePath)
            validationFailures += 1
        }

        if (validationFailures > 0) {
            throw error("Project validation errors (${validationFailures})")
        }

        this.project = project
        val baseDir = project.rootDir.resolve("..")
        val env = loadSkipEnv(baseDir.resolve(skipEnvFilename))

        with(project) {
            extensions.create("skip", SkipBuildExtension::class)
            // extensions: ext, libs, testLibs, versionCatalogs, kotlin, kotlinTestRegistry, base, defaultArtifacts, sourceSets, reporting, javaToolchains, java, android, androidComponents, buildOutputs, skip

            //val libsExtension = extensions.getByName("libs")
            val appName = env.skipEnv("PRODUCT_NAME")
            val packageName = env.skipEnv("ANDROID_PACKAGE_NAME")
            val appModule = packageName + ":" + appName
            val applicationId = env.getProperty("ANDROID_APPLICATION_ID") ?: env.skipEnv("PRODUCT_BUNDLE_IDENTIFIER").replace("-", "_")
            val activity = applicationId + "/" + packageName + ".MainActivity"
            dependencies.add("implementation", appModule)

            //val androidExtension = extensions.getByName("android") as com.android.build.gradle.BaseExtension // Unable to load class 'com.android.build.gradle.BaseExtension'
            // use a Groovy builder, which enables building up the DSL with access to the Android classes at runtime
            project.withGroovyBuilder {
                getProperty("android").withGroovyBuilder {
                    getProperty("defaultConfig").withGroovyBuilder {
                        setProperty("applicationId", applicationId)
                        setProperty("versionCode", env.skipEnv("CURRENT_PROJECT_VERSION").toInt())
                        setProperty("versionName", env.skipEnv("MARKETING_VERSION"))
                        getProperty("manifestPlaceholders").withGroovyBuilder {
                            // Configures the manifest placeholders for AndroidManifest.xml build-time replacement based on the keys in the Skip.env file
                            // Keys like PRODUCT_BUNDLE_IDENTIFIER and CURRENT_PROJECT_VERSION can be referenced directly in the manifest
                            env.forEach { (key, value) ->
                                setProperty(key.toString(), value)
                            }
                        }
                    }
                }
            }

            // Raise the app's compileSdk to the minor API level from the version catalog's android-sdk-compilePlatform
            // (e.g., 37 -> 37.1). Libraries like Compose 1.13 require compileSdk 37.1, but the app's build.gradle.kts
            // generated by `skip init` sets `compileSdk = libs.versions.android.sdk.compile.get().toInt()`, which can
            // only express the major level. finalizeDsl runs after the app's android block has been evaluated, so this
            // sees the app's own settings and only fills in the minor level when the app compiles against the platform's
            // major level and hasn't set a minor level itself (so an explicit `compileSdkMinor = 0` opts out).
            val libsCatalog = extensions.findByType(VersionCatalogsExtension::class.java)?.find("libs")?.orElse(null)
            val catalogCompilePlatform = libsCatalog?.findVersion("android-sdk-compilePlatform")?.orElse(null)?.requiredVersion?.split(".")
            val catalogCompileSdk = catalogCompilePlatform?.getOrNull(0)?.toIntOrNull()
            val catalogCompileSdkMinor = catalogCompilePlatform?.getOrNull(1)?.toIntOrNull()
            if (catalogCompileSdk != null && catalogCompileSdkMinor != null && catalogCompileSdkMinor > 0) {
                val raiseCompileSdkMinor = Action<Any> {
                    withGroovyBuilder {
                        val compileSdk = getProperty("compileSdk") as Int?
                        val compileSdkMinor = getProperty("compileSdkMinor") as Int?
                        if (compileSdk == catalogCompileSdk && compileSdkMinor == null) {
                            info("Skip: raising compileSdk from ${compileSdk} to ${compileSdk}.${catalogCompileSdkMinor}")
                            setProperty("compileSdkMinor", catalogCompileSdkMinor)
                        }
                    }
                }
                extensions.getByName("androidComponents").withGroovyBuilder {
                    "finalizeDsl"(raiseCompileSdkMinor)
                }
            }

            data class DeviceInfo(val serialNumber: String, val deviceType: String)

            /// Invoke `adb devices` and parse the output for the list of connected devices
            fun invokeADBDevices() : List<DeviceInfo> {
                val devicesOut = ByteArrayOutputStream()
                os.exec {
                    commandLine = listOf(
                        adbPath(),
                        "devices")
                    environment = getEnvWithAndroidSdk()
                    standardOutput = devicesOut
                }

                //warn("running adb devices: ${devicesOut}")

                val devicesOutString = devicesOut.toByteArray().toString(Charsets.UTF_8)
                val devices = mutableListOf<DeviceInfo>()

                val androidSerialsEnv = System.getenv("ANDROID_SERIAL")

                devicesOutString.lines().forEach { line ->
                    if (line.endsWith("\tdevice")) {
                        val parts = line.split("\t")
                        if (parts.size == 2) {
                            val serialNumber = parts[0]
                            val deviceType = parts[1]
                            // if we have set the ANDROID_SERIAL environment, only add the
                            // device to the list if it matches the serial number
                            if (androidSerialsEnv == null || androidSerialsEnv.isEmpty() || androidSerialsEnv == serialNumber) {
                                devices.add(DeviceInfo(serialNumber, deviceType))
                            }
                        }
                    }
                }

                return devices
            }

            tasks.register("checkDevices") {
                doFirst {
                    val devices = invokeADBDevices()
                    if (devices.size == 0) {
                        error("No connected Android devices or emulators were reported by `adb devices`. To launch the Skip app, start an emulator from the Android Studio Device Manager or use the ~/Library/Android/sdk/emulator/emulator command")
                    }
                }
            }

            // add the "launchDebug" and "launchRelease" commands
            listOf("Debug", "Release").forEach { buildType ->
                tasks.register("launch" + buildType) {
                    dependsOn("checkDevices") // check the devices before install to report when there are no devices
                    dependsOn("install" + buildType) // built-in install task

                    doLast {
                        val devices = invokeADBDevices()

                        if (devices.size > 1) {
                            val serials = devices.map({ it.serialNumber }).joinToString(", ")
                            warn("Multiple connected devices were reported by `adb devices`. Will attempt to launch on each device/emulator: ${serials}")
                        }

                        devices.forEach { device ->
                            //warn("launching app ${activity} on device: ${device.serialNumber}")
                            os.exec {
                                commandLine = listOf(
                                adbPath(),
                                "-s",
                                device.serialNumber,
                                "shell",
                                "am",
                                "start",
                                "-a",
                                "android.intent.action.MAIN",
                                "-c",
                                "android.intent.category.LAUNCHER",
                                "-n",
                                activity
                                )
                                environment = getEnvWithAndroidSdk()
                            }
                        }
                    }
                }
            }
        }
    }
}


class SkipSettingsPlugin : Plugin<Settings> {
    override fun apply(settings: Settings) {
        val logger: Logger = Logging.getLogger(SkipSettingsPlugin::class.java)
        fun info(message: String) = logger.info(message)
        // output in the standard Gradle warning format, which skip will parse and convert into an Xcode warning
        fun warn(message: String) = logger.warn("w: file://:0:0 ${message}")
        // output in the standard Gradle error format, which skip will parse and convert into an Xcode error
        fun error(message: String) = logger.error("e: file://:0:0 ${message}")

        with(settings) {
            val baseDir = rootDir.resolve("..")
            val env = loadSkipEnv(baseDir.resolve(skipEnvFilename))

            // Use the shared ../.build/Android/ build folder as the gradle build output
            val buildDir = baseDir.resolve(".build")
            val buildOutput = buildDir.resolve("Android")

            gradle.projectsLoaded {
                rootProject.allprojects {
                    layout.buildDirectory.set(buildOutput.resolve(project.name))
                }
            }

            rootProject.name = env.skipEnv("ANDROID_PACKAGE_NAME")
            val swiftModuleName = env.skipEnv("PRODUCT_NAME")

            // the source for the plugin is linked as part of the SkipUnit transpilation
            val skipOutput = System.getenv("BUILT_PRODUCTS_DIR") ?: System.getProperty("BUILT_PRODUCTS_DIR")
            val skipOutputs: File = if (skipOutput != null) {
                // BUILT_PRODUCTS_DIR is set when building from Xcode, in which case we will use Xcode's DerivedData plugin output folder for the build project
                var outputs = File(skipOutput).resolve("../../../Build/Intermediates.noindex/BuildToolPluginIntermediates/") // Xcode 16.3+
                if (!outputs.exists()) {
                    outputs = File(skipOutput).resolve("../../../SourcePackages/plugins/") // Xcode 16.2-
                }
                outputs
            } else {
                // SPM output folder is a peer of the parent Package.swift in the .build folder
                buildDir.resolve("plugins/outputs/")
            }

            //warn("checking skipOutputs: ${skipOutputs}")
            if (!skipOutputs.exists()) {
                error("The expected plugin output folder did not exist at ${skipOutputs}. This may mean that the Skip project was not transpiled successfully, or that the skipstone transpiler plugin is not enabled for the project. Check the gradle log for details and see https://skip.dev/docs/faq/ for troubleshooting.")
            }

            // look in each of the output folders and return the first one for which the ModuleName/skipstone/ folder exists.
            // we used to use the SKIP_PROJECT_NAME project setting, but that requires that the Swift package app name was identical to the folder name in which the project resided, so this is more robust (at the cost of potentially having conflicting module names, if one should exist)
            // Note that we need to check for "destination" as well, as SwiftPM6 added it to the plugin output folder for command-line builds
            val projectBaseDir = skipOutputs.listFiles().firstOrNull { path ->
                //warn("checking skipOutputs child: ${path}")
                path.resolve(swiftModuleName).resolve("skipstone").exists()
                    || path.resolve(swiftModuleName).resolve("destination").resolve("skipstone").exists()
            }

            if (projectBaseDir == null) {
                error("Could not locate transpiled module for ${swiftModuleName} in ${skipOutputs}. This may mean that the Skip project was not transpiled successfully. Check the gradle log for details and see https://skip.dev/docs/faq/ for troubleshooting.")
            } else {
                var projectDir = projectBaseDir
                    .resolve(swiftModuleName)
                    .resolve("skipstone")
                if (!projectDir.exists()) {
                    // added for SwiftPM6 plugin output folder
                    projectDir = projectBaseDir
                        .resolve(swiftModuleName)
                        .resolve("destination")
                        .resolve("skipstone")
                }

                if (skipOutput != null) {
                    val configuration = System.getenv("CONFIGURATION")
                    val effectivePlatform = System.getenv("EFFECTIVE_PLATFORM_NAME") ?: ""
                    val variant = if (configuration != null) configuration + effectivePlatform else File(skipOutput).name
                    val scopedProjectDir = projectDir.resolve("xcode-" + variant)
                    if (scopedProjectDir.isDirectory) {
                        projectDir = scopedProjectDir
                    } else if (projectDir.listFiles()?.any { it.isDirectory && it.name.startsWith("xcode-") } == true) {
                        error("No Skip output for Xcode build variant ${variant} in ${projectDir}. Build this destination before running Gradle.")
                    }
                }

                if (!projectDir.exists()) {
                    error("The folder at ${projectDir} does not exist. This may mean that the Skip project was not transpiled successfully, or the name of the project module is not unique in the packages that were created. Check the gradle log for details and see https://skip.dev/docs/faq/ for troubleshooting.")
                }

                // apply the settings directly to get the dependencies, which provides the "libs" versionCatalog
                apply(projectDir.resolve("settings.gradle.kts"))
                // add all the Skip dependant projects
                includeBuild(projectDir)
                // finally, include the local app scaffold
                include(":app")
            }
        }
    }
}

// Look up the expected property in the Skip.env file
private fun Properties.skipEnv(key: String) : String {
    val value = getProperty(key, System.getProperty("SKIP_${key}"))
    if (value == null) {
        throw GradleException("Required key ${key} is not set in top-level ${skipEnvFilename} file or system property SKIP_${key}")
    }
    return value
}

private fun adbPath() : String {
    val androidSdkPath = System.getenv()["ANDROID_HOME"] ?: getAndroidSdkPath()
    val adbPath = "${androidSdkPath}${File.separator}platform-tools${File.separator}adb"
    if (org.gradle.internal.os.OperatingSystem.current().isWindows) {
        return adbPath + ".exe"
    } else {
        return adbPath
    }
}

// Define Android SDK paths for different platforms
private fun getAndroidSdkPath(): String? {
    val userHome = System.getProperty("user.home")
    val osName = System.getProperty("os.name").lowercase()
    return when {
        osName.contains("mac") || osName.contains("darwin") -> 
            "${userHome}${File.separator}Library${File.separator}Android${File.separator}sdk"
        osName.contains("windows") -> 
            "${userHome}${File.separator}AppData${File.separator}Local${File.separator}Android${File.separator}Sdk"
        osName.contains("linux") -> 
            "${userHome}${File.separator}Android${File.separator}Sdk"
        else -> null
    }
}

// Get current PATH and add Android SDK tools
private fun getEnvWithAndroidSdk(): Map<String, String> {
    val currentEnv = System.getenv().toMutableMap()
    // Check if ANDROID_HOME is already set
    val androidSdkPath = currentEnv["ANDROID_HOME"] ?: getAndroidSdkPath()

    if (androidSdkPath != null) {
        val platformTools = "${androidSdkPath}${File.separator}platform-tools" // adb, systrace, etc.
        val tools = "${androidSdkPath}${File.separator}tools"
        val toolsBin = "${tools}${File.separator}bin" // sdkmanager, avdmanager, etc.

        val currentPath = currentEnv["PATH"] ?: ""
        currentEnv["PATH"] = "${platformTools}${File.pathSeparator}${toolsBin}${File.pathSeparator}${currentPath}"
        currentEnv["ANDROID_HOME"] = androidSdkPath
    }

    return currentEnv
}

// Parse the Skip.env key-value pairs, which is expected to be in the parent of the settings.gradle.kts
fun loadSkipEnv(from: File): Properties {
    if (!from.isFile) {
        throw GradleException("Missing expected ${from.name} configuration file in the root folder of the project: ${from}.")
    }

    val props = Properties()
    props.load(FileReader(from, Charset.forName("utf-8")))
    // the Skip.env file is an .xcconfig format, which can use "//" for comments
    // this is interpreted by the Java properties format as a key value pair, so just manually trim it out
    props.remove("//")
    return props
}

"""
}
