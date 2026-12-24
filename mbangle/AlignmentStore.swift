// Nick Conant-Hiley
// Designed by Nick in Burlington

import Combine
import Foundation

/// A small seam for exercising calibration without depending on MacBook hardware.
@MainActor
protocol AlignmentSensor: AnyObject {
    /// A nil sample immediately invalidates the previous reading.
    var onAngle: ((Double?) -> Void)? { get set }
    var isAvailable: Bool { get }
    /// The unsmoothed sample associated with the latest valid callback.
    /// Cleared when the sensor stops or a read fails.
    var latestRawAngle: Double? { get }
    /// Monotonic time when acquisition began, so delayed delivery cannot refresh old data.
    var latestSampleTime: TimeInterval? { get }
    func start()
    func stop()
}

extension AlignmentSensor {
    /// Synchronous test inputs can use the receiving store's injected clock.
    var latestSampleTime: TimeInterval? { nil }
}

/// Shared state for the alignment tray and held or hands-free title feedback.
/// The sensor runs only while at least one of those presentations is active.
@MainActor
final class AlignmentStore: ObservableObject {
    @Published private(set) var isExpanded = false
    private enum TitleMode { case hidden, held, live }
    @Published private var titleMode: TitleMode = .hidden
    var isPeeking: Bool { titleMode != .hidden }
    var isLive: Bool { titleMode == .live }
    @Published var autoFinishEnabled: Bool {
        didSet {
            defaults.set(autoFinishEnabled, forKey: Self.autoFinishKey)
            confirmedAt = nil
        }
    }
    @Published private(set) var angle: Double?
    @Published private(set) var target: Double
    @Published private(set) var tolerance: Double
    @Published private(set) var isSensorAvailable: Bool

    /// Emitted once when fresh raw and displayed readings settle on target.
    /// The app decides whether its current window can deliver sound or a haptic.
    var onAlignmentReached: (() -> Void)?

    var onApproach: ((Int) -> Void)?
    private var approach = AlignmentApproach()
    @Published private(set) var shouldSlowDown = false
    @Published private var passingTarget = false

    private let defaults: UserDefaults
    private let sensor: any AlignmentSensor
    private let now: () -> TimeInterval
    private let automaticallyMonitorFreshness: Bool
    private var lastReadingAt: TimeInterval?
    private var freshnessTimer: Timer?
    private var hapticGate = AlignmentHapticGate()
    /// Delivery time is separate from acquisition time: queued samples must
    /// never cause back-to-back requests when the main thread becomes available.
    private var lastHapticRequestAt: TimeInterval?
    private var confirmedAt: TimeInterval?
    private static let autoFinishKey = "alignmentAutoFinishEnabled"
    private static let confirmationDuration: TimeInterval = 0.7
    static let readingLifetime: TimeInterval = 1
    // Allow a few missed polls, but never count a stale or queued reading as
    // evidence that the lid stayed put after the user let go.
    private var freshnessLimit: TimeInterval { isLive ? 0.2 : Self.readingLifetime }
    private static let defaultRawTarget = 104.0 // Displayed target: 76°.
    private static let minimumTolerance = 0.5

