import XCTest

final class BuiltinTypeTests: XCTestCase {
    func testBuiltinTypeConversions() async throws {
        try await check(swift: """
        {
            var a: Any
            var ao: AnyObject
            var b: Bool
            var c: Character
            var d: Double
            var f: Float
            var i: Int
            var i8: Int8
            var i16: Int16
            var i32: Int32
            var i64: Int64
            var i128: Int128
            var s: String
            var ui: UInt
            var ui8: UInt8
            var ui16: UInt16
            var ui32: UInt32
            var ui64: UInt64
            var ui128: UInt128
            var v: Void
        }
        """, kotlin: """
        { ->
            var a: Any
            var ao: Any
            var b: Boolean
            var c: Char
            var d: Double
            var f: Float
            var i: Int
            var i8: Byte
            var i16: Short
            var i32: Int
            var i64: Long
            var i128: BigInteger
            var s: String
            var ui: UInt
            var ui8: UByte
            var ui16: UShort
            var ui32: UInt
            var ui64: ULong
            var ui128: BigInteger
            var v: Unit
        }
        """)
    }

    func testContainerTypeConversions() async throws {
        try await check(swift: """
        {
            var a: [Any]
            var ai: [Int]
            var abi: [Int128]
            var ai2: Array<Int>
            var ai3 = Array<Int>()
            var m: [Any: Any]
            var mis: [Int: String]
            var mis2: Dictionary<Int, String>
            var mis3 = Dictionary<Int, String>()
            var mkis = Dictionary<Int, String>.Key()
            var mkis2 = Dictionary<Int, String>.Key<Int, String>()
            var s: Set<Any>
            var si: Set<Int>
            var si3 = Set<Int>()
            var tis: (Int, String)
            var tis2: (Int, String, Double)
        }
        """, kotlin: """
        import skip.lib.Array
        import skip.lib.Set

        { ->
            var a: Array<Any>
            var ai: Array<Int>
            var abi: Array<BigInteger>
            var ai2: Array<Int>
            var ai3 = Array<Int>()
            var m: Dictionary<Any, Any>
            var mis: Dictionary<Int, String>
            var mis2: Dictionary<Int, String>
            var mis3 = Dictionary<Int, String>()
            var mkis = Dictionary.Key()
            var mkis2 = Dictionary.Key<Int, String>()
            var s: Set<Any>
            var si: Set<Int>
            var si3 = Set<Int>()
            var tis: Tuple2<Int, String>
            var tis2: Tuple3<Int, String, Double>
        }
        """)
    }

    func testCustomTypeConversions() async throws {
        try await check(swift: """
        var c: CustomType
        """, kotlin: """
        internal var c: CustomType
            get() = field.sref({ c = it })
            set(newValue) {
                field = newValue.sref()
            }
        """)
    }

    func testOptionalTypeConversions() async throws {
        try await check(swift: """
        var i: Int?
        var c: CustomType?
        var u: CustomType!
        """, kotlin: """
        internal var i: Int? = null
        internal var c: CustomType? = null
            get() = field.sref({ c = it })
            set(newValue) {
                field = newValue.sref()
            }
        internal var u: CustomType
            get() = ustorage.sref({ u = it })
            set(newValue) {
                ustorage = newValue.sref()
            }
        private lateinit var ustorage: CustomType
        """)
    }

    func testNumericMinMax() async throws {
        try await check(swift: """
        Double.min
        Float.max
        Int.min
        Int8.max
        Int16.min
        Int32.max
        Int64.min
        UInt.max
        UInt8.min
        UInt16.max
        UInt32.min
        UInt64.max
        """, kotlin: """
        Double.min
        Float.max
        Int.min
        Byte.max
        Short.min
        Int.max
        Long.min
        UInt.max
        UByte.min
        UShort.max
        UInt.min
        ULong.max
        """)
    }

    func testIntLiteral() async throws {
        try await check(swift: """
        123
        """, kotlin: """
        123
        """)

        try await check(swift: """
        -123
        """, kotlin: """
        -123
        """)

        try await check(swift: """
        123_000_000
        """, kotlin: """
        123_000_000
        """)
    }

