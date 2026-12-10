import XCTest
@testable import BluePill

final class PowerAssertionManagerTests: XCTestCase {
    func testInitialStateIsNotAsserting() {
        let manager = PowerAssertionManager()
        XCTAssertFalse(manager.isAsserting)
    }

    func testActivateAndDeactivateTransitions() {
        let manager = PowerAssertionManager()
        let success = manager.activate()
        XCTAssertTrue(success)
        XCTAssertTrue(manager.isAsserting)

        manager.deactivate()
        XCTAssertFalse(manager.isAsserting)
    }

    func testDoubleActivateDoesNotDuplicate() throws {
        let testReason = "BluePill-DoubleActivate-\(UUID().uuidString)"
        let manager = PowerAssertionManager(reason: testReason)
        defer { manager.deactivate() }

        XCTAssertTrue(manager.activate())
        XCTAssertTrue(manager.activate()) // Should be idempotent
        XCTAssertTrue(manager.isAsserting)

        let activeOutput = try runPmsetAssertions()
        let matchingLines = activeOutput
            .components(separatedBy: .newlines)
            .filter { $0.contains(testReason) }
        XCTAssertEqual(
            matchingLines.count,
            3,
            "Double activate should only register 3 assertions (one per type), got: \(matchingLines)"
        )

        manager.deactivate()
        XCTAssertFalse(manager.isAsserting)

        let postDeactivateOutput = try runPmsetAssertions()
        XCTAssertFalse(
            postDeactivateOutput.contains(testReason),
            "Single deactivate should release all assertions without leaks"
        )
    }

    func testDeactivateWhenInactiveIsIdempotent() {
        let manager = PowerAssertionManager()
        XCTAssertFalse(manager.isAsserting)

        manager.deactivate()
        XCTAssertFalse(manager.isAsserting)

        XCTAssertTrue(manager.activate())
        manager.deactivate()
        manager.deactivate()
        XCTAssertFalse(manager.isAsserting)
    }

    func testDeinitReleasesActiveAssertions() throws {
        let testReason = "BluePill-Deinit-\(UUID().uuidString)"
        var manager: PowerAssertionManager? = PowerAssertionManager(reason: testReason)
        XCTAssertTrue(manager?.activate() == true)

        let activeOutput = try runPmsetAssertions()
        XCTAssertTrue(activeOutput.contains(testReason))

        // Release the instance so deinit runs
        manager = nil

        let postDeinitOutput = try runPmsetAssertions()
        XCTAssertFalse(
            postDeinitOutput.contains(testReason),
            "deinit should release all active power assertions"
        )
    }

    private func runPmsetAssertions() throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g", "assertions"]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }
}
