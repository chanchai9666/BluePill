import AppKit
import Combine
import Foundation
import IOKit.ps
import ServiceManagement

public enum DurationPreset: TimeInterval, CaseIterable, Identifiable {
    case indefinite = 0
    case thirtyMinutes = 1800
    case oneHour = 3600
    case twoHours = 7200
    case fourHours = 14400

    public var id: TimeInterval { rawValue }

    public var label: String {
        switch self {
        case .indefinite:
            return "Indefinite"
        case .thirtyMinutes:
            return "30 min"
        case .oneHour:
            return "1 hour"
        case .twoHours:
            return "2 hours"
        case .fourHours:
            return "4 hours"
        }
    }
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var isActive: Bool = false
    @Published public var elapsedSeconds: Int = 0
    @Published public var errorMessage: String?
    @Published public var selectedDuration: DurationPreset = .indefinite {
        didSet {
            updateRemainingSeconds()
        }
    }
    @Published public var remainingSeconds: TimeInterval?

    public private(set) var startTime: Date?

    private let powerManager: PowerAssertionManaging
    private var timer: Timer?
    private var startUptime: TimeInterval?

    public init(powerManager: PowerAssertionManaging = PowerAssertionManager()) {
        self.powerManager = powerManager
    }

    deinit {
        timer?.invalidate()
        powerManager.deactivate()
    }

    public var formattedElapsedTime: String {
        let days = elapsedSeconds / 86400
        let hours = (elapsedSeconds % 86400) / 3600
        let minutes = (elapsedSeconds % 3600) / 60
        let seconds = elapsedSeconds % 60
        if days > 0 {
            return String(format: "%dd %02d:%02d:%02d", days, hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
    }

    public var menuBarTitle: String {
        if isActive {
            return formattedElapsedTime
        } else {
            return ""
        }
    }

    public var isOnBattery: Bool {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return false
        }

        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  let powerSourceState = info[kIOPSPowerSourceStateKey] as? String
            else {
                continue
            }
            if powerSourceState == kIOPSBatteryPowerValue {
                return true
            }
        }
        return false
    }

    public var isLaunchAtLoginEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public func setLaunchAtLogin(enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            errorMessage = nil
        } catch {
            errorMessage = "Failed to update Launch at Login: \(error.localizedDescription)"
        }
    }

    public func toggleState() {
        if isActive {
            stop()
        } else {
            start()
        }
    }

    public func start() {
        guard !isActive else { return }

        errorMessage = nil
        elapsedSeconds = 0
        let success = powerManager.activate()
        guard success else {
            errorMessage = "Failed to activate power assertions."
            return
        }

        startTime = Date()
        startUptime = ProcessInfo.processInfo.systemUptime
        isActive = true
        updateRemainingSeconds()
        startTimer()
    }

    public func stop() {
        guard isActive else { return }

        stopTimer()
        if let startUptime = startUptime {
            let calculated = Int(max(0, ProcessInfo.processInfo.systemUptime - startUptime))
            elapsedSeconds = max(elapsedSeconds, calculated)
        }
        startTime = nil
        startUptime = nil
        remainingSeconds = nil
        errorMessage = nil
        powerManager.deactivate()
        isActive = false
    }

    public func reset() {
        if isActive {
            stop()
        }
        elapsedSeconds = 0
        startTime = nil
        startUptime = nil
        remainingSeconds = nil
        errorMessage = nil
    }

    public func cleanup() {
        stop()
    }

    public func quit() {
        cleanup()
        NSApp.terminate(nil)
    }

    private func startTimer() {
        stopTimer()
        let newTimer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self = self, self.isActive, let startUptime = self.startUptime else { return }
                let elapsed = max(0, ProcessInfo.processInfo.systemUptime - startUptime)
                self.elapsedSeconds = Int(elapsed)
                self.updateRemainingSeconds()
                if self.selectedDuration != .indefinite,
                   TimeInterval(self.elapsedSeconds) >= self.selectedDuration.rawValue {
                    self.stop()
                }
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        self.timer = newTimer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func updateRemainingSeconds() {
        guard isActive, selectedDuration != .indefinite else {
            remainingSeconds = nil
            return
        }
        remainingSeconds = max(0, selectedDuration.rawValue - TimeInterval(elapsedSeconds))
    }
}
