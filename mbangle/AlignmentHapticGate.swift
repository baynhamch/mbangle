// Nick Conant-Hiley
// Designed by Nick in Burlington

import Foundation

/// Shares the settled state between visual feedback and confirmation cues.
/// Only the sound and tap are subject to the pulse cooldown.
@MainActor
struct AlignmentHapticGate {
    static let releaseMargin = 0.5
    static let liveDwell: TimeInterval = 0.8
    private(set) var isSettled = false
    static let minimumPulseInterval: TimeInterval = 0.75
    private var candidateSince: TimeInterval?
    private var lastUpdateAt: TimeInterval?
    private var lastPulseAt: TimeInterval?
    private var didPulse = false
    private var lastTarget: Double?
    private var lastTolerance: Double?

    /// Draw the check using only time covered by actual samples.
    var liveProgress: Double? {
        guard !isSettled, let candidateSince, let lastUpdateAt else { return nil }
        return min(1, (lastUpdateAt - candidateSince) / Self.liveDwell)
    }

    /// Clear the alignment session without allowing rapid reveals to bypass
    /// the minimum interval between pulses.
    mutating func reset() {
        clearAlignment()
        lastUpdateAt = nil
        lastTarget = nil
        lastTolerance = nil
    }

    /// Switching between Live and the tray starts a fresh check, but a continuous
    /// match should still produce only one sound and tap.
    mutating func restartDwell() {
        candidateSince = nil
        isSettled = false
    }

    private mutating func clearAlignment() {
        restartDwell()
        didPulse = false
    }

    /// Raw input uses the sensor convention; target and displayedAngle use
    /// the app's complementary angle. Both must agree before confirmation.
    mutating func update(
        displayedAngle: Double,
        rawAngle: Double,
        target: Double,
        tolerance: Double,
        live: Bool = false,
        at time: TimeInterval
    ) -> Bool {
        guard displayedAngle.isFinite, (0...180).contains(displayedAngle),
              rawAngle.isFinite, (0...180).contains(rawAngle),
              target.isFinite, (0...180).contains(target),
              tolerance.isFinite, tolerance >= 0,
              time.isFinite, time >= 0 else {
            clearAlignment()
            return false
        }
        if let previous = lastUpdateAt, time < previous {
            clearAlignment()
            lastUpdateAt = time
            return false
        }
        lastUpdateAt = time

        if lastTarget != target || lastTolerance != tolerance {
            clearAlignment()
            lastTarget = target
            lastTolerance = tolerance
        }

        let distance = max(abs(displayedAngle - target), abs((180 - rawAngle) - target))
        // A one-degree rebound can fit completely inside the quick check's
        // exit margin. In Live mode keep checking the original tolerance.
        if distance > tolerance + (live ? 0 : Self.releaseMargin) {
            clearAlignment()
            return false
        }
        guard distance <= tolerance, !(isSettled && didPulse) else {
            candidateSince = nil
            return false
        }
        guard let candidateSince else {
            self.candidateSince = time
            return false
        }
        guard time - candidateSince >= (live ? Self.liveDwell : 0.15) else { return false }
        isSettled = true
        guard !didPulse else { return false }
        if let lastPulseAt, time - lastPulseAt < Self.minimumPulseInterval { return false }

        self.candidateSince = nil
        lastPulseAt = time
        didPulse = true
        return true
    }
}
