import Foundation
import SwiftSyntax

/// Support for automatically evaluating eligible SwiftUI views in their own SkipUI view scope.
///
/// SkipUI can evaluate and render a view in its own Compose restart scope, which Compose skips while the view is
/// equal to its previous value, so that the view's body only runs when its inputs or the state it reads change, as in
/// SwiftUI. The scope hides the view's content from the container that holds it: the container sees one opaque child
/// rather than the renderables of the view's body. So we only scope views whose body always produces a single view
/// that no container inspects, as determined by `ViewBodyShape`.
struct ViewBodyShape {
    /// The names of the base views that the body can produce, one for each branch of a top-level `if`/`else` or `switch`.
    ///
    /// The base view is the view that a chain of modifiers is applied to, e.g. `VStack` in `VStack { ... }.padding()`.
    let baseNames: [String]
    /// The names of the modifiers applied at the top level of the body.
    let modifierNames: [String]
    /// Why the body can't be scoped, or `nil` if its shape is eligible as long as each base is.
    let ineligibleReason: String?

    var isEligible: Bool {
        return ineligibleReason == nil
    }

    private init(baseNames: [String], modifierNames: [String] = [], ineligibleReason: String? = nil) {
        self.baseNames = baseNames
        self.modifierNames = modifierNames
        self.ineligibleReason = ineligibleReason
    }

    private static func ineligible(_ reason: String) -> ViewBodyShape {
        return ViewBodyShape(baseNames: [], ineligibleReason: reason)
    }

    /// Built-in views that render as a single opaque element that no container inspects.
    ///
    /// Views that containers inspect or lay out specially, such as `Text`, `Spacer`, `Button`, `Label`, `Image`,
    /// `NavigationLink`, `Section`, `ForEach`, `Group`, `EmptyView`, shapes, and lazy stacks, are left out, as are views
    /// that evaluate to their content's renderables.
    static let eligibleBuiltinBaseNames: Set<String> = [
        "ComposeView",
        "Form",
        "GeometryReader",
        "HStack",
        "List",
        "NavigationSplitView",
        "NavigationStack",
        "ScrollView",
        "ScrollViewReader",
        "TabView",
        "VStack",
        "ViewThatFits",
        "ZStack",
    ]

    /// Modifiers that containers look for on their children. A scope would hide them from the container.
    static let ineligibleModifierNames: Set<String> = [
        "badge",
        "badgeProminence",
        "deleteDisabled",
        "disabled",
        "id",
        "interactiveDismissDisabled",
        "listRowBackground",
        "listRowInsets",
        "listRowSeparator",
        // A custom ViewModifier's body could produce several views or apply any of these modifiers
        "modifier",
        "moveDisabled",
        "onDelete",
        "onMove",
        "presentationBackground",
        "swipeActions",
        "tabItem",
        "tag",
        "tint",
        "transition",
        "zIndex",
    ]

    /// Determine the shape of the given view body.
    static func of(body: CodeBlock) -> ViewBodyShape {
        return of(body: body, localNames: [])
    }

    private static func of(body: CodeBlock, localNames: Set<String>) -> ViewBodyShape {
        var localNames = localNames
        var element: Expression? = nil
        for statement in body.statements {
            switch statement.type {
            case .empty:
                continue
            case .variableDeclaration:
                // Local variables, including `let _ = ...` side effects, don't produce views. But they could shadow the
                // name of a view, e.g. a local closure named `VStack`
                if let variableDeclaration = statement as? VariableDeclaration {
                    localNames.formUnion(variableDeclaration.names.compactMap { $0 })
                }
                continue
            case .expression, .return:
                guard let expression = (statement as? ExpressionStatement)?.expression else {
                    return .ineligible("unsupported statement")
                }
                guard element == nil else {
                    return .ineligible("several top-level views")
                }
                element = expression
            default:
                return .ineligible("unsupported statement")
            }
        }
        guard let element else {
            return .ineligible("no top-level view")
        }
        return of(expression: element, localNames: localNames)
    }

