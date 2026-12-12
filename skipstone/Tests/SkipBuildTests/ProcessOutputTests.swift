import XCTest
@testable import SkipBuild

final class ProcessOutputTests: XCTestCase {
    func testDuplicatedSkipLibrariesHint() throws {
        // the swiftbuild error for Skip framework releases that predate SKIP_DYNAMIC_LIBRARIES (https://github.com/skiptools/skip/issues/714)
        let stderr = """
        error: Swift package product 'SkipLib-product' is linked as a static library by 'SkipAndroidBridge-product' and 'SkipBridge-product'. This will result in duplication of library code.
        error: Swift package product 'SkipUnit-product' is linked as a static library by 'SkipAndroidBridge-product' and 'SkipBridge-product'. This will result in duplication of library code.
        """
        let errorLine = try XCTUnwrap(ProcessOutput(exitCode: 1, stdout: "", stderr: stderr).scanErrorLine())
        XCTAssertTrue(errorLine.hasPrefix("error: Swift package product 'SkipLib-product'"))
        XCTAssertTrue(errorLine.hasSuffix(ProcessOutput.duplicatedSkipLibrariesHint), "hint should be appended once, after the errors")
        XCTAssertEqual(errorLine.components(separatedBy: ProcessOutput.duplicatedSkipLibrariesHint).count, 2, "hint should appear exactly once")

        // unrelated errors are passed through without the hint
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: "", stderr: "error: no such module 'Foo'").scanErrorLine(), "error: no such module 'Foo'")
    }

    func testGradleFailureBlock() throws {
        let stdout = """
        > Task :app:preBuild UP-TO-DATE
        > Task :app:checkDebugAarMetadata FAILED
        """
        let stderr = """

        FAILURE: Build failed with an exception.

        * What went wrong:
        Execution failed for task ':app:checkDebugAarMetadata'.
        > A failure occurred while executing com.android.build.gradle.internal.tasks.CheckAarMetadataWorkAction
           > An issue was found when checking AAR metadata:

               1.  Dependency 'some.library:1.0' requires libraries and applications that
                   depend on it to compile against version 37.1 or later of the
                   Android APIs.

        * Try:
        > Run with --stacktrace option to get the stack trace.
        > Get more help at https://help.gradle.org.

        BUILD FAILED in 3s
        """
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: stdout, stderr: stderr).scanErrorLine(), """
        * What went wrong:
        Execution failed for task ':app:checkDebugAarMetadata'.
        > A failure occurred while executing com.android.build.gradle.internal.tasks.CheckAarMetadataWorkAction
           > An issue was found when checking AAR metadata:
               1.  Dependency 'some.library:1.0' requires libraries and applications that
                   depend on it to compile against version 37.1 or later of the
                   Android APIs.
        """)
    }

    func testGradleScriptErrorAndMultipleFailures() throws {
        // a build script error has a "* Where:" section and is preceded by Kotlin "e: " lines
        let scriptError = """
        e: file:///p/build.gradle.kts:2:1: Unresolved reference 'android'.

        FAILURE: Build failed with an exception.

        * Where:
        Build file '/p/build.gradle.kts' line: 2

        * What went wrong:
        Script compilation error:

          Line 2: android { compileSdk = 37 }
                  ^ Unresolved reference 'android'.

        1 error

        * Try:
        > Run with --stacktrace option to get the stack trace.

        BUILD FAILED in 2s
        """
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: "", stderr: scriptError).scanErrorLine(), """
        e: file:///p/build.gradle.kts:2:1: Unresolved reference 'android'.
        * Where:
        Build file '/p/build.gradle.kts' line: 2
        * What went wrong:
        Script compilation error:
          Line 2: android { compileSdk = 37 }
                  ^ Unresolved reference 'android'.
        1 error
        """)

        // with --continue, each failure gets its own block, separated by "=====" lines
        let multipleFailures = """
        FAILURE: Build completed with 2 failures.

        1: Task failed with an exception.
        -----------
        * What went wrong:
        Execution failed for task ':a'.
        > first problem

        * Try:
        > Run with --stacktrace option to get the stack trace.
        ==============================================================================

        2: Task failed with an exception.
        -----------
        * What went wrong:
        Execution failed for task ':b'.
        > other problem

        * Try:
        > Run with --stacktrace option to get the stack trace.
        ==============================================================================

        BUILD FAILED in 1s
        """
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: "", stderr: multipleFailures).scanErrorLine(), """
        * What went wrong:
        Execution failed for task ':a'.
        > first problem
        * What went wrong:
        Execution failed for task ':b'.
        > other problem
        """)
    }

    func testGradleFailureBlockBoundaries() throws {
        // a "* " bullet in the message itself doesn't end the section; "BUILD FAILED" does even without a "* Try:" section
        let bulletMessage = """
        * What went wrong:
        Problem details:
        * use compileSdk 37.1

        BUILD FAILED in 1s
        """
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: "", stderr: bulletMessage).scanErrorLine(), """
        * What went wrong:
        Problem details:
        * use compileSdk 37.1
        """)

        // CRLF line endings are split like LF
        XCTAssertEqual(ProcessOutput(exitCode: 1, stdout: "", stderr: "* What went wrong:\r\nboom\r\n* Try:\r\n> Run with --stacktrace\r\n").scanErrorLine(), "* What went wrong:\nboom")

        // an unterminated section in stdout doesn't swallow stderr lines, which are still scanned normally
        let errorLine = ProcessOutput(exitCode: 1, stdout: "* What went wrong:\nboom", stderr: "unrelated\nadb: more than one device/emulator").scanErrorLine()
        XCTAssertEqual(errorLine, "* What went wrong:\nboom\nadb: more than one device/emulator — set ANDROID_SERIAL to specify a target (use `adb devices` to list)")
    }
}
