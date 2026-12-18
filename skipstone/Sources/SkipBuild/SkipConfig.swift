import Foundation
import Universal

/// A contents of a `skip.yml` config file
struct SkipConfig : Codable {
    
    var skip: TranspilationConfig?

    /// The rules to build up the `build.gradle.kts` file
    var build: GradleBlock?

    /// The rules to build up a `settings.gradle.kts` file
    var settings: GradleBlock?

    /// The native toolchain info
    var toolchain: SkipToolchain?

    /// Custom gradle.properties key-value pairs
    var gradleProperties: [String: String]?

    /// Whether to merge Skip's built-in default Gradle settings (`DefaultSkipConfig`) into the aggregate
    /// config just before this module's config; set by SkipUnit, at the bottom of the dependency graph
    var gradleDefaults: Bool?
}

struct TranspilationConfig : Codable {
    /// The name of the package this module should be set to
    var package: String?
    /// Skip mode: `native|transpiled`
    var mode: String?
    /// Whether/how to bridge this module
    var bridging: Either<Bool>.Or<BridgeConfig>?
    /// Namespace for code gen of dynamic types
    var dynamicroot: String?
    /// Resource declarations with optional mode ("process" or "copy")
    var resources: [ResourceConfig]?
    /// Whether to evaluate eligible SwiftUI views in their own view scope automatically, so that their bodies only run
    /// when their inputs or the state they read change. Enabled by default when SkipUI supports view scopes.
    var autoviewscope: Bool?

    func isAutoBridgingEnabled() -> Bool {
        switch bridging {
        case .a(let enabled):
            return enabled
        case .b(let config):
            return config.auto == true || config.enabled == true
        case nil:
            return false
        }
    }

    func bridgingOptions() -> [String] {
        switch bridging {
        case .a:
            return []
        case .b(let config):
            switch config.options {
            case .a(let option):
                return [option]
            case .b(let options):
                return options
            case nil:
                return []
            }
        case nil:
            return []
        }
    }
}

struct SkipToolchain : Equatable, Codable {
    var architectures: [SkipArchitecture]?
}

struct SkipArchitecture : Equatable, Codable {
    var arch: String
}

struct BridgeConfig : Equatable, Codable {
    var enabled: Bool? /// Deprecated: use `auto`
    var auto: Bool?
    var options: Either<String>.Or<[String]>?
}

enum BridgeOption: String {
    case kotlincompat
}

/// Configuration for a resource directory in skip.yml
struct ResourceConfig : Equatable, Codable {
    /// The path to the resource directory, relative to the module source folder
    var path: String
    /// The resource processing mode: "process" (default) flattens and processes localization files; "copy" preserves the directory hierarchy as-is
    var mode: String?

    /// Whether this resource should be copied without any processing
    var isCopyMode: Bool {
        mode == "copy"
    }
}