    private static func of(expression: Expression, localNames: Set<String>) -> ViewBodyShape {
        switch expression.type {
        case .parenthesized:
            return of(expression: (expression as! Parenthesized).content, localNames: localNames)
        case .if:
            let ifExpression = expression as! If
            guard let elseBody = ifExpression.elseBody else {
                return .ineligible("if without else")
            }
            // `if let VStack = ...` could shadow a view name
            var bodyLocalNames = localNames
            for condition in ifExpression.conditions {
                if let bindingExpression = condition as? BindingExpression {
                    bodyLocalNames.formUnion(bindingExpression.bindings.keys)
                }
            }
            return merge([of(body: ifExpression.body, localNames: bodyLocalNames), of(body: elseBody, localNames: localNames)])
        case .switch:
            let switchExpression = expression as! Switch
            return merge(switchExpression.cases.map { of(body: $0.body, localNames: localNames.union($0.bindings.keys)) })
        case .ternaryOperator:
            let ternary = expression as! TernaryOperator
            return merge([of(expression: ternary.ifTrue, localNames: localNames), of(expression: ternary.ifFalse, localNames: localNames)])
        case .functionCall:
            let functionCall = expression as! FunctionCall
            if let identifier = functionCall.function as? Identifier {
                // A view's initializer, e.g. `VStack { ... }`
                guard !localNames.contains(identifier.name) else {
                    return .ineligible("call to local \(identifier.name)")
                }
                return ViewBodyShape(baseNames: [identifier.name])
            } else if let memberAccess = functionCall.function as? MemberAccess, let base = memberAccess.base {
                // A modifier, e.g. `.padding()`
                guard !ineligibleModifierNames.contains(memberAccess.member) else {
                    return .ineligible("top-level .\(memberAccess.member) modifier")
                }
                let baseShape = of(expression: base, localNames: localNames)
                guard baseShape.isEligible else {
                    return baseShape
                }
                return ViewBodyShape(baseNames: baseShape.baseNames, modifierNames: baseShape.modifierNames + [memberAccess.member])
            } else {
                return .ineligible("unsupported view expression")
            }
        default:
            // E.g. a stored `content` view, whose type we don't know
            return .ineligible("unsupported view expression")
        }
    }

    private static func merge(_ shapes: [ViewBodyShape]) -> ViewBodyShape {
        if let ineligible = shapes.first(where: { !$0.isEligible }) {
            return ineligible
        }
        guard !shapes.isEmpty else {
            return .ineligible("no top-level view")
        }
        return ViewBodyShape(baseNames: shapes.flatMap(\.baseNames), modifierNames: shapes.flatMap(\.modifierNames))
    }
}

/// Inspect native storage before API filtering drops unbridged and private properties.
/// A nil type means the property cannot be compared. Only properties actually synced by
/// the generated Evaluate method can be omitted from the comparison.
struct NativeViewScope {
    private var fields: [(name: String, type: String?)] = []
    private var hasUnknownStorage = false

    init?(_ declaration: StructDeclSyntax) {
        guard declaration.genericParameterClause == nil else {
            return nil
        }
        for member in declaration.memberBlock.members {
            if member.decl.is(MacroExpansionDeclSyntax.self) {
                hasUnknownStorage = true
            }
            guard let variable = member.decl.as(VariableDeclSyntax.self), !variable.modifiers.contains(where: { $0.name.text == "static" }) else {
                continue
            }
            for binding in variable.bindings {
                if let accessors = binding.accessorBlock?.accessors {
                    switch accessors {
                    case .getter:
                        continue
                    case .accessors(let list) where list.contains(where: { $0.accessorSpecifier.text == "get" }):
                        continue
                    default:
                        // willSet and didSet still have storage.
                        hasUnknownStorage = true
                    }
                }
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                    hasUnknownStorage = true
                    continue
                }
                let accessible = variable.attributes.isEmpty && variable.modifiers.allSatisfy { ["internal", "public", "package"].contains($0.name.text) }
                fields.append((name, accessible ? binding.typeAnnotation?.type.trimmedDescription : nil))
            }
        }
    }

    func inputs(synced: Set<String>, info: ViewScopeInfo) -> [(name: String, comparison: String)]? {
        guard !hasUnknownStorage else {
            return nil
        }
        var inputs: [(String, String)] = []
        for field in fields where !synced.contains(field.name) {
            guard let type = field.type, let comparison = info.nativeComparison(for: type) else {
                return nil
            }
            inputs.append((field.name, comparison))
        }
        return inputs
    }
}

/// Information gathered about the SwiftUI views declared in the module being transpiled.
///
/// Views are identified by their qualified name, e.g. `Outer.Row` for a `Row` view nested in `Outer`.
struct ViewScopeInfo {
    /// The module that declares the SkipUI views and modifiers that we know are safe to scope.
    static let skipUIModuleName = "SkipUI"

