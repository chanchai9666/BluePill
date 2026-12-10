import XCTest
@testable import BluePill

final class PowerAssertionIntegrationTests: XCTestCase {
    func testSystemAssertionRegistration() throws {
        let testReason = "BluePill-Test-\(ProcessInfo.processInfo.processIdentifier)-\(UUID().uuidString)"
        let manager = PowerAssertionManager(reason: testReason)
        defer { manager.deactivate() }

        XCTAssertTrue(manager.activate())

        // Run pmset -g assertions and verify all 3 assertion types appear for testReason
        let output = try runPmsetAssertions()
        let matchingLines = output
            .components(separatedBy: .newlines)
            .filter { $0.contains(testReason) }

        XCTAssertTrue(
            output.contains(testReason),
            "pmset assertions should include BluePill assertion: \(output)"
        )

        let expectedAssertionTypes = [
            "PreventUserIdleDisplaySleep",
            "PreventUserIdleSystemSleep",
            "PreventSystemSleep"
        ]
        for assertionType in expectedAssertionTypes {
            XCTAssertTrue(
                matchingLines.contains { $0.contains(assertionType) },
                "pmset assertions for \(testReason) should include \(assertionType). Found lines: \(matchingLines)"
            )
        }

        manager.deactivate()

        let verifyOutput = try runPmsetAssertions()
        XCTAssertFalse(
            verifyOutput.contains(testReason),
            "pmset assertions should not contain BluePill test reason after deactivation"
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
