@testable import SkipSyntax
import XCTest

final class ViewScopeTests: XCTestCase {
    /// The SkipUI API that the tests use, which a real build reads from SkipUI's exported codebase info.
    let skipUISwift = """
    import SwiftUI

    public protocol View {
        @ViewBuilder @MainActor var body: some View { get }
    }

    extension View {
        public func padding() -> some View {
        }
        public func background(_ color: Color) -> some View {
        }
        public func onTapGesture(perform action: () -> Void) -> some View {
        }
        public func tag(_ tag: Int) -> some View {
        }
        public func modifier(_ modifier: Any) -> some View {
        }
    }

    public protocol AndroidAutoScope {
    }

    public struct Color {
        public static let red = Color()
    }

    public struct VStack: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct HStack: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct ZStack: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct ScrollView: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct List: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct NavigationStack: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct Form: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct TabView: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct ViewThatFits: View {
        public init(@ViewBuilder content: () -> any View) {
        }
    }
    public struct GeometryReader: View {
        public init(@ViewBuilder content: (Any) -> any View) {
        }
    }
    public struct ComposeView: View {
        public init(content: (Any) -> Void) {
        }
    }

    public struct Text: View {
        public init(_ text: String) {
        }
    }

    public struct Button: View {
        public init(_ text: String, action: () -> Void) {
        }
    }

    public class EnvironmentValues {
    }

    extension EnvironmentValues {
        public var envvalue: Int {
            return 0
        }
    }
    """

    /// App code that the tests use.
    let supportingSwift = """
    import SwiftUI

    @Observable class Model {
        var name = ""
    }

    struct Item {
        var name = ""
    }

    protocol Titled {
        var title: String { get }
    }

    struct SupportingView: View {
        var body: some View {
            VStack {
            }
        }
    }

    struct SupportingTextView: View {
        var body: some View {
            Text("text")
        }
    }
    """

    /// Return SkipUI's exported codebase info, as dependent modules read it.
    private func skipUIModule(swift: String? = nil) throws -> CodebaseInfo.ModuleExport {
        let swift = swift ?? skipUISwift
        let codebaseInfo = CodebaseInfo(moduleName: "SkipUI")
        codebaseInfo.gather(from: SyntaxTree(source: Source(file: Source.FilePath(path: "SkipUI.swift"), content: swift)))
        codebaseInfo.prepareForUse()
        return try JSONDecoder().decode(CodebaseInfo.ModuleExport.self, from: JSONEncoder().encode(CodebaseInfo.ModuleExport(of: codebaseInfo)))
    }

    private func viewScopeTransformers(enabled: Bool) -> [KotlinTransformer] {
        let transformers = builtinKotlinTransformers()
        transformers.compactMap({ $0 as? KotlinSwiftUITransformer }).forEach { $0.isAutoViewScopeEnabled = enabled }
        return transformers
    }

    /// Return the qualified names of the views in the given Swift that are eligible for automatic scoping.
    private func eligibleViewNames(_ swift: String, supporting: String = "", dependencies: [CodebaseInfo.ModuleExport] = [], kotlinSource: String? = nil) throws -> Set<String> {
        var info = ViewScopeInfo()
        if let kotlinSource {
            info.gather(kotlinSource: kotlinSource)
        }
        let codebaseInfo = CodebaseInfo(moduleName: "App")
        codebaseInfo.dependentModules = [try skipUIModule()] + dependencies
        for (index, content) in [swift, supporting].enumerated() where !content.isEmpty {
            let syntaxTree = SyntaxTree(source: Source(file: Source.FilePath(path: "Source\(index).swift"), content: content))
            info.gather(from: syntaxTree)
            codebaseInfo.gather(from: syntaxTree)
        }
        codebaseInfo.prepareForUse()
        info.resolveEligibility(codebaseInfo: codebaseInfo)
        return info.eligibleViewNames
    }

    /// Return whether a view with the given body is eligible for automatic scoping.
    private func isEligible(body: String, supporting: String = "") throws -> Bool {
        let swift = """
        struct V: View {
            var body: some View {
                \(body)
            }
        }
        """
        return try eligibleViewNames(swift, supporting: supporting).contains("V")
    }

    /// Transpile the given Swift alongside `supportingSwift`, returning the Kotlin for the given Swift and the messages for
    /// all files.
    private func transpile(_ swift: String, skipUISwift: String? = nil, dependencies: [CodebaseInfo.ModuleExport] = [], transformers: [KotlinTransformer] = builtinKotlinTransformers()) async throws -> (kotlin: String, messages: [Message]) {
        let source = Source.FilePath(path: try tmpFile(named: "Source.swift", contents: swift).path)
        let support = Source.FilePath(path: try tmpFile(named: "Support.swift", contents: supportingSwift).path)
        let codebaseInfo = CodebaseInfo()
        codebaseInfo.dependentModules = [try skipUIModule(swift: skipUISwift)] + dependencies
        let transpiler = Transpiler(transpileFiles: [source, support], bridgeFiles: [], autoBridge: .public, isBridgeGatherEnabled: false, codebaseInfo: codebaseInfo, preprocessorSymbols: [], transformers: transformers)
        var kotlin = ""
        var messages: [Message] = []
        try await transpiler.transpile { transpilation in
            messages += transpilation.messages
            if transpilation.input.file == source && transpilation.outputType == .default {
                kotlin = transpilation.output.content
            }
        }
        return (kotlin, messages)
    }

