// Nick Conant-Hiley
// Designed by Nick in Burlington

import AppKit
import Carbon.HIToolbox

/// All shortcuts and alignment gestures are confined to the showcase window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let welcome: WelcomeGuide = {
        #if DEBUG
        if let fixture = UITestConfiguration.makeWelcomeIfRequested() { return fixture }
        #endif
        return WelcomeGuide()
    }()

    let alignment: AlignmentStore = {
        #if DEBUG
        if let fixture = UITestConfiguration.makeStoreIfRequested() { return fixture }
        #endif
        return AlignmentStore()
    }()
    let feedback: AlignmentFeedback = {
        #if DEBUG
        if let fixture = UITestConfiguration.makeFeedbackIfRequested() { return fixture }
        #endif
        return AlignmentFeedback()
    }()
    private var keyMonitor: Any?
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var sleepObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        alignment.onApproach = { [weak self] pitch in
            guard let self, self.canPlayFeedback else { return }
            self.feedback.approach(pitch)
        }
        alignment.onAlignmentReached = { [weak self] in
            guard let self, self.canPlayFeedback else { return }
            self.feedback.confirmAlignment()
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            if event.type == .flagsChanged {
                self.updatePeek(for: event)
                return event
            }
            self.alignment.endPeek() // A shortcut ends a hold, but keeps live mode.
            guard self.isShowcaseWindow(event.window),
                  self.handle(event) else { return event }
            return nil
        }
        lifecycleObservers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: NSApp,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.feedback.cancelPreview()
                self?.alignment.dismiss()
            }
        })
        for name in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification, NSWindow.willBeginSheetNotification] {
            lifecycleObservers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] notification in
                MainActor.assumeIsolated {
                    guard let self, self.isShowcaseWindow(notification.object as? NSWindow) else { return }
                    self.alignment.dismiss()
                }
            })
        }
        // Drop pre-sleep values and close the HID device. The next deliberate
        // reveal after wake starts a new discovery/read session.
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.feedback.cancelPreview()
                self?.alignment.dismiss()
            }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        alignment.onApproach = nil
        alignment.onAlignmentReached = nil
        alignment.dismiss()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        lifecycleObservers.forEach(NotificationCenter.default.removeObserver)
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
        }
    }

    private var canPlayFeedback: Bool {
        NSApp.isActive && isShowcaseWindow(NSApp.keyWindow) && NSApp.keyWindow?.attachedSheet == nil
    }

    private func isShowcaseWindow(_ window: NSWindow?) -> Bool {
        window?.identifier?.rawValue == "mbangle-showcase"
    }

    private func updatePeek(for event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers == .option, canPlayFeedback {
            alignment.beginPeek()
        } else {
            alignment.endPeek()
        }
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard event.window?.attachedSheet == nil else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if modifiers.isEmpty, event.charactersIgnoringModifiers?.lowercased() == "l" {
            if !event.isARepeat { alignment.toggleLive() }
            return true
        }
        if Int(event.keyCode) == kVK_ANSI_L,
           modifiers == [.control, .option, .shift] {
            if !event.isARepeat { alignment.toggle() }
            return true
        }
        guard modifiers.intersection([.command, .control, .option]).isEmpty else { return false }
        if Int(event.keyCode) == kVK_Escape, alignment.isLive || alignment.isExpanded {
            alignment.dismiss()
            return true
        }
        guard alignment.isExpanded else { return false }
        switch Int(event.keyCode) {
        case kVK_ANSI_C: alignment.setCurrentAsTarget()
        case kVK_UpArrow: alignment.adjustTarget(by: 1)
        case kVK_DownArrow: alignment.adjustTarget(by: -1)
        default: return false
        }
        return true
    }
}
