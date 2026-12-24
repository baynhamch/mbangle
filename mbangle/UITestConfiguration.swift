// Nick Conant-Hiley
// Designed by Nick in Burlington

#if DEBUG
import Foundation

/// Explicit automation fixtures. This entire implementation is absent from Release builds.
@MainActor
enum UITestConfiguration {
    static func makeWelcomeIfRequested() -> WelcomeGuide? {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("--mbangle-ui-testing") else { return nil }
        let guide = WelcomeGuide(defaults: MemoryUITestDefaults())
        if !arguments.contains("--mbangle-show-welcome") { guide.isPresented = false }
        return guide
    }

    static func makeFeedbackIfRequested() -> AlignmentFeedback? {
        guard ProcessInfo.processInfo.arguments.contains("--mbangle-ui-testing") else { return nil }
        // Exercise the demo controls without playing audio or touching user preferences.
        return AlignmentFeedback(defaults: MemoryUITestDefaults(), playSound: {},
            playApproach: { _ in }, performHaptic: {},
            bundledClipURL: URL(fileURLWithPath: "/fixtures/FreddieAyOh.wav"),
            loadClip: { _ in SilentClip() })
    }

    private final class SilentClip: AlignmentClip {
        func play(level: Int?) -> Bool { true }
        func stop() {}
    }

    static func makeStoreIfRequested() -> AlignmentStore? {
        let process = ProcessInfo.processInfo
        guard process.arguments.contains("--mbangle-ui-testing") else { return nil }
        guard let mode = SensorMode(rawValue: process.environment["MBANGLE_UI_TEST_SENSOR"] ?? "") else {
            preconditionFailure("UI tests must select an unavailable, raw104 or steady104 sensor fixture.")
        }
        if mode == .steady104 {
            // Exercise the real polling cadence and monotonic clock without opening a HID device.
            return AlignmentStore(defaults: MemoryUITestDefaults(),
                                  sensor: NativeAngleSensor(sourceFactory: { SteadySource() }))
        }
        return AlignmentStore(
            defaults: MemoryUITestDefaults(),
            sensor: FixtureSensor(mode: mode),
            // A frozen test clock makes a static fixture fresh without timers or hardware.
            now: { 0 },
            automaticallyMonitorFreshness: false
        )
    }

    private enum SensorMode: String {
        case unavailable, raw104, steady104
    }

    private nonisolated final class SteadySource: NativeAngleSource {
        func readAngle() -> Double? { 104 }
        func close() {}
    }

    private final class FixtureSensor: AlignmentSensor {
        var onAngle: ((Double?) -> Void)?
        private(set) var isAvailable = false
        private(set) var latestRawAngle: Double?
        private let mode: SensorMode

        init(mode: SensorMode) {
            self.mode = mode
        }

        func start() {
            latestRawAngle = mode == .raw104 ? 104 : nil
            isAvailable = latestRawAngle != nil
            onAngle?(latestRawAngle)
        }

        func stop() {
            latestRawAngle = nil
            isAvailable = false
            onAngle?(nil)
        }
    }
}

/// Only this test store's dictionary is read or written; calibration never reaches a defaults domain.
private nonisolated final class MemoryUITestDefaults: UserDefaults {
    private let lock = NSLock()
    // Empty preferences exercise the same first-launch defaults as the real app.
    private var values: [String: Any] = [:]

    init() {
        // Even inherited operations are isolated from the application's standard defaults.
        super.init(suiteName: "mbangle.ui-tests.\(UUID().uuidString)")!
    }

    override func object(forKey defaultName: String) -> Any? {
        lock.withLock { values[defaultName] }
    }

    override func double(forKey defaultName: String) -> Double {
        lock.withLock { (values[defaultName] as? NSNumber)?.doubleValue ?? 0 }
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        lock.withLock { values[defaultName] = value }
    }

    override func set(_ value: Double, forKey defaultName: String) {
        lock.withLock { values[defaultName] = value }
    }

    override func set(_ value: Bool, forKey defaultName: String) {
        lock.withLock { values[defaultName] = value }
    }

    override func removeObject(forKey defaultName: String) {
        lock.withLock { _ = values.removeValue(forKey: defaultName) }
    }
}
#endif
