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
        guard let contents = try? String(contentsOf: manifest, encoding: .utf8),
              contents.contains(marker) || contents.contains("SkipFuseUI") else {
            return configuredPath
        }
        return URL(fileURLWithPath: configuredPath ?? (packagePath + "/.build"))
            .appendingPathComponent("swiftui-imports").path
    }

    /// `skip android build/test` run SwiftPM on the original package, whose manifest never gets `packageAddendum`.
    /// Returns a mirror of that package whose manifest does, or nil when the original needs no change.
    static func mirrorPackage(packagePath: String) throws -> String? {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: packagePath).standardizedFileURL
        guard let manifest = try? String(contentsOf: root.appendingPathComponent("Package.swift"), encoding: .utf8),
              manifest.contains("SkipFuseUI"), !manifest.contains(marker) else {
            return nil
        }
        let entries = try fm.contentsOfDirectory(atPath: root.path)
        // ponytail: SwiftPM prefers Package@swift-*.swift, which the mirror does not patch; such packages build unaliased as before
        if entries.contains(where: { $0.hasPrefix("Package@swift") }) {
            return nil
        }
        // Keep the original directory name: SwiftPM derives the root package identity from it.
        let mirror = root.appendingPathComponent(".build/swiftui-imports-package/" + root.lastPathComponent)
        try fm.createDirectory(at: mirror, withIntermediateDirectories: true)
        // Share the lockfile even before it exists, so SwiftPM writes new pins back to the original package.
        let resolved = root.appendingPathComponent("Package.resolved")
        let mirrorResolved = mirror.appendingPathComponent("Package.resolved")
        if (try? fm.destinationOfSymbolicLink(atPath: mirrorResolved.path)) == nil {
            // Older mirrors may already contain their own lockfile. Prefer the original when both exist.
            if fm.fileExists(atPath: mirrorResolved.path) {
                if fm.fileExists(atPath: resolved.path) {
                    try fm.removeItem(at: mirrorResolved)
                } else {
                    try fm.moveItem(at: mirrorResolved, to: resolved)
                }
            }
            try fm.createSymbolicLink(at: mirrorResolved, withDestinationURL: resolved)
        }
        for entry in entries where entry != "Package.swift" && entry != ".build" && entry != "Package.resolved" {
            let link = mirror.appendingPathComponent(entry)
            if (try? fm.destinationOfSymbolicLink(atPath: link.path)) == nil {
                try fm.createSymbolicLink(at: link, withDestinationURL: root.appendingPathComponent(entry))
            }
        }
        let mirrored = manifest + localPathsAddendum(originalPath: root.path) + packageAddendum
        let mirrorManifest = mirror.appendingPathComponent("Package.swift")
        // Rewrite only on change, so SwiftPM does not re-resolve on every run.
        if (try? String(contentsOf: mirrorManifest, encoding: .utf8)) != mirrored {
            try mirrored.write(to: mirrorManifest, atomically: true, encoding: .utf8)
        }
        return mirror.path
    }

    /// Relative local and source-control dependencies must resolve against the original package, not its mirror.
    // ponytail: drops traits on relative local dependencies (their API needs tools 6.1); pass them through if a package needs them
    static func localPathsAddendum(originalPath: String) -> String {
        """

        // Resolve local package paths against the original package, not Skip's mirror of it.
        package.dependencies = package.dependencies.map { dependency in
            switch dependency.kind {
            case .fileSystem(let name, let path) where !path.hasPrefix("/") && !path.hasPrefix("~"):
                let path = \(originalPath.debugDescription) + "/" + path
                if let name { return .package(name: name, path: path) }
                return .package(path: path)
            case .sourceControl(let name, let location, _)
                where !location.hasPrefix("/") && !location.hasPrefix("~") && !location.contains(":"):
                // This overload preserves both explicit names and every source-control requirement kind.
                return .package(name: name, url: \(originalPath.debugDescription) + "/" + location, dependency.requirement)
            default:
                return dependency
            }
        }

        """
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
