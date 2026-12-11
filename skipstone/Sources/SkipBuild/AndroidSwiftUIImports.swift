import Foundation

/// Keep the Android SwiftUI compatibility module out of unrelated targets' `canImport` checks.
/// SwiftPM puts every built module in a shared search directory, so an unaliased `SwiftUI`
/// activates Apple-only extensions in packages such as swift-clocks on subsequent builds.
enum AndroidSwiftUIImports {
    static let marker = "// Scope Skip's Android SwiftUI compatibility module to targets that depend on SkipFuseUI."

    /// Old builds leave an unaliased SwiftUI.swiftmodule in the shared products directory.
    /// Use a separate scratch directory so upgrading does not reactivate those stale imports.
    static func scratchPath(packagePath: String, configuredPath: String?) -> String? {
        let manifest = URL(fileURLWithPath: packagePath).appendingPathComponent("Package.swift")
        guard let contents = try? String(contentsOf: manifest, encoding: .utf8), contents.contains(marker) else {
            return configuredPath
        }
        return URL(fileURLWithPath: configuredPath ?? (packagePath + "/.build"))
            .appendingPathComponent("swiftui-imports").path
    }

    static let packageAddendum = """

    // Scope Skip's Android SwiftUI compatibility module to targets that depend on SkipFuseUI.
    if Context.environment["TARGET_OS_ANDROID"] ?? "0" != "0" {
        for target in package.targets {
            target.dependencies = target.dependencies.map { dependency in
                switch dependency {
                case .productItem(let name, let dependencyPackage, let moduleAliases, let condition)
                    where name == "SkipFuseUI" && dependencyPackage == "skip-fuse-ui":
                    var aliases = moduleAliases ?? [:]
                    aliases["SwiftUI"] = aliases["SwiftUI"] ?? "SkipCompatibilitySwiftUI"
                    return .product(name: name, package: "skip-fuse-ui", moduleAliases: aliases, condition: condition)
                case .byNameItem(let name, let condition)
                    where name == "SkipFuseUI" && !package.targets.contains(where: { $0.name == name }):
                    return .product(name: name, package: "skip-fuse-ui", moduleAliases: ["SwiftUI": "SkipCompatibilitySwiftUI"], condition: condition)
                default:
                    return dependency
                }
            }
        }
    }

    """
}
