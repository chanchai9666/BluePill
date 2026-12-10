import SwiftUI

public struct PopoverView: View {
    @ObservedObject public var appState: AppState
    public var onQuit: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHoveringQuit = false
    @State private var launchAtLogin = false

    private var activeStatusColor: Color {
        colorScheme == .dark
            ? Color(red: 0.30, green: 0.85, blue: 0.48)
            : Color(red: 0.08, green: 0.50, blue: 0.22)
    }

    private var timerTextColor: Color {
        colorScheme == .dark
            ? Color(red: 0.25, green: 0.72, blue: 0.98)
            : Color(red: 0.00, green: 0.42, blue: 0.82)
    }

    private var batteryWarningTextColor: Color {
        colorScheme == .dark
            ? Color(red: 0.98, green: 0.75, blue: 0.30)
            : Color(red: 0.65, green: 0.32, blue: 0.02)
    }

    private var errorTextColor: Color {
        colorScheme == .dark
            ? Color(red: 0.98, green: 0.45, blue: 0.45)
            : Color(red: 0.72, green: 0.10, blue: 0.10)
    }

    public init(appState: AppState, onQuit: @escaping () -> Void) {
        self.appState = appState
        self.onQuit = onQuit
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Header Row: Icon, App Name, Status & Toggle
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(appState.isActive ? Color.blue.opacity(0.18) : Color.gray.opacity(0.15))
                        .frame(width: 34, height: 34)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(appState.isActive ? Color.blue.opacity(0.4) : Color.clear, lineWidth: 1)
                        )
                    Image(nsImage: PillAsset.createPillImage(size: 24, isActive: appState.isActive))
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("BluePill")
                        .font(.system(size: 14, weight: .semibold))
                    Text(appState.isActive ? "● Active (Keeping Awake)" : "○ Inactive (Normal Sleep)")
                        .font(.system(size: 10))
                        .foregroundColor(appState.isActive ? activeStatusColor : .secondary)
                }

                Spacer()

                Toggle("Keep Mac Awake", isOn: Binding(
                    get: { appState.isActive },
                    set: { newValue in
                        if newValue {
                            appState.start()
                        } else {
                            appState.stop()
                        }
                    }
                ))
                .toggleStyle(.switch)
                .tint(.green)
                .labelsHidden()
            }

            // Timer Digital Display Box
            VStack(spacing: 4) {
                Text(appState.isActive ? "Awake Duration" : "Stopped at")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)

                Text(appState.formattedElapsedTime)
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .foregroundColor(appState.isActive ? timerTextColor : .secondary)
                    .tracking(1)

                if appState.isActive, let remaining = appState.remainingSeconds {
                    Text("Remaining: \(formattedRemainingTime(remaining))")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.12), lineWidth: 1)
            )

            // Duration Preset & Launch at Login Controls
            VStack(spacing: 8) {
                HStack {
                    Text("Duration")
                        .font(.system(size: 12))
                        .foregroundColor(.primary)

                    Spacer()

                    Picker("Duration", selection: $appState.selectedDuration) {
                        ForEach(DurationPreset.allCases) { preset in
                            Text(preset.label).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 130, alignment: .trailing)
                }

                HStack {
                    Text("Launch at Login")
                        .font(.system(size: 12))
                        .foregroundColor(.primary)

                    Spacer()

                    Toggle("Launch at Login", isOn: Binding(
                        get: { launchAtLogin },
                        set: { newValue in
                            appState.setLaunchAtLogin(enabled: newValue)
                            launchAtLogin = appState.isLaunchAtLoginEnabled
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }

            // Error Message Banner
            if let errorMessage = appState.errorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(errorTextColor)

                    Text(errorMessage)
                        .font(.system(size: 10.5))
                        .foregroundColor(errorTextColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(2)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.red.opacity(0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.red.opacity(0.35), lineWidth: 1)
                )
            }

            // Battery Usage Callout (shown when running on battery)
            if appState.isOnBattery {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "battery.50")
                        .font(.system(size: 12))
                        .foregroundColor(batteryWarningTextColor)

                    Text("Running on battery. Connect a power adapter for extended awake sessions.")
                        .font(.system(size: 10.5))
                        .foregroundColor(batteryWarningTextColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(2)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.orange.opacity(0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.orange.opacity(0.35), lineWidth: 1)
                )
            }

            Divider()

            // Footer: Subtitle & Quit Button
            HStack {
                Text(appState.isActive ? "Mac will stay awake" : "Normal sleep mode")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)

                Spacer()

                Button(action: onQuit) {
                    Text("Quit BluePill (⌘Q)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(errorTextColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(isHoveringQuit ? errorTextColor.opacity(0.12) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    isHoveringQuit = hovering
                }
                .animation(.easeInOut(duration: 0.15), value: isHoveringQuit)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(16)
        .frame(width: 300)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            launchAtLogin = appState.isLaunchAtLoginEnabled
        }
    }

    private func formattedRemainingTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(ceil(interval)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