    private struct ViewInfo {
        var shape: ViewBodyShape?
        var directive: KotlinDirective?
        var isAmbiguous = false
        /// Whether the view may evaluate other than through its body, e.g. by overriding `Evaluate` in Kotlin.
        var hasCustomEvaluation = false
        /// The file declaring the view, if it's only visible within that file.
        var privateFilePath: String?
        var filePath: String?
        /// The file declaring the view's body, which may be an extension in another file.
        var bodyFilePath: String?
        /// The protocols and other types the view or type inherits, including in extensions.
        var inheritedNames: [String] = []
        var isProtocol = false
    }

    /// The names of types imported from Kotlin, e.g. in an `#if SKIP` block, in each file.
    private var kotlinImportedNames: [String: Set<String>] = [:]
    /// Names that raw Kotlin at file scope could import or declare, e.g. `// SKIP INSERT: import a.b.Factory as VStack`.
    private var rawKotlinNames: Set<String> = []
    /// The unqualified names of types whose declarations raw Kotlin replaces, e.g. with a value class.
    private var rawKotlinTypeNames: Set<String> = []

    /// Protocols that a view can conform to without inheriting implementations from Kotlin.
    private static let knownProtocolNames: Set<String> = ["View", "Equatable", "Hashable", "Identifiable", "Sendable", "Codable", "Encodable", "Decodable", "Comparable", "CustomStringConvertible", "CustomDebugStringConvertible"]
    private var views: [String: ViewInfo] = [:]
    /// Native declarations can shadow a standard scalar type even when absent from the bridge API.
    private var nativeTypeNames: Set<String> = []
    private(set) var nativeScopes: [String: NativeViewScope] = [:]
    // The normal bridge codebase contains only exported API. A native overload can
    // instead resolve to an unbridged function or a closure-valued property.
    private var nativeValueNames: Set<String> = []
    private var nativeModifierNames: Set<String> = []
    private var nativeComparisons: [String: String] = [:]
    private var ambiguousNativeTypes: Set<String> = []

    private(set) var eligibleViewNames: Set<String> = []

    /// Only trust a unique, module-level declaration. An arbitrary == may ignore fields
    /// the view displays, and identity alone misses mutations of unobserved classes.
    func nativeComparison(for type: String) -> String? {
        if !nativeTypeNames.contains(type) {
            return ["Bool", "Int", "UInt", "Int8", "Int16", "Int32", "Int64", "UInt8", "UInt16", "UInt32", "UInt64", "String"].contains(type) ? "==" : nil
        }
        return ambiguousNativeTypes.contains(type) ? nil : nativeComparisons[type]
    }

    private mutating func gatherNativeComparison(_ declaration: TypeDeclaration, name: String) {
        if declaration.members.contains(where: { ($0 as? FunctionDeclaration)?.name == "==" }) {
            // The implementation may be in a separate extension, in either gather order.
            ambiguousNativeTypes.insert(name)
        }
        guard declaration.type != .extensionDeclaration else {
            return
        }
        let shortName = declaration.name
        guard nativeTypeNames.insert(shortName).inserted, name == shortName, declaration.modifiers.visibility >= .default else {
            ambiguousNativeTypes.insert(shortName)
            return
        }
        // The native compiler can select a different file-level #if branch.
        var ancestor = declaration.syntax?.parent
        while let node = ancestor {
            if node.is(IfConfigDeclSyntax.self) {
                ambiguousNativeTypes.insert(name)
                return
            }
            ancestor = node.parent
        }
        if let cls = declaration.syntax?.as(ClassDeclSyntax.self),
           cls.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Observable" }),
           !cls.memberBlock.members.contains(where: { member in
               member.decl.as(VariableDeclSyntax.self)?.attributes.contains(where: { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "ObservationIgnored" }) == true
           }) {
            nativeComparisons[name] = "==="
        } else if (declaration.type == .structDeclaration || declaration.type == .enumDeclaration),
                  declaration.inherits.allSatisfy({ Self.knownProtocolNames.contains(Self.standardName($0.name)) && Self.standardName($0.name) != "View" }),
                  declaration.inherits.contains(where: { ["Equatable", "Hashable"].contains(Self.standardName($0.name)) }) {
            nativeComparisons[name] = "=="
        }
    }

