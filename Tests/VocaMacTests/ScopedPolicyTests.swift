import XCTest
@testable import VocaMac

final class ScopedPolicyTests: XCTestCase {
    func testScopeUsesPathAndBundle() throws {
        let code = try XCTUnwrap(ScopedTarget(pid: 15, bundle: "com.microsoft.VSCode",
                                              path: "/Applications/Visual Studio Code.app"))
        let scout = try XCTUnwrap(ScopedTarget(pid: 19, bundle: "com.microsoft.clawpilot",
                                               path: "/Applications/Microsoft Scout.app"))
        XCTAssertTrue(code.permits(code, secure: false))
        XCTAssertTrue(scout.permits(scout, secure: false))
        XCTAssertFalse(code.permits(scout, secure: false))
        XCTAssertFalse(code.permits(nil, secure: false))
        XCTAssertFalse(code.permits(code, secure: true))
        XCTAssertNil(ScopedTarget(pid: 0, bundle: "com.microsoft.VSCode", path: "/Applications/Visual Studio Code.app"))
        XCTAssertNil(ScopedTarget(pid: 15, bundle: "com.microsoft.VSCode", path: "/tmp/Visual Studio Code.app"))
        XCTAssertNil(ScopedTarget(pid: 19, bundle: "com.apple.finder", path: "/Applications/Microsoft Scout.app"))
        XCTAssertNil(ScopedTarget(pid: 19, bundle: nil, path: nil))
    }

    func testRestartedAppCannotReceiveOldDictation() throws {
        let first = try XCTUnwrap(ScopedTarget(pid: 1, bundle: "com.microsoft.VSCode",
                                               path: "/Applications/Visual Studio Code.app"))
        let second = ScopedTarget(pid: 2, bundle: first.bundle, path: "/Applications/Visual Studio Code.app")
        XCTAssertFalse(first.permits(second, secure: false))
    }

    func testSelectionFallbackRequiresTextInput() {
        XCTAssertTrue(ScopedTarget.permitsSelectionWrite(role: "AXTextArea", subrole: nil))
        XCTAssertTrue(ScopedTarget.permitsSelectionWrite(role: "AXTextField", subrole: nil))
        XCTAssertFalse(ScopedTarget.permitsSelectionWrite(role: "AXButton", subrole: nil))
        XCTAssertFalse(ScopedTarget.permitsSelectionWrite(role: nil, subrole: nil))
    }

    func testSelectionFallbackSkipsPasswordFields() {
        for role in ["AXTextArea", "AXTextField"] {
            XCTAssertFalse(ScopedTarget.permitsSelectionWrite(role: role, subrole: "AXSecureTextField"))
        }
    }
}