    func testNumericCastRequired() async throws {
        try await check(swift: """
        let x: Float = Float(1.0)
        let y: Float = Float(1)
        let z: Float = Float(1 * 2)
        """, kotlin: """
        internal val x: Float = 1.0f
        internal val y: Float = 1f
        internal val z: Float = Float(1 * 2)
        """)

        try await check(swift: """
        let x = Float(1.0)
        let y = Float(1)
        let z = Float(1 * 2)
        """, kotlin: """
        internal val x = 1.0f
        internal val y = 1f
        internal val z = Float(1 * 2)
        """)

        try await checkProducesMessage(swift: """
        let x: Float = 1.0
        """)

        try await check(swift: """
        let x: UInt = UInt(1)
        let y: UInt64 = UInt64(1)
        let bi: UInt128 = UInt128(1)
        """, kotlin: """
        internal val x: UInt = 1U
        internal val y: ULong = 1UL
        internal val bi: BigInteger = BigIntegerInit(1)
        """)

        try await checkProducesMessage(swift: """
        let x: UInt = 1
        """)

        try await check(swift: """
        let i: Int = Int(1)
        let x: Int64 = Int64(1)
        let y: Int64 = Int64(1.0)
        let bi: Int128 = Int128(1)
        """, kotlin: """
        internal val i: Int = Int(1)
        internal val x: Long = 1L
        internal val y: Long = Long(1.0)
        internal val bi: BigInteger = BigIntegerInit(1)
        """)

        try await checkProducesMessage(swift: """
        let x: Int128 = 1
        """)
    }

    func testHexLiteral() async throws {
        try await check(swift: """
        0xABABAB
        """, kotlin: """
        0xABABAB
        """)
    }

    func testOctalLiteral() async throws {
        // Swift supports octal literals: https://docs.swift.org/swift-book/documentation/the-swift-programming-language/lexicalstructure/#Integer-Literals
        // Octal literals are not supported in Kotlin: https://kotlinlang.org/docs/numbers.html#literal-constants-for-numbers
        try await check(swift: """
        0o400
        """, kotlin: """
        256
        """)
    }