    /// Record the views declared in the given syntax tree.
    mutating func gather(from syntaxTree: SyntaxTree) {
        let filePath = syntaxTree.source.file.path
        // Kotlin imports take precedence over our own views
        let importedNames = syntaxTree.root.statements.compactMap { ($0 as? ImportDeclaration)?.modulePath }.filter { $0.count > 1 }.compactMap(\.last)
        if !importedNames.isEmpty {
            kotlinImportedNames[filePath, default: []].formUnion(importedNames)
        }
        for statement in syntaxTree.root.statements {
            for code in statement.extras?.rawKotlinCode ?? [] {
                rawKotlinNames.formUnion(Self.identifiers(in: code))
            }
        }
        gather(from: syntaxTree.root.statements, enclosingName: nil, filePath: filePath, isNative: syntaxTree.isBridgeFile)
    }

    /// SkipUI functions that a view could override to evaluate or render other than through its body.
    /// Members that could change how a view evaluates, or capture the SkipUI functions that generated code calls.
    private static let evaluationFunctionNames: Set<String> = ["Evaluate", "Compose", "ComposeContent", "_ComposeContent", "Render", KotlinSwiftUITransformer.viewScopeComparisonFunctionName, KotlinSwiftUITransformer.viewScopeCheckAlias]
    private static let kotlinDeclarationRegex = try! NSRegularExpression(pattern: "\\b(?:fun|class|object|interface|typealias|val|var)\\s+(?:<[^>]*>\\s*)?(?:[A-Za-z_`][A-Za-z0-9_.`]*\\.)?`?([A-Za-z_][A-Za-z0-9_]*)")
    /// Skip's own modules, which declare the standard protocols in `knownProtocolNames`, and whose hand-written `==`
    /// functions, e.g. for `Date` and `URL`, compare everything that matters.
    static let skipModuleNames: Set<String> = ["SkipLib", "SkipFoundation", "SkipModel", skipUIModuleName]

    private static let identifierRegex = try! NSRegularExpression(pattern: "[A-Za-z_][A-Za-z0-9_]*")

    /// Record the names that a hand-written Kotlin source file in the module declares, which Kotlin resolves before
    /// SkipUI's names because they're in the same package.
    mutating func gather(kotlinSource: String) {
        let matches = Self.kotlinDeclarationRegex.matches(in: kotlinSource, range: NSRange(kotlinSource.startIndex..., in: kotlinSource))
        rawKotlinNames.formUnion(matches.compactMap { Range($0.range(at: 1), in: kotlinSource).map { String(kotlinSource[$0]) } })
    }

    private static func identifiers(in code: String) -> [String] {
        return identifierRegex.matches(in: code, range: NSRange(code.startIndex..., in: code)).compactMap { Range($0.range, in: code).map { String(code[$0]) } }
    }