    /// Return the Kotlin class declaration for the given name from the given transpiled Kotlin.
    private func kotlinClass(_ name: String, in kotlin: String) -> String {
        let lines = kotlin.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { $0.contains("class \(name)") }) else {
            return ""
        }
        let indentation = lines[start].prefix { $0 == " " }
        let end = lines[(start + 1)...].firstIndex { $0 == indentation + "}" } ?? lines.count - 1
        return lines[start...end].joined(separator: "\n")
    }

    func testEligibleBodies() throws {
        XCTAssertTrue(try isEligible(body: "VStack { Text(\"a\"); Text(\"b\") }"))
        XCTAssertTrue(try isEligible(body: "VStack { Text(\"a\") }.padding().background(Color.red).onTapGesture { }"))
        XCTAssertTrue(try isEligible(body: "return HStack { }"))
        XCTAssertTrue(try isEligible(body: "let x = 1\nlet _ = print(x)\nZStack { }"))
        XCTAssertTrue(try isEligible(body: "if flag { ScrollView { } } else if other { List { } } else { NavigationStack { } }"))
        XCTAssertTrue(try isEligible(body: "switch value { case 1: Form { }; default: TabView { } }"))
        XCTAssertTrue(try isEligible(body: "flag ? VStack { } : VStack { }"))
        XCTAssertTrue(try isEligible(body: "(GeometryReader { _ in Text(\"a\") })"))
        XCTAssertTrue(try isEligible(body: "ComposeView { _ in }"))
        XCTAssertTrue(try isEligible(body: "ViewThatFits { Text(\"a\"); Text(\"b\") }"))
    }

    func testIneligibleBodies() throws {
        XCTAssertFalse(try isEligible(body: "Text(\"a\")"))
        XCTAssertFalse(try isEligible(body: "Text(\"a\").padding()"))
        XCTAssertFalse(try isEligible(body: "Button(\"a\") { }"))
        XCTAssertFalse(try isEligible(body: "Label(\"a\", systemImage: \"star\")"))
        XCTAssertFalse(try isEligible(body: "Image(systemName: \"star\")"))
        XCTAssertFalse(try isEligible(body: "Spacer()"))
        XCTAssertFalse(try isEligible(body: "EmptyView()"))
        XCTAssertFalse(try isEligible(body: "Group { VStack { } }"))
        XCTAssertFalse(try isEligible(body: "ForEach(items) { _ in VStack { } }"))
        XCTAssertFalse(try isEligible(body: "Section { VStack { } }"))
        XCTAssertFalse(try isEligible(body: "LazyVStack { }"))
        XCTAssertFalse(try isEligible(body: "NavigationLink(\"a\") { VStack { } }"))
        XCTAssertFalse(try isEligible(body: "Rectangle()"))
        XCTAssertFalse(try isEligible(body: "if flag { VStack { } }"))
        XCTAssertFalse(try isEligible(body: "switch value { case 1: VStack { }; default: EmptyView() }"))
        XCTAssertFalse(try isEligible(body: "VStack { }\nVStack { }"))
        XCTAssertFalse(try isEligible(body: "VStack { }.tag(1)"))
        XCTAssertFalse(try isEligible(body: "VStack { }.padding().id(1).padding()"))
        XCTAssertFalse(try isEligible(body: "VStack { }.listRowBackground(Color.red)"))
        XCTAssertFalse(try isEligible(body: "VStack { }.swipeActions { }"))
        XCTAssertFalse(try isEligible(body: "VStack { }.transition(.opacity)"))
        XCTAssertFalse(try isEligible(body: "VStack { }.disabled(true)"))
        XCTAssertFalse(try isEligible(body: "content"))
        XCTAssertFalse(try isEligible(body: "content.padding()"))
        XCTAssertFalse(try isEligible(body: "makeContent()"))
        XCTAssertFalse(try isEligible(body: "// SKIP INSERT: val x = 1\nVStack { }"))
        // Views from other modules aren't known to be eligible
        XCTAssertFalse(try isEligible(body: "OtherModuleView()"))
    }

    func testUserViewBases() throws {
        let views = """
        struct ContainerView: View {
            var body: some View {
                VStack { }
            }
        }
        struct TextView: View {
            var body: some View {
                Text("a")
            }
        }
        struct ChainView: View {
            var body: some View {
                ContainerView().padding()
            }
        }
        """
        // A view whose body is one of our views is eligible if that view is, including across files
        XCTAssertTrue(try isEligible(body: "ContainerView().padding()", supporting: views))
        XCTAssertTrue(try isEligible(body: "ChainView()", supporting: views))
        XCTAssertTrue(try isEligible(body: "if flag { ContainerView() } else { ScrollView { } }", supporting: views))
        XCTAssertFalse(try isEligible(body: "TextView()", supporting: views))
        XCTAssertFalse(try isEligible(body: "if flag { ContainerView() } else { TextView() }", supporting: views))

        // A body declared in an extension
        XCTAssertEqual(try eligibleViewNames("""
        struct V: View {
        }
        extension V {
            var body: some View {
                VStack { }
            }
        }
        """), ["V"])

        // Nested views are identified by their qualified names. A body that refers to a name that several views share
        // isn't eligible, because we don't know which view it is
        XCTAssertEqual(try eligibleViewNames("""
        struct A {
            struct Row: View {
                var body: some View {
                    VStack { }
                }
            }
        }
        struct B {
            struct Row: View {
                var body: some View {
                    Text("a")
                }
            }
        }
        struct C: View {
            var body: some View {
                Row()
            }
        }
        struct D {
            struct Cell: View {
            }
        }
        extension D.Cell {
            var body: some View {
                HStack { }
            }
        }
        """), ["A.Row", "D.Cell"])

        // Recursive bases aren't eligible
        XCTAssertEqual(try eligibleViewNames("""
        struct A: View {
            var body: some View {
                B()
            }
        }
        struct B: View {
            var body: some View {
                A()
            }
        }
        """), [])

        // Only views with a View body
        XCTAssertEqual(try eligibleViewNames("""
        struct T: ToolbarContent {
            var body: some ToolbarContent {
                VStack { }
            }
        }
        """), [])
    }

    func testModifiersAndBasesMustBeSkipUIs() throws {
        let supporting = """
        extension View {
            func card() -> some View {
                padding()
            }
        }
        func HStack(_ value: Int) -> some View {
            Text("a")
        }
        """
        XCTAssertTrue(try isEligible(body: "VStack { }.padding()", supporting: supporting))
        // A custom modifier could add views or modifiers that containers look for
        XCTAssertFalse(try isEligible(body: "VStack { }.card()", supporting: supporting))
        XCTAssertFalse(try isEligible(body: "VStack { }.modifier(MyModifier())", supporting: supporting))
        XCTAssertFalse(try isEligible(body: "VStack { }.unknownModifier()", supporting: supporting))
        XCTAssertFalse(try isEligible(body: "VStack { }.badgeProminence(.increased)", supporting: supporting))
        // A function that shadows a SkipUI view
        XCTAssertFalse(try isEligible(body: "HStack(1)", supporting: supporting))
        XCTAssertTrue(try isEligible(body: "ZStack { }", supporting: supporting))
    }

    func testDirectives() throws {
        XCTAssertEqual(try eligibleViewNames("""
        // SKIP @viewscope
        struct Forced: View {
            var body: some View {
                Text("a")
            }
        }
        // SKIP @noviewscope
        struct OptedOut: View {
            var body: some View {
                VStack { }
            }
        }
        struct OnOptedOut: View {
            var body: some View {
                OptedOut()
            }
        }
        struct OnForced: View {
            var body: some View {
                Forced()
            }
        }
        """), ["Forced", "OnOptedOut"], "A view's directive doesn't change what its body produces for the views that use it")

        // Directives on nested views with the same name don't affect each other
        XCTAssertEqual(try eligibleViewNames("""
        struct A {
            // SKIP @noviewscope
            struct Row: View {
                var body: some View {
                    VStack { }
                }
            }
        }
        struct B {
            // SKIP @viewscope
            struct Row: View {
                var body: some View {
                    Text("a")
                }
            }
        }
        """), ["B.Row"])
    }

    func testEligibleViewScopedByDefault() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V: View {
            let title: String
            let model: Model
            let action: () -> Void
            let optionalAction: (() -> Void)?
            @Binding var count: Int
            @Bindable var bindable: Model
            @State var state = 0
            @Environment(\\.envvalue) var envvalue
            var body: some View {
                VStack {
                    Text(title)
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue
        import skip.ui.isAndroidAutoScoped as skipUIIsAndroidAutoScoped

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View, skip.ui.AndroidAutoScope {
            internal val title: String
            internal val model: Model
            internal val action: () -> Unit
            internal val optionalAction: (() -> Unit)?
            internal var count: Int
                get() = _count.wrappedValue
                set(newValue) {
                    _count.wrappedValue = newValue
                }
            internal var _count: Binding<Int>
            internal var bindable: Model
                get() = _bindable.wrappedValue
                set(newValue) {
                    _bindable.wrappedValue = newValue
                }
            internal var _bindable: skip.ui.Bindable<Model>
            internal var state: Int
                get() = _state.wrappedValue
                set(newValue) {
                    _state.wrappedValue = newValue
                }
            internal var _state: skip.ui.State<Int>
            internal var envvalue: Int = 0
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext ->
                            Text(title).Compose(composectx)
                            ComposeResult.ok
                        }
                    }.Compose(composectx)
                }
            }

            @Composable
            @Suppress("UNCHECKED_CAST")
            override fun Evaluate(context: ComposeContext, options: Int): kotlin.collections.List<Renderable> {
                if (skipUIIsAndroidAutoScoped(this, options)) return super.Evaluate(context, options)

                val rememberedstate by rememberSaveable(stateSaver = context.stateSaver as Saver<skip.ui.State<Int>, Any>) { mutableStateOf(_state) }
                _state = rememberedstate

                this.envvalue = EnvironmentValues.shared.envvalue

                return super.Evaluate(context, options)
            }

            constructor(title: String, model: Model, action: () -> Unit, optionalAction: (() -> Unit)? = null, count: Binding<Int>, bindable: Model, state: Int = 0) {
                this.title = title
                this.model = model
                this.action = action
                this.optionalAction = optionalAction
                this._count = count
                this._bindable = skip.ui.Bindable(bindable)
                this._state = skip.ui.State(state)
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                val rhs = sameClass(this, other) ?: return false
                return this.title == rhs.title && this.model === rhs.model && this.action === rhs.action && this.optionalAction === rhs.optionalAction && this._count.isIdentical(to = rhs._count) && this._bindable.wrappedValue === rhs._bindable.wrappedValue
            }
        }
        """)
    }

    func testIneligibleViewGetsNoComparison() async throws {
        // A Text body can't be scoped, so the view gets neither the marker nor a comparison
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V: View {
            let title: String
            var body: some View {
                Text(title)
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext -> Text(title).Compose(composectx) }
            }

            constructor(title: String) {
                this.title = title
            }
        }
        """)
    }

    func testEquatableViewKeepsItsEquality() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V: View, Equatable {
            let id: Int
            let title: String
            var body: some View {
                VStack {
                }
            }
            static func ==(lhs: V, rhs: V) -> Bool {
                return lhs.id == rhs.id
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View, skip.ui.AndroidAutoScope {
            internal val id: Int
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }
            override fun equals(other: Any?): Boolean {
                if (other !is V) {
                    return false
                }
                val lhs = this
                val rhs = other
                return lhs.id == rhs.id
            }

            constructor(id: Int, title: String) {
                this.id = id
                this.title = title
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean = this == other
        }
        """)
    }

    func testGenericView() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V<Content: View, T>: View {
            @Binding var value: T
            let content: Content
            var body: some View {
                VStack {
                    content
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V<Content, T>: View, skip.ui.AndroidAutoScope where Content: View {
            internal var value: T
                get() = _value.wrappedValue.sref({ this.value = it })
                set(newValue) {
                    _value.wrappedValue = newValue.sref()
                }
            internal var _value: Binding<T>
            internal val content: Content
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext ->
                            content.Compose(composectx)
                            ComposeResult.ok
                        }
                    }.Compose(composectx)
                }
            }

            constructor(value: Binding<T>, content: Content) {
                this._value = value
                this.content = content.sref()
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                val rhs = sameClass(this, other) ?: return false
                return this._value.isIdentical(to = rhs._value) && this.content === rhs.content
            }
        }
        """)
    }

    func testEqualityComparisons() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V<T>: View {
            let other: Int
            let item: Item
            let names: [String]
            let titled: any Titled
            let model: Model
            let value: T
            @ScaledMetric var size = 10.0
            var body: some View {
                VStack {
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue
        import skip.lib.Array

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V<T>: View, skip.ui.AndroidAutoScope {
            internal val other: Int
            internal val item: Item
            internal val names: Array<String>
            internal val titled: Titled
            internal val model: Model
            internal val value: T
            internal val size: Double
                get() = _size.wrappedValue
            internal var _size: skip.ui.ScaledMetric<Double>
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }

            constructor(other: Int, item: Item, names: Array<String>, titled: Titled, model: Model, value: T, size: Double = 10.0) {
                this.other = other
                this.item = item.sref()
                this.names = names.sref()
                this.titled = titled.sref()
                this.model = model
                this.value = value.sref()
                this._size = skip.ui.ScaledMetric(wrappedValue = size)
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                val rhs = sameClass(this, other) ?: return false
                return this.other == rhs.other && this.item == rhs.item && this.names == rhs.names && this.titled === rhs.titled && this.model === rhs.model && this.value === rhs.value && this.size == rhs.size
            }
        }
        """)
    }

    func testNestedViews() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct A {
            // SKIP @noviewscope
            struct Row: View {
                var body: some View {
                    VStack {
                    }
                }
            }
        }
        struct B {
            struct Row: View {
                var body: some View {
                    VStack {
                    }
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class A {
            internal class Row: View {
                override fun body(): View {
                    return ComposeBuilder { composectx: ComposeContext ->
                        VStack { ->
                            ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                        }.Compose(composectx)
                    }
                }
            }
        }
        internal class B {
            internal class Row: View, skip.ui.AndroidAutoScope {
                override fun body(): View {
                    return ComposeBuilder { composectx: ComposeContext ->
                        VStack { ->
                            ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                        }.Compose(composectx)
                    }
                }

                override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                    @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                    val rhs = sameClass(this, other) ?: return false
                    return true
                }
            }
        }
        """)
    }

    func testHashFunctionKeepsEquality() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V: View {
            let title: String
            var body: some View {
                VStack {
                }
            }
            func hash(into hasher: inout Hasher) {
                hasher.combine(title)
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View, skip.ui.AndroidAutoScope {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }
            override fun hashCode(): Int {
                var hasher = Hasher()
                hash(into = InOut<Hasher>({ hasher }, { hasher = it }))
                return hasher.finalize()
            }
            internal fun hash(into: InOut<Hasher>) {
                val hasher = into
                hasher.value.combine(title)
            }

            constructor(title: String) {
                this.title = title
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean = this == other
        }
        """)
    }

    func testAutoViewScopeDisabled() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        struct V: View {
            let title: String
            var body: some View {
                VStack {
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }

            constructor(title: String) {
                this.title = title
            }
        }
        """, transformers: viewScopeTransformers(enabled: false))
    }

    func testViewScopeDirective() async throws {
        // Scopes the view even though auto scoping is off and the body isn't eligible
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        // SKIP @viewscope
        struct V: View {
            let title: String
            var body: some View {
                Text(title)
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View, skip.ui.AndroidAutoScope {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext -> Text(title).Compose(composectx) }
            }

            constructor(title: String) {
                this.title = title
            }

            override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                val rhs = sameClass(this, other) ?: return false
                return this.title == rhs.title
            }
        }
        """, transformers: viewScopeTransformers(enabled: false))
    }

    func testNoViewScopeDirective() async throws {
        try await check(dependentModules: [try skipUIModule()], supportingSwift: supportingSwift, swift: """
        import SwiftUI
        // SKIP @noviewscope
        struct V: View {
            let title: String
            var body: some View {
                VStack {
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }

            constructor(title: String) {
                this.title = title
            }
        }
        """)
    }

    func testViewScopeUnavailable() async throws {
        // Older SkipUI versions don't declare the AndroidAutoScope protocol. A protocol with the same name in another
        // module doesn't count
        try await check(dependentModules: [try skipUIModule(swift: skipUISwift.replacingOccurrences(of: "protocol AndroidAutoScope", with: "protocol OtherProtocol"))], supportingSwift: supportingSwift + "\nprotocol AndroidAutoScope {\n}\n", swift: """
        import SwiftUI
        struct V: View {
            let title: String
            var body: some View {
                VStack {
                }
            }
        }
        """, kotlin: """
        import androidx.compose.runtime.Composable
        import androidx.compose.runtime.getValue
        import androidx.compose.runtime.mutableStateOf
        import androidx.compose.runtime.remember
        import androidx.compose.runtime.saveable.Saver
        import androidx.compose.runtime.saveable.rememberSaveable
        import androidx.compose.runtime.setValue

        import skip.ui.*
        import skip.foundation.*
        import skip.model.*
        internal class V: View {
            internal val title: String
            override fun body(): View {
                return ComposeBuilder { composectx: ComposeContext ->
                    VStack { ->
                        ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
                    }.Compose(composectx)
                }
            }

            constructor(title: String) {
                this.title = title
            }
        }
        """)
    }

    func testUnresolvedPropertyTypes() async throws {
        // Types we can't resolve, such as Kotlin types in `#if SKIP` blocks, could be Kotlin value classes, which don't
        // allow identity comparisons, and their `equals` could ignore what the view displays. So we don't generate
        // equality for these views, leaving them with identity equality
        let (kotlin, messages) = try await transpile("""
        import SwiftUI
        #if SKIP
        typealias AndroidColor = androidx.compose.ui.graphics.Color
        #endif
        struct ScopedInterop: View {
            #if SKIP
            let color: AndroidColor
            let spacing: androidx.compose.ui.unit.Dp?
            #endif
            var body: some View {
                VStack {
                }
            }
        }
        struct TextInterop: View {
            #if SKIP
            let color: AndroidColor
            #endif
            var body: some View {
                Text("a")
            }
        }
        struct ResolvedView: View {
            let item: Item
            let model: Model
            let action: () -> Void
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertEqual(messages.map(\.formattedMessage), [])
        for name in ["ScopedInterop", "TextInterop"] {
            let kotlinClass = kotlinClass(name, in: kotlin)
            XCTAssertFalse(kotlinClass.isEmpty, name)
            XCTAssertFalse(kotlinClass.contains("fun androidAutoScopeInputsEqual"), kotlinClass)
        }
        // Scoped with identity equality, because its body is eligible
        XCTAssertTrue(kotlinClass("ScopedInterop", in: kotlin).contains("AndroidAutoScope"), kotlin)
        let resolvedClass = kotlinClass("ResolvedView", in: kotlin)
        XCTAssertTrue(resolvedClass.contains("skip.ui.AndroidAutoScope"), resolvedClass)
        XCTAssertTrue(resolvedClass.contains("return this.item == rhs.item && this.model === rhs.model && this.action === rhs.action"), resolvedClass)
    }

    func testRawKotlin() async throws {
        // Raw Kotlin could declare its own equality or rename properties that generated equality would reference
        let (kotlin, messages) = try await transpile("""
        import SwiftUI
        struct CustomEquals: View {
            let title: String
            // SKIP DECLARE: override fun equals(other: Any?): Boolean
            func androidEquality(_ other: Any?) -> Bool {
                return false
            }
            var body: some View {
                VStack {
                }
            }
        }
        struct CustomPropertyDeclaration: View {
            // SKIP DECLARE: val differentName = 42
            let id: Int = 42
            var body: some View {
                VStack {
                }
            }
        }
        struct InsertedMember: View {
            let title: String
            // SKIP INSERT: override fun hashCode(): Int = title.hashCode()
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertEqual(messages.map(\.formattedMessage), [])
        for name in ["CustomEquals", "CustomPropertyDeclaration", "InsertedMember"] {
            let kotlinClass = kotlinClass(name, in: kotlin)
            XCTAssertFalse(kotlinClass.isEmpty, name)
            XCTAssertFalse(kotlinClass.contains("AndroidAutoScope"), kotlinClass)
            XCTAssertFalse(kotlinClass.contains("hashCode(): Int = \"\(name)\""), kotlinClass)
        }
        XCTAssertEqual(kotlinClass("CustomEquals", in: kotlin).components(separatedBy: "fun equals").count, 2)
    }

    func testFunctionsAndNestedViewsInScope() throws {
        // A function that builds a view isn't a view, even if a view elsewhere shares its name, and could return a view
        // with modifiers that containers look for
        XCTAssertEqual(try eligibleViewNames("""
        enum Unrelated {
            struct Row: View {
                var body: some View {
                    VStack { }
                }
            }
        }
        func Row() -> some View {
            VStack { }.tag(42)
        }
        struct PickerOption: View {
            var body: some View {
                Row()
            }
        }
        """), ["Unrelated.Row"])

        // A nested view can only be referenced by its unqualified name from within the type that encloses it
        XCTAssertEqual(try eligibleViewNames("""
        struct A {
            struct Row: View {
                var body: some View {
                    VStack { }
                }
            }
            struct Inner: View {
                var body: some View {
                    Row()
                }
            }
        }
        extension A {
            struct InExtension: View {
                var body: some View {
                    Row().padding()
                }
            }
        }
        struct Outside: View {
            var body: some View {
                Row()
            }
        }
        """), ["A.Row", "A.Inner", "A.InExtension"])
    }

    func testViewScopeUnavailableWarnsOnceForExplicitOptIn() async throws {
        let (_, messages) = try await transpile("""
        import SwiftUI
        struct V: View {
            var body: some View {
                VStack {
                }
            }
        }
        struct W: View {
            var body: some View {
                HStack {
                }
            }
        }
        struct T: View {
            var body: some View {
                Text("a")
            }
        }
        """, skipUISwift: skipUISwift.replacingOccurrences(of: "protocol AndroidAutoScope", with: "protocol OtherProtocol"), transformers: viewScopeTransformers(enabled: true))
        XCTAssertEqual(messages.count, 1, messages.map(\.formattedMessage).joined(separator: "\n"))
    }
    func testNamesThatShadowSkipUI() throws {
        // A local closure, a static factory, or a function in this module might be what a SkipUI name refers to
        XCTAssertFalse(try isEligible(body: """
        let VStack = { (content: () -> any View) in Text("a").tag(1) }
        VStack { }
        """))
        XCTAssertEqual(try eligibleViewNames("""
        enum Factory {
            static func VStack(@ViewBuilder content: () -> any View) -> some View {
                Text("a").tag(1)
            }
        }
        struct V: View {
            var body: some View {
                VStack { }
            }
        }
        """), [])
        XCTAssertEqual(try eligibleViewNames("""
        struct Row: View {
            var body: some View {
                VStack { }
            }
            func padding() -> some View {
                self.tag(1)
            }
        }
        struct V: View {
            var body: some View {
                Row().padding()
            }
        }
        """), ["Row"])
    }

    func testPrivateViewsAndOtherModules() throws {
        // A private view is only visible within its own file
        XCTAssertEqual(try eligibleViewNames("""
        private struct Row: View {
            var body: some View {
                VStack { }
            }
        }
        struct SameFile: View {
            var body: some View {
                Row()
            }
        }
        """, supporting: """
        struct OtherFile: View {
            var body: some View {
                Row()
            }
        }
        """), ["Row", "SameFile"])

        // A view with the same name in another module might be what the name refers to
        XCTAssertEqual(try eligibleViewNames("""
        private struct Text: View {
            var body: some View {
                VStack { }
            }
        }
        struct V: View {
            var body: some View {
                Text()
            }
        }
        """), ["Text"])
    }

    func testCustomEvaluation() throws {
        // A view that overrides SkipUI evaluation doesn't evaluate through its body
        XCTAssertEqual(try eligibleViewNames("""
        struct Custom: View {
            var body: some View {
                VStack { }
            }
            #if SKIP
            override func Evaluate(context: ComposeContext, options: Int) -> List<Renderable> {
                return listOf()
            }
            #endif
        }
        struct Annotated: View {
            var body: some View {
                VStack { }
            }
        }
        struct Wrapper: View {
            var body: some View {
                Custom()
            }
        }
        // SKIP DECLARE: class Declared: View
        struct Declared: View {
            var body: some View {
                VStack { }
            }
        }
        """), ["Annotated"])
    }

    func testRawKotlinImports() async throws {
        // Raw Kotlin can import Kotlin types under the names of Swift types
        var (kotlin, messages) = try await transpile("""
        import SwiftUI
        // SKIP INSERT: import androidx.compose.ui.unit.Dp as Model
        struct V: View {
            let model: Model
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertEqual(messages.map(\.formattedMessage), [])
        XCTAssertFalse(kotlinClass("V", in: kotlin).contains("AndroidAutoScope"), "Raw Kotlin on the view itself makes it ineligible: \(kotlin)")
        XCTAssertFalse(kotlinClass("V", in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)

        (kotlin, messages) = try await transpile("""
        import SwiftUI
        #if SKIP
        import androidx.compose.ui.unit.Model
        #endif
        struct V: View {
            let model: Model
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertTrue(kotlinClass("V", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(kotlinClass("V", in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)

        // Inserted annotations don't stop scoping
        (kotlin, messages) = try await transpile("""
        import SwiftUI
        // SKIP INSERT: @OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
        struct V: View {
            let model: Model
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertEqual(messages.map(\.formattedMessage), [])
        XCTAssertTrue(kotlinClass("V", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertTrue(kotlinClass("V", in: kotlin).contains("return this.model === rhs.model"), kotlin)
    }

    func testDeclaredEquatableViewWithState() async throws {
        // A raw declaration would drop the marker that the generated Evaluate checks
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        // SKIP DECLARE: internal class RawState: View, MutableStruct
        struct RawState: View, Equatable {
            @State var count = 0
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertFalse(kotlin.contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(kotlin.contains("isAndroidAutoScoped"), kotlin)
    }

    func testCustomEqualityInModuleIsNotCompared() async throws {
        // A hand-written == might compare only IDs, so the view wouldn't update when other properties change. And we can't
        // compare structs by identity, because Skip copies them on assignment. So the view keeps identity equality: its
        // scope re-evaluates with its parent, but still isolates its own updates
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct Record: Equatable {
            var id: Int
            var title: String
            static func ==(lhs: Record, rhs: Record) -> Bool {
                return lhs.id == rhs.id
            }
        }
        struct V: View {
            let record: Record
            let item: Item
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertTrue(kotlinClass("V", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(kotlinClass("V", in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)
    }

    func testCustomEqualityInOtherModulesIsNotCompared() async throws {
        // A model in a shared module whose == compares only IDs would leave the view stale. Skip's own modules' == are
        // trusted, e.g. for Date
        let shared = CodebaseInfo(moduleName: "Shared")
        shared.gather(from: SyntaxTree(source: Source(file: Source.FilePath(path: "Shared.swift"), content: """
        public struct Article: Equatable {
            public var id: Int
            public var title: String
            public static func ==(lhs: Article, rhs: Article) -> Bool {
                return lhs.id == rhs.id
            }
        }
        public struct Author: Equatable {
            public var name: String
        }
        """)))
        shared.prepareForUse()
        let dependency = try JSONDecoder().decode(CodebaseInfo.ModuleExport.self, from: JSONEncoder().encode(CodebaseInfo.ModuleExport(of: shared)))
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        import Shared
        struct ArticleRow: View {
            let article: Article
            var body: some View {
                VStack {
                }
            }
        }
        struct AuthorRow: View {
            let author: Author
            var body: some View {
                VStack {
                }
            }
        }
        struct TrustedRow: View {
            let trusted: Trusted
            var body: some View {
                VStack {
                }
            }
        }
        """, skipUISwift: skipUISwift + """

        public struct Trusted: Equatable {
            public var id: Int
            public static func ==(lhs: Trusted, rhs: Trusted) -> Bool {
                return lhs.id == rhs.id
            }
        }
        """, dependencies: [dependency])
        XCTAssertTrue(kotlinClass("ArticleRow", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(kotlinClass("ArticleRow", in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)
        XCTAssertTrue(kotlinClass("AuthorRow", in: kotlin).contains("return this.author == rhs.author"), kotlin)
        XCTAssertTrue(kotlinClass("TrustedRow", in: kotlin).contains("return this.trusted == rhs.trusted"), kotlin)
    }

    func testViewScopeUnavailableWarnsOnlyForViews() async throws {
        let (_, messages) = try await transpile("""
        import SwiftUI
        struct ALookalike {
            var body: some View {
                VStack {
                }
            }
        }
        // SKIP @viewscope
        struct V: View {
            var body: some View {
                VStack {
                }
            }
        }
        """, skipUISwift: skipUISwift.replacingOccurrences(of: "protocol AndroidAutoScope", with: "protocol OtherProtocol"))
        XCTAssertEqual(messages.count, 1, messages.map(\.formattedMessage).joined(separator: "\n"))
        XCTAssertTrue(messages.first?.formattedMessage.contains("Source.swift:9") == true, messages.map(\.formattedMessage).joined(separator: "\n"))
    }
    func testCollectionsOfReferences() async throws {
        // Skip copies collections on assignment, so they're never identical. Arrays of class instances compare their
        // elements by identity instead, and other collections of references leave the view with identity equality
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct Models: View {
            let models: [Model]
            var body: some View {
                VStack {
                }
            }
        }
        struct ModelsByName: View {
            let models: [String: Model]
            var body: some View {
                VStack {
                }
            }
        }
        struct OptionalModels: View {
            let models: [Model]?
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertTrue(kotlinClass("Models", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertTrue(kotlinClass("Models", in: kotlin).contains("""
            override fun androidAutoScopeInputsEqual(other: Any): Boolean {
                @Suppress("UNCHECKED_CAST") fun <T : Any> sameClass(view: T, other: Any): T? = if (view.javaClass == other.javaClass) other as T else null
                val rhs = sameClass(this, other) ?: return false
                val lhs_models = this.models
                val rhs_models = rhs.models
                return lhs_models.count == rhs_models.count && (0 until lhs_models.count).all { lhs_models[it] === rhs_models[it] }
            }
        """), kotlin)
        for name in ["ModelsByName", "OptionalModels"] {
            XCTAssertTrue(kotlinClass(name, in: kotlin).contains("AndroidAutoScope"), kotlin)
            XCTAssertFalse(kotlinClass(name, in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)
        }
    }
    func testPatternBindingsAndKotlinImportsShadowViews() throws {
        XCTAssertFalse(try isEligible(body: """
        let factory: (() -> AnyView)? = { AnyView(Text("Tagged").tag(1)) }
        if let VStack = factory {
            VStack()
        } else {
            HStack { }
        }
        """))
        XCTAssertFalse(try isEligible(body: """
        switch value {
        case .some(let VStack):
            VStack()
        default:
            HStack { }
        }
        """))
        XCTAssertEqual(try eligibleViewNames("""
        #if SKIP
        import fixture.VStack
        #endif
        struct V: View {
            var body: some View {
                VStack { }
            }
        }
        """), [])
    }

    func testInheritedEvaluation() throws {
        // A protocol extension could give a view a Kotlin Evaluate that doesn't go through its body
        XCTAssertEqual(try eligibleViewNames("""
        protocol CustomEvaluation {
        }
        extension CustomEvaluation {
            #if SKIP
            func Evaluate(context: ComposeContext, options: Int) -> List<Renderable> {
                return listOf()
            }
            #endif
        }
        protocol Harmless {
        }
        struct CustomOption: View, CustomEvaluation {
            var body: some View {
                VStack { }
            }
        }
        struct Wrapper: View {
            var body: some View {
                CustomOption()
            }
        }
        struct HarmlessView: View, Harmless, Identifiable {
            let id = 1
            var body: some View {
                VStack { }
            }
        }
        struct OtherModuleProtocol: View, UnknownProtocol {
            var body: some View {
                VStack { }
            }
        }
        """), ["HarmlessView"])
    }

    func testLazyProperties() async throws {
        // Generated equality mustn't initialize lazy properties, so the view keeps identity equality
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct V: View {
            let text: String
            lazy var unused: String = text.uppercased()
            var body: some View {
                VStack {
                }
            }
        }
        """)
        XCTAssertTrue(kotlinClass("V", in: kotlin).contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(kotlinClass("V", in: kotlin).contains("fun androidAutoScopeInputsEqual"), kotlin)
    }
    func testRawKotlinDeclarationsAndProtocols() throws {
        // Raw Kotlin at file scope could import or declare anything with these names
        XCTAssertEqual(try eligibleViewNames("""
        // SKIP INSERT: import fixture.taggedVStack as VStack
        import SwiftUI
        struct V: View {
            var body: some View {
                VStack { }
            }
        }
        """), [])

        // Protocol declarations can carry Kotlin hooks too, and our own protocols can share standard protocols' names
        XCTAssertEqual(try eligibleViewNames("""
        protocol P: View {
            // SKIP INSERT: override fun Evaluate(context: ComposeContext, options: Int): kotlin.collections.List<Renderable> = listOf()
            var title: String { get }
        }
        protocol Identifiable {
            #if SKIP
            func Render(context: ComposeContext)
            #endif
        }
        struct Conformer: P {
            let title = ""
            var body: some View {
                VStack { }
            }
        }
        struct TrailingInsert: View {
            var body: some View {
                VStack { }
            }
            // SKIP INSERT: override fun Evaluate(context: ComposeContext, options: Int): kotlin.collections.List<Renderable> = listOf()
        }
        struct Caller: View {
            var body: some View {
                Conformer()
            }
        }
        struct IdentifiableView: View, Identifiable {
            var body: some View {
                VStack { }
            }
        }
        """), [])
    }

    func testRawKotlinTypesInOtherFiles() async throws {
        // A type declared as a Kotlin value class can't be compared by identity
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        // SKIP DECLARE: @JvmInline value class Wrapped(val input: String)
        final class Wrapped {
        }
        struct Card: View {
            let wrapped: Wrapped
            let wrappedList: [Wrapped]
            var body: some View {
                VStack {
                }
            }
        }
        """)
        let card = kotlinClass("Card", in: kotlin)
        XCTAssertTrue(card.contains("AndroidAutoScope"), kotlin)
        XCTAssertFalse(card.contains("fun androidAutoScopeInputsEqual"), kotlin)
    }

    func testPropertyNamedLikeSkipPackage() async throws {
        // Generated code mustn't qualify names with `skip.`, which a property could shadow
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct V: View {
            let skip: Bool
            @State var count = 0
            var body: some View {
                VStack {
                }
            }
        }
        """)
        let v = kotlinClass("V", in: kotlin)
        XCTAssertTrue(v.contains("if (skipUIIsAndroidAutoScoped(this, options)) return super.Evaluate(context, options)"), v)
        XCTAssertTrue(kotlin.contains("import skip.ui.isAndroidAutoScoped as skipUIIsAndroidAutoScoped"), kotlin)
    }

    func testMembersThatCaptureGeneratedCalls() async throws {
        // Generated code calls SkipUI's isAndroidAutoScoped through an import alias, so nothing else with its name, such
        // as a member or a function in the module's package, can capture the call
        XCTAssertEqual(try eligibleViewNames("""
        struct ScopedProperty: View {
            let isAndroidAutoScoped: (Any, Int) -> Bool
            var body: some View {
                VStack { }
            }
        }
        struct Plain: View {
            var body: some View {
                VStack { }
            }
        }
        """), ["ScopedProperty", "Plain"])
        XCTAssertEqual(try eligibleViewNames("""
        func isAndroidAutoScoped(_ view: Any, options: Int) -> Bool {
            return false
        }
        struct Plain: View {
            var body: some View {
                VStack { }
            }
        }
        """), ["Plain"])

        // Array comparisons don't use scope functions such as `run`
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct V: View {
            let models: [Model]
            func run(_ block: () -> Bool) -> Int {
                return 0
            }
            var body: some View {
                VStack {
                }
            }
        }
        """)
        let v = kotlinClass("V", in: kotlin)
        XCTAssertTrue(v.contains("val lhs_models = this.models"), v)
        XCTAssertFalse(v.contains("run {"), v)
    }

    func testStandardProtocolNamesFromOtherModules() throws {
        // A dependency's protocol with a standard name could give a view its own Evaluate
        let codebaseInfo = CodebaseInfo(moduleName: "Dependency")
        codebaseInfo.gather(from: SyntaxTree(source: Source(file: Source.FilePath(path: "Dependency.swift"), content: """
        public protocol Identifiable {
        }
        """)))
        codebaseInfo.prepareForUse()
        let dependency = try JSONDecoder().decode(CodebaseInfo.ModuleExport.self, from: JSONEncoder().encode(CodebaseInfo.ModuleExport(of: codebaseInfo)))
        let swift = """
        struct V: View, Identifiable {
            let id = 1
            var body: some View {
                VStack { }
            }
        }
        """
        XCTAssertEqual(try eligibleViewNames(swift), ["V"])
        XCTAssertEqual(try eligibleViewNames(swift, dependencies: [dependency]), [])

        // So could a typealias with a standard name. A qualified standard name is fine
        XCTAssertEqual(try eligibleViewNames(swift + """

        protocol TaggedRow {
        }
        typealias Identifiable = TaggedRow
        """), [])
        XCTAssertEqual(try eligibleViewNames("""
        struct V: View, Swift.Identifiable {
            let id = 1
            var body: some View {
                VStack { }
            }
        }
        """), ["V"])
    }

    func testHandWrittenKotlinShadowsSkipUI() throws {
        // A hand-written Kotlin file in the module's package can declare a function that hides a SkipUI view
        let swift = """
        struct V: View {
            var body: some View {
                VStack { }
            }
        }
        struct H: View {
            var body: some View {
                HStack { }
            }
        }
        """
        XCTAssertEqual(try eligibleViewNames(swift), ["V", "H"])
        XCTAssertEqual(try eligibleViewNames(swift, kotlinSource: """
        package app.module

        import skip.ui.*

        fun VStack(content: () -> View): View = Text("Tagged").tag(2)
        """), ["H"])
        XCTAssertEqual(try eligibleViewNames(swift, kotlinSource: """
        fun `HStack`(content: () -> View): View = Text("Tagged").tag(2)
        """), ["V"])

        // Or an interface with a standard protocol name, which could declare its own Evaluate
        XCTAssertEqual(try eligibleViewNames("""
        struct I: View, Identifiable {
            let id = 1
            var body: some View {
                VStack { }
            }
        }
        """, kotlinSource: """
        interface Identifiable<ID> : View {
        }
        """), [])
    }

    func testViewPropertiesAndGenericNames() async throws {
        // A view's body could read another view's state, which that view's scope comparison leaves out, so views compare
        // by identity, and collections of views aren't values. The comparison doesn't name the view's type, which a
        // generic parameter or nested type with the same name would hide
        let (kotlin, _) = try await transpile("""
        import SwiftUI
        struct Child: View {
            @State var title: String
            var body: some View {
                VStack {
                }
            }
        }
        struct Reader: View {
            let child: Child
            let any: any View
            let anys: [any View]
            var body: some View {
                VStack {
                }
            }
        }
        struct Card<Card>: View {
            let value: Card
            var body: some View {
                VStack {
                }
            }
        }
        struct Nested: View {
            struct Nested {
            }
            let value: Int
            var body: some View {
                VStack {
                }
            }
        }
        struct Children: View {
            let children: [Child]
            var body: some View {
                VStack {
                }
            }
        }
        struct Pair: View {
            let pair: (any View, Int)
            var body: some View {
                VStack {
                }
            }
        }
        """)
        let reader = kotlinClass("Reader", in: kotlin)
        XCTAssertTrue(reader.contains("return this.child === rhs.child && this.any === rhs.any && lhs_anys.count == rhs_anys.count"), reader)
        XCTAssertTrue(kotlinClass("Card", in: kotlin).contains("val rhs = sameClass(this, other) ?: return false"), kotlin)
        XCTAssertTrue(kotlinClass("Card", in: kotlin).contains("return this.value === rhs.value"), kotlin)
        XCTAssertTrue(kotlinClass("Nested", in: kotlin).contains("return this.value == rhs.value"), kotlin)
        for name in ["Children", "Pair"] {
            let view = kotlinClass(name, in: kotlin)
            XCTAssertTrue(view.contains("AndroidAutoScope"), view)
            XCTAssertFalse(view.contains("fun androidAutoScopeInputsEqual"), view)
        }
    }
}

extension ViewScopeTests {
    private func bridge(_ swift: String, auto: Bool? = nil, fullGather: Bool = false, runtime: String? = nil, modelSource: String? = nil) async throws -> (kotlin: String, swift: String, messages: [Message]) {
        let source = Source.FilePath(path: try tmpFile(named: "Native.swift", contents: "import SwiftUI\n" + swift).path)
        let info = CodebaseInfo(moduleName: "App")
        info.dependentModules = [try skipUIModule(swift: runtime)]
        let transformers = (auto.map { viewScopeTransformers(enabled: $0) } ?? builtinKotlinTransformers()) + [KotlinBridgeTransformer()]
        var sources = [source]
        if let modelSource {
            sources.append(Source.FilePath(path: try tmpFile(named: "Model.swift", contents: modelSource).path))
        }
        let transpiler = Transpiler(packageName: "app.test", transpileFiles: [], bridgeFiles: sources, autoBridge: .public, isBridgeGatherEnabled: fullGather, codebaseInfo: info, transformers: transformers)
        var kotlin = ""
        var native = ""
        var messages: [Message] = []
        try await transpiler.transpile { result in
            messages += result.messages
            if result.outputType == .default {
                kotlin += result.output.content
            } else if result.outputType == .bridgeFromSwift {
                native += result.output.content
            }
        }
        return (kotlin, native, messages)
    }

    func testFuseScope() async throws {
        for full in [false, true] {
            let result = try await bridge("""
            struct Child: View {
                let title: String
                var count: Int
                @State private var local = 0
                @Environment(\\.isEnabled) private var enabled
                var body: some View { VStack { Text(title) } }
            }
            """, fullGather: full)
            let kotlin = result.kotlin
            XCTAssertTrue(kotlin.contains("skip.ui.AndroidAutoScope"), kotlin)
            XCTAssertTrue(kotlin.contains("other is Child && Swift_scopeInputsEqual(Swift_peer, other.Swift_peer, other)"))
            XCTAssertTrue(kotlin.contains("return Swift_peer == other.Swift_peer()"))
            XCTAssertFalse(kotlin.contains("@androidx.compose.runtime.Stable"))
            let check = try XCTUnwrap(kotlin.range(of: "if (skip.ui.isAndroidAutoScoped(this, options)) return super.Evaluate(context, options)"))
            for sync in ["rememberSaveable", "Swift_initEnvironment_enabled"] {
                XCTAssertLessThan(check.lowerBound, try XCTUnwrap(kotlin.range(of: sync)).lowerBound)
            }
            XCTAssertTrue(result.swift.contains("Java_app_test_Child_Swift_1scopeInputsEqual"), result.swift)
            XCTAssertTrue(result.swift.contains("a.value.title == b.value.title && a.value.count == b.value.count"))
            for name in ["local", "enabled"] {
                XCTAssertTrue(result.swift.contains("Java_bridgedProperty(self, \"_\(name)\")"))
                XCTAssertFalse(result.swift.contains("a.value.\(name)"))
            }
        }
    }

    func testFuseCalendarInputs() async throws {
        let runtime = skipUISwift + "\nextension View { public func frame(height: CGFloat) -> some View {} }"
        let result = try await bridge("""
        struct Layout { let frame: CGRect }
        struct DateCellState: Equatable { let selected: Bool }
        @Observable final class CalendarModel { var day = 0 }
        struct DateCell: View {
            let state: DateCellState
            var body: some View { VStack {} }
        }
        struct CalendarRow: View {
            let model: CalendarModel
            let row: Int
            var body: some View {
                let day = model.day
                let height = 42
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \\.self) { i in
                        DateCell(state: DateCellState(selected: day == i))
                    }
                }.frame(height: height)
            }
        }
        """, runtime: runtime)
        for name in ["DateCell", "CalendarRow"] {
            XCTAssertTrue(kotlinClass(name, in: result.kotlin).contains("AndroidAutoScope"), name)
        }
        XCTAssertTrue(result.swift.contains("a.value.state == b.value.state"))
        XCTAssertTrue(result.swift.contains("a.value.model === b.value.model && a.value.row == b.value.row"))
    }

    func testFuseInputInUnbridgedFile() async throws {
        let child = "struct Child: View { let state: CellState\n var body: some View { VStack {} } }"
        let model = "struct CellState: Equatable { let selected: Bool }"
        let result = try await bridge(child, modelSource: model)
        XCTAssertTrue(result.swift.contains("a.value.state == b.value.state"))
        let custom = try await bridge(model + "\n" + child, modelSource: "extension CellState { static func ==(a: Self, b: Self) -> Bool { true } }")
        XCTAssertFalse(custom.swift.contains("scopeInputsEqual"))
    }

    func testFuseUntrustedEquality() async throws {
        for declaration in [
            "protocol Keyed {}\nstruct Model: Keyed, Equatable {}",
            "#if SKIP\nstruct Model: Equatable {}\n#else\nstruct Model {}\n#endif",
            "@Observable class Model { @ObservationIgnored var title = 0 }",
            "struct Model: Equatable {}\nfunc ==(a: Model, b: Model) -> Bool { true }",
            "class Model: Equatable { static func ==(a: Model, b: Model) -> Bool { true } }",
            "struct Model: Equatable { static func ==(a: Model, b: Model) -> Bool { true } }",
            "struct Model: Equatable {}\nextension Model { static func ==(a: Model, b: Model) -> Bool { true } }",
            "struct Model: Equatable {}\nstruct Other { typealias Model = String }"
        ] {
            let result = try await bridge("""
            \(declaration)
            struct Child: View {
                let model: Model
                var body: some View { VStack {} }
            }
            """)
            XCTAssertFalse(result.swift.contains("scopeInputsEqual"), declaration)
        }
    }

    func testFuseScopeFallbacks() async throws {
        for field in ["let action: () -> Void", "@Binding var flag: Bool", "private let secret = 1", "let model: Model", "let tuple: (Int, Int)", "let number: Double"] {
            let result = try await bridge("struct Child: View { \(field)\n var body: some View { VStack {} } }")
            XCTAssertTrue(result.kotlin.contains("skip.ui.AndroidAutoScope"), field)
            XCTAssertFalse(result.kotlin.contains("androidAutoScopeInputsEqual"), field)
            XCTAssertFalse(result.swift.contains("scopeInputsEqual"), field)
        }
    }

    func testFuseGatherDoesNotResolveUnbridgedAliases() async throws {
        // SkipSwiftUI's AnyGesture uses the generic parameter as the associated type.
        // Resolving the alias against itself would recurse during the extra gather pass.
        let result = try await bridge("""
        struct AnyGesture<Value> {}
        extension AnyGesture: Gesture {
            typealias Value = Value
        }
        struct Child: View { var body: some View { VStack {} } }
        """)
        XCTAssertTrue(result.kotlin.contains("other is Child"))
    }

    func testFuseScopeConfiguration() async throws {
        let child = "struct Child: View { var body: some View { VStack {} } }"
        let forced = try await bridge("// SKIP @viewscope\n" + child, auto: false)
        XCTAssertTrue(forced.kotlin.contains("androidAutoScopeInputsEqual(other: Any): Boolean = other is Child"))
        XCTAssertFalse(forced.swift.contains("scopeInputsEqual"))
        let off = try await bridge(child, auto: false)
        let legacy = skipUISwift.replacingOccurrences(of: "AndroidAutoScope", with: "Missing")
        let old = try await bridge(child, runtime: legacy)
        XCTAssertFalse(old.messages.contains { $0.message.contains("does not support view scopes") })
        let requested = try await bridge(child, auto: true, runtime: legacy)
        XCTAssertTrue(requested.messages.contains { $0.message.contains("does not support view scopes") })
        let excluded = try await bridge("""
        // SKIP @noviewscope
        \(child)
        struct Label: View { var body: some View { Text("hello") } }
        struct Generic<T>: View { let t: T; var body: some View { VStack {} } }
        """)
        for result in [off, old, requested, excluded] {
            XCTAssertFalse(result.kotlin.contains("AndroidAutoScope"))
        }
    }

    func testFuseConditionalBodyAndShadowedInput() async throws {
        let result = try await bridge("""
        struct Conditional: View {
            var body: some View {
                #if SKIP
                VStack {}
                #else
                Text("visible to the container")
                #endif
            }
        }
        struct Child: View {
            typealias Int = Model
            let value: Int
            var body: some View { VStack {} }
        }
        """)
        XCTAssertFalse(kotlinClass("Conditional", in: result.kotlin).contains("AndroidAutoScope"))
        XCTAssertTrue(kotlinClass("Child", in: result.kotlin).contains("AndroidAutoScope"))
        XCTAssertFalse(result.swift.contains("scopeInputsEqual"))
    }

    func testFuseStackWithTextGrandchild() async throws {
        let result = try await bridge("""
        struct Child: View {
            let title: String
            var body: some View {
                let _ = print("Child.body")
                VStack { Text(title); Grandchild() }
            }
        }
        struct Grandchild: View {
            var body: some View {
                let _ = print("Grandchild.body")
                Text("Grandchild")
            }
        }
        """)
        let child = kotlinClass("Child", in: result.kotlin)
        XCTAssertTrue(child.contains("androidAutoScopeInputsEqual"))
        XCTAssertFalse(child.contains("override fun Evaluate"))
        XCTAssertTrue(result.swift.contains("a.value.title == b.value.title"))
        let grandchild = kotlinClass("Grandchild", in: result.kotlin)
        XCTAssertTrue(grandchild.contains("override fun body()"))
        XCTAssertFalse(grandchild.contains("AndroidAutoScope"))
    }

    func testFuseUnbridgedOverloads() async throws {
        for source in [
            "struct Inner: View { var padding: () -> Text = { Text() }\nvar body: some View { VStack {} } }\nstruct V: View { var body: some View { Inner().padding() } }",
            "extension View { var padding: () -> Text { { Text() } } }\nstruct V: View { var body: some View { VStack {}.padding() } }",
            "extension View { func padding(_ s: Size) -> some View { self.tag(1) } }\nstruct V: View { var body: some View { VStack {}.padding(.big) } }",
            "func VStack(_ title: String) -> some View { Text(title) }\nstruct V: View { var body: some View { VStack(\"Hi\") } }",
            "struct V: View { func VStack() -> some View { Text(\"Hi\") }\nvar body: some View { VStack() } }",
            "struct V: View { let VStack: () -> Text\nvar body: some View { VStack() } }"
        ] {
            let result = try await bridge(source)
            XCTAssertFalse(kotlinClass("V", in: result.kotlin).contains("AndroidAutoScope"), source)
        }
    }

    func testFuseNestedAndComputedProperties() async throws {
        for auto in [true, false] {
            let result = try await bridge("""
            struct Outer: View {
                \(auto ? "" : "// SKIP @viewscope")
                struct Inner: View {
                    let title: String
                    private var header: some View { Text(title) }
                    var length: Int { get { title.count } }
                    var body: some View { VStack { header } }
                }
                var body: some View { VStack { Inner(title: "Hello") } }
            }
            """)
            XCTAssertTrue(kotlinClass("Inner", in: result.kotlin).contains("androidAutoScopeInputsEqual"), result.kotlin)
            XCTAssertTrue(result.swift.contains("a.value.title == b.value.title"))
        }
        let observed = try await bridge("struct V: View { var x: Int { didSet {} }\nvar body: some View { VStack {} } }")
        XCTAssertTrue(observed.kotlin.contains("AndroidAutoScope"))
        XCTAssertFalse(observed.kotlin.contains("androidAutoScopeInputsEqual"))
    }
}
