import XCTest
@testable import BluePill

final class MockPowerManager: PowerAssertionManaging {
    var isAsserting: Bool = false
    var activateCalled = 0
    var deactivateCalled = 0
    var shouldActivateSucceed = true

    func activate() -> Bool {
        activateCalled += 1
        guard shouldActivateSucceed else {
            isAsserting = false
            return false
        }
        isAsserting = true
        return true
    }

    func deactivate() {
        deactivateCalled += 1
        isAsserting = false
    }
}

@MainActor
final class AppStateTests: XCTestCase {
    func testTimeFormatting() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.elapsedSeconds = 0
        XCTAssertEqual(state.formattedElapsedTime, "00:00:00")
        state.elapsedSeconds = 65
        XCTAssertEqual(state.formattedElapsedTime, "00:01:05")
        state.elapsedSeconds = 3661
        XCTAssertEqual(state.formattedElapsedTime, "01:01:01")
        state.elapsedSeconds = 86400 // 1 day
        XCTAssertEqual(state.formattedElapsedTime, "1d 00:00:00")
        state.elapsedSeconds = 90061 // 1 day, 1 hour, 1 minute, 1 sec
        XCTAssertEqual(state.formattedElapsedTime, "1d 01:01:01")
        state.elapsedSeconds = 2592000 // 30 days
        XCTAssertEqual(state.formattedElapsedTime, "30d 00:00:00")
    }

    func testStartActivatesAndResetsTimer() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.elapsedSeconds = 120 // previous run
        state.start()

        XCTAssertTrue(state.isActive)
        XCTAssertEqual(state.elapsedSeconds, 0)
        XCTAssertEqual(mock.activateCalled, 1)
        XCTAssertEqual(state.menuBarTitle, "00:00:00")
    }

    func testStopFreezesTimerValue() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.start()
        state.elapsedSeconds = 42
        state.stop()

        XCTAssertFalse(state.isActive)
        XCTAssertEqual(state.elapsedSeconds, 42) // Freezes at 42
        XCTAssertEqual(mock.deactivateCalled, 1)
        XCTAssertEqual(state.menuBarTitle, "")
    }

    func testRestartResetsTimerBackToZero() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.start()
        state.elapsedSeconds = 50
        state.stop()
        XCTAssertEqual(state.elapsedSeconds, 50)

        state.start()
        XCTAssertEqual(state.elapsedSeconds, 0) // Resets to 0 on new start
    }

    func testRapidStartStopToggling() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        for _ in 0..<10 {
            state.start()
            state.stop()
        }
        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.activateCalled, 10)
        XCTAssertEqual(mock.deactivateCalled, 10)
        XCTAssertFalse(mock.isAsserting)
    }

    func testAnchorTimeBasedCalculation() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        // Verify state has startTime property anchored on start
        state.start()
        XCTAssertNotNil(state.startTime)
        state.stop()
    }

    func testToggleStateSwitchesBetweenActiveAndInactive() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)

        XCTAssertFalse(state.isActive)
        state.toggleState()
        XCTAssertTrue(state.isActive)
        XCTAssertEqual(mock.activateCalled, 1)

        state.toggleState()
        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.deactivateCalled, 1)
    }

    func testResetWhileActiveStopsAndDeactivatesPowerManager() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.selectedDuration = .thirtyMinutes
        state.start()
        state.elapsedSeconds = 25
        state.errorMessage = "Temporary error"

        state.reset()

        XCTAssertFalse(state.isActive)
        XCTAssertEqual(state.elapsedSeconds, 0)
        XCTAssertNil(state.startTime)
        XCTAssertNil(state.remainingSeconds)
        XCTAssertNil(state.errorMessage)
        XCTAssertEqual(mock.deactivateCalled, 1)
        XCTAssertFalse(mock.isAsserting)
    }

    func testCleanupStopsActiveStateAndDeactivatesPowerManager() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.start()
        XCTAssertTrue(state.isActive)

        state.cleanup()

        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.deactivateCalled, 1)
        XCTAssertFalse(mock.isAsserting)
    }

    func testActivateFailureSetsErrorMessageAndKeepsInactive() {
        let mock = MockPowerManager()
        mock.shouldActivateSucceed = false
        let state = AppState(powerManager: mock)

        state.start()

        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.activateCalled, 1)
        XCTAssertFalse(mock.isAsserting)
        XCTAssertNil(state.startTime)
        XCTAssertEqual(state.errorMessage, "Failed to activate power assertions.")

        // Subsequent successful start clears errorMessage
        mock.shouldActivateSucceed = true
        state.start()
        XCTAssertTrue(state.isActive)
        XCTAssertNil(state.errorMessage)
    }

    func testStartAndStopIdempotency() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)

        // Calling stop() when already inactive should be a no-op
        state.stop()
        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.deactivateCalled, 0)

        // Calling start() twice when already active should only activate once
        state.start()
        state.start()
        XCTAssertTrue(state.isActive)
        XCTAssertEqual(mock.activateCalled, 1)

        // Calling stop() twice should only deactivate once
        state.stop()
        state.stop()
        XCTAssertFalse(state.isActive)
        XCTAssertEqual(mock.deactivateCalled, 1)
    }

    func testDurationPresetPropertiesAndRemainingSeconds() {
        XCTAssertEqual(DurationPreset.indefinite.rawValue, 0)
        XCTAssertEqual(DurationPreset.thirtyMinutes.rawValue, 1800)
        XCTAssertEqual(DurationPreset.oneHour.rawValue, 3600)
        XCTAssertEqual(DurationPreset.twoHours.rawValue, 7200)
        XCTAssertEqual(DurationPreset.fourHours.rawValue, 14400)
        XCTAssertEqual(DurationPreset.allCases.count, 5)
        XCTAssertEqual(DurationPreset.indefinite.label, "Indefinite")
        XCTAssertEqual(DurationPreset.thirtyMinutes.label, "30 min")
        XCTAssertEqual(DurationPreset.oneHour.label, "1 hour")
        XCTAssertEqual(DurationPreset.twoHours.label, "2 hours")
        XCTAssertEqual(DurationPreset.fourHours.label, "4 hours")
        XCTAssertEqual(DurationPreset.oneHour.id, 3600)

        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)

        // Inactive: remainingSeconds stays nil even when preset changes
        state.selectedDuration = .thirtyMinutes
        XCTAssertNil(state.remainingSeconds)

        // Active with timed preset: remainingSeconds initializes to preset duration
        state.start()
        XCTAssertEqual(state.remainingSeconds, 1800)

        // Changing preset while active updates remainingSeconds
        state.selectedDuration = .oneHour
        XCTAssertEqual(state.remainingSeconds, 3600)

        // Switching to indefinite clears remainingSeconds
        state.selectedDuration = .indefinite
        XCTAssertNil(state.remainingSeconds)

        state.stop()
    }

    func testTimerTickUpdatesElapsedAndRemainingSeconds() {
        let mock = MockPowerManager()
        let state = AppState(powerManager: mock)
        state.selectedDuration = .thirtyMinutes
        state.start()

        let expectation = XCTestExpectation(description: "Wait for timer tick")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)

        XCTAssertTrue(state.isActive)
        XCTAssertGreaterThanOrEqual(state.elapsedSeconds, 1)
        if let remaining = state.remainingSeconds {
            XCTAssertEqual(remaining, 1800 - TimeInterval(state.elapsedSeconds))
            XCTAssertLessThan(remaining, 1800)
        } else {
            XCTFail("Expected remainingSeconds to be non-nil while active with timed preset")
        }

        state.stop()
        XCTAssertNil(state.remainingSeconds)
    }
}
