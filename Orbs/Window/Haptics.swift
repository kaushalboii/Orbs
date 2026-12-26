import AppKit

/// Subtle monochrome trackpad haptics with light throttling so rapid slice sweeps feel crisp,
/// never noisy.
@MainActor
public enum Haptics {
    private static var lastAlignmentTime: TimeInterval = 0

    public static func performAlignment() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastAlignmentTime > 0.045 else { return }
        lastAlignmentTime = now
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    public static func performCompletion() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}