    private mutating func gather(from statements: [Statement], enclosingName: String?, filePath: String, isNative: Bool, mayDeclareModifier: Bool = false) {
        for statement in statements {
            guard let typeDeclaration = statement as? TypeDeclaration else {
                if isNative, let alias = statement as? TypealiasDeclaration {
                    nativeTypeNames.insert(alias.name)
                    ambiguousNativeTypes.insert(alias.name)
                } else if isNative, let function = statement as? FunctionDeclaration {
                    nativeValueNames.insert(function.name)
                    nativeModifierNames.insert(function.name)
                    if function.name == "==" && enclosingName == nil {
                        ambiguousNativeTypes.formUnion(function.parameters.map { $0.declaredType.name })
                    }
                } else if isNative, let variable = statement as? VariableDeclaration {
                    nativeValueNames.formUnion(variable.names.compactMap { $0 })
                    // A closure property on a View extension can be called like a modifier.
                    // A property of an unrelated struct cannot shadow HStack.frame(...).
                    if mayDeclareModifier || variable.declaredType.isFunction || variable.declaredType == .none {
                        nativeModifierNames.formUnion(variable.names.compactMap { $0 })
                    }
                }
                continue
            }
            let name: String
            if let extensionDeclaration = typeDeclaration as? ExtensionDeclaration {
                // Extensions are always at file scope, and name the type they extend in full
                name = extensionDeclaration.extends.name
            } else if let enclosingName {
                name = enclosingName + "." + typeDeclaration.name
            } else {
                name = typeDeclaration.name
            }
            if isNative {
                gatherNativeComparison(typeDeclaration, name: name)
            }
            // Native Swift can select a different compilation branch from the transpiler.
            // Don't infer an opaque body from only the branch that skipstone decoded.
            if isNative, typeDeclaration.syntax?.tokens(viewMode: .sourceAccurate).contains(where: { $0.tokenKind == .poundIf }) == true {
                views[name, default: ViewInfo()].isAmbiguous = true
                ambiguousNativeTypes.insert(name)
            }
            if typeDeclaration.type == .structDeclaration {
                var info = views[name] ?? ViewInfo()
                if isNative, let syntax = typeDeclaration.syntax?.as(StructDeclSyntax.self) {
                    nativeScopes[name] = NativeViewScope(syntax)
                }
                if typeDeclaration.attributes.contains(directive: KotlinDirective.noviewscope) {
                    info.directive = .noviewscope
                } else if typeDeclaration.attributes.contains(directive: KotlinDirective.viewscope) {
                    info.directive = .viewscope
                }
                info.filePath = filePath
                if typeDeclaration.modifiers.visibility == .private || typeDeclaration.modifiers.visibility == .fileprivate {
                    info.privateFilePath = filePath
                }
                views[name] = info
                gatherBody(of: typeDeclaration, name: name, filePath: filePath)
            } else if typeDeclaration.type == .extensionDeclaration {
                gatherBody(of: typeDeclaration, name: name, filePath: filePath)
            }
            if typeDeclaration.type == .protocolDeclaration {
                views[name, default: ViewInfo()].isProtocol = true
            }
            if typeDeclaration.extras?.hasRawKotlin == true {
                rawKotlinTypeNames.insert(typeDeclaration.name)
            }
            if !typeDeclaration.inherits.isEmpty {
                views[name, default: ViewInfo()].inheritedNames += typeDeclaration.inherits.map(\.name)
            }
            if typeDeclaration.type == .structDeclaration || typeDeclaration.type == .extensionDeclaration || typeDeclaration.type == .protocolDeclaration {
                // Raw Kotlin could override anything
                let hasCustomEvaluation = typeDeclaration.members.contains { member in
                    if let functionDeclaration = member as? FunctionDeclaration, Self.evaluationFunctionNames.contains(functionDeclaration.name) {
                        return true
                    }
                    // A property of function type could be called like a function
                    if let variableDeclaration = member as? VariableDeclaration, variableDeclaration.names.contains(where: { $0.map { Self.evaluationFunctionNames.contains($0) } == true }) {
                        return true
                    }
                    return member.extras?.hasRawKotlin == true
                }
                // Raw Kotlin could also replace the type's declaration or body
                if hasCustomEvaluation || typeDeclaration.extras?.hasRawKotlin == true {
                    views[name, default: ViewInfo()].hasCustomEvaluation = true
                }
            }
            gather(from: typeDeclaration.members, enclosingName: name, filePath: filePath, isNative: isNative, mayDeclareModifier: typeDeclaration.type == .extensionDeclaration || typeDeclaration.type == .protocolDeclaration)
        }
    }

    private mutating func gatherBody(of typeDeclaration: TypeDeclaration, name: String, filePath: String) {
        guard let body = typeDeclaration.members.lazy.compactMap({ $0 as? VariableDeclaration }).first(where: { $0.propertyName == "body" && !$0.modifiers.isStatic }), body.declaredType.isNamed("View"), let getterBody = body.getter?.body else {
            return
        }
        var info = views[name] ?? ViewInfo()
        if info.shape != nil {
            // Invalid Swift, or an extension that we've matched to the wrong type
            info.isAmbiguous = true
        }
        info.shape = ViewBodyShape.of(body: getterBody)
        info.bodyFilePath = filePath
        views[name] = info
    }