    init(
        defaults: UserDefaults = .standard,
        sensor: (any AlignmentSensor)? = nil,
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        automaticallyMonitorFreshness: Bool = true
    ) {
        self.defaults = defaults
        self.sensor = sensor ?? NativeAngleSensor()
        self.now = now
        self.automaticallyMonitorFreshness = automaticallyMonitorFreshness
        autoFinishEnabled = defaults.object(forKey: Self.autoFinishKey) as? Bool ?? true
        isSensorAvailable = self.sensor.isAvailable

        // Store whole degrees in the original sensor convention. Round in raw
        // space on both load and save so half-degree ties migrate consistently.
        // A raw target of 104° is still displayed as 76°; zero remains valid.
        let targetPreference = defaults.object(forKey: "targetAngle")
        let savedTarget = (targetPreference as? NSNumber)?.doubleValue
        let rawTarget = Self.normalizedRawTarget(savedTarget ?? Self.defaultRawTarget)
        target = 180 - rawTarget
        if targetPreference != nil, savedTarget != rawTarget {
            defaults.set(rawTarget, forKey: "targetAngle")
        }

        let tolerancePreference = defaults.object(forKey: "toleranceDegrees")
        let savedTolerance = (tolerancePreference as? NSNumber)?.doubleValue
        tolerance = Self.normalizedTolerance(savedTolerance ?? Self.minimumTolerance)
        if tolerancePreference != nil, savedTolerance != tolerance {
            defaults.set(tolerance, forKey: "toleranceDegrees")
        }

        self.sensor.onAngle = { [weak self] reading in
            guard let self, self.needsReadings else { return }
            guard self.sensor.isAvailable, let reading, reading.isFinite,
                  (0...180).contains(reading) else {
                self.invalidateReading()
                return
            }
            let receivedAt = self.now()
            let sampledAt = self.sensor.latestSampleTime ?? receivedAt
            guard sampledAt.isFinite, sampledAt <= receivedAt,
                  receivedAt - sampledAt < self.freshnessLimit else {
                self.invalidateReading()
                return
            }
            if let lastReadingAt = self.lastReadingAt,
               sampledAt - lastReadingAt >= self.freshnessLimit {
                self.resetGuidance()
            }
            self.lastReadingAt = sampledAt
            self.isSensorAvailable = true
            let displayedAngle = 180 - reading
            guard let rawAngle = self.sensor.latestRawAngle, (0...180).contains(rawAngle) else {
                if self.isLive {
                    self.invalidateReading()
                    return
                }
                self.angle = displayedAngle
                self.resetGuidance()
                return
            }
            let physical = 180 - rawAngle
            let offset = physical - self.target
            let wasSettled = self.hapticGate.isSettled
            let confirm = self.hapticGate.update(
                displayedAngle: displayedAngle, rawAngle: rawAngle,
                target: self.target, tolerance: self.tolerance, live: self.isLive, at: sampledAt
            )
            // Avoid pointing back toward a position the lid has already passed.
            let near = abs(offset) <= max(5, self.tolerance)
            let crossed = (displayedAngle - self.target) * offset <= 0
            let smoothedDistance = abs(displayedAngle - self.target)
            let disagrees = (smoothedDistance <= self.tolerance) != (abs(offset) <= self.tolerance)
            // Once the lid springs back, keep its actual correction visible
            // while the average catches up (e.g. 1° must not dip to 0.6°).
            let rebound = self.isLive && abs(offset) > self.tolerance && abs(offset) > smoothedDistance
            let lagging = near && (rebound || abs(physical - displayedAngle) > 0.5)
            self.angle = crossed || disagrees || lagging
                ? physical : displayedAngle
            if self.hapticGate.isSettled {
                // Drifting within the release margin is still a match, even on a reversal.
                if !wasSettled { self.resetApproach() }
            } else {
                let pitch = self.approach.update(offset: offset, tolerance: self.tolerance,
                                                 sampled: sampledAt, received: receivedAt)
                self.shouldSlowDown = self.approach.slowing
                self.passingTarget = self.approach.fastPass || (abs(offset) <= self.tolerance && disagrees)
                if let pitch { self.onApproach?(pitch) }
            }
            if confirm, self.lastHapticRequestAt.map({
                receivedAt - $0 >= AlignmentHapticGate.minimumPulseInterval
            }) ?? true {
                self.lastHapticRequestAt = receivedAt
                self.onAlignmentReached?()
            }
            self.updateAutoFinish(sampledAt: sampledAt, receivedAt: receivedAt)
        }
    }

    deinit {
        freshnessTimer?.invalidate()
    }

    var hasReading: Bool {
        guard angle != nil, isSensorAvailable, let lastReadingAt else { return false }
        return now() - lastReadingAt < freshnessLimit
    }

    /// The quick check can relax after settling. Live keeps watching for rebound.
    var displayTolerance: Double {
        !isLive && hasReading && hapticGate.isSettled ? tolerance + AlignmentHapticGate.releaseMargin : tolerance
    }

    var isOnTarget: Bool {
        guard hasReading, let angle else { return false }
        if isLive { return hapticGate.isSettled }
        return !passingTarget && abs(angle - target) <= displayTolerance
    }

    var verificationProgress: Double? {
        guard isLive, hasReading, !passingTarget else { return nil }
        return hapticGate.liveProgress
    }

    private var needsSteadyReading: Bool {
        passingTarget || (isLive && angle.map { abs($0 - target) <= tolerance } == true)
    }

    /// The title fills as the lid approaches its saved target, reaching full width
    /// anywhere inside tolerance.
    var titleFillFraction: Double {
        guard isPeeking, hasReading, let angle else { return 0 }
        if isOnTarget { return 1 }
        let distanceOutsideTolerance = max(0, abs(angle - target) - tolerance)
        return min(1, max(0.08, 1 - distanceOutsideTolerance / 10))
    }

    var correctionSymbol: String {
        guard hasReading, let angle else { return "waveform.slash" }
        if isOnTarget { return "checkmark.circle.fill" }
        if verificationProgress != nil { return "checkmark.circle" }
        if needsSteadyReading { return "pause.circle.fill" }
        return angle > target ? "arrow.up" : "arrow.down"
    }

