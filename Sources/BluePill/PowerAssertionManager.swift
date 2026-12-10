import Foundation
import IOKit.pwr_mgt
import os

public protocol PowerAssertionManaging: AnyObject {
    var isAsserting: Bool { get }
    func activate() -> Bool
    func deactivate()
}

public final class PowerAssertionManager: PowerAssertionManaging {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.bluepill.app",
        category: "PowerAssertionManager"
    )

    private let lock = NSLock()
    private var assertionIDs: [IOPMAssertionID] = []
    private let reason: CFString
    private var _isAsserting: Bool = false

    public var isAsserting: Bool {
        lock.withLock { _isAsserting }
    }

    public init(reason: String = "BluePill keep-awake active (caffeinate -dis)") {
        self.reason = reason as CFString
    }

    deinit {
        deactivate()
    }

    @discardableResult
    public func activate() -> Bool {
        lock.withLock {
            if _isAsserting {
                return true
            }

            let reason = self.reason
            let assertionTypes: [CFString] = [
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, // -d
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,  // -i
                kIOPMAssertionTypePreventSystemSleep as CFString          // -s
            ]

            var createdIDs: [IOPMAssertionID] = []
            createdIDs.reserveCapacity(assertionTypes.count)

            for type in assertionTypes {
                var assertionID: IOPMAssertionID = 0
                let result = IOPMAssertionCreateWithName(
                    type,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    reason,
                    &assertionID
                )
                if result == kIOReturnSuccess {
                    createdIDs.append(assertionID)
                } else {
                    Self.logger.error(
                        "Failed to create power assertion \(type as String, privacy: .public): \(result, privacy: .public)"
                    )
                    releaseAssertions(createdIDs)
                    _isAsserting = false
                    return false
                }
            }

            assertionIDs = createdIDs
            _isAsserting = true
            return true
        }
    }

    public func deactivate() {
        lock.withLock {
            guard _isAsserting || !assertionIDs.isEmpty else { return }

            releaseAssertions(assertionIDs)
            assertionIDs.removeAll()
            _isAsserting = false
        }
    }

    private func releaseAssertions(_ ids: [IOPMAssertionID]) {
        for id in ids {
            let result = IOPMAssertionRelease(id)
            if result != kIOReturnSuccess {
                Self.logger.error(
                    "Failed to release power assertion \(id, privacy: .public): \(result, privacy: .public)"
                )
            }
        }
    }
}