    /// Resolve which views are eligible for automatic scoping, once all views have been gathered.
    ///
    /// - Parameters:
    ///   - codebaseInfo: Used to check that base views and modifiers are SkipUI's own, rather than e.g. a custom
    ///     modifier function that could add views or modifiers that containers look for. Without it, names alone are
    ///     trusted.
    mutating func resolveEligibility(codebaseInfo: CodebaseInfo? = nil) {
        // Views are referenced by their unqualified names
        var qualifiedNames: [String: [String]] = [:]
        for (name, info) in views where info.shape != nil {
            qualifiedNames[String(name.split(separator: ".").last ?? ""), default: []].append(name)
        }
        var resolved: [String: Bool] = [:]
        func isEligible(_ name: String) -> Bool {
            guard let info = views[name], info.shape != nil, !info.isAmbiguous, !mayCustomizeEvaluation(name, visiting: []) else {
                return false
            }
            switch info.directive {
            case .noviewscope:
                return false
            case .viewscope:
                return true
            default:
                return isOpaque(name, visiting: [])
            }
        }
        /// Whether the view renders as a single element that no container inspects, judging by its body alone. Directives
        /// don't count: a view marked `// SKIP @viewscope` could still produce e.g. a tagged view that a container
        /// looks for.
        func isOpaque(_ name: String, visiting: Set<String>) -> Bool {
            if let isOpaque = resolved[name] {
                return isOpaque
            }
            guard let info = views[name], let shape = info.shape, !info.isAmbiguous, !mayCustomizeEvaluation(name, visiting: []), !visiting.contains(name) else {
                return false
            }
            let isOpaque = shape.isEligible
                && shape.modifierNames.allSatisfy { isSkipUIModifier($0) }
                && shape.baseNames.allSatisfy { isEligibleBase($0, referencedFrom: name, visiting: visiting.union([name])) }
            resolved[name] = isOpaque
            return isOpaque
        }
        /// Whether the type might evaluate other than through its body, e.g. by overriding or inheriting a Kotlin
        /// `Evaluate` function.
        func mayCustomizeEvaluation(_ name: String, visiting: Set<String>) -> Bool {
            guard let info = views[name] else {
                return false
            }
            if info.hasCustomEvaluation {
                return true
            }
            return info.inheritedNames.contains { inheritedName in
                // Our own protocols, whose declarations and extensions we've checked, even if they share a name with a
                // standard protocol
                if let inherited = views[inheritedName], inherited.isProtocol {
                    return visiting.contains(inheritedName) || mayCustomizeEvaluation(inheritedName, visiting: visiting.union([name]))
                }
                let name = Self.standardName(inheritedName)
                // Hand-written Kotlin in the same package could also declare an interface with a standard name. Raw Kotlin
                // names include every identifier in file-scope raw Kotlin, so ignore `View`, which most of it mentions
                return !Self.knownProtocolNames.contains(name) || isRedeclared(name) || (name != "View" && rawKotlinNames.contains(name))
            }
        }
        /// Whether a module other than Skip's own, including this one, declares a protocol or typealias with this standard
        /// name, which could bring its own `Evaluate`.
        func isRedeclared(_ name: String) -> Bool {
            guard let codebaseInfo else {
                return false
            }
            return codebaseInfo.lookup(name: name).contains {
                ($0.declarationType == .protocolDeclaration || $0.declarationType == .typealiasDeclaration) && $0.moduleName.map { !Self.skipModuleNames.contains($0) } != false
            }
        }
        func isEligibleBase(_ name: String, referencedFrom referencingName: String, visiting: Set<String>) -> Bool {
            guard !nativeValueNames.contains(name) else {
                return false
            }
            if let candidates = qualifiedNames[name] {
                // One of our views, which only counts as a single opaque element if its own body does. Only views in
                // lexical scope can be referenced by their unqualified name, and if several of our views are in scope,
                // or the name could refer to something other than a view, such as a function that builds a view, we
                // don't know what this is
                let visibleCandidates = candidates.filter { isVisible($0, from: referencingName) && isAccessible($0, from: referencingName) }
                return visibleCandidates.count == 1 && !isShadowed(name) && !isKotlinImported(name, referencedFrom: referencingName) && isOpaque(visibleCandidates[0], visiting: visiting)
            }
            // Other views are only eligible if they're SkipUI views we know are safe
            return ViewBodyShape.eligibleBuiltinBaseNames.contains(name) && !nativeTypeNames.contains(name) && isSkipUIView(name) && !isKotlinImported(name, referencedFrom: referencingName)
        }
        func isKotlinImported(_ name: String, referencedFrom referencingName: String) -> Bool {
            if rawKotlinNames.contains(name) {
                return true
            }
            guard let bodyFilePath = views[referencingName]?.bodyFilePath else {
                return false
            }
            return kotlinImportedNames[bodyFilePath]?.contains(name) == true
        }
        func isVisible(_ qualifiedName: String, from referencingName: String) -> Bool {
            guard let lastDot = qualifiedName.lastIndex(of: ".") else {
                // Declared at file scope
                return true
            }
            let enclosingName = String(qualifiedName[..<lastDot])
            return referencingName == enclosingName || referencingName.hasPrefix(enclosingName + ".")
        }
        func isAccessible(_ name: String, from referencingName: String) -> Bool {
            guard let privateFilePath = views[name]?.privateFilePath else {
                return true
            }
            return views[referencingName]?.bodyFilePath == privateFilePath
        }
        func isShadowed(_ name: String) -> Bool {
            guard let codebaseInfo else {
                return false
            }
            // Anything else with this name, such as a function, a member, or a view in another module, might be what the
            // name refers to
            return codebaseInfo.lookup(name: name).contains {
                ($0.declarationType != .structDeclaration && $0.declarationType != .extensionDeclaration) || $0.moduleName != codebaseInfo.moduleName
            }
        }
        func isSkipUIView(_ name: String) -> Bool {
            guard let codebaseInfo else {
                return true
            }
            // Including members, e.g. a static factory function with the same name as a SkipUI view
            let items = codebaseInfo.lookup(name: name)
            return !items.isEmpty && items.allSatisfy { $0.moduleName == Self.skipUIModuleName }
        }
        func isSkipUIModifier(_ name: String) -> Bool {
            guard !nativeModifierNames.contains(name) else {
                return false
            }
            guard let codebaseInfo else {
                return true
            }
            // Functions that could be called as a modifier on a view
            let viewTypeNames = ViewBodyShape.eligibleBuiltinBaseNames.union(["View"])
            let items = codebaseInfo.lookup(name: name).filter {
                $0.declarationType == .functionDeclaration && $0.declaringType.map { viewTypeNames.contains($0.name) } == true
            }
            guard !items.isEmpty && items.allSatisfy({ $0.moduleName == Self.skipUIModuleName }) else {
                return false
            }
            // A function with the same name in this module, e.g. a `padding()` function on one of our own views, could be
            // the one that's called
            return !codebaseInfo.lookup(name: name).contains { $0.declarationType == .functionDeclaration && $0.moduleName == codebaseInfo.moduleName }
        }
        eligibleViewNames = Set(views.keys.filter { isEligible($0) })
    }