    var correction: String {
        guard hasReading, let angle else {
            return isSensorAvailable && lastReadingAt == nil ? "Waiting for sensor…" : "Sensor unavailable"
        }
        if isOnTarget { return "On target" }
        if verificationProgress != nil { return "Let go · Checking…" }
        if needsSteadyReading { return "Hold steady" }
        // Opening the lid increases its raw sensor angle and decreases the
        // complementary angle shown by this interface.
        let direction = angle > target ? "Open lid" : "Close lid"
        let adjustment = String(format: "%@ %.1f°", direction, abs(angle - target))
        return shouldSlowDown ? "Slow down · " + adjustment : adjustment
    }

    func show() {
        guard !isExpanded else { return }
        let wasActive = needsReadings
        confirmedAt = nil
        isExpanded = true
        startIfNeeded(wasActive: wasActive)
    }

    func hide() {
        guard isExpanded else { return }
        isExpanded = false
        stopIfInactive()
    }

    func toggle() {
        isExpanded ? hide() : show()
    }

    /// Hands-free feedback is scoped to this showcase session.
    func toggleLive() {
        let wasActive = needsReadings
        confirmedAt = nil
        if wasActive { hapticGate.restartDwell() }
        if isLive {
            titleMode = .hidden
            stopIfInactive()
        } else {
            titleMode = .live
            startIfNeeded(wasActive: wasActive)
        }
    }

    /// Only a new, in-range sample can end Live. A delayed task could hide a
    /// correction after the lid moved, the sensor stalled or a new session began.
    private func updateAutoFinish(sampledAt: TimeInterval, receivedAt: TimeInterval) {
        guard isLive, autoFinishEnabled, !isExpanded, hapticGate.isSettled else {
            confirmedAt = nil
            return
        }
        guard let confirmedAt else {
            self.confirmedAt = receivedAt
            return
        }
        // The checkmark must have been visible for the full interval when
        // this reading was taken, even if delivery to the main thread lagged.
        if sampledAt - confirmedAt >= Self.confirmationDuration {
            toggleLive()
        }
    }

    func beginPeek() {
        guard !isPeeking else { return }
        let wasActive = needsReadings
        titleMode = .held
        startIfNeeded(wasActive: wasActive)
    }

    func endPeek() {
        guard titleMode == .held else { return }
        titleMode = .hidden
        stopIfInactive()
    }

    /// Clear both presentations when the app loses focus or the window closes.
    func dismiss() {
        guard needsReadings else { return }
        isExpanded = false
        titleMode = .hidden
        stopIfInactive()
    }

    func adjustTarget(by step: Double) {
        guard step.isFinite else { return }
        saveTarget(target + step)
    }

    func setCurrentAsTarget() {
        refreshReadingValidity()
        guard isExpanded, hasReading, sensor.isAvailable,
              let rawAngle = sensor.latestRawAngle, rawAngle.isFinite,
              (0...180).contains(rawAngle) else { return }
        saveRawTarget(rawAngle)
    }

    /// Also checked synchronously before calibration, so a delayed timer can
    /// never make an old reading eligible to save.
    func refreshReadingValidity() {
        guard needsReadings, let lastReadingAt,
              now() - lastReadingAt >= freshnessLimit else { return }
        invalidateReading()
    }

    private var needsReadings: Bool { isExpanded || isPeeking }

    private func startIfNeeded(wasActive: Bool) {
        guard !wasActive else { return }
        resetGuidance()
        angle = nil
        lastReadingAt = nil
        isSensorAvailable = sensor.isAvailable
        if automaticallyMonitorFreshness {
            let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshReadingValidity() }
            }
            RunLoop.main.add(timer, forMode: .common)
            freshnessTimer = timer
        }
        sensor.start()
    }

    private func stopIfInactive() {
        guard !needsReadings else { return }
        resetGuidance()
        freshnessTimer?.invalidate()
        freshnessTimer = nil
        sensor.stop()
        angle = nil
        lastReadingAt = nil
    }

    private func resetGuidance() {
        confirmedAt = nil
        hapticGate.reset()
        resetApproach()
    }

    private func resetApproach() {
        approach.reset()
        shouldSlowDown = false
        passingTarget = false
    }

    private func invalidateReading() {
        resetGuidance()
        angle = nil
        lastReadingAt = nil
        isSensorAvailable = false
    }

    private func saveTarget(_ value: Double) {
        saveRawTarget(180 - value)
    }

    private func saveRawTarget(_ value: Double) {
        let rawTarget = Self.normalizedRawTarget(value)
        let displayedTarget = 180 - rawTarget
        if displayedTarget != target {
            resetGuidance()
        }
        target = displayedTarget
        defaults.set(rawTarget, forKey: "targetAngle")
    }

    private static func normalizedRawTarget(_ value: Double) -> Double {
        guard value.isFinite else { return defaultRawTarget }
        return min(max(value, 0), 180).rounded()
    }

    private static func normalizedTolerance(_ value: Double) -> Double {
        guard value.isFinite else { return minimumTolerance }
        return max(minimumTolerance, value)
    }
}