    func testStringLiteral() async throws {
        try await check(swift: """
        "abc"
        """, kotlin: """
        "abc"
        """)

        try await check(swift: """
        "1 + 1 = \\(1 + 1)"
        """, kotlin: """
        "1 + 1 = ${1 + 1}"
        """)

        try await check(swift: """
        "i = \\(i)"
        """, kotlin: """
        "i = ${i}"
        """)

        try await check(swift: """
        "It costs ${x}"
        """, kotlin: """
        "It costs \\${x}"
        """)

        // Swift's form-feed '\f' does not exist in Kotlin
        try await check(swift: #""\f""#, kotlin: #""\u000C""#)
        try await check(swift: #""\\f""#, kotlin: #""\\f""#)

        // Swift's null '\0' does not exist in Kotlin
        try await check(swift: #""a\0b""#, kotlin: #""a\u0000b""#)
        try await check(swift: #""\\0""#, kotlin: #""\\0""#)
    }

    func testUnicodeLiteralStrings() async throws {
        try await check(swift: #""\u{2665}""# , kotlin: #""\u2665""#)
        try await check(swift: #""\\u{2665}""# , kotlin: #""\\u{2665}""#)
        try await check(swift: #""\u2665""# , kotlin: #""\u2665""#)
    }

    func testRawStringLiteral() async throws {
        try await check(swift: """
        #"{"name":"John Smith","isEmployed":true,"age":30}"#
        """, kotlin: """
        \"""{"name":"John Smith","isEmployed":true,"age":30}""\"
        """)
    }

    func testDollarSignEscape() async throws {
        // Single-line strings can escape `$` with a backslash.
        try await check(swift: """
        "abc $xyz"
        """, kotlin: """
        "abc \\$xyz"
        """)

        try await check(swift: """
        "It costs $5.00"
        """, kotlin: """
        "It costs \\$5.00"
        """)

        // Raw (multi-line) Kotlin strings: backslash escape of `$` does NOT work
        // inside triple-quoted Kotlin strings, so the transpiler must emit the
        // `${"$"}` template form instead.
        try await check(swift: ##"#"$xyz"#"##, kotlin: ##""""${"$"}xyz""""##)

        try await check(swift: ##"#"abc $xyz"#"##, kotlin: ##""""abc ${"$"}xyz""""##)

        try await check(swift: ##"#"It costs $5.00"#"##, kotlin: ##""""It costs ${"$"}5.00""""##)

        try await check(swift: ##"#"a $ b $$ c"#"##, kotlin: ##""""a ${"$"} b ${"$"}${"$"} c""""##)

        // Raw string with literal backslash followed by `$`:
        // Kotlin triple-quoted strings treat backslashes literally,
        // so `\${"$"}` produces `\` + `$` in the resulting string.
        try await check(swift: ##"#"\$xyz"#"##, kotlin: ##""""\${"$"}xyz""""##)

        // Multi-line Swift triple-quoted string with `$`.
        try await check(swift: """
        let s = \"""
            abc $xyz
            \"""
        """, kotlin: """
        internal val s = \"""abc ${"$"}xyz""\"
        """)

        // Multi-line Swift string with `$` and an interpolation.
        try await check(swift: """
        let s = \"""
            abc $xyz \\(foo)
            \"""
        """, kotlin: """
        internal val s = \"""abc ${"$"}xyz ${foo}""\"
        """)

        // Multi-line Swift string spanning multiple lines with `$`.
        try await check(swift: """
        let s = \"""
            abc
            $xyz
            \"""
        """, kotlin: """
        internal val s = \"""abc
        ${"$"}xyz""\"
        """)
    }

    func testMultilineStringEscapes() async throws {
        // Kotlin triple-quoted strings do not process escapes
        try await check(swift: ##"""
        let s = """
            {"a": "x\\"y\\n"}
            tab\tquote\"heart\u{2665}\f\0 \(foo)
            """
        """##, kotlin: ##"""
        internal val s = """{"a": "x${"\\"}"y${"\\"}n"}
        tab${"\t"}quote${"\""}heart${"\u2665"}${"\u000C"}${"\u0000"} ${foo}"""
        """##)

        // Escapes next to escapes, letters, interpolations, `$` and quotes
        try await check(swift: ##"""
        let s = """
            \\\\\n\t \\n \\u{41}
            \n\(foo)\t $\n
            \"""
            """
        """##, kotlin: ##"""
        internal val s = """${"\\"}${"\\"}${"\n"}${"\t"} ${"\\"}n ${"\\"}u{41}
        ${"\n"}${foo}${"\t"} ${"$"}${"\n"}
        ${"\""}"""""
        """##)

        // Raw strings have no escapes
        try await check(swift: ##"#"a\nb"#"##, kotlin: ##""""a\nb""""##)
    }

    func testCharacterLiteral() async throws {
        try await check(swift: """
        let c1: Character = "a"
        let c2: Character = "'"
        """, kotlin: """
        internal val c1: Char = 'a'
        internal val c2: Char = '\\''
        """)
    }

    func testArrayLiteral() async throws {
        try await check(swift: """
        {
            let a = [1, 2, 3]
        }
        """, kotlin: """
        import skip.lib.Array

        { ->
            val a = arrayOf(1, 2, 3)
        }
        """)

        try await check(swift: """
        {
            let a: [Int] = [x, y, z]
        }
        """, kotlin: """
        import skip.lib.Array

        { ->
            val a: Array<Int> = arrayOf(x, y, z)
        }
        """)

        try await check(swift: """
        {
            let a = [Int]()
            let a = [[(String, String)]]()
        }
        """, kotlin: """
        import skip.lib.Array

        { ->
            val a = Array<Int>()
            val a = Array<Array<Tuple2<String, String>>>()
        }
        """)

        try await check(supportingSwift: """
        struct S {}
        """, swift: """
        {
            let a = [
                S(),
                S()
            ]
        }
        """, kotlin: """
        import skip.lib.Array

        { ->
            val a = arrayOf(
                S(),
                S()
            )
        }
        """)
    }

    func testDictionaryLiteral() async throws {
        try await check(swift: """
        {
            let d = [1: "a", 2: "b", 3: "c"]
        }
        """, kotlin: """
        { ->
            val d = dictionaryOf(Tuple2(1, "a"), Tuple2(2, "b"), Tuple2(3, "c"))
        }
        """)

        try await check(swift: """
        {
            let d: [Int: String] = [x: a, y: b, z: c]
        }
        """, kotlin: """
        { ->
            val d: Dictionary<Int, String> = dictionaryOf(Tuple2(x, a), Tuple2(y, b), Tuple2(z, c))
        }
        """)

        try await check(swift: """
        {
            let d = [Int: String]()
            let d = [[Int]: (String, String)]()
        }
        """, kotlin: """
        import skip.lib.Array
        
        { ->
            val d = Dictionary<Int, String>()
            val d = Dictionary<Array<Int>, Tuple2<String, String>>()
        }
        """)

        try await check(supportingSwift: """
        struct S {}
        """, swift: """
        {
            let d = [
                1: S(),
                2: S()
            ]
        }
        """, kotlin: """
        { ->
            val d = dictionaryOf(
                Tuple2(1, S()),
                Tuple2(2, S())
            )
        }
        """)
    }

    func testArrayLiteralToSetMapping() async throws {
        try await check(supportingSwift: """
        func setf(set: Set<Int>) {
        }
        """, swift: """
        {
            let s: Set<Int> = [1, 2, 3]
            setf(set: s)
            setf(set: [1, 2, 3])
        }
        """, kotlin: """
        import skip.lib.Set

        { ->
            val s: Set<Int> = setOf(1, 2, 3)
            setf(set = s)
            setf(set = setOf(1, 2, 3))
        }
        """)

        try await check(supportingSwift: """
        func setf(set: Set<Character>) {
        }
        """, swift: """
        {
            let s: Set<Character> = ["1", "2", "3"]
            setf(set: s)
            setf(set: ["1", "2", "\\n"])
        }
        """, kotlin: """
        import skip.lib.Set

        { ->
            val s: Set<Char> = setOf('1', '2', '3')
            setf(set = s)
            setf(set = setOf('1', '2', '\\n'))
        }
        """)
    }

    func testAnyObjectProtocols() async throws {
        try await check(swift: """
        protocol P: AnyObject {
        }
        """, kotlin: """
        internal interface P {
        }
        """)
    }

    func testContainerLiteralClassReference() async throws {
        try await check(swift: """
        {
            let atype = [Int].self
            let dtype = [String: Int].self
        }
        """, kotlin: """
        import skip.lib.Array

        { ->
            val atype = Array::class
            val dtype = Dictionary::class
        }
        """)
    }

    func testExpressibleByStringLiteralParameters() async throws {
        try await check(supportingSwift: """
        protocol ExpressibleByStringLiteral {
        }
        protocol ExpressibleByStringInterpolation: ExpressibleByStringLiteral {
        }
        struct LocalizedKey: ExpressibleByStringInterpolation {
            init(stringLiteral: String) {
            }
            init(stringInterpolation: Interpolation) {
            }
            struct Interpolation {
            }
        }
        class Text {
            init(_ string: String) {
            }
            init(_ string: LocalizedKey) {
            }
        }
        func NSLocalizedString(_ string: String) {
        }
        func NSLocalizedString(_ string: LocalizedKey) {
        }
        func localize(key: String, comment: String? = nil) {
        }
        func localize(key: LocalizedKey, comment: String? = nil) {
        }
        """, swift: """
        let str = ""
        Text("Hello!")
        Text("Hello \\(name)!")
        Text(str)
        NSLocalizedString("Hello!")
        NSLocalizedString("Hello \\(name)!")
        NSLocalizedString(str)
        localize(key: "Hello!")
        localize(key: "Hello!", comment: "Comment")
        localize(key: str, comment: "Comment")
        localize(key: "Hello \\(name)!")
        localize(key: "Hello \\(name)!", comment: "Comment")
        localize(key: str, comment: "Comment")
        """, kotlin: """
        internal val str = ""
        Text(LocalizedKey(stringLiteral = "Hello!"))
        Text({
            val str = LocalizedKey.Interpolation(literalCapacity = 0, interpolationCount = 0)
            str.appendLiteral("Hello ")
            str.appendInterpolation(name)
            str.appendLiteral("!")
            LocalizedKey(stringInterpolation = str)
        }())
        Text(str)
        NSLocalizedString(LocalizedKey(stringLiteral = "Hello!"))
        NSLocalizedString({
            val str = LocalizedKey.Interpolation(literalCapacity = 0, interpolationCount = 0)
            str.appendLiteral("Hello ")
            str.appendInterpolation(name)
            str.appendLiteral("!")
            LocalizedKey(stringInterpolation = str)
        }())
        NSLocalizedString(str)
        localize(key = LocalizedKey(stringLiteral = "Hello!"))
        localize(key = LocalizedKey(stringLiteral = "Hello!"), comment = "Comment")
        localize(key = str, comment = "Comment")
        localize(key = {
            val str = LocalizedKey.Interpolation(literalCapacity = 0, interpolationCount = 0)
            str.appendLiteral("Hello ")
            str.appendInterpolation(name)
            str.appendLiteral("!")
            LocalizedKey(stringInterpolation = str)
        }())
        localize(key = {
            val str = LocalizedKey.Interpolation(literalCapacity = 0, interpolationCount = 0)
            str.appendLiteral("Hello ")
            str.appendInterpolation(name)
            str.appendLiteral("!")
            LocalizedKey(stringInterpolation = str)
        }(), comment = "Comment")
        localize(key = str, comment = "Comment")
        """)
    }

    func testIntAssignedToFloatingPoint() async throws {
        try await check(supportingSwift: """
        func f(a: Int, b: Double) {
        }
        """, swift: """
        func g(p: Double = 1) {
            f(a: 1, b: 1.0)
            f(a: 1, b: 1)
            let b = 2
            f(a: 1, b: b)
        }
        """, kotlin: """
        internal fun g(p: Double = 1.0) {
            f(a = 1, b = 1.0)
            f(a = 1, b = 1.0)
            val b = 2
            f(a = 1, b = b)
        }
        """)

        try await check(supportingSwift: """
        func f(a: Int, b: Double) {
        }
        func f(a: Int, b: Int) {
        }
        """, swift: """
        func g() {
            f(a: 1, b: 1.1)
            f(a: 1, b: 1)
        }
        """, kotlin: """
        internal fun g() {
            f(a = 1, b = 1.1)
            f(a = 1, b = 1)
        }
        """)

        try await check(supportingSwift: """
        class C {
            var a = 1
            var b = 1.0
        }
        """, swift: """
        let c = C()
        c.a = 1
        c.b = 1
        """, kotlin: """
        internal val c = C()
        c.a = 1
        c.b = 1.0
        """)

        try await check(swift: """
        let a = 1
        let b: Int = 1
        let c: Double = 1.1
        let d: Double = 1
        """, kotlin: """
        internal val a = 1
        internal val b: Int = 1
        internal val c: Double = 1.1
        internal val d: Double = 1.0
        """)

        try await check(swift: """
        func f() {
            var a: Double = -1
            a = 2
        }
        """, kotlin: """
        internal fun f() {
            var a: Double = -1.0
            a = 2.0
        }
        """)
    }

    func testIntReturnedForFloatingPoint() async throws {
        try await check(swift: """
        func f() -> Double {
            return 1
        }
        func g() -> Double { 2 }
        var v1: Double {
            return 3
        }
        var v2: Double { 4 }
        """, kotlin: """
        internal fun f(): Double = 1.0
        internal fun g(): Double = 2.0
        internal val v1: Double
            get() = 3.0
        internal val v2: Double
            get() = 4.0
        """)
    }

    func testBoolToggle() async throws {
        try await check(swift: """
        {
            var flag: Bool = true
            flag.toggle()
        }
        """, kotlin: """
        { ->
            var flag: Boolean = true
            flag = !flag
        }
        """)
    }
}
