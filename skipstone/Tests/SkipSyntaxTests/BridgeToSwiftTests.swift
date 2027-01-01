import SkipSyntax
import XCTest

final class BridgeToSwiftTests: XCTestCase {
    private var transformers: [KotlinTransformer] {
        return builtinKotlinTransformers() + [KotlinBridgeTransformer()]
    }

    func testLetSupportedLiteral() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public let b = true
        #endif
        """, kotlin: """
        val b = true
        """, swiftBridgeSupport: """
        public let b = true
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let i = 1
        #endif
        """, kotlin: """
        val i = 1
        """, swiftBridgeSupport: """
        public let i: Int = 1
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let i: Int32 = 1
        #endif
        """, kotlin: """
        val i: Int = 1
        """, swiftBridgeSupport: """
        public let i: Int32 = 1
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let d = 5.0
        #endif
        """, kotlin: """
        val d = 5.0
        """, swiftBridgeSupport: """
        public let d: Double = 5.0
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let d: Double = 5
        #endif
        """, kotlin: """
        val d: Double = 5.0
        """, swiftBridgeSupport: """
        public let d: Double = 5
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let d: Double? = nil
        #endif
        """, kotlin: """
        val d: Double? = null
        """, swiftBridgeSupport: """
        public let d: Double? = nil
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let d: Double? = 5
        #endif
        """, kotlin: """
        val d: Double? = 5.0
        """, swiftBridgeSupport: """
        public let d: Double? = 5
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let f = Float(1)
        #endif
        """, kotlin: """
        val f = 1f
        """, swiftBridgeSupport: """
        public let f: Float = 1
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let s = "Hello"
        #endif
        """, kotlin: """
        val s = "Hello"
        """, swiftBridgeSupport: """
        public let s = "Hello"
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let l = Int64(1)
        #endif
        """, kotlin: """
        val l = 1L
        """, swiftBridgeSupport: """
        public let l: Int64 = 1
        """, transformers: transformers)
    }

    func testLetUnsupportedLiteral() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public let s = "ab\\(1 + 1)c"
        #endif
        """, kotlin: """
        val s = "ab${1 + 1}c"
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var s: String {
            get {
                return jniContext {
                    let value_java: String = try! Java_SourceKt.callStatic(method: Java_get_s_methodID, options: [], args: [])
                    return value_java
                }
            }
        }
        private let Java_get_s_methodID = Java_SourceKt.getStaticMethodID(name: "getS", sig: "()Ljava/lang/String;")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let b: Bool? = true
        #endif
        """, kotlin: """
        val b: Boolean? = true
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var b: Bool? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_b_methodID, options: [], args: [])
                    return Bool?.fromJavaObject(value_java, options: [])
                }
            }
        }
        private let Java_get_b_methodID = Java_SourceKt.getStaticMethodID(name: "getB", sig: "()Ljava/lang/Boolean;")!
        """, transformers: transformers)
    }

    func testLetNonLiteral() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public let i = 1 + 1
        #endif
        """, kotlin: """
        val i = 1 + 1
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return Int(value_java)
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public let i = Int64(1 + 1)
        #endif
        """, kotlin: """
        val i = Long(1 + 1)
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int64 {
            get {
                return jniContext {
                    let value_java: Int64 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return value_java
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()J")!
        """, transformers: transformers)
    }

    func testStoredVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i = 1
        #endif
        """, kotlin: """
        var i = 1
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return Int(value_java)
                }
            }
            set {
                jniContext {
                    let value_java = Int32(newValue).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_i_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        private let Java_set_i_methodID = Java_SourceKt.getStaticMethodID(name: "setI", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testIsNamingVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var isMatch = false
        #endif
        """, kotlin: """
        var isMatch = false
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var isMatch: Bool {
            get {
                return jniContext {
                    let value_java: Bool = try! Java_SourceKt.callStatic(method: Java_get_isMatch_methodID, options: [], args: [])
                    return value_java
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_isMatch_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_isMatch_methodID = Java_SourceKt.getStaticMethodID(name: "isMatch", sig: "()Z")!
        private let Java_set_isMatch_methodID = Java_SourceKt.getStaticMethodID(name: "setMatch", sig: "(Z)V")!
        """, transformers: transformers)
    }

    func testNoBridgeVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        // SKIP @nobridge
        public var i = 1
        @BridgeIgnored
        public var j = 1
        public let s = ""
        #endif
        """, kotlin: """
        var i = 1
        var j = 1
        val s = ""
        """, swiftBridgeSupport: """
        public let s = ""
        """, transformers: transformers)
    }

    func testPrivateVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        private var i = 1
        private var j = 1
        public let s = ""
        #endif
        """, kotlin: """
        private var i = 1
        private var j = 1
        val s = ""
        """, swiftBridgeSupport: """
        public let s = ""
        """, transformers: transformers)
    }

    func testPrivateSetVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        private(set) public var i = 1
        #endif
        """, kotlin: """
        var i = 1
            private set
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return Int(value_java)
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public private(set) var d: Double {
            get {
                return 1.0
            }
            set {
                print("set")
            }
        }
        #endif
        """, kotlin: """
        var d: Double
            get() = 1.0
            private set(newValue) {
                print("set")
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var d: Double {
            get {
                return jniContext {
                    let value_java: Double = try! Java_SourceKt.callStatic(method: Java_get_d_methodID, options: [], args: [])
                    return value_java
                }
            }
        }
        private let Java_get_d_methodID = Java_SourceKt.getStaticMethodID(name: "getD", sig: "()D")!
        """, transformers: transformers)
    }

    func testUnsignedVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public let i = UInt(1)
        #endif
        """, kotlin: """
        val i = 1U
        """, swiftBridgeSupport: """
        public let i: UInt = 1
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i = UInt(1)
        #endif
        """, kotlin: """
        @Suppress(\"INAPPLICABLE_JVM_NAME\") @set:JvmName("setI")
        var i = 1U
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: UInt {
            get {
                return jniContext {
                    let value_java: UInt32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return UInt(value_java)
                }
            }
            set {
                jniContext {
                    let value_java = UInt32(newValue).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_i_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        private let Java_set_i_methodID = Java_SourceKt.getStaticMethodID(name: "setI", sig: "(I)V")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: UInt? = UInt(1)
        #endif
        """, kotlin: """
        @Suppress(\"INAPPLICABLE_JVM_NAME\") @set:JvmName("setI")
        var i: UInt? = 1U
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: UInt? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return UInt?.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_i_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()Lkotlin/UInt;")!
        private let Java_set_i_methodID = Java_SourceKt.getStaticMethodID(name: "setI", sig: "(Lkotlin/UInt;)V")!
        """, transformers: transformers)
    }

    func testUnavailableVar() async throws {
        try await check(swift: """
        @available(*, unavailable)
        public var s = ""
        """, kotlin: """
        @Deprecated("This API is not yet available in Skip. Consider placing it within a #if !SKIP block. You can file an issue against the owning library at https://github.com/skiptools, or see the library README for information on adding support", level = DeprecationLevel.ERROR)
        var s = ""
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testWillSetDidSet() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public private(set) var i: Int32 = 1 {
            willSet {
                print("willSet")
            }
            didSet {
                print("didSet")
            }
        }
        #endif
        """, kotlin: """
        var i: Int = 1
            private set(newValue) {
                print("willSet")
                field = newValue
                print("didSet")
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int32 {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return value_java
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        """, transformers: transformers)
    }

    func testComputedVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: Int64 {
            get {
                return 1
            }
            set {
            }
        }
        #endif
        """, kotlin: """
        var i: Long
            get() = 1
            set(newValue) {
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int64 {
            get {
                return jniContext {
                    let value_java: Int64 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return value_java
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_i_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()J")!
        private let Java_set_i_methodID = Java_SourceKt.getStaticMethodID(name: "setI", sig: "(J)V")!
        """, transformers: transformers)
    }

    func testKeywordVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var object = ""
        #endif
        """, kotlin: """
        var object_ = ""
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var object: String {
            get {
                return jniContext {
                    let value_java: String = try! Java_SourceKt.callStatic(method: Java_get_object_methodID, options: [], args: [])
                    return value_java
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_object_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_object_methodID = Java_SourceKt.getStaticMethodID(name: "getObject_", sig: "()Ljava/lang/String;")!
        private let Java_set_object_methodID = Java_SourceKt.getStaticMethodID(name: "setObject_", sig: "(Ljava/lang/String;)V")!
        """, transformers: transformers)
    }

    func testThrowsVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: Int {
            get throws {
                return 0
            }
        }
        #endif
        """, kotlin: """
        val i: Int
            get() = 0
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get throws {
                return try jniContext {
                    do {
                        let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    } catch let error as (Error & JConvertible) {
                        throw error
                    } catch {
                        fatalError(String(describing: error))
                    }
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        """, transformers: transformers)
    }

    func testAsyncVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: Int {
            get async {
                return 0
            }
        }
        #endif
        """, kotlin: """
        suspend fun i(): Int = Async.run l@{
            return@l 0
        }
        fun callback_i(f_return_callback: (Int) -> Unit) {
            Task {
                f_return_callback(i())
            }
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get async {
                return await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable (Int) -> Void = { f_return in
                        let f_return_value = f_return
                        f_continuation.resume(returning: f_return_value)
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        try! Java_SourceKt.callStatic(method: Java_i_methodID, options: [], args: [f_return_callback_java])
                    }
                }
            }
        }
        private let Java_i_methodID = Java_SourceKt.getStaticMethodID(name: "callback_i", sig: "(Lkotlin/jvm/functions/Function1;)V")!
        """, transformers: transformers)
    }

    func testAsyncThrowsVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: Int {
            get async throws {
                return 0
            }
        }
        #endif
        """, kotlin: """
        suspend fun i(): Int = Async.run l@{
            return@l 0
        }
        fun callback_i(f_return_callback: (Int?, Throwable?) -> Unit): kotlinx.coroutines.Job {
            val f_job = kotlinx.coroutines.Job()
            Task {
                try {
                    val f_return = kotlinx.coroutines.withContext(f_job) { i() }
                    f_return_callback(f_return, null)
                } catch(t: Throwable) {
                    f_return_callback(null, t)
                }
            }
            return f_job
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get async throws {
                let f_job = BridgedJob()
                return try await withTaskCancellationHandler {
                    try await withCheckedThrowingContinuation { f_continuation in
                        let f_return_callback: @Sendable (Int?, JavaObjectPointer?) -> Void = { f_return, f_error in
                            if let f_error {
                                f_continuation.resume(throwing: f_job.error(f_error, options: []))
                            } else {
                                let f_return_value = f_return!
                                f_continuation.resume(returning: f_return_value)
                            }
                        }
                        jniContext {
                            let f_return_callback_java = SwiftClosure2.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                            let f_job_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_i_methodID, options: [], args: [f_return_callback_java])
                            f_job.attach(f_job_java)
                        }
                    }
                } onCancel: {
                    f_job.cancel()
                }
            }
        }
        private let Java_i_methodID = Java_SourceKt.getStaticMethodID(name: "callback_i", sig: "(Lkotlin/jvm/functions/Function2;)Lkotlinx/coroutines/Job;")!
        """, transformers: transformers)
    }

    func testOptionalVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var i: Int? = 1
        #endif
        """, kotlin: """
        var i: Int? = 1
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return Int?.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_i_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()Ljava/lang/Integer;")!
        private let Java_set_i_methodID = Java_SourceKt.getStaticMethodID(name: "setI", sig: "(Ljava/lang/Integer;)V")!
        """, transformers: transformers)
    }

    func testUnwrappedOptionalVar() async throws {
        try await checkProducesMessage(swift: """
        public var s: String!
        """, transformers: transformers)
    }

    func testLazyVar() async throws {
        try await checkProducesMessage(swift: """
        public lazy var s: String = createString()
        """, transformers: transformers)
    }

    func testTranspiledBridgedTypeVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
        }
        public var c = C()
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        var c = C()
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public var c: C {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return C.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()LC;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(LC;)V")!
        """, transformers: transformers)
    }

    func testOptionalTranspiledBridgedTypeVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
        }
        public var c: C? = C()
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        var c: C? = C()
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public var c: C? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return C?.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: []).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()LC;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(LC;)V")!
        """, transformers: transformers)
    }

    func testCompiledBridgedTypeVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var c = C()
        #endif
        """, swiftBridge: """
        public final class C {
        }
        """, kotlins: ["""
        class C: skip.bridge.SwiftPeerBridged, skip.lib.SwiftProjecting {
            var Swift_peer: skip.bridge.SwiftObjectPointer = skip.bridge.SwiftObjectNil
        
            constructor(Swift_peer: skip.bridge.SwiftObjectPointer, marker: skip.bridge.SwiftPeerMarker?) {
                this.Swift_peer = Swift_peer
            }
        
            fun finalize() {
                Swift_release(Swift_peer)
                Swift_peer = skip.bridge.SwiftObjectNil
            }
            private external fun Swift_release(Swift_peer: skip.bridge.SwiftObjectPointer)
        
            constructor() {
                Swift_peer = Swift_constructor()
            }
            private external fun Swift_constructor(): skip.bridge.SwiftObjectPointer
        
            override fun Swift_peer(): skip.bridge.SwiftObjectPointer = Swift_peer
        
            override fun equals(other: Any?): Boolean {
                if (other !is skip.bridge.SwiftPeerBridged) return false
                return Swift_peer == other.Swift_peer()
            }
        
            override fun hashCode(): Int = Swift_peer.hashCode()
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, """
        var c = C()
        """], swiftBridgeSupports: ["""
        extension C: BridgedToKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let ptr = SwiftObjectPointer.peer(of: obj!, options: options)
                return ptr.pointee()!
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                let Swift_peer = SwiftObjectPointer.pointer(to: self, retain: true)
                return try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: options, args: [Swift_peer.toJavaParameter(options: options), (nil as JavaObjectPointer?).toJavaParameter(options: options)])
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "(JLskip/bridge/SwiftPeerMarker;)V")!
        }
        @_cdecl("Java_C_Swift_1constructor")
        public func C_Swift_constructor(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) -> SwiftObjectPointer {
            let f_return_swift = C()
            return SwiftObjectPointer.pointer(to: f_return_swift, retain: true)
        }
        @_cdecl("Java_C_Swift_1release")
        nonisolated public func C_Swift_release(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) {
            Swift_peer.release(as: C.self)
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var c: C {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return C.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()LC;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(LC;)V")!
        """], transformers: transformers)
    }

    func testUnbridgableVar() async throws {
        try await checkProducesMessage(swift: """
        public var c: C = C()
        """, transformers: transformers)

        try await checkProducesMessage(swift: """
        // SKIP @nobridge
        public class C {
        }
        public var c = C()
        """, transformers: transformers)
    }

    func testJavaTypeVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        #if SKIP
        public var d: java.util.Date = java.util.Date()
        public var bds: [java.math.BigDecimal]? = nil
        #endif
        #endif
        """, kotlin: """
        import skip.lib.Array
        
        var d: java.util.Date = java.util.Date()
            get() = field.sref({ d = it })
            set(newValue) {
                field = newValue.sref()
            }
        var bds: Array<java.math.BigDecimal>? = null
            get() = field.sref({ bds = it })
            set(newValue) {
                field = newValue.sref()
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var d: AnyDynamicObject {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_d_methodID, options: [], args: [])
                    return AnyDynamicObject.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_d_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_d_methodID = Java_SourceKt.getStaticMethodID(name: "getD", sig: "()Ljava/util/Date;")!
        private let Java_set_d_methodID = Java_SourceKt.getStaticMethodID(name: "setD", sig: "(Ljava/util/Date;)V")!
        public var bds: [AnyDynamicObject]? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_bds_methodID, options: [], args: [])
                    return [AnyDynamicObject]?.fromJavaObject(value_java, options: [])
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: []).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_bds_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_bds_methodID = Java_SourceKt.getStaticMethodID(name: "getBds", sig: "()Lskip/lib/Array;")!
        private let Java_set_bds_methodID = Java_SourceKt.getStaticMethodID(name: "setBds", sig: "(Lskip/lib/Array;)V")!
        """, transformers: transformers)
    }

    func testClosureVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var c: @escaping (Int) -> String = { _ in "" }
        #endif
        """, kotlin: """
        var c: (Int) -> String = { _ -> "" }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var c: @escaping (Int) -> String {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return { let closure_swift = JavaBackedClosure<String>(value_java, options: []); return { p0 in try! closure_swift.invoke(p0) } }()
                }
            }
            set {
                jniContext {
                    let value_java = SwiftClosure1.javaObject(for: newValue, options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()Lkotlin/jvm/functions/Function1;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(Lkotlin/jvm/functions/Function1;)V")!
        """, transformers: transformers)
    }

    func testNestedClosureVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var c: (Int, @escaping (String) -> Void) -> Void = { _, _ in }
        #endif
        """, kotlin: """
        var c: (Int, (String) -> Unit) -> Unit = { _, _ ->  }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var c: (Int, @escaping (String) -> Void) -> Void {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return { let closure_swift = JavaBackedClosure<Void>(value_java, options: []); return { p0, p1 in try! closure_swift.invoke(p0, SwiftClosure1.javaObject(for: p1, options: [])!) } }()
                }
            }
            set {
                jniContext {
                    let value_java = SwiftClosure2.javaObject(for: { [_closure = newValue] (p0: Int, p1: JavaObjectPointer?) in _closure(p0, SwiftClosure1.closure(forJavaObject: p1, options: [])! as (String) -> Void) }, options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()Lkotlin/jvm/functions/Function2;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(Lkotlin/jvm/functions/Function2;)V")!
        """, transformers: transformers)
    }

    func testVoidClosureVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var c: () -> Void = { }
        #endif
        """, kotlin: """
        var c: () -> Unit = { ->  }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var c: () -> Void {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return { let closure_swift = JavaBackedClosure<Void>(value_java, options: []); return { try! closure_swift.invoke() } }()
                }
            }
            set {
                jniContext {
                    let value_java = SwiftClosure0.javaObject(for: newValue, options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()Lkotlin/jvm/functions/Function0;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(Lkotlin/jvm/functions/Function0;)V")!
        """, transformers: transformers)
    }

    func testOptionalThrowingVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var c: ((Int) throws -> String)?
        #endif
        """, kotlin: """
        var c: ((Int) -> String)? = null
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var c: ((Int) throws -> String)? {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_get_c_methodID, options: [], args: [])
                    return value_java == nil ? nil : { let closure_swift = JavaBackedClosure<String>(value_java!, options: []); return { p0 in try! closure_swift.invoke(p0) } }()
                }
            }
            set {
                jniContext {
                    let value_java = SwiftClosure1.javaObject(for: newValue, options: []).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_c_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_c_methodID = Java_SourceKt.getStaticMethodID(name: "getC", sig: "()Lkotlin/jvm/functions/Function1;")!
        private let Java_set_c_methodID = Java_SourceKt.getStaticMethodID(name: "setC", sig: "(Lkotlin/jvm/functions/Function1;)V")!
        """, transformers: transformers)
    }

    func testTupleVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var t = ("s", 1)
        #endif
        """, kotlin: """
        var t = Tuple2("s", 1)
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var t: (String, Int) {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_t_methodID, options: [], args: [])
                    return SwiftTuple.tuple(forJavaObject: value_java, options: [])!
                }
            }
            set {
                jniContext {
                    let value_java = SwiftTuple.javaObject(for: newValue, options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_t_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_t_methodID = Java_SourceKt.getStaticMethodID(name: "getT", sig: "()Lskip/lib/Tuple2;")!
        private let Java_set_t_methodID = Java_SourceKt.getStaticMethodID(name: "setT", sig: "(Lskip/lib/Tuple2;)V")!
        """, transformers: transformers)
    }

    func testAnyVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public var a: Any = 1
        #endif
        """, kotlin: """
        var a: Any = 1
            get() = field.sref({ a = it })
            set(newValue) {
                field = newValue.sref()
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var a: Any {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_a_methodID, options: [], args: [])
                    return AnyBridging.fromJavaObject(value_java, options: [])!
                }
            }
            set {
                jniContext {
                    let value_java = AnyBridging.toJavaObject(newValue, options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_a_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_a_methodID = Java_SourceKt.getStaticMethodID(name: "getA", sig: "()Ljava/lang/Object;")!
        private let Java_set_a_methodID = Java_SourceKt.getStaticMethodID(name: "setA", sig: "(Ljava/lang/Object;)V")!
        """, transformers: transformers)
    }

    func testFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int, s: String) -> Int {
            return i + (Int(s) ?? 0)
        }
        #endif
        """, kotlin: """
        fun f(i: Int, s: String): Int = i + (Int(s) ?: 0)
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int, s p_1: String) -> Int {
            return jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                let p_1_java = p_1.toJavaParameter(options: [])
                let f_return_java: Int32 = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, p_1_java])
                return Int(f_return_java)
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(ILjava/lang/String;)I")!
        """, transformers: transformers)
    }

    func testNoBridgeFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        // SKIP @nobridge
        public func f(i: Int, s: String) -> Int {
            return i + (Int(s) ?? 0)
        }
        @BridgeIgnored
        public func g(i: Int, s: String) -> Int {
            return i + (Int(s) ?? 0)
        }
        #endif
        """, kotlin: """
        fun f(i: Int, s: String): Int = i + (Int(s) ?: 0)
        fun g(i: Int, s: String): Int = i + (Int(s) ?: 0)
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testPrivateFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        private func f(i: Int, s: String) -> Int {
            return i + (Int(s) ?? 0)
        }
        private func g(i: Int, s: String) -> Int {
            return i + (Int(s) ?? 0)
        }
        #endif
        """, kotlin: """
        private fun f(i: Int, s: String): Int = i + (Int(s) ?: 0)
        private fun g(i: Int, s: String): Int = i + (Int(s) ?: 0)
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testThrowsFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f() throws {
        }
        #endif
        """, kotlin: """
        fun f() = Unit
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f() throws {
            try jniContext {
                do {
                    try Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [])
                } catch let error as (Error & JConvertible) {
                    throw error
                } catch {
                    fatalError(String(describing: error))
                }
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "()V")!
        """, transformers: transformers)
    }

    func testFunctionParameterLabel() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func nolabel(_ i: Int) {
        }
        #endif
        """, kotlin: """
        fun nolabel(i: Int) = Unit
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func nolabel(_ p_0: Int) {
            jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                try! Java_SourceKt.callStatic(method: Java_nolabel_0_methodID, options: [], args: [p_0_java])
            }
        }
        private let Java_nolabel_0_methodID = Java_SourceKt.getStaticMethodID(name: "nolabel", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testFunctionParameterDefaultValue() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int = 0) -> Int {
            return i
        }
        #endif
        """, kotlin: """
        fun f(i: Int = 0): Int = i
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int = 0) -> Int {
            return jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                let f_return_java: Int32 = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
                return Int(f_return_java)
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(I)I")!
        """, transformers: transformers)
    }

    func testFunctionParameterLabelOverload() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int) -> Int {
            return i
        }
        public func f(value: Int) -> Int {
            return value
        }
        #endif
        """, kotlin: """
        fun f(i: Int, @Suppress("UNUSED_PARAMETER") unusedp_0: Nothing? = null): Int = i
        fun f(value: Int): Int = value
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int) -> Int {
            return jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                let p_1_java = JavaParameter(l: nil)
                let f_return_java: Int32 = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, p_1_java])
                return Int(f_return_java)
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(ILjava/lang/Void;)I")!
        public func f(value p_0: Int) -> Int {
            return jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                let f_return_java: Int32 = try! Java_SourceKt.callStatic(method: Java_f_1_methodID, options: [], args: [p_0_java])
                return Int(f_return_java)
            }
        }
        private let Java_f_1_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(I)I")!
        """, transformers: transformers)
    }

    func testFunctionWithUnsignedParameters() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: UInt) {
        }
        #endif
        """, kotlin: """
        @Suppress(\"INAPPLICABLE_JVM_NAME\") @JvmName("f")
        fun f(i: UInt) = Unit
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: UInt) {
            jniContext {
                let p_0_java = UInt32(p_0).toJavaParameter(options: [])
                try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testKeywordFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func object(object: Int) {
        }
        #endif
        """, kotlin: """
        fun object_(object_: Int) = Unit
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func object(object p_0: Int) {
            jniContext {
                let p_0_java = Int32(p_0).toJavaParameter(options: [])
                try! Java_SourceKt.callStatic(method: Java_object__0_methodID, options: [], args: [p_0_java])
            }
        }
        private let Java_object__0_methodID = Java_SourceKt.getStaticMethodID(name: "object_", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testOptionalFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int?) -> Int? {
            return nil
        }
        #endif
        """, kotlin: """
        fun f(i: Int?): Int? = null
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int?) -> Int? {
            return jniContext {
                let p_0_java = p_0.toJavaParameter(options: [])
                let f_return_java: JavaObjectPointer? = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
                return Int?.fromJavaObject(f_return_java, options: [])
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(Ljava/lang/Integer;)Ljava/lang/Integer;")!
        """, transformers: transformers)
    }

    func testBridgedObjectFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
        }
        public func f(c: C) -> C {
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        fun f(c: C): C = Unit
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public func f(c p_0: C) -> C {
            return jniContext {
                let p_0_java = p_0.toJavaObject(options: [])!.toJavaParameter(options: [])
                let f_return_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
                return C.fromJavaObject(f_return_java, options: [])
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(LC;)LC;")!
        """, transformers: transformers)
    }

    func testVariadicFunction() async throws {
        try await checkProducesMessage(swift: """
        public func f(i: Int...) { }
        """, transformers: transformers)
    }

    func testAsyncFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int) async -> Int {
            return i
        }
        #endif
        """, kotlin: """
        suspend fun f(i: Int): Int = Async.run l@{
            return@l i
        }
        fun callback_f(i: Int, f_return_callback: (Int) -> Unit) {
            Task {
                f_return_callback(f(i = i))
            }
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int) async -> Int {
            return await withCheckedContinuation { f_continuation in
                let f_return_callback: @Sendable (Int) -> Void = { f_return in
                    let f_return_value = f_return
                    f_continuation.resume(returning: f_return_value)
                }
                jniContext {
                    let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, f_return_callback_java])
                }
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(ILkotlin/jvm/functions/Function1;)V")!
        """, transformers: transformers)
    }

    func testMainActorAsyncFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @MainActor
        public func f(i: Int) async -> Int {
            return i
        }
        #endif
        """, kotlin: """
        suspend fun f(i: Int): Int = MainActor.run l@{
            return@l i
        }
        fun callback_f(i: Int, f_return_callback: (Int) -> Unit) {
            Task {
                f_return_callback(f(i = i))
            }
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        @MainActor public func f(i p_0: Int) async -> Int {
            return await withCheckedContinuation { f_continuation in
                let f_return_callback: @Sendable (Int) -> Void = { f_return in
                    let f_return_value = f_return
                    f_continuation.resume(returning: f_return_value)
                }
                jniContext {
                    let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, f_return_callback_java])
                }
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(ILkotlin/jvm/functions/Function1;)V")!
        """, transformers: transformers)
    }

    func testMainActorClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @MainActor
        public final class C {
            public static let shared = C()
            public var i = 0
            public init() {
            }
            public func f() -> Int {
                return i
            }
            public func g() async {
            }
            public func h() async throws -> Int {
                return i
            }
            public static func s() -> Int {
                return 1
            }
            public func make() async throws -> C {
                return C()
            }
            nonisolated public func n() -> Int {
                return 1
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 0
            constructor() {
            }
            fun f(): Int = i
            suspend fun g(): Unit = Unit
            fun callback_g(f_return_callback: () -> Unit) {
                Task {
                    g()
                    f_return_callback()
                }
            }
            suspend fun h(): Int = MainActor.run l@{
                return@l i
            }
            fun callback_h(f_return_callback: (Int?, Throwable?) -> Unit): kotlinx.coroutines.Job {
                val f_job = kotlinx.coroutines.Job()
                Task {
                    try {
                        val f_return = kotlinx.coroutines.withContext(f_job) { h() }
                        f_return_callback(f_return, null)
                    } catch(t: Throwable) {
                        f_return_callback(null, t)
                    }
                }
                return f_job
            }
            suspend fun make(): C = MainActor.run l@{
                return@l C()
            }
            fun callback_make(f_return_callback: (C?, Throwable?) -> Unit): kotlinx.coroutines.Job {
                val f_job = kotlinx.coroutines.Job()
                Task {
                    try {
                        val f_return = kotlinx.coroutines.withContext(f_job) { make() }
                        f_return_callback(f_return, null)
                    } catch(t: Throwable) {
                        f_return_callback(null, t)
                    }
                }
                return f_job
            }
            fun n(): Int = 1

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
                val shared = C()
                fun s(): Int = 1
            }
        }
        """, swiftBridgeSupport: """

        @MainActor public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public static var shared: C {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer = try! Java_Companion.call(method: Java_Companion_get_shared_methodID, options: [], args: [])
                        return C.fromJavaObject(value_java, options: [])
                    }
                }
            }
            nonisolated private static let Java_Companion_get_shared_methodID = Java_Companion_class.getMethodID(name: "getShared", sig: "()LC;")!

            @MainActor public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            @MainActor public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            @MainActor public func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "f", sig: "()I")!

            @MainActor public func g() async {
                await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable () -> Void = {
                        f_continuation.resume()
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure0.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_g_2_methodID, options: [], args: [f_return_callback_java])
                    }
                }
            }
            nonisolated private static let Java_g_2_methodID = Java_class.getMethodID(name: "callback_g", sig: "(Lkotlin/jvm/functions/Function0;)V")!

            @MainActor public func h() async throws -> Int {
                let f_job = BridgedJob()
                return try await withTaskCancellationHandler {
                    try await withCheckedThrowingContinuation { f_continuation in
                        let f_return_callback: @Sendable (Int?, JavaObjectPointer?) -> Void = { f_return, f_error in
                            if let f_error {
                                f_continuation.resume(throwing: f_job.error(f_error, options: []))
                            } else {
                                let f_return_value = f_return!
                                f_continuation.resume(returning: f_return_value)
                            }
                        }
                        jniContext {
                            let f_return_callback_java = SwiftClosure2.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                            let f_job_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_h_3_methodID, options: [], args: [f_return_callback_java])
                            f_job.attach(f_job_java)
                        }
                    }
                } onCancel: {
                    f_job.cancel()
                }
            }
            nonisolated private static let Java_h_3_methodID = Java_class.getMethodID(name: "callback_h", sig: "(Lkotlin/jvm/functions/Function2;)Lkotlinx/coroutines/Job;")!

            @MainActor public static func s() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_Companion.call(method: Java_Companion_s_4_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_Companion_s_4_methodID = Java_Companion_class.getMethodID(name: "s", sig: "()I")!

            @MainActor public func make() async throws -> C {
                let f_job = BridgedJob()
                return try await withTaskCancellationHandler {
                    try await withCheckedThrowingContinuation { f_continuation in
                        let f_return_callback: @Sendable (C?, JavaObjectPointer?) -> Void = { f_return, f_error in
                            if let f_error {
                                f_continuation.resume(throwing: f_job.error(f_error, options: []))
                            } else {
                                let f_return_value = f_return!
                                f_continuation.resume(returning: f_return_value)
                            }
                        }
                        jniContext {
                            let f_return_callback_java = SwiftClosure2.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                            let f_job_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_make_5_methodID, options: [], args: [f_return_callback_java])
                            f_job.attach(f_job_java)
                        }
                    }
                } onCancel: {
                    f_job.cancel()
                }
            }
            nonisolated private static let Java_make_5_methodID = Java_class.getMethodID(name: "callback_make", sig: "(Lkotlin/jvm/functions/Function2;)Lkotlinx/coroutines/Job;")!

            nonisolated public func n() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_n_6_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_n_6_methodID = Java_class.getMethodID(name: "n", sig: "()I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMainActorMembers() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            @MainActor public var i = 0
            public init() {
            }
            @MainActor public func f() -> Int {
                return 1
            }
            @MainActor public func g() async {
            }
            @MainActor public static func s() -> Int {
                return 1
            }
            public func n() -> Int {
                return 1
            }
        }
        @MainActor public let limit = 5
        @MainActor extension Int {
            public func render() -> String {
                return ""
            }
        }
        nonisolated public final class N {
        }
        @MainActor public var gv = 1
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 0
            constructor() {
            }
            fun f(): Int = 1
            suspend fun g(): Unit = Unit
            fun callback_g(f_return_callback: () -> Unit) {
                Task {
                    g()
                    f_return_callback()
                }
            }
            fun n(): Int = 1

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
                fun s(): Int = 1
            }
        }
        val limit = 5

        fun Int.render(): String = ""
        class N: skip.lib.SwiftProjecting {

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        var gv = 1
        """, swiftBridgeSupport: """

        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            @MainActor public func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "f", sig: "()I")!

            @MainActor public func g() async {
                await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable () -> Void = {
                        f_continuation.resume()
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure0.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_g_2_methodID, options: [], args: [f_return_callback_java])
                    }
                }
            }
            nonisolated private static let Java_g_2_methodID = Java_class.getMethodID(name: "callback_g", sig: "(Lkotlin/jvm/functions/Function0;)V")!

            @MainActor public static func s() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_Companion.call(method: Java_Companion_s_3_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_Companion_s_3_methodID = Java_Companion_class.getMethodID(name: "s", sig: "()I")!

            public func n() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_n_4_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_n_4_methodID = Java_class.getMethodID(name: "n", sig: "()I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        @MainActor public let limit: Int = 5
        extension Int {
            @MainActor public func render() -> String {
                return jniContext {
                    let self_java = Int32(self).toJavaParameter(options: [])
                    let f_return_java: String = try! Java_SourceKt.callStatic(method: Java_render_0_methodID, options: [], args: [self_java])
                    return f_return_java
                }
            }
        }
        private let Java_render_0_methodID = Java_SourceKt.getStaticMethodID(name: "render", sig: "(I)Ljava/lang/String;")!
        nonisolated public final class N: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "N")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_N_Swift_1projectionImpl")
        public func N_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = N.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        @MainActor public var gv: Int {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_gv_methodID, options: [], args: [])
                    return Int(value_java)
                }
            }
            set {
                jniContext {
                    let value_java = Int32(newValue).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_gv_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_gv_methodID = Java_SourceKt.getStaticMethodID(name: "getGv", sig: "()I")!
        private let Java_set_gv_methodID = Java_SourceKt.getStaticMethodID(name: "setGv", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testMainActorHashable() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @MainActor
        public final class C: Hashable {
            public var i = 0
            public static func ==(lhs: C, rhs: C) -> Bool {
                return lhs === rhs
            }
            nonisolated public func hash(into hasher: inout Hasher) {
            }
        }
        @MainActor
        public struct S: Hashable {
            public var i = 0
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 0
            override fun equals(other: Any?): Boolean {
                if (other !is C) {
                    return false
                }
                val lhs = this
                val rhs = other
                return lhs === rhs
            }
            override fun hashCode(): Int {
                var hasher = Hasher()
                hash(into = InOut<Hasher>({ hasher }, { hasher = it }))
                return hasher.finalize()
            }
            fun hash(into: InOut<Hasher>) = Unit

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        @Suppress("MUST_BE_INITIALIZED")
        class S: MutableStruct, skip.lib.SwiftProjecting {
            var i: Int
                set(newValue) {
                    willmutate()
                    field = newValue
                    didmutate()
                }

            constructor(i: Int = 0) {
                this.i = i
            }

            override var supdate: ((Any) -> Unit)? = null
            override var smutatingcount = 0
            override fun scopy(): MutableStruct = S(i)

            override fun equals(other: Any?): Boolean {
                if (other !is S) return false
                return i == other.i
            }

            override fun hashCode(): Int {
                var result = 1
                result = Hasher.combine(result, i)
                return result
            }

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """

        @MainActor public final class C: Hashable, BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            nonisolated public static func ==(lhs: C, rhs: C) -> Bool {
                return jniContext {
                    let lhs_java = lhs.toJavaObject(options: [])!
                    let rhs_java = rhs.toJavaParameter(options: [])
                    return try! Bool.call(Java_isequal_methodID, on: lhs_java, options: [], args: [rhs_java])
                }
            }
            nonisolated private static let Java_isequal_methodID = Java_class.getMethodID(name: "equals", sig: "(Ljava/lang/Object;)Z")!

            nonisolated public func hash(into hasher: inout Hasher) {
                let hashCode: Int32 = jniContext {
                    return try! Java_peer.call(method: Self.Java_hashCode_methodID, options: [], args: [])
                }
                hasher.combine(hashCode)
            }
            nonisolated private static let Java_hashCode_methodID = Java_class.getMethodID(name: "hashCode", sig: "()I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        @MainActor public struct S: Hashable, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "S")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_scopy_methodID = Java_class.getMethodID(name: "scopy", sig: "()Lskip/lib/MutableStruct;")!
            nonisolated public static func ==(lhs: S, rhs: S) -> Bool {
                return jniContext {
                    let lhs_java = lhs.toJavaObject(options: [])!
                    let rhs_java = rhs.toJavaParameter(options: [])
                    return try! Bool.call(Java_isequal_methodID, on: lhs_java, options: [], args: [rhs_java])
                }
            }
            nonisolated private static let Java_isequal_methodID = Java_class.getMethodID(name: "equals", sig: "(Ljava/lang/Object;)Z")!
            nonisolated public func hash(into hasher: inout Hasher) {
                let hashCode: Int32 = jniContext {
                    return try! Java_peer.call(method: Self.Java_hashCode_methodID, options: [], args: [])
                }
                hasher.combine(hashCode)
            }
            nonisolated private static let Java_hashCode_methodID = Java_class.getMethodID(name: "hashCode", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_S_Swift_1projectionImpl")
        public func S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = S.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testObservableMainActorClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        import Observation
        @Observable @MainActor
        public final class C {
            public var i = 0
            public init() {
            }
            public func f() async {
            }
        }
        #endif
        """, kotlin: """
        import androidx.compose.runtime.Stable
        import androidx.compose.runtime.mutableStateOf

        import skip.model.*
        @Stable
        class C: Observable, skip.lib.SwiftProjecting {
            var i: Int
                get() = _i.wrappedValue
                set(newValue) {
                    _i.wrappedValue = newValue
                }
            var _i: skip.model.Observed<Int> = skip.model.Observed(0)
            constructor() {
            }
            suspend fun f(): Unit = Unit
            fun callback_f(f_return_callback: () -> Unit) {
                Task {
                    f()
                    f_return_callback()
                }
            }

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """

        import Observation
        @MainActor public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            @MainActor public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            @MainActor public func f() async {
                await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable () -> Void = {
                        f_continuation.resume()
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure0.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [f_return_callback_java])
                    }
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "callback_f", sig: "(Lkotlin/jvm/functions/Function0;)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMainActorProtocol() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol Base {
            func read() -> Int
        }
        @MainActor
        public protocol P: Base {
            func f() -> Int
            var v: Int { get }
        }
        extension P {
            public func g() -> Int {
                return 1
            }
        }
        #endif
        """, kotlin: """
        interface Base {
            fun read(): Int
        }
        interface P: Base {
            fun f(): Int
            val v: Int

            fun g(): Int = 1
        }
        """, swiftBridgeSupport: """

        public protocol Base {

            func read() -> Int
        }
        public final class Base_BridgeImpl: Base, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Base")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public func read() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_read_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_read_0_methodID = Java_class.getMethodID(name: "read", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @MainActor public protocol P: Base {

            @MainActor func f() -> Int

            @MainActor var v: Int { get }
        }
        @MainActor public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            @MainActor public var v: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_v_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
            }
            nonisolated private static let Java_get_v_methodID = Java_class.getMethodID(name: "getV", sig: "()I")!
            @MainActor public func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "()I")!
            nonisolated public func read() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_read_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_read_1_methodID = Java_class.getMethodID(name: "read", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        extension P {
            nonisolated private static var Java_class: JClass { try! JClass(name: "P") }
            nonisolated private var Java_peer: JavaObjectPointer { (self as! JConvertible).toJavaObject(options: [])! }
            @MainActor public func g() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_g_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static var Java_g_0_methodID: JavaMethodID { Java_class.getMethodID(name: "g", sig: "()I")! }
        }
        """, transformers: transformers)
    }

    func testMainActorSubclass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @MainActor
        open class Base {
            public init() {
            }
            open func f() -> Int {
                return 1
            }
            nonisolated open func g() -> Int {
                return 1
            }
        }
        public final class Sub: Base {
            public override init() {
            }
            public override func f() -> Int {
                return 2
            }
            public override func g() -> Int {
                return 2
            }
        }
        #endif
        """, kotlin: """
        open class Base: skip.lib.SwiftProjecting {
            constructor() {
            }
            open fun f(): Int = 1
            open fun g(): Int = 1

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        class Sub: Base {
            constructor(): super() {
            }
            override fun f(): Int = 2
            override fun g(): Int = 2

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object: Base.CompanionClass() {
            }
        }
        """, swiftBridgeSupport: """

        @MainActor open class Base: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Base")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            @MainActor public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            @MainActor open func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "f", sig: "()I")!

            nonisolated open func g() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_g_2_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_g_2_methodID = Java_class.getMethodID(name: "g", sig: "()I")!
        }
        @_cdecl("Java_Base_Swift_1projectionImpl")
        public func Base_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Base.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        @MainActor public final class Sub: Base, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "Sub")
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                super.init(Java_ptr: Java_ptr)
            }
            nonisolated public override init(Java_peer: JObject) {
                super.init(Java_peer: Java_peer)
            }

            public override init() {
                let Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
                super.init(Java_peer: Java_peer)
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            public override func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "f", sig: "()I")!

            public override func g() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_g_2_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_g_2_methodID = Java_class.getMethodID(name: "g", sig: "()I")!
        }
        @_cdecl("Java_Sub_Swift_1projectionImpl")
        public func Sub_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMainActorStaticAndInstanceFunctions() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public init() {
            }
            @MainActor public static func f() -> Int {
                return 1
            }
            public func f() -> Int {
                return 2
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            constructor() {
            }
            fun f(): Int = 2

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
                fun f(): Int = 1
            }
        }
        """, swiftBridgeSupport: """

        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!

            @MainActor public static func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_Companion.call(method: Java_Companion_f_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_Companion_f_1_methodID = Java_Companion_class.getMethodID(name: "f", sig: "()I")!

            public func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_2_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_2_methodID = Java_class.getMethodID(name: "f", sig: "()I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testNonisolatedRefiningProtocol() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @MainActor public protocol P {
            func p() -> Int
        }
        nonisolated public protocol Q: P {
            func q() -> Int
        }
        #endif
        """, kotlin: """
        interface P {
            fun p(): Int
        }
        interface Q: P {
            fun q(): Int
        }
        """, swiftBridgeSupport: """

        @MainActor public protocol P {

            @MainActor func p() -> Int
        }
        @MainActor public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            @MainActor public func p() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_p_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_p_0_methodID = Java_class.getMethodID(name: "p", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        nonisolated public protocol Q: P {

            func q() -> Int
        }
        public final class Q_BridgeImpl: Q, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Q")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public func q() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_q_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_q_0_methodID = Java_class.getMethodID(name: "q", sig: "()I")!
            @MainActor public func p() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_p_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_p_1_methodID = Java_class.getMethodID(name: "p", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        """, transformers: transformers)
    }

    func testAsyncVoidFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f() async {
        }
        #endif
        """, kotlin: """
        suspend fun f(): Unit = Unit
        fun callback_f(f_return_callback: () -> Unit) {
            Task {
                f()
                f_return_callback()
            }
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f() async {
            await withCheckedContinuation { f_continuation in
                let f_return_callback: @Sendable () -> Void = {
                    f_continuation.resume()
                }
                jniContext {
                    let f_return_callback_java = SwiftClosure0.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [f_return_callback_java])
                }
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(Lkotlin/jvm/functions/Function0;)V")!
        """, transformers: transformers)
    }

    func testAsyncThrowsFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f() async throws -> Int {
            return 1
        }
        #endif
        """, kotlin: """
        suspend fun f(): Int = Async.run l@{
            return@l 1
        }
        fun callback_f(f_return_callback: (Int?, Throwable?) -> Unit): kotlinx.coroutines.Job {
            val f_job = kotlinx.coroutines.Job()
            Task {
                try {
                    val f_return = kotlinx.coroutines.withContext(f_job) { f() }
                    f_return_callback(f_return, null)
                } catch(t: Throwable) {
                    f_return_callback(null, t)
                }
            }
            return f_job
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f() async throws -> Int {
            let f_job = BridgedJob()
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { f_continuation in
                    let f_return_callback: @Sendable (Int?, JavaObjectPointer?) -> Void = { f_return, f_error in
                        if let f_error {
                            f_continuation.resume(throwing: f_job.error(f_error, options: []))
                        } else {
                            let f_return_value = f_return!
                            f_continuation.resume(returning: f_return_value)
                        }
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure2.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        let f_job_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [f_return_callback_java])
                        f_job.attach(f_job_java)
                    }
                }
            } onCancel: {
                f_job.cancel()
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(Lkotlin/jvm/functions/Function2;)Lkotlinx/coroutines/Job;")!
        """, transformers: transformers)
    }

    func testAsyncThrowsVoidFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f(i: Int) async throws {
        }
        #endif
        """, kotlin: """
        suspend fun f(i: Int): Unit = Unit
        fun callback_f(i: Int, f_return_callback: (Throwable?) -> Unit): kotlinx.coroutines.Job {
            val f_job = kotlinx.coroutines.Job()
            Task {
                try {
                    kotlinx.coroutines.withContext(f_job) { f(i = i) }
                    f_return_callback(null)
                } catch(t: Throwable) {
                    f_return_callback(t)
                }
            }
            return f_job
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f(i p_0: Int) async throws {
            let f_job = BridgedJob()
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { f_continuation in
                    let f_return_callback: @Sendable (JavaObjectPointer?) -> Void = { f_error in
                        if let f_error {
                            f_continuation.resume(throwing: f_job.error(f_error, options: []))
                        } else {
                            f_continuation.resume()
                        }
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        let p_0_java = Int32(p_0).toJavaParameter(options: [])
                        let f_job_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, f_return_callback_java])
                        f_job.attach(f_job_java)
                    }
                }
            } onCancel: {
                f_job.cancel()
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(ILkotlin/jvm/functions/Function1;)Lkotlinx/coroutines/Job;")!
        """, transformers: transformers)
    }

    func testClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public var i = 1
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 1
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testOpenClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        open class C {
            open func f() {
            }
        }
        #endif
        """, kotlin: """
        open class C: skip.lib.SwiftProjecting {
            open fun f() = Unit
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        """, swiftBridgeSupport: """
        open class C: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            open func f() {
                jniContext {
                    try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "()V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testNoBridgeClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        // SKIP @nobridge
        public class C {
        }
        @BridgeIgnored
        public class D {
        }
        #endif
        """, kotlin: """
        open class C {
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        open class D {
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testPrivateClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        private class C {
        }
        class D {
        }
        #endif
        """, kotlin: """
        private open class C {
        }
        internal open class D {
        }
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testInnerClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum A {
            public final class B {
                public struct C {
                    public var b = B()
                }
            }
        }
        #endif
        """, kotlin: """
        enum class A {
            ;
            class B: skip.lib.SwiftProjecting {
                @Suppress("MUST_BE_INITIALIZED")
                class C: MutableStruct, skip.lib.SwiftProjecting {
                    var b: A.B
                        set(newValue) {
                            willmutate()
                            field = newValue
                            didmutate()
                        }

                    constructor(b: A.B = B()) {
                        this.b = b
                    }

                    override var supdate: ((Any) -> Unit)? = null
                    override var smutatingcount = 0
                    override fun scopy(): MutableStruct = A.B.C(b)

                    override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
                    private external fun Swift_projectionImpl(options: Int): () -> Any

                    companion object {
                    }
                }

                override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
                private external fun Swift_projectionImpl(options: Int): () -> Any

                companion object {
                }
            }

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public enum A {
        }
        extension A {
            public final class B: BridgedFromKotlin, BridgedFinalClass {
                nonisolated private static let Java_class = try! JClass(name: "A$B")
                nonisolated public let Java_peer: JObject
                nonisolated public required init(Java_ptr: JavaObjectPointer) {
                    Java_peer = JObject(Java_ptr)
                }
                public init() {
                    Java_peer = jniContext {
                        let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                        return JObject(ptr)
                    }
                }
                nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
                nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                    return .init(Java_ptr: obj!)
                }
                nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                    return Java_peer.safePointer()
                }
            }
        }
        @_cdecl("Java_A_00024B_Swift_1projectionImpl")
        public func A$B_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = A.B.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        extension A.B {
            public struct C: BridgedFromKotlin {
                nonisolated private static let Java_class = try! JClass(name: "A$B$C")
                nonisolated public var Java_peer: JObject
                nonisolated public init(Java_ptr: JavaObjectPointer) {
                    Java_peer = JObject(Java_ptr)
                }
                nonisolated private static let Java_scopy_methodID = Java_class.getMethodID(name: "scopy", sig: "()Lskip/lib/MutableStruct;")!
                nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                    return .init(Java_ptr: obj!)
                }
                nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                    return Java_peer.safePointer()
                }

                public var b: A.B {
                    get {
                        return jniContext {
                            let value_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_get_b_methodID, options: [], args: [])
                            return A.B.fromJavaObject(value_java, options: [])
                        }
                    }
                    set {
                        jniContext {
                            Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                            let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                            try! Java_peer.call(method: Self.Java_set_b_methodID, options: [], args: [value_java])
                        }
                    }
                }
                nonisolated private static let Java_get_b_methodID = Java_class.getMethodID(name: "getB", sig: "()LA$B;")!
                nonisolated private static let Java_set_b_methodID = Java_class.getMethodID(name: "setB", sig: "(LA$B;)V")!

                public init(b p_0: A.B) {
                    Java_peer = jniContext {
                        let p_0_java = p_0.toJavaObject(options: [])!.toJavaParameter(options: [])
                        let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                        return JObject(ptr)
                    }
                }
                nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(LA$B;)V")!
            }
        }
        @_cdecl("Java_A_00024B_00024C_Swift_1projectionImpl")
        public func A$B$C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = A.B.C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testPrivateConstructor() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            private init(i: Int) {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            private constructor(i: Int) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testConstructor() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public init(i: Int) {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            constructor(i: Int) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testThrowsConstructor() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public init(i: Int) throws {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            constructor(i: Int) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public init(i p_0: Int) throws {
                Java_peer = try jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testOptionalConstructor() async throws {
        try await checkProducesMessage(swift: """
        public class C {
            public init?(i: Int) {
            }
        }
        """, transformers: transformers)
    }

    func testDestructor() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            deinit {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            fun finalize() = Unit
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMemberConstant() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public let i = 0
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            val i = 0
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public let i: Int = 0
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMemberVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public var i = 0
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 0
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testMemberFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public func add(a: Int, b: Int) -> Int {
                return a + b
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            fun add(a: Int, b: Int): Int = a + b
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public func add(a p_0: Int, b p_1: Int) -> Int {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let p_1_java = Int32(p_1).toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_add_0_methodID, options: [], args: [p_0_java, p_1_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_add_0_methodID = Java_class.getMethodID(name: "add", sig: "(II)I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testAsyncMemberFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public func add() async -> Int {
                return 1
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            suspend fun add(): Int = Async.run l@{
                return@l 1
            }
            fun callback_add(f_return_callback: (Int) -> Unit) {
                Task {
                    f_return_callback(add())
                }
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public func add() async -> Int {
                return await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable (Int) -> Void = { f_return in
                        let f_return_value = f_return
                        f_continuation.resume(returning: f_return_value)
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_add_0_methodID, options: [], args: [f_return_callback_java])
                    }
                }
            }
            nonisolated private static let Java_add_0_methodID = Java_class.getMethodID(name: "callback_add", sig: "(Lkotlin/jvm/functions/Function1;)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testStaticConstant() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public static let i = 0
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                val i = 0
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public static let i: Int = 0
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testStaticVar() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public static var i = 0
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                var i = 0
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public static var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_Companion.call(method: Java_Companion_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_Companion.call(method: Java_Companion_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_Companion_get_i_methodID = Java_Companion_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_Companion_set_i_methodID = Java_Companion_class.getMethodID(name: "setI", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testStaticFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            public static func add(a: Int, b: Int) -> Int {
                return a + b
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                fun add(a: Int, b: Int): Int = a + b
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public static func add(a p_0: Int, b p_1: Int) -> Int {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let p_1_java = Int32(p_1).toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_Companion.call(method: Java_Companion_add_0_methodID, options: [], args: [p_0_java, p_1_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_Companion_add_0_methodID = Java_Companion_class.getMethodID(name: "add", sig: "(II)I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testSubscript() async throws {
        try await checkProducesMessage(swift: """
        public class C {
            public subscript(index: Int) -> Int {
                get {
                    return 0
                }
                set {
                }
            }
        }
        """, transformers: transformers)
    }

    func testUnbridgedMember() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
            @BridgeIgnored
            public var i = 1
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
            var i = 1
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testCommonProtocols() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C: Equatable, Hashable, Comparable {
            public var i = 1
            public static func ==(lhs: C, rhs: C) -> Bool {
                return lhs.i == rhs.i
            }
            public func hash(into hasher: inout Hasher) {
                hasher.combine(i)
            }
            public static func <(lhs: C, rhs: C) -> Bool {
                return lhs.i < rhs.i
            }
        }
        #endif
        """, kotlin: """
        class C: Comparable<C>, skip.lib.SwiftProjecting {
            var i = 1
            override fun equals(other: Any?): Boolean {
                if (other !is C) {
                    return false
                }
                val lhs = this
                val rhs = other
                return lhs.i == rhs.i
            }
            override fun hashCode(): Int {
                var hasher = Hasher()
                hash(into = InOut<Hasher>({ hasher }, { hasher = it }))
                return hasher.finalize()
            }
            fun hash(into: InOut<Hasher>) {
                val hasher = into
                hasher.value.combine(i)
            }
            override fun compareTo(other: C): Int {
                if (this == other) return 0
                fun islessthan(lhs: C, rhs: C): Boolean {
                    return lhs.i < rhs.i
                }
                return if (islessthan(this, other)) -1 else 1
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: Equatable, Hashable, Comparable, BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        
            public static func ==(lhs: C, rhs: C) -> Bool {
                return jniContext {
                    let lhs_java = lhs.toJavaObject(options: [])!
                    let rhs_java = rhs.toJavaParameter(options: [])
                    return try! Bool.call(Java_isequal_methodID, on: lhs_java, options: [], args: [rhs_java])
                }
            }
            nonisolated private static let Java_isequal_methodID = Java_class.getMethodID(name: "equals", sig: "(Ljava/lang/Object;)Z")!
        
            public func hash(into hasher: inout Hasher) {
                let hashCode: Int32 = jniContext {
                    return try! Java_peer.call(method: Self.Java_hashCode_methodID, options: [], args: [])
                }
                hasher.combine(hashCode)
            }
            nonisolated private static let Java_hashCode_methodID = Java_class.getMethodID(name: "hashCode", sig: "()I")!
        
            public static func <(lhs: C, rhs: C) -> Bool {
                return jniContext {
                    let lhs_java = lhs.toJavaObject(options: [])!
                    let rhs_java = rhs.toJavaParameter(options: [])
                    let f_return_java = try! Int32.call(Java_compareTo_methodID, on: lhs_java, options: [], args: [rhs_java])
                    return f_return_java < 0
                }
            }
            nonisolated private static let Java_compareTo_methodID = Java_class.getMethodID(name: "compareTo", sig: "(Ljava/lang/Object;)I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testAddEquatableHashable() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public struct S: Hashable {
            public let i: Int
            public init(i: Int) {
                self.i = i
            }
        }
        #endif
        """, kotlin: """
        class S: skip.lib.SwiftProjecting {
            val i: Int
            constructor(i: Int) {
                this.i = i
            }

            override fun equals(other: Any?): Boolean {
                if (other !is S) return false
                return i == other.i
            }

            override fun hashCode(): Int {
                var result = 1
                result = Hasher.combine(result, i)
                return result
            }

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public struct S: Hashable, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "S")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public static func ==(lhs: S, rhs: S) -> Bool {
                return jniContext {
                    let lhs_java = lhs.toJavaObject(options: [])!
                    let rhs_java = rhs.toJavaParameter(options: [])
                    return try! Bool.call(Java_isequal_methodID, on: lhs_java, options: [], args: [rhs_java])
                }
            }
            nonisolated private static let Java_isequal_methodID = Java_class.getMethodID(name: "equals", sig: "(Ljava/lang/Object;)Z")!
            public func hash(into hasher: inout Hasher) {
                let hashCode: Int32 = jniContext {
                    return try! Java_peer.call(method: Self.Java_hashCode_methodID, options: [], args: [])
                }
                hasher.combine(hashCode)
            }
            nonisolated private static let Java_hashCode_methodID = Java_class.getMethodID(name: "hashCode", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!

            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_S_Swift_1projectionImpl")
        public func S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = S.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testCodable() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C: Codable {
            public var i = 1
        
            private enum CK: CodingKey {
                case i
            }
        
            public func encode(to encoder: Encoder) {
            }
        
            public init(from decoder: Decoder) {
            }
        }
        #endif
        """, kotlin: """
        class C: Codable, skip.lib.SwiftProjecting {
            var i = 1
        
            private enum class CK(override val rawValue: String, @Suppress("UNUSED_PARAMETER") unusedp: Nothing? = null): CodingKey, RawRepresentable<String> {
                i("i");
        
                companion object {
                    fun init(rawValue: String): C.CK? {
                        return when (rawValue) {
                            "i" -> CK.i
                            else -> null
                        }
                    }
                }
            }
        
            fun encode(to: Encoder) = Unit
        
            constructor(from: Decoder) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
        
                private fun CK(rawValue: String): C.CK? = CK.init(rawValue = rawValue)
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testSubclassOfBridged() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public class Base {
            public var i = 0
        
            public init(i: Int) {
                self.i = i
            }
        }
        public class Sub1: Base {
            public var s = ""
        
            public init(i: Int, s: String) {
                self.s = s
                super.init(i: i)
            }
        }
        public class Sub2: Base {
        }
        public var base: Base = Sub2(i: 1)
        #endif
        """, kotlin: """
        open class Base: skip.lib.SwiftProjecting {
            open var i = 0
        
            constructor(i: Int) {
                this.i = i
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        open class Sub1: Base {
            open var s = ""
        
            constructor(i: Int, s: String): super(i = i) {
                this.s = s
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass: Base.CompanionClass() {
            }
        }
        open class Sub2: Base {
        
            constructor(i: Int): super(i) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass: Base.CompanionClass() {
            }
        }
        var base: Base = Sub2(i = 1)
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public class Base: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Base")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        
            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_Base_Swift_1projectionImpl")
        public func Base_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Base.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public class Sub1: Base {
            nonisolated private static let Java_class = try! JClass(name: "Sub1")
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                super.init(Java_ptr: Java_ptr)
            }
            nonisolated public override init(Java_peer: JObject) {
                super.init(Java_peer: Java_peer)
            }
        
            public var s: String {
                get {
                    return jniContext {
                        let value_java: String = try! Java_peer.call(method: Self.Java_get_s_methodID, options: [], args: [])
                        return value_java
                    }
                }
                set {
                    jniContext {
                        let value_java = newValue.toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_s_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_s_methodID = Java_class.getMethodID(name: "getS", sig: "()Ljava/lang/String;")!
            nonisolated private static let Java_set_s_methodID = Java_class.getMethodID(name: "setS", sig: "(Ljava/lang/String;)V")!
        
            public init(i p_0: Int, s p_1: String) {
                let Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let p_1_java = p_1.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java, p_1_java])
                    return JObject(ptr)
                }
                super.init(Java_peer: Java_peer)
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(ILjava/lang/String;)V")!
        }
        @_cdecl("Java_Sub1_Swift_1projectionImpl")
        public func Sub1_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub1.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public class Sub2: Base {
            nonisolated private static let Java_class = try! JClass(name: "Sub2")
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                super.init(Java_ptr: Java_ptr)
            }
            nonisolated public override init(Java_peer: JObject) {
                super.init(Java_peer: Java_peer)
            }
        
            public init(i p_0: Int) {
                let Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
                super.init(Java_peer: Java_peer)
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_Sub2_Swift_1projectionImpl")
        public func Sub2_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub2.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public var base: Base {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_base_methodID, options: [], args: [])
                    return AnyBridging.fromJavaObject(value_java, toBaseType: Base.self, options: [])!
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_base_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_base_methodID = Java_SourceKt.getStaticMethodID(name: "getBase", sig: "()LBase;")!
        private let Java_set_base_methodID = Java_SourceKt.getStaticMethodID(name: "setBase", sig: "(LBase;)V")!
        """, transformers: transformers)
    }

    func testSubclassOfBridgedNoConstructors() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public class Base {
        }
        public class Sub: Base {
        }
        #endif
        """, kotlin: """
        open class Base: skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        open class Sub: Base() {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass: Base.CompanionClass() {
            }
        }
        """, swiftBridgeSupport: """
        public class Base: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Base")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_Base_Swift_1projectionImpl")
        public func Base_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Base.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public class Sub: Base {
            nonisolated private static let Java_class = try! JClass(name: "Sub")
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                super.init(Java_ptr: Java_ptr)
            }
            nonisolated public override init(Java_peer: JObject) {
                super.init(Java_peer: Java_peer)
            }
            public init() {
                let Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
                super.init(Java_peer: Java_peer)
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
        }
        @_cdecl("Java_Sub_Swift_1projectionImpl")
        public func Sub_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testSubclassOfUnbridged() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        // SKIP @nobridge
        public class Base {
            public var i = 0
        
            public init(i: Int) {
                self.i = i
            }
        }
        public class Sub1: Base {
            public var s = ""
        
            public init(i: Int, s: String) {
                self.s = s
                super.init(i: i)
            }
        }
        public class Sub2: Base {
        }
        public var sub1 = Sub1()
        #endif
        """, kotlin: """
        open class Base {
            open var i = 0
        
            constructor(i: Int) {
                this.i = i
            }
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        open class Sub1: Base, skip.lib.SwiftProjecting {
            open var s = ""
        
            constructor(i: Int, s: String): super(i = i) {
                this.s = s
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass: Base.CompanionClass() {
            }
        }
        open class Sub2: Base, skip.lib.SwiftProjecting {
        
            constructor(i: Int): super(i) {
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass: Base.CompanionClass() {
            }
        }
        var sub1 = Sub1()
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public class Sub1: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Sub1")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var s: String {
                get {
                    return jniContext {
                        let value_java: String = try! Java_peer.call(method: Self.Java_get_s_methodID, options: [], args: [])
                        return value_java
                    }
                }
                set {
                    jniContext {
                        let value_java = newValue.toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_s_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_s_methodID = Java_class.getMethodID(name: "getS", sig: "()Ljava/lang/String;")!
            nonisolated private static let Java_set_s_methodID = Java_class.getMethodID(name: "setS", sig: "(Ljava/lang/String;)V")!
        
            public init(i p_0: Int, s p_1: String) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let p_1_java = p_1.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java, p_1_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(ILjava/lang/String;)V")!
        }
        @_cdecl("Java_Sub1_Swift_1projectionImpl")
        public func Sub1_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub1.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public class Sub2: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "Sub2")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_Sub2_Swift_1projectionImpl")
        public func Sub2_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = Sub2.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public var sub1: Sub1 {
            get {
                return jniContext {
                    let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_sub1_methodID, options: [], args: [])
                    return AnyBridging.fromJavaObject(value_java, toBaseType: Sub1.self, options: [])!
                }
            }
            set {
                jniContext {
                    let value_java = newValue.toJavaObject(options: [])!.toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_sub1_methodID, options: [], args: [value_java])
                }
            }
        }
        private let Java_get_sub1_methodID = Java_SourceKt.getStaticMethodID(name: "getSub1", sig: "()LSub1;")!
        private let Java_set_sub1_methodID = Java_SourceKt.getStaticMethodID(name: "setSub1", sig: "(LSub1;)V")!
        """, transformers: transformers)
    }

    func testStruct() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public struct S {
            public var i = 1
            public init(_ s: String) {
                self.i = Int(s) ?? 0
            }
            public mutating func inc() {
                i += 1
            }
        }
        #endif
        """, kotlin: """
        class S: MutableStruct, skip.lib.SwiftProjecting {
            var i = 1
                set(newValue) {
                    willmutate()
                    field = newValue
                    didmutate()
                }
            constructor(s: String) {
                this.i = Int(s) ?: 0
            }
            fun inc() {
                willmutate()
                try {
                    i += 1
                } finally {
                    didmutate()
                }
            }
        
            private constructor(copy: MutableStruct) {
                @Suppress("NAME_SHADOWING", "UNCHECKED_CAST") val copy = copy as S
                this.i = copy.i
            }
        
            override var supdate: ((Any) -> Unit)? = null
            override var smutatingcount = 0
            override fun scopy(): MutableStruct = S(this as MutableStruct)
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public struct S: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "S")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_scopy_methodID = Java_class.getMethodID(name: "scopy", sig: "()Lskip/lib/MutableStruct;")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        
            public init(_ p_0: String) {
                Java_peer = jniContext {
                    let p_0_java = p_0.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(Ljava/lang/String;)V")!
        
            public mutating func inc() {
                jniContext {
                    Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                    try! Java_peer.call(method: Self.Java_inc_1_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_inc_1_methodID = Java_class.getMethodID(name: "inc", sig: "()V")!
        }
        @_cdecl("Java_S_Swift_1projectionImpl")
        public func S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = S.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testStructConstructorInternalProperties() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public struct S {
            public var i: Int
            let s: String
        }
        #endif
        """, kotlin: """
        @Suppress("MUST_BE_INITIALIZED")
        class S: MutableStruct, skip.lib.SwiftProjecting {
            var i: Int
                set(newValue) {
                    willmutate()
                    field = newValue
                    didmutate()
                }
            internal val s: String

            internal constructor(i: Int, s: String) {
                this.i = i
                this.s = s
            }

            override var supdate: ((Any) -> Unit)? = null
            override var smutatingcount = 0
            override fun scopy(): MutableStruct = S(i, s)

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public struct S: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "S")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static let Java_scopy_methodID = Java_class.getMethodID(name: "scopy", sig: "()Lskip/lib/MutableStruct;")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
        }
        @_cdecl("Java_S_Swift_1projectionImpl")
        public func S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = S.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testProtocolConformance() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        @BridgeIgnored
        public protocol Unbridged {
        }
        public protocol P: Unbridged {
            var i: Int { get set }
            func f() -> Int
        }
        public final class C: P {
            public func f() {
                return 1
            }
        }
        #endif
        """, kotlin: """
        interface Unbridged {
        }
        interface P: Unbridged {
            var i: Int
            fun f(): Int
        }
        class C: P, skip.lib.SwiftProjecting {
            override fun f(): Unit = 1
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public protocol P {
        
            var i: Int { get set }
        
            func f() -> Int
        }
        public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!
            public func f() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "()I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        public final class C: P, BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public func f() {
                jniContext {
                    try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "()V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testProtocolTypeMembers() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol P {
        }
        public final class C {
            public var p: (any P)?
            public func f(p: any P) -> (any P)? {
                return nil
            }
        }
        #endif
        """, kotlin: """
        interface P {
        }
        class C: skip.lib.SwiftProjecting {
            var p: P? = null
                get() = field.sref({ this.p = it })
                set(newValue) {
                    field = newValue.sref()
                }
            fun f(p: P): P? = null
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public protocol P {
        }
        public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var p: (any P)? {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer? = try! Java_peer.call(method: Self.Java_get_p_methodID, options: [], args: [])
                        return AnyBridging.fromJavaObject(value_java, options: []) { P_BridgeImpl?.fromJavaObject(value_java, options: []) as Any } as! (any P)?
                    }
                }
                set {
                    jniContext {
                        let value_java = AnyBridging.toJavaObject(newValue, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_p_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_p_methodID = Java_class.getMethodID(name: "getP", sig: "()LP;")!
            nonisolated private static let Java_set_p_methodID = Java_class.getMethodID(name: "setP", sig: "(LP;)V")!
        
            public func f(p p_0: (any P)) -> (any P)? {
                return jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer? = try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [p_0_java])
                    return AnyBridging.fromJavaObject(f_return_java, options: []) { P_BridgeImpl?.fromJavaObject(f_return_java, options: []) as Any } as! (any P)?
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "(LP;)LP;")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testStaticProtocolRequirements() async throws {
        try await checkProducesMessage(swift: """
        public protocol P {
            static var i: Int { get }
            var s: String { get }
        }
        """, transformers: transformers)
    }

    func testProtocolExtension() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol P {
            func a(i: Int) -> Int
        }
        extension P {
            public var i: Int {
                get { 0 }
                set { }
            }
            public func a(i: Int) -> Int {
                return 0
            }
            public func b() {
            }
        }
        #endif
        """, kotlin: """
        interface P {
            fun a(i: Int): Int = 0

            var i: Int
                get() = 0
                set(newValue) {
                }
            fun b() = Unit
        }
        """, swiftBridgeSupport: """
        public protocol P {

            func a(i p_0: Int) -> Int
        }
        public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public func a(i p_0: Int) -> Int {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_a_0_methodID, options: [], args: [p_0_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_a_0_methodID = Java_class.getMethodID(name: "a", sig: "(I)I")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        extension P {
            nonisolated private static var Java_class: JClass { try! JClass(name: "P") }
            private var Java_peer: JavaObjectPointer { (self as! JConvertible).toJavaObject(options: [])! }
            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static var Java_get_i_methodID: JavaMethodID { Java_class.getMethodID(name: "getI", sig: "()I")! }
            nonisolated private static var Java_set_i_methodID: JavaMethodID { Java_class.getMethodID(name: "setI", sig: "(I)V")! }
            public func a(i p_0: Int) -> Int {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_a_0_methodID, options: [], args: [p_0_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static var Java_a_0_methodID: JavaMethodID { Java_class.getMethodID(name: "a", sig: "(I)I")! }
            public func b() {
                jniContext {
                    try! Java_peer.call(method: Self.Java_b_1_methodID, options: [], args: [])
                }
            }
            nonisolated private static var Java_b_1_methodID: JavaMethodID { Java_class.getMethodID(name: "b", sig: "()V")! }
        }
        """, transformers: transformers)
    }

    func testProtocolExtensionsInSeparateFilesBridgeInInputOrder() async throws {
        // Files are parsed concurrently. Give earlier files more to parse so that they tend to finish last, and check
        // that the combined extension still lists their members, and numbers their method IDs, in input order
        let directoryName = "protocolextensionorder-\(UUID().uuidString)"
        let protocolFile = try tmpFile(named: "P.swift", tmpDirectoryName: directoryName, contents: """
        #if !SKIP_BRIDGE
        public protocol P {
            func a()
        }
        #endif
        """)
        var srcFiles = [Source.FilePath(path: protocolFile.path)]
        let extensionCount = 12
        for i in 0..<extensionCount {
            let padding = (0..<((extensionCount - i) * 10)).map { "    func p\($0)() -> Int { return \($0) * 2 }" }.joined(separator: "\n")
            let extensionFile = try tmpFile(named: "P\(i).swift", tmpDirectoryName: directoryName, contents: """
            #if !SKIP_BRIDGE
            extension P {
                public func f\(i)() {
                }
            }
            struct Padding\(i) {
            \(padding)
            }
            #endif
            """)
            srcFiles.append(Source.FilePath(path: extensionFile.path))
        }

        let expectedMethodIDs = (0..<extensionCount).map { "Java_f\($0)_\($0)_methodID" }
        for _ in 0..<3 {
            let transpiler = Transpiler(transpileFiles: srcFiles, autoBridge: .public, codebaseInfo: CodebaseInfo(), transformers: transformers)
            var bridge: String?
            try await transpiler.transpile { transpilation in
                if transpilation.output.file.name == "P_Bridge.swift" {
                    bridge = transpilation.output.content
                }
            }
            let methodIDs = (bridge ?? "").split(separator: "\n").compactMap { line -> String? in
                guard line.contains("private static var Java_f"), let range = line.range(of: "Java_f[0-9]+_[0-9]+_methodID", options: .regularExpression) else {
                    return nil
                }
                return String(line[range])
            }
            XCTAssertEqual(methodIDs, expectedMethodIDs)
        }
    }

    func testEnum() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum E: Int {
            case a = 100, `b`
        
            public init(string: String) {
                switch string {
                case "a": self = .a
                default: self = .b
                }
            }
        
            public var string: String {
                switch self {
                case .a: return "a"
                case .b: return "b"
                }
            }
        
            public func negate() -> Int {
                return self.rawValue * -1
            }
        }
        #endif
        """, kotlin: """
        enum class E(override val rawValue: Int, @Suppress("UNUSED_PARAMETER") unusedp: Nothing? = null): RawRepresentable<Int>, skip.lib.SwiftProjecting {
            a(100),
            b(101);
        
            val string: String
                get() {
                    when (this) {
                        E.a -> return "a"
                        E.b -> return "b"
                    }
                }
        
            fun negate(): Int = this.rawValue * -1
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                fun init(rawValue: Int): E? {
                    return when (rawValue) {
                        100 -> E.a
                        101 -> E.b
                        else -> null
                    }
                }
        
                fun init(string: String): E {
                    when (string) {
                        "a" -> return E.a
                        else -> return E.b
                    }
                }
            }
        }
        fun E(string: String): E = E.init(string = string)
        
        fun E(rawValue: Int): E? = E.init(rawValue = rawValue)
        """, swiftBridgeSupport: """
        public enum E: Int, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "E")
            nonisolated private var Java_peer: JavaObjectPointer {
                return toJavaObject(options: [])!
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "E$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LE$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let name: String = try! obj!.call(method: Java_name_methodID, options: options, args: [])
                return fromJavaName(name)
            }
            nonisolated fileprivate static func fromJavaName(_ name: String) -> Self {
                return switch name {
                case "a": .a
                case "b": .b
                default: fatalError()
                }
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                let name = switch self {
                case .a: "a"
                case .b: "b"
                }
                return try! Self.Java_class.callStatic(method: Self.Java_valueOf_methodID, options: options, args: [name.toJavaParameter(options: options)])
            }
            nonisolated private static let Java_name_methodID = Java_class.getMethodID(name: "name", sig: "()Ljava/lang/String;")!
            nonisolated private static let Java_valueOf_methodID = Java_class.getStaticMethodID(name: "valueOf", sig: "(Ljava/lang/String;)LE;")!
        
            case `a` = 100
        
            case `b`
        
            public var string: String {
                get {
                    return jniContext {
                        let value_java: String = try! Java_peer.call(method: Self.Java_get_string_methodID, options: [], args: [])
                        return value_java
                    }
                }
            }
            nonisolated private static let Java_get_string_methodID = Java_class.getMethodID(name: "getString", sig: "()Ljava/lang/String;")!
        
            public func negate() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_negate_0_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_negate_0_methodID = Java_class.getMethodID(name: "negate", sig: "()I")!
        
            public init(string p_0: String) {
                self = jniContext {
                    let p_0_java = p_0.toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer = try! Self.Java_Companion.call(method: Self.Java_Companion_init_1_methodID, options: [], args: [p_0_java])
                    return Self.fromJavaObject(f_return_java, options: [])
                }
            }
            nonisolated private static let Java_Companion_init_1_methodID = Java_Companion_class.getMethodID(name: "init", sig: "(Ljava/lang/String;)LE;")!
        }
        @_cdecl("Java_E_Swift_1projectionImpl")
        public func E_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = E.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testNamespaceEnum() async throws {
        // Empty enums sometimes used as namespaces
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum E {
            public struct S {
            }
        }
        #endif
        """, kotlin: """
        enum class E {
            ;
            class S: skip.lib.SwiftProjecting {

                override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
                private external fun Swift_projectionImpl(options: Int): () -> Any

                companion object {
                }
            }

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public enum E {
        }
        extension E {
            public struct S: BridgedFromKotlin {
                nonisolated private static let Java_class = try! JClass(name: "E$S")
                nonisolated public var Java_peer: JObject
                nonisolated public init(Java_ptr: JavaObjectPointer) {
                    Java_peer = JObject(Java_ptr)
                }
                public init() {
                    Java_peer = jniContext {
                        let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                        return JObject(ptr)
                    }
                }
                nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
                nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                    return .init(Java_ptr: obj!)
                }
                nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                    return Java_peer.safePointer()
                }
            }
        }
        @_cdecl("Java_E_00024S_Swift_1projectionImpl")
        public func E$S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = E.S.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testEnumWithAssociatedValue() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum E {
            case a(i: Int, String), b
            public var intValue: Int? {
                switch self {
                case .a(let value, _):
                    return value
                case .b:
                    return nil
            }
        }
        #endif
        """, kotlin: """
        sealed class E: skip.lib.SwiftProjecting {
            class ACase(val associated0: Int, val associated1: String): E() {
                val i = associated0
            }
            class BCase: E() {
            }
            val intValue: Int?
                get() {
                    when (this) {
                        is E.ACase -> {
                            val value = this.associated0
                            return value
                        }
                        is E.BCase -> return null
                    }
                }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                fun a(i: Int, associated1: String): E = ACase(i, associated1)
                val b: E = BCase()
            }
        }
        """, swiftBridgeSupport: """
        public enum E: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "E")
            nonisolated private var Java_peer: JavaObjectPointer {
                return toJavaObject(options: [])!
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "E$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LE$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let className = Java_className(of: obj!, options: options)
                return fromJavaClassName(className, obj!, options: options)
            }
            nonisolated fileprivate static func fromJavaClassName(_ className: String, _ obj: JavaObjectPointer, options: JConvertibleOptions) -> Self {
                switch className {
                case "E$ACase":
                    let associated0_java: Int32 = try! obj.call(method: Self.Java_a_associated0_methodID, options: options, args: [])
                    let associated0 = Int(associated0_java)
                    let associated1_java: String = try! obj.call(method: Self.Java_a_associated1_methodID, options: options, args: [])
                    let associated1 = associated1_java
                    return .a(i: associated0, associated1)
                case "E$BCase":
                    return .b
                default: fatalError()
                }
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                switch self {
                case .a(let associated0, let associated1):
                    let associated0_java = Int32(associated0).toJavaParameter(options: options)
                    let associated1_java = associated1.toJavaParameter(options: options)
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_a_methodID, options: options, args: [associated0_java, associated1_java])
                case .b:
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_b_methodID, options: options, args: [])
                }
            }
            nonisolated private static let Java_a_class = try! JClass(name: "E$ACase")
            nonisolated private static let Java_a_associated0_methodID = Java_a_class.getMethodID(name: "getAssociated0", sig: "()I")!
            nonisolated private static let Java_a_associated1_methodID = Java_a_class.getMethodID(name: "getAssociated1", sig: "()Ljava/lang/String;")!
            nonisolated private static let Java_Companion_a_methodID = Java_Companion_class.getMethodID(name: "a", sig: "(ILjava/lang/String;)LE;")!
            nonisolated private static let Java_Companion_b_methodID = Java_Companion_class.getMethodID(name: "getB", sig: "()LE;")!
        
            case `a`(i: Int, String)
        
            case `b`
        
            public var intValue: Int? {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer? = try! Java_peer.call(method: Self.Java_get_intValue_methodID, options: [], args: [])
                        return Int?.fromJavaObject(value_java, options: [])
                    }
                }
            }
            nonisolated private static let Java_get_intValue_methodID = Java_class.getMethodID(name: "getIntValue", sig: "()Ljava/lang/Integer;")!
        }
        @_cdecl("Java_E_Swift_1projectionImpl")
        public func E_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = E.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testClassWithExtension() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public class C {
        }
        extension C {
            public static func s() {
            }
            public func f() {
            }
            func g() {
            }
        }
        #endif
        """, kotlin: """
        open class C: skip.lib.SwiftProjecting {
            open fun f() = Unit
            internal open fun g() = Unit
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
        
                override fun s() = Unit
            }
            open class CompanionClass {
                open fun s() = C.s()
            }
        }
        """, swiftBridgeSupport: """
        public class C: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated private static let Java_Companion_class = try! JClass(name: "C$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public static func s() {
                jniContext {
                    try! Java_Companion.call(method: Java_Companion_s_0_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_Companion_s_0_methodID = Java_Companion_class.getMethodID(name: "s", sig: "()V")!
        
            public func f() {
                jniContext {
                    try! Java_peer.call(method: Self.Java_f_1_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_f_1_methodID = Java_class.getMethodID(name: "f", sig: "()V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testClassWithPublicExtension() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
        }
        public extension C {
            func f() {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            open fun f() = Unit
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public func f() {
                jniContext {
                    try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [])
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "()V")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testClassWithUnbridgedExtension() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public final class C {
        }
        // SKIP @nobridge
        extension C {
            public func f() {
            }
        }
        #endif
        """, kotlin: """
        class C: skip.lib.SwiftProjecting {
        
            open fun f() = Unit
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public final class C: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testExtensionVariable() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            public var zero: Int {
                return 0
            }
        }
        #endif
        """, kotlin: """
        val Int.zero: Int
            get() = 0
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        extension Int {
            public var zero: Int {
                get {
                    return jniContext {
                        let self_java = Int32(self).toJavaParameter(options: [])
                        let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_zero_methodID, options: [], args: [self_java])
                        return Int(value_java)
                    }
                }
            }
        }
        private let Java_get_zero_methodID = Java_SourceKt.getStaticMethodID(name: "getZero", sig: "(I)I")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            public var zero: Int {
                get {
                    return 0
                }
                set {
                }
            }
        }
        #endif
        """, kotlin: """
        var Int.zero: Int
            get() = 0
            set(newValue) {
            }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var zero: Int {
            get {
                return jniContext {
                    let self_java = Int32(self).toJavaParameter(options: [])
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_zero_methodID, options: [], args: [self_java])
                    return Int(value_java)
                }
            }
            set {
                jniContext {
                    let self_java = Int32(self).toJavaParameter(options: [])
                    let value_java = Int32(newValue).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_set_zero_methodID, options: [], args: [self_java, value_java])
                }
            }
        }
        private let Java_get_zero_methodID = Java_SourceKt.getStaticMethodID(name: "getZero", sig: "(I)I")!
        private let Java_set_zero_methodID = Java_SourceKt.getStaticMethodID(name: "setZero", sig: "(I, I)V")!
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            var zero: Int {
                return 0
            }
        }
        #endif
        """, kotlin: """
        internal val Int.zero: Int
            get() = 0
        """, swiftBridgeSupport: """
        """, transformers: transformers)

        try await check(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            // SKIP @nobridge
            public var zero: Int {
                return 0
            }
        }
        #endif
        """, kotlin: """
        val Int.zero: Int
            get() = 0
        """, swiftBridgeSupport: """
        """, transformers: transformers)
    }

    func testStaticExtensionVariable() async throws {
        try await checkProducesMessage(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            public static var zero: Int {
                get {
                    return 0
                }
                set {
                }
            }
        }
        #endif
        """, transformers: transformers)
    }

    func testExtensionFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        extension Int {
            public func isZero(): Bool {
                return self == 0
            }
        }
        #endif
        """, kotlin: """
        fun Int.isZero(): Unit = this == 0
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        extension Int {
            public func isZero() {
                jniContext {
                    let self_java = Int32(self).toJavaParameter(options: [])
                    try! Java_SourceKt.callStatic(method: Java_isZero_0_methodID, options: [], args: [self_java])
                }
            }
        }
        private let Java_isZero_0_methodID = Java_SourceKt.getStaticMethodID(name: "isZero", sig: "(I)V")!
        """, transformers: transformers)
    }

    func testActor() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public actor A {
            public var x: Int {
                return 0
            }
            public nonisolated var y = 1
            public func f(i: Int) -> String {
                return ""
            }
            public nonisolated func g() -> Int {
                return 0
            }
        }
        #endif
        """, kotlin: """
        class A: Actor, skip.lib.SwiftProjecting {
            override val isolatedContext = Actor.isolatedContext()
            suspend fun x(): Int = Actor.run(this) l@{
                return@l 0
            }
            fun callback_x(f_return_callback: (Int) -> Unit) {
                Task {
                    f_return_callback(x())
                }
            }
            var y = 1
            suspend fun f(i: Int): String = Actor.run(this) l@{
                return@l ""
            }
            fun callback_f(i: Int, f_return_callback: (String) -> Unit) {
                Task {
                    f_return_callback(f(i = i))
                }
            }
            fun g(): Int = 0
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public actor A: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "A")
            nonisolated public let Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var x: Int {
                get async {
                    return await withCheckedContinuation { f_continuation in
                        let f_return_callback: @Sendable (Int) -> Void = { f_return in
                            let f_return_value = f_return
                            f_continuation.resume(returning: f_return_value)
                        }
                        jniContext {
                            let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                            try! Java_peer.call(method: Self.Java_x_methodID, options: [], args: [f_return_callback_java])
                        }
                    }
                }
            }
            nonisolated private static let Java_x_methodID = Java_class.getMethodID(name: "callback_x", sig: "(Lkotlin/jvm/functions/Function1;)V")!
        
            nonisolated public var y: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_y_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_y_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_y_methodID = Java_class.getMethodID(name: "getY", sig: "()I")!
            nonisolated private static let Java_set_y_methodID = Java_class.getMethodID(name: "setY", sig: "(I)V")!
        
            public func f(i p_0: Int) async -> String {
                return await withCheckedContinuation { f_continuation in
                    let f_return_callback: @Sendable (String) -> Void = { f_return in
                        let f_return_value = f_return
                        f_continuation.resume(returning: f_return_value)
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure1.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        let p_0_java = Int32(p_0).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [p_0_java, f_return_callback_java])
                    }
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "callback_f", sig: "(ILkotlin/jvm/functions/Function1;)V")!
        
            nonisolated public func g() -> Int {
                return jniContext {
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_g_1_methodID, options: [], args: [])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_g_1_methodID = Java_class.getMethodID(name: "g", sig: "()I")!
        }
        @_cdecl("Java_A_Swift_1projectionImpl")
        public func A_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = A.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testTypealias() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public typealias IntArray = [Int]
        #endif
        """, kotlin: """
        import skip.lib.Array
        
        typealias IntArray = Array<Int>
        """, swiftBridgeSupport: """
        public typealias IntArray = [Int]
        """, transformers: transformers)
    }

    func testErrorType() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public struct CustomError: Error {
        }
        #endif
        """, kotlin: """
        class CustomError: Exception(), Error, skip.lib.SwiftProjecting {
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public struct CustomError: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "CustomError")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_CustomError_Swift_1projectionImpl")
        public func CustomError_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = CustomError.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testEnumErrorType() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum E: Error {
            case case1
            case case2
        }
        #endif
        """, kotlin: """
        sealed class E: Exception(), Error, skip.lib.SwiftProjecting {
            class Case1Case: E() {
                override fun equals(other: Any?): Boolean = other is Case1Case
                override fun hashCode(): Int = "Case1Case".hashCode()
            }
            class Case2Case: E() {
                override fun equals(other: Any?): Boolean = other is Case2Case
                override fun hashCode(): Int = "Case2Case".hashCode()
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object {
                val case1: E
                    get() = Case1Case()
                val case2: E
                    get() = Case2Case()
            }
        }
        """, swiftBridgeSupport: """
        public enum E: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "E")
            nonisolated private var Java_peer: JavaObjectPointer {
                return toJavaObject(options: [])!
            }
            nonisolated private static let Java_Companion_class = try! JClass(name: "E$Companion")
            nonisolated private static let Java_Companion = JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LE$Companion;")!, options: []))
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let className = Java_className(of: obj!, options: options)
                return fromJavaClassName(className, obj!, options: options)
            }
            nonisolated fileprivate static func fromJavaClassName(_ className: String, _ obj: JavaObjectPointer, options: JConvertibleOptions) -> Self {
                switch className {
                case "E$Case1Case":
                    return .case1
                case "E$Case2Case":
                    return .case2
                default: fatalError()
                }
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                switch self {
                case .case1:
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_case1_methodID, options: options, args: [])
                case .case2:
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_case2_methodID, options: options, args: [])
                }
            }
            nonisolated private static let Java_Companion_case1_methodID = Java_Companion_class.getMethodID(name: "getCase1", sig: "()LE;")!
            nonisolated private static let Java_Companion_case2_methodID = Java_Companion_class.getMethodID(name: "getCase2", sig: "()LE;")!
        
            case `case1`
        
            case `case2`
        }
        @_cdecl("Java_E_Swift_1projectionImpl")
        public func E_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = E.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testGenericClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public class C<T> {
            public var value: T
            public var optionalValue: T?
        
            public static func intFactory(_ value: Int) -> C<Int> {
                return C(value: value)
            }
        
            public init(value: T) {
                self.value = value
            }
        
            public func identity(p: T, o: T? = nil, _ i: Int) -> T {
                return p
            }
        }
        #endif
        """, kotlin: """
        @Suppress("MUST_BE_INITIALIZED", "MUST_BE_INITIALIZED_OR_FINAL_OR_ABSTRACT")
        open class C<T>: skip.lib.SwiftProjecting {
            open var value: T
                get() = field.sref({ this.value = it })
                set(newValue) {
                    field = newValue.sref()
                }
            open var optionalValue: T? = null
                get() = field.sref({ this.optionalValue = it })
                set(newValue) {
                    field = newValue.sref()
                }
        
            constructor(value: T) {
                this.value = value
            }
        
            open fun identity(p: T, o: T? = null, i: Int): T = p.sref()
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
        
                override fun intFactory(value: Int): C<Int> = C(value = value)
            }
            open class CompanionClass {
                open fun intFactory(value: Int): C<Int> = C.intFactory(value)
            }
        }
        """, swiftBridgeSupport: """
        public class C<T>: BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static var Java_class: JClass { try! JClass(name: "C") }
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated private static var Java_Companion_class: JClass { try! JClass(name: "C$Companion") }
            nonisolated private static var Java_Companion: JObject { JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LC$Companion;")!, options: [])) }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var value: T {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_get_value_methodID, options: [], args: [])
                        return AnyBridging.fromJavaObject(value_java, options: []) as! T
                    }
                }
                set {
                    jniContext {
                        let value_java = AnyBridging.toJavaObject(newValue, options: [])!.toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_value_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static var Java_get_value_methodID: JavaMethodID { Java_class.getMethodID(name: "getValue", sig: "()Ljava/lang/Object;")! }
            nonisolated private static var Java_set_value_methodID: JavaMethodID { Java_class.getMethodID(name: "setValue", sig: "(Ljava/lang/Object;)V")! }
        
            public var optionalValue: T? {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer? = try! Java_peer.call(method: Self.Java_get_optionalValue_methodID, options: [], args: [])
                        return AnyBridging.fromJavaObject(value_java, options: []) as! T?
                    }
                }
                set {
                    jniContext {
                        let value_java = AnyBridging.toJavaObject(newValue, options: []).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_optionalValue_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static var Java_get_optionalValue_methodID: JavaMethodID { Java_class.getMethodID(name: "getOptionalValue", sig: "()Ljava/lang/Object;")! }
            nonisolated private static var Java_set_optionalValue_methodID: JavaMethodID { Java_class.getMethodID(name: "setOptionalValue", sig: "(Ljava/lang/Object;)V")! }
        
            public static func intFactory(_ p_0: Int) -> C<Int> {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer = try! Java_Companion.call(method: Java_Companion_intFactory_0_methodID, options: [], args: [p_0_java])
                    return AnyBridging.fromJavaObject(f_return_java, toBaseType: C<Int>.self, options: [])!
                }
            }
            nonisolated private static var Java_Companion_intFactory_0_methodID: JavaMethodID { Java_Companion_class.getMethodID(name: "intFactory", sig: "(I)LC;")! }
        
            public init(value p_0: T) {
                Java_peer = jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_1_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static var Java_constructor_1_methodID: JavaMethodID { Java_class.getMethodID(name: "<init>", sig: "(Ljava/lang/Object;)V")! }
        
            public func identity(p p_0: T, o p_1: T? = nil, _ p_2: Int) -> T {
                return jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let p_1_java = AnyBridging.toJavaObject(p_1, options: []).toJavaParameter(options: [])
                    let p_2_java = Int32(p_2).toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_identity_2_methodID, options: [], args: [p_0_java, p_1_java, p_2_java])
                    return AnyBridging.fromJavaObject(f_return_java, options: []) as! T
                }
            }
            nonisolated private static var Java_identity_2_methodID: JavaMethodID { Java_class.getMethodID(name: "identity", sig: "(Ljava/lang/Object;Ljava/lang/Object;I)Ljava/lang/Object;")! }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C<Any>.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testConstrainedGenericClass() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol P {
        }
        public class C<T> where T: P {
            public var value: T
        
            public init(value: T) {
                self.value = value
            }
        }
        #endif
        """, kotlin: """
        interface P {
        }
        @Suppress("MUST_BE_INITIALIZED", "MUST_BE_INITIALIZED_OR_FINAL_OR_ABSTRACT")
        open class C<T>: skip.lib.SwiftProjecting where T: P {
            open var value: T
                get() = field.sref({ this.value = it })
                set(newValue) {
                    field = newValue.sref()
                }
        
            constructor(value: T) {
                this.value = value
            }
        
            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        
            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        """, swiftBridgeSupport: """
        public protocol P {
        }
        public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        public class C<T>: BridgedFromKotlin, BridgedFinalClass where T: P {
            nonisolated private static var Java_class: JClass { try! JClass(name: "C") }
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        
            public var value: T {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_get_value_methodID, options: [], args: [])
                        return AnyBridging.fromJavaObject(value_java, options: []) as! T
                    }
                }
                set {
                    jniContext {
                        let value_java = AnyBridging.toJavaObject(newValue, options: [])!.toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_value_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static var Java_get_value_methodID: JavaMethodID { Java_class.getMethodID(name: "getValue", sig: "()Ljava/lang/Object;")! }
            nonisolated private static var Java_set_value_methodID: JavaMethodID { Java_class.getMethodID(name: "setValue", sig: "(Ljava/lang/Object;)V")! }
        
            public init(value p_0: T) {
                Java_peer = jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static var Java_constructor_0_methodID: JavaMethodID { Java_class.getMethodID(name: "<init>", sig: "(Ljava/lang/Object;)V")! }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C<P>.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testGenericStruct() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public struct S<T> {
            public var value: T
        
            public init(value: T) {
            }
        
            public func identity(p: T, o: T? = nil, _ i: Int) -> T {
                return p
            }
            public mutating func mutatingVoid() {
            }
            public mutating func mutatingRet(p: T) -> Int {
                return 0
            }
        }
        #endif
        """, kotlin: """
        @Suppress("MUST_BE_INITIALIZED")
        class S<T>: MutableStruct, skip.lib.SwiftProjecting {
            var value: T
                get() = field.sref({ this.value = it })
                set(newValue) {
                    @Suppress("NAME_SHADOWING") val newValue = newValue.sref()
                    willmutate()
                    field = newValue
                    didmutate()
                }

            constructor(value: T) {
            }

            fun identity(p: T, o: T? = null, i: Int): T = p.sref()
            fun mutatingVoid() = Unit
            fun mutatingRet(p: T): Int {
                willmutate()
                try {
                    return 0
                } finally {
                    didmutate()
                }
            }

            private constructor(copy: MutableStruct) {
                @Suppress("NAME_SHADOWING", "UNCHECKED_CAST") val copy = copy as S<T>
                this.value = copy.value
            }

            override var supdate: ((Any) -> Unit)? = null
            override var smutatingcount = 0
            override fun scopy(): MutableStruct = S<T>(this as MutableStruct)

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public struct S<T>: BridgedFromKotlin {
            nonisolated private static var Java_class: JClass { try! JClass(name: "S") }
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated private static var Java_scopy_methodID: JavaMethodID { Java_class.getMethodID(name: "scopy", sig: "()Lskip/lib/MutableStruct;")! }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            public var value: T {
                get {
                    return jniContext {
                        let value_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_get_value_methodID, options: [], args: [])
                        return AnyBridging.fromJavaObject(value_java, options: []) as! T
                    }
                }
                set {
                    jniContext {
                        Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                        let value_java = AnyBridging.toJavaObject(newValue, options: [])!.toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_value_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static var Java_get_value_methodID: JavaMethodID { Java_class.getMethodID(name: "getValue", sig: "()Ljava/lang/Object;")! }
            nonisolated private static var Java_set_value_methodID: JavaMethodID { Java_class.getMethodID(name: "setValue", sig: "(Ljava/lang/Object;)V")! }

            public init(value p_0: T) {
                Java_peer = jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static var Java_constructor_0_methodID: JavaMethodID { Java_class.getMethodID(name: "<init>", sig: "(Ljava/lang/Object;)V")! }

            public func identity(p p_0: T, o p_1: T? = nil, _ p_2: Int) -> T {
                return jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let p_1_java = AnyBridging.toJavaObject(p_1, options: []).toJavaParameter(options: [])
                    let p_2_java = Int32(p_2).toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_identity_1_methodID, options: [], args: [p_0_java, p_1_java, p_2_java])
                    return AnyBridging.fromJavaObject(f_return_java, options: []) as! T
                }
            }
            nonisolated private static var Java_identity_1_methodID: JavaMethodID { Java_class.getMethodID(name: "identity", sig: "(Ljava/lang/Object;Ljava/lang/Object;I)Ljava/lang/Object;")! }

            public mutating func mutatingVoid() {
                jniContext {
                    Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                    try! Java_peer.call(method: Self.Java_mutatingVoid_2_methodID, options: [], args: [])
                }
            }
            nonisolated private static var Java_mutatingVoid_2_methodID: JavaMethodID { Java_class.getMethodID(name: "mutatingVoid", sig: "()V")! }

            public mutating func mutatingRet(p p_0: T) -> Int {
                return jniContext {
                    Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_mutatingRet_3_methodID, options: [], args: [p_0_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static var Java_mutatingRet_3_methodID: JavaMethodID { Java_class.getMethodID(name: "mutatingRet", sig: "(Ljava/lang/Object;)I")! }
        }
        @_cdecl("Java_S_Swift_1projectionImpl")
        public func S_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = S<Any>.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testGenericProtocol() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol P {
            associatedtype T
            func f(p: T) -> T
        }
        public final class C: P {
            public func f(p: Int) -> Int {
                return p
            }
        }
        #endif
        """, kotlin: """
        interface P<T> {
            fun f(p: T): T
        }
        class C: P<Int>, skip.lib.SwiftProjecting {
            override fun f(p: Int): Int = p

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """
        public protocol P {
            associatedtype T

            func f(p p_0: T) -> T
        }
        public final class P_BridgeImpl<T>: P, BridgedFromKotlin {
            nonisolated private static var Java_class: JClass { try! JClass(name: "P") }
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public func f(p p_0: T) -> T {
                return jniContext {
                    let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                    let f_return_java: JavaObjectPointer = try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [p_0_java])
                    return AnyBridging.fromJavaObject(f_return_java, options: []) as! T
                }
            }
            nonisolated private static var Java_f_0_methodID: JavaMethodID { Java_class.getMethodID(name: "f", sig: "(Ljava/lang/Object;)Ljava/lang/Object;")! }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        public final class C: P, BridgedFromKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }

            public func f(p p_0: Int) -> Int {
                return jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let f_return_java: Int32 = try! Java_peer.call(method: Self.Java_f_0_methodID, options: [], args: [p_0_java])
                    return Int(f_return_java)
                }
            }
            nonisolated private static let Java_f_0_methodID = Java_class.getMethodID(name: "f", sig: "(I)I")!
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testGenericEnum() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public enum E<T> {
            case a(T)
            case b
        
            public func aValue() -> T? {
                switch self {
                case .a(let value):
                    return value
                case .b:
                    return nil
                
            }
        }
        #endif
        """, kotlin: """
        sealed class E<out T>: skip.lib.SwiftProjecting {
            class ACase<T>(val associated0: T): E<T>() {
            }
            class BCase: E<Nothing>() {
            }

            fun aValue(): T? {
                when (this) {
                    is E.ACase -> {
                        val value = this.associated0
                        return value.sref()
                    }
                    is E.BCase -> return null
                }
            }

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
                fun <T> a(associated0: T): E<T> = ACase(associated0)
                val b: E<Nothing> = BCase()
            }
        }
        """, swiftBridgeSupport: """
        public enum E<T>: BridgedFromKotlin {
            nonisolated private static var Java_class: JClass { try! JClass(name: "E") }
            nonisolated private var Java_peer: JavaObjectPointer {
                return toJavaObject(options: [])!
            }
            nonisolated private static var Java_Companion_class: JClass { try! JClass(name: "E$Companion") }
            nonisolated private static var Java_Companion: JObject { JObject(Java_class.getStatic(field: Java_class.getStaticFieldID(name: "Companion", sig: "LE$Companion;")!, options: [])) }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let className = Java_className(of: obj!, options: options)
                return fromJavaClassName(className, obj!, options: options)
            }
            nonisolated fileprivate static func fromJavaClassName(_ className: String, _ obj: JavaObjectPointer, options: JConvertibleOptions) -> Self {
                switch className {
                case "E$ACase":
                    let associated0_java: JavaObjectPointer = try! obj.call(method: Self.Java_a_associated0_methodID, options: options, args: [])
                    let associated0 = AnyBridging.fromJavaObject(associated0_java, options: []) as! T
                    return .a(associated0)
                case "E$BCase":
                    return .b
                default: fatalError()
                }
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                switch self {
                case .a(let associated0):
                    let associated0_java = AnyBridging.toJavaObject(associated0, options: options)!.toJavaParameter(options: options)
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_a_methodID, options: options, args: [associated0_java])
                case .b:
                    return try! Self.Java_Companion.call(method: Self.Java_Companion_b_methodID, options: options, args: [])
                }
            }
            nonisolated private static var Java_a_class: JClass { try! JClass(name: "E$ACase") }
            nonisolated private static var Java_a_associated0_methodID: JavaMethodID { Java_a_class.getMethodID(name: "getAssociated0", sig: "()Ljava/lang/Object;")! }
            nonisolated private static var Java_Companion_a_methodID: JavaMethodID { Java_Companion_class.getMethodID(name: "a", sig: "(Ljava/lang/Object;)LE;")! }
            nonisolated private static var Java_Companion_b_methodID: JavaMethodID { Java_Companion_class.getMethodID(name: "getB", sig: "()LE;")! }

            case `a`(T)

            case `b`

            public func aValue() -> T? {
                return jniContext {
                    let f_return_java: JavaObjectPointer? = try! Java_peer.call(method: Self.Java_aValue_0_methodID, options: [], args: [])
                    return AnyBridging.fromJavaObject(f_return_java, options: []) as! T?
                }
            }
            nonisolated private static var Java_aValue_0_methodID: JavaMethodID { Java_class.getMethodID(name: "aValue", sig: "()Ljava/lang/Object;")! }
        }
        @_cdecl("Java_E_Swift_1projectionImpl")
        public func E_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = E<Any>.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testGenericFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f<T>(p: T) -> T {
            return p
        }
        #endif
        """, kotlin: """
        fun <T> f(p: T): T = p.sref()
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f<T>(p p_0: T) -> T {
            return jniContext {
                let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                let f_return_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
                return AnyBridging.fromJavaObject(f_return_java, options: []) as! T
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(Ljava/lang/Object;)Ljava/lang/Object;")!
        """, transformers: transformers)
    }

    func testConstrainedGenericFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public protocol P {
        }
        public class C {
        }
        public func f<Param, Ret>(p: Param) -> Ret where Param: P, Param: C, Ret: P {
            return p
        }
        #endif
        """, kotlin: """
        interface P {
        }
        open class C: skip.lib.SwiftProjecting {

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object: CompanionClass() {
            }
            open class CompanionClass {
            }
        }
        fun <Param, Ret> f(p: Param): Ret where Param: P, Param: C, Ret: P = p
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public protocol P {
        }
        public final class P_BridgeImpl: P, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "P")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        public class C: BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated public let Java_peer: JObject
            nonisolated public required init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public init(Java_peer: JObject) {
                self.Java_peer = Java_peer
            }
            public init() {
                Java_peer = jniContext {
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: [], args: [])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "()V")!
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        public func f<Param, Ret>(p p_0: Param) -> Ret where Param: P, Param: C, Ret: P {
            return jniContext {
                let p_0_java = p_0.toJavaObject(options: [])!.toJavaParameter(options: [])
                let f_return_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java])
                return AnyBridging.fromJavaObject(f_return_java, options: []) as! Ret
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "f", sig: "(Ljava/lang/Object;)Ljava/lang/Object;")!
        """, transformers: transformers)
    }

    func testAsyncGenericFunction() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        public func f<T>(p: T) async throws -> T {
            return p
        }
        #endif
        """, kotlin: """
        suspend fun <T> f(p: T): T = Async.run l@{
            return@l p.sref()
        }
        fun <T> callback_f(p: T, f_return_callback: (T?, Throwable?) -> Unit): kotlinx.coroutines.Job {
            val f_job = kotlinx.coroutines.Job()
            Task {
                try {
                    val f_return = kotlinx.coroutines.withContext(f_job) { f(p = p) }
                    f_return_callback(f_return, null)
                } catch(t: Throwable) {
                    f_return_callback(null, t)
                }
            }
            return f_job
        }
        """, swiftBridgeSupport: """
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public func f<T>(p p_0: T) async throws -> T {
            let f_job = BridgedJob()
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { f_continuation in
                    let f_return_callback: @Sendable (T?, JavaObjectPointer?) -> Void = { f_return, f_error in
                        if let f_error {
                            f_continuation.resume(throwing: f_job.error(f_error, options: []))
                        } else {
                            nonisolated(unsafe) let f_return_value = f_return!
                            f_continuation.resume(returning: f_return_value)
                        }
                    }
                    jniContext {
                        let f_return_callback_java = SwiftClosure2.javaObject(for: f_return_callback, options: []).toJavaParameter(options: [])
                        let p_0_java = AnyBridging.toJavaObject(p_0, options: [])!.toJavaParameter(options: [])
                        let f_job_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_f_0_methodID, options: [], args: [p_0_java, f_return_callback_java])
                        f_job.attach(f_job_java)
                    }
                }
            } onCancel: {
                f_job.cancel()
            }
        }
        private let Java_f_0_methodID = Java_SourceKt.getStaticMethodID(name: "callback_f", sig: "(Ljava/lang/Object;Lkotlin/jvm/functions/Function2;)Lkotlinx/coroutines/Job;")!
        """, transformers: transformers)
    }

    func testImports() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        import Foundation
        public var i: Int {
            return 1
        }
        #endif
        """, kotlin: """
        import skip.foundation.*
        val i: Int
            get() = 1
        """, swiftBridgeSupport: """

        import Foundation
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        public var i: Int {
            get {
                return jniContext {
                    let value_java: Int32 = try! Java_SourceKt.callStatic(method: Java_get_i_methodID, options: [], args: [])
                    return Int(value_java)
                }
            }
        }
        private let Java_get_i_methodID = Java_SourceKt.getStaticMethodID(name: "getI", sig: "()I")!
        """, transformers: transformers)
    }

    func testIfNotSkipBridgeWarning() async throws {
        try await checkProducesMessage(swift: """
        public let i = 1
        """, transformers: transformers)

        try await check(swift: """
        // Some comments here
        
        import Foundation
        
        private var x = 0
        
        #if !SKIP_BRIDGE
        public let i = 1
        #endif
        
        // More stuff here
        """, kotlin: """
        // Some comments here

        import skip.foundation.*

        private var x = 0

        val i = 1

        // More stuff here
        """, swiftBridgeSupport: """

        import Foundation
        public let i: Int = 1
        """, transformers: transformers)
    }

    func testView() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        import SwiftUI
        public struct V: View {
            @State public var i = 0
            public var body: some View {
            }
        }
        #endif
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
        class V: View, skip.lib.SwiftProjecting {
            var i: Int
                get() = _i.wrappedValue
                set(newValue) {
                    _i.wrappedValue = newValue
                }
            var _i: skip.ui.State<Int>
            fun body(): View {
                return ComposeBuilder { composectx: ComposeContext -> ComposeResult.ok }
            }

            @Composable
            @Suppress("UNCHECKED_CAST")
            override fun Evaluate(context: ComposeContext, options: Int): kotlin.collections.List<Renderable> {
                val rememberedi by rememberSaveable(stateSaver = context.stateSaver as Saver<skip.ui.State<Int>, Any>) { mutableStateOf(_i) }
                _i = rememberedi

                return super.Evaluate(context, options)
            }

            constructor(i: Int = 0) {
                this._i = skip.ui.State(i)
            }

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any

            companion object {
            }
        }
        """, swiftBridgeSupport: """

        import SkipFuseUI
        public struct V: SkipUI.View, SkipSwiftUI.View, SkipSwiftUI.SkipUIBridging, BridgedFromKotlin {
            nonisolated private static let Java_class = try! JClass(name: "V")
            nonisolated public var Java_peer: JObject
            nonisolated public init(Java_ptr: JavaObjectPointer) {
                Java_peer = JObject(Java_ptr)
            }
            nonisolated public static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                return .init(Java_ptr: obj!)
            }
            nonisolated public func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                return Java_peer.safePointer()
            }
            public typealias Body = Never
            nonisolated public var Java_view: any SkipUI.View {
                return self
            }

            public var i: Int {
                get {
                    return jniContext {
                        let value_java: Int32 = try! Java_peer.call(method: Self.Java_get_i_methodID, options: [], args: [])
                        return Int(value_java)
                    }
                }
                set {
                    jniContext {
                        Java_peer = try! JObject(Java_peer.call(method: Self.Java_scopy_methodID, options: [], args: []))
                        let value_java = Int32(newValue).toJavaParameter(options: [])
                        try! Java_peer.call(method: Self.Java_set_i_methodID, options: [], args: [value_java])
                    }
                }
            }
            nonisolated private static let Java_get_i_methodID = Java_class.getMethodID(name: "getI", sig: "()I")!
            nonisolated private static let Java_set_i_methodID = Java_class.getMethodID(name: "setI", sig: "(I)V")!

            public init(i p_0: Int) {
                Java_peer = jniContext {
                    let p_0_java = Int32(p_0).toJavaParameter(options: [])
                    let ptr = try! Self.Java_class.create(ctor: Self.Java_constructor_0_methodID, options: [], args: [p_0_java])
                    return JObject(ptr)
                }
            }
            nonisolated private static let Java_constructor_0_methodID = Java_class.getMethodID(name: "<init>", sig: "(I)V")!
        }
        @_cdecl("Java_V_Swift_1projectionImpl")
        public func V_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = V.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testViewExtension() async throws {
        try await check(swift: """
        #if !SKIP_BRIDGE
        import SwiftUI
        extension View {
            public var myModifierVar: some View {
                return EmptyView()
            }
            public func myModifierFunc(i: Int) -> some View {
                return EmptyView()
            }
        }
        #endif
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

        val View.myModifierVar: View
            get() = EmptyView()
        fun View.myModifierFunc(i: Int): View = EmptyView()
        """, swiftBridgeSupport: """

        import SkipFuseUI
        private let Java_SourceKt = try! JClass(name: "SourceKt")
        extension SkipSwiftUI.View {
            public var myModifierVar: (some SkipSwiftUI.View) {
                get {
                    return SkipSwiftUI.ModifierView(target: self) { target in
                        return jniContext {
                            let target_java = (target.Java_viewOrEmpty as! JConvertible).toJavaObject(options: [])!.toJavaParameter(options: [])
                            let value_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_get_myModifierVar_methodID, options: [], args: [target_java])
                            return JavaBackedView(value_java)!
                        }
                    }
                }
            }
        }
        private let Java_get_myModifierVar_methodID = Java_SourceKt.getStaticMethodID(name: "getMyModifierVar", sig: "(Lskip/ui/View;)Lskip/ui/View;")!
        extension SkipSwiftUI.View {
            public func myModifierFunc(i p_0: Int) -> (some SkipSwiftUI.View) {
                return SkipSwiftUI.ModifierView(target: self) { target in
                    return jniContext {
                        let target_java = (target.Java_viewOrEmpty as! JConvertible).toJavaObject(options: [])!.toJavaParameter(options: [])
                        let p_0_java = Int32(p_0).toJavaParameter(options: [])
                        let f_return_java: JavaObjectPointer = try! Java_SourceKt.callStatic(method: Java_myModifierFunc_0_methodID, options: [], args: [target_java, p_0_java])
                        return JavaBackedView(f_return_java)!
                    }
                }
            }
        }
        private let Java_myModifierFunc_0_methodID = Java_SourceKt.getStaticMethodID(name: "myModifierFunc", sig: "(Lskip/ui/View;I)Lskip/ui/View;")!
        """, transformers: transformers)
    }

    func testBridgeNonPublic() async throws {
        try await check(swiftBridge: """
        #if !SKIP_BRIDGE
        // SKIP @bridge
        var s = ""
        #endif
        """, kotlin: """
        internal var s: String
            get() = Swift_s()
            set(newValue) {
                Swift_s_set(newValue)
            }
        private external fun Swift_s(): String
        private external fun Swift_s_set(value: String)
        """, swiftBridgeSupport: """
        @_cdecl("Java_BridgeKt_Swift_1s")
        public func BridgeKt_Swift_s(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) -> JavaString {
            return s.toJavaObject(options: [])!
        }
        @_cdecl("Java_BridgeKt_Swift_1s_1set")
        public func BridgeKt_Swift_s_set(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ value: JavaString) {
            s = String.fromJavaObject(value, options: [])
        }
        """, transformers: transformers)

        try await check(swiftBridge: """
        #if !SKIP_BRIDGE
        // SKIP @bridge
        func f() { }
        #endif
        """, kotlin: """
        internal fun f(): Unit = Swift_f_0()
        private external fun Swift_f_0()
        """, swiftBridgeSupport: """
        @_cdecl("Java_BridgeKt_Swift_1f_10")
        public func BridgeKt_Swift_f_0(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) {
            f()
        }
        """, transformers: transformers)

        try await check(swiftBridge: """
        #if !SKIP_BRIDGE
        // SKIP @bridge
        final class C {
            // SKIP @bridge
            var i = 0
        }
        #endif
        """, kotlin: """
        internal class C: skip.bridge.SwiftPeerBridged, skip.lib.SwiftProjecting {
            var Swift_peer: skip.bridge.SwiftObjectPointer = skip.bridge.SwiftObjectNil

            constructor(Swift_peer: skip.bridge.SwiftObjectPointer, marker: skip.bridge.SwiftPeerMarker?) {
                this.Swift_peer = Swift_peer
            }

            fun finalize() {
                Swift_release(Swift_peer)
                Swift_peer = skip.bridge.SwiftObjectNil
            }
            private external fun Swift_release(Swift_peer: skip.bridge.SwiftObjectPointer)

            constructor() {
                Swift_peer = Swift_constructor()
            }
            private external fun Swift_constructor(): skip.bridge.SwiftObjectPointer

            override fun Swift_peer(): skip.bridge.SwiftObjectPointer = Swift_peer

            override fun equals(other: Any?): Boolean {
                if (other !is skip.bridge.SwiftPeerBridged) return false
                return Swift_peer == other.Swift_peer()
            }

            override fun hashCode(): Int = Swift_peer.hashCode()

            internal var i: Int
                get() = Swift_i(Swift_peer)
                set(newValue) {
                    Swift_i_set(Swift_peer, newValue)
                }
            private external fun Swift_i(Swift_peer: skip.bridge.SwiftObjectPointer): Int
            private external fun Swift_i_set(Swift_peer: skip.bridge.SwiftObjectPointer, value: Int)

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        }
        """, swiftBridgeSupport: """
        extension C: BridgedToKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let ptr = SwiftObjectPointer.peer(of: obj!, options: options)
                return ptr.pointee()!
            }
            nonisolated func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                let Swift_peer = SwiftObjectPointer.pointer(to: self, retain: true)
                return try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: options, args: [Swift_peer.toJavaParameter(options: options), (nil as JavaObjectPointer?).toJavaParameter(options: options)])
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "(JLskip/bridge/SwiftPeerMarker;)V")!
        }
        @_cdecl("Java_C_Swift_1constructor")
        public func C_Swift_constructor(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) -> SwiftObjectPointer {
            let f_return_swift = C()
            return SwiftObjectPointer.pointer(to: f_return_swift, retain: true)
        }
        @_cdecl("Java_C_Swift_1release")
        nonisolated public func C_Swift_release(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) {
            Swift_peer.release(as: C.self)
        }
        @_cdecl("Java_C_Swift_1i")
        public func C_Swift_i(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) -> Int32 {
            let peer_swift: C = Swift_peer.pointee()!
            return Int32(peer_swift.i)
        }
        @_cdecl("Java_C_Swift_1i_1set")
        public func C_Swift_i_set(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer, _ value: Int32) {
            let peer_swift: C = Swift_peer.pointee()!
            peer_swift.i = Int(value)
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testBridgeMembers() async throws {
        try await check(swiftBridge: """
        #if !SKIP_BRIDGE
        // SKIP @bridgeMembers
        final class C {
            var i = 0
            private var x = 1
        }
        #endif
        """, kotlin: """
        internal class C: skip.bridge.SwiftPeerBridged, skip.lib.SwiftProjecting {
            var Swift_peer: skip.bridge.SwiftObjectPointer = skip.bridge.SwiftObjectNil

            constructor(Swift_peer: skip.bridge.SwiftObjectPointer, marker: skip.bridge.SwiftPeerMarker?) {
                this.Swift_peer = Swift_peer
            }

            fun finalize() {
                Swift_release(Swift_peer)
                Swift_peer = skip.bridge.SwiftObjectNil
            }
            private external fun Swift_release(Swift_peer: skip.bridge.SwiftObjectPointer)

            constructor() {
                Swift_peer = Swift_constructor()
            }
            private external fun Swift_constructor(): skip.bridge.SwiftObjectPointer

            override fun Swift_peer(): skip.bridge.SwiftObjectPointer = Swift_peer

            override fun equals(other: Any?): Boolean {
                if (other !is skip.bridge.SwiftPeerBridged) return false
                return Swift_peer == other.Swift_peer()
            }

            override fun hashCode(): Int = Swift_peer.hashCode()

            internal var i: Int
                get() = Swift_i(Swift_peer)
                set(newValue) {
                    Swift_i_set(Swift_peer, newValue)
                }
            private external fun Swift_i(Swift_peer: skip.bridge.SwiftObjectPointer): Int
            private external fun Swift_i_set(Swift_peer: skip.bridge.SwiftObjectPointer, value: Int)

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        }
        """, swiftBridgeSupport: """
        extension C: BridgedToKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let ptr = SwiftObjectPointer.peer(of: obj!, options: options)
                return ptr.pointee()!
            }
            nonisolated func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                let Swift_peer = SwiftObjectPointer.pointer(to: self, retain: true)
                return try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: options, args: [Swift_peer.toJavaParameter(options: options), (nil as JavaObjectPointer?).toJavaParameter(options: options)])
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "(JLskip/bridge/SwiftPeerMarker;)V")!
        }
        @_cdecl("Java_C_Swift_1constructor")
        public func C_Swift_constructor(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) -> SwiftObjectPointer {
            let f_return_swift = C()
            return SwiftObjectPointer.pointer(to: f_return_swift, retain: true)
        }
        @_cdecl("Java_C_Swift_1release")
        nonisolated public func C_Swift_release(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) {
            Swift_peer.release(as: C.self)
        }
        @_cdecl("Java_C_Swift_1i")
        public func C_Swift_i(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) -> Int32 {
            let peer_swift: C = Swift_peer.pointee()!
            return Int32(peer_swift.i)
        }
        @_cdecl("Java_C_Swift_1i_1set")
        public func C_Swift_i_set(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer, _ value: Int32) {
            let peer_swift: C = Swift_peer.pointee()!
            peer_swift.i = Int(value)
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }

    func testExtensionBridgeMembers() async throws {
        try await check(swiftBridge: """
        #if !SKIP_BRIDGE
        // SKIP @bridge
        final class C {
            var s = ""
        }
        // SKIP @bridgeMembers
        extension C {
            var i = 1
        }
        #endif
        """, kotlin: """
        internal class C: skip.bridge.SwiftPeerBridged, skip.lib.SwiftProjecting {
            var Swift_peer: skip.bridge.SwiftObjectPointer = skip.bridge.SwiftObjectNil

            constructor(Swift_peer: skip.bridge.SwiftObjectPointer, marker: skip.bridge.SwiftPeerMarker?) {
                this.Swift_peer = Swift_peer
            }

            fun finalize() {
                Swift_release(Swift_peer)
                Swift_peer = skip.bridge.SwiftObjectNil
            }
            private external fun Swift_release(Swift_peer: skip.bridge.SwiftObjectPointer)

            constructor() {
                Swift_peer = Swift_constructor()
            }
            private external fun Swift_constructor(): skip.bridge.SwiftObjectPointer

            override fun Swift_peer(): skip.bridge.SwiftObjectPointer = Swift_peer

            override fun equals(other: Any?): Boolean {
                if (other !is skip.bridge.SwiftPeerBridged) return false
                return Swift_peer == other.Swift_peer()
            }

            override fun hashCode(): Int = Swift_peer.hashCode()

            internal open var i: Int
                get() = Swift_i(Swift_peer)
                set(newValue) {
                    Swift_i_set(Swift_peer, newValue)
                }
            private external fun Swift_i(Swift_peer: skip.bridge.SwiftObjectPointer): Int
            private external fun Swift_i_set(Swift_peer: skip.bridge.SwiftObjectPointer, value: Int)

            override fun Swift_projection(options: Int): () -> Any = Swift_projectionImpl(options)
            private external fun Swift_projectionImpl(options: Int): () -> Any
        }
        """, swiftBridgeSupport: """
        extension C: BridgedToKotlin, BridgedFinalClass {
            nonisolated private static let Java_class = try! JClass(name: "C")
            nonisolated static func fromJavaObject(_ obj: JavaObjectPointer?, options: JConvertibleOptions) -> Self {
                let ptr = SwiftObjectPointer.peer(of: obj!, options: options)
                return ptr.pointee()!
            }
            nonisolated func toJavaObject(options: JConvertibleOptions) -> JavaObjectPointer? {
                let Swift_peer = SwiftObjectPointer.pointer(to: self, retain: true)
                return try! Self.Java_class.create(ctor: Self.Java_constructor_methodID, options: options, args: [Swift_peer.toJavaParameter(options: options), (nil as JavaObjectPointer?).toJavaParameter(options: options)])
            }
            nonisolated private static let Java_constructor_methodID = Java_class.getMethodID(name: "<init>", sig: "(JLskip/bridge/SwiftPeerMarker;)V")!
        }
        @_cdecl("Java_C_Swift_1constructor")
        public func C_Swift_constructor(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer) -> SwiftObjectPointer {
            let f_return_swift = C()
            return SwiftObjectPointer.pointer(to: f_return_swift, retain: true)
        }
        @_cdecl("Java_C_Swift_1release")
        nonisolated public func C_Swift_release(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) {
            Swift_peer.release(as: C.self)
        }
        @_cdecl("Java_C_Swift_1i")
        public func C_Swift_i(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer) -> Int32 {
            let peer_swift: C = Swift_peer.pointee()!
            return Int32(peer_swift.i)
        }
        @_cdecl("Java_C_Swift_1i_1set")
        public func C_Swift_i_set(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ Swift_peer: SwiftObjectPointer, _ value: Int32) {
            let peer_swift: C = Swift_peer.pointee()!
            peer_swift.i = Int(value)
        }
        @_cdecl("Java_C_Swift_1projectionImpl")
        public func C_Swift_projectionImpl(_ Java_env: JNIEnvPointer, _ Java_target: JavaObjectPointer, _ options: Int32) -> JavaObjectPointer {
            let projection = C.fromJavaObject(Java_target, options: JConvertibleOptions(rawValue: Int(options)))
            let factory: () -> Any = { projection }
            return SwiftClosure0.javaObject(for: factory, options: [])!
        }
        """, transformers: transformers)
    }
}