    /// The given name without a standard module qualifier, e.g. `Swift.Identifiable`.
    private static func standardName(_ name: String) -> String {
        for prefix in ["Swift.", "SwiftUI.", "Foundation."] where name.hasPrefix(prefix) {
            return String(name.dropFirst(prefix.count))
        }
        return name
    }

    /// Whether raw Kotlin declares or replaces a type with the given unqualified name.
    func isDeclaredInRawKotlin(_ name: String) -> Bool {
        return rawKotlinTypeNames.contains(name) || rawKotlinNames.contains(name)
    }

    /// Whether the view with the given qualified name is marked to be scoped even when automatic scoping is off.
    func hasViewScopeDirective(_ name: String) -> Bool {
        return views[name]?.directive == .viewscope
    }
}

extension StatementExtras {
    /// Whether these extras include raw Kotlin, such as `SKIP INSERT` or `SKIP DECLARE`, that we can't analyze.
    ///
    /// Inserted annotations, such as `@OptIn(...)`, don't count.
    /// The raw Kotlin in these extras, other than inserted annotations.
    var rawKotlinCode: [String] {
        return directives.compactMap {
            switch $0 {
            case .replace(let code, _), .declaration(let code):
                return code
            case .insert(let code, _):
                return Self.isAnnotations(code) ? nil : code
            default:
                return nil
            }
        }
    }

    var hasRawKotlin: Bool {
        return directives.contains {
            switch $0 {
            case .replace, .declaration:
                return true
            case .insert(let code, _):
                return !Self.isAnnotations(code)
            default:
                return false
            }
        }
    }

    private static let annotationsRegex = try! NSRegularExpression(pattern: #"^\s*(@[A-Za-z_][A-Za-z0-9_.:]*(\((?:[^()]|\([^()]*\))*\))?\s*)+$"#)

    private static func isAnnotations(_ code: String) -> Bool {
        return annotationsRegex.firstMatch(in: code, range: NSRange(code.startIndex..., in: code)) != nil
    }
}
