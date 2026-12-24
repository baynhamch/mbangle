import Foundation

/// Track physical movement independently of the smoothed title and confirmation.
struct AlignmentApproach {
    private var history: [(time: TimeInterval, offset: Double)] = []
    private var anchor: Double?
    private var lastTickDistance: Double?
    private var holdUntil: TimeInterval?
    private var lastTick = -Double.infinity
    private(set) var slowing = false
    private(set) var fastPass = false

    mutating func reset() {
        history.removeAll(keepingCapacity: true)
        anchor = nil
        lastTickDistance = nil
        holdUntil = nil
        slowing = false
        fastPass = false
    }

    /// Positive offsets mean open the lid. Return a pitch index only on movement.
    mutating func update(offset: Double, tolerance: Double, sampled: TimeInterval,
                         received: TimeInterval) -> Int? {
        if let last = history.last, sampled < last.time || sampled - last.time > 0.3 {
            reset()
        }
        history.removeAll { sampled - $0.time > 0.2 }
        let distance = abs(offset)
        let previous = history.last?.offset
        var speed = 0.0
        if let first = history.first, sampled - first.time >= 0.025 {
            // Respond on the second 30 Hz reading, but discount a lone 1° step.
            speed = (first.offset - offset) / max(0.08, sampled - first.time)
        }
        history.append((sampled, offset))
        // Allow roughly a quarter second to react, with a bounded lead.
        let zone = max(tolerance, min(5, max(2, abs(speed) * 0.25)))
        if distance > tolerance {
            holdUntil = nil
        } else if holdUntil == nil && abs(speed) >= 8 {
            holdUntil = sampled + 0.15
        }
        fastPass = holdUntil.map { sampled < $0 } ?? false
        let crossed = previous.map { $0 * offset < 0 } ?? false
        if crossed || distance <= tolerance || distance > zone + 0.5 || speed * offset <= 0 {
            slowing = false
        } else if distance <= zone {
            slowing = true
        }

        // One-degree sensor chatter must not keep replaying the same step.
        if crossed || distance <= tolerance || distance > (lastTickDistance ?? .infinity) + 1.5 {
            lastTickDistance = nil
        }
        guard let start = anchor else { anchor = offset; return nil }
        let gap = distance - tolerance
        guard gap > 0, gap <= 10, !crossed, start * offset > 0 else {
            anchor = offset
            return nil
        }
        // Reset on retreat. Never replay a missed tick when the lid stops.
        guard abs(start) - distance >= 0.8 else {
            if distance > abs(start) { anchor = offset }
            return nil
        }
        anchor = offset
        if let lastTickDistance, distance >= lastTickDistance - 0.4 { return nil }
        guard received - sampled < 0.15, received - lastTick >= 0.15 else { return nil }
        lastTickDistance = distance
        lastTick = received
        switch gap {
        case ...1: return 5
        case ...2: return 4
        case ...3.5: return 3
        case ...5.5: return 2
        case ...8: return 1
        default: return 0
        }
    }
}
