import AppKit
import SwiftUI

/// Only count direct input beyond the bottom edge. Momentum from getting
/// to the end of a long form must never open the extra controls.
struct SettingsPull {
    static let idle: TimeInterval = 0.3
    private(set) var progress = 0.0
    private var started = 0.0
    private var last = 0.0

    mutating func update(deltaY: Double, precise: Bool, atBottom: Bool,
                         momentum: Bool, time: TimeInterval) -> Bool {
        guard !momentum, atBottom, deltaY.isFinite, deltaY < 0 else {
            progress = 0
            return false
        }
        if time < last || time - last > Self.idle { progress = 0 }
        last = time
        guard progress < 1 else { return false }
        if progress == 0 || time - started > 0.55 {
            started = time
            progress = 0
        }
        // Trackpads report points, traditional wheels report lines.
        progress = min(1, progress - deltaY / (precise ? 150 : 5))
        return progress == 1
    }
}

struct SettingsPullObserver: NSViewRepresentable {
    let enabled: Bool
    let onProgress: (Double) -> Void
    let onReveal: () -> Void

    func makeNSView(context: Context) -> MonitorView { MonitorView() }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.observer = self
    }

    static func dismantleNSView(_ view: MonitorView, coordinator: ()) {
        view.observer = nil
        view.detach()
    }

    final class MonitorView: NSView {
        var observer: SettingsPullObserver?
        private var monitor: Any?
        private var resetTask: Task<Void, Never>?
        private var pull = SettingsPull()

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            detach()
            guard let window else { return }
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(start), name: NSWindow.didBecomeKeyNotification, object: window)
            center.addObserver(self, selector: #selector(stop), name: NSWindow.didResignKeyNotification, object: window)
            if window.isKeyWindow { start() }
        }

        func detach() {
            stop()
            let center = NotificationCenter.default
            center.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
            center.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
        }

        @objc private func start(_ notification: Notification? = nil) {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .keyDown]) { [weak self] event in
                guard let self else { return event }
                if event.type == .scrollWheel {
                    self.observe(event)
                } else if let observer = self.observer, observer.enabled,
                          event.window === self.window, self.window?.attachedSheet == nil,
                          event.modifierFlags.intersection([.command, .shift, .control, .option]) == [.command, .shift],
                          event.charactersIgnoringModifiers?.lowercased() == "f" {
                    if !event.isARepeat { observer.onReveal() }
                    return nil
                }
                return event
            }
        }

        @objc private func stop(_ notification: Notification? = nil) {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            reset()
        }

        private func reset() {
            resetTask?.cancel()
            resetTask = nil
            if pull.progress > 0 { observer?.onProgress(0) }
            pull = SettingsPull()
        }

        private func observe(_ event: NSEvent) {
            guard let observer, observer.enabled, let window,
                  event.window === window, window.isKeyWindow, window.attachedSheet == nil,
                  !isHiddenOrHasHiddenAncestor, bounds.contains(convert(event.locationInWindow, from: nil)),
                  !event.phase.contains(.cancelled),
                  abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) else {
                reset()
                return
            }
            if event.phase.contains(.began) { reset() }
            let previous = pull.progress
            let trigger = pull.update(deltaY: event.scrollingDeltaY, precise: event.hasPreciseScrollingDeltas,
                                      atBottom: atBottom(event), momentum: !event.momentumPhase.isEmpty,
                                      time: event.timestamp)
            if pull.progress != previous { observer.onProgress(pull.progress) }
            guard pull.progress > 0 else { reset(); return }
            if trigger { observer.onReveal() }
            resetTask?.cancel()
            resetTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(SettingsPull.idle)) } catch { return }
                self?.reset()
            }
        }

        private func atBottom(_ event: NSEvent) -> Bool {
            guard let content = window?.contentView else { return false }
            let location = content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow
            // A form with no scroll view already fits completely in the window.
            guard let hit = content.hitTest(location),
                  let scroll = hit as? NSScrollView ?? hit.enclosingScrollView,
                  let document = scroll.documentView else { return true }
            let visible = scroll.documentVisibleRect
            return document.isFlipped
                ? visible.maxY >= document.bounds.maxY - 1
                : visible.minY <= document.bounds.minY + 1
        }
    }
}
